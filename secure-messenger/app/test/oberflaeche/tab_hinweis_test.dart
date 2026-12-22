// tab_hinweis_test.dart — der Hinweis im zweiten Browser-Tab: was er sagt, was
// "Hier benutzen" ausloest, und dass er ueberall hineinpasst.

import 'package:bitdm/core/browser/tab_waechter.dart';
import 'package:bitdm/core/einladung_eingang.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/oberflaeche/tab_hinweis.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ein Platz, den ein anderer Tab hat und auf Bitte hergibt.
class _Besetzt implements TabPlatz {
  var frei = false;
  @override
  void Function()? beiVerlust;
  @override
  Future<bool> nimm({bool mitGewalt = false}) async => frei || mitGewalt;
  @override
  void gibFrei() {}
}

class _Funk implements TabFunk {
  final gesendet = <Map<String, String>>[];
  late void Function(Map<String, String>) hoert;
  @override
  void sende(Map<String, String> n) => gesendet.add(n);
  @override
  void horche(void Function(Map<String, String>) b) => hoert = b;
}

String de(String k) => textFuer('de', 'n_webtabs.$k');

void main() {
  late _Besetzt platz;
  late _Funk funk;
  late Einladungseingang einladungen;
  late bool nurDort;
  late TabWaechter tabs;

  setUp(() {
    platz = _Besetzt();
    funk = _Funk();
    einladungen = Einladungseingang();
    nurDort = false;
    tabs = TabWaechter(
      platz: platz,
      funk: funk,
      neuLaden: () {},
      liesNurDort: () => nurDort,
    );
  });

  Future<void> zeige(WidgetTester tester, {String sprache = 'de'}) async {
    tester.platformDispatcher.localeTestValue = Locale(sprache);
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    await tabs.starte();
    await tester.pumpWidget(TabHinweisApp(tabs: tabs, einladungen: einladungen));
    await tester.pump();
  }

  bool bat() => funk.gesendet.any((n) => n['art'] == 'gibAb');

  testWidgets('sagt, was los ist, und "Hier benutzen" bittet den anderen Tab',
      (tester) async {
    await zeige(tester);
    expect(find.text('BitDM ist schon in einem anderen Tab offen'), findsOneWidget);
    expect(find.byKey(const ValueKey('tab-link')), findsNothing);
    expect(find.byKey(const ValueKey('tab-ohne-passwort')), findsNothing);

    await tester.tap(find.text('Hier benutzen'));
    await tester.pump();
    expect(bat(), isTrue);
    expect(find.text(de('tabMoment')), findsOneWidget);
    platz.frei = true;
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(tabs.arbeitet, isTrue);
    tabs.dispose();
  });

  testWidgets('auch Flutters eigene Worte sind Deutsch', (tester) async {
    await zeige(tester);
    expect(
        MaterialLocalizations.of(tester.element(find.byType(Scaffold)))
            .alertDialogLabel,
        'Benachrichtigung');
    tabs.dispose();
  });

  testWidgets('ohne App-Passwort: Warnung und eine Rueckfrage davor', (tester) async {
    nurDort = true;
    await zeige(tester);
    expect(find.text(de('tabOhnePasswort')), findsOneWidget);
    await tester.tap(find.text(de('tabTrotzdem')));
    await tester.pumpAndSettle();
    expect(find.text(de('tabFrageText')), findsOneWidget);
    await tester.tap(find.text(de('tabFrageNein')));
    await tester.pumpAndSettle();
    expect(bat(), isFalse);

    await tester.tap(find.text(de('tabTrotzdem')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tab-frage-ja')));
    await tester.pumpAndSettle();
    expect(bat(), isTrue);
    platz.frei = true;
    await tester.pump(const Duration(seconds: 1));
    tabs.dispose();
  });

  // Nebenan gerade eine Identitaet ohne App-Passwort angelegt, hierher
  // gewechselt und gleich gedrueckt: der Hinweis weiss davon noch nichts.
  testWidgets('die Rueckfrage kommt auch, wenn der Hinweis noch veraltet ist',
      (tester) async {
    await zeige(tester);
    nurDort = true;
    await tester.tap(find.text('Hier benutzen'));
    await tester.pumpAndSettle();
    expect(find.text(de('tabFrageText')), findsOneWidget);
    expect(bat(), isFalse);
    tabs.dispose();
  });

  testWidgets('sagt, wo der Einladungslink geblieben ist', (tester) async {
    einladungen.nimmId('abcdefghijklmnopqrstuvwxyz0123456789');
    await zeige(tester);
    expect(find.text(de('tabLinkHier')), findsOneWidget);
    funk.hoert({'art': 'einladungDa'});
    await tester.pump();
    expect(find.text(de('tabLinkDort')), findsOneWidget);
    tabs.dispose();
  });

  for (final sprache in ['de', 'en']) {
    for (final groesse in const [Size(360, 640), Size(411, 891), Size(1280, 800)]) {
      for (final schrift in [1.0, 1.5, 2.0]) {
        testWidgets('passt hinein: $sprache $groesse Schrift $schrift', (tester) async {
          tester.view.physicalSize = groesse;
          tester.view.devicePixelRatio = 1;
          tester.platformDispatcher.textScaleFactorTestValue = schrift;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          nurDort = true;
          einladungen.nimmId('abcdefghijklmnopqrstuvwxyz0123456789');
          await zeige(tester, sprache: sprache);
          expect(find.text(textFuer(sprache, 'n_webtabs.tabTitel')), findsOneWidget);
          await tester.ensureVisible(find.byKey(const ValueKey('tab-hier')));
          await tester.pump();
          await tester.tap(find.byKey(const ValueKey('tab-hier')));
          await tester.pumpAndSettle();
          expect(find.byKey(const ValueKey('tab-frage-ja')), findsOneWidget);
          expect(tester.takeException(), isNull);
          tabs.dispose();
        });
      }
    }
  }
}
