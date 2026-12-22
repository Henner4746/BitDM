// anhang_zustand_test.dart — was AppState aus einem Anhang macht, der NICHT
// durchgeht (Nachtlauf vom 22.12.2026).
//
// Die Regeln, die hier festgehalten sind:
//   * Eine Aufnahme geht nicht verloren, nur weil das Netz fehlte.
//   * Ein kaputtes Foto haelt die anderen nicht auf und wird beim Namen
//     genannt.
//   * Leer ist nicht zu gross.
//   * Eine Meldung steht in der Unterhaltung, zu der sie gehoert, und geht
//     weg, wenn der naechste Versuch klappt.

import 'dart:io';
import 'dart:typed_data';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/anhang/anhang_versand.dart';
import 'package:bitdm/core/anhang/lager_client.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/sprache.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ein Kern, dessen Versand sich zum Scheitern bringen laesst.
class WackelKern extends FakeMessengerCore {
  final gesendet = <String>[];

  /// Was der naechste Versand wirft; [nachStueck] sagt, ab dem wievielten.
  Object? wirft;
  int ab = 0;

  @override
  Future<Message> sendeAnhang(String contactId, File datei,
      {String? name,
      int? groesse,
      bool einmal = false,
      bool weitergeleitet = false}) async {
    await datei.readAsBytes(); // wie der echte: er liest die Quelle
    if (wirft != null && gesendet.length >= ab) throw wirft!;
    gesendet.add(name ?? '');
    return super.sendeAnhang(contactId, datei,
        name: name, groesse: groesse, einmal: einmal, weitergeleitet: weitergeleitet);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late WackelKern kern;
  late AppState st;
  late String an;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('bitdm_zustand');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (_) async => tmp.path);
    kern = WackelKern();
    st = AppState(kern);
    await st.boot();
    await st.identitaetAnlegen();
    an = (await kern.getContacts())
        .firstWhere((k) => k.state == ContactState.active)
        .id;
  });

  tearDown(() {
    st.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'), null);
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  Uint8List probe(String name) => File('test/anhang/proben/$name').readAsBytesSync();

  ({File datei, String name, int groesse}) bild(String name, Uint8List bytes,
      {int? groesse}) {
    final f = File('${tmp.path}${Platform.pathSeparator}$name')
      ..writeAsBytesSync(bytes);
    return (datei: f, name: name, groesse: groesse ?? bytes.length);
  }

  Aufnahme aufnahme([String name = 'aufnahme.m4a']) {
    final f = File('${tmp.path}${Platform.pathSeparator}$name')
      ..writeAsBytesSync(List.filled(2048, 1));
    return Aufnahme(f.path, const Duration(seconds: 67));
  }

  group('EINE AUFNAHME GEHT NICHT VERLOREN', () {
    test('KEIN NETZ: sie bleibt, und "Senden" geht danach', () async {
      kern.wirft = const SocketException('kein Netz');
      final a = aufnahme();
      await st.sendeSprachnachricht(an, a, einmal: true);
      expect(File(a.pfad).existsSync(), isTrue,
          reason: 'die Aufnahme war nach dem Fehler weg');
      expect(st.letzterFehler, 'anhangNetz');
      final o = st.offeneAufnahmen.single;
      expect(o.chatId, an);
      expect(o.einmal, isTrue, reason: 'aus "nur einmal" wurde ein normaler Ton');

      kern.wirft = null;
      await st.sendeSprachnachricht(o.chatId, o.aufnahme, einmal: o.einmal);
      expect(st.offeneAufnahmen, isEmpty);
      expect(st.letzterFehler, isNull, reason: 'die alte Meldung blieb stehen');
      expect(File(a.pfad).existsSync(), isFalse,
          reason: 'die Aufnahme lag unverschluesselt weiter');
      expect(sprachName.hasMatch(kern.gesendet.single), isTrue);
    });

    test('ABGEBROCHEN MIT DEM ×: sie bleibt', () async {
      st.addListener(() {
        final k = st.schwebendeKennung;
        if (k != null && st.fortschritt[k] != null) st.brichAnhangAb();
      });
      final a = aufnahme();
      await st.sendeSprachnachricht(an, a);
      expect(st.letzterFehler, isNull);
      expect(st.offeneAufnahmen, hasLength(1));
      expect(File(a.pfad).existsSync(), isTrue);
    });

    test('NOCH EINMAL GESCHEITERT: eine Karte, nicht zwei', () async {
      kern.wirft = const LagerException('weg');
      final a = aufnahme();
      await st.sendeSprachnachricht(an, a);
      await st.sendeSprachnachricht(an, a);
      expect(st.offeneAufnahmen, hasLength(1));
    });

    test('VERWERFEN loescht die Datei', () async {
      kern.wirft = const LagerException('weg');
      final a = aufnahme();
      await st.sendeSprachnachricht(an, a);
      await st.verwirfAufnahme(st.offeneAufnahmen.single);
      expect(st.offeneAufnahmen, isEmpty);
      expect(File(a.pfad).existsSync(), isFalse);
      expect(st.letzterFehler, isNull);
    });
  });

  group('MEHRERE FOTOS, EINS KAPUTT', () {
    test('DIE ANDEREN GEHEN HINAUS, DAS KAPUTTE STEHT MIT NAMEN DA', () async {
      final r = await st.bilderSenden(an, [
        bild('a.jpg', probe('mit_gps.jpg')),
        bild('leer.jpg', Uint8List(0)),
        bild('b.png', probe('mit_text.png')),
        bild('riesig.jpg', probe('mit_gps.jpg'),
            groesse: AnhangVersand.hoechstGroesse + 1),
        bild('c.webp', probe('mit_exif.webp')),
      ], unterschrift: 'Fuenf Bilder');
      expect(r, (gesendet: 3, unterschriftGesendet: true));
      expect(st.letzterFehler, 'anhangTeils');
      expect([for (final n in st.nichtGesendet) n.name], ['leer.jpg', 'riesig.jpg']);
      expect(st.nichtGesendet.first.grund, 'anhangLeer');
      expect(st.stapelGroesse, 5);
    });

    test('EIN FOTO, DAS INZWISCHEN WEG IST', () async {
      final fort = bild('fort.jpg', probe('mit_gps.jpg'));
      fort.datei.deleteSync();
      final r = await st.bilderSenden(
          an, [fort, bild('b.png', probe('mit_text.png'))]);
      expect(r.gesendet, 1);
      expect(st.nichtGesendet.single.name, 'fort.jpg');
      expect(st.nichtGesendet.single.grund, 'anhangDatei');
    });

    test('NETZ WEG MITTENDRIN: SCHLUSS, UND ES STEHT DA, WIE VIELE FEHLEN', () async {
      kern
        ..wirft = const SocketException('weg')
        ..ab = 1;
      final r = await st.bilderSenden(an, [
        bild('a.jpg', probe('mit_gps.jpg')),
        bild('b.png', probe('mit_text.png')),
        bild('c.webp', probe('mit_exif.webp')),
      ]);
      expect(r.gesendet, 1);
      expect(kern.gesendet, hasLength(1));
      expect(st.letzterFehler, 'anhangNetz');
      expect(st.nichtGesendet, hasLength(2));
      expect(st.stapelGroesse, 3);
    });
  });

  group('Woran es lag', () {
    test('LEER IST NICHT ZU GROSS', () async {
      expect(await st.anhangSenden(an, bild('leer.txt', Uint8List(0)).datei),
          AnhangAusgang.fehler);
      expect(st.letzterFehler, 'anhangLeer');
    });

    test('EINE DATEI, DIE SICH NICHT LESEN LAESST, IST KEIN NETZFEHLER', () async {
      final f = File('${tmp.path}${Platform.pathSeparator}gibtsnicht.txt');
      expect(await st.anhangSenden(an, f, groesse: 100), AnhangAusgang.fehler);
      expect(st.letzterFehler, 'anhangDatei');
    });

    test('DER NAECHSTE VERSUCH KLAPPT: DIE ALTE MELDUNG IST WEG', () async {
      await st.anhangSenden(an, bild('leer.txt', Uint8List(0)).datei);
      expect(st.letzterFehler, isNotNull);
      await st.anhangSenden(an, bild('voll.txt', Uint8List(20)).datei);
      expect(st.letzterFehler, isNull);
    });
  });

  group('Die Meldung gehoert zu ihrer Unterhaltung', () {
    test('ANDERSWO STEHT SIE NICHT, DORT WARTET SIE, UND DANN GEHT SIE', () async {
      final andere = (await kern.getContacts())
          .firstWhere((k) => k.state == ContactState.active && k.id != an)
          .id;
      await st.unterhaltungOeffnen(andere);
      st.offeneUnterhaltung = andere;
      // Der Versand von vorhin scheitert, waehrend man woanders liest.
      await st.anhangSenden(an, bild('leer.txt', Uint8List(0)).datei);
      expect(st.fehlerGehoertZu(andere), isFalse);
      expect(st.fehlerGehoertZu(an), isTrue);

      await st.unterhaltungOeffnen(an);
      st.offeneUnterhaltung = an;
      expect(st.letzterFehler, 'anhangLeer', reason: 'niemand hat sie gesehen');

      await st.unterhaltungOeffnen(andere);
      expect(st.letzterFehler, isNull, reason: 'gesehen, also weg');
    });
  });

  group('Holen abbrechen', () {
    test('KEIN FEHLER, UND DANACH GEHT ES NOCH EINMAL', () async {
      final eintrag = AnhangEintrag(
          messageId: 'holen-1',
          chatId: an,
          senderId: an,
          name: 'film.mp4',
          groesse: 5000,
          zustand: AnhangZustand.angekuendigt);
      kern.simuliereAnhang(
          Message(
              id: 'holen-1',
              chatId: an,
              senderId: an,
              text: 'film.mp4',
              kind: MessageKind.anhang,
              isMine: false,
              timestamp: DateTime.now(),
              status: MessageStatus.delivered),
          eintrag);
      var gebrochen = false;
      void brich() {
        if (!gebrochen && st.fortschritt[eintrag.messageId] != null) {
          gebrochen = true;
          st.brichHolenAb(an, eintrag.messageId);
        }
      }

      st.addListener(brich);
      await st.anhangHolen(an, eintrag.messageId);
      expect(gebrochen, isTrue);
      expect(st.letzterFehler, isNull);
      expect(st.anhaenge[an]![eintrag.messageId]!.zustand, AnhangZustand.angekuendigt);
      st.removeListener(brich);

      await st.anhangHolen(an, eintrag.messageId);
      expect(st.anhaenge[an]![eintrag.messageId]!.zustand, AnhangZustand.da);
    });
  });
}
