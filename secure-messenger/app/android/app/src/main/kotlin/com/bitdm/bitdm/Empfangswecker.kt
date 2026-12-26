package com.bitdm.bitdm

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.PowerManager
import android.os.SystemClock
import java.io.File

/**
 * Weckt BitDM, damit es nach Nachrichten sieht.
 *
 * WARUM EIN WECKER UND NICHT NUR DER ZEITGEBER IN DART. Ein Dart-Zeitgeber
 * zaehlt nur, solange der Prozessor wach ist. Liegt das Handy in der Nacht,
 * wurden aus "alle 15 Minuten" Stunden — und beendet Android den Prozess,
 * zaehlt gar nichts mehr. Dieser Wecker haengt am System: er ueberlebt das
 * Wegwischen, den Tod des Prozesses und (ueber BOOT_COMPLETED) den Neustart.
 *
 * setAndAllowWhileIdle, also UNGENAU: Android darf ihn verschieben und
 * buendeln. Das braucht keine Berechtigung. Ein genauer Wecker
 * (SCHEDULE_EXACT_ALARM) ist fuer Kalender und Weckuhren gedacht; ob eine
 * Nachricht nach 15 oder 18 Minuten kommt, ist kein Grund dafuer.
 *
 * Der Wecker holt selbst nichts ab. Er sorgt dafuer, dass Dart laeuft, und
 * sagt "sieh nach" — derselbe Weg wie im Vordergrund.
 *
 * ES SIND ZWEI (seit 22.12.2026): einer im Takt des Empfangs, einer fuer
 * "Spaeter senden". Den zweiten gab es nicht; eine geplante Nachricht ging nur
 * hinaus, wenn BitDM zufaellig offen war. Er klingelt auch bei ausgeschaltetem
 * Empfang — geplant hat sie der Mensch selbst.
 */
class Empfangswecker : BroadcastReceiver() {

    override fun onReceive(context: Context, absicht: Intent) {
        val plan = EmpfangsPlan.lies(context)
        when (absicht.action) {
            AKTION -> wecke(context, plan)
            AKTION_GEPLANT -> schickeGeplante(context, plan)
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED -> nachNeustart(context, plan)
            // EINE APP WURDE ENTFERNT, vielleicht die Push-App. UnifiedPush sagt
            // das nicht, es merkt es erst, wenn jemand fragt. Bis 25.12.2026
            // fragte bis zum naechsten Wecker niemand, und der stand auf vier
            // Stunden. Ein Blick sieht nach, sagt es und stellt den Wecker.
            Intent.ACTION_PACKAGE_FULLY_REMOVED ->
                if (plan.anstossFraglich(BitdmMaschine.da)) seheNach(context)
        }
    }

    private fun wecke(context: Context, plan: EmpfangsPlan) {
        // Nicht neu stellen, wenn er nichts bringt: Dart stellt ihn wieder,
        // sobald die App offen (und entsperrt) ist.
        if (!plan.weckerLohnt(BitdmMaschine.da)) {
            // Android hat den Prozess beendet, und ein neuer waere gesperrt.
            // EINMAL sagen: gestellt wird der Wecker nicht mehr.
            if (plan.mussOeffnen(BitdmMaschine.da)) Oeffnungshinweis.zeige(context, plan, plan.hinweis)
            return
        }
        stelle(context, plan)
        seheNach(context)
    }

    /** Die Zeit einer geplanten Nachricht ist da. */
    private fun schickeGeplante(context: Context, plan: EmpfangsPlan) {
        if (!plan.geplantFaellig(System.currentTimeMillis())) {
            // Ein Schritt auf dem Weg dahin ([EmpfangsPlan.geplantWeckerUm]) —
            // oder sie wurde verschoben, geloescht, die Uhr umgestellt.
            stelleGeplant(context, plan)
            return
        }
        if (!plan.geplantGeht(BitdmMaschine.da)) {
            // Gesperrt. Sie geht nach dem Entsperren hinaus; dass sie wartet,
            // steht jetzt da. Einmal — kein neuer Wecker.
            if (plan.mussGeplantesSagen()) sageGeplantes(context, plan)
            return
        }
        // GLEICH DEN NAECHSTEN, falls es diesmal nicht klappt (kein Netz).
        // Ist sie draussen, meldet Dart einen neuen Plan, und er faellt weg.
        stelleGeplant(context, plan)
        seheNach(context)
    }

    private fun sageGeplantes(context: Context, plan: EmpfangsPlan) {
        Oeffnungshinweis.zeige(context, plan, plan.geplantHinweis)
        EmpfangsPlan.merkeGesagt(context, plan.geplantUm)
    }

    private fun seheNach(context: Context) {
        // WACH BLEIBEN, bis abgeholt ist. goAsync haelt den Prozess am Leben,
        // aber nicht den Prozessor — ohne das hier schliefe das Handy mitten
        // im Abholen wieder ein. Mit Frist, falls das Ende nie gemeldet wird.
        val wach = context.getSystemService(PowerManager::class.java)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "bitdm:blick")
            .apply { setReferenceCounted(false) }
        wach.acquire(BitdmMaschine.BLICK_HOECHSTENS_MS + 5_000L)
        val rest = goAsync()
        BitdmMaschine.blicke(context) {
            if (wach.isHeld) wach.release()
            rest.finish()
        }
    }

    /**
     * Nach einem Neustart des Handys oder einem Update der App: weiter
     * empfangen, ohne dass jemand BitDM oeffnen muss. Aus diesen beiden
     * Meldungen heraus darf ein Vordergrunddienst starten.
     *
     * LOCKED_BOOT_COMPLETED fehlt mit Absicht: es kommt VOR dem ersten
     * Entsperren des Handys, und bis dahin haelt Android alles zu, was BitDM
     * braucht — diesen Plan, die Datenbank, den Schluesselspeicher. Sie dafuer
     * in den Bereich zu legen, der ohne Entsperren lesbar ist, waere der
     * schlechtere Tausch. BOOT_COMPLETED kommt gleich nach dem Entsperren.
     */
    private fun nachNeustart(context: Context, plan: EmpfangsPlan) {
        // UPDATE VON 2.2.0 ODER AELTER: da gab es noch keinen Plan, und bis
        // zum naechsten Oeffnen kaeme nichts mehr an. Einmal Dart fragen; es
        // meldet dann einen (oder sagt, dass BitDM gesperrt ist).
        if (!EmpfangsPlan.da(context)) {
            if (File(context.filesDir, "bitdm.db").exists()) seheNach(context)
            return
        }
        val da = BitdmMaschine.da
        val wartet = plan.geplantFaellig(System.currentTimeMillis())
        stelleGeplant(context, plan)
        if (plan.weckerLohnt(da)) {
            stelle(context, plan)
            // Mit Dart geht auch eine Nachricht hinaus, deren Zeit kam,
            // waehrend das Handy aus war.
            if (plan.dienstVonSelbst()) {
                // Hat jemand BitDM gleich nach dem Update schon offen, braucht
                // es den Dienst nicht: Dart startet ihn beim Weglegen selbst.
                if (!BitdmMaschine.gezeigt) EmpfangsDienst.starte(context, plan.titel, plan.text)
            } else if (wartet) {
                seheNach(context)
            }
            return
        }
        // Ab hier bringt der Takt nichts. Nach einem Update steht der alte
        // Wecker noch da — er sagte es sonst in 15 Minuten ein zweites Mal.
        stelle(context, plan.copy(minuten = 0))
        if (wartet && plan.geplantGeht(da)) {
            seheNach(context)
        } else if (wartet && plan.geplantHinweis.isNotEmpty()) {
            // AUCH WENN ES SCHON DASTAND: ein Neustart raeumt alle Meldungen weg.
            sageGeplantes(context, plan)
        } else if (plan.mussOeffnen(da)) {
            Oeffnungshinweis.zeige(context, plan, plan.hinweis)
        }
    }

    companion object {
        private const val AKTION = "com.bitdm.bitdm.NACHSEHEN"
        private const val AKTION_GEPLANT = "com.bitdm.bitdm.GEPLANT"

        private fun ziel(context: Context, aktion: String, nummer: Int) =
            PendingIntent.getBroadcast(
                context.applicationContext,
                nummer,
                Intent(context.applicationContext, Empfangswecker::class.java).setAction(aktion),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )

        /**
         * Stellt den Wecker fuer die naechste geplante Nachricht, oder ab.
         *
         * Nach der UHR und nicht nach der Laufzeit wie [stelle]: geplant ist
         * "um 14 Uhr", und das gilt auch, wenn jemand die Uhr umstellt.
         * Ungenau wie der andere — zehn Minuten spaeter sind in Ordnung,
         * eine Berechtigung fuer genaue Wecker waere es nicht.
         */
        fun stelleGeplant(context: Context, plan: EmpfangsPlan) {
            val wecker = context.getSystemService(AlarmManager::class.java) ?: return
            val ziel = ziel(context, AKTION_GEPLANT, 1)
            val um = plan.geplantWeckerUm(
                System.currentTimeMillis(),
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) EmpfangsPlan.STUNDE
                else Long.MAX_VALUE,
            )
            if (um == 0L) {
                wecker.cancel(ziel)
                return
            }
            wecker.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, um, ziel)
        }

        /** Stellt den naechsten Wecker, oder stellt ihn ab. */
        fun stelle(context: Context, plan: EmpfangsPlan) {
            val wecker = context.getSystemService(AlarmManager::class.java) ?: return
            val ziel = ziel(context, AKTION, 0)
            if (!plan.weckt) {
                wecker.cancel(ziel)
                return
            }
            wecker.setAndAllowWhileIdle(
                AlarmManager.ELAPSED_REALTIME_WAKEUP,
                SystemClock.elapsedRealtime() + plan.abstandMs,
                ziel,
            )
        }
    }
}
