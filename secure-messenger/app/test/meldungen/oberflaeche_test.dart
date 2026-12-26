// oberflaeche_test.dart — was die App ueber Empfang und Hinweise fragt und
// sagt, und wohin das Antippen einer Meldung fuehrt.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/empfang.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/buehne.dart';
import 'package:bitdm/texte/n_meldungen.dart';
import 'package:bitdm/core/webseite.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'hilfen.dart';

import '../support/einst.dart';

const _bob = 'bitdmDEMObob4rb9nkm3jwd7xlp2qcv8hfy5ztb8vqd';
const _pw = 'Kupfer-Regen-Turm-Zaun-9042';

void main() {
  late Aufbau a;
  final en = texteMeldungen['en']!;
  String k(String s) => en['n_meldungen.$s']!;

  setUp(() async => a = await Aufbau.neu());
  tearDown(() => a.raeumeAuf());

  Future<void> warte(WidgetTester t) async {
    for (var i = 0; i < 4; i++) {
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

  Future<void> passwortEinrichten(WidgetTester t) async {
    await t.tap(find.text('SETTINGS'));
    await warte(t);
    await oeffneGruppe(t, 'sperre');
    final zeile = find.text('App password').first;
    await t.ensureVisible(zeile);
    await t.pump();
    await t.tap(zeile);
    await warte(t);
  }

  testWidgets('Weggelegt ohne Sperre: die zwoelf Woerter sind beim Zurueckkommen zu',
      (t) async {
    final schutz = <bool>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('bitdm/fenster'), (ruf) async {
      if (ruf.method != 'setzeScreenshotSperre') return null;
      schutz.add((ruf.arguments as Map)['an'] as bool);
      return true;
    });
    await t.binding.setSurfaceSize(const Size(420, 1800));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.runAsync(() => a.st.boot());
    await t.runAsync(() => a.st.setzeEinstellungen(a.st.einstellungen
        .copyWith(sprache: 'en', blockScreenshots: false)));
    await t.pumpWidget(
        Buehne(state: a.st, oberflaeche: (_) => BitApp(state: a.st)));
    await warte(t);
    await t.tap(find.text('SETTINGS'));
    await warte(t);
    await oeffneGruppe(t, 'konto');
    await t.ensureVisible(find.byKey(const ValueKey('woerter-zeigen')));
    await t.tap(find.byKey(const ValueKey('woerter-zeigen')));
    await warte(t);
    final fenster = find.byKey(const ValueKey('woerter-dialog'));

    // Nur verdeckt, etwa vom Fingerabdruck-Dialog: bleibt offen.
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await warte(t);
    expect(fenster, findsOneWidget);
    expect(schutz.last, isTrue);

    for (final z in [
      AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused,
      AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(z);
    }
    // SCHON IM ERSTEN BILD weg, nicht erst nach dem Ausblenden.
    await t.pump();
    expect(a.st.gesperrt, isFalse, reason: 'sonst prueft das hier nur die Sperre');
    expect(fenster, findsNothing);
    await warte(t);
    expect(schutz.last, isFalse, reason: 'der Bildschirmschutz bliebe sonst an');
    expect(find.byKey(const ValueKey('woerter-zeigen')), findsOneWidget);
    // Der Kern der Attrappe verbindet beim Wiederkommen neu; auslaufen lassen.
    for (var i = 0; i < 3; i++) {
      await t.pump(const Duration(seconds: 20));
    }
  });

  testWidgets('Fenster zu bei offenen zwoelf Woertern: der Dialog endet ordentlich',
      (t) async {
    // Wird die Oberflaeche nur weggeworfen, kehrt showDialog nie zurueck und
    // nichts danach laeuft: hier bliebe der Bildschirmschutz fuer immer an;
    // ein Einmal-Bild gaelte weiter als ungesehen.
    final schutz = <bool>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('bitdm/fenster'), (ruf) async {
      if (ruf.method != 'setzeScreenshotSperre') return null;
      schutz.add((ruf.arguments as Map)['an'] as bool);
      return true;
    });
    await t.binding.setSurfaceSize(const Size(420, 1800));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.runAsync(() => a.st.boot());
    await t.runAsync(() => a.st.setzeEinstellungen(a.st.einstellungen
        .copyWith(sprache: 'en', blockScreenshots: false)));
    await t.pumpWidget(
        Buehne(state: a.st, oberflaeche: (_) => BitApp(state: a.st)));
    await warte(t);
    await t.tap(find.text('SETTINGS'));
    await warte(t);
    await oeffneGruppe(t, 'konto');
    await t.ensureVisible(find.byKey(const ValueKey('woerter-zeigen')));
    await t.tap(find.byKey(const ValueKey('woerter-zeigen')));
    await warte(t);
    expect(find.byKey(const ValueKey('woerter-dialog')), findsOneWidget);
    expect(schutz.last, isTrue);

    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.detached);
    await warte(t);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await warte(t);
    expect(find.byKey(const ValueKey('woerter-dialog')), findsNothing);
    expect(schutz.last, isFalse);
    // Der Kern der Attrappe verbindet beim Wiederkommen neu; auslaufen lassen.
    for (var i = 0; i < 3; i++) {
      await t.pump(const Duration(seconds: 1));
    }
  });

  group('Die Frage nach der Frist', () {
    Future<void> ersterFaktor(WidgetTester t) async {
      await passwortEinrichten(t);
      final felder = find.byType(TextField);
      await t.enterText(felder.at(felder.evaluate().length - 2), _pw);
      await t.enterText(felder.last, _pw);
      await t.pump();
      await t.tap(find.text('SET UP').last);
      // Das Passwort braucht echte Rechenzeit und mehrere Schritte; auf einem vollen
      // Rechner reichten 100 Runden nicht immer.
      for (var i = 0; i < 400 && a.st.faktoren.isEmpty; i++) {
        await t.runAsync(() => ruhig(50));
        await t.pump(const Duration(milliseconds: 20));
      }
      await warte(t);
    }

    testWidgets('kommt nach der ersten Sperre; "5 Minuten" gilt sofort', (t) async {
      await starte(t);
      await ersterFaktor(t);
      expect(a.st.faktoren, isNotEmpty);
      expect(find.byKey(const ValueKey('sperre-frage')), findsOneWidget);
      await t.tap(find.text(k('sperre5').toUpperCase()));
      // Die Frist gilt, sobald sie auf der Platte steht. Wie lange das dauert,
      // haengt am Rechner; 100 ms reichten unter Last nicht immer.
      for (var i = 0; i < 50 && a.st.sperrfristAlsZahl != 300; i++) {
        await t.runAsync(() => ruhig(50));
        await t.pump(const Duration(milliseconds: 20));
      }
      await warte(t);
      expect(find.byKey(const ValueKey('sperre-frage')), findsNothing);
      expect(a.st.sperrfristAlsZahl, 300);
      expect(a.st.empfangMoeglich, isTrue);
    });

    testWidgets('weggewischt bleibt es bei "sofort"', (t) async {
      await starte(t);
      await ersterFaktor(t);
      expect(find.byKey(const ValueKey('sperre-frage')), findsOneWidget);
      await t.tapAt(const Offset(200, 20));
      await warte(t);
      expect(a.st.sperrfristAlsZahl, 0);
    });

    testWidgets('nicht, wenn der Empfang aus ist', (t) async {
      await starte(t);
      await t.runAsync(() => a.st.setzeEmpfangsTakt(EmpfangsTakt.aus));
      await warte(t);
      await ersterFaktor(t);
      expect(a.st.faktoren, isNotEmpty);
      expect(find.byKey(const ValueKey('sperre-frage')), findsNothing);
    });
  });

  group('Die Erlaubnis fuer Hinweise', () {
    testWidgets('beim Senden einer Anfrage wird gefragt, mit Grund', (t) async {
      a.meldungen.android.an = false;
      await starte(t);
      await t.tap(find.bySemanticsLabel('Add contact').first);
      await warte(t);
      await t.enterText(find.byType(TextField).first, 'bitdmDEMOneu5qp2m9x4tvb8hrsj3nc5wdy6zfmq2lx');
      await t.pump();
      await t.tap(find.text('SEND REQUEST'));
      await warte(t);
      expect(find.byKey(const ValueKey('hinweis-frage')), findsOneWidget);
      expect(find.text(k('erlaubnisAnfrage')), findsOneWidget);
      expect(a.meldungen.android.gefragt, 0, reason: 'Android fragt erst nach dem Ja');
      await t.tap(find.text(k('erlaubnisJa').toUpperCase()));
      await warte(t);
      expect(a.meldungen.android.gefragt, 1);
      expect(a.st.einstellungen.hinweisStand, 1);
    });

    testWidgets('schon erlaubt: keine Frage', (t) async {
      await starte(t);
      await t.runAsync(() => ruhig(1700));
      await warte(t);
      await t.tap(find.text('ACCEPT').first);
      await warte(t);
      expect(find.byKey(const ValueKey('hinweis-frage')), findsNothing);
    });

    testWidgets('Nein: eine Karte in der Liste, wegklickbar; in den Einstellungen bleibt es',
        (t) async {
      a.meldungen.android
        ..an = false
        ..antwort = false;
      await starte(t);
      await t.runAsync(() => ruhig(1700));
      await warte(t);
      await t.tap(find.text('ACCEPT').first);
      await warte(t);
      await t.tap(find.text(k('erlaubnisNein').toUpperCase()));
      await warte(t);
      expect(a.meldungen.android.gefragt, 0);
      await t.tap(find.text('‹').first);
      await warte(t);
      expect(find.byKey(const ValueKey('hinweise-aus-karte')), findsOneWidget);
      await t.tap(find.text(k('ausWeg').toUpperCase()));
      await warte(t);
      expect(find.byKey(const ValueKey('hinweise-aus-karte')), findsNothing);
      expect(a.st.einstellungen.hinweisStand, 2);

      await t.tap(find.text('SETTINGS'));
      await warte(t);
      expect(find.byKey(const ValueKey('hinweise-aus')), findsOneWidget);
    });

    testWidgets('"Einschalten" fuehrt in die Einstellungen des Geraets, wenn Android '
        'nicht mehr fragt', (t) async {
      a.meldungen.android
        ..an = false
        ..antwort = false;
      await starte(t);
      await t.tap(find.text('SETTINGS'));
      await warte(t);
      final knopf = find.text(k('ausKnopf').toUpperCase());
      await t.ensureVisible(knopf);
      await t.pump();
      await t.tap(knopf);
      await warte(t);
      expect(a.wecker.einstellungenGeoeffnet, 1);

      // Dort eingeschaltet und zurueck: der Hinweis ist weg.
      a.meldungen.android.an = true;
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await warte(t);
      expect(find.byKey(const ValueKey('hinweise-aus')), findsNothing);
    });

    for (final geht in const [true, false]) {
      testWidgets('AM MAC geht die Seite der Systemeinstellungen auf, und nur wenn '
          'nicht, steht das da ($geht)', (t) async {
        final gerufen = <String>[];
        Webseite.attrappe = (ziel) async {
          gerufen.add('$ziel');
          return geht;
        };
        debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
        try {
          a.st.empfangswecker = null;
          a.meldungen.android
            ..an = false
            ..antwort = false;
          await starte(t);
          await t.tap(find.text('SETTINGS'));
          await warte(t);
          final knopf = find.text(k('ausKnopf').toUpperCase());
          await t.ensureVisible(knopf);
          await t.pump();
          await t.tap(knopf);
          await warte(t);
          expect(gerufen, [startsWith('x-apple.systempreferences:')]);
          expect(find.text(k('ausGehtNicht')), geht ? findsNothing : findsOneWidget);
        } finally {
          debugDefaultTargetPlatformOverride = null;
          Webseite.attrappe = null;
        }
      });
    }
  });

  group('Der Empfang laeuft nicht wie eingestellt', () {
    testWidgets('die Einstellungen sagen es', (t) async {
      await starte(t);
      await t.runAsync(() => a.st.setzeEmpfangsTakt(EmpfangsTakt.staendig));
      a.st.empfangsHindernis = 'zeitAbgelaufen';
      await t.tap(find.text('SETTINGS'));
      await warte(t);
      await oeffneGruppe(t, 'meldungen');
      expect(find.byKey(const ValueKey('empfang-hindernis')), findsOneWidget);
      expect(find.text(k('hindernis')), findsOneWidget);
    });
  });

  testWidgets('die Uhr der Ruhezeit spricht Deutsch und kennt kein AM/PM', (t) async {
    await starte(t, sprache: 'de');
    await t.runAsync(() =>
        a.st.setzeEinstellungen(a.st.einstellungen.copyWith(ruheAn: true)));
    await warte(t);
    await t.tap(find.text('EINSTELLUNGEN'));
    await warte(t);
    await oeffneGruppe(t, 'meldungen');
    final von = find.textContaining('22:00').first;
    await t.ensureVisible(von);
    await t.pump();
    await t.tap(von);
    await warte(t);
    expect(find.text('Übernehmen'), findsOneWidget);
    expect(find.text('Cancel'), findsNothing);
    expect(find.text('AM'), findsNothing);
  });

  group('Antippen einer Meldung', () {
    testWidgets('oeffnet den Chat', (t) async {
      await starte(t);
      a.st.nimmAntippen(a.st.meldeZiele.merke(_bob));
      await warte(t);
      expect(a.st.sprungziel, isNull);
      expect(a.st.offeneUnterhaltung, _bob);
    });

    testWidgets('gesperrt: erst nach dem Entsperren', (t) async {
      await starte(t);
      await t.runAsync(() => a.st.fuegePasswortHinzu(_pw));
      await t.runAsync(() => a.st.sperreWieder());
      await warte(t);
      a.st.nimmAntippen(a.st.meldeZiele.merke(_bob));
      await warte(t);
      expect(a.st.offeneUnterhaltung, isNull);
      expect(a.st.sprungziel, isNotNull);
      await t.runAsync(() => a.st.entsperreMitPasswort(_pw));
      await warte(t);
      expect(a.st.gesperrt, isFalse);
      expect(a.st.offeneUnterhaltung, _bob);
    });

    testWidgets('den Chat gibt es nicht mehr: zur Liste, kein leerer Chat', (t) async {
      await starte(t);
      await t.tap(find.text('SETTINGS'));
      await warte(t);
      a.st.nimmAntippen(a.st.meldeZiele.merke('bitdmDEMOweg'));
      await warte(t);
      expect(a.st.offeneUnterhaltung, isNull);
      expect(find.byKey(const ValueKey('hinweise-aus')), findsNothing);
      expect(find.text('SEARCH'), findsNothing);
      expect(a.st.sprungziel, isNull);
    });
  });

  // Kein Ueberlauf: kleinstes und uebliches Handy, Fenster am Rechner, grosse
  // Schrift, beide Sprachen. Ein gelb-schwarzer Balken laesst den Test fallen.
  group('Groessen', () {
    // DIE ECHTEN SCHRIFTEN: in der Testschrift ist jedes Zeichen so breit wie
    // hoch, und die Kopfzeile liefe bei doppelter Groesse nur dort ueber.
    setUpAll(() async {
      for (final (name, datei) in const [
        ('Doto', 'Doto.ttf'),
        ('Chivo Mono', 'ChivoMono.ttf'),
      ]) {
        final daten = File('assets/fonts/$datei').readAsBytesSync();
        await (FontLoader(name)
              ..addFont(Future.value(ByteData.sublistView(daten))))
            .load();
      }
    });

    testWidgets('die Wahl des Empfangs bricht nicht mitten im Wort', (t) async {
      // So hoch, dass die ganze Seite auf einmal dasteht.
      await starte(t, groesse: const Size(360, 6000), schrift: 2, sprache: 'de');
      // Links antippen: rechts liegt der Knopf der Testfassung darueber.
      await t.tapAt(t.getTopLeft(find.text('EINSTELLUNGEN')) + const Offset(6, 6));
      await warte(t);
      await oeffneGruppe(t, 'meldungen');
      final absatz = t.renderObject<RenderParagraph>(
          find.descendant(of: find.text('Ständig'), matching: find.byType(RichText)));
      expect(
          absatz.getBoxesForSelection(
              const TextSelection(baseOffset: 0, extentOffset: 7)),
          hasLength(1));
    });

    for (final g in const [Size(360, 640), Size(411, 891), Size(1280, 800)]) {
      for (final s in const [1.0, 1.5, 2.0]) {
        for (final spr in const ['de', 'en']) {
          testWidgets('${g.width.toInt()}x${g.height.toInt()} Schrift $s $spr', (t) async {
            if (g.width > 1000) {
              debugDefaultTargetPlatformOverride = TargetPlatform.windows;
            }
            try {
              a.meldungen.android
                ..an = false
                ..antwort = false;
              await starte(t, groesse: g, schrift: s, sprache: spr);
              expect(find.byKey(const ValueKey('hinweise-aus-karte')), findsOneWidget);
              if (g.width > 1000) {
                await t.pump(const Duration(seconds: 1));
                return;
              }
              final f = texteMeldungen[spr]!;
              final weg = find.text(f['n_meldungen.ausWeg']!.toUpperCase());
              await t.ensureVisible(weg);
              await t.pump();
              await t.tap(weg);
              await t.runAsync(() => a.st.setzeEinstellungen(
                  a.st.einstellungen.copyWith(hinweisStand: 0)));
              await t.runAsync(() => ruhig(1700));
              await warte(t);
              final an = find.text(spr == 'de' ? 'ANNEHMEN' : 'ACCEPT').first;
              await t.ensureVisible(an);
              await t.pump();
              await t.tap(an);
              await warte(t);
              expect(find.byKey(const ValueKey('hinweis-frage')), findsOneWidget);
            } finally {
              debugDefaultTargetPlatformOverride = null;
            }
          });
        }
      }
    }
  });
}
