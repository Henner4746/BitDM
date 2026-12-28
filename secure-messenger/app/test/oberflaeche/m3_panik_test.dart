// m3_panik_test.dart — Sperrbildschirm und Panik-Wort im Thema "Material": NICHTS DARF VERRATEN,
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
import 'package:bitdm/oberflaeche/m3_stil.dart';
import 'package:bitdm/themen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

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
    ordner = Directory.systemTemp.createTempSync('bitdm-m3-panik');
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
    for (var i = 0; i < 100 && tipp.ticks.isEmpty && st.gesperrt; i++) {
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

  testWidgets('NACH DEM PANIK-WORT SIEHT ES AUS WIE AUF EINEM GERAET, AUF DEM BITDM NIE WAR', (tester) async {
    final neu = geraet('neu', eingerichtet: false);
    await zeige(tester, neu);
    expect(anzeigeThema.value.id, materialAutoId);
    final frisch = await foto(tester);
    await weg(tester, neu);

    // GLEICH, WELCHES THEMA VORHER GALT, das alte Grundthema eingeschlossen.
    for (final thema in ['nocturne', 'papier', materialHellId, materialDunkelId, materialAutoId, 'liquidGlass']) {
      anzeigeThema.value = bauThemen().first;
      final st = geraet('alt-$thema', eingerichtet: true);
      await zeige(tester, st);
      await richteEin(tester, st, thema: thema);
      await warte(tester);
      expect(st.gesperrt, isTrue);
      await gibEin(tester, st, _panik);
      for (var i = 0; i < 40 && st.hatIdentitaet; i++) {
        await warte(tester, 1);
      }
      expect(st.hatIdentitaet, isFalse, reason: 'es war nicht das Panik-Wort');
      await warte(tester, 12);
      expect(anzeigeThema.value.id, materialAutoId, reason: thema);
      expect(listEquals(await foto(tester), frisch), isTrue, reason: 'vorher $thema: das Bild ist ein anderes');
      expect(st.anzeigeAblage!.existiert(), isFalse, reason: 'der Zettel mit dem Thema liegt noch da');
      await weg(tester, st);
    }
  });

  testWidgets('DER SPERRBILDSCHIRM SIEHT MIT UND OHNE PANIK-WORT GLEICH AUS, auch nach einem falschen', (tester) async {
    final bilder = <bool, (Uint8List, Uint8List)>{};
    for (final mitPanik in [false, true]) {
      anzeigeThema.value = bauThemen().first;
      final st = geraet('sperre-$mitPanik', eingerichtet: true);
      await zeige(tester, st);
      await richteEin(tester, st, thema: materialAutoId, mitPanik: mitPanik);
      await warte(tester);
      expect(find.byKey(const ValueKey('sperre-passwort')), findsOneWidget);
      final ruhe = await foto(tester);
      await gibEin(tester, st, 'daneben');
      FocusManager.instance.primaryFocus?.unfocus();
      await warte(tester, 8);
      expect(st.gesperrt, isTrue);
      expect(tipp.nimm(), ['errorNotification']);
      bilder[mitPanik] = (ruhe, await foto(tester));
      await weg(tester, st);
    }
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
      await richteEin(tester, st, thema: materialAutoId);
      await warte(tester);
      bilder[wort] = await gibEin(tester, st, wort);
      await warte(tester, 8);
      expect(st.hatIdentitaet, wort == _echtes);
      gefuehlt[wort] = tipp.nimm();
      await weg(tester, st);
    }
    expect(gefuehlt[_echtes], ['successNotification']);
    expect(gefuehlt[_panik], gefuehlt[_echtes]);
    expect(bilder[_panik], bilder[_echtes], reason: 'Bilder, bis der Sperrbildschirm weg ist');
    expect(bilder[_panik], lessThanOrEqualTo(1));
  });
}
