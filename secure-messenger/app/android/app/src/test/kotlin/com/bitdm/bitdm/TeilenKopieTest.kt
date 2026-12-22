package com.bitdm.bitdm

import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.io.InputStream
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertThrows
import org.junit.Test

/** Dateien aus anderen Apps: kopiert wird stueckweise, mit klarer Grenze. */
class TeilenKopieTest {
    private val viel = Long.MAX_VALUE / 2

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

    @Test
    fun laesstPlatzAufDemGeraet() {
        assertThrows(TeilenKopie.KeinPlatz::class.java) {
            TeilenKopie.kopiere(Endlos(), ByteArrayOutputStream(), TeilenKopie.RESERVE + 100_000)
        }
        assertThrows(TeilenKopie.KeinPlatz::class.java) {
            TeilenKopie.pruefe(5_000_000, TeilenKopie.RESERVE + 1_000_000)
        }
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
