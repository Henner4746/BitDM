// gruppen_hinweise_test.dart — die grauen Zeilen im Gruppenverlauf, Ende zu
// Ende: echte Kerne, echter Relay (lib/core/gruppen_hinweise.dart).
//
// Gemessen wird, was JEDES Geraet aus dem macht, was es ohnehin bekommt —
// den Staenden des Admins, den Austritten, den eigenen Aenderungen. Es geht
// dafuer nichts Neues ueber die Leitung.

import 'dart:io';

import 'package:bitdm/core/messenger_core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/nutzer.dart';
import '../support/relay_process.dart';

void main() {
  Relay? relay;
  late Directory tmp;
  var n = 0;

  setUpAll(() async => relay = await Relay.starten());
  tearDownAll(() async => relay?.beenden());

  setUp(() => tmp = Directory.systemTemp.createTempSync('bitdm_hinweise'));
  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  Future<Nutzer> nutzer(String name) async {
    final u = Nutzer(name, '${tmp.path}/${name}_${n++}.db', relay!.uri);
    addTearDown(u.aufraeumen);
    await u.starten();
    await u.core.createIdentity();
    await u.core.connect();
    return u;
  }

  Future<void> befreunde(Nutzer a, Nutzer b) async {
    await a.core.addContact(b.core.myId);
    expect(
        await Nutzer.warteBis(() => b.kontaktEreignisse.any((e) =>
            e.type == ContactEventType.incomingRequest &&
            e.contactId == a.core.myId)),
        isTrue);
    await b.core.acceptRequest(a.core.myId);
    expect(
        await Nutzer.warteBis(() => a.kontaktEreignisse.any((e) =>
            e.type == ContactEventType.requestAccepted &&
            e.contactId == b.core.myId)),
        isTrue);
  }

  /// "art:wer" bzw. "umbenannt:Name" — lesbar in der Fehlermeldung.
  Future<List<String>> zeilen(Nutzer u, String gid) async => [
        for (final h in await u.core.getGruppenHinweise(gid))
          '${h.art.name}:${h.wer ?? h.name}',
      ];

  /// Wartet, bis bei [u] genau [erwartet] steht — der Stand kommt ueber den
  /// Relay, also nicht sofort.
  Future<void> erwarte(Nutzer u, String gid, List<String> erwartet) async {
    final ende = DateTime.now().add(const Duration(seconds: 20));
    while (DateTime.now().isBefore(ende)) {
      final jetzt = await zeilen(u, gid);
      if (jetzt.length == erwartet.length &&
          Iterable<int>.generate(jetzt.length).every((i) => jetzt[i] == erwartet[i])) {
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(await zeilen(u, gid), erwartet, reason: 'bei ${u.name}');
  }

  Future<void> wartetAufGruppe(Nutzer u, String gid) async {
    final ende = DateTime.now().add(const Duration(seconds: 20));
    Future<bool> kennt() async =>
        (await u.core.getGruppen()).any((g) => g.id == gid && g.aktiv);
    while (!await kennt() && DateTime.now().isBefore(ende)) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    expect(await kennt(), isTrue, reason: '${u.name} kennt die Gruppe nicht');
  }

  test('Relay laeuft — sonst sagt hier nichts etwas aus', () {
    expect(relay, isNotNull);
  });

  test('HINZUFUEGEN, UMBENENNEN, ENTFERNEN: DIE ZEILEN STEHEN BEI ALLEN',
      () async {
    final anna = await nutzer('anna');
    final bob = await nutzer('bob');
    final carl = await nutzer('carl');
    final dora = await nutzer('dora');
    await befreunde(anna, bob);
    await befreunde(anna, carl);
    await befreunde(anna, dora);
    final g = await anna.core.legeGruppeAn('Wanderung', [bob.core.myId, carl.core.myId]);
    final gid = g.id;
    await wartetAufGruppe(bob, gid);
    await wartetAufGruppe(carl, gid);
    // Wer sie anlegt, weiss es. Bei den anderen steht, woher sie kommt.
    final a = anna.core.myId;
    expect(await zeilen(anna, gid), isEmpty);
    expect(await zeilen(bob, gid), ['angelegt:$a']);

    // Bob schreibt zuerst; die Zeile gehoert HINTER seine Nachricht.
    final m = await bob.core.sendMessage(gid, 'Samstag um neun?');
    expect(await Nutzer.warteBis(() => anna.eingang.any((x) => x.id == m.id)),
        isTrue);

    final d = dora.core.myId;
    await anna.core.fuegeZuGruppeHinzu(gid, [d]);
    expect(await zeilen(anna, gid), ['hinzugefuegt:$d'],
        reason: 'die eigene Aenderung steht sofort da');
    expect((await anna.core.getGruppenHinweise(gid)).single.nach, m.id);
    await erwarte(bob, gid, ['angelegt:$a', 'hinzugefuegt:$d']);
    await erwarte(carl, gid, ['angelegt:$a', 'hinzugefuegt:$d']);
    expect((await bob.core.getGruppenHinweise(gid)).last.nach, m.id,
        reason: 'bei Bob war seine eigene Nachricht die letzte');
    // Dora kennt die Gruppe erst ab jetzt: bei ihr steht, wer sie holte.
    await wartetAufGruppe(dora, gid);
    expect(await zeilen(dora, gid), ['hinzugefuegt:$d']);
    expect((await dora.core.getGruppenHinweise(gid)).single.von, a);

    await anna.core.benenneGruppe(gid, 'Grillen');
    // Bei allen abwarten: kaeme ein spaeterer Stand zuerst, fasste er beide
    // Aenderungen in eine zusammen — richtig, aber in anderer Reihenfolge.
    await erwarte(bob, gid, ['angelegt:$a', 'hinzugefuegt:$d', 'umbenannt:Grillen']);
    await erwarte(carl, gid, ['angelegt:$a', 'hinzugefuegt:$d', 'umbenannt:Grillen']);
    await erwarte(dora, gid, ['hinzugefuegt:$d', 'umbenannt:Grillen']);

    final c = carl.core.myId;
    await anna.core.entferneAusGruppe(gid, c);
    final danach = ['hinzugefuegt:$d', 'umbenannt:Grillen', 'entfernt:$c'];
    expect(await zeilen(anna, gid), danach);
    await erwarte(bob, gid, ['angelegt:$a', ...danach]);
    // Carl selbst erfaehrt es auch — bei ihm heisst die Zeile "Du wurdest
    // entfernt" (die Oberflaeche erkennt die eigene Adresse).
    await erwarte(carl, gid, ['angelegt:$a', ...danach]);
    await erwarte(dora, gid, danach);

    // NUR AUF DEM GERAET, ABER DAUERHAFT: nach einem Neustart steht alles noch da.
    await bob.neustart();
    expect(await zeilen(bob, gid), ['angelegt:$a', ...danach]);
  });

  test('AUSTRETEN HEISST "VERLASSEN" — AUCH WENN DER ADMIN GEHT', () async {
    final anna = await nutzer('anna');
    final bob = await nutzer('bob');
    final carl = await nutzer('carl');
    await befreunde(anna, bob);
    await befreunde(anna, carl);
    final g = await anna.core
        .legeGruppeAn('Wanderung', [bob.core.myId, carl.core.myId]);
    final gid = g.id;
    await wartetAufGruppe(bob, gid);
    await wartetAufGruppe(carl, gid);

    // Carl geht. Anna verkuendet danach einen Stand ohne ihn; kommt der bei
    // Bob vor Carls Austritt an, sieht er erst aus wie ein Entfernen — der
    // Austritt stellt es richtig.
    final a = anna.core.myId;
    final c = carl.core.myId;
    await carl.core.verlasseGruppe(gid);
    expect(await zeilen(carl, gid), ['angelegt:$a', 'verlassen:$c']);
    await erwarte(anna, gid, ['verlassen:$c']);
    await erwarte(bob, gid, ['angelegt:$a', 'verlassen:$c']);

    // Die Admin geht: Bob rueckt nach. Bei ihm steht "verlassen", nicht
    // "entfernt" — entfernen kann den Admin niemand. Und dass er jetzt
    // verwaltet, sagt ihm die Zeile dahinter.
    final b = bob.core.myId;
    await anna.core.verlasseGruppe(gid);
    await erwarte(bob, gid,
        ['angelegt:$a', 'verlassen:$c', 'verlassen:$a', 'uebernommen:$b']);
    expect(await zeilen(anna, gid),
        ['verlassen:$c', 'verlassen:$a', 'uebernommen:$b']);
  });

  test('WIEDER AUFGENOMMEN: WAS DRAUSSEN GESCHAH, WIRD NICHT GERATEN', () async {
    final anna = await nutzer('anna');
    final bob = await nutzer('bob');
    final carl = await nutzer('carl');
    await befreunde(anna, bob);
    await befreunde(anna, carl);
    final g = await anna.core
        .legeGruppeAn('Wanderung', [bob.core.myId, carl.core.myId]);
    final gid = g.id;
    await wartetAufGruppe(bob, gid);
    await wartetAufGruppe(carl, gid);
    final a = anna.core.myId;
    final b = bob.core.myId;
    final c = carl.core.myId;

    Future<void> mitgliederBeiAnna(List<String> soll) async {
      final ende = DateTime.now().add(const Duration(seconds: 20));
      Future<List<String>> ist() async => (await anna.core.getGruppen()).single.mitglieder;
      while ((await ist()).join() != soll.join() && DateTime.now().isBefore(ende)) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      expect(await ist(), soll);
    }

    // Bob geht; waehrend er draussen ist, geht auch Carl — davon erfaehrt
    // Bob nichts, Carls Austritt geht nur an die, die noch drin sind.
    await bob.core.verlasseGruppe(gid);
    await mitgliederBeiAnna([a, c]);
    await erwarte(carl, gid, ['angelegt:$a', 'verlassen:$b']);
    await carl.core.verlasseGruppe(gid);
    await mitgliederBeiAnna([a]);

    await anna.core.fuegeZuGruppeHinzu(gid, [b]);
    await wartetAufGruppe(bob, gid);
    // Bob sieht: Carl ist nicht mehr dabei — ob er ging oder entfernt
    // wurde, weiss Bobs Geraet nicht, also steht es auch nicht da.
    await erwarte(bob, gid,
        ['angelegt:$a', 'verlassen:$b', 'nichtMehrDabei:$c', 'hinzugefuegt:$b']);
    expect(await zeilen(anna, gid), ['verlassen:$b', 'verlassen:$c', 'hinzugefuegt:$b']);
  });
}
