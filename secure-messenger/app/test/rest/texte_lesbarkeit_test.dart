// texte_lesbarkeit_test.dart — gelesen ist nicht nur eine Farbe, "Zugriff"
// bricht bei grosser Schrift keine Woerter, und die Texte sagen, was gilt
// (Nachttest vom 22.12.2026).

import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/lesbar.dart';
import 'package:bitdm/texte/n_rest.dart';
import 'package:bitdm/themen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../meldungen/hilfen.dart';

import '../support/einst.dart';

void main() {
  late Aufbau a;
  setUp(() async => a = await Aufbau.neu());
  tearDown(() => a.raeumeAuf());

  Future<void> warte(WidgetTester t, [int runden = 4]) async {
    for (var i = 0; i < runden; i++) {
      await t.runAsync(() => ruhig(20));
      await t.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> starte(WidgetTester t,
      {Size groesse = const Size(420, 1800), double schrift = 1, String sprache = 'en'}) async {
    await t.binding.setSurfaceSize(groesse);
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.runAsync(() => a.st.boot());
    await t.runAsync(() =>
        a.st.setzeEinstellungen(a.st.einstellungen.copyWith(sprache: sprache)));
    await t.pumpWidget(MediaQuery(
        data: MediaQueryData(size: groesse, textScaler: TextScaler.linear(schrift)),
        child: BitApp(state: a.st)));
    await warte(t);
  }

  test('beide Sprachen haben dieselben Texte', () {
    expect(texteNRest['de']!.keys.toSet(), texteNRest['en']!.keys.toSet());
    for (final s in texteNRest.values) {
      for (final e in s.entries) {
        expect(e.value.trim(), isNotEmpty, reason: e.key);
        expect(e.value, isNot(matches(RegExp('Telefon|phone', caseSensitive: false))),
            reason: e.key);
      }
    }
  });

  testWidgets('GELESEN steht in einem Feld, zugestellt nicht; beides mit Namen',
      (t) async {
    await starte(t);
    final id = a.st.aktiveKontakte.firstWhere((k) => !a.st.istNotizen(k.id)).id;
    await t.tap(find.byKey(ValueKey('chat-$id')));
    await warte(t);
    final m = await t.runAsync(() => a.kern.sendMessage(id, 'Gelesen?')) as Message;
    final vorher = [...a.st.verlaeufe[id]!.where((x) => x.id != m.id)];
    final feld = find.byKey(ValueKey('gelesen-${m.id}'));
    Future<void> stand(MessageStatus s) async {
      a.st.verlaeufe[id] = [...vorher, m.copyWith(status: s)];
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      a.st.notifyListeners();
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
    }

    await stand(MessageStatus.delivered);
    expect(feld, findsNothing);
    expect(find.bySemanticsLabel(RegExp('Delivered')), findsWidgets);
    await stand(MessageStatus.read);
    expect(feld, findsOneWidget, reason: 'nur die Farbe unterschied gelesen von zugestellt');
    await t.pump(const Duration(seconds: 3));
  });

  test('die Haken im Feld sind in jedem Thema zu lesen', () {
    for (final thema in bauThemen()) {
      final q = lesbarePalette(thema.pal);
      expect(kontrastVerhaeltnis(q.accLight, q.bg), greaterThan(3.0), reason: thema.id);
    }
  });

  for (final sprache in ['de', 'en']) {
    testWidgets('ZUGRIFF BEI GROSSER SCHRIFT: kein Wort bricht mittendurch ($sprache)',
        (t) async {
      await starte(t, groesse: const Size(360, 3600), schrift: 2, sprache: sprache);
      // Links in den Reiter: auf seiner Mitte liegt bei 360 Pixeln der
      // Entwicklerknopf, den es nur im Debug-Bau gibt.
      await t.tapAt(t.getTopLeft(
              find.text(textFuer(sprache, 'settings').toUpperCase())) +
          const Offset(4, 6));
      await warte(t);
      await oeffneGruppe(t, 'sperre');
      for (final z in ['pw', 'devpin']) {
        final f = find.text(textFuer(sprache, z)).first;
        await t.ensureVisible(f);
        // So breit wie das laengste Wort muss die Zeile mindestens sein.
        final absatz = t.renderObject<RenderBox>(f);
        final text = t.widget<Text>(f);
        final laengstes = text.data!.split(' ').reduce((x, y) => x.length >= y.length ? x : y);
        final maler = TextPainter(
            text: TextSpan(text: laengstes, style: text.style),
            textScaler: const TextScaler.linear(2),
            textDirection: TextDirection.ltr)
          ..layout();
        final platz = absatz.constraints.maxWidth;
        // Die Testschrift ist fast doppelt so breit wie die echte.
        expect(platz, greaterThanOrEqualTo(maler.width * 0.6),
            reason: '$z: "$laengstes"');
      }
      expect(t.takeException(), isNull);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  }

  testWidgets('"oeffnet ohne Rueckfrage" steht nur da, solange es stimmt', (t) async {
    await starte(t);
    await t.tap(find.text('SETTINGS'));
    await warte(t);
    await oeffneGruppe(t, 'sperre');
    expect(find.text(textFuer('en', 'minOne')), findsOneWidget);
    await t.runAsync(() => a.st.fuegePasswortHinzu('Kupfer-Regen-Turm-Zaun-9042'));
    await warte(t);
    expect(a.st.faktoren, isNotEmpty);
    expect(find.text(textFuer('en', 'minOne')), findsNothing);
  });

  test('Loeschen: die Woerter bringen die Identitaet zurueck, das steht da', () {
    for (final s in ['de', 'en']) {
      expect(textFuer(s, 'panicBody'), contains('12'));
      expect('${textFuer(s, 'panicBody')} ${textFuer(s, 'wiped')} ${textFuer(s, 'panicSub')}',
          isNot(matches(RegExp('unwiderruflich|irrevers|keine Wiederherst|no recovery|cannot be'))));
      expect(textFuer(s, 'idNote'), isNot(contains('›')));
    }
  });

  testWidgets('am Handy verspricht die Hilfe keine Tastenkuerzel', (t) async {
    await starte(t);
    await t.tap(find.text('SETTINGS'));
    await warte(t);
    final zeile = find.byKey(const ValueKey('hilfe-zeile'));
    expect(find.descendant(of: zeile, matching: find.textContaining('shortcuts')),
        defaultTargetPlatform == TargetPlatform.android ? findsNothing : findsOneWidget);
  }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.linux}));
}
