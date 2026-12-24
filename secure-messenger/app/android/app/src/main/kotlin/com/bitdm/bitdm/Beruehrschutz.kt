package com.bitdm.bitdm

import android.view.MotionEvent

/**
 * Tipps, waehrend das Fenster einer anderen App ueber BitDM liegt.
 *
 * Wer nicht sieht, worauf er tippt, soll nichts ausloesen. Ab Android 12
 * verwirft das System solche Tipps selbst; darunter macht es das nur auf Wunsch
 * (View.filterTouchesWhenObscured) — und dann STUMM. Mit einem Blaufilter oder
 * einer Bedienhilfe saehe BitDM einfach kaputt aus. Deshalb hier und mit einem
 * Satz dazu (MainActivity.dispatchTouchEvent).
 *
 * ENTSCHIEDEN WIRD BEIM AUFSETZEN DES FINGERS und fuer die ganze Beruehrung:
 * eine halbe liesse Flutter auf das Loslassen warten.
 */
class Beruehrschutz(private val android: Int) {

    private var verworfen = false

    /** Ob BitDM dieses Ereignis bekommt. */
    fun nimm(aktion: Int, merkmale: Int): Boolean {
        if (aktion == MotionEvent.ACTION_DOWN) {
            verworfen = android < 31 &&
                merkmale and MotionEvent.FLAG_WINDOW_IS_OBSCURED != 0
        }
        return !verworfen
    }
}
