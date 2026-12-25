package com.bitdm.bitdm

import android.app.Activity
import android.content.ClipData
import android.content.Intent
import android.os.Bundle

/**
 * Nimmt an, was eine andere App an BitDM teilt, und reicht es an die laufende
 * App weiter. Zeigt selbst nichts und ist sofort wieder weg.
 *
 * ═══════════════════ WARUM NICHT GLEICH IN MAINACTIVITY (die Falle dabei)
 *
 * Android startet das Ziel eines Teilens in der AUFGABE DER TEILENDEN APP —
 * so oeffnet sich etwa ein Mail-Entwurf "in" der Galerie. Haette MainActivity
 * die intent-filter, entstuende dort eine ZWEITE MainActivity mit einer
 * zweiten Flutter-Maschine: zweiter Kern, zweite Verbindung zum Relay, und
 * zwei Stellen, die dieselbe verschluesselte Datenbank und dieselben
 * Signal-Sitzungen fortschreiben. Das kann Sitzungen zerbrechen.
 *
 * Deshalb dieser Umweg. Er startet MainActivity mit NEW_TASK, CLEAR_TOP und
 * SINGLE_TOP: Laeuft BitDM schon, kommt seine eigene Aufgabe nach vorn und
 * die vorhandene Activity bekommt die Absicht in onNewIntent (CLEAR_TOP
 * schliesst dabei einen offenen Dateiwaehler darueber; sonst entstuende auch
 * hier eine zweite Activity obendrauf). Laeuft BitDM nicht, startet es
 * gewoehnlich.
 *
 * ═══════════════════ WARUM DIE WEITERGEREICHTE ABSICHT MAIN/LAUNCHER IST
 *
 * Sie wird zur Wurzel-Absicht der Aufgabe (beim Kaltstart, und bei
 * onNewIntent ersetzt Android die Wurzel-Absicht ebenfalls). Tippt man
 * spaeter auf das App-Symbol, vergleicht Android die Absicht des Startbild-
 * schirms mit dieser Wurzel. Waere sie ein ACTION_SEND, passten beide nicht
 * zusammen — und liegt dann gerade etwas ueber MainActivity (der
 * Dateiwaehler), legt Android eine NEUE MainActivity obendrauf. Genau die
 * zweite Maschine, die dieser Umweg vermeiden soll. Mit MAIN/LAUNCHER sind
 * beide fuer Android dieselbe Absicht (Extras zaehlen dabei nicht).
 *
 * Die Freigabe fuer die Bilder reicht er mit FLAG_GRANT_READ_URI_PERMISSION
 * weiter; kopiert wird erst in MainActivity ([TeilenKanal.nimm]), deren
 * Freigabe so lange haelt wie sie selbst.
 *
 * Geprueft wird hier UND dort mit derselben Funktion ([TeilenKanal.lies]):
 * MainActivity ist exportiert und laesst sich auch ohne diesen Umweg
 * aufrufen.
 */
class TeilenEmpfang : Activity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val auszug = if (savedInstanceState == null) TeilenKanal.lies(intent, this) else null
        if (auszug != null) {
            val weiter = Intent(Intent.ACTION_MAIN).apply {
                addCategory(Intent.CATEGORY_LAUNCHER)
                setClass(this@TeilenEmpfang, MainActivity::class.java)
                // Nur, was BitDM wirklich nimmt — keine fremden Extras durchreichen.
                putExtra(TeilenKanal.EXTRA_WEITERGEREICHT, true)
                putExtra(TeilenKanal.EXTRA_ABGELEHNT, auszug.abgelehnt)
                putExtra(TeilenKanal.EXTRA_GEKUERZT, auszug.gekuerzt)
                auszug.text?.let { putExtra(Intent.EXTRA_TEXT, it) }
                if (auszug.bilder.isNotEmpty()) {
                    putParcelableArrayListExtra(Intent.EXTRA_STREAM, ArrayList(auszug.bilder))
                    // Die Freigabe haengt an der ClipData, nicht an den Extras.
                    val clip = ClipData.newRawUri("", auszug.bilder[0])
                    for (uri in auszug.bilder.drop(1)) clip.addItem(ClipData.Item(uri))
                    clipData = clip
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP)
            }
            try {
                startActivity(weiter)
            } catch (_: Exception) {
                // Meist fehlt die Leseerlaubnis fuer ein Bild (die teilende
                // App hat sie nicht mitgegeben): Android verweigert dann den
                // Start mit SecurityException. Still bleiben hiesse, der
                // Mensch tippt auf BitDM und es passiert nichts. Darum ohne
                // die Bilder weiter, sie zaehlen als nicht uebernommen — die
                // App sagt es dann (Android-Probe, 21.12.2026).
                if (auszug.bilder.isNotEmpty()) {
                    weiter.removeExtra(Intent.EXTRA_STREAM)
                    weiter.clipData = null
                    weiter.flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP
                    weiter.putExtra(TeilenKanal.EXTRA_ABGELEHNT,
                        auszug.abgelehnt + auszug.bilder.size)
                    try {
                        startActivity(weiter)
                    } catch (_: Exception) {
                        // Dann kam das Teilen wirklich nicht an.
                    }
                }
            }
        }
        finish()
    }
}
