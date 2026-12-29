// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
// retro_bilder_test.dart: die Bildschirme im Thema "Retro", gezeichnet von der App selbst, zum
// Ansehen.
//
//   flutter test test_manuell/retro_bilder_test.dart --dart-define=ZIEL=/tmp/bilder \
//       --dart-define=BITDM_SPRUNGKNOPF=false
//
// Mit --dart-define=NUR=360-hell-100 nur eine Lage. Keine echten Konten, nichts geht ins Netz.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/glas.dart';
import 'package:bitdm/core/lock/keystore_factor.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/material_farben.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/glas_schrift.dart';
import 'package:bitdm/oberflaeche/retro_stil.dart';
import 'package:bitdm/themen.dart' show bauThemen;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/support/n_dialoge_hilfe.dart' show NahfunkAttrappe;
import '../test/support/uebungsverlauf.dart';

const _ziel = String.fromEnvironment('ZIEL', defaultValue: '/tmp/retro-bilder');
const _nur = String.fromEnvironment('NUR');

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

const _passwort = 'Kupfer-Regen-Turm-Zaun-9042';

void main() {
  for (final (form, groesse, rand, art) in [
    ('360', const Size(360, 800), 24.0, TargetPlatform.android),
    ('320', const Size(320, 568), 0.0, TargetPlatform.android),
    ('quer', const Size(800, 360), 0.0, TargetPlatform.android),
    ('tablet', const Size(1280, 800), 24.0, TargetPlatform.android),
    ('hochkant', const Size(700, 1000), 24.0, TargetPlatform.android),
    ('pc', const Size(1200, 800), 0.0, TargetPlatform.windows),
  ]) {
    for (final dunkel in [false, true]) {
      for (final skala in [1.0, 2.0]) {
        final lage = '$form-${dunkel ? 'dunkel' : 'hell'}-${(skala * 100).round()}';
        if (_nur.isNotEmpty && !_nur.split(',').any(lage.startsWith)) continue;
        testWidgets(lage, (tester) async {
          debugDefaultTargetPlatformOverride = art;
          try {
            await _bilder(tester, lage, groesse, rand, dunkel, skala);
            await _einstieg(tester, lage, groesse, rand, dunkel, skala);
          } finally {
            debugDefaultTargetPlatformOverride = null;
          }
        });
      }
    }
  }
}

final _k = GlobalKey();

Future<void> _warte(WidgetTester tester, [int runden = 5]) async {
  for (var i = 0; i < runden; i++) {
    await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump(const Duration(milliseconds: 250));
  }
}

Future<void> _bild(WidgetTester tester, String lage, String name) async {
  await tester.runAsync(() async {
    final i = await (_k.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
    File('$_ziel/$lage-$name.png')
        .writeAsBytesSync((await i.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
  });
  // EIN UEBERLAUF SOLL MAN LESEN, nicht nur im Bild suchen.
  final f = tester.takeException();
  if (f != null) {
    debugPrint('!! $lage $name: ${'$f'.split('\n').first}');
    if (f is Error) debugPrint('${f.stackTrace}'.split('\n').take(12).join('\n'));
  }
}

Future<void> _stelleEin(WidgetTester tester, Size groesse, double rand, bool dunkel, double skala) async {
  Directory(_ziel).createSync(recursive: true);
  tester.view
    ..devicePixelRatio = 2
    ..physicalSize = groesse * 2;
  final kante = FakeViewPadding(top: rand == 0 ? 0 : 24 * 2, bottom: rand * 2);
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
  await tester.runAsync(() async {
    await _schriften();
    await GlasSchriften.lade();
  });
  anzeigeThema.value = bauThemen().first;
  final hand = debugDefaultTargetPlatformOverride == TargetPlatform.android;
  Glas.instanz.stand.value = GlasStand(moeglich: true, eigen: true, hand: hand, systemDeckt: hand, dunkel: dunkel);
  MaterialFarben.instanz = MaterialFarben();
  MaterialFarben.instanz.stand.value = MaterialStand(dunkel: dunkel);
}

Future<void> _bilder(WidgetTester tester, String lage, Size groesse, double rand, bool dunkel, double skala) async {
  await _stelleEin(tester, groesse, rand, dunkel, skala);
  final ordner = Directory.systemTemp.createTempSync('bitdm-bilder');
  final kern = FakeMessengerCore()..simulateExistingIdentity = true;
  final st = AppState(kern,
      tresor: VaultSecretStore(
          datei: vaultDateiIn(ordner.path),
          basis: InMemorySecretStore()..write(Uint8List.fromList(List.generate(16, (i) => i + 7))),
          jetzt: () => 1000),
      ablagen: (_) => _Ablage())
    ..funk = NahfunkAttrappe();
  Future<void> warte([int runden = 5]) => _warte(tester, runden);
  Future<void> bild(String name) => _bild(tester, lage, name);
  Future<void> tipp(String key) async {
    final f = find.byKey(ValueKey(key));
    if (f.evaluate().isEmpty) return debugPrint('-- $lage: $key fehlt');
    await Scrollable.ensureVisible(tester.element(f.first), alignment: .5);
    await tester.pump();
    await tester.tap(f.first, warnIfMissed: false);
    await warte();
  }

  final amPc = debugDefaultTargetPlatformOverride == TargetPlatform.windows;
  late Uebungsverlauf verlauf;
  await tester.runAsync(() async {
    await st.boot();
    await st.setzeEinstellungen(
        st.einstellungen.copyWith(sprache: 'de', thema: retroId, entschluesseln: false, materialAngeboten: true));
  });
  await tester.pumpWidget(RepaintBoundary(key: _k, child: BitApp(state: st)));
  await warte();
  await tester.runAsync(() async {
    verlauf = Uebungsverlauf(st, kern);
    await verlauf.fuelle();
  });
  st.spracheMoeglich = true;
  await warte();
  await bild('01-liste');

  final ben = find.byKey(ValueKey('chat-${verlauf.ben}'));
  if (ben.evaluate().isEmpty) {
    await tester.scrollUntilVisible(ben, 100,
        scrollable: find
            .descendant(of: find.byKey(const PageStorageKey('retro-chatliste')), matching: find.byType(Scrollable))
            .first);
  }
  await Scrollable.ensureVisible(tester.element(ben), alignment: .3);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  await tester.longPress(ben, warnIfMissed: false);
  await warte(3);
  await bild('02-listenmenue');
  await tester.binding.handlePopRoute();
  await warte(3);
  await tester.tap(ben, warnIfMissed: false);
  await warte();
  await bild('03-chat');
  await tester.enterText(find.byKey(const ValueKey('schreibfeld')), 'Bis gleich am Steg!');
  await warte(2);
  final letzte = st.verlaufVon(verlauf.ben).lastWhere((m) => !m.isMine && m.kind == MessageKind.text);
  final text = find.textContaining(letzte.text.split('*').first.split('\n').first, findRichText: true);
  if (text.evaluate().isNotEmpty) {
    // Am Rechner mit der rechten Maustaste, dann steht das Menue am Zeiger.
    amPc
        ? await tester.tap(text.last, buttons: kSecondaryButton, warnIfMissed: false)
        : await tester.longPress(text.last, warnIfMissed: false);
    await warte(3);
    await bild('04-menue');
    // Von ganz unten in die Rueckfrage.
    final weg = find.text('Für mich löschen');
    if (weg.evaluate().isNotEmpty) {
      await Scrollable.ensureVisible(tester.element(weg.last));
      await tester.pump();
      await tester.tap(weg.last, warnIfMissed: false);
      await warte(3);
      await bild('05-rueckfrage');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await warte(3);
    } else {
      await tester.binding.handlePopRoute();
      await warte(3);
    }
  }
  if (find.byKey(const ValueKey('info-knopf')).evaluate().isNotEmpty) {
    await tester.tap(find.byKey(const ValueKey('info-knopf')).last, warnIfMissed: false);
    await warte(3);
    await bild('06-info');
    await tester.binding.handlePopRoute();
    await warte(3);
  }
  await tipp('plus-knopf');
  await bild('07-plus');
  await tester.binding.handlePopRoute();
  await warte(3);
  await tipp('frist-knopf');
  await bild('08-frist');
  await tester.binding.handlePopRoute();
  await warte(3);
  // Mit offener Tastatur.
  if (debugDefaultTargetPlatformOverride == TargetPlatform.android) {
    tester.view.viewInsets = FakeViewPadding(bottom: (groesse.height * .36) * 2);
    await warte(2);
    await bild('09-tastatur');
    tester.view.resetViewInsets();
    await warte(2);
  }

  if (find.byKey(const ValueKey('reiter-set')).evaluate().isEmpty) {
    await tester.binding.handlePopRoute();
    await warte();
  }
  await tester.tap(find.byKey(const ValueKey('reiter-id')), warnIfMissed: false);
  await warte();
  await bild('10-id');
  await tester.tap(find.byKey(const ValueKey('reiter-set')), warnIfMissed: false);
  await warte();
  await bild('11-einst');
  final roll = find.descendant(
      of: find.byKey(const ValueKey('einst-uebersicht')), matching: find.byType(Scrollable));
  if (roll.evaluate().isNotEmpty) {
    await tester.drag(roll.first, const Offset(0, -900), warnIfMissed: false);
    await warte(3);
    await bild('12-einst-unten');
    await tester.drag(roll.first, const Offset(0, 2000), warnIfMissed: false);
    await warte(3);
  }
  for (final (nr, seite) in ['aussehen', 'sperre', 'privat', 'chats', 'verbindung', 'notfall', 'meldungen', 'konto'].indexed) {
    await tipp('einst-$seite');
    await bild('${13 + nr}-$seite');
    await tester.binding.handlePopRoute();
    await warte();
  }
  await tipp('einst-verbindung');
  await tester.tap(find.text('Server').first, warnIfMissed: false);
  await warte();
  await bild('32-server');
  await tester.binding.handlePopRoute();
  await warte(3);
  await tester.binding.handlePopRoute();
  await warte();
  await tipp('wallet-zeile');
  await bild('24-wallet');
  await tester.binding.handlePopRoute();
  await warte();
  // "Alles löschen": nur ansehen.
  await tipp('einst-notfall');
  final panik = find.text('Panik-Modus');
  if (panik.evaluate().isNotEmpty) {
    await tester.tap(panik.last, warnIfMissed: false);
    await warte(3);
    await bild('25-panik');
    await tester.binding.handlePopRoute();
    await warte(3);
  }
  await tester.binding.handlePopRoute();
  await warte();
  await tipp('hilfe-zeile');
  await bild('21-hilfe');
  await tester.binding.handlePopRoute();
  await warte();

  await tester.tap(find.byKey(const ValueKey('reiter-chats')), warnIfMissed: false);
  await warte();
  if (find.byKey(const ValueKey('verbindungsstand')).evaluate().isNotEmpty) {
    await tester.tap(find.byKey(const ValueKey('verbindungsstand')), warnIfMissed: false);
    await warte(3);
    await bild('26-verbindungsblatt');
    await tester.binding.handlePopRoute();
    await warte(3);
  }
  final hinzu = find.bySemanticsLabel('Kontakt hinzufügen');
  await tester.tap(hinzu.first, warnIfMissed: false);
  await warte();
  await bild('27-hinzufuegen');
  await tester.binding.handlePopRoute();
  await warte();
  await tester.runAsync(() => st.unterhaltungOeffnen(st.gruppen.first.id));
  final gruppe = find.byKey(ValueKey('chat-${st.gruppen.first.id}'));
  await tester.scrollUntilVisible(gruppe, 100,
      scrollable: find
          .descendant(of: find.byKey(const PageStorageKey('retro-chatliste')), matching: find.byType(Scrollable))
          .first);
  await Scrollable.ensureVisible(tester.element(gruppe), alignment: .5);
  await tester.pump();
  await tester.tap(gruppe, warnIfMissed: false);
  await warte();
  await bild('28-gruppe');
  await tester.tap(find.byKey(const ValueKey('info-knopf')).last, warnIfMissed: false);
  await warte(3);
  await bild('29-gruppenblatt');
  await tester.binding.handlePopRoute();
  await warte(3);

  await tester.runAsync(() async {
    await st.fuegePasswortHinzu(_passwort);
    await st.bestaetigeMitPasswort(_passwort);
    await st.sperreWieder();
  });
  await warte();
  await bild('22-sperre');
  await tester.enterText(find.byKey(const ValueKey('sperre-passwort')), 'falsch');
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await warte(30);
  await bild('23-sperre-falsch');

  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 12));
  Glas.instanz = Glas();
  MaterialFarben.instanz = MaterialFarben();
  st.dispose();
  ordner.deleteSync(recursive: true);
}

/// Der Einstieg. In der App gibt es ihn hier nur mit den zwoelf Woertern von spaeter: ohne Identitaet
/// gilt immer das Thema einer neuen Installation.
Future<void> _einstieg(WidgetTester tester, String lage, Size groesse, double rand, bool dunkel, double skala) async {
  await _stelleEin(tester, groesse, rand, dunkel, skala);
  final vorher = AppState.neuesThemaImTest;
  AppState.neuesThemaImTest = retroId;
  final st = AppState(FakeMessengerCore())..funk = NahfunkAttrappe();
  await tester.runAsync(st.boot);
  await tester.pumpWidget(RepaintBoundary(key: _k, child: BitApp(state: st)));
  await _warte(tester);
  await _bild(tester, lage, '30-einstieg');
  final los = find.byKey(const ValueKey('einstieg-los'));
  await Scrollable.maybeOf(tester.element(los))?.position.ensureVisible(tester.renderObject(los));
  await tester.pump();
  await tester.tap(los, warnIfMissed: false);
  await _warte(tester, 14);
  await _bild(tester, lage, '31-woerter');
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 12));
  st.dispose();
  AppState.neuesThemaImTest = vorher;
  Glas.instanz = Glas();
  MaterialFarben.instanz = MaterialFarben();
}
