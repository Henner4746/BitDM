package com.bitdm.bitdm

import android.app.Activity
import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.CancellationSignal
import android.os.Handler
import android.os.Looper
import androidx.credentials.CreateCredentialResponse
import androidx.credentials.CreatePasswordRequest
import androidx.credentials.CredentialManager
import androidx.credentials.CredentialManagerCallback
import androidx.credentials.GetCredentialRequest
import androidx.credentials.GetCredentialResponse
import androidx.credentials.GetPasswordOption
import androidx.credentials.PasswordCredential
import androidx.credentials.exceptions.CreateCredentialCancellationException
import androidx.credentials.exceptions.CreateCredentialException
import androidx.credentials.exceptions.CreateCredentialNoCreateOptionException
import androidx.credentials.exceptions.CreateCredentialProviderConfigurationException
import androidx.credentials.exceptions.CreateCredentialUnsupportedException
import androidx.credentials.exceptions.GetCredentialCancellationException
import androidx.credentials.exceptions.GetCredentialException
import androidx.credentials.exceptions.GetCredentialProviderConfigurationException
import androidx.credentials.exceptions.GetCredentialUnsupportedException
import androidx.credentials.exceptions.NoCredentialException
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Die zwoelf Woerter an einen Passwortmanager geben und wieder holen, ueber die
 * Schnittstelle des Systems (Credential Manager). Die Gegenstelle ist
 * lib/core/passwortmanager_geraet.dart.
 *
 * ERST AB ANDROID 14. Davor kennt das System keine Passwortmanager, die sich hier
 * anmelden, und es ginge nur ueber die Play-Dienste. Die hat BitDM nicht.
 *
 * KEIN WORT UND KEIN FEHLERTEXT VERLAESST DIESE DATEI AUSSER ALS ERGEBNIS. Was das System
 * oder ein Passwortmanager als Meldung mitgibt, ist fremder Text und koennte den Eintrag
 * enthalten: heraus geht nur eine Kennung, und protokolliert wird nichts.
 *
 * NIE VON SELBST AUSWAEHLEN (isAutoSelectAllowed = false): der Nutzer sieht immer, was
 * BitDM bekommt.
 */
class PasswortmanagerKanal(private val activity: Activity) : MethodChannel.MethodCallHandler {

    companion object {
        const val KANAL = "bitdm/passwortmanager"

        // Dieselben Kennungen wie in passwortmanager_geraet.dart.
        const val GESPEICHERT = "gespeichert"
        const val GEHOLT = "geholt"
        const val ABGEBROCHEN = "abgebrochen"
        const val NICHTS_DA = "nichtsDa"
        const val FEHLER = "fehler"

        /** Das Fenster des Systems, in dem man den Passwortmanager waehlt. */
        private const val AUSWAHL = "com.android.credentialmanager"

        fun geht(context: Context): Boolean =
            Build.VERSION.SDK_INT >= 34 &&
                context.packageManager.hasSystemFeature(PackageManager.FEATURE_CREDENTIALS)

        fun kennung(e: Exception): String = when (e) {
            is CreateCredentialCancellationException,
            is GetCredentialCancellationException -> ABGEBROCHEN
            is CreateCredentialNoCreateOptionException,
            is CreateCredentialProviderConfigurationException,
            is CreateCredentialUnsupportedException,
            is NoCredentialException,
            is GetCredentialProviderConfigurationException,
            is GetCredentialUnsupportedException -> NICHTS_DA
            else -> FEHLER
        }
    }

    /** Der laufende Auftrag. Es gibt hoechstens einen. */
    private var offen: MethodChannel.Result? = null
    private var abbruch: CancellationSignal? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "geht" -> result.success(geht(activity))
            "speichere" -> {
                val name = call.argument<String>("name")
                val woerter = call.argument<String>("woerter")
                if (name.isNullOrEmpty() || woerter.isNullOrEmpty()) {
                    result.success(mapOf("stand" to FEHLER))
                } else {
                    beginne(result) { speichere(name, woerter) }
                }
            }
            "hole" -> beginne(result) { hole() }
            "brichAb" -> {
                raeumeWeg()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun beginne(result: MethodChannel.Result, tun: () -> Unit) {
        if (offen != null) {
            result.success(mapOf("stand" to FEHLER))
            return
        }
        if (!geht(activity)) {
            result.success(mapOf("stand" to NICHTS_DA))
            return
        }
        offen = result
        abbruch = CancellationSignal()
        try {
            tun()
        } catch (e: Exception) {
            antworte(kennung(e))
        }
    }

    /** [an]: wer gefragt hat. Eine spaete Antwort traefe sonst den naechsten Auftrag. */
    private fun antworte(stand: String, text: String? = null, an: MethodChannel.Result? = offen) {
        if (an == null || an !== offen) return
        offen = null
        abbruch = null
        an.success(mapOf("stand" to stand, "text" to text))
    }

    private fun speichere(name: String, woerter: String) {
        val an = offen
        CredentialManager.create(activity).createCredentialAsync(
            activity,
            CreatePasswordRequest(id = name, password = woerter),
            abbruch,
            activity.mainExecutor,
            object : CredentialManagerCallback<CreateCredentialResponse, CreateCredentialException> {
                override fun onResult(result: CreateCredentialResponse) = antworte(GESPEICHERT, an = an)
                override fun onError(e: CreateCredentialException) = antworte(kennung(e), an = an)
            })
    }

    private fun hole() {
        val an = offen
        CredentialManager.create(activity).getCredentialAsync(
            activity,
            GetCredentialRequest(listOf(GetPasswordOption(isAutoSelectAllowed = false))),
            abbruch,
            activity.mainExecutor,
            object : CredentialManagerCallback<GetCredentialResponse, GetCredentialException> {
                override fun onResult(result: GetCredentialResponse) {
                    val eintrag = result.credential as? PasswordCredential
                    // Geprueft wird in Dart (Passwortmanager.strengeWoerter).
                    if (eintrag == null) antworte(FEHLER, an = an) else antworte(GEHOLT, eintrag.password, an)
                }

                override fun onError(e: GetCredentialException) = antworte(kennung(e), an = an)
            })
    }

    /** Geloescht, waehrend BitDM weggelegt war: das Fenster geht beim Zurueckkommen zu. */
    private var nochWeg = false

    /**
     * IN BitDM WURDE ALLES GELOESCHT, und der Auftrag laeuft noch: das Fenster mit dem Namen
     * des Eintrags geht zu, samt dem, was der Passwortmanager darueber gelegt hat.
     *
     * OHNE DAS ABBRUCHSIGNAL. Danach zeigt Android vier Sekunden lang "Anfrage von BitDM
     * abgebrochen", bei weggelegtem BitDM sogar auf dem Startbildschirm, und das Fenster in
     * der Aufgabe bleibt dabei stehen (gemessen am 28.12.2026, Android 16). Stattdessen ruft
     * BitDM sich selbst nach vorn: CLEAR_TOP schliesst alles, was in seiner Aufgabe darueber
     * liegt, ohne ein Wort. Dieselbe Absicht wie in TeilenEmpfang, aus denselben Gruenden.
     *
     * NUR, SOLANGE MAN DIE AUFGABE SIEHT: sonst spraenge BitDM von selbst auf. Und NACH DEM
     * LOESCHEN: das dauert rund 40 ms und soll sich die Zeit nicht mit dem Fenster teilen.
     * Darunter ist bis dahin auch schon der neue Bildschirm gezeichnet.
     */
    private fun raeumeWeg() {
        if (offen == null) return
        antworte(ABGEBROCHEN)
        nochWeg = true
        Handler(Looper.getMainLooper()).postDelayed({
            if (nochWeg && aufgabe()?.isVisible == true) schliesseDarueber()
        }, 150)
    }

    /**
     * Die Activity ist wieder zu sehen (MainActivity.onStart). Auch eine VERWAISTE AUSWAHL geht
     * zu: hat Android den Prozess inzwischen beendet, wartet hier niemand mehr auf sie.
     */
    fun sichtbar() {
        if (nochWeg || offen == null && aufgabe()?.topActivity?.packageName == AUSWAHL) {
            schliesseDarueber()
        }
    }

    /** Die Aufgabe, in der diese Activity liegt. */
    private fun aufgabe(): ActivityManager.RecentTaskInfo? = try {
        if (!geht(activity)) null
        else activity.getSystemService(ActivityManager::class.java).appTasks
            .map { it.taskInfo }.firstOrNull { it.taskId == activity.taskId }
    } catch (e: Exception) {
        null
    }

    private fun schliesseDarueber() {
        nochWeg = false
        try {
            activity.startActivity(Intent(activity, activity.javaClass)
                .setAction(Intent.ACTION_MAIN)
                .addCategory(Intent.CATEGORY_LAUNCHER)
                .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_NO_ANIMATION))
        } catch (e: Exception) {
            // Dann bleibt es, wie es war. Das Loeschen haelt das nicht auf.
        }
    }

    /**
     * Die Activity geht. NUR DANN wird abgebrochen: weggelegt und vielleicht gesperrt ist BitDM
     * schon, wenn der Passwortmanager zum Entsperren ein eigenes Fenster zeigt, und das muss er
     * duerfen. Zum Loeschen siehe [raeumeWeg].
     */
    fun loese() {
        nochWeg = false
        abbruch?.cancel()
        antworte(ABGEBROCHEN)
    }
}
