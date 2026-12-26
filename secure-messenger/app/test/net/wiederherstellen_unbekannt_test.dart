// wiederherstellen_unbekannt_test.dart — nach dem Wiederherstellen sagt die
// App, wenn der Relay zu den Woertern kein Geraet kennt (Sicherheitsbewertung
// vom 23.11.2026, SEC-H2).
//
// Die 12 Woerter haben nur vier Bit Pruefsumme. Etwa jede sechzehnte
// Verwechslung eines Wortes geht durch und ergibt still eine andere, leere
// Identitaet. Eine staerkere Pruefsumme passte nicht mehr zu den Woertern,
// die es schon gibt; der Relay weiss aber, ob unter einer Adresse je ein
// Geraet war.

import 'dart:io';

import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/nutzer.dart';
import '../support/relay_process.dart';

void main() {
  Relay? relay;
  late Directory tmp;
  var n = 0;

  setUpAll(() async => relay = await Relay.starten());
  tearDownAll(() async => relay?.beenden());
  setUp(() => tmp = Directory.systemTemp.createTempSync('bitdm_woerter'));
  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  Future<Nutzer> leer(String name) async {
    final u = Nutzer(name, '${tmp.path}/${name}_${n++}.db', relay!.uri);
    addTearDown(u.aufraeumen);
    await u.starten();
    return u;
  }

  test('Relay laeuft — sonst sagt hier nichts etwas aus', () {
    expect(relay, isNotNull);
  });

  test('WOERTER, ZU DENEN ES NIE EIN GERAET GAB: DER HINWEIS STEHT DA', () async {
    // Gueltige Woerter, die niemand je benutzt hat — genau das, was ein
    // durchgerutschter Tippfehler ergibt.
    final u = await leer('vertippt');
    await u.core.restoreIdentity(Bip39.generate());
    await u.core.connect();
    expect(u.core.wiederhergestelltUnbekannt, isTrue,
        reason: 'eine leere, fremde Identitaet entstand ohne jedes Wort');

    // "Die Woerter stimmen": weg, und zwar dauerhaft.
    u.core.vergissWiederhergestelltUnbekannt();
    expect(u.core.wiederhergestelltUnbekannt, isFalse);
    await u.neustart();
    await u.core.connect();
    expect(u.core.wiederhergestelltUnbekannt, isFalse);
  });

  // Funktionstest vom 25.12.2026, B-005: ohne Neustart nach "Alles loeschen"
  // behielt der Kern die Geraetekennung der alten Identitaet und fragte den
  // Relay deshalb gar nicht erst.
  test('NACH "ALLES LOESCHEN" OHNE NEUSTART: derselbe Hinweis', () async {
    final u = await leer('geloescht');
    await u.core.createIdentity();
    await u.core.connect();
    await u.core.wipeEverything();
    await u.core.restoreIdentity(Bip39.generate());
    await u.core.connect();
    expect(u.core.wiederhergestelltUnbekannt, isTrue);
  });

  test('UND MIT DEN EIGENEN WOERTERN BEKOMMT ES EINE EIGENE KENNUNG', () async {
    final alt = await leer('erstes');
    final woerter = await alt.core.createIdentity();
    await alt.core.connect();

    final u = await leer('zweites');
    await u.core.createIdentity();
    await u.core.connect();
    await u.core.wipeEverything();
    await u.core.restoreIdentity(woerter);
    await u.core.connect();
    expect(alt.core.geraetId, 1);
    expect(u.core.geraetId, isNot(1),
        reason: 'zwei Geraete mit derselben Kennung nehmen sich beim Relay die Post weg');
  });

  // Funktionstest vom 25.12.2026, B-013: dieselbe Ursache, eine Identitaet spaeter.
  // Sie meldete sich mit der Kennung der alten an und stand nach dem Neuladen als
  // "noch nicht bestaetigt" da, obwohl es nie ein anderes Geraet gab.
  test('EINE NEUE IDENTITAET NACH ZWEIMAL LOESCHEN SPERRT SICH NICHT AUS', () async {
    final u = await leer('zweimal');
    final woerter = await u.core.createIdentity();
    await u.core.connect();
    await u.core.wipeEverything();
    await u.core.restoreIdentity(woerter);
    await u.core.connect();
    expect(u.core.geraeteStand, ListenStand.beitrittNoetig,
        reason: 'sonst misst der Test nichts');
    await u.core.wipeEverything();

    await u.core.createIdentity();
    await u.core.connect();
    expect(u.core.connectionState, ConnectionState.online);
    expect(u.core.geraetId, 1);
    await u.neustart();
    await u.core.connect();
    expect(u.core.connectionState, ConnectionState.online);
    expect(u.core.geraeteStand, ListenStand.mitglied);
  });

  test('DIE ECHTEN WOERTER EINER BENUTZTEN IDENTITAET: KEIN HINWEIS', () async {
    final alt = await leer('alt');
    final woerter = await alt.core.createIdentity();
    await alt.core.connect();

    final neu = await leer('neu');
    await neu.core.restoreIdentity(woerter);
    await neu.core.connect();
    expect(neu.core.wiederhergestelltUnbekannt, isFalse,
        reason: 'der Relay kennt ein Geraet dieser Identitaet');
  });

  test('EINE NEU ANGELEGTE IDENTITAET IST KEINE WIEDERHERSTELLUNG', () async {
    final u = await leer('frisch');
    await u.core.createIdentity();
    await u.core.connect();
    expect(u.core.wiederhergestelltUnbekannt, isFalse);
  });
}
