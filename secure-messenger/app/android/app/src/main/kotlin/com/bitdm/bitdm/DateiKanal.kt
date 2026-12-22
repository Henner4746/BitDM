package com.bitdm.bitdm

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.ParcelFileDescriptor
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import android.system.ErrnoException
import android.system.Os
import android.system.OsConstants
import android.webkit.MimeTypeMap
import androidx.core.content.FileProvider
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Eine Datei aussuchen und eine empfangene oeffnen.
 *
 * ═══════════════════════════════ WARUM SELBST GESCHRIEBEN UND KEIN PAKET
 *
 * Es gibt Pakete dafuer. Am 26.07.2026 wurde in ihren Quelltexten
 * NACHGESEHEN, statt sie fuer gut zu halten:
 *
 *   file_picker  — FileUtils.kt, openFileStream(): kopiert die gewaehlte
 *                  Datei IMMER und BEDINGUNGSLOS in einer 8-KB-Schleife nach
 *                  cacheDir. Der zurueckgegebene Pfad zeigt auf die Kopie.
 *   file_selector — FileSelectorApiImpl.java, toFileResponse(): liest die
 *                  GANZE Datei in den Java-Heap (`new byte[size]`), ohne jede
 *                  Abschaltmoeglichkeit, und `size` kommt aus getInt() — was
 *                  oberhalb von 2 GiB gar nicht mehr stimmt.
 *
 * Bei einer 3-GB-Datei heisst das: drei Gigabyte doppelt auf dem Telefon plus
 * Kopierzeit VOR dem ersten uebertragenen Byte, im zweiten Fall ein
 * geplatzter Heap. Beides ist fuer BitDM unbrauchbar, und beides faellt bei
 * kleinen Dateien nicht auf — also erst dann, wenn es darauf ankommt.
 *
 * ═══════════════════════════ WIE MAN OHNE KOPIE AN EINE DATEI KOMMT
 *
 * Ein content://-URI ist ein Zeiger auf einen ContentProvider, keine Datei.
 * dart:io kennt ihn nicht. Der Weg fuehrt ueber den Dateideskriptor:
 *
 *   1. openFileDescriptor(uri, "r") gibt einen ParcelFileDescriptor.
 *   2. Dessen Nummer ist als /proc/self/fd/<nr> ein Pfad, den der Kern
 *      bereitstellt und den dart:io ganz gewoehnlich oeffnen kann.
 *   3. Dart oeffnet ihn und bekommt einen EIGENEN, unabhaengigen und
 *      positionierbaren Deskriptor auf dieselbe Datei. Kein Byte wird
 *      kopiert, und RandomAccessFile.setPosition() funktioniert — genau das,
 *      was der stueckweise Versand braucht.
 *   4. Danach gibt Dart den Griff zurueck und der PFD hier wird geschlossen.
 *
 * detachFd() waere der naheliegende Weg und ist der falsche: dann gehoert die
 * Nummer niemandem mehr, und wer sie nicht schliesst, verliert stillschweigend
 * Dateikennungen. Der PFD bleibt deshalb HIER in [offene] liegen, bis Dart
 * Bescheid sagt.
 *
 * ══════════════════════════════════════════════ DER FALL, DER NICHT GEHT
 *
 * Liegt die Datei bei einem Cloud-Anbieter, ist der Deskriptor eine Pipe und
 * nicht positionierbar. Das ist erkennbar — getStatSize() liefert dann -1 —
 * und wird ehrlich abgelehnt, statt heimlich drei Gigabyte in den
 * Zwischenspeicher zu schaufeln. Bei den fertigen Paketen scheitert derselbe
 * Fall genauso, nur unsichtbar.
 */
class DateiKanal(private val app: Context) : MethodChannel.MethodCallHandler {

    /**
     * Wer gerade Dialoge zeigen kann, oder null, wenn kein Bildschirm da ist.
     *
     * DER KANAL LEBT LAENGER ALS DIE ACTIVITY (siehe BitdmMaschine.kt): ein
     * laufender Versand soll das Wegwischen ueberstehen. Geht die Activity,
     * waehrend ein Auswahldialog offen ist, kommt dessen Antwort nie mehr —
     * dann gilt er als abgebrochen, sonst wartete Dart fuer immer.
     */
    var traeger: Activity? = null
        set(neu) {
            if (neu !== field) brichDialogeAb()
            field = neu
        }

    /** Fuer alles ausser den Dialogen reicht der Anwendungs-Context. */
    private val activity: Context get() = traeger ?: app

    companion object {
        const val KANAL = "bitdm/dateien"
        const val ANFRAGE_WAEHLEN = 0x81D3
        const val ANFRAGE_SPEICHERN = 0x81D4

        /** Der Name im Manifest, mit ${applicationId} davor. */
        private const val PROVIDER = ".dateien"

        /** Wo eine gespeicherte Datei sofort dort liegt, wo sie hingehoert:
         *  Speicher des Geraets, SD-Karte, USB-Stick, Downloads. Alles andere
         *  (Drive, Nextcloud ...) laedt erst nach dem Schliessen hoch. */
        private val OERTLICH = setOf(
            "com.android.externalstorage.documents",
            "com.android.providers.downloads.documents",
            "com.android.providers.media.documents",
        )

        /** Groesseres wird bei einem fremden Anbieter nicht nachgelesen: das
         *  hiesse womoeglich, es gleich wieder herunterzuladen. */
        private const val NACHLESEN_FERN = 32L * 1024 * 1024
    }

    /** Offene Deskriptoren, nach Griff. Siehe oben: NICHT detachFd(). */
    private val offene = mutableMapOf<String, ParcelFileDescriptor>()
    
    /** Kopien im Zwischenspeicher, je Zettel eine. Siehe waehlen(). */
    private val kopien = mutableMapOf<String, File>()

    /** Wo kopiert wird. Siehe waehlen(). Ein Faden, kein Pool: es wird
     *  ohnehin eine Datei nach der anderen ausgewaehlt, und zwei Kopien
     *  gleichzeitig wuerden sich nur die Platte streitig machen. */
    private val kopierfaden = java.util.concurrent.Executors
        .newSingleThreadExecutor { r ->
            Thread(r, "bitdm-datei").apply { isDaemon = true }
        }
    private val hauptfaden = android.os.Handler(android.os.Looper.getMainLooper())

    init {
        // WAS EIN ABSTURZ ODER HARTES BEENDEN HINTERLASSEN HAT: lesbare
        // Kopien gewaehlter Dateien. [raeumeAuf] lief dann nicht, und bis
        // 2.2.0 blieben sie liegen, bis die App einmal ordentlich zuging
        // (Nachttest vom 22.12.2026).
        //
        // AUF DEM KOPIERFADEN: der hat genau einen Platz, also ist das Raeumen
        // fertig, bevor die erste neue Kopie entsteht.
        val ordner = activity.cacheDir
        kopierfaden.execute { Anhangkopien.raeume(ordner) }
    }

    private var wartend: MethodChannel.Result? = null
    private var laufendeNummer = 0

    /** Ob die offene Auswahl mehrere Dateien zulaesst ("waehlenMehrere"), und
     *  wie viele davon hoechstens geoeffnet werden. Dieselbe Anfragenummer wie
     *  "waehlen" — es ist ohnehin nur eine Auswahl gleichzeitig offen, und
     *  MainActivity muss davon nichts wissen. */
    private var wartendMehrere = false
    private var hoechstens = 1

    override fun onMethodCall(aufruf: MethodCall, ergebnis: MethodChannel.Result) {
        when (aufruf.method) {
            "waehlen" -> waehlen(ergebnis)
            "waehlenMehrere" -> waehlen(
                ergebnis,
                mehrere = true,
                nurBilder = aufruf.argument<Boolean>("nurBilder") ?: false,
                bis = aufruf.argument<Int>("hoechstens") ?: 30,
            )
            "gibFrei" -> {
                gibFrei(aufruf.argument<String>("zettel"))
                ergebnis.success(null)
            }
            "oeffne" -> ergebnis.success(
                oeffne(aufruf.argument<String>("pfad"), aufruf.argument<String>("name")))
            "teile" -> ergebnis.success(
                teile(aufruf.argument<String>("pfad"), aufruf.argument<String>("name")))
            "ohneDatenlimit" -> ergebnis.success(ohneDatenlimit())
            "speichern" -> speichern(
                aufruf.argument<String>("pfad"), aufruf.argument<String>("name"), ergebnis)
            else -> ergebnis.notImplemented()
        }
    }

    private fun waehlen(
        ergebnis: MethodChannel.Result,
        mehrere: Boolean = false,
        nurBilder: Boolean = false,
        bis: Int = 1,
    ) {
        if (wartend != null) {
            // Zwei Auswahldialoge gleichzeitig gibt es nicht. Ohne diese
            // Zeile bliebe der erste Aufruf fuer immer haengen.
            ergebnis.error("laeuft", "Es ist schon eine Auswahl offen", null)
            return
        }
        wartend = ergebnis
        wartendMehrere = mehrere
        hoechstens = if (bis < 1) 1 else bis

        // ACTION_OPEN_DOCUMENT und NICHT ACTION_GET_CONTENT: letzteres darf
        // dem Aufrufer eine fluechtige Kopie geben und kennt keine dauerhafte
        // Freigabe. OPEN_DOCUMENT gibt einen langlebigen Zeiger auf das
        // Original — und genau das wird hier gebraucht.
        val absicht = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            // NUR BILDER, wenn "Fotos auswaehlen" fragt: der Dialog zeigt dann
            // die Bilder des Geraets statt aller Ordner.
            type = if (nurBilder) "image/*" else "*/*"
            if (mehrere) putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
        }
        try {
            val a = traeger ?: throw ActivityNotFoundException("kein Bildschirm")
            a.startActivityForResult(absicht, ANFRAGE_WAEHLEN)
        } catch (e: ActivityNotFoundException) {
            wartend = null
            wartendMehrere = false
            ergebnis.error("keineAuswahl", "Kein Dateiwaehler auf diesem Geraet", null)
        }
    }

    /** Das offene "Speichern unter": wem geantwortet wird, was gespeichert
     *  wird, und der vorgeschlagene Name. */
    private class Speicherwunsch(
        val ergebnis: MethodChannel.Result, val quelle: String, val name: String)

    private var speichernWartend: Speicherwunsch? = null

    /**
     * "Speichern unter" des Systems. Die Quelle ist eine Datei im privaten
     * Bereich von BitDM (die fertige, verschluesselte Sicherung, ein
     * exportierter Chat, die Einladung als Bild); kopiert wird
     * erst, wenn der Nutzer einen Ort gewaehlt hat — auf dem Kopierfaden, nicht
     * auf dem Hauptfaden.
     *
     * Antwort: der Name, unter dem die Datei jetzt wirklich da ist. Null, wenn
     * abgebrochen wurde. Liess sie sich nicht nachlesen ([schreibeGeprueft]),
     * eine Map mit "name" und "ungeprueft".
     */
    private fun speichern(pfad: String?, name: String?, ergebnis: MethodChannel.Result) {
        if (pfad == null || speichernWartend != null) {
            ergebnis.error("laeuft", "Es ist schon ein Speichern offen", null)
            return
        }
        speichernWartend = Speicherwunsch(ergebnis, pfad, name ?: "")
        val absicht = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            // DIE ART, DIE ZUR ENDUNG GEHOERT, und nicht [mimeTyp]: passt sie
            // nicht zusammen, haengt Android eine zweite Endung an
            // ("chat.html.txt"). Eine Sicherung (.bitdm) hat keine.
            type = MimeTypeMap.getSingleton().getMimeTypeFromExtension(
                (name ?: "").substringAfterLast('.', "").lowercase())
                ?: "application/octet-stream"
            putExtra(Intent.EXTRA_TITLE, name ?: "bitdm-sicherung.bin")
        }
        try {
            val a = traeger ?: throw ActivityNotFoundException("kein Bildschirm")
            a.startActivityForResult(absicht, ANFRAGE_SPEICHERN)
        } catch (e: ActivityNotFoundException) {
            speichernWartend = null
            ergebnis.error("keineAuswahl", "Kein Dateiwaehler auf diesem Geraet", null)
        }
    }

    private fun brichDialogeAb() {
        wartend?.let {
            wartend = null
            wartendMehrere = false
            it.success(null)
        }
        speichernWartend?.let {
            speichernWartend = null
            it.ergebnis.success(null)
        }
    }

    /** Wird aus MainActivity.onActivityResult gerufen, fuer ANFRAGE_SPEICHERN. */
    fun gespeichert(ergebnisCode: Int, daten: Intent?) {
        val wunsch = speichernWartend ?: return
        val warte = wunsch.ergebnis
        speichernWartend = null
        val uri = if (ergebnisCode == Activity.RESULT_OK) daten?.data else null
        if (uri == null) {
            warte.success(null)
            return
        }
        kopierfaden.execute {
            try {
                val geprueft = schreibeGeprueft(File(wunsch.quelle), uri)
                // DER GEWAEHLTE NAME, nicht der vorgeschlagene: im Dialog laesst
                // er sich aendern, und bei einem vergebenen haengt Android "(1)"
                // an. Wer die Datei spaeter sucht, braucht den richtigen.
                val name = anzeigename(uri) ?: wunsch.name
                hauptfaden.post {
                    warte.success(
                        if (geprueft) name else mapOf("name" to name, "ungeprueft" to true))
                }
            } catch (e: Exception) {
                // Das Ziel hat der Dialog schon angelegt. Leer oder halb
                // geschrieben sieht es aus wie eine gespeicherte Datei.
                try {
                    DocumentsContract.deleteDocument(activity.contentResolver, uri)
                } catch (_: Exception) {
                }
                hauptfaden.post { warte.error("speichern", e.message, null) }
            }
        }
    }

    /**
     * Schreibt [quelle] nach [uri]. Rueckgabe: true, wenn die Datei dort
     * nachweislich GANZ angekommen ist. Eine Ausnahme, wenn nicht.
     *
     * WARUM NICHT EINFACH openOutputStream: bei vollem Speicher nimmt Android
     * die Bytes erst einmal an und merkt beim Wegschreiben, dass der Platz
     * fehlt. Den Fehler dabei verschluckt das Schliessen des Stroms. Bis
     * 22.12.2026 meldete BitDM deshalb "Gespeichert", und die Sicherung war
     * abgeschnitten — also wertlos, was erst beim Einspielen auffiel.
     *
     * Darum zweierlei: fsync, das den Fehler wirklich nennt, und danach alles
     * noch einmal lesen und mit der Quelle vergleichen. Das Lesen faengt auch
     * Anbieter, die fsync nicht kennen.
     *
     * FALSE HEISST: angenommen, aber nicht nachzulesen. Ein Anbieter in der
     * Cloud uebernimmt die Datei erst nach dem Schliessen, manche erst nach
     * dem Hochladen; bis dahin liest man dort noch die leere. Das ist kein
     * Beweis, dass etwas fehlt — die Datei deshalb zu loeschen, naehme eine
     * gute Sicherung weg. Die Oberflaeche sagt, dass nachzusehen ist.
     */
    private fun schreibeGeprueft(quelle: File, uri: Uri): Boolean {
        val pfd = zumSchreiben(uri)
        try {
            // VORHER FRAGEN: auf einem vollen Laufwerk kam einmal von neun Malen
            // alles heil zurueck, weil das Nachlesen unten noch aus dem
            // Zwischenspeicher bedient wurde. Ein Rohr hat keine Bloecke.
            val platz = try { Os.fstatvfs(pfd.fileDescriptor) } catch (_: ErrnoException) { null }
            if (platz != null && platz.f_blocks > 0 &&
                platz.f_bavail * platz.f_frsize < quelle.length()) {
                throw java.io.IOException("kein Platz")
            }
            val aus = java.io.FileOutputStream(pfd.fileDescriptor)
            val n = quelle.inputStream().use { it.copyTo(aus, 1 shl 18) }
            try {
                // Lag dort schon eine laengere Datei, bliebe ihr Ende stehen
                // (nicht jeder Anbieter leert beim Oeffnen).
                Os.ftruncate(pfd.fileDescriptor, n)
            } catch (_: ErrnoException) {
                // Ein Rohr hat keine Laenge.
            }
            try {
                Os.fsync(pfd.fileDescriptor)
            } catch (e: ErrnoException) {
                // EINVAL, ENOSYS: hier gibt es kein fsync. Alles andere (voll,
                // Fehler beim Schreiben) heisst: nicht gespeichert.
                if (e.errno != OsConstants.EINVAL && e.errno != OsConstants.ENOSYS) {
                    throw java.io.IOException(e)
                }
            }
            pfd.close()
        } catch (e: Exception) {
            try { pfd.closeWithError(e.message ?: "") } catch (_: Exception) {}
            throw e
        }

        val oertlich = uri.authority in OERTLICH
        if (!oertlich && quelle.length() > NACHLESEN_FERN) return false
        return Dateivergleich.probe(oertlich) {
            app.contentResolver.openInputStream(uri)?.use { ziel ->
                quelle.inputStream().use { Dateivergleich.gleich(it, ziel) }
            } ?: false
        }
    }

    /** "wt" leert eine vorhandene Datei vorher. Nicht jeder Anbieter kennt es. */
    private fun zumSchreiben(uri: Uri): ParcelFileDescriptor {
        for (art in listOf("wt", "w")) {
            try {
                app.contentResolver.openFileDescriptor(uri, art)?.let { return it }
            } catch (e: Exception) {
                if (art == "w") throw e
            }
        }
        throw java.io.IOException("Ziel laesst sich nicht oeffnen")
    }

    private fun anzeigename(uri: Uri): String? = try {
        app.contentResolver.query(
            uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
            if (c.moveToFirst() && !c.isNull(0)) c.getString(0).takeIf { it.isNotBlank() } else null
        }
    } catch (_: Exception) {
        null
    }

    /** Wird aus MainActivity.onActivityResult gerufen. */
    fun antwort(ergebnisCode: Int, daten: Intent?) {
        val warte = wartend ?: return
        wartend = null
        if (wartendMehrere) {
            wartendMehrere = false
            antwortMehrere(warte, ergebnisCode, daten)
            return
        }

        val uri = if (ergebnisCode == Activity.RESULT_OK) daten?.data else null
        if (uri == null) {
            // Abgebrochen. Kein Fehler — null heisst "der Nutzer wollte nicht".
            warte.success(null)
            return
        }

        try {
            // Ueberlebt den Prozesstod. Bei drei Gigabyte kein Luxus: der
            // Versand laeuft minutenlang, und ein fortgesetzter muss die
            // Quelle spaeter wiederfinden.
            activity.contentResolver.takePersistableUriPermission(
                uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
        } catch (_: SecurityException) {
            // Nicht jeder Anbieter erlaubt das. Fuer den Versand jetzt sofort
            // reicht die fluechtige Freigabe aus dem Intent.
        }

        var name = "datei"
        var groesse = -1L
        try {
            activity.contentResolver.query(uri, null, null, null, null)?.use { c ->
                if (c.moveToFirst()) {
                    val ni = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (ni >= 0 && !c.isNull(ni)) name = c.getString(ni)
                    val gi = c.getColumnIndex(OpenableColumns.SIZE)
                    // getLong UND NICHT getInt. Genau daran zerbricht
                    // file_selector oberhalb von zwei Gigabyte.
                    if (gi >= 0 && !c.isNull(gi)) groesse = c.getLong(gi)
                }
            }
        } catch (_: Exception) {
            // Ein Anbieter, der keine Auskunft gibt. Groesse kommt dann aus
            // dem Deskriptor.
        }

        val pfd = try {
            activity.contentResolver.openFileDescriptor(uri, "r")
        } catch (e: Exception) {
            null
        }
        if (pfd == null) {
            warte.error("nichtLesbar", "Diese Datei laesst sich nicht oeffnen", null)
            return
        }

        // DER FALL, DER NICHT GEHT: eine Pipe. Kein positionierbarer
        // Deskriptor, also kein stueckweiser Versand — und stillschweigend
        // drei Gigabyte in den Zwischenspeicher zu kopieren ist keine
        // Loesung, sondern eine versteckte.
        val statGroesse = pfd.statSize
        if (statGroesse < 0) {
            pfd.close()
            warte.error("nichtAufDemGeraet",
                "Diese Datei liegt nicht auf dem Geraet. Lade sie erst herunter.", null)
            return
        }
        if (groesse < 0) groesse = statGroesse

        val zettel = "d${laufendeNummer++}"
        val ohneKopie = "/proc/self/fd/${pfd.fd}"

        // ═══════════ NACHSEHEN, OB DER KURZE WEG HIER WIRKLICH GEHT
        //
        // AM 26.07.2026 AUF EINEM ECHTEN GERAET GESCHEITERT:
        //   PathAccessException, /proc/self/fd/124, Permission denied (13)
        //
        // Der Grund steht nicht in der Anleitung zu SAF, ist aber logisch:
        // /proc/self/fd/<nr> zu OEFFNEN ist kein Duplizieren des Deskriptors,
        // sondern ein neues open() auf die dahinterliegende Datei — mit einer
        // neuen Rechtepruefung. Die Freigabe von SAF gilt aber dem URI, nicht
        // dem Pfad. Bei allem, was dem Medienspeicher gehoert (Download,
        // Bilder, alles ueber DocumentsUI), gehoert die Datei der Gruppe
        // media_rw, und diese App ist nicht darin. Ergebnis: EACCES.
        //
        // Wo es GEHT — Dateien im eigenen Bereich der App, manche Anbieter —
        // bleibt der kopierfreie Weg. Deshalb wird er nicht aufgegeben,
        // sondern geprueft: ein open() auf die ersten Bytes kostet nichts und
        // sagt die Wahrheit ueber genau diese Datei.
        val gehtOhneKopie = try {
            java.io.FileInputStream(ohneKopie).use { it.read() }
            true
        } catch (_: Exception) {
            false
        }

        if (gehtOhneKopie) {
            offene[zettel] = pfd
            warte.success(mapOf(
                // Der Kern oeffnet diesen Pfad und bekommt einen eigenen
                // Deskriptor. Solange der hier offen ist, zeigt er auf
                // dieselbe Datei.
                "pfad" to ohneKopie,
                "name" to name,
                "groesse" to groesse,
                "zettel" to zettel,
                "kopiert" to false,
            ))
            return
        }

        // ═══════════ SONST KOPIEREN — aus dem SCHON OFFENEN Deskriptor
        //
        // FileInputStream(pfd.fileDescriptor) oeffnet nichts neu, es liest aus
        // dem Deskriptor, den der ContentResolver hergegeben hat. Genau daran
        // scheitert der Weg oben, und genau deshalb geht dieser hier.
        //
        // DAS KOSTET, und zwar sichtbar: eine 3-GB-Datei liegt danach zweimal
        // auf dem Telefon, und das Kopieren laeuft vor dem ersten
        // uebertragenen Byte. Es ist trotzdem besser als die Alternative, denn
        // die Alternative war: geht nicht.
        // AUF EINEM EIGENEN FADEN, nicht hier.
        //
        // Diese Methode laeuft im Ergebnis eines onActivityResult, also auf
        // dem Haupt-Thread. Ein 2-GB-Video zu kopieren dauert dort Minuten,
        // in denen kein Bild gezeichnet und kein Tippen verarbeitet wird —
        // nach fuenf Sekunden zeigt Android "BitDM reagiert nicht". Tippt der
        // Nutzer dann auf "Schliessen", ist die Auswahl weg und die halbe
        // Kopie liegt im Zwischenspeicher.
        //
        // Der Fehler stammt vom 26.07.2026 und ist beim Beheben eines anderen
        // entstanden: der Rueckfall aufs Kopieren war richtig, nur am
        // falschen Ort. Ein Suchagent hat ihn noch am selben Tag gefunden.
        //
        // `warte` DARF NUR VOM HAUPT-THREAD gerufen werden — das ist eine
        // Auflage von Flutter, keine Empfehlung. Deshalb Executor fuer die
        // Arbeit, Handler fuer die Antwort, genau wie in KryptoKanal.kt.
        val ziel = Anhangkopien.datei(activity.cacheDir, zettel)
        val fd = pfd.fileDescriptor
        kopierfaden.execute {
            var fehler: String? = null
            try {
                java.io.FileInputStream(fd).use { ein ->
                    java.io.FileOutputStream(ziel).use { aus ->
                        ein.copyTo(aus, 1 shl 20)
                    }
                }
            } catch (e: Throwable) {
                // AUCH Throwable: bei einer vollen Platte kommt hier ein
                // IOException, bei einem zerrissenen Deskriptor auch anderes.
                // Was hier durchschlaegt, reisst sonst den Faden mit.
                fehler = e.javaClass.simpleName
                try { ziel.delete() } catch (_: Exception) {}
            } finally {
                // Der Deskriptor wird nach dem Kopieren nicht mehr gebraucht.
                try { pfd.close() } catch (_: Exception) {}
            }

            val grund = fehler
            hauptfaden.post {
                if (grund != null) {
                    warte.error("nichtLesbar",
                        "Diese Datei laesst sich nicht lesen ($grund)", null)
                } else {
                    kopien[zettel] = ziel
                    warte.success(mapOf(
                        "pfad" to ziel.absolutePath,
                        "name" to name,
                        "groesse" to ziel.length(),
                        "zettel" to zettel,
                        "kopiert" to true,
                    ))
                }
            }
        }
    }

    /**
     * Die Antwort auf "waehlenMehrere": eine Liste derselben Karten wie bei
     * "waehlen", dazu, wie viele weggelassen wurden.
     *
     * ALLES AUF DEM KOPIERFADEN, nicht nur das Kopieren: bei dreissig Fotos
     * reichen schon die Abfragen beim ContentResolver und das Probeoeffnen, um
     * den Hauptfaden spuerbar anzuhalten. Die Ergebnisse gehen gesammelt auf
     * den Hauptfaden zurueck — [offene] und [kopien] gehoeren ihm, dort
     * arbeitet auch gibFrei().
     *
     * KEINE DAUERHAFTE FREIGABE (takePersistableUriPermission) wie bei einer
     * einzelnen Datei: Android haelt davon je App nur eine begrenzte Zahl, und
     * Fotos werden sofort gesendet und danach nicht wieder gelesen.
     */
    private fun antwortMehrere(warte: MethodChannel.Result, ergebnisCode: Int, daten: Intent?) {
        val uris = mutableListOf<Uri>()
        if (ergebnisCode == Activity.RESULT_OK && daten != null) {
            val clip = daten.clipData
            if (clip != null) {
                for (i in 0 until clip.itemCount) {
                    clip.getItemAt(i).uri?.let { uris.add(it) }
                }
            } else {
                daten.data?.let { uris.add(it) }
            }
        }
        if (uris.isEmpty()) {
            // Abgebrochen — wie bei einer einzelnen Datei: null.
            warte.success(null)
            return
        }
        val genommen = uris.take(hoechstens)
        val zuViele = uris.size - genommen.size
        // Die Zettel hier vergeben, auf dem Hauptfaden: laufendeNummer gehoert
        // ihm.
        val zettel = genommen.map { "d${laufendeNummer++}" }
        try {
            kopierfaden.execute {
                val fertig = mutableListOf<Map<String, Any>>()
                val neuOffen = mutableMapOf<String, ParcelFileDescriptor>()
                val neuKopiert = mutableMapOf<String, File>()
                var ausgelassen = 0
                for (i in genommen.indices) {
                    val eintrag = try {
                        oeffneEine(genommen[i], zettel[i], neuOffen, neuKopiert)
                    } catch (_: Throwable) {
                        null
                    }
                    if (eintrag == null) ausgelassen++ else fertig.add(eintrag)
                }
                val weggelassen = ausgelassen
                hauptfaden.post {
                    offene.putAll(neuOffen)
                    kopien.putAll(neuKopiert)
                    warte.success(mapOf(
                        "dateien" to fertig,
                        "ausgelassen" to weggelassen,
                        "zuViele" to zuViele,
                    ))
                }
            }
        } catch (_: java.util.concurrent.RejectedExecutionException) {
            // Nach raeumeAuf(): die App geht gerade zu.
            warte.error("nichtLesbar", "Die Auswahl laesst sich gerade nicht oeffnen", null)
        }
    }

    /**
     * Eine Datei aus einer Mehrfachauswahl, mit denselben Schritten wie in
     * [antwort]: Name und Groesse erfragen, Deskriptor oeffnen, eine Pipe
     * ablehnen, den kurzen Weg pruefen, sonst kopieren. Laeuft auf dem
     * Kopierfaden. Null heisst: diese eine geht nicht, die anderen schon.
     */
    private fun oeffneEine(
        uri: Uri,
        zettel: String,
        offen: MutableMap<String, ParcelFileDescriptor>,
        kopiert: MutableMap<String, File>,
    ): Map<String, Any>? {
        var name = "datei"
        var groesse = -1L
        try {
            activity.contentResolver.query(uri, null, null, null, null)?.use { c ->
                if (c.moveToFirst()) {
                    val ni = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (ni >= 0 && !c.isNull(ni)) name = c.getString(ni)
                    val gi = c.getColumnIndex(OpenableColumns.SIZE)
                    // getLong, nicht getInt — siehe antwort().
                    if (gi >= 0 && !c.isNull(gi)) groesse = c.getLong(gi)
                }
            }
        } catch (_: Exception) {
            // Groesse kommt dann aus dem Deskriptor.
        }

        val gefunden: ParcelFileDescriptor? = try {
            activity.contentResolver.openFileDescriptor(uri, "r")
        } catch (_: Exception) {
            null
        }
        val pfd = gefunden ?: return null

        // Eine Pipe (Cloud): nicht positionierbar, also nicht zu senden.
        val statGroesse = pfd.statSize
        if (statGroesse < 0) {
            try { pfd.close() } catch (_: Exception) {}
            return null
        }
        if (groesse < 0) groesse = statGroesse

        val ohneKopie = "/proc/self/fd/${pfd.fd}"
        val gehtOhneKopie = try {
            java.io.FileInputStream(ohneKopie).use { it.read() }
            true
        } catch (_: Exception) {
            false
        }
        if (gehtOhneKopie) {
            offen[zettel] = pfd
            return mapOf(
                "pfad" to ohneKopie,
                "name" to name,
                "groesse" to groesse,
                "zettel" to zettel,
                "kopiert" to false,
            )
        }

        val ziel = Anhangkopien.datei(activity.cacheDir, zettel)
        try {
            java.io.FileInputStream(pfd.fileDescriptor).use { ein ->
                java.io.FileOutputStream(ziel).use { aus -> ein.copyTo(aus, 1 shl 20) }
            }
        } catch (_: Throwable) {
            try { ziel.delete() } catch (_: Exception) {}
            return null
        } finally {
            try { pfd.close() } catch (_: Exception) {}
        }
        kopiert[zettel] = ziel
        return mapOf(
            "pfad" to ziel.absolutePath,
            "name" to name,
            "groesse" to ziel.length(),
            "zettel" to zettel,
            "kopiert" to true,
        )
    }

    private fun gibFrei(zettel: String?) {
        val z = zettel ?: return
        offene.remove(z)?.let {
            try {
                it.close()
            } catch (_: Exception) {
            }
        }
        // UND DIE KOPIE, falls es eine gab. Ohne das bliebe nach jedem
        // Anhang ein vollstaendiges Abbild im Zwischenspeicher liegen — bei
        // Videos in Gigabyte, und niemand wuesste, wovon das Telefon voll ist.
        kopien.remove(z)?.let {
            try {
                it.delete()
            } catch (_: Exception) {
            }
        }
    }

    /**
     * Reicht eine empfangene Datei an die App weiter, die sie oeffnen kann.
     *
     * Rueckgabe false, wenn keine kann — das ist eine Antwort und kein
     * Fehler, genau wie bei "oeffneApp" in MainActivity.
     */
    private fun oeffne(pfad: String?, name: String?): Boolean {
        val datei = pfad?.let { File(it) } ?: return false
        if (!datei.exists()) return false
        return try {
            val uri = FileProvider.getUriForFile(
                activity, activity.packageName + PROVIDER, datei)
            val absicht = Intent(Intent.ACTION_VIEW).apply {
                // FLAG_GRANT_READ_URI_PERMISSION ist der ganze Mechanismus:
                // die Ziel-App bekommt Leserecht auf GENAU diesen einen URI.
                // Ohne das Flag bekommt sie eine SecurityException, obwohl
                // der Provider stimmt. Ein Schreibrecht gibt es nicht — zum
                // Ansehen wird nicht geschrieben.
                setDataAndType(uri, mimeTyp(name ?: datei.name))
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            // Ueber den Auswahldialog: dann muss BitDM nicht wissen, welche
            // App es wird, und braucht deshalb auch keinen <queries>-Eintrag
            // im Manifest. Das passt zu der Entscheidung, QUERY_ALL_PACKAGES
            // zu vermeiden.
            val a = traeger ?: return false
            a.startActivity(Intent.createChooser(absicht, name))
            true
        } catch (e: ActivityNotFoundException) {
            false
        } catch (e: IllegalArgumentException) {
            // "Failed to find configured root" — die Datei liegt ausserhalb
            // dessen, was res/xml/dateipfade.xml freigibt. Das waere ein
            // Fehler im Programm, kein Grund abzustuerzen.
            false
        }
    }

    /**
     * Reicht eine entschluesselte Kopie ueber das Teilen-Menue weiter. Derselbe
     * FileProvider wie beim Oeffnen: Leserecht auf genau diese eine Datei.
     */
    private fun teile(pfad: String?, name: String?): Boolean {
        val datei = pfad?.let { File(it) } ?: return false
        if (!datei.exists()) return false
        return try {
            val uri = FileProvider.getUriForFile(
                activity, activity.packageName + PROVIDER, datei)
            val absicht = Intent(Intent.ACTION_SEND).apply {
                type = mimeTyp(name ?: datei.name)
                putExtra(Intent.EXTRA_STREAM, uri)
                // clipData, damit das Leserecht auch durch den Auswahldialog
                // hindurch bei der gewaehlten App ankommt.
                clipData = android.content.ClipData.newRawUri(null, uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            // BitDM selbst nicht anbieten, wie beim Teilen von Text
            // (MainActivity): in BitDM geht das mit "Weiterleiten".
            activity.startActivity(Intent.createChooser(absicht, null).apply {
                putExtra(Intent.EXTRA_EXCLUDE_COMPONENTS, arrayOf(
                    ComponentName(activity, TeilenEmpfang::class.java)))
            })
            true
        } catch (e: ActivityNotFoundException) {
            false
        } catch (e: IllegalArgumentException) {
            false // wie in oeffne()
        }
    }

    /**
     * Ob das aktive Netz nichts kostet (WLAN oder Kabel ohne Datenlimit). Fuer
     * "Fotos von selbst holen: nur im WLAN". Ein VPN erbt die Eigenschaft von
     * dem Netz darunter. Im Zweifel nein.
     */
    private fun ohneDatenlimit(): Boolean = try {
        val netze = activity.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        netze.getNetworkCapabilities(netze.activeNetwork)
            ?.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED) ?: false
    } catch (_: SecurityException) {
        false
    }

    private fun mimeTyp(name: String): String {
        val punkt = name.lastIndexOf('.')
        if (punkt <= 0 || punkt >= name.length - 1) return "*/*"
        val endung = name.substring(punkt + 1).lowercase()
        // Android leitet den Typ NICHT aus dem Inhalt ab. Bei "*/*" zeigt der
        // Auswahldialog alles, was in Frage kommt — das ist besser als ein
        // falscher Typ, der die richtige App ausschliesst.
        //
        // AKTIVE INHALTE ALS TEXT (seit 25.09.2026). Den Namen bestimmt die
        // Gegenstelle. Ein empfangenes "rechnung.html" oder ".svg" oeffnete
        // bis dahin der Browser — mit Skripten, Formularen und Nachladen von
        // fremden Servern, also mit der IP-Adresse des Empfaengers. Als
        // text/plain zeigt ein Texteditor den Inhalt, ohne ihn auszufuehren.
        if (endung in AKTIVE_ENDUNGEN) return "text/plain"
        val typ = MimeTypeMap.getSingleton().getMimeTypeFromExtension(endung) ?: return "*/*"
        return if (typ in AKTIVE_TYPEN) "text/plain" else typ
    }

    /** Beim Beenden: was noch offen ist, schliessen und wegraeumen. */
    fun raeumeAuf() {
        kopierfaden.shutdown()
        for (pfd in offene.values) {
            try {
                pfd.close()
            } catch (_: Exception) {
            }
        }
        offene.clear()
        for (datei in kopien.values) {
            try {
                datei.delete()
            } catch (_: Exception) {
            }
        }
        kopien.clear()

        // AUCH WAS EIN ABSTURZ HINTERLASSEN HAT. Wer nur die eigene Liste
        // aufraeumt, laesst nach jedem harten Beenden eine Leiche liegen.
        Anhangkopien.raeume(activity.cacheDir)
    }
}

/** Dateitypen, die ein Betrachter AUSFUEHRT statt nur zeigt — siehe DateiKanal.mimeTyp. */
private val AKTIVE_ENDUNGEN = setOf(
    "html", "htm", "xhtml", "shtml", "svg", "svgz", "mht", "mhtml", "js", "xml", "hta",
)
private val AKTIVE_TYPEN = setOf(
    "text/html", "application/xhtml+xml", "image/svg+xml", "application/xml",
    "text/xml", "text/javascript", "application/javascript", "application/x-javascript",
)
