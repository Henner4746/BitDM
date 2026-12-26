// offener_versand_test.dart — was nicht hinausging, bleibt da und laesst sich
// noch einmal senden (AppState.versende, offeneVersande; Nachtlauf vom
// 22.12.2026).
//
// Vorher verschwand es: der Versand scheiterte oder wurde abgebrochen, und
// der Nutzer waehlte Datei, Fotos und Bildunterschrift von vorne. Lief schon
// ein anderer Versand, ging gar nichts.

import 'dart:async';
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/anhang/anhang_versand.dart';
import 'package:bitdm/core/anhang/offener_versand.dart';
import 'package:bitdm/core/browser/dateisystem.dart';
import 'package:bitdm/core/browser/im_browser.dart';
import 'package:bitdm/core/empfang.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/sprache.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class WackelKern extends FakeMessengerCore {
  final gesendet = <String>[];
  Object? wirft;
  Object? holenWirft;
  Map<String, Object> wirftBei = const {};
  int ab = 0;

  @override
  Future<AnhangEintrag> holeAnhang(String contactId, String messageId) async {
    if (holenWirft case final w?) throw w;
    return super.holeAnhang(contactId, messageId);
  }

  /// Solange gesetzt, laedt der Anhang noch hoch.
  Completer<void>? haelt;

  @override
  Future<Message> sendeAnhang(String contactId, File datei,
      {String? name,
      int? groesse,
      bool einmal = false,
      bool weitergeleitet = false}) async {
    await datei.readAsBytes();
    if (haelt != null) await haelt!.future;
    if (wirft != null && gesendet.length >= ab) throw wirft!;
    if (wirftBei[datei.uri.pathSegments.last] case final w?) throw w;
    gesendet.add(name ?? '');
    return super.sendeAnhang(contactId, datei,
        name: name, groesse: groesse, einmal: einmal, weitergeleitet: weitergeleitet);
  }
}

class StillerDienst implements EmpfangsDienst {
  @override
  bool laeuft = false;
  @override
  Future<void> starte({required String titel, required String text}) async =>
      laeuft = true;
  @override
  Future<void> stoppe() async => laeuft = false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tmp;
  late WackelKern kern;
  late AppState st;
  late String an;
  late int frei;

  setUp(() async {
    frei = 0;
    tmp = Directory.systemTemp.createTempSync('bitdm_offen');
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

  BildZumSenden datei(String name, [int groesse = 64]) {
    final f = File('${tmp.path}${Platform.pathSeparator}$name')
      ..writeAsBytesSync(List.filled(groesse, 7));
    return (datei: f, name: name, groesse: groesse);
  }

  BildZumSenden foto(String name) {
    final b = File('test/anhang/proben/mit_text.png').readAsBytesSync();
    final f = File('${tmp.path}${Platform.pathSeparator}$name')..writeAsBytesSync(b);
    return (datei: f, name: name, groesse: b.length);
  }

  OffenerVersand versand(List<BildZumSenden> was, {String text = ''}) =>
      OffenerVersand(an, was, unterschrift: text, freigabe: () async => frei++);

  Future<void> bis(bool Function() fertig) async {
    for (var i = 0; i < 200 && !fertig(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(fertig(), isTrue, reason: 'nach vier Sekunden noch nicht so weit');
  }

  test('KEIN NETZ: DIE DATEI BLEIBT GEWAEHLT, "JETZT SENDEN" GENUEGT', () async {
    kern.wirft = const SocketException('weg');
    final r = await st.versende(versand([datei('plan.txt')]));
    expect(r, (gesendet: 0, unterschriftGesendet: false, offen: true));
    expect(frei, 0, reason: 'der Zugang zur Datei war schon zu');
    expect(st.offeneVersande.single.dateien.single.name, 'plan.txt');
    expect(st.offeneVersande.single.wartet, isFalse);

    kern.wirft = null;
    final r2 = await st.versende(st.offeneVersande.single);
    expect(r2.gesendet, 1);
    expect(st.offeneVersande, isEmpty);
    expect(frei, 1);
  });

  test('WEGGELEGT, WAEHREND EIN VIDEO HINAUSGEHT: DIE LEITUNG BLEIBT BIS ZUM ENDE',
      () async {
    st
      ..empfangsDienst = StillerDienst()
      ..empfangsTakt = EmpfangsTakt.viertelstunde;
    await bis(() => kern.connectionState == ConnectionState.online);
    kern.haelt = Completer<void>();
    final geht = st.versende(versand([datei('video.mp4')]));
    await bis(() => !st.versandFrei);

    st.vordergrund(false);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(kern.connectionState, ConnectionState.online,
        reason: 'jedes Stueck braucht eine Erlaubnis ueber diese Leitung');

    kern.haelt!.complete();
    expect((await geht).gesendet, 1);
    await bis(() => kern.connectionState == ConnectionState.disconnected);
  });

  test('LEITUNG GERADE ZU (StateError AUS dart:io): AUCH KEIN DATEIFEHLER', () async {
    // So antwortet WebSocket.add auf einer geschlossenen Leitung.
    kern.wirft = StateError('StreamSink is closed');
    final r = await st.versende(versand([datei('plan.txt')]));
    expect(st.letzterFehler, 'anhangFehler');
    expect(r.offen, isTrue, reason: 'die Datei war weg, obwohl nur das Netz fehlte');
    expect(frei, 0);
  });

  test('DIE DATEI HAT SICH GEAENDERT: DAS LIEGT AN IHR', () async {
    kern.wirft = const AnhangGeaendert();
    final r = await st.versende(versand([datei('plan.txt')]));
    expect(st.letzterFehler, 'anhangDatei');
    expect(r.offen, isFalse);
    expect(frei, 1);
  });

  test('ABGEBROCHEN: SIE BLEIBT AUCH, OHNE FEHLERMELDUNG', () async {
    void ab() {
      final k = st.schwebendeKennung;
      if (k != null && st.fortschritt[k] != null) st.brichAnhangAb();
    }

    st.addListener(ab);
    final r = await st.versende(versand([datei('plan.txt', 4096)]));
    st.removeListener(ab);
    expect(r.offen, isTrue);
    expect(st.letzterFehler, isNull);
    expect(st.offeneVersande, hasLength(1));
  });

  test('EINE LEERE DATEI WIRD NICHT AUFGEHOBEN', () async {
    final r = await st.versende(versand([datei('leer.txt', 0)]));
    expect(r.offen, isFalse);
    expect(st.offeneVersande, isEmpty,
        reason: 'eine Karte "Jetzt senden", die nie gehen kann');
    expect(frei, 1);
    expect(st.letzterFehler, 'anhangLeer');
  });

  test('LAEUFT SCHON EINER, STELLT SICH DER NAECHSTE AN UND GEHT VON SELBST',
      () async {
    final erster = st.versende(versand([datei('eins.txt')]));
    expect(st.schwebendeKennung, isNotNull);
    final r = await st.versende(versand([datei('zwei.txt')]));
    expect(r.offen, isTrue);
    expect(st.offeneVersande.single.wartet, isTrue);
    expect(st.letzterFehler, isNull, reason: 'warten ist kein Fehler');
    await erster;
    await bis(() => kern.gesendet.length == 2 && st.offeneVersande.isEmpty);
    expect(kern.gesendet, ['eins.txt', 'zwei.txt']);
    await bis(() => frei == 2);
  });

  test('GEHT DER WARTENDE DURCH, BLEIBT DIE MELDUNG ZUM ERSTEN STEHEN', () async {
    final erster = datei('eins.txt', 0);
    // Belegt den Platz, damit beide sich anstellen.
    final vorne = st.versende(versand([datei('null.txt')]));
    await st.versende(versand([erster]));
    await st.versende(versand([datei('zwei.txt')]));
    await vorne;
    await bis(() => kern.gesendet.length == 2 && st.offeneVersande.isEmpty);
    await bis(() => st.letzterFehler != null);
    expect(st.letzterFehler, 'anhangLeer',
        reason: 'eins.txt ging nicht hinaus, und niemand erfuhr es');
  });

  test('WAS WARTET, DRAENGELT SICH NICHT ZWISCHEN GETEILTE BILDER', () async {
    final aus = <AnhangAusgang>[];
    final geteilt = st.amStueck(() async {
      for (final n in ['a.txt', 'b.txt']) {
        aus.add(await st.anhangSenden(an, datei(n).datei, name: n, groesse: 64));
      }
    });
    await st.versende(versand([datei('wartet.txt')]));
    expect(st.offeneVersande.single.wartet, isTrue);
    await geteilt;
    expect(aus, [AnhangAusgang.gesendet, AnhangAusgang.gesendet],
        reason: 'das zweite bekam "Es geht schon eine Datei hinaus"');
    await bis(() => kern.gesendet.length == 3 && st.offeneVersande.isEmpty);
    expect(kern.gesendet, ['a.txt', 'b.txt', 'wartet.txt']);
  });

  test('ZWEI ZUGLEICH, OHNE BEKANNTE GROESSE: TROTZDEM NUR EINER', () async {
    final a = datei('a.txt').datei, b = datei('b.txt').datei;
    final aus = await Future.wait(
        [st.anhangSenden(an, a, name: 'a.txt'), st.anhangSenden(an, b, name: 'b.txt')]);
    expect(aus, unorderedEquals([AnhangAusgang.gesendet, AnhangAusgang.fehler]));
    expect(kern.gesendet, hasLength(1));
  });

  test('KONTAKT ENTFERNT: SEINE KARTEN GEHEN MIT, DIE ANDEREN BLEIBEN', () async {
    final andere = (await kern.getContacts()).firstWhere((k) => k.id != an).id;
    kern.wirft = const SocketException('weg');
    await st.versende(versand([datei('plan.txt')]));
    await st.hebeAuf(OffenerVersand(andere, [datei('fuer-andere.txt')]));
    await st.entferneKontakt(an);
    expect(st.offeneVersande.single.chatId, andere);
    expect(frei, 1, reason: 'die Karte war nicht mehr zu erreichen, die Datei blieb');
  });

  test('ENTFERNT ODER BLOCKIERT, WAEHREND ES HOCHLAEDT: ES BRICHT AB UND BLEIBT NICHT LIEGEN',
      () async {
    for (final weg in [st.entferneKontakt, st.blockiere]) {
      frei = 0;
      final wer = (await kern.getContacts())
          .firstWhere((k) => k.state == ContactState.active)
          .id;
      final lauf = st.versende(OffenerVersand(wer, [datei('gross.txt', 4096)],
          freigabe: () async => frei++));
      await bis(() => st.fortschritt[st.schwebendeKennung] != null);
      await weg(wer);
      expect((await lauf).gesendet, 0, reason: 'es ging noch an jemanden, den man entfernt hat');
      expect(st.offeneVersande, isEmpty);
      expect(frei, 1);
    }
  });

  test('CHAT LEEREN: WAS NOCH NICHT HINAUS IST, GEHT MIT, DIE ANDEREN BLEIBEN', () async {
    final andere = (await kern.getContacts()).firstWhere((k) => k.id != an).id;
    kern.wirft = const SocketException('weg');
    await st.versende(versand([datei('plan.txt')]));
    await st.hebeAuf(OffenerVersand(andere, [datei('fuer-andere.txt')]));
    await st.leereChat(an);
    expect(st.offeneVersande.single.chatId, andere,
        reason: 'die Karte stand nach "auch noch nicht gesendete" weiter da');
    expect(frei, 1);
    // Danach geht es weiter wie vorher.
    await st.versende(versand([datei('neu.txt')]));
    expect(st.offeneVersande, hasLength(2));
  });

  test('CHAT LEEREN: DIE MELDUNG ZUR DATEI GEHT MIT, DIE EINES ANDEREN CHATS BLEIBT', () async {
    final andere = (await kern.getContacts()).firstWhere((k) => k.id != an).id;
    kern.wirft = const SocketException('weg');
    await st.versende(versand([datei('plan.txt')]));
    expect(st.letzterFehler, 'anhangNetz');
    await st.leereChat(andere);
    expect(st.letzterFehler, 'anhangNetz');
    await st.leereChat(an);
    expect(st.letzterFehler, isNull,
        reason: '"nicht gesendet" stand ueber einem leeren Chat, zu einer Datei, die es nicht mehr gibt');
  });

  test('CHAT LEEREN MITTEN IN DREI FOTOS: KEINS GEHT MEHR, AUCH DIE UNTERSCHRIFT NICHT', () async {
    final lauf = st.versende(
        versand([foto('a.png'), foto('b.png'), foto('c.png')], text: 'Vom See'));
    await bis(() => st.fortschritt[st.schwebendeKennung] != null);
    await st.leereChat(an);
    final r = await lauf;
    expect(r, (gesendet: 0, unterschriftGesendet: false, offen: false));
    expect(kern.gesendet, hasLength(1), reason: 'die uebrigen Fotos liefen weiter');
    expect(st.offeneVersande, isEmpty);
    expect(frei, 1);
    expect(st.verlaufVon(an), isEmpty);
  });

  test('CHAT LEEREN, WAEHREND ES HOCHLAEDT: ES BRICHT AB UND KOMMT NICHT ZURUECK', () async {
    final lauf = st.versende(versand([datei('gross.txt', 4096)]));
    await bis(() => st.fortschritt[st.schwebendeKennung] != null);
    // Und eine zweite wartet dahinter.
    await st.versende(versand([datei('danach.txt')]));
    await st.leereChat(an);
    final r = await lauf;
    expect(r.gesendet, 0, reason: 'sie ging nach dem Leeren noch hinaus');
    expect(r.offen, isFalse);
    expect(st.offeneVersande, isEmpty);
    expect(frei, 2);
    expect(st.verlaufVon(an), isEmpty);
  });

  test('IST DER KONTAKT WIEDER DA, WIRD AUCH WIEDER AUFGEHOBEN', () async {
    final vorher = [...st.kontakte];
    await st.entferneKontakt(an);
    await st.hebeAuf(versand([datei('zu-spaet.txt')]));
    expect(st.offeneVersande, isEmpty);
    st.kontakte = vorher;
    await st.hebeAuf(versand([datei('neu.txt')]));
    expect(st.offeneVersande, hasLength(1));
  });

  test('FOTO-STAPEL REISST AB: DER REST UND DIE UNTERSCHRIFT WARTEN ZUSAMMEN',
      () async {
    kern
      ..wirft = const SocketException('weg')
      ..ab = 1;
    final r = await st.versende(
        versand([foto('a.png'), foto('b.png'), foto('c.png')], text: 'Vom See'));
    expect(r, (gesendet: 1, unterschriftGesendet: false, offen: true));
    final o = st.offeneVersande.single;
    expect([for (final d in o.dateien) d.name], ['b.png', 'c.png'],
        reason: 'das gesendete Foto ginge doppelt hinaus');
    expect(o.unterschrift, 'Vom See');
    expect(frei, 0);

    kern.wirft = null;
    final r2 = await st.versende(o);
    expect(r2, (gesendet: 2, unterschriftGesendet: true, offen: false));
    expect(st.verlaufVon(an).last.text, 'Vom See');
    expect(frei, 1);
  });

  test('KOMMT EINE AUFNAHME ERST NACH DEM SPERREN, WIRD SIE GELOESCHT', () async {
    // So laeuft es, wenn BitDM mit "sofort sperren" mitten in einer Aufnahme
    // verschwindet: gesperrt ist schon, wenn SprachKanal.kt die Datei liefert.
    // Was VOR dem Sperren da lag, prueft sperre_zustand_test.dart.
    final f = File('${tmp.path}/a.m4a')..writeAsBytesSync(List.filled(99, 1));
    st.hatIdentitaet = false;
    await st.hebeAuf(OffenerVersand.aufnahme(
        an, Aufnahme(f.path, const Duration(seconds: 3))));
    expect(st.offeneVersande, isEmpty);
    expect(f.existsSync(), isFalse, reason: 'unverschluesselter Ton blieb liegen');
  });

  test('GERAET VOLL IST KEIN NETZFEHLER', () async {
    // Windows meldet "voll" mit einer eigenen Nummer (ERROR_DISK_FULL).
    kern.wirft = FileSystemException('write', 'x',
        OSError('No space left on device', Platform.isWindows ? 112 : 28));
    final r = await st.versende(versand([datei('plan.txt')]));
    expect(st.letzterFehler, 'anhangKeinPlatz');
    expect(r.offen, isTrue, reason: 'wenn Platz ist, geht sie');
  });

  group('IM BROWSER', () {
    setUp(() => imBrowserFuerTests = true);
    tearDown(() => imBrowserFuerTests = null);

    test('KEIN PLATZ: die Meldung kommt, und die Datei bleibt da', () async {
      kern.wirft = const BrowserVoll();
      final r = await st.versende(versand([datei('plan.txt')]));
      expect(st.letzterFehler, 'anhangKeinPlatz');
      expect(r.offen, isTrue);
      expect(st.offeneVersande, hasLength(1));
    });

    test('KEIN PLATZ BEIM HOLEN', () async {
      kern.holenWirft = const BrowserVoll();
      await st.anhangHolen(an, 'x');
      expect(st.letzterFehler, 'anhangKeinPlatz');
    });

    // Das Betriebssystem fragt hier niemand: `Platform` wirft im Browser. Auf
    // dem Rechner laesst sich das nur daran sehen, dass seine Nummern nichts
    // mehr bedeuten.
    test('NICHT MEHR LESBAR: das steht da, und die uebrigen Fotos gehen', () async {
      kern.wirftBei = {
        'b.txt': FileSystemException('weg', '', OSError('', Platform.isWindows ? 112 : 28)),
      };
      final r = await st.versende(
          versand([datei('a.txt'), datei('b.txt'), datei('c.txt')]));
      expect(r.gesendet, 2);
      expect(st.letzterFehler, 'anhangTeils');
      expect(st.nichtGesendet.single.grund, 'anhangDatei');
    });
  });

  test('VERWERFEN GIBT DIE DATEI HER', () async {
    kern.wirft = const SocketException('weg');
    await st.versende(versand([datei('plan.txt')]));
    await st.verwirfVersand(st.offeneVersande.single);
    expect(st.offeneVersande, isEmpty);
    expect(frei, 1);
    expect(st.letzterFehler, isNull);
  });

  test('Freigeben wirft nie', () async {
    final v = OffenerVersand(an, [datei('x')],
        freigabe: () async => throw const FileSystemException('schon weg'));
    await expectLater(v.gibFrei(), completes);
  });
}
