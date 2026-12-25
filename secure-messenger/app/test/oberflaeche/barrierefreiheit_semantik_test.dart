// barrierefreiheit_semantik_test.dart — was die Vorlesefunktion hoert.
//
// DIE LUECKE, DIE ES HIERHER GEBRACHT HAT
//
// In der Erstnutzer-Bewertung vom 20.12.2026 bekam BitDM von der Person, die
// mit Screenreader arbeitet, 4,5 von 10: die eigenen Knoepfe hatten keine
// Knopf-Rolle, der Zurueck-Pfeil "‹" keinen Namen, und in der Chatliste
// klangen alle Kontakte gleich.
//
// Geprueft wird hier am SEMANTIK-BAUM, also an dem, was Flutter an TalkBack
// und die Bildschirmleser am Rechner weitergibt — nicht am Widget. Ein
// Semantics-Widget, das irgendwo im Baum steht, beweist noch nicht, dass sein
// Name auch im richtigen Knoten ankommt und dass dieser Knoten sich antippen
// laesst. Deshalb tippen einige Faelle auch ueber die Vorlesefunktion
// (SemanticsAction.tap) statt ueber den Bildschirm.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart' show Contact;
import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/data.dart' show shortId;
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/apple_teile.dart' show zeigeBlatt;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';
import '../support/woerter_probe_hilfe.dart';

class FunkAttrappe implements Nahfunk {
  @override
  Future<Funkzustand> zustand() async => const Funkzustand(
      zuAlt: false, vorhanden: true, an: true, rechte: true, jeWerbung: 20);
  @override
  Future<Rechtelage> fordereRechte() async => Rechtelage.erteilt;
  @override
  Future<void> oeffneEinstellungen() async {}
  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnsupportedError('${i.memberName} wird hier nicht gebraucht');
}

/// Der Entwurfskern, nur dass der Demo-Kontakt "alice" einen eigenen Namen
/// traegt — so, wie ihn der Nutzer auf seinem Geraet vergeben haette.
class KernMitSpitzname extends FakeMessengerCore {
  @override
  Future<List<Contact>> getContacts() async => [
        for (final c in await super.getContacts())
          c.id.contains('alice') ? c.copyWith(displayName: 'Oma Erika') : c,
      ];
}

void main() {
  testWidgets('NEBEN EINEM BLATT heisst die Flaeche "Schließen", nicht "Gitter"',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        locale: const Locale('de'),
        supportedLocales: const [Locale('de')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Builder(
            builder: (ctx) => TextButton(
                onPressed: () => zeigeBlatt<void>(
                    context: ctx, builder: (_) => const SizedBox(height: 100)),
                child: const Text('auf')))));
    await tester.tap(find.text('auf'));
    await tester.pumpAndSettle();
    final flaeche = tester.widgetList<ModalBarrier>(find.byType(ModalBarrier)).last;
    expect(flaeche.semanticsLabel, 'Schließen');
  });

  late AppState st;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    st = AppState(FakeMessengerCore())..funk = FunkAttrappe();
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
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

  Future<void> start(WidgetTester tester) async {
    await tester.runAsync(() async => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> zurListe(WidgetTester tester) async {
    await start(tester);
    await tester.tap(find.text('CREATE IDENTITY'));
    await tester.pump(const Duration(milliseconds: 600));
    await warte(tester, 600);
    await woerterNotiert(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('SKIP FOR NOW'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const ValueKey('ohne-schutz-weiter')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('CHATS'));
    await warte(tester);
  }

  /// Der eine Knoten, der so heisst.
  SemanticsNode knoten(WidgetTester tester, Pattern name) {
    final f = find.bySemanticsLabel(name);
    expect(f, findsOneWidget, reason: 'kein (oder mehr als ein) Knoten "$name"');
    return tester.getSemantics(f);
  }

  /// Tippt so an, wie es TalkBack beim Doppeltippen tut.
  Future<void> vorlesendAntippen(WidgetTester tester, SemanticsNode k) async {
    k.owner!.performAction(k.id, SemanticsAction.tap);
    await warte(tester);
  }

  /// Die Adresse des Demo-Kontakts "alice" — sie hat eine ungelesene Nachricht.
  String aliceId() => st.aktiveKontakte.firstWhere((k) => k.id.contains('alice')).id;

  testWidgets('EIN EIGENER KNOPF IST EIN KNOPF UND HEISST WIE SEINE BESCHRIFTUNG',
      (tester) async {
    await start(tester);
    // Die Beschriftung steht in Grossbuchstaben da; vorgelesen wird sie in
    // gewoehnlicher Schreibweise, und zwar genau einmal.
    final k = knoten(tester, 'Create identity');
    expect(k, isSemantics(
        isButton: true, hasEnabledState: true, isEnabled: true, hasTapAction: true));
    expect(find.bySemanticsLabel(RegExp('CREATE IDENTITY')), findsNothing,
        reason: 'die Grossbuchstaben werden zusaetzlich vorgelesen');
  });

  testWidgets('AM RECHNER BLEIBT DER KNOPF FOKUSSIERBAR', (tester) async {
    // Die Ansage liegt AUSSEN um die Bedienbar-Huelle. Laege sie innen und
    // schloesse alles darunter aus, verloere der Knoten den Tastaturfokus.
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    try {
      await start(tester);
      expect(knoten(tester, 'Create identity'),
          isSemantics(isButton: true, hasTapAction: true, isFocusable: true));
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('DER ZURUECK-PFEIL HEISST "ZURUECK" UND GEHT PER VORLESEFUNKTION ZURUECK',
      (tester) async {
    await zurListe(tester);
    final plus = knoten(tester, 'Add contact');
    expect(plus, isSemantics(isButton: true, hasTapAction: true));
    await vorlesendAntippen(tester, plus);

    final zurueck = knoten(tester, 'Back');
    expect(zurueck, isSemantics(isButton: true, hasTapAction: true));
    expect(find.bySemanticsLabel('‹'), findsNothing,
        reason: 'das Zeichen wird statt oder neben dem Namen vorgelesen');

    await vorlesendAntippen(tester, zurueck);
    expect(find.bySemanticsLabel('Back'), findsNothing,
        reason: 'der Knoten hat das Zurueck nicht ausgeloest');
    expect(knoten(tester, 'Add contact'), isNotNull);
    await warte(tester, 2400);
  });

  testWidgets('EINE KONTAKTZEILE NENNT KURZ-ID UND ZAHL DES UNGELESENEN, EINMAL',
      (tester) async {
    await zurListe(tester);
    final kurz = shortId(adresseFormatiert(aliceId()));
    final zeile = knoten(tester, RegExp('^${RegExp.escape(kurz)}, 1 unread message, '));
    expect(zeile, isSemantics(
        isButton: true, hasTapAction: true, hasLongPressAction: true));
    expect(RegExp(RegExp.escape(kurz)).allMatches(zeile.label).length, 1,
        reason: 'der Name wird doppelt vorgelesen: "${zeile.label}"');

    // Ohne Ungelesenes kein "0 unread".
    final ohne = st.aktiveKontakte.firstWhere((k) => k.id.contains('bob')).id;
    final bob = knoten(tester, RegExp('^${RegExp.escape(shortId(adresseFormatiert(ohne)))}, '));
    expect(bob.label, isNot(contains('unread')));

    // Die Filter oben schliessen ihre Kinder aus — ihr Antippen muss
    // trotzdem im Knoten stehen.
    expect(knoten(tester, 'Unread'),
        isSemantics(isButton: true, hasTapAction: true));

    // Antippen ueber die Vorlesefunktion oeffnet die Unterhaltung.
    await vorlesendAntippen(tester, zeile);
    expect(find.text('Did you get the file?'), findsWidgets,
        reason: 'die Unterhaltung ging nicht auf');
    await warte(tester, 2400);
  });

  testWidgets('MIT EIGENEM NAMEN WIRD DER NAME VORGELESEN, NICHT DIE KURZ-ID',
      (tester) async {
    st.dispose();
    st = AppState(KernMitSpitzname())..funk = FunkAttrappe();
    await zurListe(tester);
    final zeile = knoten(tester, RegExp('^Oma Erika, 1 unread message, '));
    expect(zeile.label, isNot(contains(shortId(adresseFormatiert(aliceId())))),
        reason: 'mit eigenem Namen braucht die Zeile die Kurz-ID nicht mehr');
    expect(zeile, isSemantics(isButton: true, hasTapAction: true));
    await warte(tester, 2400);
  });

  testWidgets('EINE GRUPPENZEILE NENNT IHREN NAMEN UND IST EIN KNOPF', (tester) async {
    await zurListe(tester);
    await tester.runAsync(() => st.legeGruppeAn('Wanderung', [aliceId()]));
    await warte(tester);
    expect(knoten(tester, RegExp('^Wanderung, ')),
        isSemantics(isButton: true, hasTapAction: true));
    await warte(tester, 2400);
  });

  testWidgets('IM CHAT HABEN DIE ZEICHEN-KNOEPFE NAMEN', (tester) async {
    await zurListe(tester);
    await vorlesendAntippen(
        tester, knoten(tester, RegExp('^${RegExp.escape(shortId(adresseFormatiert(aliceId())))}, ')));

    for (final name in const ['Back', 'Chat info', 'File, poll and more']) {
      expect(knoten(tester, name), isSemantics(isButton: true, hasTapAction: true),
          reason: '"$name"');
    }
    // Die Zeichen selbst sind kein eigener Name mehr.
    for (final zeichen in const ['i', '+', '‹']) {
      expect(find.bySemanticsLabel(zeichen), findsNothing, reason: zeichen);
    }

    // Die eigene Reaktion unter der Blase: ihr Knoten schliesst den Text
    // darunter aus und muss das Zuruecknehmen deshalb selbst tragen.
    await tester.longPress(find.text('Did you get the file?').last);
    await warte(tester);
    await tester.tap(find.text('👍'));
    await warte(tester);
    final reaktion = knoten(tester, '👍 1');
    expect(reaktion, isSemantics(isButton: true, hasTapAction: true));
    await vorlesendAntippen(tester, reaktion);
    expect(find.text('👍'), findsNothing,
        reason: 'ueber die Vorlesefunktion liess sich die Reaktion nicht zuruecknehmen');
    await warte(tester, 2400);
  });

  testWidgets('IN DEN EINSTELLUNGEN: ZEILEN SIND KNOEPFE, DIE WAHL SAGT, WAS GILT',
      (tester) async {
    await zurListe(tester);
    await tester.tap(find.text('SETTINGS'));
    await warte(tester);
    await oeffneGruppe(tester, 'verbindung');

    await tester.ensureVisible(find.text('Check connection'));
    await tester.pump(const Duration(milliseconds: 200));
    final zeile = knoten(tester, RegExp('^Check connection'));
    expect(zeile, isSemantics(isButton: true, hasTapAction: true));
    expect(zeile.label, isNot(contains('›')), reason: 'der Pfeil wird mitgelesen');

    bool? gewaehlt(String text) {
      final f = find.ancestor(
          of: find.text(text),
          matching: find.byWidgetPredicate(
              (w) => w is Semantics && w.properties.selected != null));
      if (f.evaluate().isEmpty) return null;
      return tester.widget<Semantics>(f.first).properties.selected;
    }

    await zurUebersicht(tester);
    await oeffneGruppe(tester, 'privat');
    await tester.ensureVisible(find.text('24 hours'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(gewaehlt('24 hours'), isFalse,
        reason: 'ab Werk ist die Loeschfrist aus — oder die Wahl sagt nichts');
    await tester.tap(find.text('24 hours'));
    await warte(tester);
    expect(gewaehlt('24 hours'), isTrue, reason: 'gewaehlt, aber nicht angesagt');

    await zurUebersicht(tester);
    await tester.ensureVisible(find.text('Panic mode'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(knoten(tester, RegExp('^Panic mode')),
        isSemantics(isButton: true, hasTapAction: true));

    await oeffneGruppe(tester, 'aussehen');
    // Die Themen-Kacheln schliessen ihren Inhalt aus; das Antippen muss
    // trotzdem im Knoten stehen.
    await tester.ensureVisible(find
        .byWidgetPredicate((w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('thema-'))
        .first);
    await tester.pump(const Duration(milliseconds: 200));
    expect(knoten(tester, 'Paper'), isSemantics(isButton: true, hasTapAction: true));
    await warte(tester, 2400);
  });
}
