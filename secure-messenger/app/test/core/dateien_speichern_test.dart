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

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('bitdm_speichern');
    quelle = File('${tmp.path}/klar.bin')..writeAsStringSync('Inhalt');
    bote().setMockMethodCallHandler(pfade, (_) async => tmp.path);
  });
  tearDown(() {
    bote().setMockMethodCallHandler(kanal, null);
    bote().setMockMethodCallHandler(pfade, null);
    debugDefaultTargetPlatformOverride = null;
    tmp.deleteSync(recursive: true);
  });

  /// Wie am PC: 'speichern' kennt der Kanal nicht, 'speicherort' schon.
  void wiePc(Future<Object?> Function() antwort) =>
      bote().setMockMethodCallHandler(kanal, (c) async {
        if (c.method == 'speicherort') return antwort();
        throw MissingPluginException();
      });

  test('ANDROID: Name bei Erfolg, null bei Abbruch', () async {
    bote().setMockMethodCallHandler(kanal, (c) async => true);
    expect(await Dateien.speichere(quelle.path, 'a.jpg'), 'a.jpg');
    bote().setMockMethodCallHandler(kanal, (c) async => false);
    expect(await Dateien.speichere(quelle.path, 'a.jpg'), isNull);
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
