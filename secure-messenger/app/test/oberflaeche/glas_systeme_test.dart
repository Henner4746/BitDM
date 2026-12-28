// glas_systeme_test.dart — das Thema "Glas" auf Android, Windows, Linux und im Browser: nur auf
// Wunsch, bedienbar auf jeder Seite, und ohne etwas, das Apple gehoert.
//
// WINDOWS WIRD NUR HIER GEPRUEFT und nicht am Bildschirm: Flutter baut Windows-Programme nur unter
// Windows. Gezeichnet wird im Test ueber denselben Weg wie dort (Skia, eigenes Bild vom Inhalt).
//
// Was das Glas rechnet, prueft glas_eigen_test.dart; ob es gut aussieht, zeigen nur Geraete
// (docs/GLAS.md).

import 'dart:ui' as ui;

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/browser/im_browser.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/glas.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/apple_stil.dart';
import 'package:bitdm/oberflaeche/apple_teile.dart' show AppleKapsel, Rueckfrage, showDialog;
import 'package:bitdm/oberflaeche/glas_ebene.dart';
import 'package:bitdm/oberflaeche/glas_eigen.dart';
import 'package:bitdm/oberflaeche/glas_guete.dart';
import 'package:bitdm/oberflaeche/glas_rand.dart';
import 'package:bitdm/oberflaeche/glas_schrift.dart';
import 'package:bitdm/themen.dart' show bauThemen;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter/material.dart' hide showDialog;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';
import '../support/glas_kontrast.dart' show schlechtester;
import '../support/uebungsverlauf.dart';

/// Ein System: was Flutter meldet, ob es der Browser ist, und wie gross.
typedef _System = ({String name, TargetPlatform art, bool browser, bool hand, Size groesse});

const _systeme = <_System>[
  (name: 'Android', art: TargetPlatform.android, browser: false, hand: true, groesse: Size(412, 915)),
  (name: 'Android klein', art: TargetPlatform.android, browser: false, hand: true, groesse: Size(360, 640)),
  (name: 'Android quer', art: TargetPlatform.android, browser: false, hand: true, groesse: Size(915, 412)),
  (name: 'Browser am Handy', art: TargetPlatform.android, browser: true, hand: true, groesse: Size(393, 780)),
  (name: 'Browser quer', art: TargetPlatform.iOS, browser: true, hand: true, groesse: Size(932, 430)),
  (name: 'Windows', art: TargetPlatform.windows, browser: false, hand: false, groesse: Size(1280, 720)),
  (name: 'Windows schmal', art: TargetPlatform.windows, browser: false, hand: false, groesse: Size(500, 640)),
  (name: 'Linux', art: TargetPlatform.linux, browser: false, hand: false, groesse: Size(1280, 720)),
  (name: 'Browser', art: TargetPlatform.linux, browser: true, hand: false, groesse: Size(1280, 760)),
];

void main() {
  late AppState st;
  late FakeMessengerCore kern;

  setUp(() {
    Glas.instanz = Glas();
    GlasGuete.nimm('');
    GlasGuete.stufe.value = GlasStufe.brechend;
    kern = FakeMessengerCore()..simulateExistingIdentity = true;
    st = AppState(kern);
  });

  tearDown(() {
    GlasGuete.halt();
    Glas.instanz = Glas();
    imBrowserFuerTests = null;
    debugDefaultTargetPlatformOverride = null;
    st.dispose();
  });

  GlasStand stand(_System s,
          {bool dunkel = false, bool kontrast = false, bool deckend = false}) =>
      GlasStand(
          moeglich: true, eigen: true, hand: s.hand, systemDeckt: s.hand, buendig: true,
          dunkel: dunkel, mehrKontrast: kontrast, ohneTransparenz: deckend);

  Future<void> warte(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> auf(WidgetTester tester, _System s, Future<void> Function() pruefe,
      {String? thema = liquidGlassId,
      GlasStand? glas,
      bool voll = true,
      double schrift = 1,
      String sprache = 'de'}) async {
    debugDefaultTargetPlatformOverride = s.art;
    if (s.browser) imBrowserFuerTests = true;
    try {
      tester.view
        ..devicePixelRatio = 1
        ..physicalSize = s.groesse;
      if (s.hand && !s.browser) {
        const rand = FakeViewPadding(top: 24, bottom: 48);
        tester.view
          ..padding = rand
          ..viewPadding = rand;
      }
      tester.platformDispatcher.textScaleFactorTestValue = schrift;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      Glas.instanz.stand.value = glas ?? stand(s);
      await tester.runAsync(() async {
        await EigeneGlasEbene.lade();
        await GlasSchriften.lade();
        await st.boot();
        await st.setzeEinstellungen(
            st.einstellungen.copyWith(thema: thema, sprache: sprache, entschluesseln: false));
      });
      await tester.pumpWidget(BitApp(state: st));
      await warte(tester);
      if (voll) {
        await tester.runAsync(() => Uebungsverlauf(st, kern).fuelle());
        await warte(tester);
      }
      await pruefe();
      await warte(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    } finally {
      debugDefaultTargetPlatformOverride = null;
      imBrowserFuerTests = null;
    }
  }

  Future<void> tippe(WidgetTester tester, Finder was) async {
    await tester.tap(was, warnIfMissed: false);
    await warte(tester);
  }

  /// Rollt die Chatliste, bis Ben zu sehen ist (quer und mit grosser Schrift ist er es nicht),
  /// und oeffnet ihn, oder [wer] sonst.
  Future<void> zuBen(WidgetTester tester, {String wer = 'Ben Hartmann'}) async {
    final ben = find.text(wer);
    for (var i = 0; i < 20 && ben.hitTestable().evaluate().isEmpty; i++) {
      final liste = find
          .byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down)
          .hitTestable()
          .first;
      final p = tester.state<ScrollableState>(liste).position;
      p.jumpTo((p.pixels + 80).clamp(0, p.maxScrollExtent));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tippe(tester, ben.first);
  }

  Finder reiter(String id) => find.byKey(ValueKey('reiter-$id'));
  AppleFarben? farben(WidgetTester tester) =>
      AppleStil.von(tester.element(find.byType(Scaffold).first));
  Finder zeichen(String name) =>
      find.byWidgetPredicate((w) => w is GlasForm && w.zeichen == name);

  /// WAS APPLE GEHOERT, DARF HIER NICHT STEHEN: kein Name, keine Schrift.
  void nichtsVonApple(WidgetTester tester, String wo) {
    for (final t in tester.allWidgets.whereType<RichText>()) {
      final text = t.text.toPlainText(includeSemanticsLabels: true);
      for (final wort in ['Liquid Glass', 'macOS', 'iPhone', 'Apple']) {
        expect(text, isNot(contains(wort)), reason: '$wo: $text');
      }
      t.text.visitChildren((span) {
        expect(span.style?.fontFamily ?? '', isNot(contains('AppleSystem')),
            reason: '$wo: ${span.toPlainText()}');
        return true;
      });
    }
  }

  test('ANDROID, WINDOWS, LINUX UND BROWSER BIETEN ES AN, und es heisst dort "Glas"', () {
    for (final s in _systeme) {
      Glas.instanz.stand.value = stand(s);
      final thema = liquidGlassThema(stand(s))!;
      expect(thema.nameIn('de'), 'Glas');
      expect(thema.nameIn('en'), 'Glass');
      expect(thema.textSchrift, glasText);
    }
    expect(liquidGlassThema(const GlasStand(moeglich: true))!.nameIn('de'), 'Liquid Glass');
  });

  for (final s in _systeme.where((s) => !s.name.contains(' ') || s.name == 'Browser am Handy')) {
    testWidgets('${s.name}: AB WERK NICHT GEWAEHLT, waehlbar und wieder abwaehlbar', (tester) async {
      await auf(tester, s, thema: null, () async {
        expect(st.einstellungen.thema, 'nocturne');
        expect(find.byType(GlasForm), findsNothing);
        expect(find.byType(EigeneGlasEbene), findsNothing);
        await tippe(tester, find.text(textFuer('de', 'navSet').toUpperCase()).last);
        await oeffneGruppe(tester, 'aussehen');
        final kachel = find.byKey(const ValueKey('thema-liquidGlass'));
        await tester.scrollUntilVisible(kachel, 120,
            scrollable: find.byType(Scrollable).hitTestable().last);
        await warte(tester);
        await tippe(tester, kachel);
        expect(st.einstellungen.thema, liquidGlassId);
        expect(farben(tester), isNotNull);
        expect(find.byType(EigeneGlasEbene), findsWidgets);
        nichtsVonApple(tester, 'Einstellungen');
        final zurueck = find.byKey(const ValueKey('thema-nocturne'));
        await tester.ensureVisible(zurueck);
        await warte(tester);
        await tippe(tester, zurueck);
        expect(farben(tester), isNull);
        expect(find.byType(GlasForm), findsNothing);
      });
    });
  }

  for (final s in _systeme) {
    for (final schrift in [1.0, if (s.hand) 1.6]) {
      testWidgets('${s.name}, Schrift $schrift: ALLE SEITEN PASSEN', (tester) async {
        await auf(tester, s, schrift: schrift, glas: stand(s, dunkel: schrift > 1), () async {
          nichtsVonApple(tester, 'Chats');
          expect(reiter('chats'), findsOneWidget);
          // Der Chat: Inhalt, Glas und darueber der weiche Rand.
          await zuBen(tester);
          expect(find.byKey(const ValueKey('eingabezeile')), findsOneWidget);
          final ebenen = find.byType(EigeneGlasEbene).evaluate().length;
          expect(ebenen, greaterThanOrEqualTo(1));
          expect(s.hand ? find.byType(GlasWeich) : find.byType(GlasSeite), findsNothing);
          nichtsVonApple(tester, 'Chat');
          // Das Menue am Plus.
          await tippe(tester, zeichen('plus').last);
          expect(find.byKey(const ValueKey('maus-menue')), findsOneWidget);
          await tippe(tester, find.text('Neue Umfrage'));
          expect(find.byType(TextField), findsWidgets);
          Navigator.of(tester.element(find.byType(TextField).last), rootNavigator: true).pop();
          await warte(tester);
          await tippe(tester, find.byKey(const ValueKey('frist-knopf')));
          nichtsVonApple(tester, 'Frist');
          Navigator.of(tester.element(find.text('24 Std.').last), rootNavigator: true).pop();
          await warte(tester);
          if (reiter('id').hitTestable().evaluate().isEmpty) {
            await tippe(tester, zeichen('chevron.left').first);
          }
          for (final id in ['id', 'set']) {
            await tippe(tester, reiter(id));
            nichtsVonApple(tester, id);
            // Bis ganz nach unten: jede Zeile einmal.
            final rollt = find.descendant(
                of: find.byKey(ValueKey('bild-$id')), matching: find.byType(Scrollable));
            final p = tester.state<ScrollableState>(rollt.first).position;
            for (var y = 0.0; y < p.maxScrollExtent; y += 400) {
              p.jumpTo(y);
              await tester.pump(const Duration(milliseconds: 50));
              nichtsVonApple(tester, '$id bei $y');
            }
          }
        });
      });
    }
  }

  for (final s in _systeme) {
    testWidgets('${s.name}: DIE EINRICHTUNG PASST', (tester) async {
      kern.simulateExistingIdentity = false;
      await auf(tester, s, voll: false, () async {
        expect(find.text(textFuer('de', 'create')), findsOneWidget);
        expect(farben(tester), isNotNull);
        nichtsVonApple(tester, 'Einrichtung');
        final woerter = find.text(textFuer('de', 'restoreLink'));
        await tester.ensureVisible(woerter);
        await warte(tester);
        await tippe(tester, woerter);
        expect(find.byType(TextField), findsWidgets);
        nichtsVonApple(tester, 'Wiederherstellen');
      });
    });
  }

  testWidgets('ANDROID: DAS GEDREHTE RAD GILT, auch wenn der andere dabei tippt', (tester) async {
    await auf(tester, _systeme.first, () async {
      await zuBen(tester);
      await tester.enterText(find.byKey(const ValueKey('schreibfeld')), 'Bis dann');
      await warte(tester);
      await tippe(tester, zeichen('plus').last);
      await tippe(tester, find.text(textFuer('de', 'scheduleTitle')).last);
      await tester.drag(
          find
              .descendant(
                  of: find.byKey(const ValueKey('zeit-rad')),
                  matching: find.byType(ListWheelScrollView))
              .first,
          const Offset(0, -96),
          touchSlopY: 0,
          warnIfMissed: false);
      await warte(tester);
      kern.simuliereTippen(st.offeneUnterhaltung!, true);
      await warte(tester);
      await tippe(tester, find.byKey(const ValueKey('zeit-fertig')));
      final um = st.geplante.values.expand((v) => v).single.geplantFuer!.toLocal();
      final ab = DateTime.now().add(const Duration(hours: 1));
      expect((um.month, um.day), (
        DateTime(ab.year, ab.month, ab.day + 3).month,
        DateTime(ab.year, ab.month, ab.day + 3).day,
      ));
      await tester.pump(const Duration(seconds: 8));
    });
  });

  // ---- Was ueber der Schreibzeile steht ----

  final feld = find.byKey(const ValueKey('schreibfeld'));
  final zeile = find.byKey(const ValueKey('eingabezeile'));

  /// Oeffnet Ben und stellt alles hin, was dort stehen kann: geplante Nachrichten, keine
  /// Verbindung, eine angefangene Antwort.
  Future<void> volleLeisten(WidgetTester tester) async {
    final um = DateTime.now().add(const Duration(hours: 5)).toUtc();
    final ben = st.kontakte.firstWhere((k) => st.spitznameVon(k.id) == 'Ben Hartmann').id;
    await zuBen(tester);
    // Im Verlauf: am Rechner steht derselbe Satz auch in der Chatliste.
    final letzte = find
        .descendant(
            of: find.byKey(const ValueKey('verlaufsliste')),
            matching: find.textContaining('Bis morgen um zehn'))
        .hitTestable()
        .last;
    // Unter dem Finger gehalten, am Rechner die rechte Maustaste.
    Glas.instanz.stand.value.hand
        ? await tester.longPress(letzte)
        : await tester.tap(letzte, buttons: kSecondaryButton);
    await warte(tester);
    await tippe(tester, find.text(textFuer('de', 'reply')).last);
    await tester.runAsync(kern.disconnect);
    st.geplante[ben] = [
      for (final id in ['p1', 'p2', 'p3'])
        Message(
            id: id, chatId: ben, senderId: 'ich', text: 'Plan $id', isMine: true, timestamp: um,
            geplantFuer: um, status: MessageStatus.sending),
    ];
    st.ohneNetzSeit = DateTime.now().subtract(const Duration(minutes: 1));
    kern.simuliereTippen(ben, true);
    await warte(tester);
  }

  final leisten = [
    find.text('3 geplante Nachrichten'),
    find.text(textFuer('de', 'n_leitung.keineVerbindung')),
    find.textContaining('Antwort auf'),
  ];

  for (final (name, groesse, tastatur) in const [
    ('klein', Size(360, 640), 300.0),
    ('quer', Size(915, 412), 261.0),
  ]) {
    testWidgets('ANDROID $name MIT TASTATUR: nichts steht im Kopf, das Feld bleibt', (tester) async {
      await auf(tester, (name: name, art: TargetPlatform.android, browser: false, hand: true,
          groesse: groesse), () async {
        await volleLeisten(tester);
        for (final l in leisten) {
          expect(l.hitTestable(), findsOneWidget, reason: 'ohne Tastatur ist Platz: $l');
        }
        tester.view.viewInsets = FakeViewPadding(bottom: tastatur);
        for (final text in ['', 'Eine lange Nachricht, die ueber mehrere Zeilen laeuft. ' * 6]) {
          await tester.enterText(feld, text);
          await warte(tester);
          expect(tester.takeException(), isNull);
          // QUER WEICHT DER KOPF, solange etwas zu beantworten ist.
          final knopf = find.byKey(const ValueKey('frist-knopf'));
          expect(knopf, name == 'quer' ? findsNothing : findsOneWidget);
          final kopf = name == 'quer' ? 24.0 : tester.getRect(knopf).bottom;
          final alles = [
            for (final e in find.byType(GlasForm).evaluate())
              if (e.renderObject case final RenderBox b
                  when !b.size.isEmpty && (e.widget as GlasForm).kante == null)
                b.localToGlobal(Offset.zero) & b.size,
          ].where((r) => r.center.dy > kopf);
          for (final r in alles) {
            expect(r.top, greaterThanOrEqualTo(kopf), reason: '$r, Kopf bis $kopf');
          }
          // Das Feld steht ueber der Tastatur und ist mindestens eine Zeile hoch.
          final z = tester.getRect(zeile);
          expect(z.bottom, lessThanOrEqualTo(groesse.height - tastatur));
          expect(z.height, greaterThanOrEqualTo(44));
          // Was weg ist, ist ganz weg: auch fuer den Finger.
          for (final l in leisten) {
            for (final e in l.evaluate()) {
              final b = e.renderObject! as RenderBox;
              final oben = b.localToGlobal(Offset.zero).dy;
              if (oben < kopf) expect(l.hitTestable(), findsNothing);
            }
          }
        }
        // DIE ANTWORT GEHT VOR, und die Umbrueche im Text bleiben.
        await tester.enterText(feld, 'eins\nzwei\ndrei');
        await warte(tester);
        expect(tester.widget<TextField>(feld).controller!.text, 'eins\nzwei\ndrei');
        expect(leisten[2].hitTestable(), findsOneWidget);
        // Die Vorschlaege zu dem, was man gerade tippt, gehen auch ihr vor.
        await tester.enterText(feld, '/');
        await warte(tester);
        expect(find.text('/timer').hitTestable(), findsOneWidget);
        await tester.enterText(feld, 'eins');
        await warte(tester);
        // Ohne Antwort ist der Kopf wieder da.
        await tippe(tester, find.descendant(of: zeile, matching: find.byType(TextField)));
        await tippe(tester, find.bySemanticsLabel(textFuer('de', 'cancel')).last);
        await warte(tester);
        expect(leisten[2], findsNothing);
        expect(find.byKey(const ValueKey('frist-knopf')).hitTestable(), findsOneWidget);
        tester.view.viewInsets = FakeViewPadding.zero;
        await warte(tester);
      });
    });
  }

  // MIT GROSSER SCHRIFT IST DAS FELD HOEHER als ein Knopf: von "Gyros" war sonst nur die obere
  // Haelfte zu sehen, sobald etwas darueber stand.
  for (final (name, groesse, tastatur) in const [
    ('klein', Size(360, 640), 300.0),
    ('hoch', Size(412, 915), 336.0),
    ('quer', Size(915, 412), 261.0),
  ]) {
    for (final schrift in [1.0, 1.15, 1.3, 1.5, 2.0]) {
      testWidgets('ANDROID $name, Schrift $schrift, MIT TASTATUR: eine Zeile ist ganz zu lesen',
          (tester) async {
        await auf(tester, schrift: schrift, (name: name, art: TargetPlatform.android, browser: false,
            hand: true, groesse: groesse), () async {
          await volleLeisten(tester);
          tester.view.viewInsets = FakeViewPadding(bottom: tastatur);
          for (final text in ['Gyros', '/', 'Gyros und mehr, viel mehr davon. ' * 6]) {
            await tester.enterText(feld, text);
            await warte(tester);
            expect(tester.takeException(), isNull);
            final e = tester.state<EditableTextState>(
                find.descendant(of: feld, matching: find.byType(EditableText)));
            expect(tester.getRect(feld).height,
                greaterThanOrEqualTo(e.renderEditable.preferredLineHeight - .5),
                reason: 'bei "${text.split(' ').first}" ist die Zeile abgeschnitten');
            expect(tester.getRect(zeile).bottom, lessThanOrEqualTo(groesse.height - tastatur));
            if (text != 'Gyros') continue;
            // Worauf man antwortet, steht ganz da oder gar nicht.
            final satz = find.descendant(
                of: find.byWidgetPredicate((w) => w is TextFieldTapRegion),
                matching: find.textContaining('Bis morgen um zehn'));
            for (final x in satz.hitTestable().evaluate()) {
              final kasten = tester.getRect(find
                  .ancestor(of: find.byWidget(x.widget), matching: find.byType(GlasForm))
                  .first);
              final r = tester.getRect(find.byWidget(x.widget));
              expect(r.bottom, lessThanOrEqualTo(kasten.bottom + .5));
              expect(r.top, greaterThanOrEqualTo(kasten.top - .5));
            }
            expect(satz.hitTestable(), findsOneWidget);
          }
          tester.view.viewInsets = FakeViewPadding.zero;
          await warte(tester);
        });
      });
    }
  }

  // AUF EINEM KLEINEN HANDY stand das ganze Menue links ausserhalb des Bildes, samt "Antworten"
  // und "Löschen".
  for (final groesse in const [
    Size(320, 568), Size(360, 592), Size(360, 740), Size(412, 915), Size(640, 360), Size(915, 412),
  ]) {
    for (final schrift in [1.0, 1.5, 2.0]) {
      testWidgets('ANDROID ${groesse.width.toInt()}x${groesse.height.toInt()}, Schrift $schrift: '
          'GEHALTENE NACHRICHT, jeder Befehl ist zu erreichen', (tester) async {
        await auf(tester, schrift: schrift, (name: 'Handy', art: TargetPlatform.android,
            browser: false, hand: true, groesse: groesse), () async {
          await zuBen(tester);
          for (final (text, befehle) in [
            ('Bis morgen um zehn', ['reply', 'weiterleiten.aktion', 'edit', 'deleteAll', 'deleteMe']),
            ('Du bist die Beste', ['reply', 'weiterleiten.aktion', 'deleteMe']),
          ]) {
            final blase = find.descendant(
                of: find.byKey(const ValueKey('verlaufsliste')), matching: find.textContaining(text));
            await Scrollable.ensureVisible(blase.evaluate().last, alignment: .5);
            await warte(tester);
            await tester.longPress(blase.hitTestable().last);
            await warte(tester);
            expect(tester.takeException(), isNull);
            final menue = find.byKey(const ValueKey('maus-menue'));
            expect(menue, findsOneWidget);
            for (final b in befehle) {
              final zeile = find.descendant(of: menue, matching: find.text(textFuer('de', b)));
              expect(zeile, findsOneWidget, reason: b);
              await tester.ensureVisible(zeile);
              await warte(tester);
              expect(zeile.hitTestable(), findsOneWidget, reason: '$b ist nicht zu erreichen');
              final r = tester.getRect(zeile);
              expect(r.left, greaterThanOrEqualTo(0), reason: b);
              expect(r.right, lessThanOrEqualTo(groesse.width), reason: b);
            }
            await tester.tapAt(const Offset(2, 2));
            await warte(tester);
            expect(menue, findsNothing);
          }
        });
      });
    }
  }

  for (final s in [_systeme.first, _systeme.firstWhere((s) => s.name == 'Linux')]) {
    for (final dunkel in [false, true]) {
      testWidgets('${s.name}, ${dunkel ? 'dunkel' : 'hell'}: IN DEN LEISTEN IST ALLES ZU LESEN, '
          'auch vor einem Foto', (tester) async {
        await auf(tester, s, glas: stand(s, dunkel: dunkel), () async {
          await volleLeisten(tester);
          for (final l in leisten) {
            final satz = tester.widget<RichText>(
                find.descendant(of: l, matching: find.byType(RichText), matchRoot: true));
            final farbe = satz.text.style!.color!.toARGB32();
            expect(schlechtester(farbe, dunkel: dunkel, hand: s.hand), greaterThanOrEqualTo(4.5),
                reason: '${satz.text.toPlainText()}: ${farbe.toRadixString(16)}');
          }
        });
      });
    }
  }

  testWidgets('ANDROID: EINE MELDUNG STEHT UEBER DER TASTATUR UND UEBER DEM FELD', (tester) async {
    await auf(tester, _systeme.first, () async {
      await zuBen(tester);
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await warte(tester);
      zeigeMeldung(tester, zeile);
      await warte(tester);
      final meldung = find.descendant(of: find.byType(SnackBar), matching: find.byType(Material));
      expect(meldung, findsWidgets);
      final r = tester.getRect(meldung.first);
      expect(r.bottom, lessThanOrEqualTo(tester.getRect(zeile).top));
      expect(r.top, greaterThan(0));
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pump(const Duration(seconds: 5));
    });
  });

  // ---- Wann ----

  testWidgets('ANDROID: WAS DAS RAD ZEIGT, GILT. Eine vergangene Zeit schliesst das Blatt nicht',
      (tester) async {
    final stunde = DateTime.now().hour;
    if (stunde < 2 || stunde > 21) return markTestSkipped('um Mitternacht ist der Tag ein anderer');
    await auf(tester, _systeme.first, () async {
      await zuBen(tester);
      await tester.enterText(feld, 'Bis dann');
      await warte(tester);
      await tippe(tester, zeichen('plus').last);
      await tippe(tester, find.text(textFuer('de', 'scheduleTitle')).last);
      final walzen = find.descendant(
          of: find.byKey(const ValueKey('zeit-rad')), matching: find.byType(ListWheelScrollView));
      // Zwei Stunden zurueck: das ist vorbei, das Rad rollt auf jetzt.
      await tester.drag(walzen.at(1), const Offset(0, 64), touchSlopY: 0, warnIfMissed: false);
      // SOFORT DANACH, noch waehrend es zurueckrollt.
      await tester.tap(find.byKey(const ValueKey('zeit-fertig')));
      await warte(tester);
      await warte(tester);
      expect(find.byKey(const ValueKey('zeit-rad')), findsOneWidget);
      expect(find.text(textFuer('de', 'schedulePast')), findsOneWidget);
      expect(st.geplante.values.expand((v) => v), isEmpty);
      // Weiter in die Zukunft: der Satz geht, und es wird geplant.
      await tester.drag(walzen.first, const Offset(0, -64), touchSlopY: 0, warnIfMissed: false);
      await warte(tester);
      expect(find.text(textFuer('de', 'schedulePast')), findsNothing);
      await tippe(tester, find.byKey(const ValueKey('zeit-fertig')));
      final um = st.geplante.values.expand((v) => v).single.geplantFuer!.toLocal();
      expect(um.isAfter(DateTime.now()), isTrue);
      expect(um.difference(DateTime.now()).inHours, inInclusiveRange(40, 50));
      await tester.pump(const Duration(seconds: 8));
    });
  });

  testWidgets('LINUX: TAB GEHT VOM TAG ZUR UHRZEIT, nicht auf einen Pfeil', (tester) async {
    await auf(tester, _systeme.firstWhere((s) => s.name == 'Linux'), () async {
      await zuBen(tester);
      await tester.enterText(feld, 'Bis dann');
      await warte(tester);
      await tippe(tester, zeichen('plus').last);
      await tippe(tester, find.text(textFuer('de', 'scheduleTitle')).last);
      bool imFeld(String key) {
        final wo = FocusManager.instance.primaryFocus!.context!;
        var da = false;
        wo.visitAncestorElements((e) {
          da |= e.widget.key == ValueKey(key);
          return !da;
        });
        return da;
      }

      expect(imFeld('zeit-tag'), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(imFeld('zeit-uhr'), isTrue);
      Navigator.of(tester.element(find.byKey(const ValueKey('zeit-fenster')))).pop();
      await warte(tester);
    });
  });

  // ---- Kleineres ----

  for (final s in _systeme.where((s) => !s.name.contains('quer'))) {
    testWidgets('${s.name}: IM GRUPPENBLATT IST DER SATZ ZUR FRIST GANZ ZU SEHEN', (tester) async {
      await auf(tester, s, () async {
        await zuBen(tester, wer: 'Wochenende am See');
        await tippe(tester, find.byWidgetPredicate((w) => w is Semantics &&
            (w.properties.label ?? '').startsWith('Infos zur Gruppe')).first);
        final satz = find.text('Für Nachrichten, die du ab jetzt hier schreibst.');
        await tester.ensureVisible(satz);
        await warte(tester);
        final wahl = find.byKey(const ValueKey('gruppe-frist'));
        final kopf = tester.getRect(find.text('Selbstlöschende Nachrichten').last);
        expect(tester.getRect(satz).left, kopf.left, reason: 'nicht unter der Ueberschrift');
        expect(tester.getRect(satz).top - tester.getRect(wahl).bottom, greaterThanOrEqualTo(6));
        // Kein Kasten darum, dessen runde Ecke etwas abschneidet.
        final ecken = find.ancestor(of: satz, matching: find.byType(ClipRSuperellipse));
        for (final e in ecken.evaluate()) {
          expect(tester.getRect(find.byWidget(e.widget)).height, greaterThan(200));
        }
      });
    });
  }

  testWidgets('LINUX: EMOJI IN DER CHATLISTE SIND BUNT', (tester) async {
    await auf(tester, _systeme.firstWhere((s) => s.name == 'Linux'), () async {
      final clara = st.kontakte.firstWhere((k) => st.spitznameVon(k.id) == 'Clara Winter').id;
      await tester.runAsync(() async {
        kern.simuliereNachricht(Message(
            id: 'bunt', chatId: clara, senderId: clara, text: 'Bis gleich 😀', isMine: false,
            timestamp: DateTime.now().toUtc(), status: MessageStatus.delivered));
        await Future<void>.delayed(const Duration(milliseconds: 30));
      });
      await warte(tester);
      final schriften = <String?>[];
      for (final t in tester.widgetList<RichText>(find.byType(RichText))) {
        t.text.visitChildren((span) {
          if (span is TextSpan && (span.text ?? '').contains('😀')) schriften.add(span.style?.fontFamily);
          return true;
        });
      }
      expect(schriften, isNotEmpty);
      expect(schriften, everyElement('Noto Color Emoji'));
    });
  });

  testWidgets('LINUX: „Alles löschen“ ist rot, und beide Knoepfe fuellen ihre Haelfte', (tester) async {
    await auf(tester, _systeme.firstWhere((s) => s.name == 'Linux'), () async {
      await tippe(tester, reiter('set'));
      final knopf = find.text(textFuer('de', 'panic'));
      await tester.scrollUntilVisible(knopf, 300, scrollable: find.descendant(
          of: find.byKey(const ValueKey('bild-set')), matching: find.byType(Scrollable)).first);
      await warte(tester);
      await tippe(tester, knopf);
      final k = [
        for (final t in ['cancel', 'delete'])
          find.ancestor(of: find.text(textFuer('de', t)), matching: find.byType(AppleKapsel)).last,
      ];
      expect(tester.widget<AppleKapsel>(k[1]).warnend, isTrue);
      expect(tester.widget<AppleKapsel>(k[1]).haupt, isTrue);
      final a = tester.getRect(k[0]), b = tester.getRect(k[1]);
      expect(a.width, b.width);
      expect(b.left - a.right, closeTo(8, 1));
    });
  });

  testWidgets('MIT SEHR GROSSER SCHRIFT stehen die Knoepfe einer Rueckfrage untereinander',
      (tester) async {
    await auf(tester, _systeme.first, voll: false, schrift: 1.8, () async {
      showDialog<void>(
          context: tester.element(find.byType(Scaffold).first),
          builder: (_) => Rueckfrage(title: const Text('Frage'), actions: [
                TextButton(onPressed: () {}, child: const Text('Abbrechen')),
                TextButton(onPressed: () {}, child: const Text('Löschen')),
              ]));
      await warte(tester);
      expect(tester.getCenter(find.text('Löschen')).dy,
          lessThan(tester.getCenter(find.text('Abbrechen')).dy));
    });
  });

  testWidgets('HOHER KONTRAST DES SYSTEMS: alles deckend, kein Filter', (tester) async {
    for (final s in [_systeme.first, _systeme.firstWhere((s) => s.name == 'Linux')]) {
      await auf(tester, s, glas: stand(s, kontrast: true), () async {
        await zuBen(tester);
        final filter = <Layer>[];
        void geh(Layer l) {
          if (l is BackdropFilterLayer) filter.add(l);
          if (l is ContainerLayer) {
            for (var k = l.firstChild; k != null; k = k.nextSibling) {
              geh(k);
            }
          }
        }

        geh(tester.binding.renderViews.first.debugLayer!);
        expect(filter, isEmpty, reason: s.name);
        expect(GlasWerte.deckt, isTrue);
      });
      st.dispose();
      kern = FakeMessengerCore()..simulateExistingIdentity = true;
      st = AppState(kern);
    }
  });

  testWidgets('HELL UND DUNKEL FOLGEN DEM SYSTEM, auch im Lauf', (tester) async {
    final s = _systeme.first;
    await auf(tester, s, () async {
      expect(farben(tester)!.dunkel, isFalse);
      Glas.instanz.stand.value = stand(s, dunkel: true);
      await warte(tester);
      expect(farben(tester)!.dunkel, isTrue);
      expect(farben(tester)!.grund, const Color(0xFF000000));
    });
  });

  testWidgets('ANDROID: IM HELLEN GEWECKT, IM DUNKELN GEOEFFNET: auch die Knoepfe sind dunkel',
      (tester) async {
    final s = _systeme.first;
    // Wie main.dart beim Wecken ohne Bildschirm: das Thema steht fest, die Seite gibt es noch nicht.
    final vorher = anzeigeThema.value;
    addTearDown(() => anzeigeThema.value = vorher);
    anzeigeThema.value =
        bauThemen(glas: stand(s)).firstWhere((t) => t.id == liquidGlassId);
    await auf(tester, s, () async {
      expect(farben(tester)?.dunkel, isTrue, reason: 'sonst dunkle Schrift auf dunklem Grund');
      expect(anzeigeThema.value.apple?.dunkel, isTrue);
    }, glas: stand(s, dunkel: true));
  });

  testWidgets('WINDOWS UND LINUX: die Titelleiste nimmt die Farbe an und gibt sie wieder her',
      (tester) async {
    final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const kanal = MethodChannel('bitdm/fenster');
    final farbe = <Object?>[];
    bote.setMockMethodCallHandler(kanal, (c) async {
      if (c.method == 'titelfarbe') farbe.add((c.arguments as Map)['farbe']);
      return null;
    });
    addTearDown(() => bote.setMockMethodCallHandler(kanal, null));
    final s = _systeme.firstWhere((s) => s.name == 'Windows');
    await auf(tester, s, () async {
      Glas.instanz.stand.value = stand(s, dunkel: true);
      await warte(tester);
      expect(farbe.last, 0xFF1E1E1E);
      Glas.instanz.stand.value = stand(s);
      await warte(tester);
      expect(farbe.last, 0xFFFFFFFF);
      await tester.runAsync(
          () => st.setzeEinstellungen(st.einstellungen.copyWith(thema: 'nocturne')));
      await warte(tester);
      expect(farbe.last, isNull);
    });
  });

  // DIE ANDEREN THEMEN BLEIBEN, WIE SIE SIND: ob es "Glas" hier gibt oder nicht, darf man ihnen
  // nicht ansehen.
  for (final s in _systeme.where((s) => !s.name.contains('schmal') && !s.name.contains('klein'))) {
    testWidgets('${s.name}: ein anderes Thema sieht aus wie ohne "Glas"', (tester) async {
      Future<List<Uint8List>> bilder(GlasStand glas) async {
        final aus = <Uint8List>[];
        Future<void> bild() async {
          final r = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
          final i = (await tester.runAsync(() => r.toImage(Offset.zero & s.groesse)))!;
          final d = await tester.runAsync(() => i.toByteData(format: ui.ImageByteFormat.rawRgba));
          aus.add(d!.buffer.asUint8List());
        }

        await auf(tester, s, thema: 'papier', glas: glas, () async {
          await bild();
          await zuBen(tester);
          await bild();
        });
        st.dispose();
        kern = FakeMessengerCore()..simulateExistingIdentity = true;
        st = AppState(kern);
        return aus;
      }

      // IN DERSELBEN MINUTE: in der Liste stehen Uhrzeiten, und sprang sie zwischen den Bildern um,
      // wichen ihre Ziffern ab (28.12.2026, zweimal im vollen Lauf).
      late List<Uint8List> ohne, mit;
      int minute;
      do {
        minute = DateTime.now().minute;
        ohne = await bilder(const GlasStand());
        mit = await bilder(stand(s));
      } while (DateTime.now().minute != minute);
      for (final (i, b) in ohne.indexed) {
        // Wo sie abweichen, nicht nur dass.
        var n = 0;
        Rect? wo;
        for (var k = 0; k < b.length; k += 4) {
          if (b[k] == mit[i][k] && b[k + 1] == mit[i][k + 1] && b[k + 2] == mit[i][k + 2]) continue;
          n++;
          final punkt = Rect.fromLTWH((k ~/ 4 % s.groesse.width).toDouble(),
              (k ~/ 4 ~/ s.groesse.width).toDouble(), 1, 1);
          wo = wo?.expandToInclude(punkt) ?? punkt;
        }
        expect(n, 0, reason: 'Bild $i weicht ab bei $wo');
      }
    });
  }
}
