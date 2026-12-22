// geraetespeicher.dart — wie der Schluesselspeicher des Geraets benutzt wird,
// ohne dass ein Fehler etwas loescht: unter Android ueber die Angaben, unter
// Windows ueber [ohneVerlust]. Was drinsteht, weiss diese Datei nicht.
//
// EINE EIGENE DATEI, damit die Wallet sie benutzen kann, ohne an den
// Identitaetsspeicher zu kommen (wallet_ohne_identitaet_test.dart).

import 'dart:io';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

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

bool _auf(TargetPlatform p) => !kIsWeb && defaultTargetPlatform == p;

/// Die eine Datei, in der das Paket unter Windows alles ablegt.
Future<File> _windowsDatei() async =>
    File('${(await getApplicationSupportDirectory()).path}/flutter_secure_storage.dat');

Future<void> _reihe = Future<void>.value();

/// Fuehrt [zugriff] aus. Unter Windows bleibt die Ablagedatei dabei erhalten,
/// auch wenn er scheitert; sonst aendert das hier nichts.
///
/// DAS PAKET LOESCHT DORT DIE GANZE DATEI, sobald sie sich einmal nicht
/// entschluesseln laesst, und meldet den Fehler erst danach
/// (flutter_secure_storage_windows 4.2.2, `DpapiJsonFileMapStorage.load`).
/// Darin stehen Identitaet UND Wallet. Der zweite Versuch faende nichts mehr
/// vor, und die App zeigte den ersten Start. Einen Schalter wie
/// `resetOnError` gibt es dort nicht — also vorher lesen und nach einem Fehler
/// zuruecklegen.
///
/// LAESST SICH DIE DATEI NICHT EINMAL LESEN (ein Virenscanner haelt sie fest),
/// ist das ebenfalls ein Fehler: das Paket hielte sie fuer nicht vorhanden,
/// und der naechste Schreibzugriff ersetzte sie.
///
/// NACHEINANDER, weil ein zweiter Zugriff zwischen Loeschen und Zuruecklegen
/// "nichts da" saehe.
Future<T> ohneVerlust<T>(Future<T> Function() zugriff) {
  if (!_auf(TargetPlatform.windows)) return zugriff();
  final lauf = _reihe.then((_) async {
    final datei = await _windowsDatei();
    final vorher = datei.existsSync() ? await datei.readAsBytes() : null;
    try {
      return await zugriff();
    } catch (_) {
      if (vorher != null && !datei.existsSync()) {
        await datei.writeAsBytes(vorher, flush: true);
      }
      rethrow;
    }
  });
  _reihe = lauf.then((_) {}, onError: (_) {});
  return lauf;
}

/// Loescht [schluessel], auch wenn der Speicher nicht mehr aufgeht — dann mit
/// ALLEM, was darin steht. Nur aufrufen, wo das in Ordnung ist.
///
/// Das Paket oeffnet vor jedem Loeschen den Speicher, und bei einem kaputten
/// Schluessel scheitert schon das. Unter Android setzt `resetOnError: true`
/// ihn zurueck, unter Windows geht die Datei weg. Unter Linux ist nur der
/// Schluesselbund zu; dort bleibt es beim Fehler.
Future<void> loescheNotfallsAlles(FlutterSecureStorage speicher, String schluessel) async {
  Future<void> versuch([AndroidOptions? angaben]) =>
      ohneVerlust(() => speicher.delete(key: schluessel, aOptions: angaben));
  try {
    return await versuch();
  } catch (_) {
    if (_auf(TargetPlatform.android)) {
      return versuch(schluesselspeicherAndroid.copyWith(resetOnError: true));
    }
    if (!_auf(TargetPlatform.windows)) rethrow;
  }
  try {
    // Erst noch einmal: vielleicht ging sie nur gerade nicht auf.
    return await versuch();
  } catch (_) {
    final datei = await _windowsDatei();
    if (datei.existsSync()) await datei.delete();
  }
  return versuch();
}
