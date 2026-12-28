// ohne_schutz_test.dart — ohne App-Passwort sagt BitDM, was das heisst
// (Sicherheitsbewertung vom 23.11.2026, SEC-H1).
//
// Ohne Faktor liegt die Identitaet im Schluesselbund, und BitDM oeffnet ohne
// Frage. Bis 27.12.2026 stand das als Schritt "Geraet absichern" mit Rueckfrage
// im Einstieg. Jetzt bietet es eine Karte ueber den Chats an, ab dem zweiten
// Start, ein Satz steht unter Einstellungen › App-Sperre und das Ganze in der
// Hilfe (hilfe.schloss). Im Browser bleibt die Rueckfrage (test/web/browser_start_test.dart).

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart' show AppPreferences;
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../support/einst.dart';
import '../support/woerter_probe_hilfe.dart';

void main() {
  late AppState st;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    st = AppState(FakeMessengerCore());
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  Finder k(String s) => find.byKey(ValueKey(s));

  Future<void> warte(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> starte(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.runAsync(() async => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
  }

  testWidgets('NACH DEM EINRICHTEN steht der Satz unter App-Sperre, und die Uebersicht sagt '
      '"Off"', (tester) async {
    await starte(tester);
    await tester.tap(find.text('GET STARTED'));
    await warte(tester);
    await bisInDieChats(tester);
    await warte(tester);
    await tester.tap(find.text('SETTINGS'));
    await warte(tester);
    expect(find.text(textFuer('en', 'n_einst.sperreAus')), findsOneWidget);
    await oeffneGruppe(tester, 'sperre');
    expect(find.text(textFuer('en', 'minOne')), findsOneWidget);
  });

  test('DIE HILFE SAGT DAS GANZE: Schluesselbund, Dateien, und dass es im Browser anders ist', () {
    expect(textFuer('de', 'hilfe.schloss.antwort'),
        allOf(contains('Schlüsselbund'), contains('ohne Rückfrage'), contains('Neuladen')));
    expect(textFuer('en', 'hilfe.schloss.antwort'),
        allOf(contains('keychain'), contains('without asking'), contains('reload')));
  });

  testWidgets('BEIM NAECHSTEN START DIE KARTE, und sie fuehrt zum Passwort', (tester) async {
    st.dispose();
    final kern = FakeMessengerCore()..simulateExistingIdentity = true;
    await kern.setPreferences(const AppPreferences(schutzAnbieten: true));
    st = AppState(kern);
    await starte(tester);
    expect(k('schutz-karte'), findsOneWidget);
    await tester.tap(find.text(textFuer('en', 'n_einstieg.karteSchutz')));
    await warte(tester);
    expect(k('passwort-eins'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await warte(tester);
    expect(k('schutz-karte'), findsOneWidget, reason: 'abgebrochen ist nicht erledigt');
  });

  testWidgets('WER BITDM SCHON BENUTZT HAT, bekommt sie nicht', (tester) async {
    st.dispose();
    st = AppState(FakeMessengerCore()..simulateExistingIdentity = true);
    await starte(tester);
    expect(k('schutz-karte'), findsNothing);
    await tester.pump(const Duration(seconds: 3));
  });

  test('DIE TEXTE VERSPRECHEN KEINEN SCHUTZ, DEN ES NICHT GIBT', () {
    for (final sprache in ['de', 'en']) {
      final s = strings[sprache]!;
      final hilfe = textFuer(sprache, 'hilfe.schloss.antwort');
      expect(hilfe, isNot(contains('before the app unlocks')));
      expect(hilfe, isNot(contains('bevor die App entsperrt')));
      // Vielleicht hat noch ein zweites Geraet dieselben Woerter.
      expect(hilfe, isNot(contains('only here')));
      expect(hilfe, isNot(contains('nur hier')));
      // Den letzten Faktor kann man entfernen (vault_store.dart) — "bleibt
      // erforderlich" stimmte nicht.
      expect(s['minOne'], isNot(contains('required')));
      expect(s['minOne'], isNot(contains('erforderlich')));
    }
  });
}
