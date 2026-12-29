// ersatz_relay_test.dart — Wechsel zwischen Haupt- und Ersatz-Relay: der ECHTE
// Relay auf einem festen Anschluss, mit ausgetauschter Datenbank.
//
// Ein Ersatz kennt manches noch nicht oder nicht mehr: das Geraet, seine
// Geraeteliste, die Sperren. Nichts davon darf BitDM auf Dauer aussperren, weder
// dort noch nach der Rueckkehr.
import 'dart:convert';
import 'dart:io';

import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/store/signal_store_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:libsignal/libsignal.dart' show PrivateKey, PublicKey, SignedPreKeyRecord;

import '../support/geraete_koppeln.dart';
import '../support/loeschen.dart';
import '../support/nutzer.dart';
import '../support/python_befehl.dart';

class _Relay {
  _Relay(this.ordner);
  final Directory ordner;
  late final int port;
  Process? p;
  final aus = StringBuffer();

  Uri get uri => Uri.parse('http://127.0.0.1:$port');
  String db(String name) => '${ordner.path}/$name.db';

  Future<void> bereite() async {
    final s = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    port = s.port;
    await s.close();
  }

  Future<void> auf(String name) async {
    p = await startePython([
      '-m', 'uvicorn', 'relay_server:app', '--app-dir', Directory('../server').absolute.path,
      '--host', '127.0.0.1', '--port', '$port', '--ws-per-message-deflate', 'false',
    ], environment: {
      'BITDM_DB': db(name),
      'BITDM_RATE_BURST': '5000',
      'BITDM_RELAY_NAMEN': '127.0.0.1',
      'BITDM_NEUE_ADRESSEN': '5000',
      'PYTHONUNBUFFERED': '1',
    });
    p!.stdout.transform(utf8.decoder).listen(aus.write);
    p!.stderr.transform(utf8.decoder).listen(aus.write);
    final c = HttpClient();
    for (var i = 0; i < 200; i++) {
      try {
        final r = await (await c.getUrl(uri.replace(path: '/health'))).close();
        await r.drain<void>();
        if (r.statusCode == 200) return c.close();
      } on Object {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
    fail('Relay startet nicht: $aus');
  }

  Future<void> zu() async {
    p?.kill(ProcessSignal.sigkill);
    await p?.exitCode;
    p = null;
    // Unter Windows ist der beendete Prozess der Starter `py`; Python selbst
    // geht einen Augenblick spaeter. Antwortete er noch, hielte [auf] ihn fuer
    // den neuen Relay.
    for (var i = 0; i < 100; i++) {
      try {
        (await Socket.connect(InternetAddress.loopbackIPv4, port,
                timeout: const Duration(seconds: 1)))
            .destroy();
      } on SocketException {
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    fail('Der beendete Relay antwortet noch');
  }

  Future<String> sql(String name, String was, [List<String> mit = const []]) async {
    final r = await fuehrePythonAus([
      '-c',
      'import sqlite3,sys,json\nc=sqlite3.connect(sys.argv[1])\nr=c.execute(sys.argv[2], sys.argv[3:]).fetchall()\nc.commit()\nprint(json.dumps(r, default=lambda b: len(b)))',
      db(name), was, ...mit,
    ]);
    expect(r.exitCode, 0, reason: '${r.stderr}');
    return '${r.stdout}'.trim();
  }

  Future<void> kopiere(String von, String nach) async {
    final r = await fuehrePythonAus(['-c', 'import sqlite3,sys\na=sqlite3.connect(sys.argv[1]);b=sqlite3.connect(sys.argv[2]);a.backup(b);b.close()', db(von), db(nach)]);
    expect(r.exitCode, 0, reason: '${r.stderr}');
  }

  int zahl(String was) => was.allMatches(aus.toString()).length;
}

extension on Nutzer {
  /// Die App startet neu; die Woerter sind weg, die Datenbank liegt noch da.
  Future<void> neustartOhneIdentitaet() async {
    await core.dispose();
    core = RealMessengerCore(secretStore: tresor, databasePath: pfad, relayUri: relayUri);
    await core.initialize();
  }
}

void main() {
  late Directory tmp;
  late _Relay relay;
  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('bitdm_ersatz');
    relay = _Relay(tmp);
    await relay.bereite();
    await relay.auf('haupt');
  });
  tearDown(() async {
    await relay.zu();
    await loescheGeduldig(tmp);
  });

  /// So oft verbinden, wie es der Wecker der App in ein paar Minuten taete.
  Future<int?> versuche(Nutzer n, [int hoechstens = 8]) async {
    for (var i = 1; i <= hoechstens; i++) {
      await n.core.connect();
      if (await Nutzer.warteBis(() => n.core.connectionState == ConnectionState.online,
          frist: const Duration(milliseconds: 300))) {
        return i;
      }
    }
    return null;
  }

  Future<Nutzer> neu(String name) async {
    final a = Nutzer(name, '${tmp.path}/$name.sqlite', relay.uri);
    addTearDown(a.aufraeumen);
    await a.starten();
    return a;
  }

  test('DIE APP SCHICKT HOECHSTENS SO VIELE SCHLUESSEL, wie der Relay nimmt', () {
    final server = File('../server/relay_server.py').readAsStringSync();
    int grenze(String name) =>
        int.parse(RegExp('$name", (\\d+)').firstMatch(server)!.group(1)!);
    expect(RealMessengerCore.preKeyJeAnmeldung, grenze('BITDM_OTK_MAX'));
    expect(RealMessengerCore.kyberJeAnmeldung, grenze('BITDM_KYBER_OTK_MAX'));
  });

  test('der Vorrat ging einmal zur Neige, dann kennt der Relay das Geraet nicht mehr', () async {
    final a = await neu('a');
    await a.core.createIdentity();
    expect(await versuche(a), 1);
    final ich = a.core.myId;
    await a.core.disconnect();
    // Andere haben sich seine Schluessel geholt: beim Verbinden sagt der Relay "knapp".
    await relay.sql('haupt', 'DELETE FROM one_time_kyber_prekeys WHERE user_id=?', [ich]);
    expect(await versuche(a), 1);
    await Nutzer.warteBis(() => relay.zahl('"POST /register HTTP/1.1" 200') >= 2);
    await a.core.disconnect();
    // Hier liegen jetzt mehr Schluessel, als der Relay je Anmeldung nimmt.
    expect(a.core.signalStoreFuerTest.kyberEinmalCount,
        greaterThan(RealMessengerCore.kyberJeAnmeldung));
    await relay.kopiere('haupt', 'haupt-stand');
    // Der Ersatz (oder derselbe nach dem Aufraeumen) hat die Liste, aber nicht das Geraet.
    await relay.sql('haupt', 'DELETE FROM identities WHERE user_id=?', [ich]);
    final n = await versuche(a);
    // Und zurueck zu dem Relay, der das Geraet kennt.
    await relay.zu();
    await loescheGeduldig(File(relay.db('haupt')));
    await relay.kopiere('haupt-stand', 'haupt');
    await relay.auf('haupt');
    final m = await versuche(a);
    await a.neustart();
    final o = await versuche(a);
    expect([n, m, o], everyElement(isNotNull));
    expect(relay.zahl('"POST /register HTTP/1.1" 422'), 0);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('dem Ersatz fehlt die Geraeteliste, und er fuehrt schon fuenf Geraete', () async {
    final a = await neu('a');
    await a.core.createIdentity();
    expect(await versuche(a), 1);
    final ich = a.core.myId;
    await a.core.disconnect();
    final spalten = (jsonDecode(await relay.sql('haupt', 'SELECT name FROM pragma_table_info(\'identities\')')) as List)
        .map((x) => (x as List).first as String).where((x) => x != 'device_id').join(',');
    for (var g = 2; g <= 6; g++) {
      await relay.sql('haupt', 'INSERT INTO identities (device_id,$spalten) SELECT $g,$spalten FROM identities WHERE user_id=? AND device_id=1', [ich]);
    }
    await relay.sql('haupt', 'DELETE FROM identities WHERE user_id=? AND device_id=1', [ich]);
    await relay.sql('haupt', 'DELETE FROM geraetelisten WHERE user_id=?', [ich]);
    final n = await versuche(a);
    expect(n, isNotNull);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('DER ERSATZ HAT DIE GERAETELISTE VON VOR DEM BEITRITT: das neue Geraet kommt trotzdem herein', () async {
    final a = await neu('a'), b = await neu('b');
    await a.core.createIdentity();
    expect(await versuche(a), 1);
    await relay.kopiere('haupt', 'ersatz');
    await b.core.restoreIdentity(await a.core.getRecoveryPhrase());
    await koppele(a, b);
    await a.core.disconnect();
    await b.core.disconnect();
    await relay.zu();
    await relay.auf('ersatz');
    expect(await versuche(a), isNotNull);
    final nb = await versuche(b);
    await a.core.disconnect();
    await relay.zu();
    await relay.auf('haupt');
    final zb = await versuche(b);
    expect(zb, isNotNull, reason: 'b kommt nicht zurueck');
    expect(nb, isNotNull, reason: 'b ist waehrend des ganzen Ersatzbetriebs draussen');
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('der Ersatz kennt die Adresse gar nicht, mehrmals hintereinander', () async {
    final a = await neu('a');
    await a.core.createIdentity();
    expect(await versuche(a), 1);
    for (var i = 0; i < 4; i++) {
      await a.core.disconnect();
      await relay.zu();
      await relay.auf('leer$i');
      final n = await versuche(a);
      expect(n, isNotNull);
    }
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('EINE WOCHE ALT: beim Oeffnen wird erneuert, danach vergisst der Relay das Geraet', () async {
    final a = await neu('a');
    await a.core.createIdentity();
    expect(await versuche(a), 1);
    final ich = a.core.myId;
    await a.core.disconnect();
    // Der signierte Schluessel ist acht Tage alt.
    final store = a.core.signalStoreFuerTest;
    final id = store.state.signedPreKeys.keys.single;
    final r = await store.loadSignedPreKey(id);
    await store.storeSignedPreKey(
        id,
        SignedPreKeyRecord(
            id: id,
            timestamp: BigInt.from(DateTime.now().subtract(const Duration(days: 8)).millisecondsSinceEpoch),
            publicKey: PublicKey.deserialize(bytes: r!.publicKey()),
            privateKey: PrivateKey.deserialize(bytes: r.privateKey()),
            signature: r.signature()));
    SignalStoreRepository(a.core.datenbankFuerTest).commit(store);
    await a.neustart();
    expect(await versuche(a), 1);
    await a.core.disconnect();
    await relay.sql('haupt', 'DELETE FROM identities WHERE user_id=?', [ich]);
    final n = await versuche(a);
    expect(n, isNotNull);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('ABGEMELDET und mit den Woertern wieder aufgenommen, mit altem Vorrat', () async {
    final a = await neu('a'), b = await neu('b');
    await a.core.createIdentity();
    expect(await versuche(a), 1);
    final ich = a.core.myId;
    final woerter = await a.core.getRecoveryPhrase();
    await a.core.disconnect();
    await relay.sql('haupt', 'DELETE FROM one_time_kyber_prekeys WHERE user_id=?', [ich]);
    expect(await versuche(a), 1);
    await Nutzer.warteBis(() => relay.zahl('"POST /register HTTP/1.1" 200') >= 2);
    await b.core.restoreIdentity(woerter);
    await koppele(a, b);
    await b.core.meldeGeraetAb(a.core.geraetId);
    expect(await Nutzer.warteBis(() => a.core.geraeteStand == ListenStand.abgemeldet), isTrue);
    await a.neustartOhneIdentitaet();
    await a.core.restoreIdentity(woerter);
    await a.core.connect();
    final code = await b.core.starteHinzufuegen();
    await a.core.trittBei(code);
    await Nutzer.warteBis(() => a.core.geraeteStand == ListenStand.mitglied, frist: const Duration(seconds: 15));
    final n = await versuche(a);
    expect(n, isNotNull);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('der Vorrat wuchs durch einen leeren Ersatz', () async {
    final a = await neu('a');
    await a.core.createIdentity();
    expect(await versuche(a), 1);
    final ich = a.core.myId;
    await a.core.disconnect();
    await relay.zu();
    await relay.auf('leer');
    expect(await versuche(a), isNotNull);
    await a.core.disconnect();
    await relay.sql('leer', 'DELETE FROM identities WHERE user_id=?', [ich]);
    final n = await versuche(a);
    expect(n, isNotNull);
  }, timeout: const Timeout(Duration(minutes: 2)));
}
