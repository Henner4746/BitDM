// fach_ablage_test.dart — die Fachdatei ohne Datei, so wie im Browser.
//
// Im Browser liegt die Fachdatei in localStorage (core/browser/
// browser_zugang_web.dart) und die Entropie ohne Passwort nur im
// Arbeitsspeicher (main.dart bei `basis:`). localStorage laeuft in
// `flutter test` nicht; nachgebaut ist deshalb genau das, was
// VaultSecretStore davon sieht: eine FachAblage, die einen String haelt. Was
// hier geprueft wird, ist der Ablauf, auf den sich die Browser-Fassung
// verlaesst — Passwort einrichten, "Neuladen" (neue Instanzen, der
// Arbeitsspeicher ist leer), mit dem Passwort wieder aufschliessen.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bitdm/core/app_lock.dart';
import 'package:bitdm/core/lock/fach_ablage.dart';
import 'package:bitdm/core/lock/key_vault.dart';
import 'package:bitdm/core/lock/unlock_factor.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/core/store/merkzettel.dart';
import 'package:flutter_test/flutter_test.dart';

/// localStorage, im Speicher nachgebaut: ein Wert, als Ganzes ersetzt.
class SpeicherAblage implements FachAblage {
  String? wert;
  var geschrieben = 0;

  @override
  bool existiert() => wert != null;

  @override
  Future<String> lies() async => wert!;

  @override
  Future<void> schreibe(String inhalt) async {
    wert = inhalt;
    geschrieben++;
  }

  @override
  void loesche() => wert = null;
}

class _Zettel implements Merkzettel {
  String? steht;
  @override
  String? lies() => steht;
  @override
  void schreibe(String wert) => steht = wert;
  @override
  void leere() => steht = null;
}

/// Ein Eintrag, dessen Speicher Entfernen und Schreiben einzeln verweigern kann.
class _Eintrag {
  String? wert;
  bool entfernenGeht = true, schreibenGeht = true;
  final zettel = _Zettel();

  EintragFachAblage ablage() => EintragFachAblage(
      hole: () => wert,
      setze: (w) => schreibenGeht ? wert = w : throw 'QuotaExceededError',
      entferne: () => entfernenGeht ? wert = null : throw 'SecurityError',
      zettel: zettel);
}

/// Laesst sich erst nach [fehlversuche] Versuchen loeschen.
class _ZaeheAblage extends SpeicherAblage {
  _ZaeheAblage({required this.fehlversuche});
  int fehlversuche;
  @override
  void loesche() {
    if (fehlversuche-- > 0) throw const FileSystemException('in Benutzung');
    super.loesche();
  }
}

/// Eine Datei, die ein anderes Programm offen haelt: lesen und schreiben geht,
/// loeschen nicht.
class _KlemmendeDatei implements File {
  _KlemmendeDatei(this.echt);
  final File echt;
  bool klemmt = true;
  @override
  void deleteSync({bool recursive = false}) {
    if (klemmt) throw FileSystemException('in Benutzung', path);
    echt.deleteSync();
  }

  @override
  String get path => echt.path;
  @override
  Uri get uri => echt.uri;
  @override
  Directory get parent => echt.parent;
  @override
  bool existsSync() => echt.existsSync();
  @override
  Future<String> readAsString({Encoding encoding = utf8}) => echt.readAsString();
  @override
  void writeAsBytesSync(List<int> bytes,
          {FileMode mode = FileMode.write, bool flush = false}) =>
      echt.writeAsBytesSync(bytes, mode: mode, flush: flush);
  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnsupportedError('${i.memberName} wird hier nicht gebraucht');
}

void main() {
  final entropie = Uint8List.fromList(List<int>.generate(16, (i) => i + 40));
  const passwort = 'ein ziemlich langes Passwort mit Zahlen 12345';
  PassphraseFactor pw([String p = passwort]) =>
      PassphraseFactor(p, geraeteGebunden: false);

  test('ohne Passwort ist die Identitaet nach dem Neuladen weg', () async {
    final ablage = SpeicherAblage();
    final vorher = VaultSecretStore(
        ablage: ablage, basis: InMemorySecretStore(), jetzt: () => 1);
    await vorher.write(entropie);
    expect(await vorher.read(), entropie);
    // Nichts geschrieben: ohne Faktor gibt es keine Fachdatei.
    expect(ablage.existiert(), isFalse);

    // "Neuladen": neuer Arbeitsspeicher, dieselbe Ablage.
    final nachher = VaultSecretStore(
        ablage: ablage, basis: InMemorySecretStore(), jetzt: () => 2);
    expect(await nachher.read(), isNull);
  });

  test('mit Passwort ueberlebt sie das Neuladen — und nur mit dem Passwort',
      () async {
    final ablage = SpeicherAblage();
    final basis = InMemorySecretStore();
    final vorher = VaultSecretStore(ablage: ablage, basis: basis, jetzt: () => 1);
    await vorher.write(entropie);
    await vorher.fuegeHinzu(pw());

    // Die Entropie hat den Grundspeicher verlassen, die Ablage enthaelt sie
    // nicht im Klartext.
    expect(await basis.read(), isNull);
    expect(ablage.wert, isNotNull);
    expect(ablage.wert!.contains(String.fromCharCodes(entropie)), isFalse);

    final nachher = VaultSecretStore(
        ablage: ablage, basis: InMemorySecretStore(), jetzt: () => 2);
    await expectLater(nachher.read(), throwsA(isA<LockedException>()));
    await expectLater(nachher.entsperreMit(pw('ein anderes langes Passwort 67890')),
        throwsA(isA<UnlockFailedException>()));
    expect(await nachher.entsperreMit(pw()), entropie);
    expect(await nachher.read(), entropie);
  });

  test('delete raeumt die Ablage ab', () async {
    final ablage = SpeicherAblage();
    final t = VaultSecretStore(
        ablage: ablage, basis: InMemorySecretStore(), jetzt: () => 1);
    await t.write(entropie);
    await t.fuegeHinzu(pw());
    await t.delete();
    expect(ablage.existiert(), isFalse);
  });

  test('delete versucht es noch einmal, wenn die Ablage nicht gleich weggeht',
      () async {
    final ablage = _ZaeheAblage(fehlversuche: 2)..wert = 'x';
    final t = VaultSecretStore(
        ablage: ablage, basis: InMemorySecretStore(), jetzt: () => 1);
    await t.delete();
    expect(ablage.wert, isNull);
    expect(t.restGeblieben, isFalse);
  });

  test('bleibt sie trotzdem, sagt delete es, und die Entropie ist weg',
      () async {
    final ablage = _ZaeheAblage(fehlversuche: 1000)..wert = 'x';
    final basis = InMemorySecretStore();
    await basis.write(entropie);
    final t = VaultSecretStore(ablage: ablage, basis: basis, jetzt: () => 1);
    await t.delete();
    expect(t.restGeblieben, isTrue);
    expect(await basis.read(), isNull);
  });

  group('Ein Loeschen, das nicht zu Ende kam', () {
    late Directory ordner;
    late _KlemmendeDatei klemmt;
    List<String> namen() => [
          for (final f in ordner.listSync()) f.uri.pathSegments.last,
        ]..sort();

    setUp(() {
      ordner = Directory.systemTemp.createTempSync('bitdm_rest');
      klemmt = _KlemmendeDatei(vaultDateiIn(ordner.path));
    });
    tearDown(() => ordner.deleteSync(recursive: true));

    test('geht beim naechsten Start weiter, und die Datei gilt schon als weg',
        () async {
      final ablage = DateiFachAblage(klemmt);
      await ablage.schreibe('geheim');
      expect(ablage.loesche, throwsA(isA<FileSystemException>()));
      expect(ablage.existiert(), isFalse);
      expect(klemmt.echt.readAsStringSync(), isEmpty, reason: 'geleert');
      final vermerk = namen().singleWhere((n) => n != vaultDateiname);
      expect(vermerk, isNot(contains('faecher')));
      expect(vermerk, isNot(contains('bitdm')));

      // Naechster Start, das andere Programm ist fertig.
      klemmt.klemmt = false;
      expect(DateiFachAblage(klemmt).existiert(), isFalse);
      expect(namen(), isEmpty);
    });

    test('nimmt eine neue Datei nicht mit', () async {
      await DateiFachAblage(klemmt).schreibe('alt');
      expect(DateiFachAblage(klemmt).loesche, throwsA(isA<FileSystemException>()));
      await DateiFachAblage(klemmt).schreibe('neu');
      final danach = DateiFachAblage(klemmt);
      expect(danach.existiert(), isTrue);
      expect(await danach.lies(), 'neu');
      expect(namen(), [vaultDateiname]);
    });

    test('betrifft nur diese eine Datei', () async {
      await DateiFachAblage(klemmt).schreibe('alt');
      final andere = DateiFachAblage(File('${ordner.path}/anzeige.json'));
      await andere.schreibe('bleibt');
      expect(DateiFachAblage(klemmt).loesche, throwsA(isA<FileSystemException>()));
      expect(andere.existiert(), isTrue);
      expect(await andere.lies(), 'bleibt');
    });
  });

  test('die Nebendatei geht beim Loeschen mit, und ein alter Rest beim Lesen',
      () async {
    final ordner = Directory.systemTemp.createTempSync('bitdm_neben');
    addTearDown(() => ordner.deleteSync(recursive: true));
    final datei = vaultDateiIn(ordner.path);
    final neben = File('${datei.path}.neu');

    datei.writeAsStringSync('eins');
    neben.writeAsStringSync('zwei');
    DateiFachAblage(datei).loesche();
    expect(ordner.listSync(), isEmpty);

    // Auch wenn es nur die Nebendatei gibt.
    neben.writeAsStringSync('zwei');
    DateiFachAblage(datei).loesche();
    expect(ordner.listSync(), isEmpty);

    datei.writeAsStringSync('eins');
    neben.writeAsStringSync('zwei');
    expect(await DateiFachAblage(datei).lies(), 'eins');
    expect(neben.existsSync(), isFalse);
    expect(datei.readAsStringSync(), 'eins');
  });

  test('die Datei-Ablage verhaelt sich wie vorher: ersetzt als Ganzes',
      () async {
    final ordner = Directory.systemTemp.createTempSync('bitdm_fach');
    addTearDown(() => ordner.deleteSync(recursive: true));
    final ablage = DateiFachAblage(vaultDateiIn(ordner.path));
    expect(ablage.existiert(), isFalse);
    await ablage.schreibe('eins');
    await ablage.schreibe('zwei');
    expect(await ablage.lies(), 'zwei');
    // Keine Nebendatei bleibt liegen.
    expect(File('${ablage.datei.path}.neu').existsSync(), isFalse);
    ablage.loesche();
    expect(ablage.existiert(), isFalse);
    ablage.loesche(); // wirft nicht, wenn es sie nicht gibt
  });

  group('EIN EINTRAG IM BROWSER, der sich nicht loeschen laesst', () {
    test('ohne Stoerung ist er weg', () async {
      final e = _Eintrag();
      await e.ablage().schreibe('eins');
      expect(e.ablage().existiert(), isTrue);
      e.ablage().loesche();
      expect(e.wert, isNull);
      e.ablage().loesche(); // wirft nicht, wenn es ihn nicht gibt
    });

    test('Entfernen geht nicht: dann wird er geleert, und das zaehlt als weg', () async {
      final e = _Eintrag();
      await e.ablage().schreibe('geheim');
      e.entfernenGeht = false;
      e.ablage().loesche();
      expect(e.wert, '');
      expect(e.ablage().existiert(), isFalse);
      e.entfernenGeht = true;
      expect(e.ablage().existiert(), isFalse);
      expect(e.wert, isNull, reason: 'der naechste Start raeumt auch den leeren weg');
    });

    test('GEHT BEIDES NICHT, sagt er es, und der naechste Start loescht ihn', () async {
      final e = _Eintrag();
      await e.ablage().schreibe('geheim');
      e
        ..entfernenGeht = false
        ..schreibenGeht = false;
      expect(e.ablage().loesche, throwsStateError);
      expect(e.ablage().existiert(), isFalse, reason: 'er gilt als weg, auch wenn er klemmt');
      expect(e.wert, 'geheim');
      e
        ..entfernenGeht = true
        ..schreibenGeht = true;
      expect(e.ablage().existiert(), isFalse);
      expect(e.wert, isNull);
      expect(e.zettel.steht, isNull);
    });

    test('ein neuer Inhalt ist davon nicht betroffen', () async {
      final e = _Eintrag();
      await e.ablage().schreibe('alt');
      e
        ..entfernenGeht = false
        ..schreibenGeht = false;
      expect(e.ablage().loesche, throwsStateError);
      e.schreibenGeht = true;
      await e.ablage().schreibe('neu');
      expect(e.ablage().existiert(), isTrue);
      expect(await e.ablage().lies(), 'neu');
    });
  });
}
