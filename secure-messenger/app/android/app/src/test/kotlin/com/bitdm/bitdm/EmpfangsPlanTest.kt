package com.bitdm.bitdm

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * Wann Android ohne Dart etwas tun darf. Die Regeln sind klein, aber ein
 * Fehler hier faellt auf keinem Bildschirm auf: es kaeme einfach nichts an,
 * oder es stuende eine Meldung da, hinter der niemand ist.
 */
class EmpfangsPlanTest {

    @Test
    fun `aus heisst kein Wecker und kein Dienst von selbst`() {
        val p = EmpfangsPlan()
        assertFalse(p.weckt)
        assertFalse(p.weckerLohnt(maschineDa = true))
        assertFalse(p.dienstVonSelbst())
    }

    @Test
    fun `ohne Sperre weckt er auch einen beendeten Prozess`() {
        val p = EmpfangsPlan(minuten = 15, kaltstart = true, dienst = true)
        assertTrue(p.weckerLohnt(maschineDa = false))
        assertTrue(p.dienstVonSelbst())
        assertEquals(15 * 60_000L, p.abstandMs)
    }

    @Test
    fun `mit Sperrfrist nur, solange der Prozess lebt`() {
        val p = EmpfangsPlan(minuten = 15, kaltstart = false, dienst = true)
        assertTrue(p.weckerLohnt(maschineDa = true))
        assertFalse(p.weckerLohnt(maschineDa = false))
        // Eine Meldung ohne Empfang dahinter waere genau der alte Fehler.
        assertFalse(p.dienstVonSelbst())
    }

    @Test
    fun `beim Anstoss gibt es keinen Dienst, der Wecker sichert nur ab`() {
        val p = EmpfangsPlan(minuten = 240, kaltstart = true, dienst = false)
        assertTrue(p.weckerLohnt(maschineDa = false))
        assertFalse(p.dienstVonSelbst())
    }

    @Test
    fun `nie oefter als alle fuenfzehn Minuten`() {
        assertEquals(15 * 60_000L, EmpfangsPlan(minuten = 1).abstandMs)
        assertEquals(240 * 60_000L, EmpfangsPlan(minuten = 240).abstandMs)
    }
}
