// themen_test.dart — Themen, ihr langsamer Wechsel, und der Entschluesselungs-
// Effekt an eintreffenden Nachrichten.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/themen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../support/einst.dart';
import '../support/woerter_probe_hilfe.dart';

class FunkAttrappe implements Nahfunk {
  @override
  Future<Funkzustand> zustand() async => const Funkzustand(
      zuAlt: false, vorhanden: true, an: true, rechte: true, jeWerbung: 20);
  @override
  Future<Rechtelage> fordereRechte() async => Rechtelage.erteilt;
  @override
  Future<void> oeffneEinstellungen() async {}
  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnsupportedError('${i.memberName} wird hier nicht gebraucht');
}

void main() {
  group('die Themen selbst', () {
    final alle = bauThemen();

    test('jede Kennung nur einmal, Material ist dabei', () {
      final ids = alle.map((t) => t.id).toList();
      expect(ids.toSet().length, ids.length);
      expect(ids, containsAll(['nocturne', 'papier', 'material', 'materialHell']));
    });

    test('das Wandern zieht nur durch dunkle Themen', () {
      final kreis = wanderKreis(alle);
      expect(kreis, isNotEmpty);
      expect(kreis.every((t) => t.dunkel), isTrue,
          reason: 'nachts von allein auf Papierweiss waere ein Blendangriff');
    });

    test('Material nimmt die Akzentfarbe des Systems', () {
      final ohne = alle.firstWhere((t) => t.id == 'material');
      final mit = bauThemen(systemAkzent: const Color(0xFF00897B))
          .firstWhere((t) => t.id == 'material');
      expect(mit.pal.accent, isNot(ohne.pal.accent));
      expect(ohne.monoSchrift, isNull, reason: 'Material setzt die Schrift des Systems');
    });

    test('Pal.lerp trifft beide Enden', () {
      final a = alle[0].pal, b = alle[5].pal;
      expect(Pal.lerp(a, b, 0).bg, a.bg);
      expect(Pal.lerp(a, b, 1).bg, b.bg);
      expect(Pal.lerp(a, b, 0.5).bg, isNot(anyOf(a.bg, b.bg)));
    });
  });

  group('in der App', () {
    late AppState st;

    setUp(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              const MethodChannel('bitdm/fenster'), (_) async => true);
      st = AppState(FakeMessengerCore())..funk = FunkAttrappe();
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
      st.dispose();
    });

    Future<void> warte(WidgetTester tester, [int ms = 400]) async {
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(Duration(milliseconds: ms ~/ 2));
      }
    }

    Future<void> bisZurListe(WidgetTester tester) async {
      await tester.runAsync(() async => st.boot());
      await tester.pumpWidget(BitApp(state: st));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('CREATE IDENTITY'));
      await tester.pump(const Duration(milliseconds: 600));
      await warte(tester, 600);
      await woerterNotiert(tester);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('SKIP FOR NOW'));
      await tester.pump(const Duration(milliseconds: 400));
      // Seit 23.11.2026 fragt die App, bevor es ohne Schutz weitergeht (SEC-H1).
      await tester.tap(find.byKey(const ValueKey('ohne-schutz-weiter')));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('CHATS'));
      await warte(tester);
    }

    Color hintergrund(WidgetTester tester) =>
        tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor!;

    // SEIT 24.10.2026: kurz ueberblenden, kein Schleier. Bis dahin legte jede
    // Wahl 2,8 s lang einen Chiffreschleier ueber den Bildschirm.
    testWidgets('EIN THEMA WAEHLEN: KURZ UEBERBLENDEN, KEIN SCHLEIER', (tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await bisZurListe(tester);
      final phosphor = bauThemen().firstWhere((t) => t.id == 'phosphor');
      expect(hintergrund(tester), isNot(phosphor.pal.bg));

      await tester.tap(find.text('SETTINGS'));
      await warte(tester);
      await oeffneGruppe(tester, 'aussehen');
      await tester.ensureVisible(find.byKey(const ValueKey('thema-phosphor')));
      await tester.tap(find.byKey(const ValueKey('thema-phosphor')));
      // Ein Bild nach der Wahl: der Wechsel laeuft, ohne Schleier.
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump();
      expect(find.byType(ChiffreSchleier), findsNothing, reason: 'der Schleier ist wieder da');

      // warte(…, 200) laesst 0,4 s vergehen: laenger darf es nicht dauern.
      await warte(tester, 200);
      expect(st.einstellungen.thema, 'phosphor', reason: 'die Wahl wurde nicht gespeichert');
      expect(hintergrund(tester), phosphor.pal.bg, reason: 'nach 0,4 s noch nicht im neuen Thema');
      expect(find.byType(ChiffreSchleier), findsNothing);
      expect(anzeigeThema.value.id, 'phosphor', reason: 'Dialoge behielten das alte Thema');
      anzeigeThema.value = bauThemen().first;
    });

    testWidgets('DAS GESPEICHERTE THEMA STEHT BEIM START SOFORT DA, OHNE WECHSEL',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await bisZurListe(tester);
      final phosphor = bauThemen().firstWhere((t) => t.id == 'phosphor');
      // Gespeichert, aber nicht in den Einstellungen gewaehlt: so sieht es
      // fuer die Oberflaeche aus, wenn beim Start oder nach dem Entsperren
      // die Einstellungen geladen werden.
      await tester.runAsync(() => st.setzeEinstellungen(st.einstellungen.copyWith(thema: 'phosphor')));
      await tester.pump();
      expect(hintergrund(tester), phosphor.pal.bg, reason: 'das Thema glitt herein, statt dazustehen');
      expect(find.byType(ChiffreSchleier), findsNothing);
      expect(anzeigeThema.value.id, 'phosphor');
      anzeigeThema.value = bauThemen().first;
    });

    testWidgets('DIE SPRACHE WIRD GESPEICHERT', (tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 1400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await bisZurListe(tester);
      await tester.tap(find.text('SETTINGS'));
      await warte(tester);
      await oeffneGruppe(tester, 'aussehen');
      await tester.tap(find.text('Deutsch'));
      await warte(tester);
      expect(st.einstellungen.sprache, 'de');
      expect(find.text('AUSSEHEN & SPRACHE'), findsWidgets);
    });

    testWidgets('EINE EINTREFFENDE NACHRICHT ENTSCHLUESSELT SICH SICHTBAR',
        (tester) async {
      await bisZurListe(tester);
      await tester.tap(
          find.byWidgetPredicate((w) => w is Text && (w.data ?? '').contains('2L-X')).first,
          warnIfMissed: false);
      await warte(tester, 600);
      await tester.enterText(find.byType(TextField).last, 'Hallo');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      // Der Entwurfskern antwortet nach 1,1 s (Testzeit) mit "Understood.".
      await warte(tester, 700);
      expect(find.text('Understood.'), findsNothing,
          reason: 'die Antwort stand sofort im Klartext da');
      expect(find.byType(EntschluesselnderText), findsOneWidget);

      // Der Effekt laeuft auf der echten Uhr: er muss auch einen Neuaufbau der
      // Liste ueberstehen, und dafuer haelt die Oberflaeche den Startzeitpunkt.
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1500)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.text('Understood.'), findsOneWidget,
          reason: 'nach dem Effekt steht der Klartext nicht da');
    });
  });
}
