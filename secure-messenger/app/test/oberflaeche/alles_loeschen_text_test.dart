// alles_loeschen_text_test.dart — "Alles loeschen" sagt, was weg ist und was
// zurueckkommt.
//
// DER FEHLER, DEN DAS ABFAENGT (Nachttest vom 22.12.2026): vor dem Loeschen
// stand "Es gibt keine Wiederherstellung", danach "Die alte Identitaet ist
// nicht wiederherstellbar". Mit den zwoelf Woertern kommt sie aber zurueck.
// Und dass die Wallet mitgeht, deren Geld ohne EIGENE Woerter verloren ist,
// stand nirgends.

import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/texte/alle.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/n_dialoge_hilfe.dart';
import '../support/n_notfall_hilfe.dart';

void main() {
  test('KEIN TEXT BEHAUPTET MEHR, DIE IDENTITAET SEI UNWIEDERBRINGLICH', () {
    for (final (sprache, woerter) in [('de', RegExp('(12|zwölf) Wörter')), ('en', RegExp('(12|twelve) words'))]) {
      expect(textFuer(sprache, 'panicBody'), matches(woerter));
      expect(textFuer(sprache, 'wiped'), matches(woerter));
      for (final s in ['panicSub', 'panicBody', 'wiped']) {
        expect(textFuer(sprache, s),
            isNot(matches('no recovery|cannot be recovered|irreversibl|keine Wiederherstellung|nicht wiederherstellbar|unwiderruflich')));
      }
    }
    expect(zusatzTexte, isNotEmpty);
  });

  for (final (groesse, plattform) in [
    (const Size(360, 640), TargetPlatform.android),
    (const Size(411, 891), TargetPlatform.android),
    (const Size(1280, 800), TargetPlatform.windows),
  ]) {
    for (final sprache in ['en', 'de']) {
      for (final schrift in [1.0, 1.5, 2.0]) {
        aufPlattform(
            'DIE WALLET STEHT DABEI, DIE KNOEPFE BLEIBEN DA '
            '(${groesse.width.toInt()}, $sprache, Schrift $schrift)', (tester) => ohneChatliste(() async {
          final st = await starteApp(tester,
              sprache: sprache,
              groesse: groesse.width < 700 ? const Size(411, 891) : groesse);
          await tester.tap(find.text(textFuer(sprache, 'navSet').toUpperCase()).last);
          await warte(tester);
          final zeile = find.text(textFuer(sprache, 'panic'));
          await tester.ensureVisible(zeile);
          await warte(tester, 1);
          // Im Test gibt es keinen Ordner fuer die Wallet; das zaehlte als
          // "da liegt vielleicht eine".
          st.walletUnlesbar = false;
          await tester.tap(zeile);
          await warte(tester);
          final wallet = find.text(textFuer(sprache, 'n_notfall.walletGehtMit'));
          expect(find.text(textFuer(sprache, 'panicBody')), findsOneWidget);
          expect(wallet, findsNothing, reason: 'ohne Wallet kein Wort davon');

          await tester.tap(find.text(textFuer(sprache, 'cancel').toUpperCase()).last);
          await warte(tester);

          // Auch eine Wallet, die sich nicht lesen laesst, ist eine.
          setzeGroesse(tester, groesse);
          await stelleSchrift(tester, schrift);
          // Kommt weiter oben noch etwas dazu, rutscht die Zeile wieder weg.
          for (var i = 0; i < 20; i++) {
            await tester.ensureVisible(zeile);
            await warte(tester, 1);
            if (zeile.hitTestable().evaluate().isNotEmpty) break;
          }
          // Erst jetzt: die Suche beim Start setzt den Wert sonst unter Last
          // noch einmal zurueck.
          st.walletUnlesbar = true;
          await tester.tap(zeile);
          await warte(tester);
          expect(wallet, findsOneWidget);
          final weg = find.text(textFuer(sprache, 'delete').toUpperCase()).last;
          expect(weg.hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull);
          await tester.tap(find.text(textFuer(sprache, 'cancel').toUpperCase()).last);
          await warte(tester);
          expect(st.hatIdentitaet, isTrue);
        }), plattform: plattform);
      }
    }
  }
}
