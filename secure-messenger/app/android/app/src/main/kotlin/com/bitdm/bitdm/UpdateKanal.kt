package com.bitdm.bitdm

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageInstaller
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.InputStream
import java.io.OutputStream
import java.security.MessageDigest
import kotlin.concurrent.thread

/**
 * Kanal "bitdm/update": gibt eine geladene APK an den Paketinstallierer von
 * Android. Die Gegenstelle ist AndroidEinrichter in
 * lib/core/update/update_einrichter.dart.
 *
 * WAS HIER NICHT PASSIERT: still einrichten. Android fragt jedes Mal selbst,
 * und den Weg daran vorbei (`setRequireUserAction`) schliesst BitDM
 * ausdruecklich aus. Geladen wird auch nichts; das hat Dart auf einen Tipp hin
 * getan, nachdem der Nutzer Groesse und Herkunft gesehen hat.
 *
 * ZWEI SCHLOESSER. Der Pruefwert aus der unterschriebenen Liste wird gerechnet,
 * WAEHREND die Bytes in die Sitzung gehen: dazwischen gibt es keine Datei, die
 * jemand tauschen koennte. Und Android nimmt ein Update nur mit demselben
 * Zertifikat wie die installierte App und nie eine kleinere Baunummer.
 */
class UpdateKanal(private val app: Context) : MethodChannel.MethodCallHandler {

    companion object {
        const val KANAL = "bitdm/update"
    }

    private val hauptfaden = Handler(Looper.getMainLooper())

    override fun onMethodCall(aufruf: MethodCall, ergebnis: MethodChannel.Result) {
        when (aufruf.method) {
            "selbstInstalliert" -> ergebnis.success(selbstInstalliert())
            "installiere" -> {
                val pfad = aufruf.argument<String>("pfad")
                val groesse = aufruf.argument<Number>("groesse")?.toLong()
                val sha256 = aufruf.argument<String>("sha256")
                if (pfad == null || groesse == null || sha256 == null) {
                    ergebnis.success("aufruf")
                    return
                }
                if (!app.packageManager.canRequestPackageInstalls()) {
                    // Android fuehrt zum Schalter nur fuer BitDM. Danach tippt
                    // man noch einmal auf "Installieren".
                    ergebnis.success(if (zeigeErlaubnis()) "abgelehnt" else "erlaubnis")
                    return
                }
                // 60 MB kopieren und dabei rechnen: nicht auf dem Hauptfaden.
                thread(name = "bitdm-update") {
                    val antwort = try {
                        uebergib(File(pfad), groesse, sha256)
                    } catch (e: Exception) {
                        // Etwa kein Platz mehr. BitDM laeuft weiter wie vorher.
                        e.javaClass.simpleName
                    }
                    hauptfaden.post { ergebnis.success(antwort) }
                }
            }
            else -> ergebnis.notImplemented()
        }
    }

    /**
     * Ob diese App von Hand installiert wurde, aus der APK von uns. Kam sie aus
     * einem Laden (F-Droid, Obtainium, Play ...), aktualisiert der sie auch.
     */
    private fun selbstInstalliert(): Boolean = try {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val quelle = app.packageManager.getInstallSourceInfo(app.packageName)
            Herkunft.vonHand(
                quelle.installingPackageName,
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE)
                    quelle.updateOwnerPackageName else null,
                app.packageName)
        } else {
            @Suppress("DEPRECATION")
            Herkunft.vonHand(app.packageManager.getInstallerPackageName(app.packageName),
                null, app.packageName)
        }
    } catch (_: Exception) {
        // Unbekannt heisst: nur der Hinweis.
        false
    }

    private fun zeigeErlaubnis(): Boolean = try {
        app.startActivity(
            Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:${app.packageName}"))
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        true
    } catch (_: Exception) {
        // Manche Geraete haben die Seite nicht, oder eine Firma sperrt sie.
        false
    }

    private fun uebergib(apk: File, groesse: Long, sha256: String): String {
        val installierer = app.packageManager.packageInstaller
        // Was ein frueherer Versuch liegen liess, belegt sonst Platz.
        for (alt in installierer.mySessions) {
            try {
                installierer.abandonSession(alt.sessionId)
            } catch (_: Exception) {
                // Schon weg.
            }
        }
        val wie = PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL)
        wie.setAppPackageName(app.packageName)
        wie.setSize(groesse)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            wie.setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_REQUIRED)
        }
        val nummer = installierer.createSession(wie)
        installierer.openSession(nummer).use { sitzung ->
            var gut = false
            try {
                sitzung.openWrite("bitdm.apk", 0, groesse).use { aus ->
                    gut = apk.inputStream().use {
                        Herkunft.kopiereGeprueft(it, aus, groesse, sha256)
                    }
                    if (gut) sitzung.fsync(aus)
                }
                if (!gut) return "falscheDatei"
                val antwort = Intent(app, UpdateEmpfang::class.java)
                    .setPackage(app.packageName)
                var art = PendingIntent.FLAG_UPDATE_CURRENT
                // Android traegt sein Ergebnis erst ein; der Empfaenger ist nur
                // fuer das System und BitDM erreichbar.
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    art = art or PendingIntent.FLAG_MUTABLE
                }
                sitzung.commit(
                    PendingIntent.getBroadcast(app, nummer, antwort, art).intentSender)
                return "uebergeben"
            } catch (e: Exception) {
                gut = false
                throw e
            } finally {
                if (!gut) sitzung.abandon()
            }
        }
    }
}

/** Die Teile ohne Android, damit der JVM-Test sie fassen kann (HerkunftTest.kt). */
internal object Herkunft {
    /**
     * Der Installierer des Systems: so traegt sich eine APK ein, die jemand
     * aus dem Browser oder dem Dateimanager geoeffnet hat.
     */
    private val VON_HAND = setOf(
        "com.android.packageinstaller",
        "com.google.android.packageinstaller",
        "com.miui.packageinstaller",
    )

    /**
     * [installierer] hat die App installiert, [besitzer] hat sich als einziger
     * eingetragen, der sie aktualisieren darf (ab Android 14).
     *
     * ALLES UNBEKANNTE GILT ALS LADEN. Dann zeigt BitDM nur den Hinweis; einem
     * Laden ins Handwerk zu pfuschen, waere der schlimmere Fehler.
     */
    fun vonHand(installierer: String?, besitzer: String?, ich: String): Boolean =
        (besitzer == null || besitzer == ich) &&
            (installierer == null || installierer == ich || installierer in VON_HAND)

    /** Kopiert und sagt, ob es genau [groesse] Bytes mit [sha256] waren. */
    fun kopiereGeprueft(
        ein: InputStream, aus: OutputStream, groesse: Long, sha256: String,
    ): Boolean {
        val summe = MessageDigest.getInstance("SHA-256")
        val stueck = ByteArray(1 shl 16)
        var da = 0L
        while (true) {
            val n = ein.read(stueck)
            if (n < 0) break
            da += n
            // Mehr als angekuendigt schreibt hier niemand.
            if (da > groesse) return false
            summe.update(stueck, 0, n)
            aus.write(stueck, 0, n)
        }
        return da == groesse &&
            summe.digest().joinToString("") { "%02x".format(it) } == sha256
    }
}

/**
 * Was der Paketinstallierer nach [UpdateKanal] sagt: erst "der Nutzer muss
 * noch zustimmen", dann wie es ausging. Klappt es, beendet Android BitDM dabei
 * und dieser Empfaenger erfaehrt nichts mehr davon.
 */
class UpdateEmpfang : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.getIntExtra(PackageInstaller.EXTRA_STATUS, Int.MIN_VALUE)) {
            PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                val frage = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    intent.getParcelableExtra(Intent.EXTRA_INTENT, Intent::class.java)
                } else {
                    @Suppress("DEPRECATION") intent.getParcelableExtra(Intent.EXTRA_INTENT)
                }
                try {
                    context.startActivity(frage!!.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                } catch (_: Exception) {
                    BitdmMaschine.updateGescheitert()
                }
            }
            // "Abbrechen" getippt: es bleibt, wie es war, und die Karte steht
            // noch da.
            PackageInstaller.STATUS_SUCCESS,
            PackageInstaller.STATUS_FAILURE_ABORTED -> Unit
            else -> BitdmMaschine.updateGescheitert()
        }
    }
}
