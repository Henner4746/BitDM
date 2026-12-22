package com.bitdm.bitdm

import java.io.InputStream

/**
 * Ob zwei Dateien Byte fuer Byte gleich sind — die Probe nach dem Speichern
 * (DateiKanal.kt, schreibeGeprueft).
 *
 * EIGENES OBJEKT ohne Android darin, damit der JVM-Test es fassen kann
 * (DateivergleichTest.kt) — wie Anhangkopien.
 */
internal object Dateivergleich {
    private const val STUECK = 1 shl 18

    /** So oft wird bei einem fremden Anbieter nachgesehen, mit [PAUSE] dazwischen. */
    const val VERSUCHE_FERN = 10
    private const val PAUSE = 500L

    /**
     * Sieht nach, ob die gespeicherte Datei die gewuenschte ist ([gleich]).
     *
     * AUF DEM GERAET ([oertlich]) gilt der erste Blick: was jetzt nicht
     * stimmt, stimmt auch spaeter nicht, und das ist eine Ausnahme. EIN
     * FREMDER ANBIETER ist mit dem Schliessen womoeglich noch nicht fertig:
     * mehrmals nachsehen, und stimmt es dann noch nicht, ist es offen (false).
     */
    fun probe(
        oertlich: Boolean,
        warte: () -> Unit = { Thread.sleep(PAUSE) },
        gleich: () -> Boolean,
    ): Boolean {
        for (n in 1..(if (oertlich) 1 else VERSUCHE_FERN)) {
            if (n > 1) warte()
            // Nicht lesbar ist wie nicht gleich: gesehen hat es niemand.
            if (try { gleich() } catch (_: Exception) { false }) return true
        }
        if (oertlich) throw java.io.IOException("unvollstaendig angekommen")
        return false
    }

    fun gleich(a: InputStream, b: InputStream): Boolean {
        val vonA = ByteArray(STUECK)
        val vonB = ByteArray(STUECK)
        while (true) {
            val n = fuelle(a, vonA)
            val m = fuelle(b, vonB)
            if (n != m) return false
            for (i in 0 until n) if (vonA[i] != vonB[i]) return false
            // Nicht mehr voll geworden: beide sind zu Ende.
            if (n < STUECK) return true
        }
    }

    /** Liest, bis der Puffer voll oder der Strom zu Ende ist. Ein einzelnes
     *  read() darf jederzeit weniger liefern, das ist kein Ende. */
    private fun fuelle(ein: InputStream, puffer: ByteArray): Int {
        var da = 0
        while (da < puffer.size) {
            val n = ein.read(puffer, da, puffer.size - da)
            if (n < 0) break
            da += n
        }
        return da
    }
}
