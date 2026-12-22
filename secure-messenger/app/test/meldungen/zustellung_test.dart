// zustellung_test.dart — nichts geht verloren, auch wenn niemand BitDM oeffnet.
//
// Zwei Luecken vom 22.12.2026: mit einem Passwort blieb BitDM nach einem
// Neustart des Handys stumm, ohne es zu sagen; und "Spaeter senden" schickte
// nur, wenn die App zufaellig offen war.
//
// HIER DIE DART-SEITE: was Android gesagt bekommt und was beim Wecken
// geschieht. Was Android daraus macht, prueft EmpfangsPlanTest.kt.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/empfang.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/data.dart';
import 'package:flutter_test/flutter_test.dart';

import 'hilfen.dart';

void main() {
  late Aufbau a;

  setUp(() async => a = await Aufbau.neu());
  tearDown(() => a.raeumeAuf());

  group('Nach einem Neustart des Handys', () {
    test('ohne Sperre braucht es keinen Hinweis: es wird empfangen', () async {
      await a.st.boot();
      expect(a.wecker.plan.hinweis, isEmpty);
      expect(a.wecker.plan.kaltstart, isTrue);
    });

    for (final frist in [0, 300, -1]) {
      test('mit Sperre (Frist $frist) hat Android den Satz dafuer', () async {
        await a.st.boot();
        await a.st.fuegeBiometrieHinzu();
        await a.st.setzeSperrfrist(frist);
        expect(a.wecker.plan.hinweis, a.st.meldetexte.gesperrtSeitNeustart);
        // Auch gesperrt bleibt er stehen — genau dann wird er gebraucht.
        a.neuerProzess();
        a.kern.verschlossen = true;
        await a.st.boot();
        expect(a.st.gesperrt, isTrue);
        expect(a.wecker.plan.hinweis, a.st.meldetexte.gesperrtSeitNeustart);
      });
    }

    test('Empfang aus: dann auch kein Hinweis', () async {
      await a.st.boot();
      await a.st.fuegeBiometrieHinzu();
      await a.st.setzeEmpfangsTakt(EmpfangsTakt.aus);
      expect(a.wecker.plan.hinweis, isEmpty);
    });

    test('der Hinweis von Android geht beim Zurueckkommen weg', () async {
      // Er traegt die Kennung 4, und Dart hat ihn nicht selbst gezeigt.
      await a.st.boot();
      a.st.vordergrund(false);
      await ruhig();
      a.meldungen.weg.clear();
      a.st.vordergrund(true);
      await ruhig();
      expect(a.meldungen.weg, contains(4));
    });

    test('die Saetze sind neutral und stehen in beiden Sprachen', () {
      expect(textFuer('de', 'n_zustellung.oeffnen'),
          'BitDM einmal öffnen, damit Nachrichten ankommen');
      for (final k in ['n_zustellung.oeffnen', 'n_zustellung.geplantWartet']) {
        expect(textFuer('en', k), isNot(textFuer('de', k)));
      }
    });
  });

  group('Spaeter senden', () {
    test('Android erfaehrt den Zeitpunkt, auch bei ausgeschaltetem Empfang', () async {
      final um = DateTime.now().add(const Duration(hours: 2));
      a.st.geplantQuelle = () => um;
      await a.st.boot();
      await a.st.setzeEmpfangsTakt(EmpfangsTakt.aus);
      final p = a.wecker.plan;
      expect(p.minuten, 0);
      expect(p.geplantUm, um.millisecondsSinceEpoch);
      expect(p.offenNeu, isTrue, reason: 'ohne Sperre geht es auch aus einem neuen Prozess');
      expect(p.offenJetzt, isTrue);
    });

    test('ohne Geplantes steht 0 da, der Wecker faellt weg', () async {
      await a.st.boot();
      expect(a.wecker.plan.geplantUm, 0);
    });

    test('gesperrt bleibt stehen, was Android weiss', () async {
      final um = DateTime.now().add(const Duration(hours: 2));
      a.st.geplantQuelle = () => um;
      await a.st.boot();
      await a.st.fuegeBiometrieHinzu();
      await a.st.setzeSperrfrist(300);
      expect(a.wecker.plan.offenJetzt, isTrue);
      expect(a.wecker.plan.offenNeu, isFalse);
      expect(a.wecker.plan.geplantHinweis, a.st.meldetexte.geplantWartet);
      await a.st.sperreWieder();
      expect(a.st.gesperrt, isTrue);
      expect(a.wecker.plan.geplantUm, isNull, reason: '0 loeschte den Wecker');
      expect(a.wecker.plan.offenJetzt, isFalse);
    });

    test('zur Zeit wird verbunden, auch wenn der Empfang aus ist', () async {
      // MUTATION: `&& !_geplanteFaellig` in _blick() streichen.
      await a.st.boot();
      await a.st.setzeEmpfangsTakt(EmpfangsTakt.aus);
      await ruhig(500);
      a.st.vordergrund(false);
      await a.kern.disconnect();
      await ruhig();
      a.kern.verbunden = a.kern.getrennt = 0;
      a.st.geplantQuelle = () => DateTime.now().add(const Duration(hours: 1));
      await a.st.blick();
      expect(a.kern.verbunden, 0, reason: 'noch nicht dran');
      a.st.geplantQuelle = () => DateTime.now().subtract(const Duration(seconds: 1));
      await a.st.blick();
      expect(a.kern.verbunden, 1);
      expect(a.st.verbindung, ConnectionState.disconnected, reason: 'und danach wieder getrennt');
    });
  });
}
