// kleine_fehler_apple_test.dart — Kleinigkeiten aus dem Funktionstest am Mac und iPhone
// (25.12.2026, AP-029, AP-036, AP-037, AP-039, AP-042 bis AP-044).

import 'dart:io';
import 'dart:math' as math;

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/fenster.dart';
import 'package:bitdm/core/lock/key_vault.dart' show KeySlot, UnlockFactorKind;
import 'package:bitdm/core/messenger_core.dart' hide ConnectionState;
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/formatierung.dart';
import 'package:bitdm/oberflaeche/apple_stil.dart';
import 'package:bitdm/oberflaeche/meldung.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/semantics.dart' show SemanticsAction;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';
import '../support/glas_buehne.dart';

void main() {
  String de(String k) => textFuer('de', k);
  late FakeMessengerCore kern;
  late AppState st;
  setUp(() => st = AppState(kern = FakeMessengerCore()..simulateExistingIdentity = true));
  tearDown(() => st.dispose());

  String erster() => st.aktiveKontakte.first.id;
  Future<void> inDenChat(WidgetTester tester) async {
    await tester.tap(find.byKey(ValueKey('chat-${erster()}')));
    await warteKurz(tester);
  }

  Future<void> auf(WidgetTester tester, Future<void> Function() pruefe,
          {TargetPlatform art = TargetPlatform.iOS,
          String thema = liquidGlassId,
          Size groesse = const Size(375, 667),
          Future<void> Function()? vorher}) =>
      aufDerBuehne(tester, st, pruefe,
          art: art,
          hand: art == TargetPlatform.iOS || art == TargetPlatform.android,
          groesse: groesse,
          thema: thema,
          vorher: vorher);

  group('AP-029: eine Meldung unten', () {
    testWidgets('OHNE KNOPF laesst sie durch, was darunter liegt; mit Knopf geht der Knopf',
        (tester) async {
      var getippt = 0, rueckgaengig = 0;
      late BuildContext hier;
      await tester.pumpWidget(MaterialApp(
          theme: ThemeData(
              snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating)),
          home: Scaffold(
              body: Builder(builder: (c) {
            hier = c;
            return Align(
                alignment: Alignment.bottomCenter,
                child: SizedBox(
                    width: 800,
                    height: 90,
                    child: TextButton(onPressed: () => getippt++, child: const Text('Panik-Modus'))));
          }))));
      Melder.von(hier).melde('Gespeichert: sicherung.bitdm');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final satz = find.text('Gespeichert: sicherung.bitdm');
      expect(tester.getRect(find.text('Panik-Modus')).overlaps(tester.getRect(find.byType(SnackBar))),
          isTrue, reason: 'sonst prueft der Fall nichts');
      await tester.tapAt(tester.getCenter(satz));
      expect(getippt, 1);
      // Sie bleibt trotzdem stehen und geht dann von selbst.
      await tester.pump(const Duration(seconds: 1));
      expect(satz, findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(satz, findsNothing);

      Melder.von(hier).melde('Gelöscht',
          aktion: SnackBarAction(label: 'Rückgängig', onPressed: () => rueckgaengig++));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text('Rückgängig'));
      expect(rueckgaengig, 1);
      await tester.pumpAndSettle();
    });

    test('KEINE STELLE baut eine ohne Knopf wieder selbst', () {
      final selbst = <String>[
        for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
          if (f.path.endsWith('.dart') &&
              !f.path.replaceAll(r'\', '/').endsWith('oberflaeche/meldung.dart') &&
              RegExp(r'[^a-zA-Z]SnackBar\(').hasMatch(f.readAsStringSync()))
            f.path
      ];
      expect(selbst, isEmpty, reason: 'StilleMeldung oder _hinweis nehmen');
    });

    for (final (thema, tastatur) in [
      ('nocturne', 0.0), ('nocturne', 300.0), (liquidGlassId, 0.0), (liquidGlassId, 300.0),
    ]) {
      testWidgets('GEDREHT, waehrend sie steht: sie bleibt im Bild ($thema, Tastatur $tastatur)',
          (tester) async {
        await auf(tester, thema: thema, groesse: const Size(393, 852), vorher: () async {
          final um = DateTime.now().add(const Duration(hours: 2)).toUtc();
          st.haengeAn(Message(
              id: 'plan', chatId: erster(), senderId: st.meineAdresse, text: 'später',
              isMine: true, timestamp: um, geplantFuer: um, status: MessageStatus.sending));
        }, () async {
          await inDenChat(tester);
          tester.view.viewInsets = FakeViewPadding(bottom: tastatur);
          await warteKurz(tester);
          zeigeMeldung(tester, find.byKey(const ValueKey('schreibfeld')));
          await warteKurz(tester);
          // NACH DEM RAND GERECHNET, den die Meldung bekommt: im Testbau steht unten rechts
          // noch der Sprungknopf, Flutter hebt sie darueber und meldet das als Fehler.
          final geruest = tester.element(find.byType(Scaffold).first);
          void passt(String wann, double tasten) {
            tester.takeException();
            final rand = Theme.of(geruest).snackBarTheme.insetPadding!.bottom;
            // Unter "Liquid Glass" weicht das Geruest den Tasten nicht aus, dort sind sie schon im
            // Rand, und vom Balken unten rueckt es selbst ab.
            final darunter = thema == liquidGlassId ? 24.0 : math.max(tasten, 24.0);
            expect(393 - darunter - rand - 48, greaterThanOrEqualTo(0),
                reason: '$wann: Rand $rand');
          }

          tester.view.physicalSize = const Size(852, 393);
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 16));
            passt('Bild $i', tastatur);
          }
          tester.view.viewInsets = FakeViewPadding(bottom: tastatur == 0 ? 0 : 190);
          await tester.pump(const Duration(milliseconds: 300));
          await tester.pump(const Duration(milliseconds: 300));
          passt('danach', tastatur == 0 ? 0 : 190);
        });
      });
    }
  });

  testWidgets('AP-036: "MEINEN CODE ZEIGEN" im Infoblatt von Liquid Glass zeigt ihn ganz',
      (tester) async {
    await auf(tester, art: TargetPlatform.macOS, groesse: const Size(1100, 728), () async {
      await inDenChat(tester);
      await tester.tap(find.bySemanticsLabel(de('barrierefreiheit_semantik.chatInfo')).first);
      await warteKurz(tester);
      final knopf = find.text(de('schluessel_pruefung.qrZeigen'));
      expect(knopf, findsOneWidget);
      // Der Knopf steht ganz unten im Blatt.
      await Scrollable.ensureVisible(tester.element(knopf), alignment: 1);
      await warteKurz(tester);
      await tester.tap(knopf);
      await warteKurz(tester);
      final code = find.byKey(const ValueKey('pruef-qr'));
      final blatt = tester.getRect(
          find.ancestor(of: code, matching: find.byType(Scrollable)).first);
      final wo = tester.getRect(code);
      expect(wo.top, greaterThanOrEqualTo(blatt.top));
      expect(wo.bottom, lessThanOrEqualTo(math.min(blatt.bottom, 728)));
    });
  });

  group('AP-037: ein Link ueber mehrere Zeilen', () {
    for (final hoehe in [1.0, 1.4, 1.8]) {
      testWidgets('JEDER PUNKT ZWISCHEN ERSTER UND LETZTER ZEILE REAGIERT (height $hoehe)',
          (tester) async {
        final link = 'bitdm://add/${'k7qp2m5x4tvb3hrs' * 5}';
        var getippt = 0;
        final stil = TextStyle(fontSize: 13.5, height: hoehe);
        await tester.pumpWidget(MaterialApp(
            home: Scaffold(
                body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
              width: 220,
              child: FormatierterText('erst Text der allein in seiner Zeile steht\n$link\nund danach',
                  stil: stil,
                  festStil: stil,
                  verdeckt: Colors.black,
                  linkFarbe: Colors.blue,
                  onLink: (_) => getippt++)),
        ))));
        final absatz = tester.renderObject<RenderParagraph>(find.byType(RichText).first);
        final text = absatz.text.toPlainText();
        final von = text.indexOf(link);
        final zeilen = [
          for (final k in absatz.getBoxesForSelection(
              TextSelection(baseOffset: von, extentOffset: von + link.length)))
            k.toRect()
        ];
        expect(zeilen.length, greaterThan(2), reason: 'der Link muss umbrechen');
        final oben = zeilen.first.center.dy, unten = zeilen.last.center.dy;
        final tot = <double>[];
        for (var y = oben; y <= unten; y += 1) {
          final vorher = getippt;
          await tester.tapAt(absatz.localToGlobal(Offset(8, y)));
          await tester.pump(const Duration(milliseconds: 1));
          if (getippt != vorher + 1) tot.add(y);
        }
        expect(tot, isEmpty, reason: 'dort tut ein Tipp nichts');
        // Der Text darueber und darunter bleibt Text.
        final danach = getippt;
        for (final wort in ['erst', 'und danach']) {
          final k = absatz.getBoxesForSelection(TextSelection(
              baseOffset: text.indexOf(wort), extentOffset: text.indexOf(wort) + 3));
          await tester.tapAt(absatz.localToGlobal(k.first.toRect().center));
        }
        expect(getippt, danach);
      });
    }
  });

  for (final thema in ['nocturne', liquidGlassId]) {
    testWidgets('AP-039: BEI GROESSTER SCHRIFT passen Reaktionen und Plus in ihren Kreis ($thema)',
        (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 3.1;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await auf(tester, thema: thema, groesse: const Size(375, 1600), () async {
        await inDenChat(tester);
        void passt(Finder kasten) {
          final zeichen = find.descendant(of: kasten, matching: find.byType(RichText));
          for (final e in zeichen.evaluate()) {
            final a = e.renderObject! as RenderParagraph;
            expect(a.getMinIntrinsicHeight(double.infinity),
                lessThanOrEqualTo(tester.getSize(kasten).height),
                reason: '$kasten: "${a.text.toPlainText()}"');
          }
        }

        if (thema == 'nocturne') passt(find.byKey(const ValueKey('plus-knopf')));
        late String id;
        await tester.runAsync(() async {
          id = (await kern.sendMessage(erster(), 'halt mich')).id;
          await st.unterhaltungOeffnen(erster());
        });
        await warteKurz(tester);
        await tester.longPress(find.byKey(ValueKey('ansage-$id')));
        await warteKurz(tester);
        final herz = find.byWidgetPredicate((w) =>
            w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('reaktion-'));
        expect(herz, findsAtLeastNWidgets(7));
        for (final e in herz.evaluate().toList()) {
          passt(find.byKey(e.widget.key!));
        }
      });
    });
  }

  group('AP-042: die Sprache der iOS-Menues', () {
    for (final art in [TargetPlatform.iOS, TargetPlatform.android]) {
      testWidgets('${art.name}: beim Umstellen ${art == TargetPlatform.iOS ? 'erfaehrt es iOS' : 'geht nichts hinaus'}',
          (tester) async {
        final rufe = <Object?>[];
        final bote = tester.binding.defaultBinaryMessenger;
        const kanal = MethodChannel('bitdm/fenster');
        bote.setMockMethodCallHandler(kanal, (c) async {
          if (c.method == 'setzeSprache') rufe.add(c.arguments);
          return true;
        });
        addTearDown(() => bote.setMockMethodCallHandler(kanal, null));
        await auf(tester, art: art, thema: 'nocturne', groesse: const Size(393, 852), () async {
          await tester.tap(find.text(de('settings').toUpperCase()));
          await warteKurz(tester);
          await oeffneGruppe(tester, 'aussehen');
          expect(rufe, isEmpty, reason: 'nur, wenn jemand umstellt');
          await tester.tap(find.text('ENGLISH').evaluate().isEmpty
              ? find.text('English')
              : find.text('ENGLISH'));
          await warteKurz(tester);
          // NACH DEM LOESCHEN SAGT NICHTS MEHR, WELCHE ES WAR.
          final bisher = [...rufe];
          await tester.runAsync(() => st.allesLoeschen());
          expect({for (final r in rufe.sublist(bisher.length)) '$r'},
              art == TargetPlatform.iOS ? {'{code: }'} : isEmpty);
          rufe
            ..clear()
            ..addAll(bisher);
        });
        expect(rufe, art == TargetPlatform.iOS ? [{'code': 'en'}] : isEmpty);
      });
    }

    test('ohne Gegenseite geschieht nichts', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      await Fenster.sprache('de');
      debugDefaultTargetPlatformOverride = null;
    });
  });

  testWidgets('AP-043: "gesendet" steht in der eigenen Einmal-Blase in der Farbe der Blase',
      (tester) async {
    await auf(tester, groesse: const Size(393, 852), () async {
      await inDenChat(tester);
      for (final name in ['Sprachnachricht-20261225-210000.m4a', 'urlaub.jpg']) {
        kern.simuliereAnhang(
            Message(
                id: name, chatId: erster(), senderId: st.meineAdresse, text: name,
                kind: MessageKind.anhang, isMine: true, timestamp: DateTime.now(),
                status: MessageStatus.sent),
            AnhangEintrag(
                messageId: name, chatId: erster(), senderId: st.meineAdresse, name: name,
                groesse: 4000, zustand: AnhangZustand.da, einmal: true));
      }
      await tester.runAsync(() => st.unterhaltungOeffnen(erster()));
      await warteKurz(tester);
      final worte = find.text(de('onceSent'));
      expect(worte, findsNWidgets(2));
      final f = AppleStil.von(tester.element(worte.first))!;
      double hell(Color c) => c.computeLuminance();
      for (final e in worte.evaluate()) {
        final schrift = (e.widget as Text).style!.color!;
        final a = hell(schrift), b = hell(f.blase);
        final kontrast = (math.max(a, b) + .05) / (math.min(a, b) + .05);
        expect(schrift, f.aufAkzent);
        expect(kontrast, greaterThan(3));
      }
    });
  });

  group('AP-044', () {
    testWidgets('DIE APP-UEBERSICHT: was dasteht, haengt an der Sperre', (tester) async {
      Future<void> steht(String k, String k2) async {
        expect(find.text(de(k)), findsOneWidget);
        expect(find.text(de(k2)), findsNothing);
      }

      await auf(tester, thema: 'nocturne', groesse: const Size(393, 5000), () async {
        await tester.tap(find.text(de('settings').toUpperCase()));
        await warteKurz(tester);
        await oeffneGruppe(tester, 'privat');
        expect(st.vorschauVerbergen, isFalse);
        await steht('n_apple.screenshotIphoneOffen', 'n_apple.screenshotIphone');
        st.faktoren = [
          KeySlot(
              id: 'eins', kind: UnlockFactorKind.passphrase, label: 'Passwort', createdAt: 1000,
              nonce: Uint8List(12), cipherText: Uint8List(16), mac: Uint8List(16)),
        ];
        await tester.runAsync(() => st.setzeEinstellungen(st.einstellungen.copyWith()));
        await warteKurz(tester);
        expect(st.vorschauVerbergen, isTrue);
        await steht('n_apple.screenshotIphone', 'n_apple.screenshotIphoneOffen');
      });
    });

    testWidgets('"ZAHLUNG ANFORDERN" in Liquid Glass: zwischen den Kaesten ist Luft', (tester) async {
      await auf(tester, groesse: const Size(393, 852), () async {
        await inDenChat(tester);
        await tester.tap(find.bySemanticsLabel(de('barrierefreiheit_semantik.mehrAnhaengen')).first);
        await warteKurz(tester);
        await tester.tap(find.text(de('payReqNew')));
        await warteKurz(tester);
        final felder = [
          for (final k in ['zahlung-ziel', 'zahlung-betrag', 'zahlung-notiz'])
            tester.getRect(find.byKey(ValueKey(k)))
        ];
        expect(felder[1].top - felder[0].bottom, greaterThanOrEqualTo(8));
        expect(felder[2].top - felder[1].bottom, greaterThanOrEqualTo(8));
      });
    });

    testWidgets('QUER MIT TASTATUR in der Suche ohne Treffer laeuft nichts ueber', (tester) async {
      await auf(tester, thema: 'nocturne', groesse: const Size(667, 375), () async {
        tester.view.viewInsets = const FakeViewPadding(bottom: 200);
        await warteKurz(tester);
        expect(tester.takeException(), isNull);
        final feld = find.byKey(const ValueKey('suchfeld'));
        await tester.enterText(feld, 'xyzxyz');
        await warteKurz(tester);
        expect(tester.takeException(), isNull);
        expect(tester.getRect(feld).bottom, lessThan(375 - 200));
        // Tastatur zu: der Kopf ist wieder da, und im Feld steht noch dasselbe.
        tester.view.viewInsets = FakeViewPadding.zero;
        await warteKurz(tester);
        expect(find.text(de('chats').toUpperCase()), findsWidgets);
        expect(tester.widget<TextField>(feld).controller!.text, 'xyzxyz');
      });
    });

    testWidgets('VERTEILERLISTE UND ARCHIV sind fuer die Vorlesehilfe Knoepfe', (tester) async {
      final griff = tester.ensureSemantics();
      await auf(tester, thema: 'nocturne', groesse: const Size(393, 1600), vorher: () async {
        await st.legeVerteilerAn('Drei', [for (final k in st.aktiveKontakte.take(2)) k.id]);
      }, () async {
        await tester.runAsync(
            () => st.setzeOrdnung(st.aktiveKontakte.last.id, archiviert: true));
        await warteKurz(tester);
        for (final f in [
          find.byKey(ValueKey('verteiler-${st.verteiler.single.id}')),
          find.textContaining('${de('archived').toUpperCase()} (1)'),
        ]) {
          expect(f, findsOneWidget);
          final d = tester.getSemantics(f).getSemanticsData();
          expect(d.flagsCollection.isButton, isTrue, reason: d.label);
          expect(d.hasAction(SemanticsAction.tap), isTrue, reason: d.label);
          expect(d.label, isNotEmpty);
        }
      });
      griff.dispose();
    });
  });
}
