// panik_spurlos_test.dart — nach dem Panik-Wort sieht BitDM aus wie frisch
// installiert, gleich, wo man gerade war.
//
// DER FEHLER, DEN DAS ABFAENGT: zurueck an den Anfang ging es nur von
// Chatliste, Chat, "Meine ID" und Einstellungen. Auf jedem anderen Bildschirm
// blieb man stehen, mit einer App ohne Identitaet dahinter. Und im
// Bestaetigungsdialog meldete sie danach noch "Entsperren fehlgeschlagen".
//
// Echter Tresor und echtes Argon2id wie in sperre_oberflaeche_test.

import 'dart:async';
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/app_lock.dart';
import 'package:bitdm/core/einladung_eingang.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/net/eigener_server.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:bitdm/themen.dart';
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';
import '../support/n_dialoge_hilfe.dart' show aufPlattform;
import '../support/zeichen_finder.dart';

class FakeBasis implements SecretStore {
  Uint8List? inhalt = Uint8List.fromList(List.generate(16, (i) => i + 7));
  @override
  Future<Uint8List?> read() async => inhalt;
  @override
  Future<void> write(Uint8List e) async => inhalt = e;
  @override
  Future<void> delete() async => inhalt = null;
}

/// Ein Kern, der nach dem Kaltstart zu ist wie der echte.
class _ZuerKern extends FakeMessengerCore {
  bool zu = true;
  @override
  Future<bool> initialize() =>
      zu ? Future.error(const LockedException()) : super.initialize();
}

const _echtes = 'Kupfer-Regen-Turm-Zaun-9042';
const _panik = 'rote Katze im Schnee';

void main() {
  late Directory verzeichnis;
  late AppState st;
  late FakeBasis basis;

  /// Mit dem Zettel fuer Sprache und Thema, wie in main.dart. Ohne ihn sahen
  /// diese Tests nicht, dass die alte Sprache nach dem Panik-Wort blieb.
  AppState neu(FakeMessengerCore kern) => AppState(
        kern..simulateExistingIdentity = true,
        tresor: VaultSecretStore(
            datei: vaultDateiIn(verzeichnis.path), basis: basis, jetzt: () => 1000),
      )..anzeigeAblage = AnzeigeMerker.ablageIn(verzeichnis.path);

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    verzeichnis = Directory.systemTemp.createTempSync('bitdm-spurlos');
    basis = FakeBasis();
    st = neu(FakeMessengerCore());
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
    anzeigeThema.value = bauThemen().first;
    try {
      verzeichnis.deleteSync(recursive: true);
    } catch (_) {}
  });

  Future<void> warte(WidgetTester tester, [int runden = 4]) async {
    for (var i = 0; i < runden; i++) {
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  /// Wartet in echter Zeit (Argon2id), bis die Identitaet weg ist.
  Future<void> bisWeg(WidgetTester tester) async {
    for (var i = 0; i < 80 && st.hatIdentitaet; i++) {
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await warte(tester);
  }

  Future<void> starte(WidgetTester tester, {Size groesse = const Size(420, 1400)}) async {
    await tester.binding.setSurfaceSize(groesse);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.runAsync(() => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
    await tester.runAsync(() async {
      await st.fuegePasswortHinzu(_echtes);
      expect(await st.bestaetigeMitPasswort(_echtes), isTrue);
      await st.setzePanikPasswort(_panik);
    });
    await warte(tester);
  }

  /// Der erste Bildschirm, und nichts, das verraet, dass eben etwas geschah.
  void wieNeu(String wo) {
    expect(st.hatIdentitaet, isFalse, reason: '$wo: nicht geloescht');
    expect(find.text('GET STARTED'), findsOneWidget, reason: '$wo: nicht am Anfang');
    expect(find.byType(SnackBar), findsNothing, reason: '$wo: eine Meldung');
    expect(find.byType(AlertDialog), findsNothing, reason: '$wo: ein Dialog blieb offen');
    expect(find.byType(SimpleDialog), findsNothing, reason: '$wo: ein Dialog blieb offen');
    expect(find.byType(BottomSheet), findsNothing, reason: '$wo: ein Blatt blieb offen');
    expect(find.textContaining('deleted'), findsNothing, reason: '$wo: sagt "geloescht"');
    expect(find.textContaining('failed'), findsNothing, reason: '$wo: sagt "fehlgeschlagen"');
    expect(find.text('LOCKED'), findsNothing, reason: '$wo: noch gesperrt');
  }

  Future<void> panikAmSperrbildschirm(WidgetTester tester) async {
    await tester.runAsync(() => st.sperreWieder());
    await warte(tester);
    expect(find.text('LOCKED'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('sperre-passwort')), _panik);
    await tester.tap(find.text('UNLOCK'));
    await bisWeg(tester);
  }

  testWidgets('AM SPERRBILDSCHIRM, DAVOR "KONTAKT HINZUFUEGEN" MIT TEXT IM FELD', (tester) async {
    await starte(tester);
    await tester.tap(find.bySemanticsLabel('Add contact').first);
    await warte(tester);
    expect(find.text(textFuer('en', 'addTitle').toUpperCase()), findsWidgets, reason: 'Voraussetzung: "add" ist offen');
    await panikAmSperrbildschirm(tester);
    wieNeu('add');
    await warte(tester, 12);
  });

  testWidgets('AM SPERRBILDSCHIRM, DAVOR DIE HILFE', (tester) async {
    await starte(tester);
    await tester.tap(find.text('SETTINGS'));
    await warte(tester);
    final hilfe = find.byKey(const ValueKey('hilfe-zeile'));
    await tester.ensureVisible(hilfe);
    await tester.tap(hilfe);
    await warte(tester);
    expect(hilfe, findsNothing, reason: 'Voraussetzung: die Hilfe ist offen');
    await panikAmSperrbildschirm(tester);
    wieNeu('hilfe');
    await warte(tester, 12);
  });

  testWidgets('IM BESTAETIGUNGSDIALOG: KEIN "ENTSPERREN FEHLGESCHLAGEN" DANACH', (tester) async {
    await starte(tester);
    await tester.tap(find.text('SETTINGS'));
    await warte(tester);
    await oeffneGruppe(tester, 'konto');
    await tester.ensureVisible(find.byKey(const ValueKey('woerter-zeigen')));
    await tester.tap(find.byKey(const ValueKey('woerter-zeigen')));
    await warte(tester);
    expect(find.text('Confirm it is you'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, _panik);
    await tester.tap(find.text('Confirm'));
    await bisWeg(tester);
    wieNeu('bestaetigen');
    await warte(tester, 12);
  });

  testWidgets('MIT OFFENEM DIALOG UND OFFENEM BLATT DARUEBER', (tester) async {
    await starte(tester);
    final ctx = tester.element(find.byType(Scaffold).first);
    unawaited(showModalBottomSheet<void>(context: ctx, builder: (_) => const Text('ein Blatt')));
    await warte(tester);
    unawaited(showDialog<void>(
        context: ctx, builder: (_) => const AlertDialog(content: Text('ein Dialog'))));
    await warte(tester);
    expect(find.text('ein Dialog'), findsOneWidget);
    // Wie bei der Fernloeschung: es geschieht, waehrend jemand hinsieht.
    await tester.runAsync(() => st.allesLoeschen());
    await warte(tester);
    wieNeu('Dialog und Blatt');
  });

  aufPlattform('AM PC (BREITES FENSTER) GENAUSO', (tester) async {
    await starte(tester, groesse: const Size(1280, 800));
    await tester.tap(find.text('SETTINGS').first);
    await warte(tester);
    await panikAmSperrbildschirm(tester);
    wieNeu('breit');
    await warte(tester, 12);
  });

  testWidgets('NICHTS BLEIBT VON DER VORIGEN SPRACHWAHL', (tester) async {
    // Das Testgeraet steht auf Englisch, in der App war Deutsch gewaehlt.
    await starte(tester);
    await tester.runAsync(
        () => st.setzeEinstellungen(st.einstellungen.copyWith(sprache: 'de')));
    await warte(tester);
    expect(find.text('EINSTELLUNGEN'), findsOneWidget);
    await tester.runAsync(() => st.allesLoeschen());
    await warte(tester);
    wieNeu('Sprache');
  });

  testWidgets('NACH EINEM KALTSTART AUCH NICHT: SPRACHE, THEMA UND ZETTEL SIND WEG',
      (tester) async {
    await starte(tester);
    final grundthema = anzeigeThema.value.id;
    await tester.runAsync(() => st.setzeEinstellungen(
        st.einstellungen.copyWith(sprache: 'de', thema: 'papier')));
    await warte(tester);
    await tester.pumpWidget(const SizedBox());
    st.dispose();

    st = neu(_ZuerKern());
    await tester.runAsync(() async {
      await st.ladeAnzeige();
      await st.boot();
    });
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
    expect(find.text('GESPERRT'), findsOneWidget, reason: 'Voraussetzung: gesperrt, auf Deutsch');
    expect(anzeigeThema.value.id, 'papier');

    await tester.enterText(find.byKey(const ValueKey('sperre-passwort')), _panik);
    await tester.tap(find.text('ENTSPERREN'));
    await bisWeg(tester);
    wieNeu('Kaltstart');
    // Wie auf einem Geraet, auf dem BitDM nie war.
    expect(anzeigeThema.value.id, inMaterial || inRetro ? AppState.neuesThema : grundthema);
    expect(st.anzeigeAblage!.existiert(), isFalse);
    await warte(tester, 12);
  });

  // SCHRITT 1 DES EINSTIEGS IST DAS BILD DANACH. Verglichen wird gezeichnet, Punkt fuer Punkt:
  // eine Liste von Dingen, die fehlen sollen, vergisst das naechste, das dazukommt.
  group('PUNKT FUER PUNKT WIE EINE FRISCHE INSTALLATION', () {
    final rahmen = GlobalKey();

    Future<Uint8List> bild(WidgetTester tester) async {
      // Alle Uebergaenge zu Ende, aber keine 40 Sekunden: dann verschiebt der Einbrennschutz
      // das Bild (einbrennschutz.dart).
      await warte(tester, 6);
      return (await tester.runAsync(() async {
        final i = await (rahmen.currentContext!.findRenderObject()! as RenderRepaintBoundary)
            .toImage();
        return (await i.toByteData())!.buffer.asUint8List();
      }))!;
    }

    Future<void> zeige(WidgetTester tester, {Einladungseingang? einladungen}) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(RepaintBoundary(
          key: rahmen, child: BitApp(state: st, einladungen: einladungen)));
      await warte(tester);
    }

    Future<Uint8List> frisch(WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 860));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final eigener = st;
      st = AppState(FakeMessengerCore());
      await tester.runAsync(() => st.boot());
      await zeige(tester);
      expect(find.byKey(const ValueKey('schritt-1')), findsOneWidget);
      final aus = await bild(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
      st.dispose();
      st = eigener;
      return aus;
    }

    void gleich(Uint8List a, Uint8List b, String wo) {
      expect(a.length, b.length, reason: wo);
      var anders = 0;
      for (var i = 0; i < a.length; i++) {
        if (a[i] != b[i]) anders++;
      }
      expect(anders, 0, reason: '$wo: $anders Werte weichen von einer frischen Installation ab');
    }

    /// Alles eingestellt, was ein Rest sein koennte: Karten, Thema, Sprache, Tor, Schrift.
    Future<void> eingerichtet(WidgetTester tester) async {
      await tester.runAsync(() => st.setzeEinstellungen(st.einstellungen.copyWith(
          thema: 'papier',
          sprache: 'de',
          schriftGroesse: 'gross',
          hoherKontrast: true,
          tor: true,
          woerterPruefen: true,
          woerterGefragt: true,
          schutzAnbieten: true)));
      await warte(tester);
    }

    testWidgets('NACH DEM PANIK-WORT, mit Karte, Thema, Sprache, Schrift und Tor davor',
        (tester) async {
      final neu = await frisch(tester);
      await tester.runAsync(() async {
        await st.boot();
        await st.fuegePasswortHinzu(_echtes);
        expect(await st.bestaetigeMitPasswort(_echtes), isTrue);
        await st.setzePanikPasswort(_panik);
      });
      await zeige(tester);
      await eingerichtet(tester);
      expect(find.byKey(const ValueKey('woerter-karte')), findsOneWidget, reason: 'Voraussetzung');
      expect(anzeigeThema.value.id, 'papier', reason: 'Voraussetzung');
      await tester.tap(find.byKey(const ValueKey('karte-zu')));
      await warte(tester);

      // Als waere er vom Einstieg uebrig.
      st.serverBeimStart = EigenerServer(Uri.parse('https://relay.beispiel.de'));
      await tester.runAsync(() => st.sperreWieder());
      await warte(tester);
      await tester.enterText(find.byKey(const ValueKey('sperre-passwort')), _panik);
      await tester.tap(find.text('ENTSPERREN'));
      await bisWeg(tester);
      wieNeu('Panik-Wort');
      gleich(await bild(tester), neu, 'Panik-Wort');
      expect(st.torBeimStart, isFalse);
      expect(st.eigenerServer, isNull);
      expect(st.einstellungen.woerterPruefen, isFalse);
      expect(st.einstellungen.schutzAnbieten, isFalse);
    });

    for (final (wo, schritte) in [
      ('mitten in Schritt 2', <String>['mehr-dazu-woerter']),
      ('mitten in Schritt 3', <String>['woerter-spaeter']),
      ('im Chat danach', <String>['woerter-spaeter', 'erstkontakt-weiter']),
    ]) {
      testWidgets('GELOESCHT $wo, mit einer Einladung, Tor und eigenem Server vom Start', (tester) async {
        final neu = await frisch(tester);
        st.dispose();
        st = AppState(FakeMessengerCore());
        await tester.runAsync(() => st.boot());
        final eingang = Einladungseingang()..nimmId('bitdmneuerfreund234567abcdefghijklmnop');
        await zeige(tester, einladungen: eingang);
        await tester.tap(find.byKey(const ValueKey('tor-beim-start')));
        await tester.runAsync(
            () => st.stelleServerUm(EigenerServer(Uri.parse('https://relay.beispiel.de'))));
        await warte(tester);
        expect(find.textContaining('relay.beispiel.de'), findsOneWidget, reason: 'Voraussetzung');
        for (final k in ['einstieg-los', ...schritte]) {
          await tester.ensureVisible(find.byKey(ValueKey(k)));
          await tester.pump(const Duration(milliseconds: 350));
          await tester.tap(find.byKey(ValueKey(k)));
          await warte(tester);
        }
        await tester.runAsync(() => st.allesLoeschen());
        await warte(tester);
        gleich(await bild(tester), neu, wo);
        await tester.pump(const Duration(seconds: 2));
      });
    }
  });

  testWidgets('WER SELBST IN RUHE LOESCHT, LIEST WEITER, DASS ALLES WEG IST', (tester) async {
    await starte(tester);
    await tester.tap(find.text('SETTINGS'));
    await warte(tester);
    await tester.ensureVisible(find.text('Panic mode'));
    await tester.tap(find.text('Panic mode'));
    await warte(tester);
    await tester.tap(find.text('DELETE').last);
    await bisWeg(tester);
    expect(find.text('GET STARTED'), findsOneWidget);
    expect(find.textContaining('All BitDM data on this device was deleted'), findsOneWidget);
  });
}
