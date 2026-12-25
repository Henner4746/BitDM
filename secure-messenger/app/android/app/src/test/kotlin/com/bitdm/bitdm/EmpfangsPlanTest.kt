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
    fun `beim Weglegen faengt der Dienst an, bevor Dart es sagt`() {
        assertTrue(EmpfangsPlan(dienst = true, behalten = true).dienstBeimWeglegen())
        // Sperrt sofort, oder ist zu: hinter der Meldung staende niemand.
        assertFalse(EmpfangsPlan(dienst = true, behalten = false).dienstBeimWeglegen())
        // Anstoss: da laeuft nichts.
        assertFalse(EmpfangsPlan(dienst = false, behalten = true).dienstBeimWeglegen())
        assertFalse(EmpfangsPlan().dienstBeimWeglegen())
    }

    @Test
    fun `beim Anstoss gibt es keinen Dienst, der Wecker sichert nur ab`() {
        val p = EmpfangsPlan(minuten = 240, kaltstart = true, dienst = false)
        assertTrue(p.weckerLohnt(maschineDa = false))
        assertFalse(p.dienstVonSelbst())
    }

    @Test
    fun `nach dem Entfernen einer App nur fragen, wenn der Empfang am Anstoss haengt`() {
        val anstoss = EmpfangsPlan(minuten = 240, kaltstart = false, dienst = false)
        assertTrue(anstoss.anstossFraglich(maschineDa = true))
        // Gesperrt und beendet: ein neuer Prozess koennte nicht antworten.
        assertFalse(anstoss.anstossFraglich(maschineDa = false))
        assertTrue(anstoss.copy(kaltstart = true).anstossFraglich(maschineDa = false))
        assertFalse(anstoss.copy(minuten = 15, dienst = true).anstossFraglich(maschineDa = true))
        assertFalse(EmpfangsPlan().anstossFraglich(maschineDa = true))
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
    fun `lange im Voraus geplant kommt der Wecker trotzdem kurz nach der Zeit`() {
        val min = 60_000L
        val tag = 24 * 60 * min
        // Wie Android einen ungenauen Wecker verschieben darf: um drei Viertel
        // der Wartezeit, seit Android 12 hoechstens um eine Stunde.
        fun kommtAn(voraus: Long, verzug: Long, verschoben: Boolean): Pair<Long, Int> {
            val p = EmpfangsPlan(geplantUm = 1_000 + voraus)
            var jetzt = 1_000L
            var wecker = 0
            while (!p.geplantFaellig(jetzt)) {
                val um = p.geplantWeckerUm(jetzt, verzug)
                jetzt = um + if (verschoben) minOf((um - jetzt) * 3 / 4, verzug) else 0
                wecker++
                assertTrue("er kommt nicht an", wecker < 20)
            }
            return (jetzt - p.geplantUm) / min to wecker
        }
        for (verschoben in listOf(true, false)) {
            for (voraus in listOf(10 * min, 16 * min, 180 * min, tag, 7 * tag)) {
                for (verzug in listOf(EmpfangsPlan.STUNDE, Long.MAX_VALUE)) {
                    val (spaet, _) = kommtAn(voraus, verzug, verschoben)
                    assertTrue("$voraus/$verzug: $spaet min zu spaet", spaet <= 11)
                }
                // Und es bleiben wenige: ab Android 12 egal wie lange vorher.
                assertTrue(kommtAn(voraus, EmpfangsPlan.STUNDE, verschoben).second <= 5)
            }
            // Ohne Obergrenze auch ein Jahr im Voraus in Schritten ...
            assertTrue(kommtAn(365 * tag, Long.MAX_VALUE, verschoben).first <= 11)
            // ... sonst ein einziger, hoechstens eine Stunde zu spaet.
            val (spaet, wecker) = kommtAn(365 * tag, EmpfangsPlan.STUNDE, verschoben)
            assertEquals(1, wecker)
            assertTrue(spaet <= 60)
        }
    }

    @Test
    fun `dass sie wartet, sagt er einmal, und nach dem Oeffnen wieder`() {
        val p = EmpfangsPlan(geplantUm = 5_000, geplantHinweis = "x")
        assertTrue(p.mussGeplantesSagen())
        val gesagt = p.copy(geplantGesagt = 5_000)
        assertFalse(gesagt.mussGeplantesSagen())
        // Ein neuer Plan, waehrend BitDM zu bleibt, aendert daran nichts ...
        assertFalse(p.nach(gesagt).mussGeplantesSagen())
        // ... aber wer es offen hatte und wieder zumacht, erfaehrt es noch einmal.
        val offen = p.copy(offenJetzt = true).nach(gesagt)
        assertTrue(p.nach(offen).mussGeplantesSagen())
        // Eine andere geplante Zeit ist eine andere Sache.
        assertTrue(p.copy(geplantUm = 6_000).nach(gesagt).mussGeplantesSagen())
        // Ohne Text (keine Identitaet) sagt er nie etwas.
        assertFalse(EmpfangsPlan(geplantUm = 5_000).mussGeplantesSagen())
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
