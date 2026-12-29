package com.bitdm.bitdm

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec

/**
 * Die EINE Flutter-Maschine dieses Prozesses — mit oder ohne Bildschirm.
 *
 * WARUM ES SIE GIBT. Bis 22.12.2026 gehoerte die Maschine der Activity und
 * starb mit ihr: "Zurueck" auf der Chatliste oder Wegwischen, und Dart war
 * weg — die Verbindung, der Zeitgeber, alles. Der Vordergrunddienst lief
 * weiter und zeigte "Empfangsbereit", hinter dem nichts mehr stand. Drei Mal
 * im Nachttest gesehen; Nachrichten kamen erst beim naechsten Oeffnen.
 *
 * Jetzt haelt sie der Prozess. Die Activity haengt sich nur an und wieder ab,
 * und Dienst, Wecker und Anstoss benutzen dieselbe.
 *
 * NUR EINE, UND DAS IST DER WICHTIGSTE SATZ HIER: zwei Maschinen waeren zwei
 * Kerne auf derselben Datenbank und denselben Signal-Sitzungen. Wer eine
 * braucht, holt sie hier und baut keine eigene.
 *
 * ALLES HIER LAEUFT AUF DEM HAUPTFADEN: Activity, Dienst und Empfaenger
 * melden sich dort, und eine FlutterEngine verlangt es.
 */
object BitdmMaschine {

    /** Unter diesem Namen findet FlutterFragmentActivity sie. */
    const val KENNUNG = "bitdm"

    /** Steht in den Startargumenten von Dart, wenn niemand hinsieht. */
    const val HINTERGRUND = "--bitdm-hintergrund"

    /**
     * Wie lange ein Blick dauern darf. Unter der Minute, nach der Android
     * einen Empfaenger fuer haengengeblieben haelt.
     */
    const val BLICK_HOECHSTENS_MS = 45_000L

    private val hauptfaden = Handler(Looper.getMainLooper())

    private var maschine: FlutterEngine? = null
    private var anwendung: Context? = null

    // Was keine Activity braucht, haengt an der Maschine und lebt mit ihr.
    private var krypto: KryptoKanal? = null
    private var usb: UsbHidKanal? = null
    private var empfang: MethodChannel? = null
    private var update: MethodChannel? = null
    var nahfunk: NahfunkKanal? = null
        private set
    var dateien: DateiKanal? = null
        private set

    /** Wer sie gerade zeigt. Von [loese] wieder genullt — kein Leck. */
    private var traeger: Activity? = null

    val da: Boolean get() = maschine != null

    /** Ob gerade ein Fenster offen ist. */
    val gezeigt: Boolean get() = traeger != null

    /** Ob Dart schon laeuft. */
    val laeuft: Boolean get() = maschine?.dartExecutor?.isExecutingDart == true

    /** Holt die Maschine, baut sie bei Bedarf. Dart laeuft danach noch nicht. */
    fun hole(context: Context): FlutterEngine {
        maschine?.let { return it }
        val app = context.applicationContext
        val neu = FlutterEngine(app)
        anwendung = app
        maschine = neu
        verbinde(app, neu)
        FlutterEngineCache.getInstance().put(KENNUNG, neu)
        return neu
    }

    /**
     * Startet Dart, falls es noch nicht laeuft. Laeuft es schon, bleibt es,
     * wie es ist: main() darf je Maschine nur einmal beginnen.
     */
    private fun laufeAn(m: FlutterEngine, argumente: List<String>) {
        if (m.dartExecutor.isExecutingDart) return
        // VORHER die Sprache: ohne Bildschirm schickt sie sonst niemand, und
        // die Meldungen kaemen auf Englisch.
        anwendung?.let {
            m.localizationPlugin.sendLocalesToFlutter(it.resources.configuration)
        }
        m.dartExecutor.executeDartEntrypoint(
            DartExecutor.DartEntrypoint.createDefault(), argumente)
    }

    /** Fuer MainActivity, sobald ihre Kanaele stehen. */
    fun starteMitBildschirm(context: Context) = laufeAn(hole(context), emptyList())

    /** Fuer Dienst, Wecker und Anstoss. */
    fun starteImHintergrund(context: Context): FlutterEngine =
        hole(context).also { laufeAn(it, listOf(HINTERGRUND)) }

    /** Die Activity [a] zeigt die Maschine jetzt. */
    fun haengeAn(a: Activity) {
        traeger = a
        nahfunk?.activity = a
        dateien?.traeger = a
    }

    /**
     * Die Activity [a] zeigt sie nicht mehr. Offene Dialoge werden
     * beantwortet: ihr Ergebnis kommt nie mehr an, und Dart wartete sonst fuer
     * immer — anders als frueher lebt es ja weiter.
     */
    fun loese(a: Activity) {
        if (traeger !== a) return
        traeger = null
        nahfunk?.activity = null
        dateien?.traeger = null
    }

    /** Ob [a] die ist, die sie zeigt oder zuletzt gezeigt hat. */
    fun frei(a: Activity): Boolean = traeger == null || traeger === a

    /**
     * Beendet die Maschine: der Empfang im Hintergrund ist aus, oder die App
     * ist zu und sperrt sofort. Dann bleibt nichts zurueck, wie frueher.
     */
    fun beende() {
        val m = maschine ?: return
        maschine = null
        empfang?.setMethodCallHandler(null)
        empfang = null
        update?.setMethodCallHandler(null)
        update = null
        dateien?.raeumeAuf()
        dateien = null
        // Aufnahmen, die als Karte auf "Jetzt senden" warteten: mit Dart geht
        // auch die Karte, und der Ton laege sonst unverschluesselt da
        // (SprachKanal.raeumeAuf).
        anwendung?.let { app ->
            java.io.File(app.filesDir, "sprache").listFiles()?.forEach {
                if (it.name.startsWith("aufnahme-")) it.delete()
            }
        }
        // Der Rechenfaden der Verschluesselung. Er haelt den Prozess nicht
        // auf, waere aber bei jeder neuen Maschine ein Leck.
        krypto?.raeumeAuf()
        krypto = null
        // Der Stick. Ohne das bleibt die USB-Schnittstelle beansprucht, und
        // beim naechsten Start meldet das Oeffnen, sie sei belegt — von der
        // eigenen App, die es nicht mehr gibt.
        usb?.schliesseAlles()
        usb = null
        // Werbung, Suche und der GATT-Dienst laufen im Bluetooth-Stapel des
        // Systems weiter, wenn man sie nicht abmeldet — die App ist dann weg
        // und das Telefon funkt trotzdem. Das kostet Akku und verraet
        // Anwesenheit, ohne dass irgendjemand etwas davon hat.
        nahfunk?.raeumeAuf()
        nahfunk = null
        FlutterEngineCache.getInstance().remove(KENNUNG)
        m.destroy()
    }

    /** Sagt Dart etwas ueber "bitdm/empfang". Ohne Maschine passiert nichts. */
    fun sage(was: String, grund: String? = null) {
        try {
            empfang?.invokeMethod(was, grund)
        } catch (_: Exception) {
            // Die Maschine geht gerade zu.
        }
    }

    /** Android hat die neue Fassung nicht angenommen (UpdateEmpfang). */
    fun updateGescheitert() {
        try {
            update?.invokeMethod("gescheitert", null)
        } catch (_: Exception) {
            // Die Maschine geht gerade zu.
        }
    }

    /**
     * Laesst Dart nach Nachrichten sehen und ruft [fertig] genau einmal,
     * spaetestens nach [BLICK_HOECHSTENS_MS].
     *
     * Laeuft Dart noch nicht, startet es hier; Flutter hebt die eine
     * Nachricht auf, bis die Gegenseite horcht.
     */
    fun blicke(context: Context, fertig: () -> Unit) {
        var offen = true
        lateinit var frist: Runnable
        val einmal = {
            if (offen) {
                offen = false
                hauptfaden.removeCallbacks(frist)
                fertig()
            }
        }
        frist = Runnable { einmal() }
        hauptfaden.postDelayed(frist, BLICK_HOECHSTENS_MS)
        try {
            starteImHintergrund(context)
            val kanal = empfang
            if (kanal == null) {
                einmal()
                return
            }
            kanal.invokeMethod("blick", null, object : MethodChannel.Result {
                override fun success(r: Any?) = einmal()
                override fun error(c: String, m: String?, d: Any?) = einmal()
                override fun notImplemented() = einmal()
            })
        } catch (_: Exception) {
            einmal()
        }
    }

    // ═══════════════════════════════════════════════════════════════ Kanaele

    private fun verbinde(app: Context, m: FlutterEngine) {
        val bote = m.dartExecutor.binaryMessenger

        // AUF EINER EIGENEN WARTESCHLANGE, nicht auf dem Haupt-Thread.
        //
        // `lies` wartet mit bulkTransfer bis zu fuenf Sekunden auf eine
        // Antwort des Sticks. Beruehrt der Nutzer ihn nicht oder zieht ihn
        // ab, laeuft diese Frist ganz ab — auf dem Haupt-Thread sind das
        // fuenf Sekunden Stillstand am Stueck, und Android zeigt "BitDM
        // reagiert nicht". Beim Einrichten eines Sticks passiert das zweimal
        // hintereinander.
        //
        // makeBackgroundTaskQueue liefert eine SERIELLE Warteschlange. Das
        // ist keine Nebensache: mit einem Stick spielt man Frage und Antwort,
        // und zwei gleichzeitige bulkTransfer auf demselben Endpunkt wuerden
        // sich die Pakete gegenseitig wegnehmen. Auf dieser Warteschlange
        // darf `result` auch von dort gerufen werden — die Auflage gilt nur
        // fuer den Haupt-Thread.
        usb = UsbHidKanal(app)
        MethodChannel(bote, UsbHidKanal.KANAL, StandardMethodCodec.INSTANCE,
            bote.makeBackgroundTaskQueue()).setMethodCallHandler(usb)

        // AES in der Hardware statt in Dart. Siehe KryptoKanal.kt: 16,6 MB/s
        // gegen rund 90. Faellt der Kanal aus, rechnet Dart weiter — die
        // Dart-Seite merkt es und sagt es im Verbindungstest.
        krypto = KryptoKanal()
        MethodChannel(bote, KryptoKanal.KANAL).setMethodCallHandler(krypto)

        // Ob der Schluesselspeicher wirklich geschrieben hat (SpeicherKanal.kt).
        MethodChannel(bote, SpeicherKanal.KANAL, StandardMethodCodec.INSTANCE,
            bote.makeBackgroundTaskQueue()).setMethodCallHandler(SpeicherKanal(app))

        // Anhaenge. An der Maschine und nicht an der Activity, damit ein
        // laufender Versand weitergeht, wenn jemand die App wegwischt. Die
        // Activity braucht der Kanal nur fuer seine Dialoge ([haengeAn]).
        dateien = DateiKanal(app)
        MethodChannel(bote, DateiKanal.KANAL).setMethodCallHandler(dateien)

        // Die zwoelf Woerter in die Zwischenablage: als sensibel markiert und
        // nach einer Frist wieder geleert, auch wenn die App dann im
        // Hintergrund ist. Siehe GeheimeAblage.kt.
        MethodChannel(bote, GeheimeAblage.KANAL).setMethodCallHandler(GeheimeAblage(app))

        // Die Farben des Systems fuer das Thema "Material". An der Maschine: das
        // erste Bild soll sie schon haben, auch wenn Dart lange vor dem Fenster lief.
        MethodChannel(bote, MaterialFarben.KANAL).setMethodCallHandler(MaterialFarben(app))

        // "In der Naehe". Auf einer eigenen Warteschlange, nicht auf dem
        // Haupt-Thread: startScan und openGattServer gehen ueber den
        // Bluetooth-Dienst, und ein Binder-Aufruf zu einem beschaeftigten
        // Systemdienst kann hundert Millisekunden dauern. Die Warteschlange
        // ist seriell — an- und abschalten duerfen sich nicht ueberholen.
        //
        // Die Ereignisse gehen den umgekehrten Weg und muessen es NICHT: der
        // Kanal legt sie selbst auf den Haupt-Thread, weil die BLE-Rueckrufe
        // von einem Binder-Thread kommen und ein EventSink das nicht mag.
        nahfunk = NahfunkKanal(app)
        MethodChannel(bote, NahfunkKanal.KANAL, StandardMethodCodec.INSTANCE,
            bote.makeBackgroundTaskQueue()).setMethodCallHandler(nahfunk)
        EventChannel(bote, NahfunkKanal.EREIGNISSE).setStreamHandler(nahfunk)

        // Eine neue Fassung an den Paketinstallierer geben (UpdateKanal.kt).
        update = MethodChannel(bote, UpdateKanal.KANAL).also {
            it.setMethodCallHandler(UpdateKanal(app))
        }

        empfang = MethodChannel(bote, EmpfangsDienst.KANAL).also {
            it.setMethodCallHandler { aufruf, ergebnis -> empfangsRuf(app, aufruf, ergebnis) }
        }
    }

    private fun empfangsRuf(app: Context, aufruf: MethodCall, ergebnis: MethodChannel.Result) {
        when (aufruf.method) {
            "starte" -> ergebnis.success(
                EmpfangsDienst.starte(
                    app,
                    aufruf.argument<String>("titel") ?: "BitDM",
                    aufruf.argument<String>("text") ?: "",
                ))
            "stoppe" -> {
                EmpfangsDienst.stoppe()
                ergebnis.success(true)
            }
            // Was gelten soll, wenn kein Dart laeuft. Siehe EmpfangsPlan.kt.
            "plane" -> {
                // Was Dart gerade nicht weiss (die App ist gesperrt, die
                // Einstellungen sind zu), kommt als null und bleibt stehen.
                val alt = EmpfangsPlan.lies(app)
                val plan = EmpfangsPlan(
                    minuten = aufruf.argument<Int>("minuten") ?: 0,
                    behalten = aufruf.argument<Boolean>("behalten") ?: false,
                    kaltstart = aufruf.argument<Boolean>("kaltstart") ?: false,
                    dienst = aufruf.argument<Boolean>("dienst") ?: false,
                    titel = aufruf.argument<String>("titel") ?: "BitDM",
                    text = aufruf.argument<String>("text") ?: "",
                    sprache = aufruf.argument<String>("sprache") ?: alt.sprache,
                    ruheVon = aufruf.argument<Int>("ruheVon") ?: alt.ruheVon,
                    ruheBis = aufruf.argument<Int>("ruheBis") ?: alt.ruheBis,
                    hinweis = aufruf.argument<String>("hinweis") ?: "",
                    // Number: Dart schickt je nach Groesse Int oder Long.
                    geplantUm = aufruf.argument<Number>("geplantUm")?.toLong()
                        ?: alt.geplantUm,
                    offenJetzt = aufruf.argument<Boolean>("offenJetzt") ?: false,
                    offenNeu = aufruf.argument<Boolean>("offenNeu") ?: false,
                    geplantHinweis = aufruf.argument<String>("geplantHinweis") ?: "",
                ).nach(alt)
                plan.schreibe(app)
                Empfangswecker.stelle(app, plan)
                Empfangswecker.stelleGeplant(app, plan)
                ergebnis.success(true)
            }
            // Der Rueckweg: Sprache und Ruhezeit stehen in der
            // verschluesselten Datenbank und sind bei gesperrter App zu.
            "merkzettel" -> {
                val plan = EmpfangsPlan.lies(app)
                ergebnis.success(mapOf(
                    "sprache" to plan.sprache,
                    "ruheVon" to plan.ruheVon,
                    "ruheBis" to plan.ruheBis,
                ))
            }
            // Die Systemeinstellungen fuer die Hinweise von BitDM. Hat jemand
            // einmal "Nicht zulassen" gesagt, fragt Android nicht mehr; dann
            // fuehrt nur noch dieser Weg zurueck.
            "oeffneHinweisEinstellungen" -> ergebnis.success(
                try {
                    (traeger ?: app).startActivity(
                        Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                            .putExtra(Settings.EXTRA_APP_PACKAGE, app.packageName)
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    true
                } catch (_: Exception) {
                    false
                })
            else -> ergebnis.notImplemented()
        }
    }
}
