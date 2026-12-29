// geraete_seite_test.dart — die Oberflaeche der Geraeteabmeldung.
//
// GEGEN DEN ECHTEN KERN, mit der Relay-Attrappe: die Geraeteverwaltung gibt
// es nur im echten Kern (die Kern-Attrappe kennt keinen Relay). Was der Kern
// dabei tut, belegen geraeteabmeldung_test.dart und
// geraeteliste_stufe2_test.dart; hier geht es darum, dass die Knoepfe da sind,
// das Richtige tun und das Ehrliche sagen.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/crypto/signal_identity.dart';
import 'package:bitdm/core/net/geraeteliste.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/geraete_seite.dart';
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:libsignal/libsignal.dart';

import '../support/relay_attrappe.dart';
import '../support/signal_hilfe.dart';

String _t(String k) => strings['de']![k] ?? k;

final _stil = GeraeteStil(
  p: palDark,
  t: _t,
  text: (g, f, {fett = false}) => TextStyle(fontSize: g, color: f),
  titel: (g, f) => TextStyle(fontSize: g, color: f),
  hinweis: (s, {warnend = true}) => Text(s),
);

class _CodeZu extends AppState {
  _CodeZu(super.core);

  var _stand = ListenStand.beitrittNoetig;
  var _zu = false;

  void setze(ListenStand stand, {bool zu = false}) {
    _stand = stand;
    _zu = zu;
    notifyListeners();
  }

  @override
  ListenStand get geraeteStand => _stand;

  @override
  bool get beitrittscodeIstZu => _zu;
}

void main() {
  late Directory ordner;
  late Relaylage lage;
  late RealMessengerCore kern;
  late AppState st;

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('bitdm-geraete-ui');
  });

  tearDown(() async {
    st.dispose();
    await kern.dispose();
    try {
      await ordner.delete(recursive: true);
    } catch (_) {
      // Windows gibt Handles verzoegert frei.
    }
  });

  /// Ein Kern, dessen Adresse schon eine Liste hat — ohne dieses Geraet.
  /// Genau die Lage nach "zwoelf Woerter auf einem neuen Telefon".
  Future<void> neuesGeraet(WidgetTester tester) async {
    await tester.runAsync(() async {
      await signalBereit();
      lage = Relaylage()
        ..liste = []
        ..kenntListen = true;
      kern = RealMessengerCore(
        secretStore: SpeicherImKopf(),
        databasePath: '${ordner.path}${Platform.pathSeparator}k.db',
        relayUri: Uri.parse('http://127.0.0.1:1'),
        relayFactory: (uri, id) {
          final r = RelayAttrappe(id, lage);
          lage.gebaut.add(r);
          return r;
        },
      );
      await kern.initialize();
      final woerter = await kern.createIdentity();
      final ich = SignalIdentityBridge.fromDerived(
          await KeyDerivation.fromMnemonic(woerter),
          registrationId: 1);
      final anderes = PrivateKey.generate();
      lage.listen[kern.myId] = Geraeteliste.unterschreibe(
        identitaet: ich,
        geraeteschluessel: anderes,
        epoche: 1,
        geraete: [GeraeteEintrag(99, rohOeffentlich(anderes), '')],
        unterzeichner: 99,
      ).alsJson();
      await kern.connect();
      st = AppState(kern);
    });
  }

  testWidgets('DIE BEITRITTSKARTE: Code, ehrliche Rueckfrage, Zuruecksetzen',
      (tester) async {
    await neuesGeraet(tester);
    expect(kern.geraeteStand, ListenStand.beitrittNoetig);

    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: BeitrittsKarte(st: st, stil: _stil))));
    expect(find.text(_t('beitrittTitel')), findsOneWidget);

    // Ein Code, der keiner ist.
    await tester.enterText(find.byKey(const ValueKey('beitrittscode-eingabe')), 'hallo');
    await tester.tap(find.byKey(const ValueKey('beitritt-senden')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
    expect(find.text(_t('beitrittCodeFalsch')), findsOneWidget);
    // GANZ ZU LESEN, auch in der schmalen Liste am Rechner: abgeschnitten war
    // gerade, wie lang der Code ist.
    tester.view.physicalSize = const Size(300, 800) * tester.view.devicePixelRatio;
    addTearDown(tester.view.reset);
    await tester.pump();
    expect(
        tester
            .renderObject<RenderParagraph>(find.text(_t('beitrittCodeFalsch')))
            .didExceedMaxLines,
        isFalse);

    // "Kein anderes Geraet mehr?" — die Rueckfrage sagt, dass das jeder mit
    // den Woertern kann.
    await tester.tap(find.byKey(const ValueKey('beitritt-zuruecksetzen')));
    await tester.pump();
    expect(find.byKey(const ValueKey('zuruecksetzen-frage')), findsOneWidget);
    expect(find.textContaining('Wer deine 12 Wörter kennt, kann das auch'), findsOneWidget);
    await tester.tap(find.text(_t('beitrittZuruecksetzen')).last);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    expect(kern.geraeteStand, ListenStand.mitglied);
    expect(Geraeteliste.pruefe(lage.listen[kern.myId], adresse: kern.myId)
        .kennungen, {kern.geraetId},
        reason: 'nach dem Zuruecksetzen steht nur dieses Geraet in der Liste');
    // Das Zuruecksetzen verbindet neu; der Wecker dazu endet mit der Leitung.
    await tester.runAsync(() => kern.disconnect());
  });

  testWidgets('AUF EINEN FALSCHEN CODE KOMMT NIE EINE ANTWORT: nach kurzer Zeit '
      'sagt es die Karte, und abbrechen geht', (tester) async {
    await neuesGeraet(tester);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: BeitrittsKarte(st: st, stil: _stil))));
    // Ein echter Code, nur nicht der des anderen Geraets.
    final code = Beitrittscode.zeige(Beitrittscode.neu());
    await tester.enterText(find.byKey(const ValueKey('beitrittscode-eingabe')), code);
    await tester.tap(find.byKey(const ValueKey('beitritt-senden')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump();
    expect(kern.geraeteStand, ListenStand.wartetAufBestaetigung);
    expect(find.text(_t('beitrittWartet')), findsOneWidget);
    final stumm = find.byKey(const ValueKey('beitritt-stumm'));
    expect(stumm, findsNothing, reason: 'erst einmal abwarten');

    await tester.pump(const Duration(seconds: 21));
    expect(stumm, findsOneWidget,
        reason: 'der Kreisel drehte sich ohne ein Wort immer weiter');
    // "Vergleiche den Code": dann muss er auch dastehen.
    expect(find.text(code), findsOneWidget,
        reason: 'das Eingabefeld ist weg, zu vergleichen gab es nichts');
    // Weiter warten geht, abbrechen auch: dann steht der Code zum Vergleichen
    // noch im Feld.
    expect(find.text(_t('beitrittWartet')), findsOneWidget);
    await tester.tap(find.text(_t('beitrittAbbrechen')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: BeitrittsKarte(st: st, stil: _stil))));
    expect(stumm, findsNothing);
    expect(tester.widget<TextField>(
        find.byKey(const ValueKey('beitrittscode-eingabe'))).controller!.text, code);
  });

  testWidgets('DAS ANDERE GERAET ZEIGT DEN CODE NICHT MEHR: die Karte sagt es gleich, '
      'und nicht, die Zeit sei um', (tester) async {
    await neuesGeraet(tester);
    final us = _CodeZu(kern);
    addTearDown(us.dispose);
    Future<void> zeige() => tester.pumpWidget(MaterialApp(
        home: Scaffold(body: ListenableBuilder(
            listenable: us, builder: (_, _) => BeitrittsKarte(st: us, stil: _stil)))));
    await zeige();
    us.setze(ListenStand.wartetAufBestaetigung);
    await tester.pump();
    us.setze(ListenStand.beitrittNoetig, zu: true);
    await tester.pump();
    expect(find.text(_t('n_geraete.beitrittCodeZu')), findsOneWidget);
    expect(find.text(_t('n_geraete.beitrittAbgelaufen')), findsNothing);
    us.setze(ListenStand.wartetAufBestaetigung);
    await tester.pump();
    us.setze(ListenStand.beitrittNoetig);
    await tester.pump();
    expect(find.text(_t('n_geraete.beitrittAbgelaufen')), findsOneWidget);
  });

  testWidgets('DIE GERAETELISTE: dieses Geraet, Hinzufuegen, ehrlicher Satz',
      (tester) async {
    await neuesGeraet(tester);
    await tester.runAsync(() => kern.setzeZurueck());
    expect(kern.geraeteStand, ListenStand.mitglied);

    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: GeraeteKachel(st: st, stil: _stil))));
    expect(find.text(_t('geraeteEins')), findsOneWidget);
    // DOPPELT GEKLICKT, wie es mit Vorlesehilfe ankommt: einmal auf (Funktionstest vom
    // 25.12.2026, B-021).
    final auf =
        tester.widget<OutlinedButton>(find.byKey(const ValueKey('geraete-verwalten'))).onPressed!;
    auf();
    auf();
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('geraete-dialog')), findsOneWidget);
    expect(find.byKey(ValueKey('geraet-${kern.geraetId}')), findsOneWidget);
    expect(find.textContaining(_t('geraeteDieses')), findsOneWidget);
    expect(find.text(_t('geraeteWoerterHinweis')), findsOneWidget,
        reason: 'die Grenze gehoert dauerhaft dorthin, wo man abmeldet');
    // Mit einem einzigen Geraet gibt es nichts abzumelden.
    expect(find.byKey(const ValueKey('alle-anderen-abmelden')), findsNothing);
    expect(find.byKey(const ValueKey('dieses-abmelden')), findsNothing);

    // Hinzufuegen zeigt einen Code mit 16 Zeichen.
    await tester.tap(find.byKey(const ValueKey('geraet-hinzufuegen')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump();
    final code = tester
        .widget<SelectableText>(find.byKey(const ValueKey('beitrittscode')))
        .data!;
    expect(Beitrittscode.lies(code), isNotNull, reason: code);
    expect(kern.beitrittscode, code);
    // Schliessen beendet das Hinzufuegen — der Code gilt danach nicht mehr.
    await tester.tap(find.byKey(const ValueKey('code-schliessen')));
    await tester.pumpAndSettle();
    expect(kern.beitrittscode, isNull);
  });

  testWidgets('NACH EINEM DATENVERLUST: die Karte fragt, welches Geraet bleibt',
      (tester) async {
    await neuesGeraet(tester);
    var mehr = false;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: NachVerlustKarte(
                    st: st, stil: _stil, mehr: () => mehr = true)))));
    expect(find.text(_t('n_geraete.nachVerlustTitel')), findsOneWidget);
    expect(find.text(_t('n_geraete.nachVerlustText')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('nach-verlust-mehr')));
    expect(mehr, isTrue);
    // KURZ: der laengere Weg steht in der Hilfe (hilfe.geraeteliste).
    for (final sprache in ['de', 'en']) {
      for (final k in ['listeAelter', 'nachVerlustTitel', 'nachVerlustText']) {
        expect(textFuer(sprache, 'n_geraete.$k').length, lessThanOrEqualTo(120),
            reason: '$sprache $k');
      }
    }

    // Erst die Rueckfrage, dann der Schritt.
    await tester.tap(find.byKey(const ValueKey('nach-verlust-zuruecksetzen')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(_t('cancel')));
    await tester.pumpAndSettle();
    expect(lage.eingereicht, isEmpty);

    await tester.tap(find.byKey(const ValueKey('nach-verlust-zuruecksetzen')));
    await tester.pump();
    await tester.tap(find.text(_t('beitrittZuruecksetzen')).last);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump();
    expect(lage.eingereicht.single.zweck, zweckZuruecksetzen);
    expect(kern.geraeteStand, ListenStand.mitglied);
    await tester.runAsync(() => kern.disconnect());
  });

  testWidgets(
      'LIEFERT DER SERVER DIE LETZTE AENDERUNG NICHT AUS, SAGT ES DIE LISTE '
      '(GERAETEABMELDUNG §12.4)', (tester) async {
    await neuesGeraet(tester);
    await tester.runAsync(() => kern.setzeZurueck());
    const warnung = ValueKey('hinweis-relay-verschweigt');

    Future<void> oeffne() async {
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(body: GeraeteKachel(st: st, stil: _stil))));
      await tester.tap(find.byKey(const ValueKey('geraete-verwalten')));
      await tester.pumpAndSettle();
    }

    await oeffne();
    expect(find.byKey(warnung), findsNothing,
        reason: 'GEGENPROBE: der Server liefert, was dieses Geraet kennt');
    await tester.tap(find.text(_t('close')).last);
    await tester.pumpAndSettle();

    // Der Server nimmt die naechste Fassung an und liefert weiter die alte.
    lage.verschweigtListen = true;
    await tester.runAsync(() async {
      await kern.setzeZurueck();
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    expect(kern.relayVerschweigtListe, isNotNull);
    await oeffne();
    expect(find.byKey(warnung), findsOneWidget);
    expect(find.text(_t('geraeteRelayVerschweigt')), findsOneWidget);
  });
}
