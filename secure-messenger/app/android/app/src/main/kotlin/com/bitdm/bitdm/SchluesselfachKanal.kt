package com.bitdm.bitdm

import android.os.Build
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.core.content.ContextCompat
import androidx.fragment.app.FragmentActivity
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import javax.crypto.AEADBadTagException
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * Der gesicherte Bereich des Geraets, mit eigenem Anmeldedialog.
 *
 * WARUM SELBST GESCHRIEBEN UND NICHT ueber flutter_secure_storage
 * Das Paket baut seinen Dialog mit `BiometricPrompt.Builder(applicationContext)`
 * und meldet sich nie an der Activity an. Ein Anmeldedialog ohne Activity
 * erscheint auf manchen Geraeten — auf Samsung regelmaessig nicht. Dann
 * passiert beim Antippen NICHTS: kein Dialog, kein Fehler, kein Hinweis.
 * Genau so war es am 25.07.2026 auf einem S25 Ultra.
 *
 * Hier laeuft der Dialog ueber androidx.biometric und die echte Activity. Das
 * ist der von Google vorgesehene Weg, und er ist der einzige, der auf allen
 * Herstellern gleich funktioniert.
 *
 * WAS DIESER KANAL TUT
 * Er verwahrt einen 32-Byte-Fachschluessel — nicht die Identitaet. Der
 * Schluessel, mit dem verwahrt wird, entsteht im gesicherten Bereich des
 * Geraets und verlaesst ihn nie: hineingereicht werden Daten, heraus kommen
 * sie verschluesselt. Ohne Anmeldung verweigert das Geraet die Rechnung, auch
 * mit Root, auch mit der Datei in der Hand.
 *
 * ZWEI GETRENNTE SCHLUESSEL, und das ist keine Ordnungsliebe: der eine laesst
 * NUR Fingerabdruck oder Gesicht zu, der andere die Geraetesperre. Waeren es
 * dieselben, waeren es keine zwei Faktoren, sondern einer mit zwei Namen —
 * und das Entfernen des einen naehme dem anderen den Schluessel mit.
 *
 * KEINE SAETZE IN DIESER DATEI. Die App kennt ihre Sprache, dieser Kanal
 * nicht: bis 22.12.2026 standen hier deutsche Saetze, und die englische
 * Oberflaeche zeigte sie so an. "grund" ist jetzt ein Textschluessel
 * (lib/texte/n_sperre.dart), und den Anmeldedialog beschriftet Dart. Nur was
 * Android selbst sagt, kommt woertlich durch — das ist schon uebersetzt.
 */
class SchluesselfachKanal(private val activity: FragmentActivity) :
    MethodChannel.MethodCallHandler {

    companion object {
        const val KANAL = "bitdm/schluesselfach"

        private const val ANDROID_KEYSTORE = "AndroidKeyStore"
        private const val UMFORMUNG = "AES/GCM/NoPadding"
        private const val TAG_BITS = 128

        /** Nur Fingerabdruck oder Gesicht. Die Geraete-PIN ist ausgeschlossen. */
        const val ART_BIOMETRIE = "biometrie"

        /** PIN, Muster oder Passwort des Telefons. */
        const val ART_GERAETESPERRE = "geraetesperre"

        private fun alias(art: String) = "bitdm.fach.$art.v1"

        /** Vorsatz der Textschluessel in lib/texte/n_sperre.dart. */
        private const val TEXT = "n_sperre.geraet."
    }

    /** Was auf dem Anmeldedialog steht — in der Sprache der App. */
    private class Aufschrift(
        val titel: String, val untertitel: String?, val abbrechen: String)

    private var aufschrift = Aufschrift("BitDM", null, "OK")

    /** Beantwortet die offene Anmeldung als abgebrochen. Siehe [loese]. */
    private var brichAb: (() -> Unit)? = null

    /**
     * Die Activity geht. Ihr Anmeldedialog ist damit weg und meldet sich nie
     * mehr — Dart lebt aber weiter (BitdmMaschine.kt) und wartete sonst fuer
     * immer auf eine Antwort.
     */
    fun loese() {
        brichAb?.invoke()
        brichAb = null
    }

    override fun onMethodCall(aufruf: MethodCall, ergebnis: MethodChannel.Result) {
        val art = aufruf.argument<String>("art") ?: ART_BIOMETRIE
        aufschrift = Aufschrift(
            titel = aufruf.argument<String>("titel") ?: "BitDM",
            untertitel = aufruf.argument<String>("untertitel"),
            abbrechen = aufruf.argument<String>("abbrechen")
                ?: activity.getString(android.R.string.cancel),
        )
        when (aufruf.method) {
            "verfuegbar" -> ergebnis.success(pruefeVerfuegbar(art))

            "schreibe" -> {
                val klar = aufruf.argument<ByteArray>("wert")
                if (klar == null) {
                    ergebnis.error("ARG", "wert fehlt", null); return
                }
                verschluessele(art, klar, ergebnis)
            }

            "lies" -> {
                val geheim = aufruf.argument<ByteArray>("wert")
                if (geheim == null) {
                    ergebnis.error("ARG", "wert fehlt", null); return
                }
                entschluessele(art, geheim, ergebnis)
            }

            // Loeschen verlangt KEINE Anmeldung. Das ist Absicht: einen
            // Schluessel wegzuwerfen macht Daten unlesbar, es liest keine.
            // Waere eine Anmeldung noetig, koennte ein abgebrochener
            // Fingerabdruck das Aufraeumen verhindern — und beim
            // Panik-Loeschen ist "fast alles weg" nichts wert.
            "loesche" -> {
                try {
                    val ks = KeyStore.getInstance(ANDROID_KEYSTORE).apply { load(null) }
                    ks.deleteEntry(alias(art))
                    ergebnis.success(true)
                } catch (e: Exception) {
                    ergebnis.error("LOESCHEN", e.message, null)
                }
            }

            else -> ergebnis.notImplemented()
        }
    }

    // ═══════════════════════════════════════════════════════════ Verfuegbarkeit

    /**
     * Ob sich mit dieser Art ueberhaupt etwas einrichten laesst.
     *
     * Gefragt wird VORHER, damit der Nutzer nicht erst tippt und dann in einen
     * Dialog laeuft, der nie kommt. Die Rueckgabe nennt den Grund, statt nur
     * "geht nicht" zu sagen.
     */
    private fun pruefeVerfuegbar(art: String): Map<String, Any?> {
        val manager = BiometricManager.from(activity)
        val erlaubt = authenticatoren(art)
        val stand = manager.canAuthenticate(erlaubt)

        // EINE ZUSAGE, DIE UNTER ANDROID 11 NICHT EINZUHALTEN WAERE.
        //
        // Gefunden am 26.07.2026 beim Nachrechnen der minSdk-Anhebung. Auf
        // 28 und 29 meldet canAuthenticate() fuer die Geraetesperre
        // BIOMETRIC_SUCCESS, sobald Fingerabdruck UND Bildschirmsperre
        // eingerichtet sind — denn dort muss BIOMETRIC_STRONG mit abgefragt
        // werden, DEVICE_CREDENTIAL allein gibt es erst ab 30.
        //
        // Der Schluessel selbst wird auf 28/29 aber mit
        // setUserAuthenticationValidityDurationSeconds(-1) angelegt, und ein
        // solcher Schluessel laesst sich dort AUSSCHLIESSLICH mit Biometrie
        // entsperren, nie mit der PIN. Die App boete also eine Anmeldeart an,
        // die zusagt zu funktionieren und dann wirft.
        //
        // Lieber hier ehrlich nein sagen als spaeter unerklaerlich scheitern.
        if (art == ART_GERAETESPERRE &&
            Build.VERSION.SDK_INT < Build.VERSION_CODES.R &&
            stand == BiometricManager.BIOMETRIC_SUCCESS
        ) {
            return mapOf(
                "ok" to false,
                "code" to BiometricManager.BIOMETRIC_ERROR_UNSUPPORTED,
                "grund" to TEXT + "abAndroid11",
            )
        }

        return mapOf(
            "ok" to (stand == BiometricManager.BIOMETRIC_SUCCESS),
            "code" to stand,
            "grund" to when (stand) {
                BiometricManager.BIOMETRIC_SUCCESS -> null
                BiometricManager.BIOMETRIC_ERROR_NO_HARDWARE ->
                    TEXT + "keineHardware"
                BiometricManager.BIOMETRIC_ERROR_HW_UNAVAILABLE ->
                    TEXT + "geradeNicht"
                BiometricManager.BIOMETRIC_ERROR_NONE_ENROLLED ->
                    TEXT + if (art == ART_BIOMETRIE) "keinFinger" else "keineSperre"
                BiometricManager.BIOMETRIC_ERROR_SECURITY_UPDATE_REQUIRED ->
                    TEXT + "update"
                else -> TEXT + "gehtNicht"
            },
        )
    }

    private fun authenticatoren(art: String): Int = when (art) {
        ART_GERAETESPERRE ->
            // DEVICE_CREDENTIAL allein ist erst ab Android 11 zulaessig; davor
            // muss BIOMETRIC_STRONG dabeistehen.
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R)
                BiometricManager.Authenticators.DEVICE_CREDENTIAL
            else
                BiometricManager.Authenticators.BIOMETRIC_STRONG or
                    BiometricManager.Authenticators.DEVICE_CREDENTIAL
        else -> BiometricManager.Authenticators.BIOMETRIC_STRONG
    }

    // ══════════════════════════════════════════════════════════════ Schluessel

    /** Der vorhandene Schluessel dieser Anmeldeart, oder null. */
    private fun hole(art: String): SecretKey? {
        val ks = KeyStore.getInstance(ANDROID_KEYSTORE).apply { load(null) }
        return ks.getKey(alias(art), null) as? SecretKey
    }

    /**
     * Holt den Schluessel oder legt ihn an. NUR ZUM VERSCHLIESSEN: beim
     * Oeffnen kann ein neuer Schluessel nichts, siehe [arbeite].
     *
     * setUserAuthenticationParameters(0, ...) heisst: JEDE Benutzung verlangt
     * eine frische Anmeldung. Mit einer Frist groesser null wuerde statt dessen
     * das letzte Entsperren des Bildschirms zaehlen — und die Sperre waere
     * genau das, was sie nicht sein soll: eine Abfrage, die meistens
     * durchwinkt.
     */
    private fun holeOderLege(art: String): SecretKey {
        hole(art)?.let { return it }

        val bauer = KeyGenParameterSpec.Builder(
            alias(art),
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
        )
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            .setUserAuthenticationRequired(true)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val typen = if (art == ART_GERAETESPERRE) {
                KeyProperties.AUTH_DEVICE_CREDENTIAL
            } else {
                KeyProperties.AUTH_BIOMETRIC_STRONG
            }
            bauer.setUserAuthenticationParameters(0, typen)
        } else {
            @Suppress("DEPRECATION")
            bauer.setUserAuthenticationValidityDurationSeconds(-1)
        }

        if (art == ART_BIOMETRIE) {
            // Ein neu hinzugefuegter Fingerabdruck macht diesen Schluessel
            // ungueltig. Das ist gewollt: sonst koennte jemand, der das
            // entsperrte Telefon kurz in der Hand hat, seinen eigenen Finger
            // hinterlegen und damit BitDM oeffnen.
            //
            // NICHT bei der Geraetesperre: dort waere die Bindung an die
            // Biometrie sinnlos, und ein Wechsel der PIN soll das Fach nicht
            // zerstoeren.
            bauer.setInvalidatedByBiometricEnrollment(true)
        }

        // OHNE ABFRAGE, seit minSdk 28 (siehe build.gradle.kts). Das war der
        // Grund fuer die Anhebung von 24: der Fachschluessel ist nur bei
        // ENTSPERRTEM Geraet benutzbar, und diese Zusicherung gilt jetzt fuer
        // jede Installation statt fuer die meisten.
        bauer.setUnlockedDeviceRequired(true)

        val erzeuger = KeyGenerator.getInstance(
            KeyProperties.KEY_ALGORITHM_AES, ANDROID_KEYSTORE)
        erzeuger.init(bauer.build())
        return erzeuger.generateKey()
    }

    // ══════════════════════════════════════════════════════════════ Anmeldung

    private fun verschluessele(
        art: String, klar: ByteArray, ergebnis: MethodChannel.Result) {
        arbeite(art, null, ergebnis) { cipher ->
            // Der Startwert wird vom gesicherten Bereich vorgegeben und muss
            // mitgespeichert werden — sonst laesst sich nichts mehr lesen.
            cipher.iv + cipher.doFinal(klar)
        }
    }

    private fun entschluessele(
        art: String, geheim: ByteArray, ergebnis: MethodChannel.Result) {
        if (geheim.size <= 12) {
            ergebnis.error("FORMAT", "zu kurz", null)
            return
        }
        val iv = geheim.copyOfRange(0, 12)
        val rest = geheim.copyOfRange(12, geheim.size)
        arbeite(art, iv, ergebnis) { cipher -> cipher.doFinal(rest) }
    }

    /**
     * Der Rechenkontext zum Verschliessen — notfalls mit einem NEUEN Schluessel.
     *
     * Ist der alte durch einen neuen Finger ungueltig geworden, oeffnet er
     * nichts mehr; ihn zu behalten nuetzt niemandem. Bis 22.12.2026 blieb er
     * trotzdem stehen, und "Fingerabdruck neu einrichten" scheiterte daran mit
     * derselben Meldung wie das Entsperren. Beim OEFFNEN wird nie ersetzt: dort
     * soll der Fehler ankommen.
     */
    private fun zumVerschliessen(art: String): Cipher {
        fun mit(schluessel: SecretKey) = Cipher.getInstance(UMFORMUNG).apply {
            init(Cipher.ENCRYPT_MODE, schluessel)
        }
        return try {
            mit(holeOderLege(art))
        } catch (e: android.security.keystore.KeyPermanentlyInvalidatedException) {
            KeyStore.getInstance(ANDROID_KEYSTORE).apply { load(null) }
                .deleteEntry(alias(art))
            mit(holeOderLege(art))
        }
    }

    /**
     * Zeigt den Anmeldedialog und rechnet danach.
     *
     * Der Dialog laeuft ueber die Activity — nicht ueber den
     * Application-Context. Das ist der ganze Grund, warum diese Datei
     * existiert.
     */
    private fun arbeite(
        art: String,
        iv: ByteArray?,
        ergebnis: MethodChannel.Result,
        rechne: (Cipher) -> ByteArray,
    ) {
        val stand = pruefeVerfuegbar(art)
        if (stand["ok"] != true) {
            ergebnis.error("NICHT_VERFUEGBAR", stand["grund"] as? String, null)
            return
        }

        val cipher: Cipher
        try {
            cipher = if (iv == null) {
                zumVerschliessen(art)
            } else {
                // KEIN SCHLUESSEL DA: Android loescht ihn, sobald jemand die
                // Bildschirmsperre ausschaltet. Bis 22.12.2026 entstand hier
                // still ein neuer; nach der Anmeldung kam dann nur "ging nicht
                // auf", auch mit der richtigen PIN, und nie der Grund.
                val vorhanden = hole(art)
                if (vorhanden == null) {
                    ergebnis.error("SCHLUESSEL_UNGUELTIG", null, null)
                    return
                }
                Cipher.getInstance(UMFORMUNG).apply {
                    init(Cipher.DECRYPT_MODE, vorhanden,
                        GCMParameterSpec(TAG_BITS, iv))
                }
            }
        } catch (e: android.security.keystore.KeyPermanentlyInvalidatedException) {
            // Der Fingerabdruck wurde geaendert. Der Schluessel ist damit
            // unwiederbringlich weg — ein klarer Fehler ist besser als ein
            // stiller Fehlschlag bei jeder Anmeldung. Den Text dazu hat Dart
            // (FachschluesselUngueltig).
            ergebnis.error("SCHLUESSEL_UNGUELTIG", null, null)
            return
        } catch (e: Exception) {
            ergebnis.error("SCHLUESSEL", e.message ?: "${e.javaClass.simpleName}", null)
            return
        }

        var beantwortet = false
        fun einmal(block: () -> Unit) {
            if (beantwortet) return
            beantwortet = true
            brichAb = null
            block()
        }
        brichAb = {
            einmal { ergebnis.error("ABGEBROCHEN", "Die App wurde geschlossen", null) }
        }

        val rueckruf = object : BiometricPrompt.AuthenticationCallback() {
            override fun onAuthenticationSucceeded(
                result: BiometricPrompt.AuthenticationResult) {
                val c = result.cryptoObject?.cipher
                einmal {
                    if (c == null) {
                        ergebnis.error("KEIN_CIPHER", null, null)
                    } else {
                        try {
                            ergebnis.success(rechne(c))
                        } catch (e: AEADBadTagException) {
                            // Der Schluessel ist nicht der, mit dem
                            // verschlossen wurde: "neu einrichten" hatte ihn
                            // schon ersetzt und wurde dann abgebrochen. Fuer
                            // den Nutzer ist das derselbe Fall wie ungueltig.
                            ergebnis.error("SCHLUESSEL_UNGUELTIG", null, null)
                        } catch (e: Exception) {
                            ergebnis.error("RECHNEN",
                                e.message ?: "${e.javaClass.simpleName}", null)
                        }
                    }
                }
            }

            override fun onAuthenticationError(code: Int, text: CharSequence) {
                einmal {
                    ergebnis.error(
                        if (code == BiometricPrompt.ERROR_NEGATIVE_BUTTON ||
                            code == BiometricPrompt.ERROR_USER_CANCELED ||
                            code == BiometricPrompt.ERROR_CANCELED)
                            "ABGEBROCHEN" else "ANMELDUNG",
                        text.toString(),
                        code)
                }
            }

            // onAuthenticationFailed heisst: EIN Versuch ging daneben. Der
            // Dialog bleibt offen und der Nutzer darf es noch einmal
            // probieren — hier darf nichts beantwortet werden.
        }

        val schrift = aufschrift
        val prompt = BiometricPrompt(
            activity, ContextCompat.getMainExecutor(activity), rueckruf)

        val info = BiometricPrompt.PromptInfo.Builder()
            .setTitle(schrift.titel)
            .setSubtitle(schrift.untertitel)
            .setAllowedAuthenticators(authenticatoren(art))
            .apply {
                // Ein Abbrechen-Knopf ist nur erlaubt, wenn die Geraetesperre
                // NICHT als Rueckfall zugelassen ist — sonst lehnt Android die
                // Anfrage ab. Bei der Geraetesperre bringt der Systemdialog
                // seinen eigenen mit.
                if (art == ART_BIOMETRIE) setNegativeButtonText(schrift.abbrechen)
            }
            .build()

        activity.runOnUiThread {
            try {
                prompt.authenticate(info, BiometricPrompt.CryptoObject(cipher))
            } catch (e: Exception) {
                einmal {
                    ergebnis.error("DIALOG",
                        e.message ?: "${e.javaClass.simpleName}", null)
                }
            }
        }
    }
}
