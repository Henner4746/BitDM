// passwortmanager_test.dart — die Knoepfe "Im Passwortmanager speichern" und "Aus dem
// Passwortmanager holen" (home/passwortmanager.dart). Der Passwortmanager ist eine
// Attrappe, die Woerter sind der BIP39-Testvektor "abandon … about".
import 'dart:async';
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/passwortmanager.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/texte/hilfe.dart';
import 'package:bitdm/texte/passwortmanager.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';
import '../support/passwortmanager_attrappe.dart';

final _woerter = [...List.filled(11, 'abandon'), 'about'].join(' ');

/// Verlangt auf Wunsch einen Ausweis, den es nicht gibt.
class _Zustand extends AppState {
  _Zustand(super.core);
  bool streng = false;
  @override
  bool get brauchtFrischeAnmeldung => streng;
}

void main() {
  late FakeMessengerCore kern;
  late _Zustand st;
  late AttrappenManager pm;

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    Passwortmanager.dieser = pm = AttrappenManager();
    kern = FakeMessengerCore();
    st = _Zustand(kern);
  });

  tearDown(() {
    Passwortmanager.dieser = const KeinPasswortmanager();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  Future<void> warte(WidgetTester tester, [int ms = 400]) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(Duration(milliseconds: ms ~/ 2));
    }
  }

  Finder k(String s) => find.byKey(ValueKey(s));

  Future<void> tippe(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pump();
    await tester.tap(f);
    await warte(tester);
  }

  Future<void> starte(WidgetTester tester) async {
    await tester.runAsync(() async => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
  }

  Future<void> bisZuDenWoertern(WidgetTester tester) async {
    await starte(tester);
    await tester.tap(find.text('GET STARTED'));
    await warte(tester, 600);
    expect(find.text('YOUR TWELVE WORDS'), findsOneWidget);
  }

  Future<void> bisZumHolen(WidgetTester tester) async {
    await starte(tester);
    await tippe(tester, find.text('I ALREADY USE BITDM'));
    expect(k('phrasen-feld'), findsOneWidget);
  }

  String feld(WidgetTester tester) => tester
      .widget<TextField>(find.descendant(of: k('phrasen-feld'), matching: find.byType(TextField)))
      .controller!
      .text;

  testWidgets('SPEICHERN ERST NACH DER WARNUNG, und die Kontrolle bleibt', (tester) async {
    await bisZuDenWoertern(tester);
    await tippe(tester, k('pm-speichern'));
    expect(k('pm-warnung'), findsOneWidget);
    expect(find.textContaining('whole identity'), findsOneWidget);
    expect(pm.gespeichert, isEmpty, reason: 'uebergeben, bevor jemand zugestimmt hat');

    await tippe(tester, find.descendant(of: k('pm-warnung'), matching: find.text('Cancel')));
    expect(pm.gespeichert, isEmpty);

    await tippe(tester, k('pm-speichern'));
    await tippe(tester, k('pm-trotzdem'));
    final (name, woerter, formular) = pm.gespeichert.single;
    expect(name, Passwortmanager.eintragsName(st.meineAdresse));
    expect(name, isNot(contains(st.meineAdresse)));
    expect(woerter, _woerter);
    expect(formular, isFalse);
    expect(find.textContaining('Saved to your password manager'), findsOneWidget);

    // GESPEICHERT HEISST GESICHERT: weiter mit einem Tipp, und keine Karte.
    // Die Woerter bleiben so lange stehen, fuer das Papier.
    expect(st.einstellungen.woerterPruefen, isFalse);
    expect(find.text('about'), findsOneWidget);
    expect(k('woerter-spaeter'), findsNothing);
    await tester.pump(const Duration(seconds: 9));
    await tippe(tester, k('woerter-weiter'));
    expect(k('schritt-3'), findsOneWidget);
    expect(Passwortmanager.dieser, same(pm), reason: 'der Horcher blieb eingehaengt');
  });

  testWidgets('NICHTS GESPEICHERT: es bleibt bei "aufgeschrieben" und "Spaeter"', (tester) async {
    pm.antwort = PmStand.nichtsDa;
    await bisZuDenWoertern(tester);
    await tippe(tester, k('pm-speichern'));
    await tippe(tester, k('pm-trotzdem'));
    expect(pm.gespeichert, hasLength(1));
    expect(st.einstellungen.woerterPruefen, isTrue);
    expect(k('woerter-weiter'), findsNothing);
    expect(k('woerter-aufgeschrieben'), findsOneWidget);
    expect(k('woerter-spaeter'), findsOneWidget);
    await tester.pump(const Duration(seconds: 9));
  });

  testWidgets('GELOESCHT, WAEHREND ER OFFEN IST: nichts davon kommt in die neue Einrichtung',
      (tester) async {
    await bisZuDenWoertern(tester);
    final fertig = Completer<void>();
    pm.unterwegs = () => fertig.future;
    await tippe(tester, k('pm-speichern'));
    await tippe(tester, k('pm-trotzdem'));
    await tester.runAsync(() => st.allesLoeschen());
    await warte(tester);
    expect(k('schritt-1'), findsOneWidget);
    fertig.complete();
    await warte(tester);
    await tester.pump(const Duration(seconds: 9));
    await tippe(tester, find.text('GET STARTED'));
    expect(k('woerter-spaeter'), findsOneWidget, reason: 'als waere schon gespeichert');
    expect(st.einstellungen.woerterPruefen, isTrue);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('WAS DER BROWSER NICHT SAGT, behauptet BitDM nicht', (tester) async {
    pm
      ..weg = PmWeg.browser
      ..antwort = PmStand.browserFragt;
    await bisZuDenWoertern(tester);
    await tippe(tester, find.text('OTHER PASSWORD MANAGER'));
    await tippe(tester, k('pm-trotzdem'));
    expect(pm.gespeichert.single.$3, isTrue);
    expect(find.textContaining('may now ask'), findsOneWidget);
    expect(find.textContaining('Saved to'), findsNothing);
    // Gesichert ist es erst, wenn der Mensch es sagt.
    expect(st.einstellungen.woerterPruefen, isTrue);
    // GLEICH, solange die Meldung noch steht: sie darf nicht auf dem Knopf liegen.
    await tippe(tester, find.text('THEY ARE SAVED, CONTINUE'));
    expect(st.einstellungen.woerterPruefen, isFalse);
    expect(k('schritt-3'), findsOneWidget);
    await tester.pump(const Duration(seconds: 9));
  });

  testWidgets('BEI EINEM UNBEKANNTEN FEHLER behauptet BitDM nicht, dass nichts gespeichert wurde',
      (tester) async {
    pm.antwort = PmStand.fehler;
    await bisZuDenWoertern(tester);
    await tippe(tester, k('pm-speichern'));
    await tippe(tester, k('pm-trotzdem'));
    expect(find.textContaining('Nothing was saved'), findsNothing);
    expect(find.textContaining('Saved to'), findsNothing);
    expect(find.textContaining('does not know whether'), findsOneWidget);
    await tester.pump(const Duration(seconds: 9));

    // Wer abbricht, weiss es dagegen.
    pm.antwort = PmStand.abgebrochen;
    await tippe(tester, k('pm-speichern'));
    await tippe(tester, k('pm-trotzdem'));
    expect(find.textContaining('Nothing was saved'), findsOneWidget);
    await tester.pump(const Duration(seconds: 9));
  });

  testWidgets('OHNE AUSWEIS GEHT NICHTS HINAUS, auch wenn die Woerter schon dastehen',
      (tester) async {
    await bisZuDenWoertern(tester);
    st.streng = true;
    await tippe(tester, k('pm-speichern'));
    await tippe(tester, k('pm-trotzdem'));
    expect(pm.gespeichert, isEmpty);
    await tester.pump(const Duration(seconds: 9));
  });

  Future<void> oeffneDialog(WidgetTester tester) async {
    kern.simulateExistingIdentity = true;
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await starte(tester);
    await tester.tap(find.text('SETTINGS'));
    await warte(tester);
    await oeffneGruppe(tester, 'konto');
    await tippe(tester, k('woerter-zeigen'));
    expect(k('woerter-dialog'), findsOneWidget);
  }

  testWidgets('IN DEN EINSTELLUNGEN STEHEN DIE WOERTER NICHT MEHR DA, wenn der '
      'Passwortmanager dran ist', (tester) async {
    await oeffneDialog(tester);
    // "Nirgends eintippen" widerspraeche dem Knopf darunter.
    expect(find.textContaining('do not type them anywhere'), findsNothing);
    final fertig = Completer<void>();
    pm.unterwegs = () => fertig.future;
    await tippe(tester, k('pm-speichern'));
    await tippe(tester, k('pm-trotzdem'));
    expect(pm.gespeichert, hasLength(1));
    expect(k('woerter-dialog'), findsNothing);
    expect(find.text('about'), findsNothing);
    expect(find.textContaining('Saved to'), findsNothing, reason: 'noch hat niemand geantwortet');
    fertig.complete();
    await warte(tester);
    expect(find.textContaining('Saved to'), findsOneWidget);
    await tester.pump(const Duration(seconds: 9));
  });

  testWidgets('BEIM WEGLEGEN GEHT AUCH DIE WARNUNG ZU, und nichts wird gespeichert',
      (tester) async {
    await oeffneDialog(tester);
    await tippe(tester, k('pm-speichern'));
    expect(k('pm-warnung'), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await warte(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await warte(tester);
    expect(k('pm-warnung'), findsNothing);
    expect(k('woerter-dialog'), findsNothing);
    expect(pm.gespeichert, isEmpty);
  });

  for (final (wann, name) in [('sperren', 'GESPERRT'), ('loeschen', 'GELOESCHT')]) {
    testWidgets('"MEHR DAZU" IM WARNFENSTER, und $name: auch die Hilfe geht zu', (tester) async {
      await bisZuDenWoertern(tester);
      await tippe(tester, k('pm-speichern'));
      await tippe(tester, k('mehr-dazu-passwortmanager'));
      expect(k('hilfe-fenster'), findsOneWidget);
      expect(k('hilfe-passwortmanager-antwort'), findsOneWidget);
      // Die Warnung liegt noch darunter: Schliessen fuehrt zu ihr zurueck.
      await tippe(tester, find.descendant(of: k('hilfe-fenster'), matching: find.text('Close')));
      expect(k('hilfe-fenster'), findsNothing);
      expect(k('pm-warnung'), findsOneWidget);

      await tippe(tester, k('mehr-dazu-passwortmanager'));
      if (wann == 'sperren') {
        st.gesperrt = true;
        // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
        st.notifyListeners();
      } else {
        await tester.runAsync(() => st.allesLoeschen(still: true));
      }
      await warte(tester);
      expect(k('hilfe-fenster'), findsNothing);
      expect(k('pm-warnung'), findsNothing);
      expect(find.textContaining('password manager'), findsNothing);
      expect(pm.gespeichert, isEmpty);
      await tester.pump(const Duration(seconds: 2));
    });
  }

  testWidgets('HOLEN TRAEGT NUR EIN: wiederhergestellt wird erst mit dem Knopf dafuer',
      (tester) async {
    await bisZumHolen(tester);
    expect(pm.geholt, 0, reason: 'gefragt, bevor jemand getippt hat');
    pm.eintrag = (stand: PmStand.geholt, text: _woerter);
    await tippe(tester, k('pm-holen'));
    expect(feld(tester), _woerter);
    expect(k('pm-geholt'), findsOneWidget);
    expect(find.textContaining('not your wallet'), findsOneWidget);
    expect(st.hatIdentitaet, isFalse);

    // Von Hand geaendert: dann stimmt der Satz nicht mehr.
    await tester.enterText(
        find.descendant(of: k('phrasen-feld'), matching: find.byType(TextField)), '$_woerter ');
    await tester.pump();
    expect(k('pm-geholt'), findsNothing);
  });

  testWidgets('EIN FALSCHER EINTRAG AENDERT NICHTS und wird nicht angezeigt', (tester) async {
    await bisZumHolen(tester);
    await tester.enterText(
        find.descendant(of: k('phrasen-feld'), matching: find.byType(TextField)), 'zoo zoo');
    await warte(tester);
    pm.eintrag = (stand: PmStand.geholt, text: 'mein anderes passwort');
    await tippe(tester, k('pm-holen'));
    expect(feld(tester), 'zoo zoo');
    expect(find.textContaining('does not contain 12 valid words'), findsOneWidget);
    expect(find.textContaining('anderes'), findsNothing);

    pm.eintrag = (stand: PmStand.nichtsDa, text: null);
    await tippe(tester, k('pm-holen'));
    expect(find.textContaining('No entry was found'), findsOneWidget);

    // Warum es nicht ging, weiss BitDM nicht, und sagt es auch nicht.
    pm.eintrag = (stand: PmStand.fehler, text: null);
    await tippe(tester, k('pm-holen'));
    expect(find.textContaining('That did not work. Nothing was filled in'), findsOneWidget);
    expect(find.textContaining('did not answer'), findsNothing);
  });

  testWidgets('INZWISCHEN WEGGEGANGEN: das Geholte verfaellt', (tester) async {
    await bisZumHolen(tester);
    final fertig = Completer<void>();
    pm
      ..eintrag = (stand: PmStand.geholt, text: _woerter)
      ..unterwegs = () => fertig.future;
    await tippe(tester, k('pm-holen'));
    await tester.binding.handlePopRoute();
    await warte(tester);
    expect(k('phrasen-feld'), findsNothing);
    fertig.complete();
    await warte(tester);
    await tippe(tester, find.text('I ALREADY USE BITDM'));
    expect(feld(tester), isEmpty);
  });

  testWidgets('WEGGEGANGEN UND WIEDER DA: was von vorhin kommt, zaehlt nicht mehr', (tester) async {
    await bisZumHolen(tester);
    final fertig = Completer<void>();
    pm
      ..eintrag = (stand: PmStand.geholt, text: _woerter)
      ..unterwegs = () => fertig.future;
    await tippe(tester, k('pm-holen'));
    await tester.binding.handlePopRoute();
    await warte(tester);
    await tippe(tester, find.text('I ALREADY USE BITDM'));
    fertig.complete();
    await warte(tester);
    expect(feld(tester), isEmpty);
    expect(k('pm-geholt'), findsNothing);
  });

  testWidgets('GEHOLTE WOERTER BLEIBEN NICHT LIEGEN, wenn man wieder weggeht', (tester) async {
    await bisZumHolen(tester);
    pm.eintrag = (stand: PmStand.geholt, text: _woerter);
    await tippe(tester, k('pm-holen'));
    expect(feld(tester), _woerter);
    await tester.binding.handlePopRoute();
    await warte(tester);
    await tippe(tester, find.text('I ALREADY USE BITDM'));
    expect(feld(tester), isEmpty);
    expect(k('pm-geholt'), findsNothing);
  });

  testWidgets('FIREFOX UND SAFARI bekommen immer das Formular, mit den Texten der App', (tester) async {
    pm.weg = PmWeg.formular;
    await bisZumHolen(tester);
    // Einen zweiten Weg gibt es dort nicht.
    expect(find.text('OTHER PASSWORD MANAGER'), findsNothing);
    await tippe(tester, k('pm-holen'));
    expect(pm.formular?.titel, 'Get from password manager');
    expect(pm.formular?.nein, 'Cancel');
  });

  testWidgets('BEIM LOESCHEN geht auch ein offenes Formular zu', (tester) async {
    await bisZuDenWoertern(tester);
    expect(pm.abgebrochen, 0);
    await tester.runAsync(() => st.allesLoeschen());
    await warte(tester);
    expect(pm.abgebrochen, greaterThan(0));
    expect(pm.beimLoeschen, 1, reason: 'das Fenster des Systems bleibt sonst offen');
    await tester.pump(const Duration(seconds: 2));
  });

  for (final (stand, name) in [
    (PmStand.gespeichert, 'gespeichert'),
    (PmStand.abgebrochen, 'abgebrochen'),
    (PmStand.nichtsDa, 'keiner da'),
  ]) {
    /// Was am unteren Rand steht, nachdem [dazwischen] geschah, waehrend der Passwortmanager
    /// offen war.
    Future<int> streifenNach(WidgetTester tester, Future<void> Function() dazwischen) async {
      await bisZuDenWoertern(tester);
      final fertig = Completer<void>();
      pm
        ..antwort = stand
        ..unterwegs = () => fertig.future;
      await tippe(tester, k('pm-speichern'));
      await tippe(tester, k('pm-trotzdem'));
      expect(pm.gespeichert, hasLength(1));
      await dazwischen();
      await warte(tester);
      fertig.complete();
      await warte(tester);
      final da = find.byType(SnackBar).evaluate().length;
      await tester.pump(const Duration(seconds: 9));
      await tester.pump(const Duration(seconds: 2));
      return da;
    }

    testWidgets('GELOESCHT, WAEHREND ER OFFEN WAR: danach kein Wort davon ($name)', (tester) async {
      expect(await streifenNach(tester, () => tester.runAsync(() => st.allesLoeschen(still: true))), 0);
      expect(st.hatIdentitaet, isFalse);
    });

    testWidgets('GESPERRT, WAEHREND ER OFFEN WAR: am Sperrbildschirm steht nichts davon ($name)',
        (tester) async {
      expect(await streifenNach(tester, () async {
        st.gesperrt = true;
        // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
        st.notifyListeners();
      }), 0);
      // Der Passwortmanager darf sich in einem eigenen Fenster entsperren, auch wenn BitDM
      // dabei sofort sperrt.
      expect(pm.abgebrochen, 1);
      expect(pm.beimLoeschen, 0);
    });
  }

  test('DIE WARNUNG SAGT, dass der Eintrag beim Loeschen bleibt, und die Hilfe zum Panik-Wort auch', () {
    for (final (sprache, warnung, identitaet, bleibt) in [
      ('de', 'Der Eintrag bleibt dort', 'hat deine ganze Identität', 'der Eintrag dort stehen'),
      ('en', 'The entry stays there', 'has your whole identity', 'the entry stays there'),
    ]) {
      expect(textePasswortmanager[sprache]!['passwortmanager.warnText'],
          allOf(contains(warnung), contains(identitaet)));
      expect(texteHilfe[sprache]!['hilfe.panik.antwort'],
          allOf(contains(sprache == 'de' ? 'Passwortmanager' : 'password manager'), contains(bleibt)));
      expect(texteHilfe[sprache]!['hilfe.passwortmanager.antwort'],
          allOf(contains(bleibt), contains(identitaet), contains(sprache == 'de' ? 'Papier' : 'Paper')));
    }
  });

  test('KURZ: das Warnfenster hoechstens 160 Zeichen, Fehler 120, alles andere 90', () {
    const fehler = {'unklar', 'keiner', 'ungueltig', 'keinEintrag', 'holenFehler'};
    for (final MapEntry(key: sprache, value: texte) in textePasswortmanager.entries) {
      texte.forEach((k, text) {
        final name = k.split('.').last;
        expect(text.length,
            lessThanOrEqualTo(name == 'warnText' ? 160 : fehler.contains(name) ? 120 : 90),
            reason: '$sprache $k');
      });
    }
  });

  for (final (system, satz) in [
    (TargetPlatform.windows, 'only copying'),
    (TargetPlatform.linux, 'only copying'),
    (TargetPlatform.macOS, 'only copying'),
    (TargetPlatform.iOS, 'only copying'),
    (TargetPlatform.android, null),
  ]) {
    testWidgets('OHNE WEG KEIN KNOPF: ${system.name}', (tester) async {
      debugDefaultTargetPlatformOverride = system;
      try {
        pm.weg = PmWeg.keiner;
        await bisZuDenWoertern(tester);
        expect(k('pm-speichern'), findsNothing);
        expect(k('woerter-kopieren'), findsOneWidget);
        // Warum nicht, steht erst dort, wo jemand die Woerter noch einmal ansieht.
        expect(k('pm-geht-nicht'), findsNothing);
        await tippe(tester, k('woerter-spaeter'));
        await tippe(tester, k('erstkontakt-weiter'));
        await tippe(tester, find.text('Save your twelve words'));
        expect(k('pm-geht-nicht'), satz == null ? findsNothing : findsOneWidget);
        if (satz != null) expect(find.textContaining(satz), findsOneWidget);
        await warte(tester, 2400);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  test('NUR DIE IDENTITAET: Wallet und Sperrbildschirm rufen ihn nicht auf', () {
    final wer = [
      for (final f in Directory('lib/oberflaeche').listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('.dart') &&
            RegExp(r'Passwortmanager\.dieser|_pm(Speicher|Hol)').hasMatch(f.readAsStringSync()))
          f.uri.pathSegments.last,
    ]..sort();
    expect(wer, ['home.dart', 'identitaet.dart', 'passwortmanager.dart', 'wiederherstellung.dart']);
  });
}
