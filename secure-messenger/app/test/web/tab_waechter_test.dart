// tab_waechter_test.dart — im Browser arbeitet BitDM nur in EINEM Tab
// (Nachttest vom 22.12.2026: zwei Tabs verloren Nachrichten).
//
// WAS FESTGENAGELT WIRD
//
//   * Der zweite Tab bekommt den Platz nicht und wartet.
//   * "Hier benutzen": der erste raeumt ZUERST ganz auf, gibt dann ab und laedt
//     sich genau einmal neu. Nie arbeiten zwei gleichzeitig.
//   * Ein eingefrorener Tab haelt den Platz nicht fest, ein langsamer bekommt
//     die Zeit, die er braucht.
//   * Schliesst der arbeitende Tab, springt nur ein sichtbarer ein.
//   * Ein Einladungslink kommt im arbeitenden Tab an.
//   * Der Rueckfall ohne Web Locks haelt dieselben Regeln.

import 'dart:async';
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/browser/tab_waechter.dart';
import 'package:bitdm/core/einladung_eingang.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/oberflaeche/tab_hinweis.dart';
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Was sich alle Tabs eines Browsers teilen.
class _Browser {
  _Platz? besitzer;
  final tabs = <_Funk>[];
}

class _Platz implements TabPlatz {
  _Platz(this.browser);
  final _Browser browser;

  @override
  void Function()? beiVerlust;

  @override
  Future<bool> nimm({bool mitGewalt = false}) async {
    final da = browser.besitzer;
    if (da == this) return true;
    if (da != null && !mitGewalt) return false;
    browser.besitzer = this;
    da?.beiVerlust?.call();
    return true;
  }

  @override
  void gibFrei() {
    if (browser.besitzer == this) browser.besitzer = null;
  }
}

class _Funk implements TabFunk {
  _Funk(this.browser) {
    browser.tabs.add(this);
  }
  final _Browser browser;
  void Function(Map<String, String>)? _hoert;

  /// Eingefroren: es kommt nichts mehr an.
  bool eingefroren = false;

  @override
  void sende(Map<String, String> nachricht) {
    for (final t in browser.tabs) {
      if (!identical(t, this) && !t.eingefroren) {
        scheduleMicrotask(() => t._hoert?.call(nachricht));
      }
    }
  }

  @override
  void horche(void Function(Map<String, String>) beiNachricht) =>
      _hoert = beiNachricht;
}

class _Tab {
  _Tab(_Browser browser) {
    platz = _Platz(browser);
    funk = _Funk(browser);
    waechter = TabWaechter(
      platz: platz,
      funk: funk,
      neuLaden: () => neuGeladen++,
      sichtbar: () => sichtbar,
      liesNurDort: () => nurDort,
      ebenAbgegeben: () => abgegeben,
    );
  }
  late final _Platz platz;
  late final _Funk funk;
  late final TabWaechter waechter;
  var neuGeladen = 0;
  var sichtbar = true;
  var nurDort = false;
  var abgegeben = false;
}

const _id = 'abcdefghijklmnopqrstuvwxyz0123456789';

void main() {
  late _Browser browser;
  late _Tab eins, zwei;
  // IM TEST, nicht in setUp: dort laeuft noch keine Testuhr, und worauf
  // jemand wartet (dran), kaeme nie an.
  void zweiTabs() {
    browser = _Browser();
    eins = _Tab(browser);
    zwei = _Tab(browser);
  }

  void schluss() {
    eins.waechter.dispose();
    zwei.waechter.dispose();
  }

  group('Nur ein Tab arbeitet', () {
    testWidgets('der zweite bekommt den Platz nicht und wartet', (tester) async {
      zweiTabs();
      expect(await eins.waechter.starte(), isTrue);
      expect(await zwei.waechter.starte(), isFalse);
      await tester.pump(const Duration(seconds: 30));
      expect(eins.waechter.arbeitet, isTrue);
      expect(zwei.waechter.arbeitet, isFalse);
      schluss();
    });

    testWidgets('"Hier benutzen": erst ganz aufgeraeumt, dann abgegeben, einmal neu geladen',
        (tester) async {
      zweiTabs();
      await eins.waechter.starte();
      await zwei.waechter.starte();
      var offen = true;
      eins.waechter.beiAbgabe = () async {
        // Laenger als die Frist fuer einen stummen Tab: er hat geantwortet.
        await Future<void>.delayed(const Duration(seconds: 6));
        offen = false;
      };
      unawaited(zwei.waechter.hierBenutzen());
      await tester.pump(const Duration(seconds: 5));
      expect(offen, isTrue);
      expect(zwei.waechter.arbeitet, isFalse,
          reason: 'die Datenbank des ersten ist noch offen');
      expect(zwei.waechter.uebernimmt, isTrue);
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(offen, isFalse);
      expect(zwei.waechter.arbeitet, isTrue);
      expect(zwei.waechter.uebernimmt, isFalse);
      expect(eins.waechter.arbeitet, isFalse);
      expect(eins.neuGeladen, 1);
      expect(zwei.neuGeladen, 0);
      schluss();
    });

    testWidgets('DIE NEU GELADENE SEITE nimmt dem anderen den Platz nicht wieder weg',
        (tester) async {
      zweiTabs();
      await eins.waechter.starte();
      await zwei.waechter.starte();
      // Der erste hat abgegeben und ist schon wieder da, bevor der zweite
      // nachgesehen hat.
      eins.waechter.beiAbgabe = () async {};
      unawaited(zwei.waechter.hierBenutzen());
      await tester.idle();
      expect(browser.besitzer, isNull, reason: 'abgegeben, und noch nicht genommen');
      final neu = _Tab(browser)..abgegeben = true;
      expect(await neu.waechter.starte(), isFalse);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(zwei.waechter.arbeitet, isTrue, reason: 'er stuende 15 Sekunden da');
      expect(neu.waechter.arbeitet, isFalse);

      // Ist der andere wieder weg, springt sie ein wie jeder andere Tab.
      zwei.platz.gibFrei();
      await tester.pump(const Duration(seconds: 2));
      expect(neu.waechter.arbeitet, isTrue);
      neu.waechter.dispose();
      schluss();
    });

    testWidgets('scheitert das Aufraeumen, wird trotzdem abgegeben', (tester) async {
      zweiTabs();
      await eins.waechter.starte();
      await zwei.waechter.starte();
      eins.waechter.beiAbgabe = () async => throw StateError('kaputt');
      unawaited(zwei.waechter.hierBenutzen());
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(zwei.waechter.arbeitet, isTrue);
      expect(eins.neuGeladen, 1);
      schluss();
    });

    testWidgets('ein eingefrorener Tab haelt den Platz nicht fest', (tester) async {
      zweiTabs();
      await eins.waechter.starte();
      await zwei.waechter.starte();
      eins.funk.eingefroren = true;
      var aufgeraeumt = false, verdraengt = false;
      eins.waechter.beiAbgabe = () async => aufgeraeumt = true;
      eins.waechter.beiVerdraengt = () => verdraengt = true;
      unawaited(zwei.waechter.hierBenutzen());
      await tester.pump(const Duration(seconds: 1));
      expect(zwei.waechter.arbeitet, isFalse);
      for (var i = 0; i < 25; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(zwei.waechter.arbeitet, isTrue);
      expect(eins.waechter.arbeitet, isFalse);
      expect(eins.neuGeladen, 1);
      expect(verdraengt, isTrue);
      expect(aufgeraeumt, isFalse,
          reason: 'die Datenbank gehoert schon dem anderen, nichts mehr schreiben');
      schluss();
    });

    // Was er danach noch schriebe, landete in der Datenbank, die der andere
    // schon offen hat.
    testWidgets('wer beim Aufraeumen haengt, wird verdraengt und hoert sofort auf',
        (tester) async {
      zweiTabs();
      await eins.waechter.starte();
      await zwei.waechter.starte();
      final haengt = Completer<void>();
      eins.waechter.beiAbgabe = () => haengt.future;
      unawaited(zwei.waechter.hierBenutzen());
      for (var i = 0; i < 70; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(zwei.waechter.arbeitet, isFalse, reason: 'er hat geantwortet');
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(zwei.waechter.arbeitet, isTrue);
      expect(eins.waechter.arbeitet, isFalse);
      expect(eins.neuGeladen, 1);
      haengt.complete();
      await tester.pump();
      expect(eins.neuGeladen, 1, reason: 'nicht noch einmal');
      expect(browser.besitzer, same(zwei.platz));
      schluss();
    });

    testWidgets('schliesst der arbeitende, springt nur ein sichtbarer ein',
        (tester) async {
      zweiTabs();
      await eins.waechter.starte();
      await zwei.waechter.starte();
      var dran = false;
      unawaited(zwei.waechter.dran.then((_) => dran = true));
      zwei.sichtbar = false;
      eins.platz.gibFrei();
      await tester.pump(const Duration(seconds: 10));
      expect(zwei.waechter.arbeitet, isFalse);
      zwei.sichtbar = true;
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(zwei.waechter.arbeitet, isTrue);
      expect(dran, isTrue);
      schluss();
    });
  });

  group('Einladungslink im zweiten Tab', () {
    testWidgets('kommt im arbeitenden Tab an und bleibt im wartenden liegen',
        (tester) async {
      zweiTabs();
      final dort = Einladungseingang();
      final hier = Einladungseingang()..nimmId(_id);
      await warteAufTab(eins.waechter, dort, zeige: (_) => fail('arbeitet ja'));
      Widget? gezeigt;
      var dran = false;
      unawaited(warteAufTab(zwei.waechter, hier, zeige: (w) => gezeigt = w)
          .then((_) => dran = true));
      await tester.pump();
      await tester.pump();
      expect(gezeigt, isA<TabHinweisApp>());
      expect(dort.wartend, _id);
      expect(zwei.waechter.einladungAngekommen, isTrue);
      expect(hier.wartend, _id, reason: 'fuer "Hier benutzen"');
      expect(dran, isFalse);

      // Ein weiterer Link im wartenden Tab geht genauso hinueber.
      hier.nimmId('zyxwvutsrqponmlkjihgfedcba9876543210');
      await tester.pump();
      expect(dort.wartend, 'zyxwvutsrqponmlkjihgfedcba9876543210');

      unawaited(zwei.waechter.hierBenutzen());
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(dran, isTrue);
      expect(hier.wartend, 'zyxwvutsrqponmlkjihgfedcba9876543210');
      schluss();
    });
  });

  group('Rueckfall ohne Web Locks', () {
    late Map<String, String> speicher;
    late int uhr;
    HerzschlagPlatz platz(String ich) => HerzschlagPlatz(
          ich: ich,
          lies: () => speicher['p'],
          schreibe: (w) => speicher['p'] = w,
          loesche: () => speicher.remove('p'),
          jetzt: () => uhr,
        );
    Future<bool> nimm(WidgetTester tester, HerzschlagPlatz p,
        {bool mitGewalt = false}) async {
      bool? da;
      unawaited(p.nimm(mitGewalt: mitGewalt).then((w) => da = w));
      await tester.pump(const Duration(milliseconds: 300));
      return da!;
    }

    setUp(() {
      speicher = {};
      uhr = 1000000;
    });

    testWidgets('besetzt, solange das Herz schlaegt, auch verdeckt eine Minute lang',
        (tester) async {
      final a = platz('a'), b = platz('b');
      expect(await nimm(tester, a), isTrue);
      expect(await nimm(tester, b), isFalse);
      uhr += 60000;
      expect(await nimm(tester, b), isFalse);
      a.gibFrei();
      expect(speicher, isEmpty);
      expect(await nimm(tester, b), isTrue);
      b.gibFrei();
    });

    testWidgets('nach einem Absturz wird der Platz wieder frei', (tester) async {
      speicher['p'] = 'tot $uhr';
      final b = platz('b');
      expect(await nimm(tester, b), isFalse);
      uhr += 76000;
      expect(await nimm(tester, b), isTrue);
      b.gibFrei();
    });

    testWidgets('zwei Tabs im selben Augenblick: nur einer gewinnt', (tester) async {
      final a = platz('a'), b = platz('b');
      final beide = <bool>[];
      unawaited(a.nimm().then(beide.add));
      // b hat "frei" gesehen, bevor a sich eintrug.
      speicher.clear();
      unawaited(b.nimm().then(beide.add));
      await tester.pump(const Duration(milliseconds: 300));
      expect(beide.where((x) => x), hasLength(1));
      a.gibFrei();
      b.gibFrei();
    });

    testWidgets('mit Gewalt genommen: der andere erfaehrt es', (tester) async {
      final a = platz('a'), b = platz('b');
      var verloren = 0;
      a.beiVerlust = () => verloren++;
      await nimm(tester, a);
      expect(await nimm(tester, b, mitGewalt: true), isTrue);
      await tester.pump(const Duration(seconds: 2));
      expect(verloren, 1);
      a.gibFrei();
      expect(speicher['p'], startsWith('b '), reason: 'a raeumt b nicht weg');
      b.gibFrei();
    });

    testWidgets('gesperrter Speicher haelt BitDM nicht vom Starten ab',
        (tester) async {
      final p = HerzschlagPlatz(
        ich: 'a',
        lies: () => throw StateError('SecurityError'),
        schreibe: (_) => throw StateError('SecurityError'),
        loesche: () => throw StateError('SecurityError'),
        jetzt: () => 0,
      );
      expect(await nimm(tester, p), isTrue);
    });

    testWidgets('voller Speicher haelt BitDM nicht vom Starten ab', (tester) async {
      final p = HerzschlagPlatz(
        ich: 'a',
        lies: () => null,
        schreibe: (_) => throw StateError('QuotaExceededError'),
        loesche: () {},
        jetzt: () => 0,
      );
      expect(await nimm(tester, p), isTrue);
    });

    testWidgets('ein unleserlicher Eintrag sperrt niemanden aus', (tester) async {
      speicher['p'] = 'kaputt';
      final a = platz('a');
      expect(await nimm(tester, a), isTrue);
      a.gibFrei();
    });
  });

  // Der Draht selbst laeuft nur im Browser, dieser Fehler faellt hier sonst
  // nie auf: am 22.12.2026 startete BitDM ohne Web Locks deshalb gar nicht.
  test('im Browser-Zweig steht keine Verschiebung um 32 Bit', () {
    final s = File('lib/core/browser/tab_draht_web.dart').readAsStringSync();
    final code = s.split('\n').where((z) => !z.trimLeft().startsWith('//'));
    expect(code.where((z) => z.contains(RegExp(r'<<\s*(3[2-9]|[4-9]\d)'))), isEmpty);
  });

  // Auch das laeuft nur im Browser: flush() kehrt sofort zurueck, wenn gerade
  // schon geschrieben wird, und dann fehlen im anderen Tab die letzten
  // Nachrichten (gemessen am 22.12.2026, siehe sqlite_zugang_web.dart).
  test('vor der Abgabe wird das Dateisystem zugemacht, nicht nur angestossen', () {
    final s = File('lib/core/store/sqlite_zugang_web.dart').readAsStringSync();
    final zeile = s
        .split('\n')
        .singleWhere((z) => z.startsWith('Future<void> datenbankFestschreiben('));
    expect(zeile, contains('_dateisystem?.close()'));
  });

  group('AppState vor der Abgabe', () {
    // Ohne Antwort dieses Kanals (Screenshot-Schutz) bliebe der Start stehen.
    setUp(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => null));
    testWidgets('macht den Kern auch OHNE App-Passwort zu und verbindet nicht neu',
        (tester) async {
      final kern = FakeMessengerCore()..simulateExistingIdentity = true;
      final st = AppState(kern)..verbindungImHintergrund = true;
      unawaited(st.boot());
      await tester.pump(const Duration(seconds: 3));
      expect(kern.connectionState, ConnectionState.online);
      expect(st.faktoren, isEmpty);

      await st.gibAb();
      await tester.pump(const Duration(minutes: 2));
      expect(kern.connectionState, ConnectionState.disconnected);
      expect(kern.isInitialized, isFalse);
    });
  });
}
