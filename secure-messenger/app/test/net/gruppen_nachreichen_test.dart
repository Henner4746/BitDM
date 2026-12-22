// gruppen_nachreichen_test.dart — nachreichen, waehrend die Nachricht noch auf
// ein anderes Mitglied wartet (Gegenpruefung des Pakets "gruppen", 22.12.2026).
//
// Bob kann sie nicht oeffnen und fordert nach. Bei Carla ist kein Platz, also
// steht sie bei mir noch auf der Uhr. "Was wartet, holt der Nachversand" stimmt
// dann nicht: Bobs unlesbare hat der Relay schon angenommen, und der
// Nachversand ueberspringt ihn.

import 'dart:io';
import 'dart:typed_data';

import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/net/envelope.dart';
import 'package:bitdm/core/net/payload.dart';
import 'package:bitdm/core/net/relay_client.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/store/signal_store_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/absender.dart';
import '../support/relay_attrappe.dart';
import '../support/signal_hilfe.dart';

void main() {
  test('SIE WARTET NOCH AUF EIN ANDERES MITGLIED: wer nachfordert, bekommt sie '
      'trotzdem', () async {
    final ordner = await Directory.systemTemp.createTemp('bitdm-nachreichen');
    final lage = Relaylage();
    late ZaehlRelay relay;
    final kern = RealMessengerCore(
      secretStore: SpeicherImKopf(),
      databasePath: '${ordner.path}${Platform.pathSeparator}t.db',
      relayUri: Uri.parse('http://127.0.0.1:1'),
      relayFactory: (uri, id) => relay = ZaehlRelay(id, lage),
    );
    addTearDown(() async {
      await kern.dispose();
      try {
        await ordner.delete(recursive: true);
      } catch (_) {}
    });
    kern.quittungsVerzug = () => Duration.zero;
    kern.gruppenTakt = Duration.zero;
    await kern.initialize();
    final woerter = await kern.createIdentity();

    Future<bool> warteBis(bool Function() fertig) async {
      final ende = DateTime.now().add(const Duration(seconds: 8));
      while (!fertig() && DateTime.now().isBefore(ende)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      return fertig();
    }

    final bob = await Absender.neu();
    final carla = await Fremder.mitGeraeten([1]);
    lage.buendel = (wen) => wen == bob.adresse
        ? bob.karte()
        : wen == carla.adresse
            ? carla.karte()
            : const {};
    await kern.connect();
    for (final a in [bob.adresse, carla.adresse]) {
      kern.ablageFuerTest.speichereKontakt(Contact(
          id: a, addedAt: DateTime.now().toUtc(), state: ContactState.active));
    }
    lage.platzVoll.add('${carla.adresse}:1');

    List<Uint8List> anBob() => [
          for (final g in lage.gesendet)
            if (g.an == bob.adresse) g.umschlag,
        ];

    final g = await kern.legeGruppeAn('Runde', [bob.adresse, carla.adresse]);
    final m = await kern.sendMessage(g.id, 'eins');
    // Der Stand der Gruppe und die Nachricht.
    expect(await warteBis(() => anBob().length == 2), isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(kern.ablageFuerTest.nachricht(g.id, kern.myId, m.id)!.status,
        MessageStatus.sending,
        reason: 'sonst prueft dieser Test nicht, was er soll');
    final vorher = anBob().length;

    // Bob hat keine Sitzung (mehr) und fordert nach; damit entsteht eine neue.
    final speicher = SignalStoreRepository(kern.datenbankFuerTest)
        .openStore(await KeyDerivation.fromMnemonic(woerter));
    relay.herein(RelayMessage(
        from: bob.adresse,
        ciphertext: await bob.an(
            kern.myId,
            await buendelAusSpeicher(speicher),
            Payload(
                kind: PayloadKind.deliveryReceipt,
                messageId: 'nachforderung-1',
                sentAt: DateTime.now().toUtc(),
                gruppe: g.id)),
        at: DateTime.now().toUtc(),
        q: 1));
    expect(await warteBis(() => relay.bestaetigt.contains(1)), isTrue);
    await warteBis(() => anBob().length >= vorher + 2);

    final texte = <String>[];
    for (final u in anBob().skip(vorher)) {
      final klar = await Envelope.fromBytes(u)
          .decrypt(chiffreVon(bob.store), adr(kern.myId));
      final p = Payload.fromBytes(klar);
      if (p.kind == PayloadKind.gruppe) texte.add(p.innere.text);
    }
    expect(texte, ['eins'],
        reason: 'der Nachversand ueberspringt ihn, und er bekommt sie nie');
  });
}
