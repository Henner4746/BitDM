// serverwechsel_test.dart — auf einen eigenen Server umstellen und zurueck.
//
// ZWEI ECHTE SERVER, ECHTE KERNE. "bitdm.net" heisst hier der, mit dem die App
// gebaut ist, "eigener" der andere. Was dabei stimmen muss, steht in
// docs/EIGENER-SERVER.md: es geht nichts verloren, es wird nichts Falsches
// behauptet, und nach dem Panik-Wort weiss niemand mehr, dass es ihn gab.

import 'dart:convert';
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/net/eigener_server.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/ganzer_server.dart';
import '../support/geraete_koppeln.dart';
import '../support/nutzer.dart';

void main() {
  GanzerServer? standard;
  GanzerServer? eigen;
  late Directory tmp;
  var n = 0;

  setUpAll(() async {
    standard = await GanzerServer.starten();
    eigen = await GanzerServer.starten();
  });
  tearDownAll(() async {
    await standard?.beenden();
    await eigen?.beenden();
  });
  setUp(() => tmp = Directory.systemTemp.createTempSync('bitdm_wechsel'));
  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  EigenerServer dort() => EigenerServer(eigen!.uri);

  Future<Nutzer> nutzer(String name, {bool verbinden = true}) async {
    // Je Nutzer ein eigener Ordner: Anhaenge liegen neben der Datenbank.
    final ort = Directory('${tmp.path}/${name}_${n++}')..createSync();
    final u = Nutzer(name, '${ort.path}/bitdm.db', standard!.uri);
    addTearDown(u.aufraeumen);
    await u.starten();
    u.core.quittungsVerzug = () => Duration.zero;
    u.core.gruppenTakt = Duration.zero;
    await u.core.createIdentity();
    if (verbinden) {
      await u.core.connect();
      expect(u.core.connectionState, ConnectionState.online, reason: name);
    }
    return u;
  }

  Future<bool> bis(Future<bool> Function() wahr, {int sekunden = 20}) async {
    final ende = DateTime.now().add(Duration(seconds: sekunden));
    while (!await wahr()) {
      if (DateTime.now().isAfter(ende)) return false;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    return true;
  }

  Future<ContactState?> stand(Nutzer bei, Nutzer von) async =>
      (await bei.core.getContacts())
          .where((k) => k.id == von.core.myId)
          .firstOrNull
          ?.state;

  Future<bool> bekommt(Nutzer u, Message m) =>
      Nutzer.warteBis(() => u.eingang.any((x) => x.id == m.id));
  Future<bool> zugestellt(Nutzer u, Message m) => Nutzer.warteBis(() => u.statusEreignisse
      .any((s) => s.messageId == m.id && s.status == MessageStatus.delivered));
  Future<Message> nachricht(Nutzer u, String chat, String id) async =>
      (await u.core.getMessages(chat)).firstWhere((m) => m.id == id);

  Future<void> befreunde(Nutzer a, Nutzer b) async {
    await a.core.addContact(b.core.myId);
    expect(await bis(() async => await stand(b, a) != null), isTrue);
    await b.core.acceptRequest(a.core.myId);
    expect(await bis(() async => await stand(a, b) == ContactState.active), isTrue);
    final hin = await a.core.sendMessage(b.core.myId, 'hin');
    expect(await bekommt(b, hin), isTrue);
    final her = await b.core.sendMessage(a.core.myId, 'her');
    expect(await bekommt(a, her), isTrue);
    expect(await zugestellt(a, hin) && await zugestellt(b, her), isTrue);
  }

  test('BEIDE SERVER LAUFEN — sonst sagt hier nichts etwas aus', () {
    expect(standard, isNotNull);
    expect(eigen, isNotNull);
  });

  test('HIN UND ZURUECK: was wartet, geht hinaus, sobald beide am selben sind', () async {
    final anna = await nutzer('anna');
    final bob = await nutzer('bob');
    await befreunde(anna, bob);
    final id = bob.core.myId;

    await anna.core.wechsleServer(dort());
    expect(anna.core.connectionState, ConnectionState.online);
    expect(anna.core.eigenerServer!.relay, eigen!.uri);
    expect(eigen!.kennt(anna.core.myId), isTrue);

    // Bob ist noch bei bitdm.net. Kein Fehler, kein "gesendet": sie wartet.
    final wartet = [
      for (var i = 0; i < 5; i++) await anna.core.sendMessage(id, 'wartet $i'),
    ];
    expect(await Nutzer.warteBis(() => anna.core.relayKenntNicht(id)), isTrue);
    await anna.core.nachversandRuhtFuerTest;
    for (final m in wartet) {
      expect((await nachricht(anna, id, m.id)).status, MessageStatus.sending);
    }

    await bob.core.wechsleServer(dort());
    // Annas Verbindung steht seit eben: ohne neu zu verbinden fragt sie nach.
    anna.core
      ..leitungsfristenFuerTest(unbekannteAlle: const Duration(milliseconds: 300))
      ..leitungBeobachten = true;
    for (final m in wartet) {
      expect(await bekommt(bob, m), isTrue, reason: m.text);
      expect(await zugestellt(anna, m), isTrue);
    }
    expect(bob.eingang.map((m) => m.text).where((t) => t.startsWith('wartet')).toList(),
        [for (var i = 0; i < 5; i++) 'wartet $i']);
    expect(anna.core.relayKenntNicht(id), isFalse);

    // Zurueck, einer nach dem anderen.
    await anna.core.wechsleServer(null);
    expect(anna.core.eigenerServer, isNull);
    expect(anna.core.connectionState, ConnectionState.online);
    await bob.core.wechsleServer(null);
    final wieder = await bob.core.sendMessage(anna.core.myId, 'wieder da');
    expect(await bekommt(anna, wieder), isTrue);
    final antwort = await anna.core.sendMessage(id, 'schön');
    expect(await bekommt(bob, antwort), isTrue);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('EIN WARTENDER VERBRAUCHT KEINE SCHLUESSEL, auch nicht nach vielen Verbindungen',
      () async {
    final anna = await nutzer('anna');
    final bob = await nutzer('bob');
    await befreunde(anna, bob);
    final id = bob.core.myId;
    // Wie viele Umschlaege die Sitzung mit Bob schon gesehen hat, steht in
    // ihrem Datensatz: aendert er sich nicht, wurde nichts verschluesselt.
    String sitzung() => base64.encode(anna.core.datenbankFuerTest.raw
        .select('SELECT record FROM sessions WHERE address LIKE ?', ['$id%'])
        .first['record'] as Uint8List);

    await anna.core.wechsleServer(dort());
    final vorher = sitzung();
    for (var i = 0; i < 3; i++) {
      await anna.core.sendMessage(id, 'wartet $i');
    }
    expect(await Nutzer.warteBis(() => anna.core.relayKenntNicht(id)), isTrue);
    for (var i = 0; i < 4; i++) {
      await anna.core.disconnect();
      await anna.core.connect();
      // Der Nachversand faengt erst nach dem Verbinden an.
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await anna.core.nachversandRuhtFuerTest;
      expect(anna.core.relayKenntNicht(id), isTrue);
    }
    expect(sitzung(), vorher);

    // Und auch nach einem Neustart der App wird erst gefragt.
    await anna.neustart();
    await anna.core.connect();
    expect(await Nutzer.warteBis(() => anna.core.relayKenntNicht(id)), isTrue);
    await anna.core.nachversandRuhtFuerTest;
    expect(sitzung(), vorher);
    expect((await anna.core.getMessages(id)).where((m) => m.status == MessageStatus.sending),
        hasLength(3));
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('NACH EINEM NEUSTART GILT ER WEITER', () async {
    final anna = await nutzer('anna');
    await anna.core.wechsleServer(dort());
    await anna.neustart();
    expect(anna.core.eigenerServer!.relay, eigen!.uri);
    await anna.core.connect();
    expect(anna.core.connectionState, ConnectionState.online);
    expect(anna.core.testUmgebung.relay, eigen!.uri);
  });

  test('WAS AM ALTEN SERVER ANKOMMT, IST BEIM ZURUECKSTELLEN DA', () async {
    final anna = await nutzer('anna');
    final bob = await nutzer('bob');
    await befreunde(anna, bob);
    await anna.core.wechsleServer(dort());
    // Bob merkt davon nichts und schreibt weiter dorthin.
    final m = await bob.core.sendMessage(anna.core.myId, 'bist du da?');
    expect(
        await Nutzer.warteBis(() => bob.statusEreignisse
            .any((s) => s.messageId == m.id && s.status == MessageStatus.sent)),
        isTrue);
    await Future<void>.delayed(const Duration(seconds: 1));
    expect(anna.eingang.any((x) => x.id == m.id), isFalse);

    await anna.core.wechsleServer(null);
    expect(await bekommt(anna, m), isTrue);
    expect(await zugestellt(bob, m), isTrue);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('KEIN FALSCHES "NICHT ANGEKOMMEN" fuer das, was am alten liegt', () async {
    final anna = await nutzer('anna');
    final bob = await nutzer('bob');
    await befreunde(anna, bob);
    await bob.core.disconnect();
    final m = await anna.core.sendMessage(bob.core.myId, 'fuer spaeter');
    expect(
        await bis(() async =>
            (await nachricht(anna, bob.core.myId, m.id)).beimRelaySeit != null),
        isTrue);

    await anna.core.wechsleServer(dort());
    final danach = await nachricht(anna, bob.core.myId, m.id);
    expect(danach.status, MessageStatus.sent);
    expect(danach.nichtAngekommen(DateTime.now().add(const Duration(days: 60))), isFalse);
  });

  test('GRUPPE: wer noch nicht da ist, bekommt sie spaeter', () async {
    final anna = await nutzer('anna');
    final bob = await nutzer('bob');
    final carl = await nutzer('carl');
    await befreunde(anna, bob);
    await befreunde(anna, carl);
    await befreunde(bob, carl);
    final g = await anna.core.legeGruppeAn('Runde', [bob.core.myId, carl.core.myId]);
    for (final u in [bob, carl]) {
      expect(await bis(() async => (await u.core.getGruppen()).any((x) => x.id == g.id && x.aktiv)),
          isTrue);
    }

    // Noch ist niemand dort: dann wartet sie, statt "gesendet" zu behaupten.
    await anna.core.wechsleServer(dort());
    final erste = await anna.core.sendMessage(g.id, 'jemand hier?');
    expect(
        await Nutzer.warteBis(() =>
            anna.core.relayKenntNicht(bob.core.myId) &&
            anna.core.relayKenntNicht(carl.core.myId)),
        isTrue);
    await anna.core.nachversandRuhtFuerTest;
    expect((await nachricht(anna, g.id, erste.id)).status, MessageStatus.sending);

    await bob.core.wechsleServer(dort());
    await anna.core.disconnect();
    await anna.core.connect();
    expect(await bekommt(bob, erste), isTrue);
    final zweite = await anna.core.sendMessage(g.id, 'ohne Carl');
    expect(await bekommt(bob, zweite), isTrue);
    expect(carl.eingang.any((m) => m.id == erste.id || m.id == zweite.id), isFalse);

    await carl.core.wechsleServer(dort());
    await anna.core.disconnect();
    await anna.core.connect();
    expect(await bekommt(carl, erste), isTrue);
    expect(await bekommt(carl, zweite), isTrue);
    await Future<void>.delayed(const Duration(seconds: 1));
    expect(bob.eingang.where((m) => m.id == zweite.id), hasLength(1));
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('EINE NEUE ANFRAGE an jemanden, der noch nicht dort ist, wartet', () async {
    final anna = await nutzer('anna');
    final bob = await nutzer('bob');
    await anna.core.wechsleServer(dort());
    await anna.core.addContact(bob.core.myId);
    expect(await Nutzer.warteBis(() => anna.core.relayKenntNicht(bob.core.myId)), isTrue);
    await bob.core.wechsleServer(dort());
    await anna.core.disconnect();
    await anna.core.connect();
    expect(await bis(() async => await stand(bob, anna) == ContactState.incomingPending),
        isTrue);
    expect(await Nutzer.warteBis(() => !anna.core.relayKenntNicht(bob.core.myId)), isTrue);
  });

  test('GEPLANT: geht zu ihrer Zeit ueber den neuen Server', () async {
    final anna = await nutzer('anna');
    final bob = await nutzer('bob');
    await befreunde(anna, bob);
    final m = await anna.core.sendMessage(bob.core.myId, 'spaeter',
        um: DateTime.now().add(const Duration(seconds: 6)));
    await anna.core.wechsleServer(dort());
    await bob.core.wechsleServer(dort());
    expect(bob.eingang.any((x) => x.id == m.id), isFalse);
    expect(await bekommt(bob, m), isTrue);
  });

  test('ZWEI EIGENE GERAETE: jedes fuer sich, das zweite steht schon in der Liste',
      () async {
    final handy = await nutzer('handy');
    final bob = await nutzer('bob');
    await befreunde(handy, bob);
    final ort = Directory('${tmp.path}/pc')..createSync();
    final pc = Nutzer('pc', '${ort.path}/bitdm.db', standard!.uri);
    addTearDown(pc.aufraeumen);
    await pc.starten();
    pc.core.quittungsVerzug = () => Duration.zero;
    await pc.core.restoreIdentity(await handy.core.getRecoveryPhrase());
    await koppele(handy, pc);
    expect(await bis(() async => await stand(pc, bob) == ContactState.active), isTrue);

    await handy.core.wechsleServer(dort());
    expect(handy.core.connectionState, ConnectionState.online);
    expect(handy.core.geraeteStand, ListenStand.mitglied);
    expect(handy.core.eigeneGeraete, hasLength(2));

    await pc.core.wechsleServer(dort());
    expect(pc.core.connectionState, ConnectionState.online);
    expect(pc.core.geraeteStand, ListenStand.mitglied, reason: 'ohne neuen Code');
    await bob.core.wechsleServer(dort());

    final m = await bob.core.sendMessage(handy.core.myId, 'an beide');
    expect(await bekommt(handy, m), isTrue);
    expect(await bekommt(pc, m), isTrue);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('MEHRERE GERAETEAENDERUNGEN AM EIGENEN SERVER: zurueck gehen sie mit', () async {
    // Der mitgelieferte steht dann mehr als eine Fassung zurueck
    // (docs/GERAETEABMELDUNG.md §13.1).
    final handy = await nutzer('handy');
    final woerter = await handy.core.getRecoveryPhrase();
    Future<Nutzer> weiteres(String name, Uri wo) async {
      final ort = Directory('${tmp.path}/${name}_${n++}')..createSync();
      final u = Nutzer(name, '${ort.path}/bitdm.db', wo);
      addTearDown(u.aufraeumen);
      await u.starten();
      await u.core.restoreIdentity(woerter);
      await koppele(handy, u);
      return u;
    }

    final pc = await weiteres('pc', standard!.uri);
    await handy.core.wechsleServer(dort());
    expect(handy.core.geraeteStand, ListenStand.mitglied);
    final tablet = await weiteres('tablet', eigen!.uri);
    await handy.core.meldeGeraetAb(tablet.core.geraetId);
    expect(handy.core.eigeneGeraete, hasLength(2));

    await handy.core.wechsleServer(null);
    expect(handy.core.connectionState, ConnectionState.online);
    expect(handy.core.geraeteStand, ListenStand.mitglied);
    final id = handy.core.myId;
    int epoche(GanzerServer s) => s
        .frage('SELECT epoche FROM geraetelisten WHERE user_id = ?', [id])
        .single['epoche'] as int;
    expect(epoche(standard!), epoche(eigen!));

    // Der PC war nie weg und kennt nur die alte Liste.
    await pc.core.disconnect();
    await pc.core.connect();
    expect(pc.core.geraeteStand, ListenStand.mitglied);
    expect(pc.core.eigeneGeraete, hasLength(2));
  }, timeout: const Timeout(Duration(minutes: 3)));

  group('DATEIEN', () {
    Future<File> datei(String name) async =>
        File('${tmp.path}/$name')..writeAsBytesSync(List.generate(3000, (i) => i % 251));

    test('NICHT GELADEN: heisst nicht "weg", und nach dem Zurueckstellen geht es',
        () async {
      final anna = await nutzer('anna');
      final bob = await nutzer('bob');
      await befreunde(anna, bob);
      final m = await bob.core.sendeAnhang(anna.core.myId, await datei('foto.bin'));
      expect(await bekommt(anna, m), isTrue);
      expect(anna.core.nochNichtGeladen, 1);

      await anna.core.wechsleServer(dort());
      expect(anna.core.nochNichtGeladen, 0, reason: 'dieser liegt nicht hier');
      await expectLater(anna.core.holeAnhang(bob.core.myId, m.id),
          throwsA(isA<AnhangAmAnderenServer>()));
      expect((await anna.core.getAnhaenge(bob.core.myId))[m.id]!.zustand,
          AnhangZustand.angekuendigt);

      await anna.core.wechsleServer(null);
      final da = await anna.core.holeAnhang(bob.core.myId, m.id);
      expect(da.zustand, AnhangZustand.da);
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('NOCH NICHT HINAUS: wird als nicht gesendet gezeigt und geht neu', () async {
      final anna = await nutzer('anna');
      final bob = await nutzer('bob');
      await befreunde(anna, bob);
      // Bob ist schon umgezogen, und bitdm.net hat ihn vergessen.
      await bob.core.wechsleServer(dort());
      _vergiss(standard!, bob.core.myId);
      final m = await anna.core.sendeAnhang(bob.core.myId, await datei('brief.bin'));
      expect(await Nutzer.warteBis(() => anna.core.relayKenntNicht(bob.core.myId)), isTrue);
      await anna.core.nachversandRuhtFuerTest;
      expect((await nachricht(anna, bob.core.myId, m.id)).status, MessageStatus.sending);

      await anna.core.wechsleServer(dort());
      expect((await nachricht(anna, bob.core.myId, m.id)).status, MessageStatus.failed);
      final neu = await anna.core.sendeAnhang(bob.core.myId, await datei('brief.bin'));
      expect(await bekommt(bob, neu), isTrue);
      expect(bob.eingang.any((x) => x.id == m.id), isFalse);
      expect((await bob.core.holeAnhang(anna.core.myId, neu.id)).zustand, AnhangZustand.da);
    }, timeout: const Timeout(Duration(minutes: 2)));
  });

  test('PUSH: der alte Server weckt dieses Geraet nicht mehr', () async {
    final anna = await nutzer('anna');
    await anna.core.setPushEndpoint('https://push.bitdm.net/upABC');
    String? adresse() => standard!.frage(
        'SELECT push_endpoint AS e FROM identities WHERE user_id = ?',
        [anna.core.myId]).first['e'] as String?;
    expect(await Nutzer.warteBis(() => adresse() != null), isTrue);
    await anna.core.wechsleServer(dort());
    expect(await Nutzer.warteBis(() => adresse() == null), isTrue);
  });

  test('SCHON VOR DER ERSTEN VERBINDUNG: der mitgelieferte erfaehrt nichts', () async {
    final anna = await nutzer('anna', verbinden: false);
    await anna.core.wechsleServer(dort(), verbinden: false);
    expect(anna.core.connectionState, ConnectionState.disconnected);
    await anna.core.connect();
    expect(eigen!.kennt(anna.core.myId), isTrue);
    expect(standard!.kennt(anna.core.myId), isFalse);
  });

  test('ANTWORTET DER NEUE NICHT, bleibt er gewaehlt, und zurueck geht immer', () async {
    final anna = await nutzer('anna');
    await anna.core.wechsleServer(EigenerServer(Uri.parse('http://127.0.0.1:1')));
    expect(anna.core.connectionState, ConnectionState.error);
    await anna.core.wechsleServer(null);
    expect(anna.core.connectionState, ConnectionState.online);
  });

  test('DERSELBE NOCH EINMAL trennt nichts, der mitgelieferte ist kein eigener', () async {
    final anna = await nutzer('anna');
    await anna.core.wechsleServer(EigenerServer(standard!.uri));
    expect(anna.core.eigenerServer, isNull);
    expect(anna.core.connectionState, ConnectionState.online);
  });

  test('.onion OHNE TOR: es geht nichts hinaus', () async {
    final anna = await nutzer('anna');
    await anna.core.wechsleServer(EigenerServer(Uri.parse('http://${'a' * 56}.onion')));
    expect(anna.core.connectionState, ConnectionState.error);
    await expectLater(anna.core.testUmgebung.lagerClient().hole('a' * 52, erwarteteGroesse: 1),
        throwsA(predicate((e) => '$e'.contains(onionOhneTorGrund))));
  });

  // ══════════════════════════════════════════════════════════ Spurlos

  /// Steht [wort] irgendwo in einer Datei unter [ort]? Die Sperrdatei gegen ein zweites BitDM
  /// ist leer, und unter Windows liest sie niemand, solange BitDM sie haelt.
  List<String> spuren(Directory ort, String wort) => [
        for (final f in ort.listSync(recursive: true).whereType<File>())
          if (!f.path.endsWith('.sperre') &&
              latin1.decode(f.readAsBytesSync()).contains(wort)) f.path,
      ];

  test('DER SERVER STEHT NIRGENDS LESBAR und nicht in der Sicherung', () async {
    final anna = await nutzer('anna');
    await anna.core.wechsleServer(dort());
    final sicherung = await anna.core.erstelleSicherung();
    final ort = Directory(File(anna.pfad).parent.path);
    expect(spuren(ort, '${eigen!.uri.port}'), isEmpty);

    // Wer sie einspielt, wechselt damit nicht den Server.
    final neu = await nutzer('neu', verbinden: false);
    await neu.schliesse();
    final frisch = Nutzer('frisch', '${tmp.path}/frisch.db', standard!.uri);
    addTearDown(frisch.aufraeumen);
    await frisch.starten();
    await frisch.core.restoreIdentity(await anna.core.getRecoveryPhrase());
    await frisch.core.spieleSicherungEin(sicherung);
    expect(frisch.core.eigenerServer, isNull);
    await neu.starten();
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('NACH DEM PANIK-WORT IST ES WIEDER bitdm.net, und nichts erinnert daran', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    HttpOverrides.global = null;
    final ort = Directory('${tmp.path}/panik')..createSync();
    final tresor = VaultSecretStore(
        datei: vaultDateiIn(ort.path),
        basis: InMemorySecretStore(),
        jetzt: () => DateTime.now().millisecondsSinceEpoch);
    final kern = RealMessengerCore(
        secretStore: tresor, databasePath: '${ort.path}/bitdm.db', relayUri: standard!.uri);
    final st = AppState(kern, tresor: tresor);
    addTearDown(st.dispose);
    await st.boot();
    // Schon im Einstieg gewaehlt.
    await st.stelleServerUm(dort());
    expect(st.eigenerServer!.relay, eigen!.uri);
    await st.identitaetAnlegen();
    expect(await Nutzer.warteBis(() => st.verbindung == ConnectionState.online), isTrue);
    final alt = kern.myId;
    expect(eigen!.kennt(alt), isTrue);
    expect(standard!.kennt(alt), isFalse);

    await st.fuegePasswortHinzu('Kupfer-Regen-Turm-Zaun-9042');
    expect(await st.bestaetigeMitPasswort('Kupfer-Regen-Turm-Zaun-9042'), isTrue);
    await st.setzePanikPasswort('rote Katze im Schnee');
    await st.sperreWieder();
    expect(st.eigenerServer, isNull, reason: 'gesperrt weiss es niemand');

    await st.entsperreMitPasswort('rote Katze im Schnee');
    expect(await Nutzer.warteBis(() => !st.hatIdentitaet), isTrue);
    expect(st.eigenerServer, isNull);
    expect(st.serverBeimStart, isNull);
    expect(kern.relayUri, standard!.uri);
    expect(kern.lagerUri, standard!.uri);
    expect(File(kern.databasePath).existsSync(), isFalse);
    expect(spuren(ort, '${eigen!.uri.port}'), isEmpty);

    // Und die naechste Identitaet meldet sich beim mitgelieferten an.
    await st.identitaetAnlegen();
    expect(await Nutzer.warteBis(() => st.verbindung == ConnectionState.online), isTrue);
    expect(standard!.kennt(kern.myId), isTrue);
    expect(eigen!.kennt(kern.myId), isFalse);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('"ALLES LOESCHEN", waehrend im Einstieg schon einer gewaehlt war', () async {
    final kern = RealMessengerCore(
        secretStore: InMemorySecretStore(),
        databasePath: '${tmp.path}/x.db',
        relayUri: standard!.uri);
    final st = AppState(kern);
    addTearDown(st.dispose);
    await st.boot();
    await st.stelleServerUm(dort());
    await st.allesLoeschen();
    expect(st.eigenerServer, isNull);
  });

  test('LAESST SICH DIE WAHL NICHT SPEICHERN, gilt weiter der alte', () async {
    final anna = await nutzer('anna');
    anna.core.datenbankFuerTest.raw.execute(
        "CREATE TRIGGER nein BEFORE INSERT ON meta WHEN NEW.key = 'server_eigen' "
        "BEGIN SELECT RAISE(ABORT, 'voll'); END");
    await expectLater(anna.core.wechsleServer(dort()), throwsA(anything));
    expect(anna.core.eigenerServer, isNull);
    expect(anna.core.connectionState, ConnectionState.online);
    expect(eigen!.kennt(anna.core.myId), isFalse);
  });
}

/// Der Server vergisst [id], wie nach dreissig Tagen ohne Besuch.
void _vergiss(GanzerServer s, String id) {
  final db = s.oeffne();
  try {
    db.execute('PRAGMA busy_timeout = 5000');
    db.execute('DELETE FROM identities WHERE user_id = ?', [id]);
  } finally {
    db.close();
  }
}
