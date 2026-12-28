// m3_blaetter_test.dart — das Thema "Material" auf den uebrigen Bildschirmen: Chat-Info, Gruppe,
// Mitglied, "Kontakt hinzufügen", Einladen, Dialoge mit Feldern und die Wallet.
//
// GEPRUEFT WIRD, WAS EIN BILD NICHT ZEIGT: dass nichts ueberlaeuft, dass man alles trifft und lesen
// kann, und dass Zurueck nichts Getipptes wegwirft. Die Bilder macht
// test_manuell/material2_bilder_test.dart.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/wallet/adresse.dart';
import 'package:bitdm/core/wallet/wallet_ablage.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/oberflaeche/m3_schwarz.dart';
import 'package:bitdm/oberflaeche/m3_teile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/esplora_attrappe.dart';
import '../support/m3_buehne.dart';

void main() {
  Finder s(String key) => find.byKey(ValueKey(key));

  /// Tippt auf [f], und rollt vorher dorthin, auch wo die Liste es noch nicht gebaut hat.
  Future<void> tippe(WidgetTester tester, Finder f, {int runden = 4}) async {
    final g = tester.view.physicalSize;
    final liste = find.byKey(const PageStorageKey('m3-chatliste'));
    for (var i = 0; i < 160 && f.evaluate().isEmpty; i++) {
      // Die Chatliste steht auf breiten Schirmen links, eine Seite in der Mitte oder rechts.
      final wo = i.isEven && liste.evaluate().isNotEmpty
          ? tester.getCenter(liste)
          : Offset(g.width * .6, g.height * .7);
      await tester.dragFrom(wo, const Offset(0, -100));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(f, findsWidgets);
    await Scrollable.ensureVisible(tester.element(f.last), alignment: .5);
    await tester.pump();
    await tester.tap(f.last);
    await warteM3(tester, runden);
  }

  Future<void> zurueck(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await warteM3(tester, 4);
  }

  /// Einmal durch alles. [pruefe] bekommt nach jedem Schritt seinen Namen.
  Future<void> rundgang(WidgetTester tester, AppState st, String ben, Future<void> Function(String) pruefe) async {
    st.walletAblage = SpeicherWalletAblage();
    /// Aus dem Chat zurueck. Wo die Liste daneben steht, ist nichts zu tun.
    Future<void> zurListe() async {
      if (find.byKey(const PageStorageKey('m3-chatliste')).hitTestable().evaluate().isEmpty) await zurueck(tester);
    }

    await tippe(tester, s('chat-$ben'));
    await tippe(tester, s('info-knopf'));
    await pruefe('Chat-Info');
    // An den Anfang der Gruppe: ein Knopf, den der Rand oben halb abschneidet, ist zu klein, ohne dass
    // etwas falsch waere.
    await Scrollable.ensureVisible(tester.element(find.text('Prüfnummer').first), alignment: 0);
    await warteM3(tester, 2);
    await pruefe('Prüfnummer');
    await tester.drag(s('blatt-lauf'), const Offset(0, -4000));
    await warteM3(tester, 2);
    expect(tester.takeException(), isNull, reason: 'Chat-Info unten');
    await tippe(tester, s('blatt-schliessen'));
    expect(s('blatt-lauf'), findsNothing);
    await tippe(tester, s('plus-knopf'));
    await tippe(tester, find.text('Neue Umfrage'));
    await pruefe('Umfrage');
    await zurueck(tester);
    await tippe(tester, s('plus-knopf'));
    await tippe(tester, find.text('Zahlung anfordern'));
    await pruefe('Zahlung anfordern');
    await zurueck(tester);
    await zurListe();

    await tippe(tester, s('chat-${st.gruppen.first.id}'));
    await tippe(tester, s('info-knopf'));
    await pruefe('Gruppe');
    await tippe(tester, s('mitglied-$ben'));
    await pruefe('Mitglied');
    await zurueck(tester);
    await zurueck(tester);
    await zurListe();

    await tippe(tester, s('gruppe-neu'));
    await pruefe('Neue Gruppe');
    await zurueck(tester);

    await tippe(tester, s('reiter-id'));
    await pruefe('Meine ID');
    await tippe(tester, s('freund-einladen'));
    await pruefe('Einladen');
    await zurueck(tester);

    await tippe(tester, s('reiter-set'));
    await tippe(tester, s('wallet-zeile'));
    await pruefe('Wallet anlegen');
    await tippe(tester, s('wallet-wahl-${BitcoinNetz.mainnet.code}'));
    await pruefe('Wallet mit echtem Geld');
  }

  group('NICHTS LAEUFT UEBER', () {
    for (final (groesse, skala) in const [
      (Size(320, 568), 1.0), (Size(320, 568), 2.0), (Size(360, 800), 2.0), (Size(800, 360), 1.0),
      (Size(800, 360), 2.0), (Size(1280, 800), 1.0),
    ]) {
      testWidgets('${groesse.width.round()}x${groesse.height.round()}, Schrift ${(skala * 100).round()} %', (tester) async {
        await aufDerM3Buehne(tester, groesse: groesse, skala: skala, (st, ben) async {
          await rundgang(tester, st, ben, (wo) async => expect(tester.takeException(), isNull, reason: wo));
        });
      });
    }
  });

  for (final dunkel in [false, true]) {
    testWidgets('MAN TRIFFT UND LIEST ALLES (${dunkel ? 'dunkel' : 'hell'}), und alles hat einen Namen', (tester) async {
      final handle = tester.ensureSemantics();
      await aufDerM3Buehne(tester, dunkel: dunkel, (st, ben) async {
        await rundgang(tester, st, ben, (wo) async {
          await expectLater(tester, meetsGuideline(androidTapTargetGuideline), reason: wo);
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline), reason: wo);
          // NICHT UNTER WINDOWS: die Pruefung zaehlt Bildpunkte, und dort trifft sie bei kurzen Worten
          // auf halben Zeilen nur die weichen Raender der Buchstaben (gemessen 2,1 statt rund 9).
          if (!Platform.isWindows) {
            await expectLater(tester, meetsGuideline(textContrastGuideline), reason: wo);
          }
        });
      });
      handle.dispose();
    });
  }

  testWidgets('EIN FORMULAR FUELLT DAS TELEFON BIS UNTER DIE UHR, auf dem Tablet ist es ein Fenster', (tester) async {
    for (final (groesse, voll) in const [(Size(412, 915), true), (Size(800, 1280), false)]) {
      await aufDerM3Buehne(tester, groesse: groesse, (st, ben) async {
        await tippe(tester, s('gruppe-neu'));
        final flaeche = tester.getRect(
            find.descendant(of: s('eingabe-dialog'), matching: find.byType(Material)).first);
        expect(flaeche == Offset.zero & groesse, voll, reason: '$groesse: $flaeche');
      });
    }
  });

  testWidgets('ZURUECK UND DAS X FRAGEN NACH, sobald etwas getippt ist', (tester) async {
    await aufDerM3Buehne(tester, (st, ben) async {
      await tippe(tester, s('gruppe-neu'));
      await tester.enterText(
          find.descendant(of: s('eingabe-dialog'), matching: find.byType(TextField)).first, 'Radtour');
      await tester.pump();
      for (final weg in [() => zurueck(tester), () => tippe(tester, s('eingabe-zu'))]) {
        await weg();
        expect(s('eingabe-verwerfen'), findsOneWidget);
        await zurueck(tester);
        expect(find.text('Radtour'), findsOneWidget);
      }
      await tippe(tester, s('eingabe-zu'));
      await tippe(tester, s('eingabe-verwerfen'));
      expect(s('eingabe-dialog'), findsNothing);
    });
  });

  testWidgets('DER KLEINE NAME IM FELD IST 12 PUNKT GROSS, nicht 9', (tester) async {
    await aufDerM3Buehne(tester, (st, ben) async {
      await tippe(tester, s('gruppe-neu'));
      final feld = find.descendant(of: s('eingabe-dialog'), matching: find.byType(TextField)).first;
      await tester.enterText(feld, 'Radtour');
      await warteM3(tester, 2);
      final name = find.descendant(of: feld, matching: find.text('Name der Gruppe')).first;
      final wort = tester.renderObject<RenderBox>(name);
      final mal = MatrixUtils.transformRect(wort.getTransformTo(null), Offset.zero & wort.size).height / wort.size.height;
      expect(tester.widget<RichText>(find.descendant(of: name, matching: find.byType(RichText))).text.style!.fontSize! * mal,
          closeTo(12, .1));
    });
  });

  testWidgets('KEIN WORT BRICHT IN DER CHAT-INFO MITTENDRIN UM', (tester) async {
    await aufDerM3Buehne(tester, groesse: const Size(360, 800), (st, ben) async {
      await tippe(tester, s('chat-$ben'));
      await tippe(tester, s('info-knopf'));
      final zeile = tester.getSize(find.text('Lesebestätigungen')).height;
      expect(zeile, lessThan(30), reason: 'zwei Zeilen');
    });
  });

  testWidgets('DIE WOERTER DER WALLET stehen auch auf einem breiten Schirm da, zu zweit nebeneinander', (tester) async {
    final netz = EsploraAttrappe();
    await aufDerM3Buehne(tester,
        groesse: const Size(800, 1280),
        zustand: (kern) => AppState(kern)
          ..walletAblage = SpeicherWalletAblage()
          ..walletZugang = ((_) => netz), (st, ben) async {
      await tester.runAsync(() => st.legeWalletAn(BitcoinNetz.regtest));
      await tippe(tester, s('reiter-set'));
      await tippe(tester, s('wallet-zeile'));
      await tippe(tester, find.text('Wallet-Wörter zeigen'));
      expect(tester.takeException(), isNull);
      final w = st.wallet!.daten.woerter;
      final eins = tester.getRect(find.text(w[0]).first), zwei = tester.getRect(find.text(w[1]).first);
      expect(zwei.top, eins.top);
      expect(zwei.left, greaterThan(eins.right));
    });
  });

  testWidgets('VOR DEM LOESCHEN: dass die Wallet mitgeht, liest man ohne zu rollen, auch bei doppelter Schrift',
      (tester) async {
    await aufDerM3Buehne(tester,
        groesse: const Size(360, 800),
        skala: 2,
        zustand: (kern) => AppState(kern)
          ..walletAblage = SpeicherWalletAblage()
          ..walletZugang = ((_) => EsploraAttrappe()), (st, ben) async {
      await tester.runAsync(() => st.legeWalletAn(BitcoinNetz.regtest));
      await tippe(tester, s('reiter-set'));
      await tippe(tester, s('einst-notfall'));
      await tippe(tester, find.text('Panik-Modus'));
      final satz = find.text(textFuer('de', 'n_notfall.walletGehtMit'));
      expect(satz, findsOneWidget);
      final lauf = tester.getRect(find.ancestor(of: satz, matching: find.byType(SingleChildScrollView)).first);
      // Mehr als die erste Zeile.
      expect(tester.getRect(satz).top + 60, lessThan(lauf.bottom));
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Abbrechen'));
      await warteM3(tester);
      expect(st.hatIdentitaet, isTrue);
    });
  });

  testWidgets('UEBER BITDM: "Datenschutzerklärung" bricht bei doppelter Schrift nicht mitten durch', (tester) async {
    await aufDerM3Buehne(tester, groesse: const Size(360, 800), skala: 2, (st, ben) async {
      await tippe(tester, s('reiter-set'));
      await tippe(tester, s('einst-ueber'));
      await tippe(tester, s('datenschutz-zeile'), runden: 0);
      final wort = find.descendant(of: s('datenschutz-zeile'), matching: find.text('Datenschutzerklärung'));
      final gross = tester.widget<Text>(wort).style!.fontSize! * 2;
      expect(tester.getSize(wort).height, lessThan(gross * 2), reason: 'zwei Zeilen');
    });
  });

  testWidgets('OHNE KAMERA steht da, was man stattdessen tut', (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: M3Schwarz(schliessen: 'Schließen', titel: 'Scannen', child: M3OhneBild(text: 'Keine Kamera gefunden.'))));
    expect(find.text('Keine Kamera gefunden.'), findsOneWidget);
    expect(tester.getSize(find.byType(M3Symbolknopf)).shortestSide, greaterThanOrEqualTo(48));
    await tester.pumpWidget(const SizedBox());
  });
}
