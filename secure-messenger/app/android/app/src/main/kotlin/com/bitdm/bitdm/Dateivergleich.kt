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
