// m3_bedienung_test.dart — das Thema "Material" in der Hand: Reiter, Chat, Menue, Zurueck, und dass
// auf keinem Schirm etwas ueberlaeuft.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/messenger_core.dart' show MessageKind;
import 'package:bitdm/oberflaeche/m3_teile.dart';
import 'package:bitdm/oberflaeche/m3_stil.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';
import '../support/glas_buehne.dart' show Tippschreiber;
import '../support/m3_buehne.dart';

void main() {
  Finder reiter(String id) => find.byKey(ValueKey('reiter-$id'));
  final feld = find.byKey(const ValueKey('schreibfeld'));

  Future<void> oeffneBen(WidgetTester tester) async {
    final ben = find.text('Ben Hartmann');
    if (ben.hitTestable().evaluate().isEmpty) {
      await tester.scrollUntilVisible(ben, 120,
          scrollable: find
              .descendant(of: find.byKey(const PageStorageKey('m3-chatliste')), matching: find.byType(Scrollable))
              .first);
      await Scrollable.ensureVisible(tester.element(ben.first), alignment: .3);
      await tester.pump();
    }
    await tester.tap(ben.first);
    await warteM3(tester);
    expect(feld, findsOneWidget);
  }

  testWidgets('LISTE, CHAT, SCHREIBEN, SENDEN UND ZURUECK', (tester) async {
    await aufDerM3Buehne(tester, (st, ben) async {
      expect(reiter('chats'), findsOneWidget);
      await oeffneBen(tester);
      expect(reiter('chats'), findsNothing, reason: 'im Chat ist die Leiste weg');
      await tester.enterText(feld, 'Bis gleich');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('senden-knopf')));
      await warteM3(tester);
      expect(st.verlaufVon(ben).where((m) => m.isMine && m.text == 'Bis gleich'), hasLength(1));
      expect(tester.widget<TextField>(feld).controller!.text, isEmpty);
      await tester.binding.handlePopRoute();
      await warteM3(tester);
      expect(reiter('chats'), findsOneWidget);
      expect(feld, findsNothing);
    });
  });

  testWidgets('DER GROSSE KNOPF FUEHRT ZU "KONTAKT HINZUFUEGEN", der Pfeil zurueck', (tester) async {
    await aufDerM3Buehne(tester, (st, ben) async {
      await tester.tap(find.byType(M3Schwebeknopf));
      await warteM3(tester);
      expect(reiter('chats'), findsNothing);
      await tester.tap(find.bySemanticsLabel('Zurück').first);
      await warteM3(tester);
      expect(reiter('chats'), findsOneWidget);
    });
  });

  testWidgets('NEBEN DER KARTE "ERSTE SCHRITTE" SCHWEBT ER NICHT: sie hat denselben Knopf', (tester) async {
    await aufDerM3Buehne(tester, (st, ben) async {
      for (final k in st.kontakte.map((k) => k.id).toList()) {
        await tester.runAsync(() => st.entferneKontakt(k));
      }
      for (final a in st.offeneAnfragen.toList()) {
        await tester.runAsync(() => st.anfrageAblehnen(a.id));
      }
      await warteM3(tester);
      expect(find.byKey(const ValueKey('erste-schritte')), findsOneWidget);
      expect(find.byType(M3Schwebeknopf), findsNothing);
    });
  });

  testWidgets('GEDRUECKT HALTEN: ein Tick, Reaktionen und Menue; Loeschen steht fuer sich und fragt nach', (tester) async {
    final tipp = Tippschreiber()..horche();
    await aufDerM3Buehne(tester, (st, ben) async {
      await oeffneBen(tester);
      tipp.nimm();
      final m = st.verlaufVon(ben).lastWhere((m) => !m.isMine && m.kind == MessageKind.text);
      await tester.longPress(find.textContaining(m.text, findRichText: true).last);
      await warteM3(tester);
      expect(tipp.nimm(), ['vibrate'], reason: 'das eigene Zeichen von Android, genau einmal');
      expect(find.byKey(const ValueKey('maus-menue')), findsOneWidget);
      final menue = tester.widget<M3Menue>(find.byType(M3Menue));
      expect(menue.gruppen.last, hasLength(1), reason: 'was etwas wegnimmt, steht allein');
      await tester.tap(find.byKey(const ValueKey('reaktion-👍')));
      await warteM3(tester);
      expect(st.reaktionenZu(ben, m.id)[st.meineAdresse], '👍');

      await tester.longPress(find.textContaining(m.text, findRichText: true).last);
      await warteM3(tester);
      await tester.tap(find.descendant(of: find.byType(M3Menue), matching: find.byType(M3MenueZeile)).last);
      await warteM3(tester);
      expect(find.byKey(const ValueKey('fuer-mich-frage')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('fuer-mich-ja')));
      await warteM3(tester, 2);
      expect(st.verlaufVon(ben).any((x) => x.id == m.id), isFalse);
      expect(tipp.nimm(), contains('warningNotification'));
    });
  });

  group('DIE ZURUECK-GESTE VON ANDROID', () {
    Future<void> sende(WidgetTester tester, String was, [Object? womit]) async {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          'flutter/backgesture', const StandardMethodCodec().encodeMethodCall(MethodCall(was, womit)), (_) {});
      await tester.pump();
    }

    Map<String, Object?> stelle(double weit) =>
        {'touchOffset': <double>[5 + weit * 200, 300], 'progress': weit, 'swipeEdge': 0};

    testWidgets('ZEIGT SCHON BEIM WISCHEN, WOHIN ES GEHT, und losgelassen geht es dorthin', (tester) async {
      await aufDerM3Buehne(tester, (st, ben) async {
        await oeffneBen(tester);
        expect(reiter('chats'), findsNothing);
        await sende(tester, 'startBackGesture', stelle(0));
        await sende(tester, 'updateBackGestureProgress', stelle(.6));
        expect(reiter('chats'), findsOneWidget, reason: 'die Liste ist darunter nicht zu sehen');
        expect(feld, findsOneWidget);
        await sende(tester, 'commitBackGesture');
        await warteM3(tester);
        expect(feld, findsNothing);
        expect(reiter('chats'), findsOneWidget);
      });
    });

    testWidgets('ABGEBROCHEN BLEIBT MAN, samt dem, was im Feld steht', (tester) async {
      await aufDerM3Buehne(tester, (st, ben) async {
        await oeffneBen(tester);
        await tester.enterText(feld, 'halber Satz');
        await sende(tester, 'startBackGesture', stelle(0));
        await sende(tester, 'updateBackGestureProgress', stelle(.4));
        await sende(tester, 'cancelBackGesture');
        await warteM3(tester);
        expect(tester.widget<TextField>(feld).controller!.text, 'halber Satz');
        expect(reiter('chats'), findsNothing);
      });
    });
  });

  testWidgets('NIEMAND SIEHT EINEN RAHMEN, DER TIPPT; mit der Tastatur schon', (tester) async {
    await aufDerM3Buehne(tester, art: TargetPlatform.linux, groesse: const Size(560, 900), (st, ben) async {
      Finder ring() => find.byWidgetPredicate(
          (w) => w is CustomPaint && w.foregroundPainter.runtimeType.toString() == '_Ring');
      await tester.tap(reiter('set'));
      await warteM3(tester);
      expect(ring(), findsNothing);
      for (var i = 0; i < 6 && ring().evaluate().isEmpty; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(ring(), findsOneWidget);
    });
  });

  testWidgets('48 PUNKTE ZUM TREFFEN: Kopf, Schreibzeile, Reiter', (tester) async {
    await aufDerM3Buehne(tester, (st, ben) async {
      for (final id in ['chats', 'id', 'set']) {
        expect(tester.getSize(reiter(id)).height, greaterThanOrEqualTo(48));
      }
      await oeffneBen(tester);
      for (final k in ['info-knopf', 'plus-knopf', 'senden-knopf', 'frist-knopf']) {
        final g = tester.getSize(find.byKey(ValueKey(k)));
        expect(g.width >= 48 && g.height >= 48, isTrue, reason: '$k: $g');
      }
    });
  });

  testWidgets('TABLET: Schiene, Liste und Chat nebeneinander; der Chat bleibt beim Drehen offen', (tester) async {
    await aufDerM3Buehne(tester, groesse: const Size(1280, 800), (st, ben) async {
      expect(find.text('Clara Winter'), findsOneWidget);
      await oeffneBen(tester);
      expect(find.text('Clara Winter'), findsOneWidget, reason: 'die Liste bleibt daneben stehen');
      expect(reiter('set'), findsOneWidget, reason: 'die Schiene bleibt');
      await tester.enterText(feld, 'mitten im Satz');
      tester.view.physicalSize = const Size(800, 1280);
      await warteM3(tester);
      expect(tester.widget<TextField>(feld).controller!.text, 'mitten im Satz');
      expect(find.text('Clara Winter'), findsNothing);
    });
  });

  testWidgets('DREHEN MITTEN IM SCHREIBEN: Text und Tastatur bleiben', (tester) async {
    await aufDerM3Buehne(tester, groesse: const Size(400, 860), (st, ben) async {
      final suche = find.byKey(const ValueKey('suchfeld'));
      for (final (feldHier, hin) in [(suche, false), (feld, true)]) {
        if (hin) await oeffneBen(tester);
        await tester.enterText(feldHier, 'Ben');
        await warteM3(tester, 2);
        for (final g in const [Size(860, 400), Size(1280, 800), Size(400, 860)]) {
          tester.view.physicalSize = g;
          await warteM3(tester, 2);
          expect(tester.widget<TextField>(feldHier).controller!.text, 'Ben', reason: '$g');
          expect(tester.state<EditableTextState>(find.descendant(of: feldHier, matching: find.byType(EditableText)))
              .widget.focusNode.hasFocus, isTrue, reason: 'bei $g ging die Tastatur zu');
        }
        await tester.enterText(feldHier, '');
        await warteM3(tester, 2);
      }
    });
  });

  testWidgets('EINE REGUNG DER APP baut das Thema nicht neu', (tester) async {
    await aufDerM3Buehne(tester, (st, ben) async {
      final wo = find.byKey(const PageStorageKey('m3-chatliste'));
      final vorher = Theme.of(tester.element(wo));
      final ort = tester.state<ScrollableState>(find.descendant(of: wo, matching: find.byType(Scrollable)).first).position;
      await st.setzeEinstellungen(st.einstellungen.copyWith(readReceipts: !st.einstellungen.readReceipts));
      await warteM3(tester, 2);
      expect(Theme.of(tester.element(wo)) == vorher, isTrue);
      expect(tester.state<ScrollableState>(find.descendant(of: wo, matching: find.byType(Scrollable)).first).position,
          same(ort));
    });
  });

  testWidgets('NACH ZURUECK gilt der naechste Tipp sofort', (tester) async {
    await aufDerM3Buehne(tester, (st, ben) async {
      await oeffneBen(tester);
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tap(reiter('set'));
      await warteM3(tester);
      expect(find.byKey(const ValueKey('einst-konto')), findsOneWidget);
    });
  });

  testWidgets('DIE ECKE EINES RUNDEN KNOPFS gehoert zum Knopf', (tester) async {
    await aufDerM3Buehne(tester, (st, ben) async {
      await oeffneBen(tester);
      await tester.enterText(feld, 'Ecke');
      await tester.pump();
      await tester.tapAt(tester.getRect(find.byKey(const ValueKey('senden-knopf'))).bottomLeft + const Offset(2, -2));
      await warteM3(tester);
      expect(st.verlaufVon(ben).where((m) => m.isMine && m.text == 'Ecke'), hasLength(1));
    });
  });

  testWidgets('TAB geht von Element zu Element, ohne den Fokus zu verlieren', (tester) async {
    await aufDerM3Buehne(tester, art: TargetPlatform.windows, groesse: const Size(1200, 800), (st, ben) async {
      await tester.tap(reiter('set'));
      await warteM3(tester);
      String wo() {
        var k = '';
        primaryFocus?.context?.visitAncestorElements((e) {
          if (e.widget.key case ValueKey<String>(:final value)
              when value.startsWith('einst-') || value.startsWith('reiter-')) {
            k = value;
            return false;
          }
          return true;
        });
        return k;
      }

      final weg = <String>[];
      for (var i = 0; i < 12; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        if (wo() case final k when k.isNotEmpty && !weg.contains(k)) weg.add(k);
      }
      expect(weg, containsAllInOrder(['reiter-chats', 'reiter-id', 'reiter-set', 'einst-suche', 'einst-konto',
        'einst-sperre', 'einst-privat']));
    });
  });

  group('NICHTS LAEUFT UEBER', () {
    Future<void> rundgang(WidgetTester tester, AppState st) async {
      void heil(String wo) => expect(tester.takeException(), isNull, reason: wo);
      heil('Liste');
      await oeffneBen(tester);
      heil('Chat');
      final hoehe = tester.view.physicalSize.height;
      tester.view.viewInsets = FakeViewPadding(bottom: hoehe * .4);
      await warteM3(tester, 2);
      heil('Chat mit Tastatur');
      tester.view.resetViewInsets();
      await warteM3(tester, 2);
      if (reiter('set').evaluate().isEmpty) {
        await tester.binding.handlePopRoute();
        await warteM3(tester);
      }
      await tester.tap(reiter('set'));
      await warteM3(tester);
      heil('Einstellungen');
      for (final g in ['sperre', 'aussehen']) {
        await oeffneGruppe(tester, g);
        await warteM3(tester, 2);
        heil(g);
        await tester.binding.handlePopRoute();
        await warteM3(tester);
      }
      await tester.tap(reiter('id'));
      await warteM3(tester);
      heil('Meine ID');
    }

    for (final (groesse, skala) in const [
      (Size(320, 568), 1.0), (Size(320, 568), 2.0), (Size(360, 800), 2.0), (Size(800, 360), 1.0),
      (Size(800, 360), 1.5), (Size(700, 1000), 2.0), (Size(1280, 800), 2.0),
    ]) {
      testWidgets('${groesse.width.round()}x${groesse.height.round()}, Schrift ${(skala * 100).round()} %', (tester) async {
        await aufDerM3Buehne(tester, groesse: groesse, skala: skala, dunkel: skala > 1, (st, _) => rundgang(tester, st));
      });
    }
  });

  group('DIE BAUSTEINE', () {
    Widget rahmen(Widget kind, {TextDirection richtung = TextDirection.ltr, bool ohneBewegung = false}) {
      final f = M3Farben(m3Hell);
      return MaterialApp(
        theme: m3ThemaDaten(f),
        home: M3Stil(
          farben: f,
          child: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: ohneBewegung),
              child: Directionality(
                  textDirection: richtung, child: Scaffold(body: Center(child: SizedBox(width: 340, child: kind)))),
            ),
          ),
        ),
      );
    }

    testWidgets('DIE KNOPFGRUPPE sagt, was gilt, und waehlt', (tester) async {
      final semantik = tester.ensureSemantics();
      var wahl = 0;
      await tester.pumpWidget(rahmen(StatefulBuilder(
          builder: (_, neu) => M3Knopfgruppe(
              namen: const ['Auto', 'Hell', 'Dunkel'], wahl: wahl, beiWahl: (i) => neu(() => wahl = i)))));
      await tester.tap(find.text('Dunkel'));
      await tester.pumpAndSettle();
      expect(wahl, 2);
      expect(tester.getSemantics(find.bySemanticsLabel('Dunkel')),
          matchesSemantics(label: 'Dunkel', isButton: true, hasSelectedState: true, isSelected: true, hasTapAction: true, isFocusable: true, hasFocusAction: true));
      semantik.dispose();
    });

    testWidgets('OHNE BEWEGUNG steht alles sofort, und die Ladeanzeige haelt still', (tester) async {
      await tester.pumpWidget(rahmen(ohneBewegung: true, const Column(mainAxisSize: MainAxisSize.min, children: [
        M3Ladeanzeige(), M3Schalter(an: true),
      ])));
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('IN RUHE BEWEGT SICH NICHTS, auch unter der Maus', (tester) async {
      await tester.pumpWidget(rahmen(M3Knopf('Los', () {})));
      await tester.pumpAndSettle();
      final maus = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await maus.addPointer(location: Offset.zero);
      addTearDown(maus.removePointer);
      BorderRadius ecke() => (tester.widget<Material>(find.descendant(of: find.byType(M3Flaeche), matching: find.byType(Material)).first).shape! as RoundedRectangleBorder).borderRadius as BorderRadius;
      final ruhe = ecke();
      await maus.moveTo(tester.getCenter(find.text('Los')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(ecke(), ruhe);
      await maus.down(tester.getCenter(find.text('Los')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(ecke().topLeft.x, lessThan(ruhe.topLeft.x), reason: 'gedrueckt wird er eckiger');
      await maus.up();
      await tester.pumpAndSettle();
      expect(ecke(), ruhe);
    });

    testWidgets('VON RECHTS NACH LINKS: der Schalter steht andersherum', (tester) async {
      double griff() => tester.getCenter(find.descendant(of: find.byType(M3Schalter), matching: find.byType(M3Zeichen))).dx -
          tester.getCenter(find.byType(M3Schalter)).dx;
      await tester.pumpWidget(rahmen(const Center(child: M3Schalter(an: true))));
      await tester.pumpAndSettle();
      expect(griff(), greaterThan(0));
      await tester.pumpWidget(rahmen(richtung: TextDirection.rtl, const Center(child: M3Schalter(an: true))));
      await tester.pumpAndSettle();
      expect(griff(), lessThan(0));
    });
  });
}
