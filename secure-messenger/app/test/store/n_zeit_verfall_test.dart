// n_zeit_verfall_test.dart — wann eine verschwindende Nachricht verschwindet.
//
// BIS 22.12.2026 LIEF DIE FRIST AB DEM SCHREIBEN. Eine geplante oder im
// Funkloch geschriebene Nachricht mit "1 Stunde" loeschte sich, bevor sie je
// hinausging, und niemand erfuhr es (Testlauf t05, Fund 1). Jetzt beginnt sie
// mit dem Senden, und Abgelaufenes gibt schon das Lesen nicht mehr heraus
// (Fund 15).

import 'dart:io';

import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/store/chat_repository.dart';
import 'package:bitdm/core/store/encrypted_database.dart';
import 'package:bitdm/core/store/signal_store.dart';
import 'package:bitdm/core/store/signal_store_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/signal_hilfe.dart';

void main() {
  setUpAll(signalBereit);

  late Directory tmp;
  late DerivedKeys schluessel;
  late EncryptedDatabase db;
  late ChatRepository chats;
  late BitdmSignalStore sitzung;

  void oeffne() {
    db = EncryptedDatabase.open('${tmp.path}/t.db', schluessel.databaseKey);
    chats = ChatRepository(db, SignalStoreRepository(db));
  }

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('bitdm_nzeit');
    schluessel = await KeyDerivation.fromMnemonic(Bip39.generate());
    oeffne();
    sitzung = SignalStoreRepository(db).openStore(schluessel);
    chats.speichereKontakt(Contact(id: 'anna', addedAt: DateTime.utc(2026)));
  });

  tearDown(() {
    db.close();
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  int jetzt() => DateTime.now().toUtc().millisecondsSinceEpoch;

  Message eigene(String id,
          {MessageStatus status = MessageStatus.sending, DateTime? geplant}) =>
      Message(
          id: id, chatId: 'anna', senderId: 'ich', text: 'Text $id', isMine: true,
          timestamp: geplant ?? DateTime.now().toUtc(),
          geplantFuer: geplant, status: status);

  void empfangen(String id) => chats.speichereEmpfangen(
      Message(
          id: id, chatId: 'anna', senderId: 'anna', text: 'Text $id',
          isMine: false, timestamp: DateTime.now().toUtc()),
      sitzung,
      lebensdauer: const Duration(hours: 1));

  /// So, als laege das Schreiben (oder Eintreffen) schon lange zurueck.
  void lasseVerfallen(String id, {bool ohneFrist = false}) =>
      db.transaction((raw) => raw.execute(
          'UPDATE messages SET expires_at = ?, sent_at = ? '
          '${ohneFrist ? ', frist = NULL ' : ''}WHERE id = ?',
          [jetzt() - 5000, jetzt() - 3605000, id]));

  int? verfall(String id) => db.raw.select(
      'SELECT expires_at v FROM messages WHERE id = ?', [id]).single['v'] as int?;

  List<String> da() => [for (final m in chats.verlauf('anna')) m.id];

  const stunde = Duration(hours: 1);

  test('UNGESENDETES VERSCHWINDET NIE: geplant, ohne Netz, gescheitert — auch nach einem Neustart', () {
    chats.speichereEigene(
        eigene('geplant', geplant: DateTime.now().toUtc().add(const Duration(hours: 2))),
        lebensdauer: stunde);
    chats.speichereEigene(eigene('funkloch'), lebensdauer: stunde);
    chats.speichereEigene(eigene('gescheitert'), lebensdauer: stunde);
    chats.setzeStatus('anna', 'ich', 'gescheitert', MessageStatus.failed);
    for (final id in ['geplant', 'funkloch', 'gescheitert']) {
      lasseVerfallen(id);
    }
    // Neustart: die Datei von eben, frisch geoeffnet.
    db.close();
    oeffne();
    expect(chats.loescheAbgelaufene().nachrichten, 0);
    expect(da(), containsAll(['geplant', 'funkloch', 'gescheitert']));
    expect(chats.unversandt().map((m) => m.id), contains('funkloch'),
        reason: 'und sie geht noch hinaus');
    expect(chats.naechsterVerfall(), isNull,
        reason: 'sonst klingelte der Wecker im Sekundentakt');
  });

  test('DIE FRIST BEGINNT MIT DEM SENDEN, und spaetere Quittungen verlaengern sie nicht', () {
    chats.speichereEigene(eigene('a'), lebensdauer: stunde);
    lasseVerfallen('a');
    chats.setzeStatus('anna', 'ich', 'a', MessageStatus.sent);
    expect(verfall('a')! - jetzt(), closeTo(stunde.inMilliseconds, 5000));
    expect(chats.naechsterVerfall(), isNotNull);

    db.transaction((raw) =>
        raw.execute("UPDATE messages SET expires_at = expires_at - 1000000 WHERE id = 'a'"));
    final vorher = verfall('a');
    chats.setzeStatus('anna', 'ich', 'a', MessageStatus.delivered);
    chats.setzeStatus('anna', 'ich', 'a', MessageStatus.read);
    chats.setzeStatus('anna', 'ich', 'a', MessageStatus.sent);
    expect(verfall('a'), vorher);

    lasseVerfallen('a');
    expect(chats.loescheAbgelaufene().nachrichten, 1, reason: 'gesendet und um: weg');
  });

  test('EINE ALTE DATENBANK ohne gemerkte Frist: der Abstand vom Schreiben gilt', () {
    chats.speichereEigene(eigene('alt'), lebensdauer: stunde);
    lasseVerfallen('alt', ohneFrist: true);
    expect(chats.loescheAbgelaufene().nachrichten, 0);
    chats.setzeStatus('anna', 'ich', 'alt', MessageStatus.sent);
    expect(verfall('alt')! - jetzt(), closeTo(stunde.inMilliseconds, 15000));
  });

  test('OHNE FRIST BLEIBT SIE FUER IMMER, und eine empfangene verfaellt wie bisher', () {
    chats.speichereEigene(eigene('ewig'));
    chats.setzeStatus('anna', 'ich', 'ewig', MessageStatus.sent);
    expect(verfall('ewig'), isNull);

    empfangen('fremd');
    lasseVerfallen('fremd');
    expect(chats.loescheAbgelaufene().nachrichten, 1);
    expect(da(), ['ewig']);
  });

  test('ZURUECKGENOMMENES geht nicht mehr hinaus und haelt sich deshalb auch nicht', () {
    chats.speichereEigene(eigene('w'), lebensdauer: stunde);
    chats.widerrufe('anna', 'ich', 'w', DateTime.now().toUtc(), frist: stunde);
    lasseVerfallen('w');
    expect(chats.loescheAbgelaufene().nachrichten, 1);
  });

  test('ABGELAUFENES GIBT KEINE ABFRAGE MEHR HERAUS, auch bevor aufgeraeumt ist', () {
    chats.speichereEigene(eigene('bleibt', status: MessageStatus.sent));
    empfangen('weg');
    chats.setzeStern('anna', 'weg', true);
    expect(da(), ['bleibt', 'weg']);
    expect(chats.ungelesenJeChat(), {'anna': 1});
    expect(chats.vorschauen()['anna']!.nachricht!.id, 'weg');

    lasseVerfallen('weg');
    expect(da(), ['bleibt']);
    expect(chats.einzelne('anna', {'weg'}), isEmpty);
    expect(chats.ungelesenJeChat(), isEmpty);
    expect(chats.vorschauen()['anna']!.nachricht!.id, 'bleibt');
    expect(chats.sterne(), isEmpty);
    expect(chats.suche('Text').map((m) => m.id), ['bleibt']);
  });

  test('EINE GEPLANTE STEHT DORT, WO SIE HINAUSGING, nicht wo sie geschrieben wurde', () {
    chats.speichereEigene(
        eigene('geplant', geplant: DateTime.now().toUtc().add(stunde)));
    chats.speichereEigene(eigene('danach', status: MessageStatus.sent));
    expect(da(), ['geplant', 'danach']);
    chats.setzeStatus('anna', 'ich', 'geplant', MessageStatus.sent);
    expect(da(), ['danach', 'geplant']);
    // Eine gewoehnliche, die nur im Funkloch lag, bleibt an ihrer Stelle.
    chats.speichereEigene(eigene('funkloch'));
    chats.speichereEigene(eigene('spaeter', status: MessageStatus.sent));
    chats.setzeStatus('anna', 'ich', 'funkloch', MessageStatus.sent);
    expect(da(), ['danach', 'geplant', 'funkloch', 'spaeter']);
  });

  test('IST EINE GEPLANTE WIEDER WEG, zaehlt die naechste empfangene trotzdem als ungelesen', () {
    chats.speichereEigene(
        eigene('geplant', geplant: DateTime.now().toUtc().add(stunde)),
        lebensdauer: stunde);
    empfangen('davor');
    chats.setzeStatus('anna', 'ich', 'geplant', MessageStatus.sent);
    chats.merkeGelesen('anna');
    lasseVerfallen('geplant');
    expect(chats.loescheAbgelaufene().nachrichten, 1);

    empfangen('neu');
    expect(chats.ungelesenJeChat(), {'anna': 1},
        reason: 'sie bekam die Nummer der verschwundenen, und die gilt als gelesen');
  });

  test('RUECKGAENGIG verliert eine Geplante nicht, wenn inzwischen etwas ankam', () {
    chats.speichereEigene(
        eigene('geplant', geplant: DateTime.now().toUtc().add(stunde)));
    empfangen('davor');
    chats.setzeStatus('anna', 'ich', 'geplant', MessageStatus.sent);
    final h = chats.nimmHeraus('anna', 'geplant');
    empfangen('neu');
    chats.legeZurueck(h);
    expect(da(), ['davor', 'geplant', 'neu']);
  });
}
