package com.bitdm.bitdm

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.PowerManager
import android.os.SystemClock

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
 */
class Empfangswecker : BroadcastReceiver() {

    override fun onReceive(context: Context, absicht: Intent) {
        val plan = EmpfangsPlan.lies(context)
        when (absicht.action) {
            AKTION -> wecke(context, plan)
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_MY_PACKAGE_REPLACED -> nachNeustart(context, plan)
        }
    }

    private fun wecke(context: Context, plan: EmpfangsPlan) {
        // Nicht neu stellen, wenn er nichts bringt: Dart stellt ihn wieder,
        // sobald die App offen (und entsperrt) ist.
        if (!plan.weckerLohnt(BitdmMaschine.da)) return
        stelle(context, plan)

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
     */
    private fun nachNeustart(context: Context, plan: EmpfangsPlan) {
        if (!plan.weckerLohnt(BitdmMaschine.da)) return
        stelle(context, plan)
        // Hat jemand BitDM gleich nach dem Update schon offen, braucht es den
        // Dienst nicht: Dart startet ihn beim Weglegen selbst.
        if (plan.dienstVonSelbst() && !BitdmMaschine.gezeigt) {
            EmpfangsDienst.starte(context, plan.titel, plan.text)
        }
    }

    companion object {
        private const val AKTION = "com.bitdm.bitdm.NACHSEHEN"

        /** Stellt den naechsten Wecker, oder stellt ihn ab. */
        fun stelle(context: Context, plan: EmpfangsPlan) {
            val wecker = context.getSystemService(AlarmManager::class.java) ?: return
            val ziel = PendingIntent.getBroadcast(
                context.applicationContext,
                0,
                Intent(context.applicationContext, Empfangswecker::class.java).setAction(AKTION),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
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
