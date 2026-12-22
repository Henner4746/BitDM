package com.bitdm.bitdm

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.IBinder

/**
 * Haelt die App am Leben, solange sie im Hintergrund empfangen soll.
 *
 * WAS DIESER DIENST TUT — UND VOR ALLEM, WAS NICHT
 * Er empfaengt selbst gar nichts. Er sorgt nur dafuer, dass Android den
 * Prozess nicht abraeumt, und dass darin die Flutter-Maschine laeuft
 * (BitdmMaschine.kt); die Verbindung zum Relay haelt weiterhin derselbe
 * Dart-Code, der es auch im Vordergrund tut. Das ist Absicht: eine zweite,
 * eigene Empfangslogik in Kotlin waere dieselbe Arbeit noch einmal — und jede
 * Abweichung zwischen beiden waere ein Fehler, der nur im Hintergrund
 * auftritt und deshalb schwer zu finden ist.
 *
 * WARUM ES OHNE IHN NICHT GEHT
 * Android beendet den Prozess einer Anwendung im Hintergrund, sobald Speicher
 * gebraucht wird — oft schon nach Minuten. Ein Vordergrunddienst ist der
 * einzige unterstuetzte Weg, das zu verhindern, und er verlangt eine
 * dauerhaft sichtbare Benachrichtigung. Das ist kein Schoenheitsfehler,
 * sondern Absicht des Systems: eine App, die im Hintergrund laeuft, soll
 * sichtbar sein.
 *
 * WAS IN DER BENACHRICHTIGUNG STEHT
 * Nur, wie BitDM gerade empfaengt. KEINE Absender, KEINE Anzahl, KEIN
 * Inhalt — die stuenden auf einem gesperrten Bildschirm fuer jeden lesbar da.
 * Wer eine neue Nachricht hat, bekommt eine eigene Meldung ueber den anderen
 * Kanal, und die zeigt der Nutzer selbst frei.
 */
class EmpfangsDienst : Service() {

    companion object {
        const val KANAL = "bitdm/empfang"

        private const val KANAL_ID = "bitdm_empfang"
        private const val MELDUNG_ID = 4711

        const val AKTION_START = "com.bitdm.bitdm.EMPFANG_START"
        const val AKTION_STOPP = "com.bitdm.bitdm.EMPFANG_STOPP"

        /** Was unter dem Titel steht. Von Dart gesetzt, damit die Sprache stimmt. */
        const val EXTRA_TITEL = "titel"
        const val EXTRA_TEXT = "text"

        /** Der laufende Dienst, oder null. Nur auf dem Hauptfaden. */
        private var laufend: EmpfangsDienst? = null

        /** Gestoppt, bevor er ueberhaupt oben war. Siehe [stoppe]. */
        private var gleichWiederAus = false

        /**
         * Startet den Dienst. false heisst: Android laesst es gerade nicht zu.
         *
         * Ab Android 12 darf eine App im Hintergrund keinen Vordergrunddienst
         * starten, und startForegroundService WIRFT dann. Bis 22.12.2026 ging
         * die Ausnahme durch bis Dart und wurde dort verschluckt — die App
         * hielt sich fuer empfangsbereit und war es nicht.
         */
        fun starte(context: Context, titel: String, text: String): Boolean {
            gleichWiederAus = false
            // LAEUFT ER SCHON (nach einem Neustart des Handys faengt er vor
            // Dart an), nur den Text erneuern. Ein zweiter Start aus dem
            // Hintergrund waere womoeglich verboten, obwohl alles laeuft.
            laufend?.let {
                it.erneuere(titel, text)
                return true
            }
            val absicht = Intent(context, EmpfangsDienst::class.java).apply {
                action = AKTION_START
                putExtra(EXTRA_TITEL, titel)
                putExtra(EXTRA_TEXT, text)
            }
            return try {
                context.startForegroundService(absicht)
                true
            } catch (e: Exception) {
                false
            }
        }

        /**
         * Beendet ihn.
         *
         * NICHT EINFACH stopService: wer den Dienst startet und beendet, bevor
         * er sich mit startForeground gemeldet hat, wird von Android
         * abgeschossen ("did not then call Service.startForeground"). Genau
         * das passiert, wenn jemand die App weglegt und sofort wieder holt.
         * Ist er noch nicht oben, meldet er sich erst und geht dann.
         */
        fun stoppe() {
            val d = laufend
            if (d == null) {
                gleichWiederAus = true
            } else {
                laufend = null
                d.stopSelf()
            }
        }
    }

    /**
     * [stoppe] traegt den Dienst VORHER aus. Steht er hier noch als laufend
     * da, war es Android — etwa weil BitDM in den Akku-Einstellungen auf
     * "Eingeschraenkt" steht. Dann gilt dasselbe wie bei [onTimeout]: sagen.
     */
    override fun onDestroy() {
        if (laufend === this) {
            laufend = null
            BitdmMaschine.sage("zeitAbgelaufen")
        }
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == AKTION_STOPP) {
            stopSelf()
            return START_NOT_STICKY
        }

        // OHNE ABSICHT heisst: Android hatte den Prozess beendet und bringt den
        // Dienst von selbst zurueck. Was dann gilt, steht im EmpfangsPlan.
        val plan = EmpfangsPlan.lies(this)
        val titel = intent?.getStringExtra(EXTRA_TITEL) ?: plan.titel
        val text = intent?.getStringExtra(EXTRA_TEXT) ?: plan.text
        if (intent == null && !plan.dienstVonSelbst()) {
            // Ein neuer Prozess waere gesperrt und koennte nichts abholen.
            // Dann lieber keine Meldung als eine, hinter der nichts steht.
            stopSelf()
            return START_NOT_STICKY
        }
        legeKanalAn(plan.sprache == "en")

        // IN try/catch, seit Android 12 unvermeidlich.
        //
        // startForeground wirft ForegroundServiceStartNotAllowedException,
        // wenn der Dienst aus dem Hintergrund heraus gestartet werden soll und
        // die App gerade keine Erlaubnis dafuer hat — etwa nach einem
        // abgelaufenen Zeitfenster oder wenn der Nutzer die App eingeschraenkt
        // hat. Ungefangen ist das kein Fehlschlag, sondern ein Prozessabbruch.
        try {
            startForeground(MELDUNG_ID, baueMeldung(titel, text))
        } catch (e: Exception) {
            BitdmMaschine.sage("nichtErlaubt", e.javaClass.simpleName)
            stopSelf()
            return START_NOT_STICKY
        }
        if (gleichWiederAus) {
            gleichWiederAus = false
            stopSelf()
            return START_NOT_STICKY
        }
        laufend = this

        // DAHINTER MUSS DART LAUFEN, sonst ist die Meldung eine Luege. Meist
        // tut es das schon; nach einem Neustart des Handys oder des Prozesses
        // faengt es hier an.
        BitdmMaschine.starteImHintergrund(this)

        // STICKY: raeumt Android den Prozess doch einmal ab, kommt der Dienst
        // von selbst wieder — seit 22.12.2026 mit Flutter-Maschine. Davor war
        // es hier NOT_STICKY, weil nur die leere Meldung zurueckgekommen waere.
        // Wo ein neuer Prozess nichts abholen kann (Sperre mit Frist), bleibt
        // es dabei.
        return if (plan.kaltstart) START_STICKY else START_NOT_STICKY
    }

    /**
     * Android beendet den Dienst, weil seine Zeit um ist.
     *
     * Bis 22.12.2026 war er vom Typ `dataSync`, und der darf seit Android 15
     * nur sechs Stunden je Tag laufen: "staendig empfangen" hiess dort "sechs
     * Stunden am Tag". Jetzt ist er `specialUse` (Begruendung im Manifest);
     * dafuer nennt Android keine Grenze. Aufgefangen bleibt es trotzdem —
     * kommt sie eines Tages, soll der Empfang nicht wieder still verstummen.
     *
     * Wer hier nicht stopSelf ruft, bekommt Sekunden spaeter ein ANR. Dart
     * erfaehrt es, faellt auf den Takt zurueck (der Wecker laeuft ohnehin
     * weiter, siehe Empfangswecker.kt) und sagt es dem Nutzer.
     */
    override fun onTimeout(startId: Int, fgsType: Int) {
        BitdmMaschine.sage("zeitAbgelaufen")
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    private fun erneuere(titel: String, text: String) {
        try {
            startForeground(MELDUNG_ID, baueMeldung(titel, text))
        } catch (_: Exception) {
            // Dann steht der alte Text noch da. Der Dienst laeuft.
        }
    }

    /** Auch wenn es ihn schon gibt: so folgt sein Name der Sprache. */
    private fun legeKanalAn(englisch: Boolean) {
        val kanal = NotificationChannel(
            KANAL_ID,
            if (englisch) "Background receiving" else "Empfang im Hintergrund",
            // NIEDRIG: kein Ton, kein Vibrieren, kein Einblenden. Diese
            // Meldung steht dauerhaft da und darf nicht stoeren; die
            // eigentlichen Nachrichten kommen ueber einen anderen Kanal.
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description =
                if (englisch) "Shows that BitDM keeps receiving while it is closed."
                else "Zeigt an, dass BitDM weiter empfängt, wenn es zu ist."
            setShowBadge(false)
            enableVibration(false)
            setSound(null, null)
        }
        getSystemService(NotificationManager::class.java).createNotificationChannel(kanal)
    }

    private fun baueMeldung(titel: String, text: String): Notification {
        val oeffnen = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            },
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )

        return Notification.Builder(this, KANAL_ID)
            .setContentTitle(titel)
            .setContentText(text)
            .setSmallIcon(R.drawable.ic_meldung)
            .setContentIntent(oeffnen)
            .setOngoing(true)
            // EINE EIGENE GRUPPE, sonst buendelt Android sie mit "Neue
            // Nachricht", und ein Tipp auf das Buendel oeffnet nicht mehr den
            // Chat (benachrichtigungen.dart, nachrichtDetails).
            .setGroup("empfang")
            // Auf dem Sperrbildschirm nur der Kanalname, kein Text. Selbst
            // "Empfangsbereit" verraet noch, dass jemand diese App benutzt.
            .setVisibility(Notification.VISIBILITY_SECRET)
            .build()
    }
}
