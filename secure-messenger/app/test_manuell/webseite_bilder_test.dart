// webseite_bilder_test.dart: Bilder fuer bitdm.net, gezeichnet von der App selbst.
//
//   flutter test test_manuell/webseite_bilder_test.dart --dart-define=ZIEL=/tmp/bilder
//
// WARUM: Nachgebaute Bilder auf der Webseite zeigten einen Sperrbildschirm, den es so nicht gibt
// (Henrik, 27.12.2026: "da denken leute das das so in echt aussieht tut es aber nicht"). Hier
// laeuft die echte Oberflaeche mit den Schriften, die sie auf Android hat; keine echten Konten.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/glas.dart';
import 'package:bitdm/core/lock/keystore_factor.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/glas_schrift.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _ziel = String.fromEnvironment('ZIEL', defaultValue: '/tmp/webseite-bilder');

class _Basis implements SecretStore {
  Uint8List? inhalt = Uint8List.fromList(List.generate(16, (i) => i + 7));
  @override
  Future<Uint8List?> read() async => inhalt;
  @override
  Future<void> write(Uint8List e) async => inhalt = e;
  @override
  Future<void> delete() async => inhalt = null;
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

Future<void> _schriften() async {
  Future<void> lade(String name, Iterable<File> dateien) async {
    final l = FontLoader(name);
    for (final d in dateien) {
      l.addFont(Future.value(d.readAsBytesSync().buffer.asByteData()));
    }
    await l.load();
  }

  for (final (name, datei) in [('Doto', 'Doto'), ('Chivo Mono', 'ChivoMono'), ('BitDM Symbole', 'NotoSansSymbols2-BitDM'), ('BitDM Mathe', 'NotoSansMath-BitDM')]) {
    await lade(name, [File('assets/fonts/$datei.ttf')]);
  }
  // Roboto liegt beim Flutter-SDK. Im Test heisst die Schrift des Systems "FlutterTest" oder "Roboto".
  final sdk = File(Platform.resolvedExecutable).parent.path.split('/bin/cache/').first;
  final roboto = Directory('$sdk/bin/cache/artifacts/material_fonts').listSync().whereType<File>().where((f) => RegExp(r'Roboto-(Regular|Medium|Bold|Light)\.ttf').hasMatch(f.path)).toList();
  for (final name in ['Roboto', 'FlutterTest']) {
    await lade(name, roboto);
  }
  await lade('MaterialIcons', [File('$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')]);
}

void main() {
  for (final sprache in ['de', 'en']) {
    testWidgets('Sperre und Panik-Wort ($sprache)', (tester) async {
      Directory(_ziel).createSync(recursive: true);
      tester.view
        ..physicalSize = const Size(412 * 3, 892 * 3)
        ..devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      // Nach dem Panik-Wort gilt wieder die Sprache des Geraets.
      tester.platformDispatcher.localesTestValue = [Locale(sprache)];
      tester.platformDispatcher.localeTestValue = Locale(sprache);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
      final ordner = Directory.systemTemp.createTempSync('bitdm-bilder'), ablage = _Ablage(), k = GlobalKey();
      final st = AppState(FakeMessengerCore()..simulateExistingIdentity = true,
          tresor: VaultSecretStore(datei: vaultDateiIn(ordner.path), basis: _Basis(), jetzt: () => 1000), ablagen: (_) => ablage);
      Future<void> warte([int runden = 5]) async {
        for (var i = 0; i < runden; i++) {
          await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 40)));
          await tester.pump(const Duration(milliseconds: 250));
        }
      }

      Future<void> bild(String name) => tester.runAsync(() async {
            final i = await (k.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 3);
            File('$_ziel/$name-$sprache.png').writeAsBytesSync((await i.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
          });

      await tester.runAsync(() async {
        await _schriften();
        await GlasSchriften.lade(); // die Zeichen (Schloss, Auge) stehen in jedem Thema
        await st.boot();
        await st.setzeEinstellungen(st.einstellungen.copyWith(sprache: sprache, thema: 'nocturne'));
        await st.fuegePasswortHinzu('Kupfer-Regen-Turm-Zaun-9042');
        await st.bestaetigeMitPasswort('Kupfer-Regen-Turm-Zaun-9042');
        await st.setzePanikPasswort('Kiwi Mango');
      });
      Glas.instanz.stand.value = const GlasStand(moeglich: true, eigen: true);
      await tester.pumpWidget(RepaintBoundary(key: k, child: BitApp(state: st)));
      await warte();
      await tester.runAsync(() => st.sperreWieder());
      await warte();
      await tester.enterText(find.byKey(const ValueKey('sperre-passwort')), 'Kiwi Mango');
      await warte(2);
      await bild('sperre');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await warte(40);
      await bild('nach-panik');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
      Glas.instanz = Glas();
      st.dispose();
      ordner.deleteSync(recursive: true);
    });
  }
}
