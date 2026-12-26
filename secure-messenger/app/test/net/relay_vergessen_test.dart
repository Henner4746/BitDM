// relay_vergessen_test.dart — der Relay hat dieses Geraet vergessen.
//
// Am 25.09.2026 im Emulator gefunden: der Relay kennt das Geraet nicht mehr
// (neue Datenbank, oder er hat es nach langer Funkstille aufgeraeumt) und
// schliesst die WebSocket mit 4401 "erst /register aufrufen". Die App hielt
// sich trotzdem fuer angemeldet (`relay_angemeldet_bei` stand noch da),
// meldete sich nie neu an und zeigte fuer immer "ohne Verbindung".

import 'dart:io';

import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/net/netz_typen.dart' show Netzlage;
import 'package:bitdm/core/verbindungstest.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/nutzer.dart';
import '../support/python_befehl.dart';
import '../support/relay_process.dart';

void main() {
  Relay? relay;
  late Directory tmp;

  setUpAll(() async => relay = await Relay.starten());
  tearDownAll(() async => relay?.beenden());

  setUp(() => tmp = Directory.systemTemp.createTempSync('bitdm_vergessen'));
  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  test('VERGISST DER RELAY DAS GERAET, MELDET ES SICH BEIM NAECHSTEN VERSUCH NEU AN',
      () async {
    if (relay == null) return;
    final alice = Nutzer('alice', '${tmp.path}/alice.db', relay!.uri);
    addTearDown(alice.aufraeumen);
    await alice.starten();
    await alice.core.createIdentity();
    await alice.core.connect();
    expect(await Nutzer.warteBis(() => alice.core.connectionState == ConnectionState.online),
        isTrue, reason: 'Alice kam gar nicht erst online');
    final ich = alice.core.myId;

    await alice.core.disconnect();

    // Der Relay vergisst Alice — so, wie es das Aufraeumen vergessener
    // Geraete oder eine frische Datenbank tut.
    final db = '${relay!.datenverzeichnis.path}/relay.db'.replaceAll('\\', '/');
    final r = await fuehrePythonAus([
      '-c',
      'import sqlite3,sys; c=sqlite3.connect(sys.argv[1]); '
          'c.execute("DELETE FROM one_time_prekeys WHERE user_id=?", (sys.argv[2],)); '
          'c.execute("DELETE FROM identities WHERE user_id=?", (sys.argv[2],)); '
          'c.commit(); print(c.execute("SELECT COUNT(*) FROM identities WHERE user_id=?", (sys.argv[2],)).fetchone()[0])',
      db, ich,
    ]);
    expect(r.exitCode, 0, reason: '${r.stderr}');
    expect((r.stdout as String).trim(), '0');

    // Erster Versuch: der Relay sagt 4401. Das darf scheitern — aber es muss
    // den Vermerk "angemeldet" loeschen.
    await alice.core.connect();
    await Nutzer.warteBis(() => alice.core.connectionState != ConnectionState.connecting);

    // Der naechste Versuch (in der App der Wiederverbindungszeitgeber) meldet
    // sich neu an und kommt online.
    if (alice.core.connectionState != ConnectionState.online) {
      await alice.core.connect();
    }
    expect(
        await Nutzer.warteBis(() => alice.core.connectionState == ConnectionState.online),
        isTrue,
        reason: 'nach dem Vergessen kam Alice nie wieder online — keine Neuanmeldung');
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('VERLIERT DER RELAY NUR DIE GERAETELISTE, bleibt das Geraet bei seiner '
      'gemerkten und kommt online', () async {
    final alice = Nutzer('alice', '${tmp.path}/liste.db', relay!.uri);
    addTearDown(alice.aufraeumen);
    await alice.starten();
    await alice.core.createIdentity();
    await alice.core.connect();
    final ich = alice.core.myId;
    final db = '${relay!.datenverzeichnis.path}/relay.db'.replaceAll('\\', '/');

    /// Gibt die Epoche zurueck, die der Relay danach kennt (0: keine Liste).
    Future<int> beimRelay({bool loeschen = false}) async {
      final r = await fuehrePythonAus([
        '-c',
        'import sqlite3,sys; c=sqlite3.connect(sys.argv[1]); '
            'sys.argv[3]=="1" and c.execute("DELETE FROM geraetelisten WHERE user_id=?", (sys.argv[2],)); '
            'c.commit(); r=c.execute("SELECT epoche FROM geraetelisten WHERE user_id=?", (sys.argv[2],)).fetchone(); '
            'print(r[0] if r else 0)',
        db, ich, loeschen ? '1' : '0',
      ]);
      expect(r.exitCode, 0, reason: '${r.stderr}');
      return int.parse((r.stdout as String).trim());
    }

    Future<void> verliereUndVerbinde() async {
      await alice.core.disconnect();
      expect(await beimRelay(loeschen: true), 0);
      await alice.core.connect();
      expect(
          await Nutzer.warteBis(
              () => alice.core.connectionState == ConnectionState.online),
          isTrue);
      expect(alice.core.geraeteStand, ListenStand.mitglied);
    }

    // Fassung 1 bekommt er wieder.
    expect(await beimRelay(), 1);
    await verliereUndVerbinde();
    expect(await beimRelay(), 1);
    expect(alice.core.relayVerschweigtListe, isNull);

    // Eine spaetere auch, und danach geht es mit ihr genau so weiter.
    await alice.core.meldeAlleAnderenAb();
    expect(await beimRelay(), 2);
    await verliereUndVerbinde();
    expect(await beimRelay(), 2);
    expect(alice.core.relayVerschweigtListe, isNull);
    await alice.core.meldeAlleAnderenAb();
    expect(await beimRelay(), 3);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('VERGISST ER ALLES UND MELDET SICH ZUERST EIN ANDERES GERAET NEU AN, sagt BitDM auf dem '
      'alten, woran es liegt, und nicht "Netz pruefen"', () async {
    final alt = Nutzer('alt', '${tmp.path}/alt.db', relay!.uri);
    addTearDown(alt.aufraeumen);
    await alt.starten();
    final woerter = await alt.core.createIdentity();
    await alt.core.connect();
    // Ein paar Fassungen weiter als alles, was der Server gleich kennt.
    await alt.core.meldeAlleAnderenAb();
    await alt.core.meldeAlleAnderenAb();
    expect(alt.core.listeBeimServerAelter, isFalse);
    final ich = alt.core.myId;
    await alt.core.disconnect();
    final r = await fuehrePythonAus([
      '-c',
      'import sqlite3,sys; c=sqlite3.connect(sys.argv[1]); '
          '[c.execute(f"DELETE FROM {t} WHERE user_id=?", (sys.argv[2],)) '
          'for t in ("one_time_prekeys","identities","geraetelisten")]; c.commit()',
      '${relay!.datenverzeichnis.path}/relay.db'.replaceAll('\\', '/'), ich,
    ]);
    expect(r.exitCode, 0, reason: '${r.stderr}');

    final neu = Nutzer('neu', '${tmp.path}/neu.db', relay!.uri);
    addTearDown(neu.aufraeumen);
    await neu.starten();
    await neu.core.restoreIdentity(woerter);
    await neu.core.connect();
    expect(await Nutzer.warteBis(() => neu.core.connectionState == ConnectionState.online),
        isTrue, reason: 'Voraussetzung');

    for (var i = 0; i < 2; i++) {
      await alt.core.connect();
      await Nutzer.warteBis(() => alt.core.connectionState != ConnectionState.connecting);
    }
    expect(alt.core.connectionState, isNot(ConnectionState.online));
    expect(alt.core.listeBeimServerAelter, isTrue);
    final b = await Verbindungstest(alt.core.testUmgebung,
            listeAelter: alt.core.listeBeimServerAelter,
            netzlage: (_, {ohneNamen = false}) async => Netzlage.da)
        .lauf();
    final zeile = b.schritte.firstWhere((s) => s.schluessel == 'pruefRelay');
    expect(zeile.hinweis, 'n_geraete.listeAelter');
    expect(zeile.rat, isNull);
  }, timeout: const Timeout(Duration(minutes: 2)));
}
