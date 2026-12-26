// glas_browser_test.dart — das Thema "Glas" im Browser, am Handy und im breiten Fenster
// (Funktionstest vom 25.12.2026).

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/browser/im_browser.dart';
import 'package:bitdm/core/glas.dart';
import 'package:bitdm/core/lock/key_vault.dart' show KeySlot, UnlockFactorKind;
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/oberflaeche/apple_stil.dart' show liquidGlassId;
import 'package:bitdm/oberflaeche/apple_teile.dart' show GlasTafel;
import 'package:bitdm/oberflaeche/glas_eigen.dart';
import 'package:bitdm/oberflaeche/glas_guete.dart';
import 'package:bitdm/oberflaeche/glas_schrift.dart';
import 'package:bitdm/themen.dart' show EntschluesselnderText;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kSecondaryMouseButton;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';
import '../support/n_dialoge_hilfe.dart';

String en(String k) => textFuer('en', k);

const _breit = Size(1280, 860), _schmal = Size(390, 844);

void imGlas(String name, Future<void> Function(WidgetTester tester, AppState st) koerper,
    {Size groesse = _breit}) {
  testWidgets(name, (tester) async {
    Glas.instanz = Glas();
    GlasGuete.nimm('');
    GlasGuete.stufe.value = GlasStufe.brechend;
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    imBrowserFuerTests = true;
    try {
      await tester.runAsync(() async {
        await EigeneGlasEbene.lade();
        await GlasSchriften.lade();
      });
      Glas.instanz.stand.value = const GlasStand(moeglich: true, eigen: true, buendig: true);
      final st = await starteApp(tester, groesse: groesse);
      await tester
          .runAsync(() => st.setzeEinstellungen(st.einstellungen.copyWith(thema: liquidGlassId)));
      await warte(tester);
      await koerper(tester, st);
    } finally {
      GlasGuete.halt();
      Glas.instanz = Glas();
      imBrowserFuerTests = null;
      debugDefaultTargetPlatformOverride = null;
    }
  });
}

void main() {
  for (final groesse in [_schmal, _breit]) {
    imGlas('MIT ANTWORTLEISTE liegt im Vorlesebaum alles dort, wo es zu sehen ist: $groesse',
        groesse: groesse, (tester, st) async {
      final griff = tester.ensureSemantics();
      await oeffneDemoChat(tester);
      // Ein Verlauf, der hoeher ist als das Fenster: nur dann blieb die Leiste liegen.
      await tester.runAsync(() async {
        for (var i = 0; i < 30; i++) {
          st.haengeAn(await st.core.sendMessage(
              demoId(st, demoEins), i == 28 ? 'worauf man antwortet' : 'Zeile $i'));
        }
        await st.ladeSterne();
      });
      await warte(tester);

      /// Wo die Vorlesehilfe es sucht, in Punkten des Fensters.
      Rect imBaum(Finder was) {
        final k = tester.getSemantics(was);
        var r = k.rect;
        for (SemanticsNode? n = k; n != null; n = n.parent) {
          if (n.transform case final t?) r = MatrixUtils.transformRect(t, r);
        }
        return r;
      }

      final plus = find.byKey(const ValueKey('plus-knopf'));
      void stimmt(String wann) {
        for (final was in [schreibzeile, plus]) {
          if (was.evaluate().isEmpty) continue;
          expect((imBaum(was).center - tester.getRect(was).center).dy.abs(), lessThan(3),
              reason: '$wann: im Baum ${imBaum(was)}, im Bild ${tester.getRect(was)}');
        }
      }

      stimmt('vorher');
      await tester.tap(find.textContaining('worauf man antwortet', findRichText: true).last,
          buttons: kSecondaryMouseButton);
      await warte(tester);
      await tester.tap(find.text(en('reply')));
      // Bild fuer Bild: die Leiste kommt, waehrend das Menue noch ausblendet.
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      stimmt('gleich nach dem Menue');
      await warte(tester);
      expect(find.textContaining(RegExp(en('replyTo'), caseSensitive: false)), findsWidgets);
      stimmt('mit Leiste');
      griff.dispose();
    });
  }

  imGlas('EINE EINTREFFENDE NACHRICHT ENTSCHLUESSELT SICH, und die Blase bleibt gleich gross',
      (tester, st) async {
    expect(st.einstellungen.entschluesseln, isTrue, reason: 'Voraussetzung');
    await oeffneDemoChat(tester);
    final effekt = find.byType(EntschluesselnderText);
    // Der Entwurfskern antwortet nach 1,1 s.
    await tester.runAsync(() => st.core.sendMessage(demoId(st, demoEins), 'Hallo'));
    for (var i = 0; i < 40 && effekt.evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(effekt, findsOneWidget);
    final salat = find.descendant(of: effekt, matching: find.byType(Text)).last;
    expect(tester.widget<Text>(salat).data, isNot('Understood.'));
    final gross = tester.getSize(effekt);
    // Er laeuft auf der echten Uhr.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1500)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('Understood.'), findsWidgets);
    if (effekt.evaluate().isNotEmpty) expect(tester.getSize(effekt), gross);
  });

  imGlas('ZUGRIFF: was der Browser zum Speicher sagte, klebt nicht am Rand', (tester, st) async {
    speicherZusage.value = false;
    addTearDown(() => speicherZusage.value = null);
    st.faktoren = [
      KeySlot(
          id: 'eins',
          kind: UnlockFactorKind.passphrase,
          label: 'Passwort',
          createdAt: 1000,
          nonce: Uint8List(12),
          cipherText: Uint8List(16),
          mac: Uint8List(16)),
    ];
    await tester.tap(find.byKey(const ValueKey('reiter-set')));
    await warte(tester);
    await oeffneGruppe(tester, 'sperre');
    final satz = find.text(en('n_browser.speicherNein'), skipOffstage: false);
    await tester.ensureVisible(satz);
    await warte(tester);
    expect(
        tester.getTopLeft(satz).dx -
            tester.getTopLeft(find.byKey(const ValueKey('speicher-zusage'))).dx,
        12,
        reason: 'wie alles andere in der Karte');
  });

  imGlas('VERTEILERLISTE: ueber dem Namen ist so viel Platz wie an der Seite', (tester, st) async {
    await tester.runAsync(
        () => st.legeVerteilerAn('Drei', [demoId(st, demoEins), demoId(st, demoZwei)]));
    await warte(tester);
    await tester.tap(find.byKey(ValueKey('verteiler-${st.verteiler.single.id}')));
    await warte(tester);
    final tafel = tester.getRect(find
        .ancestor(of: find.byKey(const ValueKey('verteiler-text')), matching: find.byType(GlasTafel))
        .first);
    final name = tester.getRect(find.text('Drei').last);
    expect(name.left - tafel.left, closeTo(20, 1));
    expect(name.top - tafel.top, greaterThanOrEqualTo(18));
  });
}
