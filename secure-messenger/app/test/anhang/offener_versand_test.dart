// offener_versand_test.dart — was nicht hinausging, bleibt da und laesst sich
// noch einmal senden (AppState.versende, offeneVersande; Nachtlauf vom
// 22.12.2026).
//
// Vorher verschwand es: der Versand scheiterte oder wurde abgebrochen, und
// der Nutzer waehlte Datei, Fotos und Bildunterschrift von vorne. Lief schon
// ein anderer Versand, ging gar nichts.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/anhang/offener_versand.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/sprache.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class WackelKern extends FakeMessengerCore {
  final gesendet = <String>[];
  Object? wirft;
  int ab = 0;

  @override
  Future<Message> sendeAnhang(String contactId, File datei,
      {String? name,
      int? groesse,
      bool einmal = false,
      bool weitergeleitet = false}) async {
    await datei.readAsBytes();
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
    kern.wirft = const FileSystemException(
        'write', 'x', OSError('No space left on device', 28));
    final r = await st.versende(versand([datei('plan.txt')]));
    expect(st.letzterFehler, 'anhangKeinPlatz');
    expect(r.offen, isTrue, reason: 'wenn Platz ist, geht sie');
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
