// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
// m3_bilder_hilfe.dart: die Buehne fuer Bilder im Thema "Material" (material_bilder_test.dart,
// material_seiten_test.dart). Keine echten Konten, nichts geht ins Netz.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/glas.dart';
import 'package:bitdm/core/lock/keystore_factor.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/lock/key_vault.dart';
import 'package:bitdm/core/material_farben.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/glas_schrift.dart';
import 'package:bitdm/oberflaeche/m3_stil.dart';
import 'package:bitdm/themen.dart' show bauThemen;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/support/n_dialoge_hilfe.dart' show NahfunkAttrappe;
import '../test/support/uebungsverlauf.dart';

const bilderZiel = String.fromEnvironment('ZIEL', defaultValue: '/tmp/material-bilder');
const _nur = String.fromEnvironment('NUR');
const _farben = String.fromEnvironment('FARBEN');
const _kontrast = bool.fromEnvironment('KONTRAST');

/// Von rechts nach links: so eine Sprache hat BitDM nicht, der Aufbau soll es aber aushalten.
const _rtl = bool.fromEnvironment('RTL');

/// Alle Lagen. Mit --dart-define=NUR=360-hell-100 nur, was so anfaengt; mehrere mit Komma.
void jedeLage(Future<void> Function(Bilderbuehne b) ablauf, {bool lang = false, BaueState? state}) {
  for (final (form, groesse, rand) in [
    ('360', const Size(360, 800), 24.0),
    // Die ganze Seite auf einmal.
    if (lang) ('lang', const Size(360, 1900), 0.0),
    ('tablet', const Size(1280, 800), 24.0),
    ('hochkant', const Size(700, 1000), 24.0),
    ('320', const Size(320, 568), 0.0),
    ('quer', const Size(800, 360), 0.0),
  ]) {
    for (final dunkel in [false, true]) {
      for (final skala in [1.0, 2.0]) {
        final lage = '$form-${dunkel ? 'dunkel' : 'hell'}-${(skala * 100).round()}';
        if (_nur.isNotEmpty && !_nur.split(',').any(lage.startsWith)) continue;
        testWidgets(lage, (tester) async {
          final b = Bilderbuehne(tester, lage, groesse);
          await b._auf(rand, dunkel, skala, state ?? AppState.new);
          await ablauf(b);
          await b._zu();
        });
      }
    }
  }
}

typedef BaueState = AppState Function(FakeMessengerCore kern,
    {VaultSecretStore? tresor, SchluesselAblage Function(UnlockFactorKind)? ablagen});

class Bilderbuehne {
  Bilderbuehne(this.tester, this.lage, this.groesse);

  final WidgetTester tester;
  final String lage;
  final Size groesse;
  final _k = GlobalKey();
  late final Directory _ordner;
  late final FakeMessengerCore kern;
  late final AppState st;
  late Uebungsverlauf verlauf;

  bool da(String key) => find.byKey(ValueKey(key)).evaluate().isNotEmpty;

  Future<void> warte([int runden = 5]) async {
    for (var i = 0; i < runden; i++) {
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  Future<void> bild(String name) async {
    await tester.runAsync(() async {
      final i = await (_k.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
      File('$bilderZiel/$lage-$name.png')
          .writeAsBytesSync((await i.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
    // EIN UEBERLAUF SOLL MAN LESEN, nicht nur im Bild suchen.
    final f = tester.takeException();
    if (f != null) debugPrint('!! $lage $name: ${'$f'.split('\n').first}');
  }

  /// Rollt hin und tippt. Fehlt es, steht es im Protokoll, und es geht weiter.
  Future<bool> tippe(Finder f, {int runden = 5}) async {
    if (f.evaluate().isEmpty) {
      debugPrint('!! $lage: nicht gefunden: $f');
      return false;
    }
    await tester.ensureVisible(f.first);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(f.first, warnIfMissed: false);
    await warte(runden);
    return true;
  }

  Future<bool> tippeKey(String key, {int runden = 5}) => tippe(find.byKey(ValueKey(key)), runden: runden);

  Future<void> zurueck() async {
    await tester.binding.handlePopRoute();
    await warte();
  }

  Future<void> _auf(double rand, bool dunkel, double skala, BaueState baue) async {
    Directory(bilderZiel).createSync(recursive: true);
    debugDisableShadows = false;
    M3Schrift.familie = 'Roboto';
    M3Stil.gespiegeltImTest = _rtl;
    tester.view
      ..devicePixelRatio = 2
      ..physicalSize = groesse * 2;
    final kante = FakeViewPadding(top: 24 * 2, bottom: rand * 2);
    tester.view
      ..padding = kante
      ..viewPadding = kante;
    addTearDown(tester.view.reset);
    tester.platformDispatcher
      ..localesTestValue = const [Locale('de')]
      ..localeTestValue = const Locale('de')
      ..textScaleFactorTestValue = skala
      ..platformBrightnessTestValue = dunkel ? Brightness.dark : Brightness.light;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    _ordner = Directory.systemTemp.createTempSync('bitdm-bilder');
    kern = FakeMessengerCore()..simulateExistingIdentity = true;
    st = baue(kern,
        tresor: VaultSecretStore(
            datei: vaultDateiIn(_ordner.path),
            basis: InMemorySecretStore()..write(Uint8List.fromList(List.generate(16, (i) => i + 7))),
            jetzt: () => 1000),
        ablagen: (_) => _Ablage())
      ..funk = NahfunkAttrappe();
    await tester.runAsync(() async {
      await _schriften();
      await GlasSchriften.lade();
      await st.boot();
      await st.setzeEinstellungen(
          st.einstellungen.copyWith(sprache: 'de', thema: 'materialAuto', entschluesseln: false, materialAngeboten: true, hoherKontrast: _kontrast));
    });
    anzeigeThema.value = bauThemen().first;
    Glas.instanz.stand.value = GlasStand(moeglich: true, eigen: true, hand: true, systemDeckt: true, dunkel: dunkel);
    MaterialFarben.instanz = MaterialFarben();
    MaterialFarben.instanz.stand.value = MaterialStand(
        dunkel: dunkel, farben: _farben == 'gruen' ? _reihen(const Color(0xFF3B6939)) : _farben == 'blau' ? _reihen(const Color(0xFF1565C0)) : const {});
    await tester.pumpWidget(RepaintBoundary(key: _k, child: BitApp(state: st)));
    await warte();
    await tester.runAsync(() async {
      verlauf = Uebungsverlauf(st, kern);
      await verlauf.fuelle();
    });
    st.spracheMoeglich = true;
    await warte();
  }

  Future<void> _zu() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 12));
    Glas.instanz = Glas();
    MaterialFarben.instanz = MaterialFarben();
    st.dispose();
    _ordner.deleteSync(recursive: true);
    debugDisableShadows = true;
  }
}

class _Ablage implements SchluesselAblage {
  final daten = <String, String>{};
  @override
  Future<String?> lies(String k) async => daten[k];
  @override
  Future<void> schreibe(String k, String v) async => daten[k] = v;
  @override
  Future<void> loesche(String k) async => daten.remove(k);
}

/// Roboto liegt beim Flutter-SDK. Im Test heisst die Schrift des Systems "FlutterTest" oder
/// "Roboto".
Future<void> _schriften() async {
  Future<void> lade(String name, Iterable<File> dateien) async {
    final l = FontLoader(name);
    for (final d in dateien) {
      l.addFont(Future.value(d.readAsBytesSync().buffer.asByteData()));
    }
    await l.load();
  }

  for (final (name, datei) in [
    ('Doto', 'Doto'),
    ('Chivo Mono', 'ChivoMono'),
    ('BitDM Symbole', 'NotoSansSymbols2-BitDM'),
  ]) {
    await lade(name, [File('assets/fonts/$datei.ttf')]);
  }
  final sdk = File(Platform.resolvedExecutable).parent.path.split('/bin/cache/').first;
  final ordner = '$sdk/bin/cache/artifacts/material_fonts';
  final roboto = [
    for (final s in ['Regular', 'Medium', 'Bold', 'Light', 'Italic']) File('$ordner/Roboto-$s.ttf')
  ];
  for (final name in ['Roboto', 'FlutterTest']) {
    await lade(name, roboto);
  }
  await lade('MaterialIcons', [File('$ordner/MaterialIcons-Regular.otf')]);
  // DIE BUNTEN EMOJI STATT DER RECHENZEICHEN: beide stehen nur als Ersatzschrift da, und eine andere
  // fragt ein Test nicht. Sie liegen beim Flutter-SDK.
  final emoji = File('$sdk/engine/src/flutter/txt/third_party/fonts/NotoColorEmoji.ttf');
  await lade('BitDM Mathe', [emoji.existsSync() ? emoji : File('assets/fonts/NotoSansMath-BitDM.ttf')]);
}

/// Tonreihen, wie Android 12 sie zu einem gruenen Hintergrundbild nennt (aus Flutters Umsetzung
/// derselben Rechnung).
Map<String, int> _reihen(Color grund) {
  final h = ColorScheme.fromSeed(seedColor: grund),
      d = ColorScheme.fromSeed(seedColor: grund, brightness: Brightness.dark);
  int w(Color c) => c.toARGB32();
  Map<String, int> von(ColorScheme s, String art) => {
        'primary_$art': w(s.primary), 'on_primary_$art': w(s.onPrimary),
        'primary_container_$art': w(s.primaryContainer), 'on_primary_container_$art': w(s.onPrimaryContainer),
        'secondary_$art': w(s.secondary), 'on_secondary_$art': w(s.onSecondary),
        'secondary_container_$art': w(s.secondaryContainer), 'on_secondary_container_$art': w(s.onSecondaryContainer),
        'tertiary_$art': w(s.tertiary), 'on_tertiary_$art': w(s.onTertiary),
        'tertiary_container_$art': w(s.tertiaryContainer), 'on_tertiary_container_$art': w(s.onTertiaryContainer),
        'surface_$art': w(s.surface), 'on_surface_$art': w(s.onSurface), 'on_surface_variant_$art': w(s.onSurfaceVariant),
        'outline_$art': w(s.outline), 'outline_variant_$art': w(s.outlineVariant),
        'surface_bright_$art': w(s.surfaceBright), 'surface_dim_$art': w(s.surfaceDim),
        'surface_container_lowest_$art': w(s.surfaceContainerLowest), 'surface_container_low_$art': w(s.surfaceContainerLow),
        'surface_container_$art': w(s.surfaceContainer), 'surface_container_high_$art': w(s.surfaceContainerHigh),
        'surface_container_highest_$art': w(s.surfaceContainerHighest),
      };
  return {'accent1_600': w(h.primary), ...von(h, 'light'), ...von(d, 'dark')};
}

