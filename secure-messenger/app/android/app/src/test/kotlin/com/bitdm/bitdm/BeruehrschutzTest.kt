package com.bitdm.bitdm

import android.view.MotionEvent
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

/** Liegt ein fremdes Fenster darueber, loest ein Tipp nichts aus. */
class BeruehrschutzTest {

    private val verdeckt = MotionEvent.FLAG_WINDOW_IS_OBSCURED

    @Test
    fun `frei geht alles durch`() {
        val b = Beruehrschutz(28)
        assertTrue(b.nimm(MotionEvent.ACTION_DOWN, 0))
        assertTrue(b.nimm(MotionEvent.ACTION_UP, 0))
    }

    @Test
    fun `verdeckt gilt fuer die ganze Beruehrung und nur fuer sie`() {
        val b = Beruehrschutz(30)
        assertFalse(b.nimm(MotionEvent.ACTION_DOWN, verdeckt))
        assertFalse(b.nimm(MotionEvent.ACTION_MOVE, 0))
        assertFalse(b.nimm(MotionEvent.ACTION_UP, 0))
        assertTrue(b.nimm(MotionEvent.ACTION_DOWN, 0))
    }

    @Test
    fun `eine angefangene Beruehrung geht zu Ende`() {
        val b = Beruehrschutz(30)
        assertTrue(b.nimm(MotionEvent.ACTION_DOWN, 0))
        assertTrue(b.nimm(MotionEvent.ACTION_MOVE, verdeckt))
        assertTrue(b.nimm(MotionEvent.ACTION_UP, verdeckt))
    }

    @Test
    fun `ab Android 12 entscheidet das System`() {
        assertTrue(Beruehrschutz(31).nimm(MotionEvent.ACTION_DOWN, verdeckt))
    }
}
