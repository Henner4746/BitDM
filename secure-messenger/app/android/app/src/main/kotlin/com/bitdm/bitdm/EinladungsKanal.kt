package com.bitdm.bitdm

import android.content.Intent
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Einladungslinks an Dart: bitdm://add/<ID> und https://bitdm.net/add#<ID>.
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

        /** Laenger ist kein Einladungslink. Was laenger ist, geht nicht weiter. */
        private const val HOECHSTLAENGE = 512
    }

    private var kanal: MethodChannel? = null
    private var wartend: String? = null

    fun verbinde(bote: BinaryMessenger) {
        kanal = MethodChannel(bote, KANAL).also { it.setMethodCallHandler(this) }
    }

    /** Nimmt einen Intent an, beim Start und bei jedem neuen. */
    fun nimm(absicht: Intent?) {
        if (absicht == null || absicht.action != Intent.ACTION_VIEW) return
        // AUS DER UEBERSICHT GEOEFFNET: dann bringt Android den alten Intent
        // noch einmal mit. Der Link ist damals schon angekommen; ein zweites
        // Mal "Kontakt hinzufuegen" waere eine Einladung, die keiner geschickt
        // hat.
        if ((absicht.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0) return
        val schema = absicht.data?.scheme?.lowercase() ?: return
        if (schema != "bitdm" && schema != "https") return
        val link = absicht.dataString ?: return
        if (link.length > HOECHSTLAENGE) return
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
