// geplant_zu_spaet_test.dart — wann man eine geplante Nachricht noch loeschen
// oder verschieben darf, wenn ihre Zeit schon um ist (Fund B-024, 25.12.2026).
//
// NUR, WAS SICHER NOCH HIER IST. Ohne Netz ist nichts hinausgegangen, dann geht
// beides. Hat der Versand begonnen und ist nichts bestaetigt, weiss niemand, ob
// sie ankam, auch nach einem Neustart nicht.

import 'dart:async';
import 'dart:io';

import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/net/relay_client.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/relay_attrappe.dart';

void main() {
  late Directory ordner;
  late Relaylage lage;
  late SpeicherImKopf geheim;
  late RealMessengerCore kern;
  late Fremder bob, cleo;

  RealMessengerCore neuerKern() => RealMessengerCore(
        secretStore: geheim,
        databasePath: '${ordner.path}${Platform.pathSeparator}t.db',
        relayUri: Uri.parse('http://127.0.0.1:1'),
        relayFactory: (uri, id) {
          final r = RelayAttrappe(id, lage);
          lage.gebaut.add(r);
          return r;
        },
      );

  Future<bool> warteBis(bool Function() fertig,
      {Duration frist = const Duration(seconds: 8)}) async {
    final ende = DateTime.now().add(frist);
    while (!fertig() && DateTime.now().isBefore(ende)) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    return fertig();
  }

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('bitdm-geplant-spaet');
    geheim = SpeicherImKopf();
    bob = await Fremder.mitGeraeten([1]);
    cleo = await Fremder.mitGeraeten([1]);
    lage = Relaylage()
      ..buendel = (wen) => wen == bob.adresse
          ? bob.karte()
          : wen == cleo.adresse
              ? cleo.karte()
              : const {};
    kern = neuerKern();
    await kern.initialize();
    await kern.createIdentity();
    await kern.connect();
    for (final f in [bob, cleo]) {
      kern.ablageFuerTest.speichereKontakt(Contact(
          id: f.adresse, addedAt: DateTime.now().toUtc(), state: ContactState.active));
    }
  });

  tearDown(() async {
    await kern.dispose();
    try {
      await ordner.delete(recursive: true);
    } catch (_) {}
  });

  Future<void> neustart() async {
    await kern.dispose();
    kern = neuerKern();
    await kern.initialize();
  }

  Message? stand(String chat, String id) => kern.ablageFuerTest.nachricht(chat, kern.myId, id);
  Future<String> plane(String chat, String text, {int ms = 300}) async =>
      (await kern.sendMessage(chat, text, um: DateTime.now().add(Duration(milliseconds: ms)))).id;
  Future<void> zeitUm() => Future<void>.delayed(const Duration(milliseconds: 700));
  final inEinerStunde = DateTime.now().add(const Duration(hours: 1));

  test('OHNE NETZ IST SIE SICHER NOCH HIER: loeschen und verschieben gehen, und '
      'Geloeschtes geht spaeter nicht hinaus', () async {
    final erste = await kern.sendMessage(bob.adresse, 'hallo');
    expect(await warteBis(() => stand(bob.adresse, erste.id)!.status == MessageStatus.sent), isTrue);
    await kern.disconnect();
    final weg = await plane(bob.adresse, 'doch nicht');
    final spaeter = await plane(bob.adresse, 'spaeter');
    final jetzt = await plane(bob.adresse, 'gleich');
    await zeitUm();
    expect(await kern.getGeplante(bob.adresse), isEmpty, reason: 'ihre Zeit ist um');

    expect(await kern.loescheGeplante(bob.adresse, weg), isTrue);
    expect(await kern.verschiebeGeplante(bob.adresse, spaeter, inEinerStunde), isTrue);
    expect(await kern.verschiebeGeplante(bob.adresse, jetzt, null), isTrue);
    expect(stand(bob.adresse, weg), isNull);

    final vorher = lage.gesendet.length;
    await kern.connect();
    expect(await warteBis(() => stand(bob.adresse, jetzt)!.status == MessageStatus.sent), isTrue);
    await kern.nachversandRuhtFuerTest;
    expect(lage.gesendet.length, vorher + 1, reason: 'nur "gleich" ging hinaus');
    expect((await kern.getGeplante(bob.adresse)).single.id, spaeter);
  });

  test('VERSUCHT UND NICHT BESTAETIGT: sie kann unterwegs sein, auch nach einem '
      'Neustart ohne Netz', () async {
    lage.sendeFehlerFuerGeraet = {1};
    final id = await plane(bob.adresse, 'vielleicht');
    expect(await warteBis(() => lage.versucht.isNotEmpty), isTrue);
    await kern.nachversandRuhtFuerTest;
    await kern.disconnect();
    for (var i = 0; i < 2; i++) {
      expect(stand(bob.adresse, id)!.status, MessageStatus.sending);
      expect(await kern.loescheGeplante(bob.adresse, id), isFalse);
      expect(await kern.verschiebeGeplante(bob.adresse, id, inEinerStunde), isFalse);
      expect(stand(bob.adresse, id), isNotNull);
      await neustart();
    }
  });

  test('IN DER GRUPPE HAT SIE EINER, EINER NICHT: nicht mehr zu loeschen, auch '
      'nach einem Neustart', () async {
    final g = await kern.legeGruppeAn('Wandern', [bob.adresse, cleo.adresse]);
    await kern.nachversandRuhtFuerTest;
    await Future<void>.delayed(const Duration(milliseconds: 300));
    lage.beimSenden = (an, _) async {
      if (an == cleo.adresse) throw const RelayException('Leitung weg');
    };
    final vorher = lage.gesendet.length;
    final id = await plane(g.id, 'an alle');
    expect(await warteBis(() => lage.gesendet.length > vorher), isTrue);
    await kern.nachversandRuhtFuerTest;
    expect(stand(g.id, id)!.status, MessageStatus.sending);
    await kern.disconnect();
    expect(await kern.loescheGeplante(g.id, id), isFalse);
    await neustart();
    expect(await kern.loescheGeplante(g.id, id), isFalse);
  });

  test('WAEHREND SIE HINAUSGEHT: nicht mehr', () async {
    final offen = Completer<void>();
    final da = Completer<void>();
    lage.beimSenden = (_, _) {
      if (!da.isCompleted) da.complete();
      return offen.future;
    };
    final id = await plane(bob.adresse, 'gerade');
    await da.future.timeout(const Duration(seconds: 8));
    expect(await kern.loescheGeplante(bob.adresse, id), isFalse);
    expect(await kern.verschiebeGeplante(bob.adresse, id, inEinerStunde), isFalse);
    offen.complete();
    expect(await warteBis(() => stand(bob.adresse, id)!.status == MessageStatus.sent), isTrue);
    expect(await kern.loescheGeplante(bob.adresse, id), isFalse);
  });

  test('DER VERSUCH SCHEITERTE, BEVOR ETWAS HINAUSGING: sie ist sicher noch hier',
      () async {
    lage.buendelFehler = const RelayException('gerade nicht');
    final id = await plane(bob.adresse, 'ohne Schluessel');
    expect(await warteBis(() => lage.buendelAbrufe > 0), isTrue);
    await kern.nachversandRuhtFuerTest;
    expect(lage.versucht, isEmpty);
    expect(stand(bob.adresse, id)!.status, MessageStatus.sending);
    expect(await kern.loescheGeplante(bob.adresse, id), isTrue);
  });

  test('GELOESCHT, WAEHREND DIE DAVOR NOCH HINAUSGEHT: sie geht nicht mehr mit',
      () async {
    await kern.disconnect();
    final a = await plane(bob.adresse, 'zuerst');
    final b = await plane(bob.adresse, 'danach');
    final c = await plane(bob.adresse, 'verschoben');
    await zeitUm();
    final offen = Completer<void>();
    final da = Completer<void>();
    lage.beimSenden = (_, _) {
      if (!da.isCompleted) da.complete();
      return offen.future;
    };
    await kern.connect();
    await da.future.timeout(const Duration(seconds: 8));
    expect(await kern.loescheGeplante(bob.adresse, b), isTrue);
    expect(await kern.verschiebeGeplante(bob.adresse, c, inEinerStunde), isTrue);
    offen.complete();
    expect(await warteBis(() => stand(bob.adresse, a)!.status == MessageStatus.sent), isTrue);
    await kern.nachversandRuhtFuerTest;
    expect(lage.gesendet, hasLength(1), reason: 'nur die erste');
    expect(stand(bob.adresse, c)!.status, MessageStatus.sending);
  });

  test('NOCH EINMAL GESENDET: sie war schon draussen', () async {
    final id = await plane(bob.adresse, 'alt');
    expect(await warteBis(() => stand(bob.adresse, id)!.status == MessageStatus.sent), isTrue);
    // Eine weitere geht hinaus: dabei faellt der Vermerk der ersten weg.
    final zweite = await plane(bob.adresse, 'neu');
    expect(await warteBis(() => stand(bob.adresse, zweite)!.status == MessageStatus.sent), isTrue);
    await kern.disconnect();
    expect(await kern.sendeNochmal(bob.adresse, id), isTrue);
    expect(stand(bob.adresse, id)!.status, MessageStatus.sending);
    expect(await kern.loescheGeplante(bob.adresse, id), isFalse);
  });
}
