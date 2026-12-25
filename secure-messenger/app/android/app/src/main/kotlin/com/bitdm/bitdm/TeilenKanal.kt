package com.bitdm.bitdm

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import android.webkit.MimeTypeMap
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.util.concurrent.Executors

/**
 * Was andere Apps an BitDM teilen: ein Text, Bilder oder andere Dateien
 * (seit 22.12.2026 auch Videos, PDF und alles Uebrige).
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
 *   - mehr als [HOECHSTENS_BILDER] Dateien, mehr als [TeilenKopie.HOECHSTENS] je Datei
 *     und mehr als [HOECHSTENS_ZEICHEN] Zeichen Text. Was abgelehnt wird,
 *     wird gezaehlt, und die Oberflaeche sagt es.
 *
 * ═══════════════════════════════════════════ WARUM HIER DOCH KOPIERT WIRD
 *
 * DateiKanal.kt vermeidet Kopien, wo es geht — dort geht es um Gigabytes.
 * Hier geht es bis [TeilenKopie.HOECHSTENS], und die Freigabe, die die
 * teilende App erteilt, ist FLUECHTIG: sie endet mit dieser Activity. Bis
 * jemand den Chat gewaehlt und auf "Senden" getippt hat, kann sie laengst weg
 * sein. Die Kopie liegt im Zwischenspeicher der App (cacheDir, fuer andere
 * Apps unsichtbar) und geht weg, sobald das Bild verschickt oder verworfen
 * ist — oder spaetestens beim naechsten Start ([raeumeAuf]).
 *
 * KOPIERT WIRD STUECKWEISE ([TeilenKopie]), nie die ganze Datei im Speicher.
 * Dauert es laenger, sagt "hole" das ("kommtNoch"), und "brichAb" haelt es an.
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

        /** So beginnt jede Kopie. Dart loescht nur, was so heisst. */
        private const val VORSILBE = "geteilt-"

        /** Von [TeilenEmpfang] mitgegeben: wie viele Teile er schon abgelehnt hat. */
        const val EXTRA_ABGELEHNT = "com.bitdm.bitdm.ABGELEHNT"

        /**
         * Ebenso: dass er den Text schon gekuerzt hat. Beim zweiten Lesen passt
         * er genau, und ohne das hier erfuehre niemand, dass das Ende fehlt.
         */
        const val EXTRA_GEKUERZT = "com.bitdm.bitdm.GEKUERZT"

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

            val (text, gekuerzt) = kuerze(
                absicht.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString(),
                schon = weitergereicht && absicht.getBooleanExtra(EXTRA_GEKUERZT, false))

            var abgelehnt = absicht.getIntExtra(EXTRA_ABGELEHNT, 0).coerceIn(0, 999)
            val bilder = mutableListOf<Uri>()
            // Jede Art von Datei. Geprueft wird, WOHER sie kommt ([erlaubt]),
            // und beim Kopieren, wie gross sie ist.
            for (uri in adressen(absicht)) {
                if (!erlaubt(uri, kontext) || bilder.size >= HOECHSTENS_BILDER) {
                    abgelehnt++
                } else {
                    bilder.add(uri)
                }
            }
            if (text == null && bilder.isEmpty() && abgelehnt == 0) return null
            return Auszug(text, gekuerzt, bilder, abgelehnt)
        }

        /** [text] in erlaubter Laenge, und ob dabei etwas wegfiel. [schon]: vorher. */
        fun kuerze(text: String?, schon: Boolean): Pair<String?, Boolean> {
            if (text.isNullOrBlank()) return null to false
            if (text.length <= HOECHSTENS_ZEICHEN) return text to schon
            // Kein halbes Emoji am Ende.
            val bis = if (text[HOECHSTENS_ZEICHEN - 1].isHighSurrogate()) HOECHSTENS_ZEICHEN - 1
                else HOECHSTENS_ZEICHEN
            return text.substring(0, bis) to true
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

    /**
     * Zaehlt jedes Teilen. Ein spaeteres macht ein frueheres ungueltig, und
     * "brichAb" macht das laufende ungueltig. Gelesen auch vom Kopierfaden.
     */
    @Volatile
    private var lauf = 0

    /** Ob [kopierfaden] gerade fuer [lauf] kopiert. Nur auf dem Hauptfaden. */
    private var kopiert = false
    private var nummer = 0

    /**
     * Steht im Namen jeder Kopie. [nummer] faengt mit jeder Activity wieder
     * bei 0 an, waehrend Dart weiterlaeuft und vielleicht noch eine Kopie von
     * vorher verschickt (ein Video braucht Minuten): derselbe Name schriebe
     * die neue Datei mitten in die alte.
     */
    private val start = System.currentTimeMillis()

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
                ergebnis.success(wartend ?: if (kopiert) mapOf("kommtNoch" to true) else null)
                wartend = null
            }
            "brichAb" -> {
                lauf++
                kopiert = false
                ergebnis.success(null)
            }
            else -> ergebnis.notImplemented()
        }
    }

    /** Aus onCreate und onNewIntent. */
    fun nimm(absicht: Intent?) {
        val auszug = lies(absicht, activity) ?: return
        val meinLauf = ++lauf
        val nummern = auszug.bilder.map { nummer++ }
        kopiert = auszug.bilder.isNotEmpty()
        if (kopiert) {
            // Ein Foto ist gleich da, ein Video aus der Cloud nicht. Ohne ein
            // Wort dazu saehe es aus, als sei nichts angekommen.
            hauptfaden.postDelayed({
                if (kopiert && meinLauf == lauf) kanal?.invokeMethod("neu", null)
            }, 400)
        }
        kopierfaden.execute {
            val bilder = mutableListOf<Map<String, Any?>>()
            var abgelehnt = auszug.abgelehnt
            var zuGross = 0
            var keinPlatz = 0
            auszug.bilder.forEachIndexed { i, uri ->
                try {
                    val kopie = kopiere(uri, nummern[i]) { meinLauf == lauf }
                    if (kopie == null) abgelehnt++ else bilder.add(kopie)
                } catch (_: TeilenKopie.ZuGross) {
                    zuGross++
                } catch (_: TeilenKopie.KeinPlatz) {
                    keinPlatz++
                }
            }
            val ergebnis = mapOf(
                "text" to auszug.text,
                "gekuerzt" to auszug.gekuerzt,
                "bilder" to bilder,
                "uebersprungen" to abgelehnt,
                "zuGross" to zuGross,
                "keinPlatz" to keinPlatz,
            )
            hauptfaden.post {
                if (meinLauf != lauf) {
                    // Inzwischen wurde wieder geteilt (das neuere gilt) oder
                    // abgebrochen.
                    loesche(bilder)
                    return@post
                }
                kopiert = false
                wartend?.let { loesche(it["bilder"]) }
                wartend = ergebnis
                kanal?.invokeMethod("neu", null)
            }
        }
    }

    /**
     * Eine Kopie im Zwischenspeicher, oder null, wenn es nicht geht. Wirft
     * [TeilenKopie.ZuGross] und [TeilenKopie.KeinPlatz], weil die Oberflaeche
     * das unterscheidet.
     */
    private fun kopiere(uri: Uri, nr: Int, weiter: () -> Boolean): Map<String, Any?>? {
        val aufloeser = activity.contentResolver
        val typ = try { aufloeser.getType(uri) } catch (_: Exception) { null }

        var name: String? = null
        var groesse = -1L
        try {
            aufloeser.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE),
                null, null, null)?.use { c ->
                if (c.moveToFirst()) {
                    val n = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    val g = c.getColumnIndex(OpenableColumns.SIZE)
                    if (n >= 0 && !c.isNull(n)) name = c.getString(n)
                    if (g >= 0 && !c.isNull(g)) groesse = c.getLong(g)
                }
            }
        } catch (_: Exception) {
            // Ohne Namen geht es auch; die Groesse zeigt sich beim Kopieren.
        }
        TeilenKopie.pruefe(groesse, activity.cacheDir.usableSpace)

        val ziel = File(activity.cacheDir, "$VORSILBE$start-$nr.bin")
        try {
            val strom = aufloeser.openInputStream(uri) ?: return null
            strom.use { ein ->
                FileOutputStream(ziel).use { aus ->
                    TeilenKopie.kopiere(ein, aus, activity.cacheDir.usableSpace, weiter = weiter)
                }
            }
        } catch (e: Throwable) {
            // Auch eine fehlende Freigabe (SecurityException) landet hier.
            try { ziel.delete() } catch (_: Exception) {}
            if (e is TeilenKopie.ZuGross || e is TeilenKopie.KeinPlatz) throw e
            return null
        }
        if (ziel.length() == 0L) {
            ziel.delete()
            return null
        }
        return mapOf(
            "pfad" to ziel.absolutePath,
            "name" to mitEndung(name, typ),
            "groesse" to ziel.length(),
            "bild" to (typ?.startsWith("image/") == true),
        )
    }

    /**
     * Manche Anbieter nennen nur einen Titel ("Rechnung Mai"). Ohne Endung
     * wuesste die Gegenseite nicht, womit sie die Datei oeffnen soll.
     */
    private fun mitEndung(name: String?, typ: String?): String {
        val n = name?.takeIf { it.isNotBlank() }
            ?: if (typ?.startsWith("image/") == true) "bild" else "datei"
        if (Regex("\\.[A-Za-z0-9]{1,8}$").containsMatchIn(n)) return n
        val endung = MimeTypeMap.getSingleton().getExtensionFromMimeType(typ) ?: return n
        return "$n.$endung"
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
        lauf++
        kopiert = false
        kopierfaden.shutdown()
        kanal = null
        wartend?.let { loesche(it["bilder"]) }
        wartend = null
    }

    /** Beim Beenden: nichts Geteiltes bleibt liegen. */
    fun raeumeAuf() {
        lauf++
        kopiert = false
        kopierfaden.shutdownNow()
        wartend = null
        kanal = null
        loescheAlleKopien()
    }
}
