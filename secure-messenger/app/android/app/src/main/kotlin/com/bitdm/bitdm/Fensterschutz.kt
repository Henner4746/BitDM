package com.bitdm.bitdm

import android.app.Activity
import android.os.Build
import android.view.WindowManager

/**
 * Was ausserhalb der App von ihr zu sehen ist: Screenshots und das Bild in
 * der Uebersicht der zuletzt genutzten Apps.
 *
 * ZWEI SCHALTER, WEIL ES ZWEI FRAGEN SIND. Bis 22.12.2026 gab es nur
 * FLAG_SECURE fuer beides. Wer Screenshots erlaubte, erlaubte damit auch, dass
 * die Uebersicht den letzten Chat zeigt — auch wenn BitDM laengst gesperrt
 * war und der Sperrbildschirm genau davor schuetzen sollte.
 *
 * AB ANDROID 13 kann das System das Bild der Uebersicht einzeln weglassen.
 * DARUNTER bekommt das Fenster FLAG_SECURE erst beim Weglegen und verliert es
 * beim Zurueckkommen wieder: solange die App vorn ist, bleibt ein erlaubter
 * Screenshot erlaubt.
 */
class Fensterschutz(private val activity: Activity) {

    // Beide AN, bis Dart etwas anderes sagt: das erste Bild entsteht, bevor
    // Dart laeuft.
    private var ohneScreenshots = true
    private var ohneVorschau = true

    /** Ob die App gerade weggelegt ist. */
    private var weggelegt = false

    fun setzeScreenshotSperre(an: Boolean) {
        ohneScreenshots = an
        wendeAn()
    }

    fun setzeVorschauSperre(an: Boolean) {
        ohneVorschau = an
        wendeAn()
    }

    fun beimWeglegen() {
        // Neben einer zweiten App bleibt BitDM zu sehen und zu benutzen.
        weggelegt = !activity.isInMultiWindowMode
        wendeAn()
    }

    fun beimZurueckkommen() {
        weggelegt = false
        wendeAn()
    }

    fun wendeAn() {
        val einzeln = Build.VERSION.SDK_INT >= 33
        if (Build.VERSION.SDK_INT >= 33) {
            activity.setRecentsScreenshotEnabled(!ohneVorschau)
        }
        val geschuetzt = ohneScreenshots || (weggelegt && ohneVorschau && !einzeln)
        if (geschuetzt) {
            activity.window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            activity.window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }
}
