// geraetespeicher.dart — wie der Schluesselspeicher unter Android geoeffnet
// wird. Nur die Angaben, kein Zugriff.
//
// EINE EIGENE DATEI, damit die Wallet sie benutzen kann, ohne an den
// Identitaetsspeicher zu kommen (wallet_ohne_identitaet_test.dart).

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Wie der Schluesselspeicher unter Android geoeffnet wird — EINMAL, fuer die
/// Identitaet (secret_store.dart) und die Wallet (wallet_ablage.dart).
///
/// GEMEINSAM, weil beide denselben Speicher teilen und das Paket sich die
/// Angaben dessen merkt, der zuerst fragt (FlutterSecureStorage.java,
/// `initialize`). Zwei verschiedene Angaben hiesse: welche gilt, entscheidet
/// der Zufall.
///
/// NICHTS HIERVON DARF STILL LOESCHEN (Nachttest vom 22.12.2026). In diesem
/// Speicher liegt die Identitaet, und wer sie fuer "nicht da" haelt, bietet
/// an, eine neue anzulegen. Nachgelesen im Quelltext von
/// flutter_secure_storage 10.3.1:
///
///   resetOnError: false — die Vorgabe des Pakets ist true. Dann loescht
///     jeder Lesefehler den Eintrag und meldet "nichts da", und ein
///     Schluesselfehler loescht den ganzen Speicher. Mit false kommt der
///     Fehler hier an, wird zur `SchluesselspeicherException`, und die App
///     zeigt "Schluessel nicht erreichbar" statt den ersten Start.
///
///   migrateWithBackup: false — stand bis 2.2.0 auf true, "damit ein Abbruch
///     waehrend der Umstellung nichts kostet". Der Weg ist aber selbst eine
///     Falle: das Paket nimmt ihn auch, wenn sich gar kein Verfahren
///     geaendert hat und nur der Schluessel einen Moment nicht aufging. Dann
///     legt es KEINE Sicherung an, findet deshalb keine, loescht trotzdem
///     die Originale und meldet Erfolg (`migrateNonBiometricWithBackup`).
///     Der andere Weg entschluesselt erst alles und bricht ab, wenn das
///     nicht geht.
///
///   die Verfahren — ausgeschrieben, obwohl es die Vorgaben sind: aendert
///     eine kuenftige Fassung des Pakets sie, soll nicht ein Update die
///     Umstellung anstossen, sondern jemand, der sie geprueft hat.
///
/// FUER BESTEHENDE INSTALLATIONEN aendert sich am Gespeicherten nichts: seit
/// der ersten Fassung stehen genau diese Verfahren im Speicher, gelesen wird
/// mit denselben Schluesseln, und keiner der Schalter wird mitgespeichert.
const AndroidOptions schluesselspeicherAndroid = AndroidOptions(
  resetOnError: false,
  migrateOnAlgorithmChange: true,
  migrateWithBackup: false,
  keyCipherAlgorithm: KeyCipherAlgorithm.RSA_ECB_OAEPwithSHA_256andMGF1Padding,
  storageCipherAlgorithm: StorageCipherAlgorithm.AES_GCM_NoPadding,
);
