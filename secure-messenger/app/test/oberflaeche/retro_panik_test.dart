// retro_panik_test.dart: Sperrbildschirm und Panik-Wort im Thema "Retro": NICHTS DARF VERRATEN,
// dass gerade geloescht wurde, und nichts, dass es ein Panik-Wort gibt.
//
// VERGLICHEN WERDEN BILDER, Punkt fuer Punkt:
//   * nach dem Panik-Wort gegen ein Geraet, auf dem BitDM nie war,
//   * der Sperrbildschirm mit Panik-Wort gegen den ohne,
//   * nach einem falschen Wort ebenso.
// Und was man fuehlt und wann der Bildschirm wechselt. Echter Tresor und echtes Argon2id.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/glas.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/material_farben.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/glas_schrift.dart';
import 'package:bitdm/oberflaeche/retro_stil.dart';
import 'package:bitdm/oberflaeche/retro_zeichen.dart';
import 'package:bitdm/themen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/echte_schriften.dart';
import '../support/n_dialoge_hilfe.dart' show NahfunkAttrappe;
import '../support/glas_buehne.dart' show Tippschreiber;

const _echtes = 'Kupfer-Regen-Turm-Zaun-9042', _panik = 'rote Katze im Schnee';

void main() {
  late Directory ordner;
  late Tippschreiber tipp;
  final bild = GlobalKey();
  final vorher = AppState.neuesThemaImTest;

  setUp(() {
    AppState.neuesThemaImTest = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    ordner = Directory.systemTemp.createTempSync('bitdm-retro-panik');
    tipp = Tippschreiber()..horche();
    MaterialFarben.instanz = MaterialFarben();
    anzeigeThema.value = bauThemen().first;
    Glas.instanz = Glas();
    Glas.instanz.stand.value = const GlasStand(moeglich: true, eigen: true, hand: true, systemDeckt: true);
  });
  tearDown(() {
    AppState.neuesThemaImTest = vorher;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    anzeigeThema.value = bauThemen().first;
    Glas.instanz = Glas();
    try {
      ordner.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  AppState geraet(String name, {required bool eingerichtet}) {
    final d = Directory('${ordner.path}/$name')..createSync();
    return AppState(FakeMessengerCore()..simulateExistingIdentity = eingerichtet,
        tresor: VaultSecretStore(
            datei: vaultDateiIn(d.path),
            basis: eingerichtet
                ? (InMemorySecretStore()..write(Uint8List.fromList(List.generate(16, (i) => i + 7))))
                : InMemorySecretStore(),
            jetzt: () => 1000))
      ..funk = NahfunkAttrappe()
      ..anzeigeAblage = AnzeigeMerker.ablageIn(d.path);
  }

  Future<void> warte(WidgetTester tester, [int runden = 5]) async {
    for (var i = 0; i < runden; i++) {
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  Future<Uint8List> foto(WidgetTester tester) async => (await tester.runAsync(() async {
        final i = await (bild.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
        return (await i.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
      }))!;

  Future<void> zeige(WidgetTester tester, AppState st) async {
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(412, 915);
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await ladeEchteSchriften();
      await GlasSchriften.lade();
      await st.ladeAnzeige();
      await st.boot();
    });
    await tester.pumpWidget(RepaintBoundary(key: bild, child: BitApp(state: st)));
    await warte(tester);
  }

  Future<void> weg(WidgetTester tester, AppState st) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
    st.dispose();
  }

  Future<void> richteEin(WidgetTester tester, AppState st, {required String thema, bool mitPanik = true}) =>
      tester.runAsync(() async {
        await st.setzeEinstellungen(st.einstellungen.copyWith(thema: thema));
        await st.fuegePasswortHinzu(_echtes);
        expect(await st.bestaetigeMitPasswort(_echtes), isTrue);
        if (mitPanik) await st.setzePanikPasswort(_panik);
        await st.sperreWieder();
      });

  /// Gibt [wort] ein und wartet, bis etwas geschah. Rueckgabe: wie viele Bilder der
  /// Sperrbildschirm danach noch dastand.
  Future<int> gibEin(WidgetTester tester, AppState st, String wort) async {
    tipp.nimm();
    await tester.enterText(find.byKey(const ValueKey('sperre-passwort')), wort);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    // Hier gibt es keinen Tick: ein falsches Wort erkennt man an der Meldung.
    for (var i = 0; i < 100 && st.gesperrt && (i < 3 || find.byWidgetPredicate((w) => w is RetroZeichen && w.name == 'exclamationmark.triangle.fill').evaluate().isEmpty); i++) {
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(Duration.zero);
    }
    var bilder = 0;
    while (!st.gesperrt && bilder < 60 && find.byKey(const ValueKey('sperre-passwort')).evaluate().isNotEmpty) {
      await tester.pump(const Duration(milliseconds: 16));
      bilder++;
    }
    return bilder;
  }

  // Auf Android ist eine neue Installation "Material", ueberall sonst das alte Grundthema.
  for (final art in [TargetPlatform.android, TargetPlatform.windows]) {
    testWidgets('NACH DEM PANIK-WORT SIEHT ES AUS WIE AUF EINEM GERAET, AUF DEM BITDM NIE WAR (${art.name})',
        (tester) async {
      debugDefaultTargetPlatformOverride = art;
      try {
        for (final dunkel in [false, true]) {
          MaterialFarben.instanz = MaterialFarben();
          MaterialFarben.instanz.stand.value = MaterialStand(dunkel: dunkel);
          anzeigeThema.value = bauThemen().first;
          final neu = geraet('neu-$dunkel', eingerichtet: false);
          await zeige(tester, neu);
          expect(anzeigeThema.value.retro, isNull);
          final themaNeu = anzeigeThema.value.id;
          final frisch = await foto(tester);
          await weg(tester, neu);

          anzeigeThema.value = bauThemen().first;
          final st = geraet('alt-$dunkel', eingerichtet: true);
          await zeige(tester, st);
          await richteEin(tester, st, thema: retroId);
          await warte(tester);
          expect(st.gesperrt, isTrue);
          expect(anzeigeThema.value.id, retroId, reason: 'gesperrt gilt noch das gewaehlte');
          await gibEin(tester, st, _panik);
          for (var i = 0; i < 40 && st.hatIdentitaet; i++) {
            await warte(tester, 1);
          }
          expect(st.hatIdentitaet, isFalse, reason: 'es war nicht das Panik-Wort');
          await warte(tester, 12);
          expect(anzeigeThema.value.id, themaNeu);
          expect(listEquals(await foto(tester), frisch), isTrue, reason: 'das Bild ist ein anderes');
          expect(st.anzeigeAblage!.existiert(), isFalse, reason: 'der Zettel mit dem Thema liegt noch da');
          await weg(tester, st);
        }
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  testWidgets('DER SPERRBILDSCHIRM SIEHT MIT UND OHNE PANIK-WORT GLEICH AUS, auch nach einem falschen', (tester) async {
    final bilder = <bool, (Uint8List, Uint8List)>{};
    final gefuehlt = <List<String>>[];
    for (final mitPanik in [false, true]) {
      anzeigeThema.value = bauThemen().first;
      final st = geraet('sperre-$mitPanik', eingerichtet: true);
      await zeige(tester, st);
      await richteEin(tester, st, thema: retroId, mitPanik: mitPanik);
      await warte(tester);
      expect(find.byKey(const ValueKey('sperre-passwort')), findsOneWidget);
      final ruhe = await foto(tester);
      await gibEin(tester, st, 'daneben');
      FocusManager.instance.primaryFocus?.unfocus();
      await warte(tester, 8);
      expect(st.gesperrt, isTrue);
      gefuehlt.add(tipp.nimm());
      bilder[mitPanik] = (ruhe, await foto(tester));
      await weg(tester, st);
    }
    expect(gefuehlt.first, gefuehlt.last);
    expect(listEquals(bilder[false]!.$1, bilder[true]!.$1), isTrue, reason: 'in Ruhe');
    expect(listEquals(bilder[false]!.$2, bilder[true]!.$2), isTrue, reason: 'nach einem falschen Wort');
    expect(listEquals(bilder[true]!.$1, bilder[true]!.$2), isFalse, reason: 'Gegenprobe: die Meldung sieht man');
  });

  testWidgets('MAN FUEHLT DASSELBE, UND DER BILDSCHIRM WECHSELT GLEICH SCHNELL', (tester) async {
    final gefuehlt = <String, List<String>>{}, bilder = <String, int>{};
    for (final wort in [_echtes, _panik]) {
      anzeigeThema.value = bauThemen().first;
      final st = geraet('gefuehl-${wort.length}', eingerichtet: true);
      await zeige(tester, st);
      await richteEin(tester, st, thema: retroId);
      await warte(tester);
      bilder[wort] = await gibEin(tester, st, wort);
      await warte(tester, 8);
      expect(st.hatIdentitaet, wort == _echtes);
      gefuehlt[wort] = tipp.nimm();
      await weg(tester, st);
    }
    expect(gefuehlt[_panik], gefuehlt[_echtes]);
    expect(bilder[_panik], bilder[_echtes], reason: 'Bilder, bis der Sperrbildschirm weg ist');
    expect(bilder[_panik], lessThanOrEqualTo(1));
  });

  testWidgets('DER SPERRBILDSCHIRM PASST auf jeden Schirm, auch mit Tastatur und Meldung', (tester) async {
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final st = geraet('groessen', eingerichtet: true);
    await zeige(tester, st);
    await richteEin(tester, st, thema: retroId);
    for (final (groesse, skala) in const [
      (Size(320, 568), 1.0), (Size(320, 568), 2.0), (Size(360, 800), 2.0), (Size(800, 360), 1.0),
      (Size(800, 360), 2.0), (Size(1280, 800), 2.0),
    ]) {
      tester.view.physicalSize = groesse;
      tester.platformDispatcher.textScaleFactorTestValue = skala;
      await warte(tester);
      expect(tester.takeException(), isNull, reason: '$groesse $skala');
      tester.view.viewInsets = FakeViewPadding(bottom: groesse.height * .45);
      await warte(tester, 2);
      expect(tester.takeException(), isNull, reason: '$groesse $skala, Tastatur');
      await gibEin(tester, st, 'daneben');
      await warte(tester, 2);
      expect(tester.takeException(), isNull, reason: '$groesse $skala, Meldung');
      expect(find.byKey(const ValueKey('sperre-passwort')).hitTestable(), findsOneWidget, reason: '$groesse $skala');
      tester.view.resetViewInsets();
    }
    await weg(tester, st);
  });
}
