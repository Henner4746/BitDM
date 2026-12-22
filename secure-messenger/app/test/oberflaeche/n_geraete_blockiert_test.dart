// n_geraete_blockiert_test.dart — jemand ist auf einem ANDEREN eigenen Geraet
// blockiert, sein Chat steht hier noch (Gegenpruefung, 22.12.2026).
//
// Diesen Zustand gab es vorher nicht: Blockieren nahm den Kontakt immer mit.
// Jede Liste, die "aktive Kontakte" anbot, bot deshalb auch ihn wieder an.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/woerter_probe_hilfe.dart';

/// Ein Entwurfskern, in dem [nebenan] blockiert ist, ohne dass der Kontakt
/// hier verschwindet — so kommt es vom anderen Geraet an.
class _NebenanKern extends FakeMessengerCore {
  String? nebenan;
  final gesendetAn = <String>[];

  @override
  Future<List<BlockierteAdresse>> getBlockierte() async => [
        ...await super.getBlockierte(),
        if (nebenan != null)
          BlockierteAdresse(adresse: nebenan!, seit: DateTime.utc(2026, 12, 22)),
      ];

  @override
  Future<void> hebeBlockierungAuf(String adresse) async {
    if (adresse == nebenan) nebenan = null;
    await super.hebeBlockierungAuf(adresse);
  }

  @override
  Future<Message> sendMessage(String contactId, String text,
      {String? antwortAuf,
      DateTime? um,
      bool geheim = false,
      bool weitergeleitet = false}) {
    gesendetAn.add(contactId);
    return super.sendMessage(contactId, text,
        antwortAuf: antwortAuf,
        um: um,
        geheim: geheim,
        weitergeleitet: weitergeleitet);
  }
}

void main() {
  late _NebenanKern kern;
  late AppState st;

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    kern = _NebenanKern();
    st = AppState(kern);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  Future<void> warte(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> bisZurChatliste(WidgetTester tester) async {
    await tester.runAsync(() async => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('CREATE IDENTITY'));
    await tester.pump(const Duration(milliseconds: 600));
    await warte(tester);
    await woerterNotiert(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('SKIP FOR NOW'));
    await tester.pump(const Duration(milliseconds: 400));
    final ohne = find.byKey(const ValueKey('ohne-schutz-weiter'));
    if (ohne.evaluate().isNotEmpty) await tester.tap(ohne);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('CHATS').first);
    await warte(tester);
  }

  /// Der erste Kontakt der Liste ist ab jetzt nebenan blockiert.
  Future<String> blockiereNebenan(WidgetTester tester) async {
    final id = st.aktiveKontakte.firstWhere((k) => !st.istNotizen(k.id)).id;
    await tester.runAsync(() async {
      final fremd = '${id.substring(0, id.length - 1)}2';
      kern.nebenan = id;
      // Laedt die Liste neu, wie nach einer Meldung vom anderen Geraet.
      await st.hebeBlockierungAuf(fremd);
    });
    await warte(tester);
    expect(st.istBlockiert(id), isTrue, reason: 'die Vorlage taugt nicht');
    expect(st.aktiveKontakte.any((k) => k.id == id), isTrue,
        reason: 'der Chat muss stehen bleiben');
    return id;
  }

  testWidgets('KEIN ZIEL MEHR: Weiterleiten und Verteiler lassen ihn aus',
      (tester) async {
    await bisZurChatliste(tester);
    final id = st.aktiveKontakte.firstWhere((k) => !st.istNotizen(k.id)).id;
    expect(st.weiterleitZiele('').contains(id), isTrue,
        reason: 'GEGENPROBE: vorher war er ein Ziel');
    await blockiereNebenan(tester);

    expect(st.weiterleitZiele('').contains(id), isFalse);
    expect(st.schreibbareKontakte.any((k) => k.id == id), isFalse);

    await tester.runAsync(() async {
      await st.legeVerteilerAn('Alle', [id]);
      kern.gesendetAn.clear();
      await st.sendeAnVerteiler(st.verteiler.single.id, 'Hallo zusammen');
    });
    expect(kern.gesendetAn, isEmpty,
        reason: 'eine blockierte Person bekaeme die Nachricht trotzdem');
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
  });

  testWidgets('IM CHATMENUE steht "Aufheben" statt noch einmal "Blockieren"',
      (tester) async {
    await bisZurChatliste(tester);
    final id = await blockiereNebenan(tester);

    await tester.longPress(find.byKey(ValueKey('chat-$id')).first);
    await warte(tester);
    expect(find.text(textFuer('en', 'blockieren.knopf')), findsNothing);
    final auf = find.text(textFuer('en', 'blockieren.aufheben'));
    expect(auf, findsOneWidget);
    await tester.ensureVisible(auf);
    await tester.pump();
    await tester.tap(auf);
    await warte(tester);
    expect(st.istBlockiert(id), isFalse);
    expect(st.weiterleitZiele('').contains(id), isTrue);
    expect(find.text(textFuer('en', 'n_geraete.wiederFrei')), findsOneWidget,
        reason: '"Der alte Chat kommt nicht zurueck" waere hier falsch');
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
  });

  testWidgets('IM KONTAKTBLATT ebenso', (tester) async {
    await bisZurChatliste(tester);
    final id = await blockiereNebenan(tester);
    await tester.tap(find.byKey(ValueKey('chat-$id')).first);
    await warte(tester);
    expect(find.byKey(const ValueKey('chat-blockiert')), findsOneWidget);
    await tester.tap(find.textContaining('DETAILS').first, warnIfMissed: false);
    await warte(tester);
    Finder knopf(String k) => find.byWidgetPredicate((w) =>
        w is Text &&
        (w.data ?? '').toUpperCase() == textFuer('en', k).toUpperCase());
    expect(knopf('removeContact'), findsOneWidget,
        reason: 'das Blatt ist nicht offen');
    expect(knopf('blockieren.knopf'), findsNothing);
    // Einer unter dem Chat, einer im Blatt.
    expect(knopf('blockieren.aufheben'), findsNWidgets(2));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
  });
}
