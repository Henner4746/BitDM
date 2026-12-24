// gruppen_hinweise_test.dart — die grauen Zeilen im Gruppenverlauf in der
// Oberflaeche: AppState laedt sie und zieht sie nach, der Chat zeigt sie
// zwischen den Nachrichten, mit Kurzform oder "Du".

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/woerter_probe_hilfe.dart';

void main() {
  late AppState st;

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    st = AppState(FakeMessengerCore());
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  String kurz(String adresse) => shortId(adresseFormatiert(adresse));

  test('DIE ZEILEN KOMMEN NACH, SOLANGE DIE GRUPPE OFFEN IST — UND GEHEN MIT DER IDENTITAET',
      () async {
    await st.boot();
    await st.identitaetAnlegen();
    final [k1, k2, ...] = st.aktiveKontakte.map((k) => k.id).toList();
    final gid = await st.legeGruppeAn('Wanderung', [k1]);
    await st.unterhaltungOeffnen(gid);
    expect(st.hinweiseZu(gid), isEmpty, reason: 'das Anlegen ist keine Aenderung');

    await st.fuegeZuGruppeHinzu(gid, [k2]);
    await pumpEventQueue();
    expect([for (final h in st.hinweiseZu(gid)) '${h.art.name}:${h.wer}'],
        ['hinzugefuegt:$k2'],
        reason: 'ohne erneutes Oeffnen — wer gerade hinsieht, soll es sehen');

    await st.verlasseGruppe(gid);
    await pumpEventQueue();
    // Ich war Admin: hinter "Du hast verlassen" steht, wer uebernimmt.
    expect([for (final h in st.hinweiseZu(gid).skip(1)) '${h.art.name}:${h.wer}'],
        ['verlassen:${st.meineAdresse}', 'uebernommen:$k1']);

    // Nicht geladene Gruppen werden nicht nebenbei mitgelesen.
    final andere = await st.legeGruppeAn('Andere', [k1]);
    await st.fuegeZuGruppeHinzu(andere, [k2]);
    await pumpEventQueue();
    expect(st.gruppenHinweise.containsKey(andere), isFalse);

    // Dieselbe Stelle raeumt beim Sperren auf (_vergissAngezeigtes).
    await st.allesLoeschen();
    expect(st.gruppenHinweise, isEmpty,
        reason: 'wer wann dazukam, kommt aus der Datenbank wie die Verlaeufe');
  });

  testWidgets('IM CHAT: GRAUE ZEILEN IN DER RICHTIGEN REIHENFOLGE, DANN "YOU LEFT"',
      (tester) async {
    await tester.runAsync(() async => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('CREATE IDENTITY'));
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 200));
    }
    await woerterNotiert(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('SKIP FOR NOW'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const ValueKey('ohne-schutz-weiter')));
    await tester.pump(const Duration(milliseconds: 400));

    final [k1, k2, ...] = st.aktiveKontakte.map((k) => k.id).toList();
    final gid = (await tester.runAsync(() async {
      final gid = await st.legeGruppeAn('Wanderung', [k1]);
      await st.fuegeZuGruppeHinzu(gid, [k2]);
      await st.benenneGruppe(gid, 'Grillen');
      await st.entferneAusGruppe(gid, k1);
      return gid;
    }))!;
    await tester.tap(find.text('CHATS'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Grillen'));
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(st.offeneUnterhaltung, gid);

    final dazu = find.textContaining('${kurz(k2)} was added');
    final name = find.textContaining('Group renamed to "Grillen"');
    final weg = find.textContaining('${kurz(k1)} was removed');
    expect(dazu, findsOneWidget);
    expect(name, findsOneWidget);
    expect(weg, findsOneWidget);
    expect(tester.getTopLeft(dazu).dy, lessThan(tester.getTopLeft(name).dy));
    expect(tester.getTopLeft(name).dy, lessThan(tester.getTopLeft(weg).dy));

    // Mit Uhrzeit: wann dieses Geraet es erfahren hat.
    final zeile = tester.widget<Text>(dazu).data!;
    expect(zeile, matches(RegExp(r' · \d\d:\d\d$')));

    await tester.runAsync(() async {
      await st.verlasseGruppe(gid);
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('You left the group'), findsOneWidget,
        reason: 'betrifft es einen selbst, heisst es "Du", nicht die eigene Kurzform');
    expect(find.textContaining('${kurz(st.meineAdresse)} left'), findsNothing);
  });

  test('DEUTSCH MIT UMLAUTEN, "DU" UND DEM NEUEN NAMEN', () {
    expect(textFuer('de', 'gruppen_hinweise.hinzugefuegt'), '{wer} wurde hinzugefügt');
    expect(textFuer('de', 'gruppen_hinweise.duEntfernt'), 'Du wurdest entfernt');
    expect(textFuer('de', 'gruppen_hinweise.umbenannt'), contains('{name}'));
    for (final sprache in ['en', 'de']) {
      expect(textFuer(sprache, 'gruppen_hinweise.zweiterVerwalter'),
          contains('{wer}'));
      for (final k in ['hinzugefuegt', 'verlassen', 'entfernt', 'nichtMehrDabei']) {
        expect(textFuer(sprache, 'gruppen_hinweise.$k'), contains('{wer}'),
            reason: '$sprache/$k');
        expect(textFuer(sprache, 'gruppen_hinweise.du${k[0].toUpperCase()}${k.substring(1)}'),
            isNot(contains('{wer}')),
            reason: '$sprache/du-$k');
      }
    }
  });
}
