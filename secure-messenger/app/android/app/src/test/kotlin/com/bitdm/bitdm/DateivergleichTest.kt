package com.bitdm.bitdm

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.ByteArrayInputStream
import java.io.InputStream

/**
 * Eine abgeschnittene oder veraenderte Kopie faellt auf.
 *
 *   cd app/android && gradlew :app:testDebugUnitTest
 */
class DateivergleichTest {
    private val stueck = 1 shl 18

    private fun daten(n: Int) = ByteArray(n) { (it * 31 + it / 251).toByte() }

    private fun gleich(a: ByteArray, b: ByteArray) =
        Dateivergleich.gleich(ByteArrayInputStream(a), ByteArrayInputStream(b))

    @Test
    fun gleicheDateienAuchAnDenStueckgrenzen() {
        for (n in listOf(0, 1, stueck - 1, stueck, stueck + 1, 3 * stueck)) {
            assertTrue("$n Byte", gleich(daten(n), daten(n)))
        }
    }

    @Test
    fun abgeschnittenFaelltAuf() {
        // Der Fall aus dem Nachttest: Speicher voll, die Datei hoert mitten auf.
        for (n in listOf(1, stueck, stueck + 1, 3 * stueck)) {
            assertFalse("$n Byte", gleich(daten(n), daten(n - 1)))
            assertFalse("$n Byte, leer", gleich(daten(n), ByteArray(0)))
            assertFalse("$n Byte, zu lang", gleich(daten(n - 1), daten(n)))
        }
    }

    @Test
    fun einFalschesByteFaelltAuf() {
        val b = daten(2 * stueck)
        b[b.size - 1] = (b[b.size - 1] + 1).toByte()
        assertFalse(gleich(daten(2 * stueck), b))
    }

    @Test
    fun einStromDerWenigAufEinmalGibtIstNichtZuEnde() {
        val quelle = daten(stueck + 7)
        val traege = object : InputStream() {
            private val innen = ByteArrayInputStream(quelle)
            override fun read() = innen.read()
            override fun read(p: ByteArray, ab: Int, n: Int) = innen.read(p, ab, minOf(n, 1000))
        }
        assertTrue(Dateivergleich.gleich(ByteArrayInputStream(quelle), traege))
    }
}
