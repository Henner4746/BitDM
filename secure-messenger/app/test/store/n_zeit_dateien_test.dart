// n_zeit_dateien_test.dart — was verschwindet, verschwindet auch von der
// Platte, wenn die App dabei zu war (Gegenpruefung vom 22.12.2026).
//
// Zwei Wege blieben offen: eine Nachricht, deren Zeit ablief, waehrend die App
// nicht lief, und eine geloeschte, bei der die App noch waehrend "Rueckgaengig"
// weggewischt wurde. In beiden Faellen war die Zeile weg und das Foto noch da —
// und niemand wusste mehr davon.

import 'dart:io';

import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/nutzer.dart';

void main() {
  late Directory tmp;
  late InMemorySecretStore tresor;
  late File foto;

  RealMessengerCore baue(String ordner) => RealMessengerCore(
      secretStore: tresor,
      databasePath: '${tmp.path}/$ordner/t.db',
      relayUri: Uri.parse('http://127.0.0.1:1'));

  /// Ein Kern ohne Netz, mit einem Kontakt.
  Future<RealMessengerCore> ersterStart() async {
    final kern = baue('a');
    await kern.initialize();
    await kern.createIdentity();
    kern.ablageFuerTest
        .speichereKontakt(Contact(id: 'anna', addedAt: DateTime.utc(2026)));
    return kern;
  }

  /// Eine gesendete Nachricht, deren Datei [foto] ist.
  void sendeFoto(RealMessengerCore kern, {Duration? frist}) =>
      kern.ablageFuerTest.speichereEigene(
          Message(
              id: 'm', chatId: 'anna', senderId: kern.myId, text: 'foto.jpg',
              kind: MessageKind.anhang, isMine: true,
              timestamp: DateTime.now().toUtc(), status: MessageStatus.sent),
          lebensdauer: frist,
          anhang: AnhangEintrag(
              messageId: 'm', chatId: 'anna', senderId: kern.myId,
              name: 'foto.jpg', groesse: 3, zustand: AnhangZustand.da, pfad: foto.path),
          rezept: '{"v":1}');

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('bitdm_nzeit4');
    for (final o in ['a', 'b']) {
      Directory('${tmp.path}/$o').createSync();
    }
    tresor = InMemorySecretStore();
    foto = File('${tmp.path}/foto.bin')..writeAsBytesSync([1, 2, 3]);
  });
  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  Future<bool> fotoWeg() =>
      Nutzer.warteBis(() => !foto.existsSync(), frist: const Duration(seconds: 3));

  test('ABGELAUFEN, WAEHREND DIE APP ZU WAR: der Start loescht auch die Datei', () async {
    final kern = await ersterStart();
    sendeFoto(kern, frist: const Duration(milliseconds: 300));
    await kern.dispose();
    expect(foto.existsSync(), isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 500));

    final danach = baue('a');
    addTearDown(danach.dispose);
    await danach.initialize();
    expect(await danach.getMessages('anna'), isEmpty);
    expect(await fotoWeg(), isTrue, reason: 'das Foto liegt fuer immer im Speicher');
  });

  test('GELOESCHT UND DIE APP GLEICH WEGGEWISCHT: der naechste Start holt es nach', () async {
    final kern = await ersterStart();
    addTearDown(kern.dispose);
    sendeFoto(kern);
    await kern.loescheFuerMich('anna', 'm');
    expect(foto.existsSync(), isTrue, reason: 'es laesst sich noch zuruecknehmen');

    // Weggewischt heisst: nichts wird mehr aufgeraeumt, auch kein dispose. Der
    // naechste Start findet die Datenbank so vor, wie sie jetzt ist.
    for (final f in Directory('${tmp.path}/a').listSync().whereType<File>()) {
      f.copySync('${tmp.path}/b/${f.uri.pathSegments.last}');
    }
    final danach = baue('b');
    addTearDown(danach.dispose);
    await danach.initialize();
    expect(await danach.getMessages('anna'), isEmpty);
    expect(await fotoWeg(), isTrue, reason: 'das Foto liegt fuer immer im Speicher');
    expect(await Nutzer.warteBis(() => danach.ablageFuerTest.nochZuLoeschen().isEmpty),
        isTrue);
  });

  test('ZURUECKGEHOLT bleibt die Datei, auch nach dem naechsten Start', () async {
    final kern = await ersterStart();
    sendeFoto(kern);
    await kern.loescheFuerMich('anna', 'm');
    expect(await kern.holeGeloeschteZurueck('anna', 'm'), isTrue);
    await kern.dispose();

    final danach = baue('a');
    addTearDown(danach.dispose);
    await danach.initialize();
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect((await danach.getMessages('anna')).map((m) => m.id), ['m']);
    expect(foto.existsSync(), isTrue);
  });

  test('UMFRAGE BEENDEN nimmt keine Stimme weg, die schon dasteht', () async {
    final kern = await ersterStart();
    addTearDown(kern.dispose);
    final u = await kern.sendeUmfrage('anna', const Umfrage('Wann?', ['Heute', 'Morgen']));
    // Annas Uhr geht drei Minuten vor.
    kern.ablageFuerTest.setzeStimme('anna', u.id, 'anna', [1],
        DateTime.now().toUtc().add(const Duration(minutes: 3)));
    await kern.beendeUmfrage('anna', u.id);
    expect((await kern.getStimmen('anna'))[u.id], {'anna': [1]});
    expect(Umfrage.lies((await kern.getMessages('anna')).single.text)!.beendetAm, isNotNull);
  });
}
