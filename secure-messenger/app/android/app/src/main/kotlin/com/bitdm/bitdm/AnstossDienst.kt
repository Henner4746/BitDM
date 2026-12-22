package com.bitdm.bitdm

import android.content.Context
import android.os.PowerManager
import io.flutter.embedding.engine.FlutterEngine
import org.unifiedpush.android.connector.data.PushMessage
import org.unifiedpush.flutter.connector.UnifiedPushService

/**
 * Nimmt den Anstoss des Verteilers (UnifiedPush) an — mit DERSELBEN
 * Flutter-Maschine wie der Rest der App.
 *
 * Der mitgelieferte Dienst hatte zwei Luecken, beide still:
 *   - Lief der Prozess noch, aber die App war weggewischt, gab es keine
 *     Maschine mehr. Er merkt das nicht (er zaehlt nur, ob es JE eine gab),
 *     und der Anstoss ging ins Leere.
 *   - Lief der Prozess nicht, baute er eine eigene. Oeffnete jemand dann die
 *     App, gab es zwei: zweimal dieselbe Datenbank und dieselben
 *     Signal-Sitzungen. Daran zerbrechen Unterhaltungen.
 *
 * Eingetragen im Manifest anstelle des mitgelieferten.
 */
class AnstossDienst : UnifiedPushService() {

    override fun onCreate() {
        BitdmMaschine.starteImHintergrund(this)
        super.onCreate()
    }

    override fun getEngine(context: Context): FlutterEngine =
        BitdmMaschine.starteImHintergrund(context)

    /**
     * WACH BLEIBEN, bis Dart abgeholt hat. Der Verteiler weckt das Handy nur
     * fuer die Zustellung des Anstosses; danach schliefe es mitten im
     * Verbinden wieder ein, und die Nachricht laege bis zum naechsten Aufwachen.
     * Mit Frist statt mit einem Ende: der Anstoss hat keinen Rueckweg.
     */
    override fun onMessage(message: PushMessage, instance: String) {
        getSystemService(PowerManager::class.java)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "bitdm:anstoss")
            .acquire(BitdmMaschine.BLICK_HOECHSTENS_MS)
        super.onMessage(message, instance)
    }
}
