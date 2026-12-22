package com.bitdm.bitdm

import android.content.Intent
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Einladungslinks an Dart: bitdm://add/<ID> und https://bitdm.net/add#<ID>.
 *
 * Angenommen werden sie von [EinladungEmpfang] (dort haengen die
 * intent-filter, nicht an MainActivity) und kommen hier ueber MainActivity
 * an, in onCreate oder onNewIntent.
 *
 * Der Link wird hier NUR aufgehoben und weitergereicht, nicht gedeutet. Was
 * darin steht, prueft lib/core/einladung.dart. Und er fuegt nie jemanden
 * hinzu: die App fuellt damit nur "Kontakt hinzufuegen" vor.
 *
 * ABHOLEN STATT SCHIEBEN. Dart fragt beim Start mit "holeLink". Kommt spaeter
 * ein neuer Link (onNewIntent), stoesst dieser Kanal Dart mit "neu" an, und
 * Dart holt ihn ab. So geht ein Link, der kommt, bevor Dart laeuft, nicht
 * verloren, und keiner kommt zweimal an: wer ihn abholt, nimmt ihn mit.
 */
class EinladungsKanal : MethodChannel.MethodCallHandler {

    companion object {
        const val KANAL = "bitdm/einladung"

        /**
         * Der Link in der Absicht, die [EinladungEmpfang] an MainActivity
         * weiterreicht (MAIN/LAUNCHER, der Link nur als Extra).
         */
        const val EXTRA_LINK = "com.bitdm.bitdm.EINLADUNG"

        /**
         * Laenger ist kein Einladungslink. Was laenger ist, geht nicht weiter.
         * Mit Platz fuer Zusaetze spaeterer Fassungen hinter der ID; dieselbe
         * Zahl steht in lib/core/einladung_eingang.dart.
         */
        private const val HOECHSTLAENGE = 2048

        /**
         * Der Link aus einer Absicht, oder null, wenn sie keinen Einladungslink
         * bringt. Zwei Formen: ACTION_VIEW mit dem Link als Daten (so kommt er
         * bei [EinladungEmpfang] an, und so koennte eine fremde App auch die
         * exportierte MainActivity direkt aufrufen) und die markierte
         * MAIN-Absicht von [EinladungEmpfang].
         *
         * Geprueft werden nur Schema und Laenge, gedeutet wird in
         * lib/core/einladung.dart. Dieselbe Funktion an beiden Stellen, damit
         * der Umweg nichts durchlaesst, was MainActivity selbst ablehnte.
         */
        fun linkAus(absicht: Intent?): String? {
            if (absicht == null) return null
            // AUS DER UEBERSICHT GEOEFFNET: dann bringt Android den alten Intent
            // noch einmal mit. Der Link ist damals schon angekommen; ein zweites
            // Mal "Kontakt hinzufuegen" waere eine Einladung, die keiner
            // geschickt hat.
            if ((absicht.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0) return null
            val link = when (absicht.action) {
                Intent.ACTION_VIEW -> absicht.dataString
                Intent.ACTION_MAIN -> absicht.getStringExtra(EXTRA_LINK)
                else -> null
            } ?: return null
            if (link.length > HOECHSTLAENGE) return null
            val schema = link.substringBefore(':', "").lowercase()
            if (schema != "bitdm" && schema != "https") return null
            return link
        }
    }

    private var kanal: MethodChannel? = null
    private var wartend: String? = null

    fun verbinde(bote: BinaryMessenger) {
        kanal = MethodChannel(bote, KANAL).also { it.setMethodCallHandler(this) }
    }

    /** Die Activity geht. Der Kanal selbst gehoert dann der naechsten. */
    fun loese() {
        kanal = null
    }

    /** Nimmt einen Intent an, beim Start und bei jedem neuen. */
    fun nimm(absicht: Intent?) {
        val link = linkAus(absicht) ?: return
        wartend = link
        kanal?.invokeMethod("neu", null)
    }

    override fun onMethodCall(aufruf: MethodCall, ergebnis: MethodChannel.Result) {
        when (aufruf.method) {
            "holeLink" -> {
                val link = wartend
                wartend = null
                ergebnis.success(link)
            }
            else -> ergebnis.notImplemented()
        }
    }
}
