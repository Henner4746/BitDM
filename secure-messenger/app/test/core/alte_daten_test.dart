// alte_daten_test.dart — eine liegengebliebene Datenbank wird nie still
// geloescht (Nachttest vom 22.12.2026, g6-vertrauen Fund 2).
//
// Der Ablauf dahinter: der Schluesselspeicher von Android gibt beim Start
// einen Fehler, das Paket loescht den Eintrag, die App sieht "keine
// Identitaet". Bis 2.2.0 loeschte "Identitaet erstellen" dann die Datenbank,
// die mit den zwoelf Woertern noch aufgegangen waere.
//
// Echter Kern, echte Datenbank, kein Netz.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ein Speicher, der beim Lesen und Schreiben wirft, bis jemand ihn
/// zuruecksetzt — wie Android, wenn der Schluessel im gesicherten Bereich
/// verloren ist.
class _KaputterSpeicher implements SecretStore {
  bool kaputt = true;
  int geloescht = 0;
  Uint8List? wert;

  @override
  Future<Uint8List?> read() async {
    if (kaputt) throw const SchluesselspeicherException('zu');
    return wert;
  }

  @override
  Future<void> write(Uint8List entropy) async {
    if (kaputt) throw const SchluesselspeicherException('zu');
    wert = Uint8List.fromList(entropy);
  }

  @override
  Future<void> delete() async {
    geloescht++;
    kaputt = false;
    wert = null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory ordner;
  late String pfad;
  late RealMessengerCore kern;
  late List<String> alteWoerter;
  late String alteAdresse;

  RealMessengerCore neuerKern(SecretStore speicher) => RealMessengerCore(
        secretStore: speicher,
        databasePath: pfad,
        relayUri: Uri.parse('http://127.0.0.1:1'),
      );

  File anhang() => File('${ordner.path}/anhaenge/alt.bin');

  /// Eine Identitaet mit einer Spur in der Datenbank — und dann ein Geraet,
  /// auf dem nur noch die Datenbank liegt.
  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    ordner = await Directory.systemTemp.createTemp('bitdm-alte-daten');
    pfad = '${ordner.path}${Platform.pathSeparator}b.db';
    kern = neuerKern(InMemorySecretStore());
    await kern.initialize();
    alteWoerter = await kern.createIdentity();
    alteAdresse = kern.myId;
    await kern.setPreferences((await kern.getPreferences()).copyWith(themaWandern: 37));
    await kern.dispose();
    anhang()
      ..parent.createSync(recursive: true)
      ..writeAsStringSync('verschluesselt');
    kern = neuerKern(InMemorySecretStore());
    expect(await kern.initialize(), isFalse);
  });

  tearDown(() async {
    await kern.dispose();
    try {
      await ordner.delete(recursive: true);
    } catch (_) {}
  });

  Future<int?> spur() async => (await kern.getPreferences()).themaWandern;

  group('NEU ANLEGEN', () {
    test('ohne Zustimmung: Rueckfrage, und die alten Nachrichten gehen mit den '
        'zwoelf Woertern wieder auf', () async {
      expect(kern.alteDatenDa, isTrue);
      await expectLater(kern.createIdentity(), throwsA(isA<AlteDatenException>()));
      expect(kern.hasIdentity, isFalse);
      expect(anhang().existsSync(), isTrue);

      expect(await kern.restoreIdentity(alteWoerter), alteAdresse);
      expect(await spur(), 37);
      expect(anhang().existsSync(), isTrue);
      expect(kern.alteDatenDa, isFalse, reason: 'jetzt gehoeren sie jemandem');
    });

    test('mit Zustimmung: frisch, und auch die Anhaenge von vorher sind weg', () async {
      final neu = await kern.createIdentity(alteDatenVerwerfen: true);
      expect(neu, isNot(alteWoerter));
      expect(kern.myId, isNot(alteAdresse));
      expect(await spur(), isNot(37));
      expect(anhang().existsSync(), isFalse);
    });

    test('ein leeres Geraet fragt nichts', () async {
      await kern.dispose();
      ordner.deleteSync(recursive: true);
      ordner.createSync();
      kern = neuerKern(InMemorySecretStore());
      await kern.initialize();
      expect(kern.alteDatenDa, isFalse);
      await kern.createIdentity();
      expect(kern.isInitialized, isTrue);
    });

    test('nach "Alles loeschen" fragt nichts', () async {
      await kern.restoreIdentity(alteWoerter);
      await kern.wipeEverything();
      expect(kern.alteDatenDa, isFalse);
      await kern.createIdentity();
      expect(kern.isInitialized, isTrue);
    });
  });

  group('WIEDERHERSTELLEN', () {
    test('fremde Woerter: Rueckfrage, nichts geschrieben, nichts geloescht', () async {
      final fremd = Bip39.generate();
      await expectLater(kern.restoreIdentity(fremd), throwsA(isA<AlteDatenException>()));
      expect(kern.hasIdentity, isFalse);
      expect(anhang().existsSync(), isTrue);
      expect(await kern.restoreIdentity(alteWoerter), alteAdresse);
      expect(await spur(), 37);
    });

    test('fremde Woerter mit Zustimmung: die andere Identitaet ist da', () async {
      await kern.restoreIdentity(Bip39.generate(), alteDatenVerwerfen: true);
      expect(kern.isInitialized, isTrue);
      expect(kern.myId, isNot(alteAdresse));
      expect(anhang().existsSync(), isFalse);
    });

    test('NACH EINEM HARTEN ENDE liegt das Schreibprotokoll noch da: falsche '
        'Woerter beschaedigen nichts', () async {
      // Android beendet Apps, ohne sie zu fragen. Was zuletzt kam, steht dann
      // nur in "-wal", und wer die Datei schliesst, schreibt es zurueck.
      await kern.restoreIdentity(alteWoerter);
      await kern.setPreferences((await kern.getPreferences()).copyWith(themaWandern: 41));
      final hart = '${ordner.path}${Platform.pathSeparator}hart.db';
      for (final endung in const ['', '-wal']) {
        File('$pfad$endung').copySync('$hart$endung');
      }
      expect(File('$hart-wal').lengthSync(), greaterThan(0));
      await kern.dispose();
      pfad = hart;
      kern = neuerKern(InMemorySecretStore());
      await kern.initialize();
      for (var i = 0; i < 2; i++) {
        await expectLater(
            kern.restoreIdentity(Bip39.generate()), throwsA(isA<AlteDatenException>()));
      }
      expect(await kern.restoreIdentity(alteWoerter), alteAdresse);
      expect(await spur(), 41);
    });

    test('DIE RICHTIGEN WOERTER BEHALTEN DIE DATEN, auch mit Zustimmung', () async {
      await kern.restoreIdentity(alteWoerter, alteDatenVerwerfen: true);
      expect(await spur(), 37);
      expect(anhang().existsSync(), isTrue);
    });
  });

  group('SCHLUESSELSPEICHER DAUERHAFT KAPUTT', () {
    late _KaputterSpeicher speicher;

    setUp(() async {
      await kern.dispose();
      speicher = _KaputterSpeicher();
      kern = neuerKern(speicher);
    });

    test('nichts gilt als frisch installiert', () async {
      await expectLater(kern.initialize(), throwsA(isA<SchluesselspeicherException>()));
      await expectLater(kern.createIdentity(), throwsA(isA<SchluesselspeicherException>()));
      await expectLater(
          kern.restoreIdentity(alteWoerter), throwsA(isA<SchluesselspeicherException>()));
      expect(speicher.geloescht, 0);
      expect(kern.alteDatenDa, isTrue);
    });

    test('fremde Woerter setzen den Speicher NICHT zurueck', () async {
      await expectLater(kern.restoreIdentity(Bip39.generate(), speicherVerwerfen: true),
          throwsA(isA<AlteDatenException>()));
      expect(speicher.geloescht, 0,
          reason: 'ein Tippfehler darf die Identitaet nicht kosten, die nach '
              'einem Neustart wieder aufginge');
    });

    test('die richtigen Woerter oeffnen wieder, mit allen Daten', () async {
      expect(await kern.restoreIdentity(alteWoerter, speicherVerwerfen: true), alteAdresse);
      expect(speicher.geloescht, 1);
      expect(await spur(), 37);
    });

    test('AppState: erst nach dem zweiten Fehlschlag ein Ausweg, und danach '
        'laeuft die App', () async {
      final st = AppState(kern);
      addTearDown(st.dispose);
      await st.boot();
      expect(st.schluesselspeicherZu, isTrue);
      expect(st.schluesselspeicherAusweg, isFalse, reason: 'erst noch einmal versuchen');
      await st.boot();
      expect(st.schluesselspeicherAusweg, isTrue);

      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      expect(st.schluesselspeicherAusweg, isFalse,
          reason: 'dort ist nur der Schluesselbund zu');
      debugDefaultTargetPlatformOverride = null;

      expect(await st.identitaetWiederherstellen(alteWoerter), isTrue);
      expect(st.bereit, isTrue);
      expect(st.schluesselspeicherZu, isFalse);
      expect(st.meineAdresse, alteAdresse);
      expect(st.einstellungen.themaWandern, 37);
    });

    test('AppState: ohne Woerter neu anfangen loescht alles und fuehrt zum '
        'Startbildschirm', () async {
      final st = AppState(kern);
      addTearDown(st.dispose);
      await st.boot();
      await st.boot();
      await st.verwirfUnlesbares();
      expect(speicher.geloescht, greaterThanOrEqualTo(1));
      expect(File(pfad).existsSync(), isFalse);
      expect(anhang().existsSync(), isFalse);
      expect(st.bereit, isTrue);
      expect(st.hatIdentitaet, isFalse);
      expect(st.schluesselspeicherZu, isFalse);
      expect(st.alteDaten, isFalse);
    });
  });

  test('AppState merkt sich beim Start, dass hier noch Daten liegen, und reicht '
      'die Zustimmung durch', () async {
    final st = AppState(kern);
    addTearDown(st.dispose);
    await st.boot();
    expect(st.alteDaten, isTrue);
    await expectLater(st.identitaetAnlegen(), throwsA(isA<AlteDatenException>()));
    expect(st.hatIdentitaet, isFalse);
    await expectLater(
        st.identitaetWiederherstellen(Bip39.generate()), throwsA(isA<AlteDatenException>()));
    await st.identitaetAnlegen(alteDatenVerwerfen: true);
    expect(st.hatIdentitaet, isTrue);
    expect(st.alteDaten, isFalse);
    expect(st.meineAdresse, isNot(alteAdresse));
  });
}
