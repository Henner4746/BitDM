// einstieg_bilder_test.dart: Bilder der drei Schritte des Einstiegs, gezeichnet von der App selbst.
//
//   flutter test test_manuell/einstieg_bilder_test.dart --dart-define=ZIEL=/tmp/bilder \
//     --dart-define=BITDM_SPRUNGKNOPF=false
//   ... --dart-define=THEMEN=true   dazu jedes Thema
//
// DIE ZWOELF WOERTER SIND ERFUNDEN und ergeben keine gueltige Pruefsumme; die IDs sind die
// Platzhalter des Entwurfskerns. Alle Bilder fuer die Webseite: galerie_bilder_test.dart.

// Die Zurueck-Geste ausserhalb von test/.
// ignore_for_file: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member

import 'dart:io';
import 'dart:ui' as ui;

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/browser/im_browser.dart';
import 'package:bitdm/core/einladung_eingang.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/glas.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/passwortmanager.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/apple_stil.dart' show liquidGlassId;
import 'package:bitdm/oberflaeche/glas_eigen.dart';
import 'package:bitdm/oberflaeche/glas_schrift.dart';
import 'package:bitdm/themen.dart' show bauThemen;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/support/echte_schriften.dart';
import '../test/support/passwortmanager_attrappe.dart';

const _ziel = String.fromEnvironment('ZIEL', defaultValue: '/tmp/einstieg-bilder');
const _themen = bool.fromEnvironment('THEMEN');

const _woerter = [
  'velvet', 'orbit', 'maple', 'cinnamon', 'harbor', 'puzzle', //
  'lantern', 'gravity', 'meadow', 'rocket', 'pepper', 'island',
];

const _wer = 'bitdmdemodora5kq8mw3x7tvb2hrsj4nc9wdy6zfmp2fr';

class _Kern extends FakeMessengerCore {
  @override
  Future<List<String>> createIdentity() async {
    await super.createIdentity();
    return _woerter;
  }

  @override
  Future<List<String>> getRecoveryPhrase() async => _woerter;

  /// Eine leere Chatliste, wie bei einem neuen Menschen.
  bool leer = true;
  @override
  Future<List<Contact>> getContacts() async =>
      [for (final k in await super.getContacts()) if (!leer || k.id.toLowerCase() == _wer) k];
}

Future<void> _systemschrift() async {
  final sdk = File(Platform.resolvedExecutable).parent.path.split('/bin/cache/').first;
  final ordner = Directory('$sdk/bin/cache/artifacts/material_fonts');
  final roboto = ordner
      .listSync()
      .whereType<File>()
      .where((f) => RegExp(r'Roboto-(Regular|Medium|Bold|Light)\.ttf').hasMatch(f.path))
      .toList();
  for (final name in [
    'Roboto', 'FlutterTest', 'Segoe UI', 'CupertinoSystemText', 'CupertinoSystemDisplay', //
    '.AppleSystemUIFont', '.SF UI Text', '.SF UI Display', '.SF Pro Text', '.SF Pro Display',
  ]) {
    final l = FontLoader(name);
    for (final d in roboto) {
      l.addFont(Future.value(d.readAsBytesSync().buffer.asByteData()));
    }
    await l.load();
  }
  await (FontLoader('MaterialIcons')
        ..addFont(Future.value(
            File('${ordner.path}/MaterialIcons-Regular.otf').readAsBytesSync().buffer.asByteData())))
      .load();
}

void main() {
  setUpAll(() async {
    await ladeAppSchriften();
    await _systemschrift();
    await EigeneGlasEbene.lade();
    await GlasSchriften.lade();
    Directory(_ziel).createSync(recursive: true);
  });

  /// Geht durch den Einstieg und macht von jedem Halt ein Bild "<name>-<was>-<sprache>.png".
  void lauf(
    String name, {
    required String sprache,
    required Size groesse,
    double schrift = 1,
    TargetPlatform art = TargetPlatform.android,
    bool browser = false,
    String thema = 'nocturne',
    PmWeg weg = PmWeg.system,
    bool kurz = false,
    bool mitEinladung = true,
  }) {
    testWidgets('$name $sprache', (tester) async {
      debugDefaultTargetPlatformOverride = art;
      if (browser) imBrowserFuerTests = true;
      final k = GlobalKey();
      final hand = art == TargetPlatform.android || art == TargetPlatform.iOS;
      Passwortmanager.dieser = AttrappenManager(weg);
      tester.view
        ..devicePixelRatio = 2
        ..physicalSize = groesse * 2;
      if (hand && !browser) {
        const rand = FakeViewPadding(top: 48, bottom: 32);
        tester.view
          ..padding = rand
          ..viewPadding = rand;
      }
      tester.platformDispatcher
        ..localesTestValue = [Locale(sprache)]
        ..localeTestValue = Locale(sprache)
        ..textScaleFactorTestValue = schrift;
      final bote = tester.binding.defaultBinaryMessenger;
      bote.setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
      bote.setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
      try {
        Future<void> warte([int runden = 4]) async {
          for (var i = 0; i < runden; i++) {
            await tester.runAsync(
                () async => Future<void>.delayed(const Duration(milliseconds: 15)));
            await tester.pump(const Duration(milliseconds: 300));
          }
        }

        Future<void> bild(String was) => tester.runAsync(() async {
              final i = await (k.currentContext!.findRenderObject()! as RenderRepaintBoundary)
                  .toImage(pixelRatio: 2);
              File('$_ziel/$name-$was-$sprache.png').writeAsBytesSync(
                  (await i.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
            });

        Future<void> tippe(String key) async {
          final f = find.byKey(ValueKey(key));
          await tester.ensureVisible(f);
          await warte(1);
          await tester.tap(f);
          await warte();
        }

        Future<(AppState, _Kern)> starte({Einladungseingang? einladungen}) async {
          final kern = _Kern();
          final st = AppState(kern);
          anzeigeThema.value = bauThemen().first;
          // In jedem Thema: davon haengen auch die Zeichen ab (Kreuz, Schloss).
          Glas.instanz = Glas();
          Glas.instanz.stand.value = GlasStand(
              moeglich: true, eigen: true, hand: hand, systemDeckt: hand, buendig: true);
          await tester.runAsync(() async {
            await st.boot();
            // VOR dem Anlegen, wie es ein Mensch nicht koennte: nur fuers Bild.
            st.einstellungen = st.einstellungen.copyWith(thema: thema, sprache: sprache);
            await kern.setPreferences(st.einstellungen);
          });
          await tester.pumpWidget(
              RepaintBoundary(key: k, child: BitApp(state: st, einladungen: einladungen)));
          st.notifyListeners();
          await warte();
          return (st, kern);
        }

        Future<void> schluss(AppState st) async {
          await warte(6);
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 3));
          st.dispose();
        }

        // Schritt fuer Schritt, mit "Spaeter".
        final (st, kern) = await starte();
        await bild('1');
        await tippe('einstieg-woerter');
        await bild('1-schon-da');
        await tester.binding.handlePopRoute();
        await warte();
        await tippe('einstieg-los');
        await bild('2');
        if (!kurz) {
          await tippe('mehr-dazu-woerter');
          await bild('2-mehr');
          await tester.tap(find.text(sprache == 'de' ? 'Schließen' : 'Close').last);
          await warte();
        }
        await tippe('woerter-spaeter');
        await bild('3');
        if (!kurz) {
          await tippe('erstkontakt-weiter');
          await warte(6);
          await bild('4-chats');
          await tester.tap(find.textContaining(sprache == 'de' ? 'Sichere deine' : 'Save your'));
          await warte();
          await bild('4-karte');
          await tester.tap(find.byKey(const ValueKey('woerter-aufgeschrieben')));
          await warte();
          // Als waere eben der erste Austausch gewesen.
          kern.leer = false;
          st.merkeWoerterGesichert(false);
          await tester.runAsync(() async {
            await st.unterhaltungOeffnen((await kern.getContacts()).firstWhere((c) => c.id.endsWith('q2lx')).id);
            st.kontakte = await kern.getContacts();
          });
          st.notifyListeners();
          await warte();
          if (find.byKey(const ValueKey('woerter-erinnerung')).evaluate().isNotEmpty) {
            await bild('5-frage');
          }
        }
        await schluss(st);

        if (mitEinladung) {
          final (st2, _) = await starte(einladungen: Einladungseingang()..nimmId(_wer));
          await bild('1-einladung');
          await tippe('einstieg-los');
          await tippe('woerter-aufgeschrieben');
          await bild('3-einladung');
          await tippe('erstkontakt-senden');
          await bild('3-gesendet');
          await schluss(st2);
        }
      } finally {
        debugDefaultTargetPlatformOverride = null;
        imBrowserFuerTests = null;
        Glas.instanz = Glas();
        Passwortmanager.dieser = const KeinPasswortmanager();
        tester.view.reset();
        tester.platformDispatcher.clearAllTestValues();
      }
    });
  }

  for (final s in ['de', 'en']) {
    lauf('schmal', sprache: s, groesse: const Size(360, 800));
    lauf('klein-320', sprache: s, groesse: const Size(320, 640), kurz: true);
    lauf('schrift-200', sprache: s, groesse: const Size(360, 780), schrift: 2, kurz: true);
    lauf('breit',
        sprache: s,
        groesse: const Size(1280, 800),
        art: TargetPlatform.windows,
        weg: PmWeg.keiner);
    lauf('browser-schmal',
        sprache: s,
        groesse: const Size(393, 659),
        art: TargetPlatform.iOS,
        browser: true,
        weg: PmWeg.formular);
    lauf('browser-breit',
        sprache: s,
        groesse: const Size(1280, 800),
        art: TargetPlatform.windows,
        browser: true,
        weg: PmWeg.browser);
    lauf('glas-schmal', sprache: s, groesse: const Size(360, 800), thema: liquidGlassId);
    lauf('glas-breit',
        sprache: s,
        groesse: const Size(1280, 800),
        art: TargetPlatform.windows,
        thema: liquidGlassId,
        weg: PmWeg.keiner);
  }
  if (_themen) {
    for (final thema in bauThemen()) {
      lauf('thema-${thema.id}',
          sprache: 'de', groesse: const Size(360, 780), thema: thema.id, kurz: true, mitEinladung: false);
    }
  }
}
