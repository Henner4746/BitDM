// n_bedienung_fenster_test.dart — die Fenster zum Ausfuellen, die bis
// 22.12.2026 ein gewoehnlicher AlertDialog waren: Name eines Kontakts,
// Zahlungsanfrage, Gruppe anlegen, umbenennen, Mitglieder dazunehmen.
//
// Quer mit offener Tastatur blieben davon nur Titel und Knoepfe uebrig (vom
// Namensfeld gar nichts), und ein Tipp daneben warf die Eingaben ohne Frage
// weg. Umfrage und Verteilerliste pruefen dasselbe in n_zeit_eingabe_test.dart.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter/rendering.dart' show RenderFlex;
import 'package:flutter_test/flutter_test.dart';

import '../support/echte_schriften.dart';
import '../support/verlauf_hilfe.dart';
import '../support/zeit_kern.dart';
import '../support/zeichen_finder.dart';

const _gid = 'g-abcdefghijklmnopqrstuv';

void main() {
  late ZeitKern kern;
  late AppState st;

  setUpAll(ladeEchteSchriften);
  setUp(() {
    meldeFensterkanal();
    kern = ZeitKern();
    st = AppState(kern)..funk = FunkAttrappe();
  });
  tearDown(() {
    raeumeFensterkanal();
    st.dispose();
  });

  final dialog = find.byKey(const ValueKey('eingabe-dialog'));

  /// Alles unter [f], was ueberlaeuft, mit dem Widget dazu. Der Fehler selbst
  /// sagt nur "um 14 Pixel".
  List<String> ueberlaeufe(Finder f) {
    final da = <String>[];
    void geh(Element e) {
      final r = e.renderObject;
      if (e is RenderObjectElement && r is RenderFlex && '$r'.contains('OVERFLOWING')) {
        da.add(e.debugGetCreatorChain(12));
      }
      e.visitChildren(geh);
    }

    f.evaluate().forEach(geh);
    return da;
  }

  /// NUR DAS FENSTER SELBST. Dahinter laufen zwei Dinge ueber, die nichts mit
  /// ihm zu tun haben und schon vorher so waren (Stand 22.12.2026): der Kopf
  /// der Chatliste quer mit Tastatur, und die Zeile "Protokoll" im Blatt mit
  /// den Chatdetails bei Schrift 2.0 (kvRow).
  void keinUeberlauf(WidgetTester tester) {
    final e = tester.takeException();
    if (e != null) expect('$e', contains('overflowed'));
    expect(ueberlaeufe(dialog), isEmpty);
  }

  Finder text(String was) => find.byWidgetPredicate(
      (w) => w is Text && (w.data ?? '').toUpperCase().contains(was.toUpperCase()));

  Future<void> tippe(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pump();
    await tester.tap(f);
    await warte(tester, 600);
  }

  Future<void> auf(WidgetTester tester, String sprache) async {
    stelleGroesse(tester, const Size(411, 891));
    await bisZumPartner(tester, st, kern);
    await st.setzeEinstellungen(st.einstellungen.copyWith(sprache: sprache));
    await warte(tester);
  }

  Future<void> meineGruppe(WidgetTester tester) async {
    kern.simuliereStand(Gruppe(
        id: _gid, name: 'Verein', admin: st.meineAdresse,
        mitglieder: [st.meineAdresse, kern.partner!]));
    await warte(tester);
    await tester.tap(find.text('Verein').first);
    await warte(tester, 600);
    await tester.tap(zeichen('i').last);
    await warte(tester, 600);
  }

  /// Oeffnet das Fenster [was] und liefert das Feld darin.
  Future<Finder> oeffne(WidgetTester tester, String was, String sprache) async {
    final de = sprache == 'de';
    switch (was) {
      case 'Name':
        await oeffnePartner(tester);
        await tester.tap(kopfDetails.first, warnIfMissed: false);
        await warte(tester, 600);
        await tippe(tester, text(de ? 'Name geben' : 'Add name'));
        return find.byKey(const ValueKey('spitzname-feld'));
      case 'Zahlung':
        await oeffnePartner(tester);
        await tester.tap(zeichen('+').last);
        await warte(tester, 600);
        await tippe(tester, text(de ? 'Zahlung anfordern' : 'Request payment').last);
        return find.byKey(const ValueKey('zahlung-notiz'));
      case 'Gruppe':
        await tippe(tester, neueGruppeZeile(de ? 'Neue Gruppe' : 'New group'));
      case 'Umbenennen':
        await meineGruppe(tester);
        await tippe(tester, text(de ? 'Umbenennen' : 'Rename').last);
    }
    return find.descendant(of: dialog, matching: find.byType(TextField)).first;
  }

  Finder knopf(String was) => switch (was) {
        'Name' => find.byKey(const ValueKey('spitzname-speichern')),
        'Zahlung' => find.byKey(const ValueKey('zahlung-senden')),
        _ => find.byKey(const ValueKey('eingabe-tun')),
      };

  for (final was in ['Name', 'Zahlung', 'Gruppe', 'Umbenennen']) {
    testWidgets('$was QUER MIT TASTATUR: das Feld ist zu sehen, in dem man tippt',
        (tester) async {
      await auf(tester, 'de');
      final feld = await oeffne(tester, was, 'de');
      expect(dialog, findsOneWidget);
      stelleGroesse(tester, const Size(800, 360));
      await warte(tester);
      await tester.ensureVisible(feld);
      await tester.pump();
      await tester.tap(feld);
      tester.view.viewInsets = const FakeViewPadding(bottom: 200);
      await warte(tester, 600);
      await tester.enterText(feld, 'Lena');
      await warte(tester);
      keinUeberlauf(tester);
      final r = tester.getRect(find.descendant(of: feld, matching: find.byType(EditableText)));
      final tun = tester.getRect(knopf(was));
      expect(r.top, greaterThanOrEqualTo(0));
      expect(r.height, greaterThan(10));
      expect(tun.bottom, lessThanOrEqualTo(160), reason: 'der Knopf liegt unter der Tastatur');
      expect(r.bottom, lessThanOrEqualTo(tun.top + 1), reason: 'das Feld liegt hinter den Knoepfen');
      await warte(tester, 2400);
    });

    testWidgets('$was: DANEBEN GETIPPT geht das Getippte nicht verloren', (tester) async {
      await auf(tester, 'de');
      final feld = await oeffne(tester, was, 'de');
      await tester.enterText(feld, 'Lena');
      await tester.pump();
      await tippeDaneben(tester);
      await warte(tester, 600);
      expect(find.byKey(const ValueKey('eingabe-verwerfen')), findsOneWidget);
      await tester.tap(find.text('Weiter schreiben'));
      await warte(tester, 600);
      expect(find.text('Lena'), findsOneWidget);
      // "Abbrechen" ist deutlich genug und fragt nicht.
      // Das × eines Formulars in Material schon: es liegt, wo man auch zurueckgehen will.
      final ab = find.descendant(of: dialog, matching: find.text('Abbrechen'));
      final x = schliesser(ab);
      await tester.tap(x);
      await warte(tester, 600);
      if (x != ab) {
        await tester.tap(find.byKey(const ValueKey('eingabe-verwerfen')));
        await warte(tester, 600);
      }
      expect(dialog, findsNothing);
      await warte(tester, 2400);
    });

    for (final (groesse, schrift, sprache) in [
      (const Size(360, 640), 2.0, 'de'),
      (const Size(411, 891), 1.5, 'en'),
      (const Size(800, 360), 1.0, 'en'),
      (const Size(1280, 800), 1.0, 'de'),
    ]) {
      testWidgets('$was OHNE UEBERLAUF: $groesse, Schrift $schrift, $sprache', (tester) async {
        await auf(tester, sprache);
        await oeffne(tester, was, sprache);
        stelleGroesse(tester, groesse, schrift: schrift);
        await warte(tester);
        expect(dialog, findsOneWidget);
        keinUeberlauf(tester);
        await tester.tap(knopf(was));
        await warte(tester);
        keinUeberlauf(tester);
        await warte(tester, 2400);
      });
    }
  }

  testWidgets('VORLESEN: beim Aufgehen nennt das Fenster seinen Titel', (tester) async {
    final griff = tester.ensureSemantics();
    await auf(tester, 'de');
    await oeffne(tester, 'Gruppe', 'de');
    final titel = find.descendant(of: dialog, matching: find.text('Neue Gruppe'));
    expect(tester.getSemantics(titel), isSemantics(label: 'Neue Gruppe', namesRoute: true),
        reason: 'es ging auf, und niemand sagte, was');
    griff.dispose();
    await warte(tester, 2400);
  });

  testWidgets('MITGLIEDER DAZU: Auswahl bleibt beim Tipp daneben, der Knopf nimmt sie auf', (tester) async {
    await auf(tester, 'de');
    await meineGruppe(tester);
    await tippe(tester, text('Mitglieder hinzufügen'));
    expect(dialog, findsOneWidget);
    final wer = find.descendant(of: dialog, matching: find.byType(CheckboxListTile)).first;
    await tippe(tester, wer);
    await tippeDaneben(tester);
    await warte(tester, 600);
    await tester.tap(find.text('Weiter schreiben'));
    await warte(tester, 600);
    expect(tester.widget<CheckboxListTile>(wer).value, isTrue);
    await tester.tap(find.byKey(const ValueKey('eingabe-tun')));
    await warte(tester, 600);
    expect(dialog, findsNothing);
    expect(st.gruppeZu(_gid)!.mitglieder, hasLength(3));
    await warte(tester, 2400);
  });

  testWidgets('NAME: "Name löschen" steht nur bei einem Namen, und die Eingabetaste speichert', (tester) async {
    await auf(tester, 'de');
    await oeffne(tester, 'Name', 'de');
    expect(find.byKey(const ValueKey('spitzname-loeschen')), findsNothing);
    await tester.enterText(find.byKey(const ValueKey('spitzname-feld')), 'Lena');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await warte(tester, 600);
    expect(dialog, findsNothing);
    expect(st.spitznameVon(kern.partner!), 'Lena');
    await tippe(tester, text('Ändern').last);
    await tester.tap(find.byKey(const ValueKey('spitzname-loeschen')));
    await warte(tester, 600);
    expect(st.spitznameVon(kern.partner!), isNull);
    await warte(tester, 2400);
  });
}
