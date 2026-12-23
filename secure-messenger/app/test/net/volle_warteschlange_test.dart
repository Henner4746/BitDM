// volle_warteschlange_test.dart — der Relay hat keinen Platz mehr.
//
// Seit 22.12.2026 loescht er dann nichts Wartendes, sondern weist die neue
// Nachricht mit "Warteschlange voll" ab. Verloren geht sie nur dann nicht, wenn
// die App sie behaelt und VON SELBST wiederkommt. Und: das volle Geraet ist
// fast immer ein altes Zweitgeraet. Die Unterhaltung mit dem lebenden darf
// daran nicht haengen, und die Kopie fuers eigene Tablet auch nicht.

import 'dart:convert';
import 'dart:io';

import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/crypto/signal_identity.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/net/payload.dart';
import 'package:bitdm/core/net/relay_client.dart';
import 'package:bitdm/core/net/relay_protocol.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/store/chat_repository.dart';
import 'package:bitdm/core/store/signal_store.dart';
import 'package:bitdm/core/store/signal_store_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/absender.dart';
import '../support/relay_attrappe.dart';
import '../support/signal_hilfe.dart';

void main() {
  late Directory ordner;
  late Relaylage lage;
  late RealMessengerCore kern;
  late List<String> woerter;
  late ZaehlRelay relay;

  Future<bool> warteBis(bool Function() fertig,
      {Duration frist = const Duration(seconds: 8)}) async {
    final ende = DateTime.now().add(frist);
    while (!fertig() && DateTime.now().isBefore(ende)) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    return fertig();
  }

  Future<void> ruhe([int ms = 250]) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('bitdm-voll');
    lage = Relaylage();
    kern = RealMessengerCore(
      secretStore: SpeicherImKopf(),
      databasePath: '${ordner.path}${Platform.pathSeparator}t.db',
      relayUri: Uri.parse('http://127.0.0.1:1'),
      relayFactory: (uri, id) {
        final r = ZaehlRelay(id, lage);
        lage.gebaut.add(r);
        return relay = r;
      },
    );
    kern.quittungsVerzug = () => Duration.zero;
    kern.platzPause = const Duration(milliseconds: 600);
    await kern.initialize();
    woerter = await kern.createIdentity();
  });

  tearDown(() async {
    await kern.dispose();
    try {
      await ordner.delete(recursive: true);
    } catch (_) {}
  });

  void kontakt(String adresse) => kern.ablageFuerTest.speichereKontakt(Contact(
      id: adresse,
      addedAt: DateTime.now().toUtc(),
      state: ContactState.active));

  MessageStatus status(String chat, String id) =>
      kern.ablageFuerTest.nachricht(chat, kern.myId, id)!.status;

  int zahl(String an, int geraet) => lage.gesendet
      .where((g) => g.an == an && g.geraet == geraet)
      .length;
  int versuche(String an, int geraet) => lage.versucht
      .where((g) => g.an == an && g.geraet == geraet)
      .length;

  /// Ein eigenes Zweitgeraet 2, wie der Relay es ausliefert.
  Future<Map<String, Object?>> eigenesZweitgeraet() async {
    await signalBereit();
    final keys = await KeyDerivation.fromMnemonic(woerter);
    final id = SignalIdentityBridge.fromDerived(keys,
        registrationId: SignalIdentityBridge.newRegistrationId());
    final karte = await legePrekeysAb(BitdmSignalStore(identity: id),
        spkId: 4711, kyberId: 4711, preKeyId: 9000);
    return {
      'user_id': id.address,
      'identity_key': base64.encode(id.rawPublicKey),
      ...karte,
      'geraete': [
        {'device_id': 2, ...karte}
      ],
    };
  }

  /// Verbindet mit [andere] als Gegenstellen; [mitTablet]: ich habe selbst ein
  /// zweites Geraet.
  Future<void> verbinde(List<Fremder> andere, {bool mitTablet = false}) async {
    final tablet = mitTablet ? await eigenesZweitgeraet() : null;
    if (mitTablet) lage.listeJe[kern.myId] = [1, 2];
    lage.buendel = (wen) {
      if (wen == kern.myId) return tablet ?? const {};
      for (final f in andere) {
        if (f.adresse == wen) return f.karte();
      }
      return const {};
    };
    await kern.connect();
    await ruhe();
    for (final f in andere) {
      kontakt(f.adresse);
    }
  }

  test('EIN GERAET, VOLL: die Nachricht bleibt auf der Uhr und geht von selbst '
      'hinaus, sobald Platz ist', () async {
    final bob = await Fremder.mitGeraeten([1]);
    await verbinde([bob]);
    // Lang genug, dass auch eine ueberlastete Maschine nicht dazwischenfunkt.
    kern.platzPause = const Duration(seconds: 3);
    lage.platzVoll.add('${bob.adresse}:1');

    final m = await kern.sendMessage(bob.adresse, 'eins');
    expect(await warteBis(() => versuche(bob.adresse, 1) == 1), isTrue);
    expect(status(bob.adresse, m.id), MessageStatus.sending);

    // WAEHREND DER PAUSE wird nicht weiter dagegen verschluesselt: jeder
    // Versuch kostet einen Kettenschluessel.
    final n = await kern.sendMessage(bob.adresse, 'zwei');
    await ruhe(100);
    expect(versuche(bob.adresse, 1), 1);
    expect(status(bob.adresse, n.id), MessageStatus.sending);

    // KEIN Neuverbinden: der Wecker schickt nach.
    lage.platzVoll.clear();
    expect(
        await warteBis(() =>
            status(bob.adresse, m.id) == MessageStatus.sent &&
            status(bob.adresse, n.id) == MessageStatus.sent),
        isTrue,
        reason: 'sie lag, bis die App neu verband');
    expect(zahl(bob.adresse, 1), 2);
  });

  test('DIE PAUSE WIRD LAENGER, solange kein Platz ist', () async {
    final bob = await Fremder.mitGeraeten([1]);
    await verbinde([bob]);
    kern.platzPause = const Duration(milliseconds: 200);
    lage.platzVoll.add('${bob.adresse}:1');
    await kern.sendMessage(bob.adresse, 'eins');
    // 200, 400, 800 ms: nach zwei Sekunden vier Versuche, nicht zehn.
    await ruhe(2000);
    expect(versuche(bob.adresse, 1), inInclusiveRange(3, 5));
  });

  test('DAS ALTE TABLET DES ANDEREN IST VOLL: gesendet ist gesendet, und das '
      'Tablet bekommt sie einzeln nach', () async {
    final bob = await Fremder.mitGeraeten([1, 3]);
    await verbinde([bob], mitTablet: true);
    lage.platzVoll.add('${bob.adresse}:3');

    final m = await kern.sendMessage(bob.adresse, 'an beide');
    expect(await warteBis(() => status(bob.adresse, m.id) == MessageStatus.sent),
        isTrue,
        reason: 'Bob hat sie auf seinem Handy — die Uhr waere falsch');
    await warteBis(() =>
        zahl(kern.myId, 2) == 1 &&
        kern.ablageFuerTest.nachzuegler().isNotEmpty);
    expect(zahl(bob.adresse, 1), 1);
    expect(zahl(kern.myId, 2), 1,
        reason: 'die Kopie fuers eigene Tablet darf nicht an Bobs Tablet '
            'haengen');
    expect(kern.ablageFuerTest.nachzuegler().single.geraete, {3});

    lage.platzVoll.clear();
    expect(await warteBis(() => zahl(bob.adresse, 3) == 1), isTrue,
        reason: 'das Tablet bekam sie nie');
    expect(await warteBis(() => kern.ablageFuerTest.nachzuegler().isEmpty),
        isTrue);
    expect(zahl(bob.adresse, 1), 1, reason: 'das Handy hatte sie schon');
    expect(zahl(kern.myId, 2), 1);
  });

  test('DIE KOPIE FUERS EIGENE TABLET geht nicht verloren', () async {
    final bob = await Fremder.mitGeraeten([1]);
    await verbinde([bob], mitTablet: true);
    await kern.oeffneNotizen();
    // Abriss genau zwischen Nachricht und Kopie: bei Bob ist sie, bei mir nicht.
    lage.sendeFehlerFuerGeraet = {2};
    final m = await kern.sendMessage(bob.adresse, 'fuer beide Geraete');
    expect(await warteBis(() => status(bob.adresse, m.id) == MessageStatus.sent),
        isTrue);
    final notiz = await kern.sendMessage(kern.myId, 'Einkauf');
    await kern.reagiere(bob.adresse, m.id, 'x');
    await warteBis(() => kern.ablageFuerTest.nachzuegler().length == 2);
    await ruhe();
    expect(zahl(kern.myId, 2), 0);
    expect(kern.ablageFuerTest.nachzuegler().map((n) => n.id).toSet(),
        {m.id, notiz.id});

    lage.sendeFehlerFuerGeraet = {};
    await kern.disconnect();
    await kern.connect();
    // Die Nachricht, die Notiz und die Reaktion.
    expect(await warteBis(() => zahl(kern.myId, 2) == 3), isTrue,
        reason: '${zahl(kern.myId, 2)} von 3 kamen nach');
    await ruhe();
    expect(kern.ablageFuerTest.nachzuegler(), isEmpty);
    expect(kern.ablageFuerTest.ausgang(), isEmpty);
    expect(zahl(kern.myId, 2), 3);
  });

  test('BREMST DER RELAY, laeuft der Nachversand nicht weiter dagegen',
      () async {
    final bob = await Fremder.mitGeraeten([1, 3]);
    await verbinde([bob]);
    kern.platzPause = const Duration(milliseconds: 100);
    lage.platzVoll.add('${bob.adresse}:3');
    for (var i = 0; i < 6; i++) {
      await kern.sendMessage(bob.adresse, 'Nummer $i');
    }
    expect(
        await warteBis(() => kern.ablageFuerTest.nachzuegler().length == 6),
        isTrue);
    await kern.disconnect();
    lage.platzVoll.clear();
    lage.bremseFuer[bob.adresse] = 100;
    final vorher = versuche(bob.adresse, 3);
    await kern.connect();
    await warteBis(() => versuche(bob.adresse, 3) > vorher);
    await ruhe(400);
    expect(versuche(bob.adresse, 3) - vorher, 1,
        reason: 'jeder abgewiesene kostet einen Schluessel der Sitzung');

    // Und danach kommen alle, ohne neu zu verbinden.
    lage.bremseFuer.clear();
    expect(
        await warteBis(() => kern.ablageFuerTest.nachzuegler().isEmpty,
            frist: const Duration(seconds: 15)),
        isTrue);
    expect(zahl(bob.adresse, 3), 6);
  });

  test('GELOESCHT, bevor sie nachging: dann geht nichts mehr nach', () async {
    final bob = await Fremder.mitGeraeten([1, 3]);
    await verbinde([bob]);
    lage.platzVoll.add('${bob.adresse}:3');
    final m = await kern.sendMessage(bob.adresse, 'weg damit');
    await warteBis(() => kern.ablageFuerTest.nachzuegler().isNotEmpty);
    await kern.loescheFuerMich(bob.adresse, m.id);
    lage.platzVoll.clear();
    expect(await warteBis(() => kern.ablageFuerTest.nachzuegler().isEmpty),
        isTrue);
    expect(zahl(bob.adresse, 3), 0);
  });

  test('NACH ZWEI WOCHEN ist Schluss', () async {
    final bob = await Fremder.mitGeraeten([1]);
    await verbinde([bob]);
    final m = await kern.sendMessage(bob.adresse, 'alt');
    await warteBis(() => status(bob.adresse, m.id) == MessageStatus.sent);
    Nachzuegler vor(int tage) => Nachzuegler(
        chat: bob.adresse,
        id: m.id,
        an: bob.adresse,
        geraete: const {9},
        seit: DateTime.now().toUtc().subtract(Duration(days: tage)));
    kern.ablageFuerTest.merkeNachzuegler(vor(13));
    await kern.disconnect();
    await kern.connect();
    await ruhe();
    expect(kern.ablageFuerTest.nachzuegler(), hasLength(1));
    kern.ablageFuerTest.merkeNachzuegler(vor(15));
    await kern.disconnect();
    await kern.connect();
    expect(await warteBis(() => kern.ablageFuerTest.nachzuegler().isEmpty),
        isTrue);
  });

  test('EINE QUITTUNG WARTET NICHT AUF EIN VOLLES GERAET', () async {
    // Sonst sammelte ein Tablet in der Schublade hier jede Quittung, und jede
    // davon ginge bei jedem Nachversand noch einmal ans Handy.
    final bob = await Fremder.mitGeraeten([1, 3]);
    await verbinde([bob]);
    lage.platzVoll.add('${bob.adresse}:3');
    final m = await kern.sendMessage(bob.adresse, 'hallo');
    await warteBis(() => status(bob.adresse, m.id) == MessageStatus.sent);
    kern.ablageFuerTest.legeInAusgang(
        bob.adresse,
        Payload.control(
                PayloadKind.deliveryReceipt, 'q-1', DateTime.now().toUtc(),
                refs: ['x'])
            .toBytes());
    // Eine Reaktion dagegen bleibt liegen, bis auch das Tablet sie hat.
    await kern.reagiere(bob.adresse, m.id, 'x');
    await ruhe();
    await kern.disconnect();
    await kern.connect();
    // Erst geht die Quittung weg, dann bleibt es bei der Reaktion.
    await warteBis(() => kern.ablageFuerTest.ausgang().length == 1);
    await ruhe(400);
    expect(kern.ablageFuerTest.ausgang(), hasLength(1));
    final vorher = zahl(bob.adresse, 1);
    lage.platzVoll.clear();
    expect(await warteBis(() => kern.ablageFuerTest.ausgang().isEmpty), isTrue);
    expect(zahl(bob.adresse, 1), vorher, reason: 'das Handy hatte sie schon');
  });

  test('MELDET SICH DAS GERAET, wird die Pause nicht abgewartet', () async {
    final a = await Absender.neu();
    lage.buendel = (wen) => wen == a.adresse ? a.karte() : const {};
    await kern.connect();
    await ruhe();
    kontakt(a.adresse);
    kern.platzPause = const Duration(minutes: 10);
    lage.platzVoll.add('${a.adresse}:1');
    final m = await kern.sendMessage(a.adresse, 'wartet');
    await ruhe();
    expect(status(a.adresse, m.id), MessageStatus.sending);
    lage.platzVoll.clear();

    final store = SignalStoreRepository(kern.datenbankFuerTest)
        .openStore(await KeyDerivation.fromMnemonic(woerter));
    final RelayBundleResponse b = await buendelAusSpeicher(store);
    relay.herein(RelayMessage(
        from: a.adresse,
        ciphertext: await a.an(kern.myId, b,
            Payload.text('von-a', 'wieder da', DateTime.now().toUtc())),
        at: DateTime.now().toUtc()));
    expect(
        await warteBis(() => status(a.adresse, m.id) == MessageStatus.sent,
            frist: const Duration(seconds: 12)),
        isTrue,
        reason: 'sie haette noch zehn Minuten gelegen');
  });

  test('GRUPPE: ein volles Tablet eines Mitglieds haelt die anderen nicht auf',
      () async {
    const gid = 'g-DDDDDDDDDDDDDDDDDDDDDD';
    final bob = await Fremder.mitGeraeten([1, 3]);
    final carla = await Fremder.mitGeraeten([1]);
    await verbinde([bob, carla], mitTablet: true);
    kern.ablageFuerTest.speichereGruppe(Gruppe(
        id: gid,
        name: 'G',
        admin: kern.myId,
        mitglieder: [kern.myId, bob.adresse, carla.adresse]));
    lage.platzVoll.addAll(['${bob.adresse}:3', '${kern.myId}:2']);
    final m = await kern.sendMessage(gid, 'an alle');
    expect(await warteBis(() => status(gid, m.id) == MessageStatus.sent), isTrue);
    expect(zahl(bob.adresse, 1), 1);
    expect(zahl(carla.adresse, 1), 1);
    expect(kern.ablageFuerTest.nachzuegler().map((n) => n.an).toSet(),
        {bob.adresse, kern.myId});
    lage.platzVoll.clear();
    expect(
        await warteBis(
            () => zahl(bob.adresse, 3) == 1 && zahl(kern.myId, 2) == 1),
        isTrue);
    expect(zahl(bob.adresse, 1), 1);
    expect(zahl(carla.adresse, 1), 1);
  });
}
