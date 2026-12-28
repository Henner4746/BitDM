// retro_weiche_test.dart: "Retro" waehlt man, es kommt nie von selbst, und die anderen Themen
// merken nichts davon.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/glas.dart';
import 'package:bitdm/core/material_farben.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/glas_schrift.dart';
import 'package:bitdm/oberflaeche/m3_stil.dart' show materialIds;
import 'package:bitdm/oberflaeche/retro_stil.dart';
import 'package:bitdm/oberflaeche/retro_teile.dart';
import 'package:bitdm/themen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/echte_schriften.dart';
import '../support/einst.dart';
import '../support/n_dialoge_hilfe.dart' show NahfunkAttrappe;

void main() {
  final vorher = AppState.neuesThemaImTest;
  // Die Pruefschrift ist doppelt so breit wie jede echte.
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await ladeEchteSchriften();
    await GlasSchriften.lade();
  });
  setUp(() {
    AppState.neuesThemaImTest = null;
    anzeigeThema.value = bauThemen().first;
    MaterialFarben.instanz = MaterialFarben();
    Glas.instanz = Glas();
  });
  tearDown(() {
    AppState.neuesThemaImTest = vorher;
    MaterialFarben.instanz = MaterialFarben();
    anzeigeThema.value = bauThemen().first;
  });

  Future<void> warte(WidgetTester tester, [int runden = 5]) async {
    for (var i = 0; i < runden; i++) {
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  Future<AppState> starte(WidgetTester tester, String thema) async {
    await tester.binding.setSurfaceSize(const Size(420, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final st = AppState(FakeMessengerCore()..simulateExistingIdentity = true)..funk = NahfunkAttrappe();
    addTearDown(st.dispose);
    await tester.runAsync(() async {
      await st.boot();
      await st.setzeEinstellungen(st.einstellungen.copyWith(thema: thema, sprache: 'en', materialAngeboten: true));
    });
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
    return st;
  }

  Future<void> weg(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  }

  test('NIE VOREINGESTELLT, auf keinem System', () {
    for (final art in TargetPlatform.values) {
      debugDefaultTargetPlatformOverride = art;
      try {
        expect(AppState.neuesThema, isNot(retroId), reason: art.name);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    }
  });

  testWidgets('MAN WAEHLT ES IN DEN EINSTELLUNGEN, und kommt genauso zurueck', (tester) async {
    final st = await starte(tester, 'nocturne');
    await tester.tap(find.text('SETTINGS').last);
    await warte(tester);
    await oeffneGruppe(tester, 'aussehen');
    await warte(tester);
    final kachel = find.byKey(const ValueKey('thema-retro'));
    await tester.ensureVisible(kachel);
    // Einen Punkt hoeher als die Nachbarin, und alles darunter rueckte in jedem Thema mit.
    expect(tester.getSize(kachel), tester.getSize(find.byKey(const ValueKey('thema-aurora'))));
    await tester.tap(kachel);
    await warte(tester);
    expect(st.einstellungen.thema, retroId);
    expect(anzeigeThema.value.retro, isNotNull);
    expect(find.byType(RetroFenster), findsWidgets);
    final alt = find.byKey(const ValueKey('thema-papier'));
    await tester.ensureVisible(alt);
    await tester.tap(alt);
    await warte(tester);
    expect(st.einstellungen.thema, 'papier');
    expect(anzeigeThema.value.retro, isNull);
    expect(find.byType(RetroFenster), findsNothing);
    await weg(tester);
  });

  testWidgets('HELL UND DUNKEL folgen dem Geraet, auch im Lauf', (tester) async {
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await starte(tester, retroId);
    expect(anzeigeThema.value.retro!.dunkel, isFalse);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await warte(tester);
    expect(anzeigeThema.value.retro!.dunkel, isTrue);
    expect(Theme.of(tester.element(find.byType(RetroFenster).first)).scaffoldBackgroundColor,
        RetroFarben(dunkel: true).flaeche);
    await weg(tester);
  });

  testWidgets('IN KEINEM ANDEREN THEMA STEHT ETWAS VON RETRO', (tester) async {
    for (final id in ['nocturne', 'papier', 'phosphor', ...materialIds]) {
      await starte(tester, id);
      expect(anzeigeThema.value.id, id);
      expect(RetroStil.von(tester.element(find.byType(Scaffold).first)), isNull, reason: id);
      expect(find.byType(RetroFenster), findsNothing, reason: id);
      expect(find.byType(RetroTaste), findsNothing, reason: id);
      await weg(tester);
    }
  });
}
