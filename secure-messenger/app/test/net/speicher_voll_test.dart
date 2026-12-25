// Der Speicher nimmt nichts mehr an (im Browser: Platz voll), und dann wird
// neu geladen. Mit zwei echten Kernen und dem echten Relay.
//
// Funktionstest vom 25.12.2026, B-001: Texte fehlten danach, auch solche, die
// beim anderen "Gelesen" hiessen, und der Chat blieb in beide Richtungen still,
// waehrend beide Seiten "Gesendet" zeigten.
//
// DAS NEULADEN wird mit einer Abschrift der Datenbank nachgestellt: was seit
// dem Vollwerden geschrieben wurde, ist weg, genau wie im Browser. Dass
// IndexedDB wirklich so stehen bleibt, prueft test/core/ablage_vfs_test.dart.

import 'dart:io';

import 'package:bitdm/core/messenger_core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/nutzer.dart';
import '../support/relay_process.dart';
import '../support/speicherlage_attrappe.dart';

void main() {
  late Relay relay;
  late Directory tmp;
  late NutzerMitLage anna, ben;

  setUpAll(() async => relay = (await Relay.starten())!);
  tearDownAll(() async => relay.beenden());

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('bitdm_voll');
    anna = NutzerMitLage('anna', '${tmp.path}/anna.db', relay.uri);
    ben = NutzerMitLage('ben', '${tmp.path}/ben.db', relay.uri);
    for (final n in [anna, ben]) {
      await n.starten();
      await n.core.createIdentity();
      await n.core.connect();
    }
    await anna.core.addContact(ben.core.myId);
    expect(
        await Nutzer.warteBis(() => ben.kontaktEreignisse
            .any((e) => e.type == ContactEventType.incomingRequest)),
        isTrue);
    await ben.core.acceptRequest(anna.core.myId);
    expect(
        await Nutzer.warteBis(() => anna.kontaktEreignisse
            .any((e) => e.type == ContactEventType.requestAccepted)),
        isTrue);
  });

  tearDown(() async {
    await anna.aufraeumen();
    await ben.aufraeumen();
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  Future<List<Message>> verlauf(Nutzer bei, Nutzer mit) =>
      bei.core.getMessages(mit.core.myId);

  Future<bool> hat(Nutzer wer, Nutzer von, List<String> texte) async {
    final ende = DateTime.now().add(const Duration(seconds: 20));
    while (DateTime.now().isBefore(ende)) {
      final da = {for (final m in await verlauf(wer, von)) m.text};
      if (da.containsAll(texte)) return true;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    return false;
  }

  Future<MessageStatus?> stand(Nutzer wer, Nutzer an, String text) async =>
      (await verlauf(wer, an)).where((m) => m.text == text).firstOrNull?.status;

  Future<void> hinUndHer(String was) async {
    await anna.core.sendMessage(ben.core.myId, '$was von Anna');
    await ben.core.sendMessage(anna.core.myId, '$was von Ben');
    expect(await hat(ben, anna, ['$was von Anna']), isTrue);
    expect(await hat(anna, ben, ['$was von Ben']), isTrue);
  }

  test('VOLL UND NEU GELADEN: nichts fehlt, und der Chat geht in beide Richtungen weiter',
      () async {
    await hinUndHer('vorher');
    ben.speicherVoll();

    for (var i = 1; i <= 3; i++) {
      await anna.core.sendMessage(ben.core.myId, 'Anna $i');
      await ben.core.sendMessage(anna.core.myId, 'Ben $i');
    }
    expect(await hat(ben, anna, ['Anna 1', 'Anna 2', 'Anna 3']), isTrue,
        reason: 'lesen kann Ben sie, solange die Seite offen ist');
    await Future<void>.delayed(const Duration(seconds: 2));
    expect(ben.core.speicherKlemmt, isTrue);
    for (var i = 1; i <= 3; i++) {
      expect(await stand(anna, ben, 'Anna $i'), MessageStatus.sent,
          reason: 'keine Quittung: nach dem Neuladen waere die Nachricht weg');
      expect(await stand(ben, anna, 'Ben $i'), MessageStatus.sending,
          reason: 'und niemand behauptet, sie sei gesendet');
    }
    expect([for (final m in await verlauf(anna, ben)) m.text], isNot(contains('Ben 1')));

    await ben.neuLaden();
    await ben.core.connect();
    expect(await hat(ben, anna, ['Anna 1', 'Anna 2', 'Anna 3']), isTrue,
        reason: 'der Relay hat sie noch, denn bestaetigt wurde nichts');
    await hinUndHer('nachher');
    expect(await Nutzer.warteBis(() => anna.statusEreignisse
        .any((s) => s.status == MessageStatus.delivered)), isTrue);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('WIEDER PLATZ, OHNE NEU ZU LADEN: alles geht von selbst hinaus', () async {
    await hinUndHer('vorher');
    ben.speicherVoll();
    await ben.core.sendMessage(anna.core.myId, 'Ben wartet');
    await anna.core.sendMessage(ben.core.myId, 'Anna wartet');
    expect(await hat(ben, anna, ['Anna wartet']), isTrue);
    await Future<void>.delayed(const Duration(seconds: 1));
    expect(await stand(ben, anna, 'Ben wartet'), MessageStatus.sending);

    ben.lage.wiederPlatz();
    expect(await hat(anna, ben, ['Ben wartet']), isTrue);
    // Und die Quittung zu dem, was in der Zwischenzeit kam.
    await ben.core.disconnect();
    await ben.core.connect();
    await hinUndHer('nachher');
    expect(
        await Nutzer.warteBis(() => ben.eingang.where((m) => m.text == 'Anna wartet').length == 1),
        isTrue,
        reason: 'gemeldet wird sie nur einmal');
  }, timeout: const Timeout(Duration(minutes: 2)));

  // B-017: "Anfrage gesendet" stand da, und sie ging auch mit neuem Platz nicht hinaus.
  test('EINE ANFRAGE BEI VOLLEM SPEICHER geht mit neuem Platz von selbst hinaus', () async {
    final cara = NutzerMitLage('cara', '${tmp.path}/cara.db', relay.uri);
    await cara.starten();
    addTearDown(cara.aufraeumen);
    await cara.core.createIdentity();
    await cara.core.connect();
    final anfragen = <String>[];
    final abo = anna.core.contactEvents
        .where((e) => e.type == ContactEventType.incomingRequest)
        .listen((e) => anfragen.add(e.contactId));
    addTearDown(abo.cancel);

    cara.speicherVoll();
    await cara.core.addContact(anna.core.myId);
    await Future<void>.delayed(const Duration(seconds: 2));
    expect(cara.core.speicherKlemmt, isTrue);
    expect(cara.core.anfrageUngesendet(anna.core.myId), isTrue);
    expect(anfragen, isEmpty, reason: 'nach dem Neuladen wuesste Cara nichts mehr davon');

    cara.lage.wiederPlatz();
    expect(await Nutzer.warteBis(() => anfragen.isNotEmpty), isTrue,
        reason: 'sie wartete bis zum naechsten Verbinden');
    expect(await Nutzer.warteBis(() => !cara.core.anfrageUngesendet(anna.core.myId)), isTrue);
    // Nur einmal, und der Weg danach ist der gewoehnliche.
    await Future<void>.delayed(const Duration(seconds: 1));
    expect(anfragen, [cara.core.myId]);
    await anna.core.acceptRequest(cara.core.myId);
    expect(
        await Nutzer.warteBis(() =>
            cara.kontaktEreignisse.any((e) => e.type == ContactEventType.requestAccepted)),
        isTrue);
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('AENDERN, LOESCHEN UND REAGIEREN BEI VOLLEM SPEICHER kommt danach an', () async {
    await hinUndHer('vorher');
    final eine = await ben.core.sendMessage(anna.core.myId, 'wird geaendert');
    final andere = await ben.core.sendMessage(anna.core.myId, 'wird geloescht');
    expect(await hat(anna, ben, ['wird geaendert', 'wird geloescht']), isTrue);

    ben.speicherVoll();
    await ben.core.bearbeite(anna.core.myId, eine.id, 'ist geaendert');
    await ben.core.widerrufe(anna.core.myId, andere.id);
    await ben.core.reagiere(anna.core.myId, eine.id, '👍');
    await Future<void>.delayed(const Duration(seconds: 1));
    ben.lage.wiederPlatz();
    expect(await hat(anna, ben, ['ist geaendert']), isTrue);
    Future<bool> stimmt(Future<bool> Function() wie) async {
      for (var i = 0; i < 100; i++) {
        if (await wie()) return true;
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      return false;
    }

    expect(await stimmt(() async =>
            (await verlauf(anna, ben)).singleWhere((m) => m.id == andere.id).widerrufen),
        isTrue);
    expect(await stimmt(() async =>
            (await anna.core.getReaktionen(ben.core.myId)).containsKey(eine.id)),
        isTrue);
  }, timeout: const Timeout(Duration(minutes: 2)));
}
