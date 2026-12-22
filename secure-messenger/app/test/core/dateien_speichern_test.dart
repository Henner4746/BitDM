// dateien_speichern_test.dart — "Speichern unter" (Dateien.speichere): wohin,
// was bei Abbruch, und dass ein Fehler nicht wie ein Abbruch aussieht.

import 'dart:io';

import 'package:bitdm/core/dateien.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const kanal = MethodChannel('bitdm/dateien');
  const pfade = MethodChannel('plugins.flutter.io/path_provider');
  TestDefaultBinaryMessenger bote() =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory tmp;
  late File quelle;
  final echt = Dateien.kopierer;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('bitdm_speichern');
    quelle = File('${tmp.path}/klar.bin')..writeAsStringSync('Inhalt');
    bote().setMockMethodCallHandler(pfade, (_) async => tmp.path);
  });
  tearDown(() {
    bote().setMockMethodCallHandler(kanal, null);
    bote().setMockMethodCallHandler(pfade, null);
    debugDefaultTargetPlatformOverride = null;
    Dateien.kopierer = echt;
    tmp.deleteSync(recursive: true);
  });

  /// Wie am PC: 'speichern' kennt der Kanal nicht, 'speicherort' schon.
  void wiePc(Future<Object?> Function() antwort) =>
      bote().setMockMethodCallHandler(kanal, (c) async {
        if (c.method == 'speicherort') return antwort();
        throw MissingPluginException();
      });

  test('ANDROID: DER NAME, DEN DIE DATEI WIRKLICH BEKAM, null bei Abbruch', () async {
    // Im Dialog umbenannt, oder "(1)" angehaengt, weil es den Namen schon gab.
    bote().setMockMethodCallHandler(kanal, (c) async => 'a (1).jpg');
    expect(await Dateien.speichere(quelle.path, 'a.jpg'), 'a (1).jpg');
    // Der Anbieter nennt keinen: dann der vorgeschlagene.
    bote().setMockMethodCallHandler(kanal, (c) async => '');
    expect(await Dateien.speichere(quelle.path, 'a.jpg'), 'a.jpg');
    bote().setMockMethodCallHandler(kanal, (c) async => null);
    expect(await Dateien.speichere(quelle.path, 'a.jpg'), isNull);
  });

  test('ANDROID, CLOUD-ORDNER: gespeichert, aber nicht nachzulesen, wird gesagt',
      () async {
    bote().setMockMethodCallHandler(
        kanal, (c) async => {'name': 'a (1).bitdm', 'ungeprueft': true});
    const wahl = SystemDateiWahl(imBrowser: false);
    expect(await wahl.speichereSicherung(quelle.path, 'a.bitdm'),
        (wo: 'a (1).bitdm', geprueft: false));
    // Wo es nicht darauf ankommt, zaehlt nur der Name.
    expect(await wahl.speichere(quelle.path, 'a.bitdm'), 'a (1).bitdm');
    bote().setMockMethodCallHandler(kanal, (c) async => 'a.bitdm');
    expect(await wahl.speichereSicherung(quelle.path, 'a.bitdm'),
        (wo: 'a.bitdm', geprueft: true));
    bote().setMockMethodCallHandler(kanal, (c) async => null);
    expect(await wahl.speichereSicherung(quelle.path, 'a.bitdm'), isNull);
  });

  test('ANDROID OHNE DATEIWAEHLER: ein Fehler, nicht still nichts', () async {
    bote().setMockMethodCallHandler(
        kanal, (c) async => throw PlatformException(code: 'keineAuswahl'));
    await expectLater(
        Dateien.speichere(quelle.path, 'a.jpg'), throwsA(isA<FileSystemException>()));
  });

  test('PC: ABGESCHNITTEN IST NICHT GESPEICHERT, und es bleibt nichts liegen', () async {
    // Eine Platte, die "geschrieben" sagt und nur die Haelfte behaelt.
    Dateien.kopierer = (q, z) async =>
        z.writeAsBytesSync(q.readAsBytesSync().sublist(0, 3));
    final ziel = '${tmp.path}/ziel.bitdm';
    wiePc(() async => ziel);
    await expectLater(Dateien.speichere(quelle.path, 'a.bitdm'),
        throwsA(isA<FileSystemException>()));
    expect(File(ziel).existsSync(), isFalse,
        reason: 'die halbe Datei saehe aus wie eine Sicherung');
  });

  test('PC: EIN FALSCHES BYTE FAELLT AUF', () async {
    Dateien.kopierer = (q, z) async =>
        z.writeAsBytesSync([...q.readAsBytesSync()]..last ^= 1);
    wiePc(() async => '${tmp.path}/ziel.bitdm');
    await expectLater(Dateien.speichere(quelle.path, 'a.bitdm'),
        throwsA(isA<FileSystemException>()));
  });

  test('PC: SCHEITERT DAS ERSETZEN, BLEIBT DIE ALTE DATEI GANZ', () async {
    final ziel = File('${tmp.path}/ziel.bitdm')..writeAsStringSync('die alte Sicherung');
    wiePc(() async => ziel.path);
    Dateien.kopierer = (q, z) async {
      z.writeAsBytesSync([1]);
      throw const FileSystemException('voll');
    };
    await expectLater(Dateien.speichere(quelle.path, 'a.bitdm'),
        throwsA(isA<FileSystemException>()));
    expect(ziel.readAsStringSync(), 'die alte Sicherung');
    expect(tmp.listSync().where((d) => d.path.contains('bitdm-neu')), isEmpty);

    Dateien.kopierer = echt;
    expect(await Dateien.speichere(quelle.path, 'a.bitdm'), ziel.path);
    expect(ziel.readAsStringSync(), 'Inhalt');
    expect(tmp.listSync().where((d) => d.path.contains('bitdm-neu')), isEmpty);
  });

  test('PC: groesser als ein Lesestueck (1 MB)', () async {
    quelle.writeAsBytesSync(List.generate((1 << 20) + 5, (i) => i & 0xff));
    final ziel = '${tmp.path}/gross.bitdm';
    wiePc(() async => ziel);
    expect(await Dateien.speichere(quelle.path, 'a.bitdm'), ziel);
    expect(File(ziel).lengthSync(), (1 << 20) + 5);
  });

  test('ANDROID, GERAET VOLL: EIN FEHLER, KEIN "ABGEBROCHEN"', () async {
    bote().setMockMethodCallHandler(kanal,
        (c) async => throw PlatformException(code: 'speichern', message: 'ENOSPC'));
    await expectLater(
        Dateien.speichere(quelle.path, 'a.jpg'), throwsA(isA<FileSystemException>()),
        reason: 'es sah aus, als haette der Nutzer abgebrochen');
  });

  test('PC: DORTHIN, WO DER DIALOG SAGT', () async {
    final ziel = '${tmp.path}/ziel.jpg';
    wiePc(() async => ziel);
    expect(await Dateien.speichere(quelle.path, 'a.jpg'), ziel);
    expect(File(ziel).readAsStringSync(), 'Inhalt');
  });

  test('PC: ABGEBROCHEN HEISST NICHTS GESCHRIEBEN', () async {
    final vorher = tmp.listSync().length;
    wiePc(() async => null);
    expect(await Dateien.speichere(quelle.path, 'a.jpg'), isNull);
    expect(tmp.listSync(), hasLength(vorher));
  });

  test('PC OHNE DIALOG: IN DEN DOWNLOAD-ORDNER, OHNE ETWAS ZU UEBERSCHREIBEN',
      () async {
    File('${tmp.path}${Platform.pathSeparator}a.jpg').writeAsStringSync('ALT');
    final wo = await Dateien.speichere(quelle.path, 'a.jpg');
    expect(wo, endsWith('a (2).jpg'));
    expect(File(wo!).readAsStringSync(), 'Inhalt');
    expect(File('${tmp.path}${Platform.pathSeparator}a.jpg').readAsStringSync(), 'ALT',
        reason: 'die vorhandene Datei wurde ueberschrieben');
    expect(await Dateien.speichere(quelle.path, 'a.jpg'), endsWith('a (3).jpg'));
  });

  test('PC: SCHREIBEN SCHEITERT — FEHLER', () async {
    wiePc(() async => '${tmp.path}/gibt/es/nicht/a.jpg');
    await expectLater(
        Dateien.speichere(quelle.path, 'a.jpg'), throwsA(isA<FileSystemException>()));
  });

  test('freier Name auch ohne Endung', () async {
    File('${tmp.path}${Platform.pathSeparator}LIESMICH').writeAsStringSync('x');
    expect(await Dateien.freierName(tmp, 'LIESMICH'), endsWith('LIESMICH (2)'));
    expect(await Dateien.freierName(tmp, 'neu.txt'), endsWith('neu.txt'));
  });

  group('Ohne Datenlimit', () {
    test('Android fragt das System; im Zweifel nein', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(await Dateien.ohneDatenlimit(imBrowser: false), isFalse);
      bote().setMockMethodCallHandler(kanal, (c) async => c.method == 'ohneDatenlimit');
      expect(await Dateien.ohneDatenlimit(imBrowser: false), isTrue);
      debugDefaultTargetPlatformOverride = null;
    });
    test('PC ja, Browser nein', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      expect(await Dateien.ohneDatenlimit(imBrowser: false), isTrue);
      expect(await Dateien.ohneDatenlimit(imBrowser: true), isFalse);
      debugDefaultTargetPlatformOverride = null;
    });
  });
}
