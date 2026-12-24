// apple_glas_test.dart — Liquid Glass am echten Mac, zum Ansehen.
//
// Gestartet von tools/apple_glas.sh, je einmal vor einem bunten, einem weissen
// und einem schwarzen Hintergrund. Rechnen und Schalten prueft
// test/oberflaeche/glas_test.dart; hier entstehen die Bilder: mit und ohne, in
// einem dunklen und einem hellen Thema, und beim Ziehen am Fenster.
//
// Mit dem Uebungskern und seinen erfundenen Chats, ohne Relay.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/fenster.dart';
import 'package:bitdm/core/glas.dart';
import 'package:bitdm/main.dart' as app;
import 'package:bitdm/oberflaeche/glas_flaeche.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:window_manager/window_manager.dart';

final _grund = Platform.environment['BITDM_HINTERGRUND'] ?? 'bunt';

Future<void> _ruf(String art, String weg, [String was = '']) async {
  final r = await HttpClient().openUrl(art, Uri.parse('http://127.0.0.1:8613$weg'));
  r.write(was);
  await (await r.close()).drain<void>();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized().framePolicy =
      LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('Glas', (tester) async {
    Future<void> ruhe([int ms = 900]) => tester.pump(Duration(milliseconds: ms));
    Future<void> bild(String name) async {
      await Fenster.nachVorn();
      await ruhe();
      await _ruf('PUT', '/bild/$_grund-$name');
    }

    var gut = false;
    try {
      final st = AppState(FakeMessengerCore()..simulateExistingIdentity = true);
      await st.boot();
      // Mit der Sperre waeren die Bilder leer.
      await st.setzeEinstellungen(st.einstellungen.copyWith(blockScreenshots: false));
      runApp(app.BitApp(state: st));
      await ruhe(2500);
      expect(Glas.instanz.stand.value.moeglich, isTrue, reason: 'macOS vor 26?');
      stderr.writeln('Stand: ausgesetzt ${Glas.instanz.stand.value.ausgesetzt}, '
          'oben ${Glas.instanz.stand.value.oben}');

      await tester.tap(find.byKey(ValueKey('chat-${st.aktiveKontakte.first.id}')));
      await ruhe();
      for (final (thema, name) in const [('nocturne', 'dunkel'), ('papier', 'hell')]) {
        for (final glas in const [false, true]) {
          await st.setzeEinstellungen(st.einstellungen.copyWith(thema: thema, glas: glas));
          await ruhe(1500);
          expect(find.byWidgetPredicate((w) => w is GlasFlaeche && w.aktiv),
              glas ? findsNWidgets(3) : findsNothing);
          await bild('$name-${glas ? 'mit' : 'ohne'}');
        }
      }
      // Beim Ziehen am Fenster: das Glas muss mitkommen.
      await windowManager.ensureInitialized();
      await windowManager.setSize(const Size(980, 620));
      await ruhe(1500);
      await bild('klein-mit');
      await windowManager.setSize(const Size(1280, 752));
      await ruhe(1200);
      await tester.tap(find.byWidgetPredicate((w) =>
          w is Text && (w.data ?? '').toLowerCase() == 'einstellungen').last);
      await ruhe();
      await bild('einstellungen-mit');
      // Und wieder wie vorher.
      await st.setzeEinstellungen(st.einstellungen.copyWith(thema: 'nocturne', glas: false));
      await ruhe(1500);
      await bild('zurueck-ohne');
      gut = true;
    } catch (e, s) {
      stderr.writeln('FEHLER $e\n$s');
      rethrow;
    } finally {
      await _ruf('PUT', '/w/ergebnis-$_grund', gut ? 'gut' : 'schlecht');
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}
