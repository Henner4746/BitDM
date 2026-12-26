package com.bitdm.bitdm

import android.content.Context
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Sagt, ob der Schluesselspeicher wirklich auf der Platte steht.
 *
 * flutter_secure_storage 10.3.1 schreibt und loescht mit `apply()`
 * (FlutterSecureStorage.java, writeUnsafe und delete): der neue Stand gilt
 * sofort im Arbeitsspeicher, auf die Platte kommt er spaeter, und scheitert
 * das, erfaehrt es niemand. Zurueckgelesen wird aus dem Arbeitsspeicher, das
 * beweist also nichts. Bei vollem Geraet sah eine neue Wallet deshalb fertig
 * aus und war nach dem Neustart weg (Funktionstest vom 25.12.2026).
 *
 * EIN LEERES `commit()` HOLT DAS NACH. Android gibt fuer einen Dateinamen in
 * einem Prozess immer dasselbe Objekt heraus. Ist dessen Stand neuer als die
 * Datei, schreibt `commit()` ihn, wartet auf die Platte und sagt, ob es ging.
 * Am Format und am Ort aendert sich nichts, und hier wird nichts entschluesselt.
 *
 * Auf einer eigenen Warteschlange (BitdmMaschine), denn hier wird gewartet.
 */
class SpeicherKanal(private val context: Context) : MethodChannel.MethodCallHandler {

    companion object {
        const val KANAL = "bitdm/speicher"

        /** Wie im Paket (FlutterSecureStorageConfig.java), ohne eigene Namen. */
        private const val WERTE = "FlutterSecureStorage"
        private const val VORSATZ = "VGhpcyBpcyB0aGUgcHJlZml4IGZvciBhIHNlY3VyZSBzdG9yYWdlCg_"

        /**
         * WAS ZUM LESEN GEBRAUCHT WIRD, ZUERST: das Verfahren und der
         * eingepackte Schluessel. Das Paket legt beide beim allerersten Zugriff
         * an, auch mit `apply()`. Ohne sie geht kein Wert mehr auf.
         */
        private val DATEIEN = listOf(
            "FlutterSecureStorageConfiguration:$WERTE", "FlutterSecureKeyStorage", WERTE)
    }

    override fun onMethodCall(aufruf: MethodCall, ergebnis: MethodChannel.Result) {
        val schluessel = aufruf.argument<String>("schluessel")?.let { VORSATZ + it }
        try {
            when (aufruf.method) {
                // Der Eintrag, wie er abgelegt ist (verschluesselt), oder null.
                "stand" -> ergebnis.success(werte().getString(schluessel, null))
                "fest" -> ergebnis.success(fest(schluessel, aufruf.argument("vorher")))
                else -> ergebnis.notImplemented()
            }
        } catch (e: Exception) {
            // Nur die Art: eine Meldung koennte den Wert nennen.
            ergebnis.error("SPEICHER", e.javaClass.simpleName, null)
        }
    }

    private fun werte() = context.getSharedPreferences(WERTE, Context.MODE_PRIVATE)

    /**
     * Ob alles auf der Platte steht. Wenn nicht, gilt fuer [schluessel] wieder
     * [vorher]: sonst schriebe das naechste gelungene Schreiben mit, wovon
     * BitDM gerade gesagt hat, es sei nicht geschehen.
     */
    private fun fest(schluessel: String?, vorher: String?): Boolean {
        val gut = DATEIEN.all {
            context.getSharedPreferences(it, Context.MODE_PRIVATE).edit().commit()
        }
        if (!gut && schluessel != null) {
            werte().edit().apply {
                if (vorher == null) remove(schluessel) else putString(schluessel, vorher)
            }.commit()
        }
        return gut
    }
}
