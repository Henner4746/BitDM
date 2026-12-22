package com.bitdm.bitdm

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.media.PlaybackParams
import android.os.Build
import android.os.SystemClock
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Sprachnachrichten aufnehmen und abspielen.
 *
 * ═══════════════════════════════ WARUM SELBST GESCHRIEBEN UND KEIN PAKET
 *
 * Aus demselben Grund wie DateiKanal.kt: ein Paket bringt Code und
 * Berechtigungen mit, die niemand hier gelesen hat. Das Aufnehmen selbst sind
 * zehn Zeilen MediaRecorder; dafuer lohnt keine fremde Abhaengigkeit, und
 * F-Droid baut ohne sie genauso.
 *
 * ═══════════════════════════════════════════════════════ WAS AUFGENOMMEN WIRD
 *
 * AAC in MPEG-4 (.m4a), einkanalig, 44,1 kHz, 32 kbit/s — Sprache, keine
 * Musik. Eine Minute sind rund 240 KB; verschickt wird die Datei ueber den
 * gewoehnlichen, verschluesselten Anhang-Weg. Aufgenommen wird NUR zwischen
 * "starte" und "stoppe", nur auf Knopfdruck, und die Datei liegt im privaten
 * Bereich der App (filesDir/sprache), den keine andere App sieht.
 */
class SprachKanal(
    private val activity: Activity,
    /** Ob Dart gerade erst anfaengt. Siehe init. */
    ersterStart: Boolean,
) : MethodChannel.MethodCallHandler {

    companion object {
        const val KANAL = "bitdm/sprache"
        const val RECHTE_NUMMER = 0x5A7C
    }

    private var rekorder: MediaRecorder? = null
    private var datei: File? = null
    private var beginn = 0L

    /** Was dieser Kanal aufgenommen hat, siehe [raeumeAuf]. */
    private val eigene = mutableListOf<File>()
    private var spieler: MediaPlayer? = null

    /** Wie schnell abgespielt wird. Gemerkt, weil es sich nur setzen laesst,
     *  waehrend der Spieler laeuft (siehe [wendeTempoAn]). */
    private var tempo = 1f

    /**
     * Eine Aufnahme, die angehalten wurde, weil die App verschwand
     * ([beimVerlassen]), und die noch niemand abgeholt hat.
     */
    private var angehalten: Pair<File, Long>? = null
    private var rechteWartet: MethodChannel.Result? = null

    init {
        // RESTE WEG (seit 25.09.2026). Eine Aufnahme gehoert nach dem Senden
        // der Dart-Seite, die sie loescht; was beim Anlegen dieses Kanals noch
        // hier liegt, stammt aus einem abgestuerzten oder beendeten Lauf und
        // ist unverschluesselter Ton, den niemand mehr braucht. Waehrend der
        // Kanal entsteht, laeuft keine Aufnahme — die gehoerte der alten
        // Activity, und die hat sie in raeumeAuf() verworfen.
        //
        // NUR, WENN DART GERADE ERST ANFAENGT. Seit die Maschine das Schliessen
        // der Activity ueberlebt (BitdmMaschine.kt), kann hier noch eine
        // Aufnahme liegen, die Dart in diesem Moment hochlaedt.
        if (ersterStart) {
            File(activity.filesDir, "sprache").listFiles()?.forEach { alt ->
                if (alt.name.startsWith("aufnahme-")) alt.delete()
            }
        }
    }

    override fun onMethodCall(aufruf: MethodCall, ergebnis: MethodChannel.Result) {
        when (aufruf.method) {
            // Die Dart-Seite fragt das, um den Knopf ueberhaupt zu zeigen. Auf
            // Plattformen ohne diesen Kanal kommt MissingPluginException.
            "verfuegbar" -> ergebnis.success(true)
            "rechte" -> fordereRechte(ergebnis)
            "starte" -> starte(ergebnis)
            "stoppe" -> stoppe(ergebnis)
            "verwirf" -> { verwirf(); ergebnis.success(null) }
            "spiele" -> spiele(aufruf.argument<String>("pfad"), ergebnis)
            "halt" -> { halt(); ergebnis.success(null) }
            "pause" -> { pause(); ergebnis.success(null) }
            "weiter" -> { weiter(); ergebnis.success(null) }
            "tempo" -> {
                tempo = (aufruf.argument<Double>("wert") ?: 1.0).toFloat()
                wendeTempoAn()
                ergebnis.success(null)
            }
            "stand" -> ergebnis.success(stand())
            else -> ergebnis.notImplemented()
        }
    }

    private fun darf() = ContextCompat.checkSelfPermission(
        activity, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED

    private fun fordereRechte(ergebnis: MethodChannel.Result) {
        if (darf()) { ergebnis.success("ja"); return }
        if (rechteWartet != null) {
            ergebnis.error("BESETZT", "es laeuft schon eine Abfrage", null); return
        }
        rechteWartet = ergebnis
        ActivityCompat.requestPermissions(
            activity, arrayOf(Manifest.permission.RECORD_AUDIO), RECHTE_NUMMER)
    }

    /** Von MainActivity.onRequestPermissionsResult. Gibt true, wenn es uns galt. */
    fun rechteAntwort(nummer: Int, ergebnisse: IntArray): Boolean {
        if (nummer != RECHTE_NUMMER) return false
        val warte = rechteWartet ?: return true
        rechteWartet = null
        if (ergebnisse.isNotEmpty() && ergebnisse[0] == PackageManager.PERMISSION_GRANTED) {
            warte.success("ja"); return true
        }
        val darfNochFragen = ActivityCompat.shouldShowRequestPermissionRationale(
            activity, Manifest.permission.RECORD_AUDIO)
        warte.success(if (darfNochFragen) "nein" else "dauerhaft")
        return true
    }

    private fun starte(ergebnis: MethodChannel.Result) {
        if (!darf()) { ergebnis.error("RECHTE", "keine Erlaubnis fuer das Mikrofon", null); return }
        if (rekorder != null) { ergebnis.error("BESETZT", "es laeuft schon eine Aufnahme", null); return }
        // Was von einer frueheren uebrig ist, hat die Dart-Seite nicht mehr
        // abgeholt. Zwei Aufnahmen auf einmal gibt es nicht.
        verwirfAngehaltene()
        val ordner = File(activity.filesDir, "sprache").apply { mkdirs() }
        val ziel = File(ordner, "aufnahme-${System.currentTimeMillis()}.m4a")
        val r = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            MediaRecorder(activity)
        } else {
            @Suppress("DEPRECATION") MediaRecorder()
        }
        try {
            r.setAudioSource(MediaRecorder.AudioSource.MIC)
            r.setOutputFormat(MediaRecorder.OutputFormat.MPEG_4)
            r.setAudioEncoder(MediaRecorder.AudioEncoder.AAC)
            r.setAudioChannels(1)
            r.setAudioSamplingRate(44100)
            r.setAudioEncodingBitRate(32000)
            r.setOutputFile(ziel.absolutePath)
            r.prepare()
            r.start()
        } catch (e: Exception) {
            r.release()
            ziel.delete()
            ergebnis.error("AUFNAHME", e.message, null)
            return
        }
        rekorder = r
        datei = ziel
        eigene += ziel
        beginn = SystemClock.elapsedRealtime()
        ergebnis.success(true)
    }

    private fun stoppe(ergebnis: MethodChannel.Result) {
        haltAn()
        val fertig = angehalten
        angehalten = null
        ergebnis.success(
            fertig?.let { mapOf("pfad" to it.first.absolutePath, "ms" to it.second) })
    }

    /** Beendet eine laufende Aufnahme und legt sie nach [angehalten]. */
    private fun haltAn() {
        val r = rekorder ?: return
        val d = datei
        val dauer = SystemClock.elapsedRealtime() - beginn
        rekorder = null
        datei = null
        try {
            r.stop()
        } catch (e: RuntimeException) {
            // MediaRecorder wirft, wenn gar nichts aufgenommen wurde (zu kurz
            // gedrueckt). Dann gibt es auch nichts zu schicken.
            r.release()
            d?.delete()
            return
        }
        r.release()
        if (d != null) angehalten = Pair(d, dauer)
    }

    private fun verwirfAngehaltene() {
        angehalten?.first?.delete()
        angehalten = null
    }

    private fun verwirf() {
        verwirfAngehaltene()
        val r = rekorder
        rekorder = null
        try { r?.stop() } catch (_: RuntimeException) {}
        r?.release()
        datei?.delete()
        datei = null
    }

    private fun spiele(pfad: String?, ergebnis: MethodChannel.Result) {
        halt()
        if (pfad == null) { ergebnis.success(false); return }
        try {
            spieler = MediaPlayer().apply {
                setDataSource(pfad)
                setOnCompletionListener { halt() }
                prepare()
                start()
            }
            wendeTempoAn()
            ergebnis.success(true)
        } catch (e: Exception) {
            halt()
            ergebnis.success(false)
        }
    }

    private fun pause() {
        try { spieler?.pause() } catch (_: IllegalStateException) {}
    }

    private fun weiter() {
        try { spieler?.start() } catch (_: IllegalStateException) {}
        // Beim Anhalten kann sich das Tempo geaendert haben.
        wendeTempoAn()
    }

    /**
     * NUR, WAEHREND ER SPIELT: ein Tempo groesser null zu setzen startet einen
     * angehaltenen MediaPlayer. Die Tonhoehe bleibt (setPitch), sonst klingt
     * jeder wie eine Maus.
     */
    private fun wendeTempoAn() {
        val s = spieler ?: return
        try {
            if (s.isPlaying) {
                s.playbackParams = PlaybackParams().setSpeed(tempo).setPitch(1f)
            }
        } catch (_: IllegalStateException) {
        } catch (_: IllegalArgumentException) {
            // Dieses Geraet kann das Tempo nicht — dann eben einfach.
        }
    }

    /** Wie weit er ist, oder null, wenn nichts (mehr) spielt. */
    private fun stand(): Map<String, Any>? = try {
        spieler?.let { mapOf("ms" to it.currentPosition, "dauer" to it.duration) }
    } catch (_: IllegalStateException) {
        null
    }

    private fun halt() {
        spieler?.let {
            try { it.stop() } catch (_: IllegalStateException) {}
            it.release()
        }
        spieler = null
    }

    /**
     * Die App ist nicht mehr sichtbar (Activity.onStop). Eine laufende
     * Aufnahme wird ANGEHALTEN: sonst nahm das Mikrofon im Hintergrund weiter
     * den Raum auf — auf Android 9/10 stundenlang, solange der Empfangsdienst
     * den Prozess wach hielt.
     *
     * ANGEHALTEN UND NICHT VERWORFEN (seit 22.12.2026). Vorher war eine halbe
     * Minute Gesprochenes still weg, weil jemand anrief. Verschickt wird sie
     * trotzdem nicht von selbst: die Dart-Seite holt sie mit "stoppe" ab und
     * zeigt sie als Karte mit "Senden" und "Verwerfen". Sperrt BitDM, wird sie
     * geloescht. Die Wiedergabe laeuft weiter; die nimmt nichts auf.
     */
    fun beimVerlassen() {
        haltAn()
    }

    /**
     * Beim Beenden: eine laufende Aufnahme verwerfen, nichts halb liegen
     * lassen. AUCH DIE FERTIGEN, die als Karte auf "Jetzt senden" warten: die
     * Karte endet mit dieser Activity, und der Ton laege bis zum naechsten
     * Start unverschluesselt da. Nur die EIGENEN — eine neue Activity kann
     * schon aufnehmen, bevor die alte hier ankommt.
     *
     * [dartBleibt]: dann bleibt auch die Karte, und mit ihr die Aufnahme. Bis
     * 22.12.2026 stand die Karte nach dem Wegwischen noch da, und "Jetzt
     * senden" fand die Datei nicht mehr. Die Dart-Seite loescht sie beim
     * Senden, Verwerfen und Sperren; was sie nicht mehr schafft, raeumt
     * BitdmMaschine.beende weg.
     */
    fun raeumeAuf(dartBleibt: Boolean) {
        verwirf()
        if (!dartBleibt) eigene.forEach { it.delete() }
        halt()
        // Die Frage nach dem Mikrofon beantwortet niemand mehr. Dart lebt
        // weiter (BitdmMaschine.kt) und wartete sonst fuer immer darauf.
        rechteWartet?.success("nein")
        rechteWartet = null
    }
}
