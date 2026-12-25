package com.bitdm.bitdm

import android.content.ComponentName
import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Setzt FLAG_SECURE fuer das Fenster.
 *
 * Die Einstellung "Screenshots blockieren" gab es in der Oberflaeche schon
 * lange — sie tat nur nichts. Ein Schalter, der Sicherheit verspricht und
 * keine liefert, ist schlimmer als gar keiner: jemand macht in dem Glauben
 * etwas, das er sonst nicht machen wuerde.
 *
 * WARUM FlutterFragmentActivity UND NICHT FlutterActivity
 * androidx.biometric verlangt eine FragmentActivity — es haengt seinen Dialog
 * als Fragment ein. FlutterActivity ist keine. Ohne diesen Wechsel gaebe es
 * keinen Anmeldedialog, und beim Antippen passierte nichts. Genau so war es
 * am 25.07.2026.
 *
 * FLAG_SECURE bewirkt dreierlei:
 *   - Screenshots und Bildschirmaufnahmen verweigert das System
 *   - in der Uebersicht zuletzt genutzter Apps erscheint statt des Inhalts
 *     eine leere Flaeche
 *   - die App laesst sich nicht auf einen externen Bildschirm spiegeln
 *
 * EHRLICH DAZUGESAGT, und die Oberflaeche sagt es auch: es hindert niemanden
 * daran, mit einem zweiten Telefon den Bildschirm abzufotografieren. Es
 * schuetzt gegen Software auf DIESEM Geraet, nicht gegen die Person davor —
 * und schon gar nicht gegen die Gegenstelle, die mitschreiben kann, was sie
 * will.
 */
class MainActivity : FlutterFragmentActivity() {

    private val kanal = "bitdm/fenster"

    // Screenshots und das Bild in der App-Uebersicht, siehe Fensterschutz.kt.
    private val schutz = Fensterschutz(this)

    private var sprache: SprachKanal? = null
    private var schluesselfach: SchluesselfachKanal? = null
    /**
     * Was andere Apps an BitDM teilen. Siehe TeilenKanal.kt und TeilenEmpfang.kt.
     *
     * LAZY UND NICHT ERST IN configureFlutterEngine: FlutterFragmentActivity
     * haengt ihr Fragment mit einem asynchronen commit() ein, die Maschine
     * entsteht also erst NACH onCreate. Die Absicht aus onCreate muss aber
     * schon angenommen werden — sonst ginge ein Teilen bei geschlossener App
     * verloren.
     */
    private val teilen by lazy { TeilenKanal(this, ersterStart = !BitdmMaschine.laeuft) }
    // Einladungslinks (bitdm://add/<ID>), siehe EinladungsKanal.kt und
    // EinladungEmpfang.kt.
    private val einladung = EinladungsKanal()

    /**
     * Die Antwort des Dateiwaehlers.
     *
     * Ueber onActivityResult und NICHT ueber registerForActivityResult: das
     * muesste vor onStart angemeldet werden, und der Aufruf kommt spaeter —
     * naemlich dann, wenn jemand auf das Pluszeichen tippt.
     */
    @Deprecated("onActivityResult ist abgeloest, passt hier aber zum Ablauf")
    override fun onActivityResult(anfrage: Int, ergebnis: Int, daten: Intent?) {
        super.onActivityResult(anfrage, ergebnis, daten)
        if (anfrage == DateiKanal.ANFRAGE_WAEHLEN) {
            BitdmMaschine.dateien?.antwort(ergebnis, daten)
        }
        if (anfrage == DateiKanal.ANFRAGE_SPEICHERN) {
            BitdmMaschine.dateien?.gespeichert(ergebnis, daten)
        }
    }

    /**
     * Der Rueckweg der Rechteabfrage.
     *
     * Ohne ihn bleibt der Aufruf in Dart FUER IMMER haengen: `fordereRechte`
     * gibt ein Future zurueck, das nur hier aufgeloest wird. Die Oberflaeche
     * saehe dann dauerhaft "wird gefragt", waehrend der Dialog laengst
     * weggetippt ist.
     */
    override fun onRequestPermissionsResult(
        nummer: Int, rechte: Array<out String>, ergebnisse: IntArray
    ) {
        if (BitdmMaschine.nahfunk?.rechteAntwort(nummer, ergebnisse) == true) return
        if (sprache?.rechteAntwort(nummer, ergebnisse) == true) return
        super.onRequestPermissionsResult(nummer, rechte, ergebnisse)
    }

    /** Der Empfangsdienst wurde in [onPause] gestartet, nicht von Dart. */
    private var dienstVorweg = false

    /**
     * DER EMPFANGSDIENST STARTET HIER UND NICHT ERST AUF ZURUF VON DART.
     *
     * Wer BitDM offen hat, in die App-Uebersicht geht und es gleich
     * wegwischt, dem beendet Android rund 100 ms nach onStop den Prozess —
     * ausser es laeuft schon ein Vordergrunddienst. Bis Dart "paused" bekam
     * und zurueckrief, war es oft zu spaet: in der Haelfte der Versuche war
     * BitDM danach ganz tot, auch bei "Staendig" (Nachttest r3, 22.12.2026).
     *
     * Dart ruft beim Weglegen trotzdem an und erneuert dann nur den Text.
     * War es nur ein Dialog, kommt gleich [onResume] und beendet ihn wieder.
     */
    override fun onPause() {
        schutz.beimWeglegen()
        super.onPause()
        if (isChangingConfigurations) return
        val plan = EmpfangsPlan.lies(this)
        if (plan.dienstBeimWeglegen()) {
            dienstVorweg = EmpfangsDienst.starte(this, plan.titel, plan.text)
        }
    }

    override fun onResume() {
        super.onResume()
        schutz.beimZurueckkommen()
        if (dienstVorweg) {
            dienstVorweg = false
            EmpfangsDienst.stoppe()
        }
    }

    override fun onStop() {
        super.onStop()
        // Nicht mehr sichtbar: das Mikrofon aus. Siehe SprachKanal.beimVerlassen.
        sprache?.beimVerlassen()
    }

    /**
     * DIE MASCHINE KOMMT AUS DEM ZWISCHENSPEICHER DES PROZESSES.
     *
     * Ueber die Kennung und nicht ueber provideFlutterEngine: nur bei einer
     * hinterlegten Maschine laesst Flutter sie am Leben, wenn das Fragment
     * geht. Bei provideFlutterEngine zerstoert es sie trotzdem.
     */
    override fun getCachedEngineId(): String = BitdmMaschine.KENNUNG

    /** Nie von einem Extra abhaengig: diese Activity ist exportiert. */
    override fun shouldDestroyEngineWithHost(): Boolean = false

    /**
     * Ob Dart weiterlebt, wenn diese Activity geht. Baut Android sie nur neu,
     * kommt gleich die naechste. Und gehoert die Maschine schon einer anderen,
     * geht sie uns nichts an.
     */
    private fun maschineBleibt() = isChangingConfigurations ||
        !BitdmMaschine.frei(this) || EmpfangsPlan.lies(this).behalten

    override fun onDestroy() {
        val bleibt = maschineBleibt()
        // Geteilte Bilder, die nicht verschickt wurden, bleiben nicht liegen.
        if (bleibt) teilen.loese() else teilen.raeumeAuf()
        super.onDestroy()
        if (!bleibt) BitdmMaschine.beende()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        // VOR dem ersten Zeichnen setzen, nicht erst wenn Dart hochgefahren
        // ist. Sonst waere das allererste Bild — und damit die Vorschau in der
        // App-Uebersicht — ungeschuetzt. Wer die Sperre nicht will, schaltet
        // sie danach ab; die andere Richtung liesse sich nicht nachholen.
        schutz.wendeAn()
        // Die Maschine muss hinterlegt sein, BEVOR das Fragment sie sucht.
        BitdmMaschine.hole(this)
        // NULL UND NICHT savedInstanceState: darin steckt das alte
        // Flutter-Fragment samt der Angabe, woher seine Maschine kommt. Nach
        // einem Update von 2.2.0 heisst die "eigene" — und dann gaebe es zwei.
        // Verloren geht nichts: BitDM legt dort nichts ab.
        super.onCreate(null)
        // Der Einladungslink, mit dem die App gestartet wurde. NUR beim
        // ersten Aufbau: baut Android die Activity neu auf, traegt sie noch
        // den alten Intent, und der Link ist laengst angekommen.
        if (savedInstanceState == null) einladung.nimm(intent)
        // Gestartet durch Teilen (TeilenEmpfang.kt). NICHT bei einem
        // wiederhergestellten Zustand: dann ist es dieselbe Absicht wie beim
        // ersten Mal, und das Geteilte kaeme doppelt.
        if (savedInstanceState == null) teilen.nimm(intent)
    }

    /**
     * Ein Einladungslink oder ein Teilen, waehrend die App schon laeuft
     * (launchMode singleTop: dieselbe Activity bekommt den neuen Intent;
     * EinladungEmpfang und TeilenEmpfang starten mit SINGLE_TOP, also kommt
     * die Absicht hier an und nicht in onCreate). Jeder Kanal nimmt nur seine
     * eigene Absicht: der Einladungskanal die MAIN-Absicht mit dem Link von
     * EinladungEmpfang (oder ein ACTION_VIEW, falls jemand MainActivity
     * direkt aufruft), der Teilenkanal die markierte MAIN-Absicht von
     * TeilenEmpfang.
     */
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        einladung.nimm(intent)
        teilen.nimm(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // HIER NUR, WAS DIE ACTIVITY BRAUCHT. Alles andere haengt an der
        // Maschine und lebt so lange wie sie (BitdmMaschine.verbinde).
        BitdmMaschine.haengeAn(this)

        // DIESER bekommt die Activity und NICHT den Application-Context. Ein
        // Anmeldedialog braucht sie; ohne sie erscheint auf manchen Geraeten
        // gar keiner, und beim Antippen passiert nichts. Siehe
        // SchluesselfachKanal.kt.
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger, SchluesselfachKanal.KANAL)
            .setMethodCallHandler(SchluesselfachKanal(this).also { schluesselfach = it })

        // Einladungslinks. Dart holt den Link vom Start selbst ab ("holeLink"),
        // auch wenn er schon in onCreate kam, bevor es diesen Kanal gab.
        einladung.verbinde(flutterEngine.dartExecutor.binaryMessenger)

        // Teilen aus anderen Apps. Mit der Activity, weil die Freigabe fuer
        // die geteilten Bilder an ihr haengt und mit ihr endet.
        teilen.kanal = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, TeilenKanal.KANAL)
            .also { it.setMethodCallHandler(teilen) }

        // Sprachnachrichten. Die Activity, weil die Rechteabfrage fuer das
        // Mikrofon einen Dialog braucht. Siehe SprachKanal.kt.
        sprache = SprachKanal(this, ersterStart = !BitdmMaschine.laeuft)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SprachKanal.KANAL)
            .setMethodCallHandler(sprache)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, kanal)
            .setMethodCallHandler { aufruf, ergebnis ->
                when (aufruf.method) {
                    "setzeScreenshotSperre" -> {
                        val an = aufruf.argument<Boolean>("an") ?: true
                        runOnUiThread { schutz.setzeScreenshotSperre(an) }
                        ergebnis.success(true)
                    }
                    // Kein Bild in der App-Uebersicht, auch wenn Screenshots
                    // erlaubt sind (AppState.vorschauVerbergen).
                    "setzeVorschauSperre" -> {
                        val an = aufruf.argument<Boolean>("an") ?: true
                        runOnUiThread { schutz.setzeVorschauSperre(an) }
                        ergebnis.success(true)
                    }
                    // Reicht Text an den Teilen-Dialog des Systems weiter.
                    //
                    // Der Knopf "Teilen" bei der eigenen Adresse hatte bis zum
                    // 25.07.2026 ein leeres onTap — er sah aus wie ein Knopf,
                    // liess sich druecken und tat nichts.
                    //
                    // Ueber den Systemdialog und NICHT ueber ein Paket: es
                    // geht um einen einzigen Intent, und die Adresse ist
                    // ohnehin oeffentlich. Eine Abhaengigkeit dafuer waere
                    // mehr Angriffsflaeche als Nutzen.
                    // Die Akzentfarbe des Systems — fuer das Thema "Material".
                    // Ab Android 12 leitet das System sie aus dem Hintergrund-
                    // bild ab (Material You). Darunter gibt es keine, und die
                    // App nimmt ihre eigene Grundfarbe. Kein Paket dafuer: es
                    // ist eine Zeile, und jede Abhaengigkeit ist Angriffsflaeche.
                    "systemAkzent" -> {
                        if (android.os.Build.VERSION.SDK_INT >= 31) {
                            ergebnis.success(getColor(android.R.color.system_accent1_500))
                        } else {
                            ergebnis.success(null)
                        }
                    }
                    "teile" -> {
                        val text = aufruf.argument<String>("text")
                        if (text.isNullOrEmpty()) {
                            ergebnis.success(false)
                        } else {
                            val absicht = Intent(Intent.ACTION_SEND).apply {
                                type = "text/plain"
                                putExtra(Intent.EXTRA_TEXT, text)
                            }
                            // BitDM selbst nicht anbieten: seit es Geteiltes
                            // annimmt (TeilenEmpfang), stuende es sonst in
                            // seiner eigenen Auswahl.
                            startActivity(Intent.createChooser(
                                absicht, aufruf.argument<String>("titel")).apply {
                                putExtra(Intent.EXTRA_EXCLUDE_COMPONENTS, arrayOf(
                                    ComponentName(this@MainActivity, TeilenEmpfang::class.java)))
                            })
                            ergebnis.success(true)
                        }
                    }

                    // Ab Android 13 zeigt das System nach dem Kopieren selbst
                    // eine Vorschau (Fenster.zeigtKopiertes).
                    "zeigtKopiertes" ->
                        ergebnis.success(android.os.Build.VERSION.SDK_INT >= 33)

                    // Fuer das Thema "Glas" (lib/core/glas_stand_eigen.dart).
                    "hoherKontrast" -> ergebnis.success(Kontrast.hoch(this))

                    // Der Name einer Push-App, fuer die Auswahl zwischen mehreren.
                    "appName" -> ergebnis.success(try {
                        aufruf.argument<String>("paket")?.let {
                            packageManager.getApplicationLabel(
                                packageManager.getApplicationInfo(it, 0)).toString()
                        }
                    } catch (e: Exception) {
                        null
                    })

                    // Oeffnet eine andere App, wenn sie da ist.
                    //
                    // Fuer die Anleitung zum Anstoss-Verteiler: "ntfy oeffnen"
                    // als Knopf statt als Satz. Ein Link in den App-Laden
                    // hilft nicht, wenn die App schon installiert ist — und
                    // genau dann braucht man sie.
                    //
                    // Gibt false zurueck, statt zu werfen: dass eine fremde
                    // App fehlt, ist kein Fehler, sondern eine Antwort.
                    "oeffneApp" -> {
                        val paket = aufruf.argument<String>("paket")
                        val absicht = paket?.let {
                            packageManager.getLaunchIntentForPackage(it)
                        }
                        if (absicht == null) {
                            ergebnis.success(false)
                        } else {
                            startActivity(absicht)
                            ergebnis.success(true)
                        }
                    }
                    // Die Akku-Einstellungen fuer BitDM. Hersteller (Xiaomi,
                    // Samsung u. a.) beenden Apps im Hintergrund; erlauben kann
                    // das nur der Mensch dort. Kein Berechtigungseintrag noetig:
                    // die Liste der Akku-Optimierung oeffnet sich ohne, und der
                    // Zweitweg ist die Seite "App-Info".
                    "oeffneAkkuEinstellungen" -> {
                        val ok = try {
                            startActivity(Intent(
                                android.provider.Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                            true
                        } catch (e: Exception) {
                            try {
                                startActivity(Intent(
                                    android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                    android.net.Uri.parse("package:$packageName")))
                                true
                            } catch (e2: Exception) {
                                false
                            }
                        }
                        ergebnis.success(ok)
                    }
                    else -> ergebnis.notImplemented()
                }
            }

        // ZULETZT. Dart fragt schon beim Hochfahren nach einem Einladungslink
        // und nach Geteiltem; liefe es vorher los, fragte es ins Leere.
        // Laeuft es schon (die App war nur zu), geschieht hier nichts.
        BitdmMaschine.starteMitBildschirm(this)
    }

    /**
     * Die Activity laesst die Maschine los. Was an ihr hing, wird beantwortet
     * und abgemeldet: die Maschine lebt weiter, und ein Kanal mit einer toten
     * Activity dahinter hielte sie im Speicher fest.
     */
    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        super.cleanUpFlutterEngine(flutterEngine)
        val bleibt = maschineBleibt()
        BitdmMaschine.loese(this)
        schluesselfach?.loese()
        schluesselfach = null
        // Eine laufende Aufnahme darf das Schliessen nicht ueberleben.
        sprache?.raeumeAuf(dartBleibt = bleibt)
        sprache = null
        einladung.loese()
        val bote = flutterEngine.dartExecutor.binaryMessenger
        for (name in listOf(SchluesselfachKanal.KANAL, SprachKanal.KANAL,
                EinladungsKanal.KANAL, TeilenKanal.KANAL, kanal)) {
            bote.setMessageHandler(name, null)
        }
    }
}
