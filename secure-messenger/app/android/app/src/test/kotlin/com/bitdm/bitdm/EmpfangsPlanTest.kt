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

    // ─────────────────────────────── Neustart und Update (22.12.2026)

    @Test
    fun `mit Sperre sagt ein neuer Prozess, dass jemand oeffnen muss`() {
        val p = EmpfangsPlan(minuten = 15, kaltstart = false, dienst = true, hinweis = "x")
        assertTrue(p.mussOeffnen(maschineDa = false))
        // Laeuft BitDM noch, holt es selbst ab.
        assertFalse(p.mussOeffnen(maschineDa = true))
    }

    @Test
    fun `ohne Sperre oder ohne Empfang sagt er nichts`() {
        assertFalse(EmpfangsPlan(minuten = 15, kaltstart = true).mussOeffnen(maschineDa = false))
        assertFalse(EmpfangsPlan().mussOeffnen(maschineDa = false))
    }

    // ──────────────────────────────────────────── Spaeter senden

    @Test
    fun `geweckt wird zur geplanten Zeit, ohne Geplantes nie`() {
        assertEquals(0L, EmpfangsPlan().geplantWeckerUm(1_000))
        assertEquals(5_000L, EmpfangsPlan(geplantUm = 5_000).geplantWeckerUm(1_000))
        assertFalse(EmpfangsPlan(geplantUm = 5_000).geplantFaellig(4_999))
        assertTrue(EmpfangsPlan(geplantUm = 5_000).geplantFaellig(5_000))
        assertFalse(EmpfangsPlan().geplantFaellig(5_000))
    }

    @Test
    fun `ging sie nicht hinaus, noch einmal in wachsendem Abstand`() {
        val min = 60_000L
        val p = EmpfangsPlan(geplantUm = 1)
        assertEquals(1 + 15 * min, p.geplantWeckerUm(1))
        assertEquals(1 + 60 * min + 30 * min, p.geplantWeckerUm(1 + 60 * min))
        // Hoechstens alle vier Stunden, auch nach Tagen ohne Netz.
        val spaet = 1 + 10_000 * min
        assertEquals(spaet + 240 * min, p.geplantWeckerUm(spaet))
    }

    @Test
    fun `gesperrt geht sie nicht hinaus, ohne Sperre auch aus einem neuen Prozess`() {
        val ohne = EmpfangsPlan(geplantUm = 1, offenJetzt = true, offenNeu = true)
        assertTrue(ohne.geplantGeht(maschineDa = false))
        // Mit Sperre, gerade offen: nur solange der Prozess lebt.
        val frist = EmpfangsPlan(geplantUm = 1, offenJetzt = true)
        assertTrue(frist.geplantGeht(maschineDa = true))
        assertFalse(frist.geplantGeht(maschineDa = false))
        assertFalse(EmpfangsPlan(geplantUm = 1).geplantGeht(maschineDa = true))
    }

    @Test
    fun `die Ruhezeit geht auch ueber Mitternacht`() {
        val nachts = EmpfangsPlan(ruheVon = 22 * 60, ruheBis = 7 * 60)
        assertTrue(nachts.inRuhezeit(23 * 60))
        assertTrue(nachts.inRuhezeit(6 * 60 + 59))
        assertFalse(nachts.inRuhezeit(7 * 60))
        val mittags = EmpfangsPlan(ruheVon = 12 * 60, ruheBis = 13 * 60)
        assertTrue(mittags.inRuhezeit(12 * 60))
        assertFalse(mittags.inRuhezeit(13 * 60))
        assertFalse(EmpfangsPlan().inRuhezeit(0))
        assertFalse(EmpfangsPlan(ruheVon = 60, ruheBis = 60).inRuhezeit(60))
    }
}
