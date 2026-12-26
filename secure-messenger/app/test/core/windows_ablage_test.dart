// windows_ablage_test.dart — unter Windows liegen Identitaet und Wallet in EINER Datei. Keine der
// beiden darf verschwinden, weil die Datei einmal nicht aufgeht.
//
// Auf jedem Rechner laeuft es mit einem nachgestellten Schutz und nachgestellten Sperren, auf
// einem echten Windows zusaetzlich mit DPAPI und mit Dateien, die ein anderer wirklich festhaelt.

import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

import 'package:bitdm/core/errors.dart';
import 'package:bitdm/core/geraetespeicher.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/core/wallet/wallet_ablage.dart';
import 'package:bitdm/core/windows_ablage.dart';
import 'package:bitdm/core/windows_dpapi.dart';
import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';

const _identitaet = 'bitdm_identity_entropy_v1', _wallet = 'bitdm_wallet_v1';

/// Statt DPAPI: dreht jedes Byte und haengt eine Pruefsumme an.
Uint8List _zu(Uint8List klar) =>
    Uint8List.fromList([for (final b in klar) b ^ 0x5a, klar.fold(0, (s, b) => (s + b) & 0xff)]);
Uint8List _auf(Uint8List geheim) {
  if (geheim.isEmpty) throw const FormatException('leer');
  final klar = Uint8List.fromList([for (final b in geheim.take(geheim.length - 1)) b ^ 0x5a]);
  if (klar.fold(0, (s, b) => (s + b) & 0xff) != geheim.last) throw const FormatException('kaputt');
  return klar;
}

/// Was der Datei gerade fehlt: je Handgriff, wie oft er noch scheitert (-1: immer).
class _Stoerung {
  final offen = <String, int>{};

  /// Das Hineinschreiben kommt nur zur Haelfte an.
  bool reisstAb = false;

  void pruefe(String was, String pfad) {
    final n = offen[was] ?? 0;
    if (n == 0) return;
    if (n > 0) offen[was] = n - 1;
    // 32: ERROR_SHARING_VIOLATION.
    throw FileSystemException(was, pfad, const OSError('wird gerade benutzt', 32));
  }
}

class _GestoerteDatei extends Fake implements File {
  _GestoerteDatei(this._echt, this._s);
  final File _echt;
  final _Stoerung _s;

  @override
  String get path => _echt.path;
  @override
  bool existsSync() => _echt.existsSync();
  @override
  Future<Uint8List> readAsBytes() async {
    _s.pruefe('lesen', path);
    return _echt.readAsBytes();
  }

  @override
  Future<File> writeAsBytes(List<int> b,
      {FileMode mode = FileMode.write, bool flush = false}) async {
    final hinein = !path.endsWith('.neu');
    _s.pruefe(hinein ? 'hineinschreiben' : 'schreiben', path);
    if (hinein && _s.reisstAb) {
      _echt.writeAsBytesSync(b.sublist(0, b.length ~/ 2), flush: true);
      throw FileSystemException('abgerissen', path);
    }
    return _echt.writeAsBytes(b, mode: mode, flush: flush);
  }

  @override
  void writeAsBytesSync(List<int> b, {FileMode mode = FileMode.write, bool flush = false}) {
    _s.pruefe('leeren', path);
    _echt.writeAsBytesSync(b, mode: mode, flush: flush);
  }

  @override
  Future<File> rename(String neu) async {
    _s.pruefe('tauschen', path);
    return _echt.rename(neu);
  }

  @override
  Future<FileSystemEntity> delete({bool recursive = false}) async {
    _s.pruefe('loeschen', path);
    return _echt.delete();
  }

  @override
  void deleteSync({bool recursive = false}) => _echt.deleteSync();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pfade = MethodChannel('plugins.flutter.io/path_provider');
  final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final entropie = Uint8List.fromList(List.filled(16, 7));
  final anfang = {_identitaet: base64.encode(entropie), _wallet: 'geld'};

  late Directory ordner;
  late File datei, neben;
  late _Stoerung stoerung;
  final vorher = FlutterSecureStoragePlatform.instance;

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    ordner = Directory.systemTemp.createTempSync('bitdm-ablage');
    datei = File('${ordner.path}/${WindowsAblage.name}');
    neben = File('${datei.path}.neu');
    stoerung = _Stoerung();
    bote.setMockMethodCallHandler(pfade, (_) async => ordner.path);
  });
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    FlutterSecureStoragePlatform.instance = vorher;
    bote.setMockMethodCallHandler(pfade, null);
    ordner.deleteSync(recursive: true);
  });

  void lege(Map<String, String> was, Uint8List Function(Uint8List) zu) =>
      datei.writeAsBytesSync(zu(utf8.encode(jsonEncode(was))));

  Future<void> beideDa() async {
    expect(await DeviceSecretStore().read(), entropie);
    expect(await GeraeteWalletAblage().lies(), 'geld');
  }

  group('nachgestellt', () {
    setUp(() {
      FlutterSecureStoragePlatform.instance = WindowsAblage(
          zu: _zu, auf: _auf, geduld: const Duration(milliseconds: 300));
      lege(anfang, _zu);
    });

    // Die echte Datei wird draussen angelegt, sonst riefe sich die Umleitung selbst.
    final draussen = Zone.current;
    Future<T> gestoert<T>(Future<T> Function() tun) => IOOverrides.runZoned(tun,
        createFile: (p) => _GestoerteDatei(draussen.run(() => File(p)), stoerung));

    test('liest, was das Paket geschrieben hat, und schreibt dasselbe Format', () async {
      await beideDa();
      await GeraeteWalletAblage().schreibe('mehr');
      expect(jsonDecode(utf8.decode(_auf(datei.readAsBytesSync()))),
          {_identitaet: base64.encode(entropie), _wallet: 'mehr'});
      expect(neben.existsSync(), isFalse);
    });

    test('KURZ FESTGEHALTEN: es wird gewartet, und beide sind da', () async {
      stoerung.offen['lesen'] = 3;
      await gestoert(beideDa);
    });

    test('LANGE FESTGEHALTEN ist ein Fehler, nie „nichts da“', () async {
      stoerung.offen['lesen'] = -1;
      await gestoert(() async {
        await expectLater(
            DeviceSecretStore().read(), throwsA(isA<SchluesselspeicherException>()));
        await expectLater(GeraeteWalletAblage().lies(), throwsA(isA<FileSystemException>()));
        // DAS KOSTETE BEIM PAKET DIE IDENTITAET: es schrieb nur noch die Wallet zurueck.
        await expectLater(
            GeraeteWalletAblage().schreibe('neu'), throwsA(isA<FileSystemException>()));
        await expectLater(
            DeviceSecretStore().write(Uint8List(16)), throwsA(isA<SchluesselspeicherException>()));
      });
      await beideDa();
    });

    for (final was in [
      ['schreiben'],
      ['tauschen', 'hineinschreiben'],
    ]) {
      test('${was.join(' und ')} geht nicht: es bleibt beim Alten, und es haengt nicht', () async {
        for (final w in was) {
          stoerung.offen[w] = -1;
        }
        await gestoert(() => expectLater(
            GeraeteWalletAblage().schreibe('neu'), throwsA(isA<FileSystemException>())));
        await beideDa();
        expect(neben.existsSync(), isFalse);
        for (final w in was) {
          stoerung.offen[w] = 2;
        }
        await gestoert(() => GeraeteWalletAblage().schreibe('neu'));
        expect(await GeraeteWalletAblage().lies(), 'neu');
        expect(await DeviceSecretStore().read(), entropie);
      });
    }

    test('OFFEN IN EINEM ANDEREN PROGRAMM: Tauschen geht nicht, dann eben hinein', () async {
      stoerung.offen['tauschen'] = -1;
      await gestoert(() => GeraeteWalletAblage().schreibe('neu'));
      expect(await GeraeteWalletAblage().lies(), 'neu');
      expect(await DeviceSecretStore().read(), entropie);
      expect(neben.existsSync(), isFalse);
    });

    test('REISST DAS HINEINSCHREIBEN AB, gilt die ganze daneben', () async {
      stoerung.offen['tauschen'] = -1;
      stoerung.reisstAb = true;
      await gestoert(() => expectLater(
          GeraeteWalletAblage().schreibe('neu'), throwsA(isA<FileSystemException>())));
      expect(() => _auf(datei.readAsBytesSync()), throwsFormatException, reason: 'halb');
      expect(await DeviceSecretStore().read(), entropie);
      expect(await GeraeteWalletAblage().lies(), 'neu');
      expect(neben.existsSync(), isFalse);
    });

    test('KAPUTT: ein Fehler, und die Datei bleibt Zeichen fuer Zeichen liegen', () async {
      final heil = datei.readAsBytesSync();
      for (final kaputt in [
        Uint8List.fromList([...heil]..[5] ^= 1),
        heil.sublist(0, heil.length ~/ 2),
        Uint8List(0),
      ]) {
        datei.writeAsBytesSync(kaputt);
        for (var i = 0; i < 2; i++) {
          await expectLater(
              DeviceSecretStore().read(), throwsA(isA<SchluesselspeicherException>()));
        }
        await expectLater(GeraeteWalletAblage().lies(), throwsA(isA<AblageUnlesbar>()));
        await expectLater(GeraeteWalletAblage().schreibe('neu'), throwsA(isA<AblageUnlesbar>()));
        // Hier koennte auch die Identitaet liegen.
        await expectLater(GeraeteWalletAblage().loesche(), throwsA(isA<AblageUnlesbar>()));
        expect(datei.readAsBytesSync(), kaputt);
      }
      datei.writeAsBytesSync(heil);
      await beideDa();
    });

    test('der Fehler nennt nie, was darin steht', () async {
      datei.writeAsBytesSync(_zu(utf8.encode('geheimer Text, kein JSON')));
      final e = await GeraeteWalletAblage().lies().then<Object?>((_) => null, onError: (Object e) => e);
      expect('$e', 'AblageUnlesbar');
    });

    test('BEENDET BEIM SCHREIBEN: die alte gilt, der Rest geht weg', () async {
      neben.writeAsBytesSync(_zu(utf8.encode('{"$_wallet":"halb')));
      await beideDa();
      expect(neben.existsSync(), isFalse);
      // Auch ein ganzer Rest zaehlt nicht, solange die Hauptdatei da ist.
      neben.writeAsBytesSync(_zu(utf8.encode('{}')));
      await beideDa();
      expect(neben.existsSync(), isFalse);
    });

    test('beendet beim allerersten Schreiben, im letzten Schritt: sie ist da', () async {
      datei.renameSync(neben.path);
      await beideDa();
      expect(datei.existsSync(), isTrue);
      expect(neben.existsSync(), isFalse);
      // Eine halbe ist nichts.
      datei.deleteSync();
      neben.writeAsBytesSync(const [1, 2, 3]);
      expect(await DeviceSecretStore().read(), isNull);
      expect(neben.existsSync(), isFalse);
    });

    test('beide zugleich: keine geht verloren', () async {
      await DeviceSecretStore().delete();
      await GeraeteWalletAblage().loesche();
      await (DeviceSecretStore().write(entropie), GeraeteWalletAblage().schreibe('geld')).wait;
      await beideDa();
    });

    test('LOESCHEN: eine bleibt, ohne die letzte auch keine Datei', () async {
      await DeviceSecretStore().delete();
      expect(await DeviceSecretStore().read(), isNull);
      expect(await GeraeteWalletAblage().lies(), 'geld');
      await GeraeteWalletAblage().loesche();
      expect(ordner.listSync(), isEmpty);
    });

    test('LOESCHEN GEHT AUCH KAPUTT, und danach wieder Schreiben', () async {
      datei.writeAsBytesSync(const [1, 2, 3]);
      await DeviceSecretStore().delete();
      expect(await DeviceSecretStore().read(), isNull);
      await DeviceSecretStore().write(entropie);
      expect(await DeviceSecretStore().read(), entropie);
      datei.writeAsBytesSync(const [1, 2, 3]);
      await GeraeteWalletAblage(nurWallet: () async => true).loesche();
      await GeraeteWalletAblage().schreibe('neu');
      expect(await GeraeteWalletAblage().lies(), 'neu');
    });

    test('Loeschen der Identitaet nimmt die Wallet nicht mit, wenn die Datei nur kurz zu ist',
        () async {
      // So beim Einrichten der App-Sperre: die Identitaet zieht um.
      stoerung.offen['lesen'] = 2;
      await gestoert(() => DeviceSecretStore().delete());
      expect(await DeviceSecretStore().read(), isNull);
      expect(await GeraeteWalletAblage().lies(), 'geld');
    });

    test('ALLES LOESCHEN meldet, was liegen blieb', () async {
      stoerung.offen['loeschen'] = -1;
      stoerung.offen['leeren'] = -1;
      await gestoert(() => expectLater(
          loescheAlleEintraege(geraeteSchluesselspeicher, _identitaet),
          throwsA(isA<FileSystemException>())));
      stoerung.offen.clear();
      await gestoert(() => loescheAlleEintraege(geraeteSchluesselspeicher, _identitaet));
      expect(ordner.listSync(), isEmpty);
    });

    test('laesst sie sich nicht entfernen, aber leeren, ist der Inhalt weg', () async {
      stoerung.offen['loeschen'] = -1;
      await gestoert(() => expectLater(
          geraeteSchluesselspeicher.deleteAll(), throwsA(isA<FileSystemException>())));
      expect(datei.lengthSync(), 0);
    });
  });

  // Nur hier ist es wirklich Windows: .github/workflows/windows-pruefung.yml.
  group('AUF EINEM ECHTEN WINDOWS', skip: Platform.isWindows ? null : 'braucht Windows', () {
    setUp(() {
      FlutterSecureStoragePlatform.instance =
          WindowsAblage(geduld: const Duration(milliseconds: 1500));
      lege(anfang, dpapiZu);
    });

    /// Haelt [f] fest wie ein Virenscanner: solange kommt niemand anders heran. [teilt]: 0 niemand,
    /// 1 (FILE_SHARE_READ) nur Leser.
    void Function() halte(File f, {int teilt = 0}) {
      final k = DynamicLibrary.open('kernel32.dll');
      final auf = k.lookupFunction<
          IntPtr Function(Pointer<Utf16>, Uint32, Uint32, Pointer<Void>, Uint32, Uint32, IntPtr),
          int Function(Pointer<Utf16>, int, int, Pointer<Void>, int, int, int)>('CreateFileW');
      final zu = k.lookupFunction<Int32 Function(IntPtr), int Function(int)>('CloseHandle');
      final name = f.path.replaceAll('/', r'\').toNativeUtf16();
      // GENERIC_READ, OPEN_EXISTING.
      final griff = auf(name, 0x80000000, teilt, nullptr, 3, 0, 0);
      calloc.free(name);
      expect(griff, isNot(-1), reason: 'die Datei liess sich nicht festhalten');
      return () => zu(griff);
    }

    test('DPAPI: auf geht, was zu ging, sonst nichts', () {
      final klar = Uint8List.fromList(utf8.encode('Grüße'));
      final geheim = dpapiZu(Uint8List.fromList(klar));
      expect(latin1.decode(geheim).contains('Gr'), isFalse);
      expect(dpapiAuf(geheim), klar);
      expect(() => dpapiAuf(Uint8List.fromList([...geheim]..[geheim.length - 20] ^= 1)),
          throwsA(isA<Exception>()));
      expect(() => dpapiAuf(Uint8List(0)), throwsA(isA<Exception>()));
    });

    test('lesen, schreiben, loeschen', () async {
      await beideDa();
      await GeraeteWalletAblage().schreibe('mehr');
      expect(await GeraeteWalletAblage().lies(), 'mehr');
      expect(await DeviceSecretStore().read(), entropie);
      await loescheAlleEintraege(geraeteSchluesselspeicher, _identitaet);
      expect(ordner.listSync(), isEmpty);
    });

    test('KURZ FESTGEHALTEN: es wird gewartet', () async {
      final los = halte(datei);
      Future<void>.delayed(const Duration(milliseconds: 600), los);
      await beideDa();
    });

    test('LANGE FESTGEHALTEN: Fehler, und danach ist alles da', () async {
      final los = halte(datei);
      try {
        await expectLater(
            DeviceSecretStore().read(), throwsA(isA<SchluesselspeicherException>()));
        await expectLater(
            GeraeteWalletAblage().schreibe('neu'), throwsA(isA<FileSystemException>()));
        await expectLater(loescheAlleEintraege(geraeteSchluesselspeicher, _identitaet),
            throwsA(isA<FileSystemException>()));
      } finally {
        los();
      }
      await beideDa();
    });

    test('nur Leser zugelassen: Schreiben scheitert, statt fuer immer zu warten', () async {
      final los = halte(datei, teilt: 1);
      try {
        await beideDa();
        await expectLater(
            GeraeteWalletAblage().schreibe('neu'), throwsA(isA<FileSystemException>()));
      } finally {
        los();
      }
      await beideDa();
      expect(neben.existsSync(), isFalse);
    });

    test('IN EINEM ANDEREN PROGRAMM OFFEN, das alles erlaubt: Schreiben geht', () async {
      // 3: Lesen und Schreiben, 7: auch Loeschen. Beides verhindert den Tausch.
      for (final (teilt, wert) in [(3, 'eins'), (7, 'zwei')]) {
        final los = halte(datei, teilt: teilt);
        try {
          await GeraeteWalletAblage().schreibe(wert);
        } finally {
          los();
        }
        expect(await GeraeteWalletAblage().lies(), wert);
        expect(await DeviceSecretStore().read(), entropie);
        expect(neben.existsSync(), isFalse);
      }
    });

    test('schreibgeschuetzt: Fehler oder geschrieben, nie halb', () async {
      Process.runSync('attrib', ['+R', datei.path.replaceAll('/', r'\')]);
      try {
        await GeraeteWalletAblage().schreibe('neu');
      } on FileSystemException {
        // Auch gut.
      }
      Process.runSync('attrib', ['-R', datei.path.replaceAll('/', r'\')]);
      expect(await DeviceSecretStore().read(), entropie);
      expect(await GeraeteWalletAblage().lies(), anyOf('geld', 'neu'));
    });
  });
}
