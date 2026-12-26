package com.bitdm.bitdm

import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.io.InputStream
import java.io.OutputStream
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

/** Dateien aus anderen Apps: kopiert wird stueckweise, mit klarer Grenze. */
class TeilenKopieTest {

    /**
     * Ein geteilter Text wird zweimal gelesen: von TeilenEmpfang und noch einmal
     * von MainActivity. Dass er gekuerzt ist, ging dazwischen verloren.
     */
    @Test
    fun `ein zu langer Text gilt auch beim zweiten Lesen als gekuerzt`() {
        val (einmal, gekuerzt) = TeilenKanal.kuerze("a".repeat(35_000), schon = false)
        assertEquals(TeilenKanal.HOECHSTENS_ZEICHEN, einmal?.length)
        assertTrue(gekuerzt)
        assertEquals(einmal to true, TeilenKanal.kuerze(einmal, schon = gekuerzt))
        assertEquals("kurz" to false, TeilenKanal.kuerze("kurz", schon = false))
        assertEquals(null to false, TeilenKanal.kuerze("  ", schon = true))
        // Kein halbes Emoji am Ende.
        val emoji = "a".repeat(TeilenKanal.HOECHSTENS_ZEICHEN - 1) + "\uD83D\uDE00"
        assertEquals(TeilenKanal.HOECHSTENS_ZEICHEN - 1, TeilenKanal.kuerze(emoji, schon = false).first?.length)
    }

    private val viel = Long.MAX_VALUE / 2
    private val mb = 1024L * 1024

    /** Ein Anbieter, der nie aufhoert. */
    private class Endlos : InputStream() {
        var gelesen = 0L
        override fun read(): Int = 7.also { gelesen++ }
        override fun read(b: ByteArray, off: Int, len: Int): Int {
            gelesen += len
            return len
        }
    }

    @Test
    fun kopiertAlles() {
        val inhalt = ByteArray((1 shl 16) * 3 + 5) { it.toByte() }
        val aus = ByteArrayOutputStream()
        val n = TeilenKopie.kopiere(ByteArrayInputStream(inhalt), aus, viel)
        assertEquals(inhalt.size.toLong(), n)
        assertArrayEquals(inhalt, aus.toByteArray())
    }

    @Test
    fun endloserAnbieterHoertAnDerGrenzeAuf() {
        val ein = Endlos()
        assertThrows(TeilenKopie.ZuGross::class.java) {
            TeilenKopie.kopiere(ein, ByteArrayOutputStream(), viel, hoechstens = 1_000_000)
        }
        assert(ein.gelesen < 1_200_000)
    }

    /** Zaehlt nur. */
    private class Zaehler : OutputStream() {
        var n = 0L
        override fun write(b: Int) { n++ }
        override fun write(b: ByteArray, off: Int, len: Int) { n += len }
    }

    @Test
    fun laesstPlatzAufDemGeraet() {
        val aus = Zaehler()
        assertThrows(TeilenKopie.KeinPlatz::class.java) {
            TeilenKopie.kopiere(Endlos(), aus, 300 * mb)
        }
        // Es blieb genug fuer eine zweite Fassung daneben.
        assert(300 * mb - aus.n >= aus.n) { "${aus.n}" }
        assertThrows(TeilenKopie.KeinPlatz::class.java) { TeilenKopie.pruefe(400 * mb, 599 * mb) }
        TeilenKopie.pruefe(400 * mb, 601 * mb)
    }

    @Test
    fun einFotoGehtAuchAufEinemFastVollenHandy() {
        TeilenKopie.pruefe(4 * mb, 100 * mb)
        val inhalt = ByteArray(4 * mb.toInt())
        assertEquals(4 * mb,
            TeilenKopie.kopiere(ByteArrayInputStream(inhalt), ByteArrayOutputStream(), 100 * mb))
    }

    @Test
    fun nenntDerAnbieterDieGroesseWirdGarNichtErstKopiert() {
        assertThrows(TeilenKopie.ZuGross::class.java) {
            TeilenKopie.pruefe(TeilenKopie.HOECHSTENS + 1, viel)
        }
        TeilenKopie.pruefe(TeilenKopie.HOECHSTENS, viel)
        TeilenKopie.pruefe(-1, 0)
    }

    @Test
    fun abbrechenHaeltAn() {
        var runden = 0
        assertThrows(TeilenKopie.Abgebrochen::class.java) {
            TeilenKopie.kopiere(Endlos(), ByteArrayOutputStream(), viel) { ++runden < 4 }
        }
        assertEquals(4, runden)
    }
}
