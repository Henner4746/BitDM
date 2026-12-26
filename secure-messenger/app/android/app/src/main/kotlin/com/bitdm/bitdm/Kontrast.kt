package com.bitdm.bitdm

import android.app.UiModeManager
import android.content.Context
import android.os.Build
import android.provider.Settings

/**
 * Ob in den Bedienungshilfen von Android mehr Kontrast eingestellt ist. Flutter gibt das unter
 * Android nicht weiter. Gefragt wird nur fuer das Thema "Glas"; dann ist es deckend.
 */
internal object Kontrast {

    /** Android 14: Farbkontrast, 0 ist normal, 0,5 mittel, 1 hoch. */
    private const val AB = 0.5f

    fun hoch(context: Context): Boolean {
        if (Build.VERSION.SDK_INT >= 34) {
            val modus = context.getSystemService(UiModeManager::class.java)
            if (modus != null && modus.contrast >= AB) return true
        }
        // "Text mit hohem Kontrast". Der Name steht in keiner oeffentlichen Liste; wo er sich
        // nicht lesen laesst, gilt nein.
        return try {
            Settings.Secure.getInt(context.contentResolver, "high_text_contrast_enabled", 0) == 1
        } catch (_: SecurityException) {
            false
        }
    }
}
