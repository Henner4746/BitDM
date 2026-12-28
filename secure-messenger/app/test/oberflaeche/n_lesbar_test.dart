// n_lesbar_test.dart — mit grosser Schrift und auf kleinen Handys bleibt alles
// benutzbar (Nachttest vom 22.12.2026, t12 und k1).
//
//   * die Karten rollen mit der Chatliste, statt sie zu verdraengen;
//   * Aufnahme und Senden teilen sich einen Platz, das Feld behaelt die halbe
//     Breite, und geplant wird auch ueber das Plus-Menue;
//   * was man abschreibt oder vergleicht, steht in der klaren Schrift;
//   * Knopfpaare stehen bei grosser Schrift untereinander;
//   * was man antippt, ist mindestens 48 Punkte hoch;
//   * die Einstellungen merken sich die Stelle;
//   * der Hauptknopf der Startseite ist zu sehen;
//   * im Browser steht an Dateien gleich, dass es dort nicht geht.
//
// Aus der Gegenpruefung am selben Tag: ein Doppeltipp auf die Aufnahme schickt
// nichts ab, der Schutz gilt auch mit "Animationen entfernen", ein
// gescheitertes Anlegen ist zu sehen, auch eigene Dateien vom Handy bieten im
// Browser kein Holen an, und in den Chat-Infos und Themen bleibt jedes Wort ganz.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/browser/im_browser.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart' hide ConnectionState;
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/glas_schrift.dart' show glasFest;
import 'package:bitdm/oberflaeche/verlaufsliste.dart';
import 'package:bitdm/oberflaeche/m3_teile.dart' show M3Flaeche;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';
import '../support/echte_schriften.dart';
import '../support/n_dialoge_hilfe.dart';
import '../support/sende_stelle.dart';
import '../support/zeichen_finder.dart';
import '../support/woerter_probe_hilfe.dart';

const _klein = Size(360, 640), _mittel = Size(411, 891), _fenster = Size(1280, 800);

Finder s(String k) => find.byKey(ValueKey(k));
String txt(String sprache, String k) => textFuer(sprache, k);
Finder knopf(String sprache, String k) => find.text(txt(sprache, k).toUpperCase());

/// Ob [f] ganz im sichtbaren Bild liegt.
void imBild(WidgetTester tester, Finder f) {
  final r = tester.getRect(f);
  final h = tester.view.physicalSize.height;
  expect(r.top >= 0 && r.bottom <= h, isTrue, reason: '$f liegt bei $r, Bild $h');
}

/// Die Schriftfamilie eines Textes, wie sie gezeichnet wird.
String? schriftVon(WidgetTester tester, Finder f) =>
    tester.widget<Text>(f).style?.fontFamily;

/// Die Tippflaeche um [f]: der naechste GestureDetector oder InkWell darueber.
Size tippflaeche(WidgetTester tester, Finder f) => tester.getSize(find
    .ancestor(
        of: f,
        matching: find.byWidgetPredicate((w) =>
            (w is GestureDetector && w.onTap != null) ||
            (w is InkWell && w.onTap != null)))
    .first);

/// Rollt [roll], bis [f] da ist, und holt es ins Bild. Nicht
/// `scrollUntilVisible`: das vertraegt kein `.first` auf etwas, das noch nicht
/// gebaut ist.
Future<void> rolleBis(WidgetTester tester, Finder f, Finder roll,
    {double schritt = 150}) async {
  for (var i = 0; i < 80 && f.evaluate().isEmpty; i++) {
    await tester.drag(roll, Offset(0, -schritt));
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(f, findsWidgets, reason: 'nicht zu finden, auch nach dem Rollen');
  await Scrollable.ensureVisible(f.evaluate().first, alignment: 0.4);
  await tester.pump(const Duration(milliseconds: 100));
}

/// Antippen nahe der linken oberen Ecke: unten rechts liegt im Testlauf der
/// Sprungknopf der Entwicklerfassung ueber der Reiterleiste.
Future<void> tippeReiter(WidgetTester tester, String k) async {
  await tester.tapAt(tester.getTopLeft(knopf('de', k).last) + const Offset(3, 3));
  await warte(tester);
}

final _seite = find.byType(Scrollable).first;

/// Ob [f] in einer Zeile steht, nichts gekuerzt und kein Wort umbrochen.
bool einzeilig(WidgetTester tester, Finder f) {
  final absatz = tester.renderObject<RenderParagraph>(
      find.descendant(of: f, matching: find.byType(RichText)).first);
  return !absatz.didExceedMaxLines &&
      absatz.size.width >= absatz.getMaxIntrinsicWidth(double.infinity) - 0.5;
}

/// Ein Kern, bei dem das Anlegen scheitert.
class _StolperKern extends FakeMessengerCore {
  @override
  Future<List<String>> createIdentity() async => throw StateError('geht nicht');
}

Future<void> schreibe(WidgetTester tester, String text) async {
  await tester.enterText(schreibzeile, text);
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  setUpAll(ladeEchteSchriften);
  tearDown(() => imBrowserFuerTests = null);

  // ═══════════════════════════════════════════════ Karten ueber der Liste

  group('KARTEN IN DER CHATLISTE', () {
    /// Alles, was zugleich dastehen kann: Passwort im Browser, Sicherung
    /// einspielen, eine neue Fassung.
    Future<AppState> mitKarten(WidgetTester tester, Size groesse, double schrift,
        {String sprache = 'de'}) async {
      imBrowserFuerTests = true;
      final st = await starteApp(tester,
          groesse: groesse, sprache: sprache, systemSchrift: schrift);
      st
        ..eigeneFassung = '1.0.0'
        ..updateBenachrichtigen = false
        ..neuesteFassung = '9.9.9';
      await tester.runAsync(() => st.setzeEinstellungen(
          st.einstellungen.copyWith(sicherungAngebot: true)));
      await warte(tester);
      return st;
    }

    for (final groesse in const [_klein, _mittel, _fenster]) {
      for (final schrift in [1.0, 1.5, 2.0]) {
        testWidgets('rollen mit, die Chats bleiben erreichbar '
            '${groesse.width.toInt()}x${groesse.height.toInt()} x$schrift', (tester) async {
          await mitKarten(tester, groesse, schrift);
          expect(tester.takeException(), isNull);

          final karte = s('ohne-passwort');
          expect(karte, findsOneWidget);
          final liste = find.ancestor(of: karte, matching: find.byType(ListView));
          expect(liste, findsOneWidget, reason: 'die Karte steht fest ueber der Liste');
          // Der Liste bleibt mehr als ein Drittel des Bildes.
          expect(tester.getSize(liste).height, greaterThan(groesse.height / 3));

          // Ueber den Typ: die Karte selbst rollt gleich aus dem Bild.
          final roll = find.byType(ListView);
          final chat = find.descendant(of: roll, matching: textMit(demoEins));
          await rolleBis(tester, chat, roll);
          imBild(tester, chat.first);
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('das Wichtigste zuerst, die neue Fassung zuletzt', (tester) async {
      await mitKarten(tester, const Size(411, 1600), 1.0);
      double oben(String k) => tester.getTopLeft(s(k)).dy;
      expect(oben('ohne-passwort'), lessThan(oben('sicherung-angebot')));
      expect(oben('sicherung-angebot'), lessThan(oben('update-hinweis')));
      expect(oben('update-hinweis'), lessThan(tester.getTopLeft(textMit(demoEins).first).dy));
      // Suche und Filter bleiben fest darueber.
      expect(find.ancestor(of: s('suchfeld'), matching: find.byType(ListView)), findsNothing);
      expect(oben('filter-alle'), lessThan(oben('ohne-passwort')));
    });

    testWidgets('bei der Suche und unter ★ stoeren sie nicht', (tester) async {
      await mitKarten(tester, _mittel, 1.0);
      await tester.tap(s('filter-stern'));
      await warte(tester);
      expect(s('ohne-passwort'), findsNothing);
      await tester.tap(s('filter-alle'));
      await warte(tester);
      expect(s('ohne-passwort'), findsOneWidget);
      await tester.enterText(s('suchfeld'), 'xyz');
      await warte(tester);
      expect(s('ohne-passwort'), findsNothing);
    });
  });

  // ═══════════════════════════════════════════════════════ Eingabezeile

  group('EINGABEZEILE', () {
    Future<AppState> imChat(WidgetTester tester, Size groesse,
        {double schrift = 1.0,
        String appSchrift = 'normal',
        bool sprache = true,
        String lang = 'de'}) async {
      final st = await starteApp(tester,
          groesse: groesse, sprache: lang, systemSchrift: schrift, schrift: appSchrift);
      await oeffneDemoChat(tester);
      // Zuletzt: beim Start fragt die App den Kanal selbst.
      st.spracheMoeglich = sprache;
      st.notifyListeners();
      await tester.pump(const Duration(milliseconds: 400));
      return st;
    }

    double feldBreite(WidgetTester tester) => tester
        .getSize(find.ancestor(of: schreibzeile, matching: find.byType(Container)).first)
        .width;

    for (final (groesse, schrift, app) in const [
      (Size(320, 568), 1.0, 'normal'),
      (_klein, 1.0, 'normal'),
      (_klein, 1.5, 'normal'),
      (_klein, 2.0, 'normal'),
      (_klein, 2.0, 'sehrgross'),
      (_mittel, 2.0, 'normal'),
    ]) {
      testWidgets('das Feld hat mindestens die halbe Breite '
          '${groesse.width.toInt()} x$schrift $app', (tester) async {
        await imChat(tester, groesse, schrift: schrift, appSchrift: app);
        expect(tester.takeException(), isNull);
        expect(feldBreite(tester), greaterThanOrEqualTo(groesse.width / 2));

        // Der Hinweis im leeren Feld bleibt eine Zeile, das Feld so hoch wie
        // die Knoepfe daneben (oder wie eine Zeile der grossen Schrift).
        final hinweis = find.descendant(
            of: s('eingabezeile'), matching: find.text(txt('de', 'message')));
        final stil = tester.widget<Text>(hinweis);
        expect(stil.maxLines, 1);

        await schreibe(tester, 'ok bis gleich');
        expect(feldBreite(tester), greaterThanOrEqualTo(groesse.width / 2));
        expect(s('sende-pfeil'), findsOneWidget);
        expect(tester.getSize(s('senden-knopf')), const Size(48, 48));
        imBild(tester, s('senden-knopf'));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('LEER: AUFNAHME. TEXT: SENDEN. Am selben Platz', (tester) async {
      final st = await imChat(tester, _klein);
      expect(s('mikro-bereit'), findsOneWidget);
      expect(s('senden-knopf'), findsNothing);
      final platz = tester.getRect(s('mikro-bereit'));

      await schreibe(tester, 'Hallo');
      expect(s('mikro-bereit'), findsNothing);
      expect(tester.getRect(s('senden-knopf')), platz);

      final vorher = st.verlaufVon(st.offeneUnterhaltung!).length;
      await tester.tapAt(platz.topLeft + amSendeRand);
      await warte(tester);
      expect(st.verlaufVon(st.offeneUnterhaltung!).length, greaterThan(vorher));
      expect(s('mikro-bereit'), findsOneWidget, reason: 'das Feld ist wieder leer');
      await warte(tester, 2400);
    });

    /// Schreibt mit, was der Sprachkanal gefragt wird.
    List<String> hoereSprachkanal() {
      final rufe = <String>[];
      const kanal = MethodChannel('bitdm/sprache');
      final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      bote.setMockMethodCallHandler(kanal, (c) async {
        rufe.add(c.method);
        return switch (c.method) {
          'rechte' => 'ja',
          'stoppe' => {'pfad': '/gibt/es/nicht.m4a', 'ms': 180},
          _ => true,
        };
      });
      addTearDown(() => bote.setMockMethodCallHandler(kanal, null));
      return rufe;
    }

    /// Wartet in kleinen Schritten, bis [f] dasteht.
    Future<void> bis(WidgetTester tester, Finder f) async {
      for (var i = 0; i < 20 && f.evaluate().isEmpty; i++) {
        await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(const Duration(milliseconds: 5));
      }
      expect(f, findsOneWidget);
    }

    for (final ohneBewegung in [false, true]) {
      final dazu = ohneBewegung ? ', auch ohne Animationen' : '';

      Future<void> stelleEin(WidgetTester tester) async {
        if (!ohneBewegung) return;
        // Android: Bedienungshilfen, "Animationen entfernen".
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            const FakeAccessibilityFeatures(disableAnimations: true);
        addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      }

      testWidgets('EIN DOPPELTIPP AUF SENDEN SCHALTET NICHT DAS MIKROFON EIN$dazu',
          (tester) async {
        await stelleEin(tester);
        final rufe = hoereSprachkanal();
        await imChat(tester, _klein);
        await schreibe(tester, 'Hallo');
        rufe.clear();
        final stelle = tester.getTopLeft(s('senden-knopf')) + amSendeRand;
        await tester.tapAt(stelle);
        await bis(tester, s('mikro-bereit'));
        // So schnell tippt ein Mensch doppelt.
        await tester.pump(const Duration(milliseconds: 180));
        await tester.tapAt(stelle);
        await warte(tester);
        expect(rufe, isNot(contains('starte')), reason: 'das Mikrofon lief');
        expect(s('mikro-laeuft'), findsNothing);

        // Danach geht es ganz normal.
        await tester.tapAt(stelle);
        await warte(tester);
        expect(s('mikro-laeuft'), findsOneWidget);
        await tester.tap(s('aufnahme-verwerfen'));
        await warte(tester, 2400);
      });

      testWidgets('EIN DOPPELTIPP AUF DIE AUFNAHME SCHICKT NICHTS AB$dazu', (tester) async {
        await stelleEin(tester);
        final rufe = hoereSprachkanal();
        await imChat(tester, _klein);
        await tester.pump(const Duration(milliseconds: 400));
        rufe.clear();
        final stelle = tester.getTopLeft(s('mikro-bereit')) + amSendeRand;
        await tester.tapAt(stelle);
        await bis(tester, s('mikro-laeuft'));
        await tester.pump(const Duration(milliseconds: 180));
        await tester.tapAt(stelle);
        await warte(tester);
        expect(rufe, contains('starte'));
        expect(rufe, isNot(contains('stoppe')), reason: 'die Aufnahme ging sofort hinaus');
        expect(s('mikro-laeuft'), findsOneWidget, reason: 'die Aufnahme laeuft weiter');

        // Danach schickt derselbe Platz sie ab.
        await tester.tapAt(stelle);
        await warte(tester);
        expect(rufe, contains('stoppe'));
        await warte(tester, 2400);
      });
    }

    testWidgets('ohne Sprachkanal steht immer Senden da, vorgelesen mit Namen', (tester) async {
      final halt = tester.ensureSemantics();
      await imChat(tester, _klein, sprache: false);
      expect(s('mikro-bereit'), findsNothing);
      expect(tester.getSemantics(s('senden-knopf')),
          isSemantics(label: 'Senden', isButton: true, hasTapAction: true, hasLongPressAction: true));
      halt.dispose();
    });

    testWidgets('PLANEN STEHT AUCH IM PLUS-MENUE', (tester) async {
      await imChat(tester, _klein);
      Future<void> plusUndSpaeter() async {
        await tester.tap(find.descendant(of: s('eingabezeile'), matching: zeichen('+')));
        await warte(tester);
        await tester.ensureVisible(find.text('Später senden'));
        await tester.tap(find.text('Später senden'));
        await warte(tester);
      }

      await plusUndSpaeter();
      expect(find.byType(DatePickerDialog), findsNothing);
      expect(find.text(txt('de', 'n_einst.spaeterErst')), findsOneWidget,
          reason: 'grau, und darunter steht, was fehlt');
      await tester.binding.handlePopRoute();
      await warte(tester);

      await schreibe(tester, 'bis morgen');
      await plusUndSpaeter();
      expect(find.byType(DatePickerDialog), findsOneWidget);
    });

    aufPlattform('AM RECHNER BLEIBT DAS WORT, WO PLATZ IST', (tester) async {
      await imChat(tester, _fenster, sprache: false);
      expect(find.text('SENDEN'), findsOneWidget);
      expect(s('sende-pfeil'), findsNothing);
      // Ein schmales Fenster: der Pfeil.
      setzeGroesse(tester, const Size(420, 700));
      await warte(tester);
      expect(find.text('SENDEN'), findsNothing);
      expect(s('sende-pfeil'), findsOneWidget);
    });

    testWidgets('QUERFORMAT MIT TASTATUR: vom Verlauf bleibt etwas zu sehen', (tester) async {
      await imChat(tester, const Size(640, 360));
      final kopfVorher = tester.getTopLeft(s('eingabezeile')).dy;
      tester.view.viewInsets = const FakeViewPadding(bottom: 180);
      await warte(tester);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('kopf-unterzeile')), findsNothing,
          reason: 'der Kopf soll hier nur den Namen zeigen');
      expect(tester.getSize(find.byType(Verlaufsliste)).height, greaterThan(60));
      expect(tester.getTopLeft(s('eingabezeile')).dy, lessThan(kopfVorher));
    });

    for (final groesse in const [_klein, _mittel]) {
      testWidgets('DIE LETZTE NACHRICHT IST GANZ ZU SEHEN ${groesse.width.toInt()} x2',
          (tester) async {
        final st = await imChat(tester, groesse, schrift: 2.0);
        // Der Effekt laeuft nach der echten Uhr: auf einem schnellen Rechner
        // stand hier noch Salat, und der Text war nicht zu finden.
        await tester.runAsync(() => st.setzeEinstellungen(
            st.einstellungen.copyWith(entschluesseln: false)));
        final cid = st.offeneUnterhaltung!;
        final kern = st.core as FakeMessengerCore;
        for (var i = 0; i < 12; i++) {
          kern.simuliereNachricht(Message(
              id: 'lang$i', chatId: cid, senderId: cid,
              text: 'Nachricht $i, lang genug, dass sie bei grosser Schrift umbricht.',
              isMine: false, timestamp: DateTime.now(), status: MessageStatus.delivered));
        }
        await warte(tester);
        // Neu oeffnen, wie ein Mensch: zurueck und wieder hinein.
        await tester.tap(zeichen('‹').first);
        await warte(tester);
        await rolleBis(tester, textMit(demoEins), find.byType(ListView));
        await oeffneDemoChat(tester);
        await warte(tester, 800);
        // Auf einem vollen Bauserver dauert das Laden laenger.
        for (var i = 0; i < 80 && textMit('Nachricht 11').evaluate().isEmpty; i++) {
          await warte(tester, 100);
        }
        final letzte = textMit('Nachricht 11').last;
        final uhr = tester.getRect(letzte);
        expect(uhr.bottom, lessThan(tester.getTopLeft(s('eingabezeile')).dy));
        // Am Verlauf gemessen, nicht am Bild: sonst zaehlte auch, was unter
        // dem Chatkopf steckt.
        final verlauf = tester.getRect(find.byType(Verlaufsliste));
        expect(uhr.top, greaterThanOrEqualTo(verlauf.top),
            reason: 'Nachricht $uhr, Verlauf $verlauf');
        expect(uhr.bottom, lessThanOrEqualTo(verlauf.bottom));
      });
    }
  });

  // ═════════════════════════════════════════════════════ Klare Schrift

  group('WAS MAN ABSCHREIBT, STEHT IN DER KLAREN SCHRIFT', () {
    Future<AppState> bisZuDenWoertern(WidgetTester tester,
        {Size groesse = _mittel, double schrift = 1.0}) async {
      final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      m.setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
      addTearDown(() =>
          m.setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null));
      setzeGroesse(tester, groesse);
      tester.platformDispatcher.textScaleFactorTestValue = schrift;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final st = AppState(FakeMessengerCore())..funk = NahfunkAttrappe();
      addTearDown(st.dispose);
      await tester.runAsync(() async {
        await st.boot();
        await st.setzeEinstellungen(st.einstellungen.copyWith(sprache: 'de'));
      });
      await tester.pumpWidget(BitApp(state: st));
      await warte(tester);
      await tester.tap(knopf('de', 'create'));
      await warte(tester, 1600);
      return st;
    }

    testWidgets('die zwoelf Woerter und die Kontrolle', (tester) async {
      final st = await bisZuDenWoertern(tester);
      final woerter = st.frischePhrase!;
      for (final w in woerter) {
        final f = find.text(w).first;
        expect(schriftVon(tester, f), inRetro ? glasFest : 'Chivo Mono', reason: w);
        expect(tester.widget<Text>(f).style!.fontSize, greaterThanOrEqualTo(17));
      }
      // Die Abfrage steht in den Einstellungen.
      await bisInDieChats(tester);
      await warte(tester);
      await tippeReiter(tester, 'navSet');
      await oeffneGruppe(tester, 'konto');
      await tester.ensureVisible(s('woerter-pruefen'));
      await tester.tap(s('woerter-pruefen'));
      await warte(tester);
      final wahl = find.byWidgetPredicate((w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('probe-wahl-0-'));
      final wort = find.descendant(of: wahl.first, matching: find.byType(Text)).first;
      expect(schriftVon(tester, wort), inRetro ? glasFest : 'Chivo Mono');
      final vorher = tester.widget<Text>(wort).style!.color!;
      await tester.ensureVisible(wahl.first);
      await tester.tap(wahl.first);
      await warte(tester);
      // Gewaehlt so gut lesbar wie jeder Text auf der getoenten Flaeche.
      final flaeche = inMaterial
          ? tester.widget<M3Flaeche>(find.descendant(of: wahl.first, matching: find.byType(M3Flaeche)).first).farbe!
          : tester
          .widgetList<Container>(
              find.descendant(of: wahl.first, matching: find.byType(Container)))
          .map((c) => c.decoration)
          .whereType<BoxDecoration>()
          .first
          .color!;
      final farbe = tester.widget<Text>(wort).style!.color!;
      expect(farbe, isNot(vorher));
      final hell = Color.alphaBlend(flaeche, const Color(0xFF0B0B0F));
      final a = farbe.computeLuminance(), b = hell.computeLuminance();
      final kontrast = (a > b ? a + 0.05 : b + 0.05) / (a > b ? b + 0.05 : a + 0.05);
      expect(kontrast, greaterThan(4.5), reason: '$farbe auf $hell');
    });

    testWidgets('eigene ID und Pruefnummer', (tester) async {
      final st = await starteApp(tester, groesse: _mittel, sprache: 'de');
      await tippeReiter(tester, 'navId');
      final block = st.meineAdresse.substring(0, 4).toUpperCase();
      final f = find.text(block);
      expect(f, findsWidgets);
      expect(schriftVon(tester, f.first), 'Chivo Mono');
      expect(tester.widget<Text>(f.first).style!.fontSize, greaterThanOrEqualTo(17));

      await tippeReiter(tester, 'navChats');
      await oeffneDemoChat(tester);
      await tester.tap(zeichen('i'));
      await warte(tester, 800);
      final gruppen = find.byWidgetPredicate(
          (w) => w is Text && RegExp(r'^\d{5}$').hasMatch(w.data ?? ''));
      expect(gruppen, findsNWidgets(12));
      expect(schriftVon(tester, gruppen.first), 'Chivo Mono');
      expect(tester.widget<Text>(gruppen.first).style!.fontSize, greaterThanOrEqualTo(16));
    });

    for (final schrift in [1.5, 2.0]) {
      testWidgets('die eigene ID bricht bei Schrift $schrift nicht um', (tester) async {
        final st =
            await starteApp(tester, groesse: _klein, sprache: 'de', systemSchrift: schrift);
        await tippeReiter(tester, 'navId');
        final f = find.text(st.meineAdresse.substring(0, 4).toUpperCase()).first;
        expect(tester.getSize(f).height, lessThan(17 * schrift * 1.4 * 1.5),
            reason: 'der Viererblock steht in zwei Zeilen');
        expect(tester.takeException(), isNull);
      });
    }
  });

  // ═════════════════════════════════════════ Chat-Infos und Themen

  group('KEIN WORT BRICHT IN DER MITTE', () {
    for (final (groesse, schrift) in const [(_klein, 1.0), (_klein, 2.0), (_mittel, 2.0)]) {
      testWidgets('Chat-Infos ${groesse.width.toInt()} x$schrift', (tester) async {
        await starteApp(tester, groesse: groesse, sprache: 'de', systemSchrift: schrift);
        await oeffneDemoChat(tester);
        await tester.tap(zeichen('i'));
        await warte(tester, 800);
        expect(tester.takeException(), isNull, reason: 'das Blatt laeuft ueber');
        expect(einzeilig(tester, find.text(txt('de', 'protocol'))), isTrue);
        expect(einzeilig(tester, knopf('de', 'encryption')), isTrue);
      });

      testWidgets('die Namen der Themen ${groesse.width.toInt()} x$schrift', (tester) async {
        await starteApp(tester, groesse: groesse, sprache: 'de', systemSchrift: schrift);
        await tippeReiter(tester, 'navSet');
        await oeffneGruppe(tester, 'aussehen');
        for (final id in ['material', 'materialHell']) {
          await rolleBis(tester, s('thema-$id'), _seite);
          expect(einzeilig(tester, s('thema-$id')), isTrue, reason: id);
        }
        expect(tester.takeException(), isNull);
      });
    }
  });

  // ═══════════════════════════════════════════ Knopfpaare, Tippflaechen

  group('KNOEPFE', () {
    testWidgets('Paare stehen bei grosser Schrift untereinander', (tester) async {
      for (final (schrift, neben) in [(1.0, true), (2.0, false)]) {
        await starteApp(tester, groesse: _klein, sprache: 'de', systemSchrift: schrift);
        await tippeReiter(tester, 'navSet');
        await oeffneGruppe(tester, 'sicherung');
        final ein = knopf('de', 'backupRestore');
        await rolleBis(tester, ein, _seite);
        final a = tester.getRect(knopf('de', 'backupCreate')), b = tester.getRect(ein);
        expect((a.center.dy - b.center.dy).abs() < 20, neben, reason: 'Schrift $schrift');
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      }
    });

    testWidgets('"Alles loeschen?": LOESCHEN steht in einem Stueck', (tester) async {
      await starteApp(tester, groesse: _klein, sprache: 'de', systemSchrift: 2.0);
      await tippeReiter(tester, 'navSet');
      await rolleBis(tester, find.text(txt('de', 'panic')), _seite);
      await tester.tap(find.text(txt('de', 'panic')));
      await warte(tester);
      for (final k in ['cancel', 'delete']) {
        expect(tester.getSize(knopf('de', k)).height, lessThan(12 * 2 * 1.4 * 1.5), reason: k);
        imBild(tester, knopf('de', k));
      }
      expect(tester.takeException(), isNull);
    });

    for (final (groesse, schrift) in const [(_klein, 1.0), (_klein, 2.0), (_mittel, 1.0)]) {
      testWidgets('MINDESTENS 48 PUNKTE ZUM TREFFEN ${groesse.width.toInt()} x$schrift',
          (tester) async {
        final st = await starteApp(tester, groesse: groesse, sprache: 'de', systemSchrift: schrift);
        await warte(tester, 2400);
        void gross(Finder f, String was) {
          final g = tippflaeche(tester, f);
          expect(g.height, greaterThanOrEqualTo(48), reason: '$was: $g');
          expect(g.width, greaterThanOrEqualTo(48), reason: '$was: $g');
        }

        gross(zeichen('+').first, 'hinzufuegen');
        for (final f in ['alle', 'ungelesen', 'gruppen', 'stern']) {
          final g = tester.getSize(s('filter-$f'));
          expect(g.height, greaterThanOrEqualTo(48), reason: f);
        }
        expect(st.offeneAnfragen, isNotEmpty, reason: 'die Demo-Anfrage fehlt');
        final roll = find
            .descendant(of: find.byType(ListView), matching: find.byType(Scrollable))
            .first;
        for (final k in ['accept', 'decline', 'melden.knopf']) {
          await rolleBis(tester, knopf('de', k), roll);
          gross(knopf('de', k), k);
        }
        final gruppe = find.text('+ ${txt('de', 'groupCreate')}');
        await rolleBis(tester, gruppe, roll);
        gross(gruppe, 'neue Gruppe');
        final liste = find.text('+ ${txt('de', 'listCreate')}');
        await rolleBis(tester, liste, roll);
        gross(liste, 'neue Liste');

        await tester.drag(roll, const Offset(0, 3000));
        await tester.pump(const Duration(milliseconds: 100));
        await rolleBis(tester, textMit(demoEins), roll);
        await oeffneDemoChat(tester);
        gross(zeichen('i'), 'i');
        gross(zeichen('‹').first, 'zurueck');
        expect(tester.getSize(s('frist-knopf')).height, greaterThanOrEqualTo(48));
        // Das Zeichen passt in seinen 30er-Kasten.
        for (final z in ['i', '‹']) {
          expect(tester.getSize(find.text(z).first).height, lessThanOrEqualTo(30), reason: z);
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('neben den Tippflaechen bleibt dem Namen Platz', (tester) async {
      await starteApp(tester, groesse: _klein, sprache: 'de');
      await oeffneDemoChat(tester);
      final name = find
          .descendant(
              of: find.ancestor(of: zeichen('i'), matching: find.byType(Row)).first,
              matching: textMit(demoEins))
          .first;
      final spalte = find.ancestor(of: name, matching: find.byType(Column)).first;
      expect(tester.widget<Text>(name).maxLines, 1);
      // Fuer "ABCD·EFGH" reicht es, und fuer einen Vornamen auch.
      expect(tester.getSize(spalte).width, greaterThan(140));
      expect(tester.getSize(name).width, lessThan(tester.getSize(spalte).width));
    });
  });

  // ═════════════════════════════════════════════ Einstellungen, Start

  testWidgets('EINSTELLUNGEN: NACH "VERBINDUNG PRUEFEN" DIESELBE STELLE', (tester) async {
    await starteApp(tester, groesse: _klein, sprache: 'de');
    await tippeReiter(tester, 'navSet');
    await oeffneGruppe(tester, 'verbindung');
    final zeile = find.text(txt('de', 'connTestRow'));
    await rolleBis(tester, zeile, _seite);
    final vorher = tester.getTopLeft(zeile).dy;
    await tester.tap(zeile);
    await warte(tester);
    expect(zeile, findsNothing);
    await tester.tap(zeichen('‹').first);
    await warte(tester);
    expect(tester.getTopLeft(zeile).dy, moreOrLessEquals(vorher, epsilon: 1));

    // Ueber die Reiter weg und wieder hin: von vorn.
    await zurUebersicht(tester);
    await tippeReiter(tester, 'navChats');
    await tippeReiter(tester, 'navSet');
    imBild(tester, find.text(txt('de', 'settings').toUpperCase()).first);
    expect(tester.getTopLeft(find.byKey(const ValueKey('einst-konto'))).dy, greaterThan(0));
  });

  group('STARTSEITE', () {
    for (final sprache in ['de', 'en']) {
      for (final (groesse, schrift) in const [
        (_klein, 1.0), (_klein, 1.5), (_klein, 2.0), (_klein, 2.8),
        (_mittel, 1.0), (_mittel, 1.5), (_mittel, 2.0), (Size(640, 360), 1.0),
      ]) {
        testWidgets('der Hauptknopf ist zu sehen ${groesse.width.toInt()} x$schrift $sprache',
            (tester) async {
          setzeGroesse(tester, groesse);
          tester.platformDispatcher.textScaleFactorTestValue = schrift;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final st = AppState(FakeMessengerCore())..funk = NahfunkAttrappe();
          addTearDown(st.dispose);
          await tester.runAsync(() async {
            await st.boot();
            await st.setzeEinstellungen(st.einstellungen.copyWith(sprache: sprache));
          });
          await tester.pumpWidget(BitApp(state: st));
          await warte(tester);
          expect(tester.takeException(), isNull);
          imBild(tester, knopf(sprache, 'create'));
          // Der zweite Weg ist entweder auch da oder einen Wisch entfernt.
          final zurueck = knopf(sprache, 'restoreLink');
          await tester.ensureVisible(zurueck);
          await tester.pump(const Duration(milliseconds: 100));
          imBild(tester, zurueck);
          await tester.tap(zurueck);
          await warte(tester);
          expect(knopf(sprache, 'restoreDo'), findsWidgets);
        });
      }
    }
  });

  group('STARTSEITE: SCHEITERT DAS ANLEGEN, SIEHT MAN ES', () {
    for (final (groesse, schrift) in const [
      (_klein, 1.0), (_klein, 1.5), (_klein, 2.0), (_mittel, 1.5), (_mittel, 2.0),
    ]) {
      testWidgets('${groesse.width.toInt()} x$schrift', (tester) async {
        setzeGroesse(tester, groesse);
        tester.platformDispatcher.textScaleFactorTestValue = schrift;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final st = AppState(_StolperKern())..funk = NahfunkAttrappe();
        addTearDown(st.dispose);
        await tester.runAsync(() async {
          await st.boot();
          await st.setzeEinstellungen(st.einstellungen.copyWith(sprache: 'de'));
        });
        await tester.pumpWidget(BitApp(state: st));
        await warte(tester);
        // Auch beim zweiten Versuch.
        for (var versuch = 0; versuch < 2; versuch++) {
          await tester.ensureVisible(knopf('de', 'create'));
          await tester.tap(knopf('de', 'create'));
          await warte(tester);
          final meldung = tester.getRect(find.text(txt('de', 'createFailed')));
          final fuss = s('schritt-1-fuss');
          final unten = fuss.evaluate().isEmpty
              ? groesse.height
              : tester.getTopLeft(fuss).dy;
          expect(meldung.top, greaterThanOrEqualTo(0));
          expect(meldung.bottom, lessThanOrEqualTo(unten), reason: 'verdeckt');
          expect(tester.takeException(), isNull);
        }
      });
    }
  });

  // ═══════════════════════════════════════════════ Dateien im Browser

  group('DATEIEN', () {
    Future<void> kommt(WidgetTester tester, AppState st, AnhangZustand zustand,
        {bool einmal = false,
        bool meine = false,
        String name = 'urlaub.jpg',
        int groesse = 1200000,
        String? kennung}) async {
      final cid = st.offeneUnterhaltung!;
      final id = kennung ?? 'd-${zustand.name}-$einmal';
      final von = meine ? st.meineAdresse : cid;
      (st.core as FakeMessengerCore).simuliereAnhang(
          Message(
              id: id, chatId: cid, senderId: von, text: name,
              kind: MessageKind.anhang, isMine: meine, timestamp: DateTime.now(),
              status: meine ? MessageStatus.sent : MessageStatus.delivered),
          AnhangEintrag(
              messageId: id, chatId: cid, senderId: von, name: name,
              groesse: groesse, zustand: zustand, einmal: einmal));
      await tester.runAsync(() => st.unterhaltungOeffnen(cid));
      await warte(tester);
    }

    testWidgets('IM BROWSER GEHT HOLEN WIE IN DER APP', (tester) async {
      imBrowserFuerTests = true;
      final st = await starteApp(tester, groesse: _mittel, sprache: 'de');
      await tester.runAsync(() => st.setzeEinstellungen(
          st.einstellungen.copyWith(bilderHolen: 'nie')));
      await oeffneDemoChat(tester);
      await kommt(tester, st, AnhangZustand.angekuendigt);
      expect(knopf('de', 'attachGet'), findsOneWidget);
      expect(s('nur-in-der-app-d-angekuendigt-false'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ZU GROSS FUER DEN BROWSER STEHT GLEICH DA, auch bei eigenen', (tester) async {
      imBrowserFuerTests = true;
      final st = await starteApp(tester, groesse: _mittel, sprache: 'de');
      await oeffneDemoChat(tester);
      const riese = AppState.browserHoltHoechstens + 1;
      for (final z in [
        AnhangZustand.angekuendigt, AnhangZustand.laedt, AnhangZustand.gescheitert,
      ]) {
        await kommt(tester, st, z, groesse: riese);
        expect(s('nur-in-der-app-d-${z.name}-false'), findsOneWidget, reason: z.name);
      }
      await kommt(tester, st, AnhangZustand.angekuendigt,
          meine: true, kennung: 'm1', groesse: riese);
      expect(s('nur-in-der-app-m1'), findsOneWidget);
      expect(knopf('de', 'attachGet'), findsNothing);
      expect(knopf('de', 'attachAgain'), findsNothing);
      expect(textMit('0 %'), findsNothing);
      // Einmal: was man selbst verschickt hat, sagt weiter nur das.
      await kommt(tester, st, AnhangZustand.angekuendigt,
          meine: true, einmal: true, kennung: 'm2', groesse: riese);
      expect(s('nur-in-der-app-m2'), findsNothing);
      expect(find.text(txt('de', 'onceSent')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('in der App bleibt "Datei holen"', (tester) async {
      final st = await starteApp(tester, groesse: _mittel, sprache: 'de');
      await tester.runAsync(() => st.setzeEinstellungen(
          st.einstellungen.copyWith(bilderHolen: 'nie')));
      await oeffneDemoChat(tester);
      await kommt(tester, st, AnhangZustand.angekuendigt);
      expect(knopf('de', 'attachGet'), findsOneWidget);
      expect(s('nur-in-der-app-d-angekuendigt-false'), findsNothing);
    });
  });
}
