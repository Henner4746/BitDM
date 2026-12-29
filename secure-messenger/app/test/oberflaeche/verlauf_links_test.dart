// verlauf_links_test.dart — ein Link in einer Nachricht: antippen, sehen, wohin
// es geht, und erst dann hinaus.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/einladung.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/webseite.dart';
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/verlauf_hilfe.dart';
import '../support/zeichen_finder.dart';

void main() {
  late VerlaufKern kern;
  late AppState st;
  late List<Uri> geoeffnet;
  var browserDa = true;

  setUp(() {
    meldeFensterkanal();
    kern = VerlaufKern();
    st = AppState(kern)..funk = FunkAttrappe();
    geoeffnet = [];
    browserDa = true;
    Webseite.attrappe = (ziel) async {
      geoeffnet.add(ziel);
      return browserDa;
    };
  });

  tearDown(() {
    Webseite.attrappe = null;
    raeumeFensterkanal();
    st.dispose();
  });

  final frage = find.byKey(const ValueKey('link-frage'));
  final oeffnen = find.byKey(const ValueKey('link-oeffnen'));
  String seite(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const ValueKey('link-seite'))).data!;

  Future<void> zeige(WidgetTester tester, String text) async {
    await bisZumPartner(tester, st, kern);
    kern.verlauf.add(kern.baue(text, id: 'l'));
    await oeffnePartner(tester);
  }

  testWidgets('ERST FRAGEN, DANN IM BROWSER — UND VORHER NICHTS', (tester) async {
    const link = 'https://a.example/artikel?id=7';
    await zeige(tester, 'Lies mal $link.');
    expect(geoeffnet, isEmpty);
    await tester.tapOnText(find.textRange.ofSubstring(link));
    await warte(tester);
    expect(frage, findsOneWidget);
    expect(seite(tester), 'a.example');
    expect(tester.widget<Text>(find.byKey(const ValueKey('link-ganz'))).data, link);
    expect(geoeffnet, isEmpty, reason: 'geoeffnet, bevor jemand zustimmte');

    await tester.tap(find.text('Cancel'));
    await warte(tester);
    expect(geoeffnet, isEmpty);

    await tester.tapOnText(find.textRange.ofSubstring(link));
    await warte(tester);
    await tester.tap(oeffnen);
    await warte(tester);
    expect(geoeffnet.map((u) => '$u'), [link]);
    expect(frage, findsNothing);
  });

  testWidgets('GETARNT: DIE ECHTE SEITE STEHT DA UND EINE WARNUNG', (tester) async {
    await zeige(tester,
        'eins https://bank.example@boese.example/login zwei https://\u0430pple.com drei http://offen.example');
    await tester.tapOnText(find.textRange.ofSubstring('bank.example'));
    await warte(tester);
    expect(seite(tester), 'boese.example');
    expect(find.textContaining('pretends to be another site'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await warte(tester);

    await tester.tapOnText(find.textRange.ofSubstring('pple.com'));
    await warte(tester);
    expect(seite(tester), 'xn--pple-43d.com');
    expect(find.textContaining('unusual letters'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await warte(tester);

    await tester.tapOnText(find.textRange.ofSubstring('offen.example'));
    await warte(tester);
    expect(find.textContaining('not encrypted'), findsOneWidget);
    expect(find.textContaining('Careful'), findsNothing);
  });

  testWidgets('OHNE BROWSER GIBT ES EINEN SATZ, UND KOPIEREN GEHT IMMER', (tester) async {
    String? ablage;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform,
        (ruf) async {
      if (ruf.method == 'Clipboard.setData') {
        ablage = (ruf.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    browserDa = false;
    await zeige(tester, 'https://a.example/x');
    await tester.tapOnText(find.textRange.ofSubstring('https://a.example/x'));
    await warte(tester);
    await tester.tap(oeffnen);
    await warte(tester);
    expect(find.textContaining('No browser opened'), findsOneWidget);
    // In "Material" steht der Satz ueber der Schreibzeile, also ueber der letzten Nachricht.
    if (inMaterial) await tester.pump(const Duration(seconds: 5));
    await warte(tester);

    await tester.tapOnText(find.textRange.ofSubstring('https://a.example/x'));
    await warte(tester);
    await tester.tap(find.byKey(const ValueKey('link-kopieren')));
    await warte(tester);
    expect(ablage, 'https://a.example/x');
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('EINE EINLADUNG GEHT IN "KONTAKT HINZUFUEGEN" AUF, NICHT IM BROWSER',
      (tester) async {
    await bisZumPartner(tester, st, kern);
    // Jemand, der noch kein Kontakt ist: bei einem Kontakt geht der Chat auf
    // (einladungslink_test.dart).
    final fremd = kern.partner!.replaceFirst('alice', 'berta');
    expect(fremd, isNot(kern.partner));
    final link = einladungsLink(fremd);
    kern.verlauf.add(kern.baue('Hier: $link', id: 'l'));
    await oeffnePartner(tester);
    await tester.tapOnText(find.textRange.ofSubstring('bitdm.net/add'));
    await warte(tester);
    expect(frage, findsNothing);
    expect(geoeffnet, isEmpty);
    final felder = tester
        .widgetList<EditableText>(find.byType(EditableText))
        .map((f) => f.controller.text.replaceAll('-', '').toLowerCase());
    expect(felder, contains(fremd.toLowerCase()));
  });

  testWidgets('AUCH UEBER DAS MENUE — ABER NICHT, WAS UNTER EINEM SPOILER STEHT',
      (tester) async {
    await zeige(tester, 'https://a.example/x ||https://geheim.example||');
    await tester.longPressAt(tester.getTopLeft(
            find.byWidgetPredicate((w) => w is Text && w.textSpan != null).last) +
        const Offset(4, 8));
    await warte(tester);
    expect(find.text('Open link: a.example'), findsOneWidget);
    expect(find.textContaining('Open link'), findsOneWidget);
    await tester.tap(find.text('Open link: a.example'));
    await warte(tester);
    expect(seite(tester), 'a.example');
  });

  group('ES LAEUFT NICHTS UEBER', () {
    for (final groesse in const [Size(360, 640), Size(411, 891), Size(1280, 800)]) {
      for (final schrift in const [1.0, 1.5, 2.0]) {
        testWidgets('${groesse.width.toInt()}x${groesse.height.toInt()}, Schrift $schrift',
            (tester) async {
          final lang = 'http://bank.example@${'\u0430bc' * 12}.example/${'pfad/' * 40}';
          await bisZumPartner(tester, st, kern);
          stelleGroesse(tester, groesse, schrift: schrift);
          kern.verlauf
            ..add(kern.baue('blieb liegen',
                id: 'g', eigene: true, status: MessageStatus.failed))
            ..add(kern.baue('Schau: $lang', id: 'l'));
          st.ungelesen[kern.partner!] = 1;
          await oeffnePartner(tester);
          expect(find.byKey(const ValueKey('neue-linie')), findsOneWidget);
          for (final sprache in const ['en', 'de']) {
            await st.setzeEinstellungen(st.einstellungen.copyWith(sprache: sprache));
            await warte(tester);
            final span = tester
                .widgetList<Text>(find.byType(Text))
                .map((w) => w.textSpan)
                .whereType<TextSpan>()
                .expand((s) => (s.children ?? const []).whereType<TextSpan>())
                .firstWhere((s) => s.recognizer != null);
            expect(span.text, lang);
            (span.recognizer! as dynamic).onTap();
            await warte(tester);
            expect(frage, findsOneWidget);
            await tester.ensureVisible(find.byKey(const ValueKey('link-ganz')));
            await tester.pump();
            expect(tester.takeException(), isNull);
            await tester.tap(find.text(sprache == 'en' ? 'Cancel' : 'Abbrechen'));
            await warte(tester);
          }
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
