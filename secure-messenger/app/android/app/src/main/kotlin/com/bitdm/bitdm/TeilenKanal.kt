package com.bitdm.bitdm

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.Executors

/**
 * Was andere Apps an BitDM teilen: ein Text, ein Bild oder mehrere Bilder.
 *
 * Angenommen wird es von [TeilenEmpfang] (dort stehen die intent-filter) und
 * hier in der laufenden Activity ausgewertet. Dart holt das Ergebnis mit
 * "hole" ab; ist etwas Neues fertig, sagt dieser Kanal "neu". Die Dart-Seite
 * steht in lib/core/teilen.dart.
 *
 * ═════════════════════════════════════ WAS HIER BEWUSST ABGELEHNT WIRD
 *
 *   - file://-Adressen. Eine fremde App koennte sonst
 *     file:///data/data/com.bitdm.bitdm/... "teilen" und BitDM dazu bringen,
 *     seine eigene Datenbank als Anhang anzubieten. Ab Android 7 duerfen
 *     Apps ohnehin keine file://-Adressen mehr weitergeben; wer es trotzdem
 *     tut, meint nichts Gutes.
 *   - content://-Adressen von BitDM selbst (der FileProvider fuer Anhaenge).
 *     Derselbe Gedanke, eine Ebene hoeher.
 *   - mehr als [HOECHSTENS_BILDER] Bilder, mehr als [HOECHSTENS_BYTES] je Bild
 *     und mehr als [HOECHSTENS_ZEICHEN] Zeichen Text. Was abgelehnt wird,
 *     wird gezaehlt, und die Oberflaeche sagt es.
 *
 * ═══════════════════════════════════════════ WARUM HIER DOCH KOPIERT WIRD
 *
 * DateiKanal.kt vermeidet Kopien, wo es geht — dort geht es um Gigabytes.
 * Hier geht es um Fotos bis [HOECHSTENS_BYTES], und die Freigabe, die die
 * teilende App erteilt, ist FLUECHTIG: sie endet mit dieser Activity. Bis
 * jemand den Chat gewaehlt und auf "Senden" getippt hat, kann sie laengst weg
 * sein. Die Kopie liegt im Zwischenspeicher der App (cacheDir, fuer andere
 * Apps unsichtbar) und geht weg, sobald das Bild verschickt oder verworfen
 * ist — oder spaetestens beim naechsten Start ([raeumeAuf]).
 *
 * Die Metadaten (Ort, Kamera) bleiben in der Kopie. Entfernt werden sie beim
 * Senden, im selben Schritt wie bei jedem anderen Anhang
 * (AppState.anhangSenden). Ein geteiltes Bild hat keinen eigenen Weg hinaus.
 */
class TeilenKanal(
    private val activity: Activity,
    /** Ob Dart gerade erst anfaengt. Siehe init. */
    ersterStart: Boolean,
) : MethodChannel.MethodCallHandler {

    companion object {
        const val KANAL = "bitdm/teilen"

        /** Dieselben Zahlen stehen in lib/core/teilen.dart (Geteiltes). */
        const val HOECHSTENS_BILDER = 10
        const val HOECHSTENS_ZEICHEN = 20_000
        const val HOECHSTENS_BYTES = 64L * 1024 * 1024

        /** So beginnt jede Kopie. Dart loescht nur, was so heisst. */
        private const val VORSILBE = "geteilt-"

        /** Von [TeilenEmpfang] mitgegeben: wie viele Teile er schon abgelehnt hat. */
        const val EXTRA_ABGELEHNT = "com.bitdm.bitdm.ABGELEHNT"

        /**
         * Markiert die von [TeilenEmpfang] weitergereichte Absicht. Die ist
         * eine MAIN/LAUNCHER-Absicht und kein ACTION_SEND — Begruendung dort.
         */
        const val EXTRA_WEITERGEREICHT = "com.bitdm.bitdm.GETEILT"

        /**
         * Was eine Absicht hergibt, und nur das, was BitDM annehmen darf.
         * Null, wenn sie gar kein Teilen ist.
         *
         * Gemeinsam fuer [TeilenEmpfang] und die Activity: MainActivity ist
         * exportiert, eine fremde App kann sie also auch direkt mit einem
         * ACTION_SEND aufrufen, ohne den Weg ueber [TeilenEmpfang]. Die
         * Pruefung muss deshalb an beiden Stellen dieselbe sein.
         */
        fun lies(absicht: Intent?, kontext: Context): Auszug? {
            if (absicht == null) return null
            val aktion = absicht.action
            val weitergereicht = aktion == Intent.ACTION_MAIN &&
                absicht.getBooleanExtra(EXTRA_WEITERGEREICHT, false)
            if (aktion != Intent.ACTION_SEND && aktion != Intent.ACTION_SEND_MULTIPLE &&
                !weitergereicht) return null
            // Aus der Liste der zuletzt benutzten Apps neu geoeffnet: dann
            // liefert Android die ALTE Absicht noch einmal. Das ist kein neues
            // Teilen, und es zweimal zu zeigen waere falsch.
            if (absicht.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return null

            var text = absicht.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()
            var gekuerzt = false
            if (text != null && text.length > HOECHSTENS_ZEICHEN) {
                text = text.substring(0, HOECHSTENS_ZEICHEN)
                gekuerzt = true
            }
            if (text != null && text.isBlank()) text = null

            var abgelehnt = absicht.getIntExtra(EXTRA_ABGELEHNT, 0).coerceIn(0, 999)
            val bilder = mutableListOf<Uri>()
            // Bilder NUR, wenn die Absicht sagt, dass es welche sind. Ein
            // text/plain mit angehaengter Datei ist kein Bild. Die
            // weitergereichte hat keinen Typ; dort hat [TeilenEmpfang] das
            // schon entschieden, und geprueft wird trotzdem noch einmal.
            if (weitergereicht || absicht.type?.startsWith("image/") == true) {
                for (uri in adressen(absicht)) {
                    if (!erlaubt(uri, kontext) || bilder.size >= HOECHSTENS_BILDER) {
                        abgelehnt++
                    } else {
                        bilder.add(uri)
                    }
                }
            }
            if (text == null && bilder.isEmpty() && abgelehnt == 0) return null
            return Auszug(text, gekuerzt, bilder, abgelehnt)
        }

        @Suppress("DEPRECATION")
        private fun adressen(absicht: Intent): List<Uri> = try {
            when (absicht.action) {
                // Die getypte Fassung erst ab Android 14: unter 13 wirft sie
                // in manchen Faellen selbst (bekannter Fehler der Plattform).
                Intent.ACTION_SEND -> listOfNotNull(
                    if (Build.VERSION.SDK_INT >= 34)
                        absicht.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
                    else absicht.getParcelableExtra<Uri>(Intent.EXTRA_STREAM))
                Intent.ACTION_SEND_MULTIPLE, Intent.ACTION_MAIN ->
                    (if (Build.VERSION.SDK_INT >= 34)
                        absicht.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java)
                    else absicht.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM))
                        ?.filterNotNull() ?: emptyList()
                else -> emptyList()
            }
        } catch (_: Exception) {
            // Eine Absicht mit falsch getypten Extras. Nichts davon gilt.
            emptyList()
        }

        /** Siehe oben: nur content://, und nichts von BitDM selbst. */
        @Suppress("DEPRECATION")
        private fun erlaubt(uri: Uri, kontext: Context): Boolean {
            if (uri.scheme != "content") return false
            val stelle = uri.authority ?: return false
            if (stelle.startsWith(kontext.packageName)) return false
            val anbieter = try {
                kontext.packageManager.resolveContentProvider(stelle, 0)
            } catch (_: Exception) {
                null
            }
            return anbieter?.packageName != kontext.packageName
        }
    }

    /** Was [lies] gefunden hat. */
    class Auszug(
        val text: String?,
        val gekuerzt: Boolean,
        val bilder: List<Uri>,
        val abgelehnt: Int,
    )

    /** Gesetzt von MainActivity, fuer die Meldung "neu". */
    var kanal: MethodChannel? = null

    /** Fertig kopiert, von Dart noch nicht abgeholt. */
    private var wartend: Map<String, Any?>? = null

    /** Zaehlt jedes Teilen. Ein spaeteres macht ein frueheres ungueltig. */
    private var lauf = 0
    private var nummer = 0

    /** Ein Faden: ein Teilen nach dem anderen, wie in DateiKanal.kt. */
    private val kopierfaden = Executors.newSingleThreadExecutor { r ->
        Thread(r, "bitdm-teilen").apply { isDaemon = true }
    }
    private val hauptfaden = Handler(Looper.getMainLooper())

    init {
        // WAS EIN ABSTURZ HINTERLASSEN HAT. Beim Start gibt es noch keine
        // gueltige Kopie — die entsteht erst mit dem naechsten [nimm]. Laeuft
        // Dart schon (die Activity kommt nur wieder, siehe BitdmMaschine.kt),
        // kann es eine gerade verschicken; dann bleibt alles liegen.
        if (ersterStart) loescheAlleKopien()
    }

    override fun onMethodCall(aufruf: MethodCall, ergebnis: MethodChannel.Result) {
        when (aufruf.method) {
            // Nur EINMAL heraus: wer es abgeholt hat, ist dafuer zustaendig.
            "hole" -> {
                ergebnis.success(wartend)
                wartend = null
            }
            else -> ergebnis.notImplemented()
        }
    }

    /** Aus onCreate und onNewIntent. */
    fun nimm(absicht: Intent?) {
        val auszug = lies(absicht, activity) ?: return
        val meinLauf = ++lauf
        val nummern = auszug.bilder.map { nummer++ }
        kopierfaden.execute {
            val bilder = mutableListOf<Map<String, Any?>>()
            var abgelehnt = auszug.abgelehnt
            auszug.bilder.forEachIndexed { i, uri ->
                val kopie = kopiere(uri, nummern[i])
                if (kopie == null) abgelehnt++ else bilder.add(kopie)
            }
            val ergebnis = mapOf(
                "text" to auszug.text,
                "gekuerzt" to auszug.gekuerzt,
                "bilder" to bilder,
                "uebersprungen" to abgelehnt,
            )
            hauptfaden.post {
                if (meinLauf != lauf) {
                    // Inzwischen wurde wieder geteilt. Das neuere gilt.
                    loesche(bilder)
                    return@post
                }
                wartend?.let { loesche(it["bilder"]) }
                wartend = ergebnis
                kanal?.invokeMethod("neu", null)
            }
        }
    }

    /** Eine Kopie im Zwischenspeicher, oder null, wenn es nicht geht. */
    private fun kopiere(uri: Uri, nr: Int): Map<String, Any?>? {
        val aufloeser = activity.contentResolver
        val typ = try { aufloeser.getType(uri) } catch (_: Exception) { null }
        // Der Typ der Absicht kann fuer die ganze Liste gelten und fuer ein
        // einzelnes Teil falsch sein. Sagt der Anbieter ausdruecklich etwas
        // anderes als ein Bild, wird es nicht uebernommen.
        if (typ != null && !typ.startsWith("image/")) return null

        var name: String? = null
        try {
            aufloeser.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
                if (c.moveToFirst() && !c.isNull(0)) name = c.getString(0)
            }
        } catch (_: Exception) {
            // Ohne Namen geht es auch; beim Senden gibt es ohnehin einen neutralen.
        }

        val ziel = File(activity.cacheDir, "$VORSILBE$nr.bin")
        try {
            val strom = aufloeser.openInputStream(uri) ?: return null
            strom.use { ein ->
                FileOutputStream(ziel).use { aus ->
                    val puffer = ByteArray(1 shl 16)
                    var gesamt = 0L
                    while (true) {
                        val n = ein.read(puffer)
                        if (n < 0) break
                        gesamt += n
                        // ZU GROSS: abbrechen, statt den Speicher zu fuellen.
                        // Ein Anbieter kann endlos liefern.
                        if (gesamt > HOECHSTENS_BYTES) throw java.io.IOException("zu gross")
                        aus.write(puffer, 0, n)
                    }
                }
            }
        } catch (_: Throwable) {
            // Auch eine fehlende Freigabe (SecurityException) landet hier.
            try { ziel.delete() } catch (_: Exception) {}
            return null
        }
        if (ziel.length() == 0L) {
            ziel.delete()
            return null
        }
        return mapOf(
            "pfad" to ziel.absolutePath,
            "name" to (name ?: "bild"),
            "groesse" to ziel.length(),
        )
    }

    private fun loesche(bilder: Any?) {
        (bilder as? List<*>)?.forEach { b ->
            val pfad = (b as? Map<*, *>)?.get("pfad") as? String ?: return@forEach
            val datei = File(pfad)
            if (datei.name.startsWith(VORSILBE)) {
                try { datei.delete() } catch (_: Exception) {}
            }
        }
    }

    private fun loescheAlleKopien() {
        try {
            activity.cacheDir.listFiles { f -> f.name.startsWith(VORSILBE) }
                ?.forEach { it.delete() }
        } catch (_: Exception) {
        }
    }

    /**
     * Die Activity geht, Dart laeuft weiter. Weg kommt nur, was noch niemand
     * abgeholt hat; was abgeholt ist, geht vielleicht gerade hinaus, und Dart
     * loescht es danach selbst.
     */
    fun loese() {
        kopierfaden.shutdown()
        kanal = null
        wartend?.let { loesche(it["bilder"]) }
        wartend = null
    }

    /** Beim Beenden: nichts Geteiltes bleibt liegen. */
    fun raeumeAuf() {
        kopierfaden.shutdownNow()
        wartend = null
        kanal = null
        loescheAlleKopien()
    }
}
