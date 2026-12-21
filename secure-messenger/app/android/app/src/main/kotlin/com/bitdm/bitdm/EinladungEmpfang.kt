package com.bitdm.bitdm

import android.app.Activity
import android.content.Intent
import android.os.Bundle

/**
 * Nimmt einen Einladungslink an (bitdm://add/<ID>, https://bitdm.net/add#<ID>)
 * und reicht ihn an die laufende App weiter. Zeigt selbst nichts und ist
 * sofort wieder weg.
 *
 * ═══════════════════ WARUM NICHT GLEICH IN MAINACTIVITY
 *
 * Dieselbe Falle wie beim Teilen (siehe TeilenEmpfang.kt): Viele Apps oeffnen
 * einen angetippten Link aus ihrer eigenen Activity heraus, ohne
 * FLAG_ACTIVITY_NEW_TASK (etwa URLSpan.onClick in Mail-, SMS- und
 * Messenger-Apps). Android legt das Ziel dann in der AUFGABE DIESER FREMDEN
 * APP an, und singleTop greift nur, wenn MainActivity in derselben Aufgabe
 * ganz oben liegt. Hingen die VIEW-Filter an MainActivity (so bis zum
 * 21.12.2026), entstuende dort eine zweite MainActivity mit einer zweiten
 * Flutter-Maschine: zweiter Kern, zweite Verbindung zum Relay, zweimal
 * dieselbe Datenbank und dieselben Signal-Sitzungen. Und ihr onDestroy
 * raeumte die geteilten Kopien der ersten weg und kappte EmpfangsDienst.melder.
 *
 * Deshalb dieser Umweg, mit NEW_TASK, CLEAR_TOP und SINGLE_TOP wie beim
 * Teilen: Laeuft BitDM schon, kommt seine eigene Aufgabe nach vorn, und die
 * vorhandene Activity bekommt den Link in onNewIntent. Laeuft es nicht,
 * startet es gewoehnlich.
 *
 * DIE WEITERGEREICHTE ABSICHT IST MAIN/LAUNCHER, der Link steht in einem
 * Extra ([EinladungsKanal.EXTRA_LINK]) und nicht in den Daten. Sie wird zur
 * Wurzel-Absicht der Aufgabe; ein spaeterer Tipp auf das App-Symbol muss dazu
 * passen, sonst legt Android eine neue MainActivity obendrauf (Begruendung in
 * TeilenEmpfang.kt). Die Daten zaehlen bei diesem Vergleich mit, Extras nicht.
 *
 * GEDEUTET WIRD HIER NICHTS. Nur Schema und Laenge werden geprueft, mit
 * derselben Funktion wie in MainActivity ([EinladungsKanal.linkAus]), denn
 * MainActivity ist exportiert und laesst sich auch ohne diesen Umweg
 * aufrufen. Was im Link steht, prueft lib/core/einladung.dart. Hinzugefuegt
 * wird nie von selbst.
 */
class EinladungEmpfang : Activity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val link = if (savedInstanceState == null) EinladungsKanal.linkAus(intent) else null
        if (link != null) {
            val weiter = Intent(Intent.ACTION_MAIN).apply {
                addCategory(Intent.CATEGORY_LAUNCHER)
                setClass(this@EinladungEmpfang, MainActivity::class.java)
                // Nur der Link, keine fremden Extras durchreichen.
                putExtra(EinladungsKanal.EXTRA_LINK, link)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP)
            }
            try {
                startActivity(weiter)
            } catch (_: Exception) {
                // Nichts zu retten: dann kam der Link eben nicht an.
            }
        }
        finish()
    }
}
