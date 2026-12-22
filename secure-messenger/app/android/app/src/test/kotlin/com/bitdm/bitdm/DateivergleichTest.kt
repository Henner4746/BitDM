package com.bitdm.bitdm

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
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

    @Test
    fun aufDemGeraetGiltDerErsteBlick() {
        var blicke = 0
        assertThrows(java.io.IOException::class.java) {
            Dateivergleich.probe(oertlich = true, warte = { fail("gewartet") }) { blicke++; false }
        }
        assertEquals(1, blicke)
        assertTrue(Dateivergleich.probe(oertlich = true) { true })
    }

    @Test
    fun einCloudAnbieterDarfNochBeschaeftigtSein() {
        // Erst nach dem Schliessen uebernommen: die ersten Blicke sehen noch
        // die leere Datei, oder gar keine.
        var blicke = 0
        var pausen = 0
        assertTrue(Dateivergleich.probe(oertlich = false, warte = { pausen++ }) {
            when (++blicke) { 1 -> false; 2 -> throw java.io.IOException("noch nicht"); else -> true }
        })
        assertEquals(3, blicke)
        assertEquals(2, pausen)
    }

    @Test
    fun einCloudAnbieterDerNieFertigWirdIstOffenUndKeinFehler() {
        // Kein Fehler: auf einen Fehler hin loescht DateiKanal die Datei.
        var blicke = 0
        assertFalse(Dateivergleich.probe(oertlich = false, warte = {}) { blicke++; false })
        assertEquals(Dateivergleich.VERSUCHE_FERN, blicke)
    }
}
