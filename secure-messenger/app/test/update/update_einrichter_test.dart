// update_einrichter_test.dart — was die Einrichter aus den Antworten des Systems machen, und in
// welcher Reihenfolge. Das System selbst ist hier eine Attrappe am Kanal "bitdm/update".

import 'dart:io';

import 'package:bitdm/core/update/update_art.dart';
import 'package:bitdm/core/update/update_einrichter.dart';
import 'package:bitdm/core/update/update_linux.dart';
import 'package:bitdm/core/update/update_liste.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final rufe = <MethodCall>[];
  Object? antwort;
  final schritte = <String>[];

  setUp(() {
    rufe.clear();
    schritte.clear();
    antwort = null;
    bote.setMockMethodCallHandler(UpdateEinrichter.kanal, (r) async {
      rufe.add(r);
      if (antwort is Exception) throw antwort as Exception;
      return antwort;
    });
  });
  tearDown(() => bote.setMockMethodCallHandler(UpdateEinrichter.kanal, null));

  UpdateAuftrag auftrag() => UpdateAuftrag(
      paket: File('/ort/paket'),
      soll: UpdateDatei(name: 'paket', groesse: 7, sha256: 'a' * 64),
      fassung: '3.0.1',
      schliesse: () async => schritte.add('zu'),
      beende: () async => schritte.add('ende'));

  Matcher scheitert({bool falscheDatei = false}) => throwsA(isA<EinrichtenGescheitert>()
      .having((e) => e.falscheDatei, 'falscheDatei', falscheDatei));

  test('Windows und Mac: ERST LAEUFT ES DORT, DANN GEHT BitDM ZU, nie umgekehrt', () async {
    for (final (e, was, gut) in [
      (WindowsEinrichter(), 'starteSetup', 'laeuft'),
      (MacEinrichter(), 'oeffnePaket', 'offen'),
    ]) {
      schritte.clear();
      antwort = gut;
      await e.richteEin(auftrag());
      expect(schritte, ['zu', 'ende'], reason: was);
      expect(rufe.last.method, was);
      expect(rufe.last.arguments, {'pfad': '/ort/paket', 'groesse': 7, 'sha256': 'a' * 64});

      schritte.clear();
      antwort = 'falscheDatei';
      await expectLater(e.richteEin(auftrag()), scheitert(falscheDatei: true));
      for (final a in ['gleich zu Ende', '', null, PlatformException(code: 'x'), MissingPluginException()]) {
        antwort = a;
        await expectLater(e.richteEin(auftrag()), scheitert(), reason: '$a');
      }
      expect(schritte, isEmpty, reason: 'BitDM laeuft weiter wie vorher');
    }
  });

  test('Mac: GEHT DAS PAKET NICHT AUF, fragt BitDM, wohin damit, und bleibt offen', () async {
    const dateien = MethodChannel('bitdm/dateien');
    Object? wo = {'name': '/woanders/paket'};
    final gefragt = <Object?>[];
    bote.setMockMethodCallHandler(dateien, (r) async {
      gefragt.add(r.arguments);
      if (wo is Exception) throw wo as Exception;
      return wo;
    });
    addTearDown(() => bote.setMockMethodCallHandler(dateien, null));
    antwort = 'gehtNichtAuf';
    await MacEinrichter().richteEin(auftrag());
    expect(gefragt, [
      {'pfad': '/ort/paket', 'name': 'paket'}
    ]);
    wo = null;
    await expectLater(MacEinrichter().richteEin(auftrag()), throwsA(isA<EinrichtenAbgelehnt>()));
    wo = PlatformException(code: 'speichern');
    await expectLater(MacEinrichter().richteEin(auftrag()), scheitert());
    expect(schritte, isEmpty);
  });

  test('Android: BitDM schliesst nie selbst, und ein Nein ist kein Fehler', () async {
    final e = AndroidEinrichter();
    antwort = 'uebergeben';
    await e.richteEin(auftrag());
    antwort = 'abgelehnt';
    await expectLater(e.richteEin(auftrag()), throwsA(isA<EinrichtenAbgelehnt>()));
    antwort = 'falscheDatei';
    await expectLater(e.richteEin(auftrag()), scheitert(falscheDatei: true));
    antwort = 'IOException';
    await expectLater(e.richteEin(auftrag()), scheitert());
    expect(schritte, isEmpty);

    // Nimmt Android sie spaeter doch nicht, sagt es das.
    var gemeldet = 0;
    e.beiFehlschlag = () => gemeldet++;
    await bote.handlePlatformMessage('bitdm/update',
        const StandardMethodCodec().encodeMethodCall(const MethodCall('gescheitert')), (_) {});
    expect(gemeldet, 1);
  });

  test('WO SICH NICHTS SAGEN LAESST, bleibt es beim Hinweis', () async {
    for (final a in [null, false, PlatformException(code: 'x'), MissingPluginException()]) {
      antwort = a;
      expect(await AndroidEinrichter().art(), UpdateArt.hinweis, reason: '$a');
      expect(await WindowsEinrichter().art(), UpdateArt.hinweis, reason: '$a');
      if (a is! bool) expect(await LinuxEinrichter().art(), UpdateArt.hinweis, reason: '$a');
    }
    antwort = true;
    expect(await AndroidEinrichter().art(), UpdateArt.androidPaket);
  });

  test('iPhone und unbekannte Systeme haben keinen Einrichter', () {
    try {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      expect(UpdateEinrichter.hier(), isNull);
      debugDefaultTargetPlatformOverride = TargetPlatform.fuchsia;
      expect(UpdateEinrichter.hier(), isNull);
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      expect(UpdateEinrichter.hier(), isA<LinuxEinrichter>());
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
