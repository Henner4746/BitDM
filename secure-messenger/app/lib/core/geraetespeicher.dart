// geraetespeicher.dart — wie der Schluesselspeicher des Geraets benutzt wird,
// ohne dass ein Fehler etwas loescht: unter Android ueber die Angaben, unter
// Windows ueber [ohneVerlust]. Was drinsteht, weiss diese Datei nicht.
//
// EINE EIGENE DATEI, damit die Wallet sie benutzen kann, ohne an den
// Identitaetsspeicher zu kommen (wallet_ohne_identitaet_test.dart).

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'linux_schluesselbund.dart';
import 'windows_ablage.dart';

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

/// Unter diesem Namen stehen BitDMs Eintraege im Schluesselbund von Mac und
/// iPhone. NIE AENDERN: unter einem anderen Namen faende BitDM die Identitaet
/// nicht mehr.
///
/// Nicht die Vorgabe des Pakets ("flutter_secure_storage_service"): die
/// benutzt jede Flutter-App, und am Mac liegen alle im selben Schluesselbund.
/// Ausserdem steht der Name in der Rueckfrage, mit der macOS nach dem Passwort
/// fragt, und dort soll jemand etwas erkennen.
///
/// DIE EINE AUSNAHME sind die Probelaeufe am Mac (tools/apple_probe.sh). Alle
/// Programme teilen sich dort einen Schluesselbund; unter demselben Namen
/// ueberschriebe die Probe die Identitaet des Menschen, dem der Mac gehoert.
const String schluesselbundName =
    String.fromEnvironment('BITDM_SCHLUESSELBUND', defaultValue: 'BitDM');

/// Wie der Schluesselbund auf dem iPhone benutzt wird, fuer Identitaet und
/// Wallet.
///
///   unlocked_this_device: lesbar nur, solange das iPhone entsperrt ist, und
///     nie auf einem anderen Geraet. Die Vorgabe des Pakets (`unlocked`)
///     wandert mit einer Geraetesicherung auf ein neues iPhone; der Schluessel
///     ohne die Datenbank dazu waere dort ein halbes BitDM. Umziehen geht mit
///     den zwoelf Woertern.
///
///   synchronizable: false, ausgeschrieben: nichts davon gehoert in die iCloud.
const IOSOptions schluesselspeicherIphone = IOSOptions(
  accountName: schluesselbundName,
  accessibility: KeychainAccessibility.unlocked_this_device,
  // ignore: avoid_redundant_argument_values
  synchronizable: false,
);

/// Dasselbe am Mac: der ANMELDE-SCHLUESSELBUND, in dem auch andere Programme
/// ihre Passwoerter haben. Er geht mit dem Anmelden auf, und macOS gibt den
/// Eintrag nur dem Programm, das ihn angelegt hat; fragt ein anderes, fragt
/// macOS den Menschen.
///
///   usesDataProtectionKeychain: false. Der neuere "Data Protection"-
///     Schluesselbund verlangt ein Recht (`keychain-access-groups`), das nur
///     mit einem Apple-Entwicklerkonto in die Signatur kommt. BitDM wird ohne
///     gebaut; jeder Zugriff endete mit -34018 (errSecMissingEntitlement).
///     NICHT UMSTELLEN, ohne die Eintraege mitzunehmen: der andere
///     Schluesselbund ist leer, und BitDM boete den ersten Start an.
///
/// NACH EINER NEUEN FASSUNG FRAGT macOS EINMAL NACH: ohne Entwicklerkonto
/// erkennt es ein Programm an seinem genauen Inhalt, und der ist dann ein
/// anderer. "Immer erlauben" genuegt (docs/APPLE.md).
const MacOsOptions schluesselspeicherMac = MacOsOptions(
  accountName: schluesselbundName,
  accessibility: KeychainAccessibility.unlocked_this_device,
  // ignore: avoid_redundant_argument_values
  synchronizable: false,
  usesDataProtectionKeychain: false,
);

/// Der Schluesselspeicher mit den Angaben fuer jedes Geraet.
const FlutterSecureStorage geraeteSchluesselspeicher = FlutterSecureStorage(
  aOptions: schluesselspeicherAndroid,
  iOptions: schluesselspeicherIphone,
  mOptions: schluesselspeicherMac,
);

/// Die leere Datei, an der BitDM auf dem iPhone sieht, dass es hier schon
/// einmal gestartet ist.
const String _schonGestartet = 'schon-gestartet';

/// NUR IPHONE: raeumt weg, was ein geloeschtes BitDM im Schluesselbund
/// hinterlassen hat.
///
/// iOS loescht mit der App ihre Dateien, aber NICHT ihren Schluesselbund. Wer
/// BitDM entfernt und spaeter neu laedt, stuende sonst ungefragt wieder mit der
/// alten Identitaet da, ohne Chats. Unter Android nimmt das Entfernen beides
/// mit; hier soll es dasselbe bedeuten.
///
/// GELOESCHT WIRD NUR IM LEEREN ORDNER: kein Merker UND keine Datenbank
/// ([datenbank]). Der Merker entsteht beim ersten Start, also bevor es eine
/// Identitaet geben kann. Fehlt nur er (kaputtes Dateisystem), bleibt alles
/// stehen. Laesst sich der Schluesselbund gerade nicht oeffnen, entsteht kein
/// Merker, und der naechste Start versucht es wieder.
Future<void> vergissVorigeInstallation(String ordner, String datenbank,
    {FlutterSecureStorage speicher = geraeteSchluesselspeicher}) async {
  if (!_auf(TargetPlatform.iOS)) return;
  final merker = File('$ordner/$_schonGestartet');
  try {
    if (merker.existsSync()) return;
    if (!File(datenbank).existsSync()) await speicher.deleteAll();
    await merker.create(recursive: true);
  } catch (_) {
    // Schluesselbund zu oder Platte voll: beim naechsten Start wieder.
  }
}

bool _auf(TargetPlatform p) => !kIsWeb && defaultTargetPlatform == p;

Future<void> _reihe = Future<void>.value();

/// Fuehrt [zugriff] aus, und zwar so, dass ein Fehler dabei nichts kostet.
///
/// Unter Windows geht er an BitDMs eigene Ablage statt an das Paket (windows_ablage.dart: dort
/// steht, was das Paket mit Identitaet UND Wallet macht, wenn die Datei einmal nicht aufgeht).
/// NACHEINANDER, weil jeder Schreibzugriff erst liest und dann alles zurueckschreibt.
Future<T> ohneVerlust<T>(Future<T> Function() zugriff) {
  if (_auf(TargetPlatform.linux)) return LinuxSchluesselbund.nacheinander(zugriff);
  if (!_auf(TargetPlatform.windows)) return zugriff();
  WindowsAblage.uebernimm();
  final lauf = _reihe.then((_) => zugriff());
  _reihe = lauf.then((_) {}, onError: (_) {});
  return lauf;
}

/// Der Schluesselspeicher hat etwas angenommen und nicht auf die Platte
/// gebracht, meist weil das Geraet voll ist. Es gilt weiter, was vorher galt.
class NichtFestgeschrieben implements Exception {
  const NichtFestgeschrieben();
  @override
  String toString() => 'NichtFestgeschrieben';
}

const _festKanal = MethodChannel('bitdm/speicher');
Future<void>? _festLauf;

/// Fuehrt [aenderung] aus und kehrt erst zurueck, wenn sie AUF DER PLATTE steht.
///
/// NUR ANDROID BRAUCHT DAS: dort meldet das Paket Erfolg, sobald der Wert im
/// Arbeitsspeicher steht, und liest ihn auch von dort zurueck
/// (SpeicherKanal.kt). Ueberall sonst sagt der Speicher selbst nein.
///
/// Steht sie nicht dort, gilt fuer [schluessel] wieder der alte Stand, und es
/// kommt [NichtFestgeschrieben]. Ohne [schluessel] (alles loeschen) bleibt es
/// im Arbeitsspeicher geloescht.
Future<void> _fest(String? schluessel, Future<void> Function() aenderung) async {
  if (!_auf(TargetPlatform.android)) return aenderung();
  Future<T?> frage<T>(String was, [String? vorher]) =>
      _festKanal.invokeMethod<T>(was, {'schluessel': schluessel, 'vorher': vorher});
  // NACHEINANDER: sonst naehme das Zuruecknehmen des einen dem anderen seinen
  // Eintrag weg.
  while (_festLauf != null) {
    await _festLauf;
  }
  final fertig = Completer<void>();
  _festLauf = fertig.future;
  try {
    // Ohne den Kanal ist das kein Android, sondern ein Test.
    String? vorher;
    if (schluessel != null) {
      try {
        vorher = await frage<String>('stand');
      } on MissingPluginException {
        return await aenderung();
      }
    }
    await aenderung();
    final bool? gut;
    try {
      gut = await frage<bool>('fest', vorher);
    } on MissingPluginException {
      return;
    }
    if (gut != true) throw const NichtFestgeschrieben();
  } finally {
    _festLauf = null;
    fertig.complete();
  }
}

/// Schreibt [wert]. JEDES SCHREIBEN GEHT HIER DURCH, siehe [_fest].
Future<void> schreibeEintrag(FlutterSecureStorage speicher, String schluessel, String wert) =>
    ohneVerlust(() => _fest(schluessel, () => speicher.write(key: schluessel, value: wert)));

/// Loescht [schluessel]. JEDES LOESCHEN GEHT HIER DURCH, nie am Paket vorbei:
/// am Mac scheitert dessen Weg nach jedem Update (macos/Runner/Schluesselbund.swift),
/// und unter Android meldet es nie, dass es nicht ging ([_fest]).
Future<void> loescheEintrag(FlutterSecureStorage speicher, String schluessel,
        [AndroidOptions? angaben]) =>
    ohneVerlust(() async {
      try {
        await _fest(schluessel, () => speicher.delete(key: schluessel, aOptions: angaben));
      } catch (_) {
        if (!_auf(TargetPlatform.macOS) || !await _macLoescht(schluessel)) rethrow;
      }
      if (_auf(TargetPlatform.linux)) await LinuxSchluesselbund.raeumeLeeren(speicher);
    });

/// Ohne [schluessel] alles unter BitDMs Namen.
Future<bool> _macLoescht([String? schluessel]) async {
  try {
    return await const MethodChannel('bitdm/schluesselbund').invokeMethod<int>(
            'loesche', {'name': schluesselbundName, 'konto': ?schluessel}) ==
        0;
  } on Exception {
    return false;
  }
}

/// Loescht [schluessel] wie [loescheNotfallsAlles] und danach, was sonst noch im
/// Speicher steht. Fuer "Alles loeschen".
///
/// IN EINEM ZUG, damit der Vermerk fuer den naechsten Start
/// (RealMessengerCore.wipeEverything) erst faellt, wenn beides weg ist. Bis
/// 25.12.2026 ging die Wallet danach fuer sich: wurde BitDM dazwischen beendet,
/// blieb sie fuer immer stehen.
///
/// Was davon scheitert, haelt das andere nicht auf.
Future<void> loescheAlleEintraege(FlutterSecureStorage speicher, String schluessel) async {
  Object? fehler;
  try {
    await loescheNotfallsAlles(speicher, schluessel);
  } catch (e) {
    fehler = e;
  }
  try {
    await ohneVerlust(() async {
      try {
        await _fest(null, speicher.deleteAll);
      } catch (_) {
        if (!_auf(TargetPlatform.macOS) || !await _macLoescht()) rethrow;
      }
    });
  } catch (e) {
    fehler ??= e;
  }
  if (fehler != null) throw fehler;
}

/// Loescht [schluessel], auch wenn der Speicher nicht mehr aufgeht — dann mit
/// ALLEM, was darin steht. Nur aufrufen, wo das in Ordnung ist.
///
/// Das Paket oeffnet vor jedem Loeschen den Speicher, und bei einem kaputten
/// Schluessel scheitert schon das. Unter Android setzt `resetOnError: true`
/// ihn zurueck, unter Windows geht die Datei weg. Unter Linux, am Mac und auf
/// dem iPhone ist nur der Schluesselbund zu; dort bleibt es beim Fehler.
Future<void> loescheNotfallsAlles(FlutterSecureStorage speicher, String schluessel) async {
  Future<void> versuch([AndroidOptions? angaben]) =>
      loescheEintrag(speicher, schluessel, angaben);
  try {
    return await versuch();
  } on NichtFestgeschrieben {
    // Er geht auf, es war nur kein Platz. Kein Grund, alles wegzuwerfen.
    rethrow;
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
    await ohneVerlust(speicher.deleteAll);
  }
  return versuch();
}
