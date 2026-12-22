// n_bedienung_einmal_gruppe_test.dart — die Einmal-Ansicht in einer Gruppe,
// Ende zu Ende: drei echte Kerne, echter Relay, echtes Lager.
//
// Im Einzelchat ist sie laengst geprueft (anhang_end_to_end_test.dart). In der
// Gruppe haengt mehr daran: jedes Mitglied hat seine EIGENE Ansicht. Sieht Bob
// das Foto an, darf es Carl nicht fehlen — und Bob es kein zweites Mal holen.

import 'dart:io';

import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/lager_process.dart';
import '../support/relay_process.dart';

void main() {
  Relay? relay;
  Lager? lager;
  late Directory tmp;

  setUpAll(() async {
    lager = await Lager.starten();
    relay = await Relay.starten(blobGeheimnis: Lager.geheimnis);
  });
  tearDownAll(() async {
    await relay?.beenden();
    await lager?.beenden();
  });

  setUp(() => tmp = Directory.systemTemp.createTempSync('bitdm_einmalgruppe'));
  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  test('Relay UND Lager laufen — sonst sagt hier nichts etwas aus', () {
    expect(relay, isNotNull);
    expect(lager, isNotNull);
  });

  Future<RealMessengerCore> kern(String name) async {
    final ordner = Directory('${tmp.path}/$name')..createSync();
    final k = RealMessengerCore(
      secretStore: InMemorySecretStore(),
      databasePath: '${ordner.path}/$name.db',
      relayUri: relay!.uri,
      lagerUri: lager!.uri,
    );
    addTearDown(k.dispose);
    await k.initialize();
    await k.createIdentity();
    await k.connect();
    return k;
  }

  Future<void> befreunde(RealMessengerCore a, RealMessengerCore b) async {
    final anfrage = b.contactEvents
        .firstWhere((e) => e.type == ContactEventType.incomingRequest);
    await a.addContact(b.myId);
    await anfrage.timeout(const Duration(seconds: 20));
    final zusage = a.contactEvents
        .firstWhere((e) => e.type == ContactEventType.requestAccepted);
    await b.acceptRequest(a.myId);
    await zusage.timeout(const Duration(seconds: 20));
  }

  test('JEDES MITGLIED SIEHT SIE EINMAL, UND KEINES NIMMT SIE DEM ANDEREN WEG', () async {
    final anna = await kern('anna');
    final bob = await kern('bob');
    final carl = await kern('carl');
    await befreunde(anna, bob);
    await befreunde(anna, carl);
    final gid = (await anna.legeGruppeAn('See', [bob.myId, carl.myId])).id;
    for (final k in [bob, carl]) {
      final ende = DateTime.now().add(const Duration(seconds: 20));
      while (!(await k.getGruppen()).any((g) => g.id == gid) &&
          DateTime.now().isBefore(ende)) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }

    final foto = File('${tmp.path}/foto.jpg')
      ..writeAsBytesSync(List.generate(40000, (i) => i * 31 % 256));
    final beiBob = bob.incomingMessages.firstWhere((m) => m.kind == MessageKind.anhang);
    final beiCarl = carl.incomingMessages.firstWhere((m) => m.kind == MessageKind.anhang);
    final m = await anna.sendeAnhang(gid, foto, einmal: true);
    final eigen = (await anna.getAnhaenge(gid))[m.id]!;
    expect(eigen.einmal, isTrue);
    expect(eigen.pfad, isNull, reason: 'die Einmal-Ansicht liegt beim Absender');

    for (final (k, kommt) in [(bob, beiBob), (carl, beiCarl)]) {
      final da = await kommt.timeout(const Duration(seconds: 20));
      expect(da.id, m.id);
      expect(da.chatId, gid);
      expect((await k.getAnhaenge(gid))[m.id]!.einmal, isTrue,
          reason: 'das Kennzeichen kam nicht an');
    }

    // Bob zuerst, ganz bis zum Ende. Danach muss sie Carl noch holen koennen.
    for (final k in [bob, carl]) {
      final geholt = await k.holeAnhang(gid, m.id);
      expect(geholt.zustand, AnhangZustand.da);
      expect(await k.anhangInhalt(gid, m.id), foto.readAsBytesSync());
      final datei = File(geholt.pfad!);
      expect(datei.existsSync(), isTrue);

      await k.verbraucheEinmal(gid, m.id);
      final danach = (await k.getAnhaenge(gid))[m.id]!;
      expect(danach.zustand, AnhangZustand.verbraucht);
      expect(danach.pfad, isNull);
      expect(datei.existsSync(), isFalse, reason: 'die Datei liegt nach dem Ansehen noch da');
      await expectLater(k.holeAnhang(gid, m.id), throwsStateError,
          reason: 'sie liess sich ein zweites Mal holen');
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}
