// blockiert_test.dart — die Sperrliste in der Speicherschicht (Paket
// "blockieren", Dezember 2026).
//
// Drei Zusagen stehen in der Oberflaeche und muessen hier halten: die Liste
// ueberlebt einen Neustart, sie liegt verschluesselt wie alles andere, und
// ein kaputter Eintrag hebt nicht still alle anderen Blockierungen auf.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/store/chat_repository.dart';
import 'package:bitdm/core/store/encrypted_database.dart';
import 'package:bitdm/core/store/signal_store_repository.dart';
import 'package:flutter_test/flutter_test.dart';

const anna = 'annaannaannaannaannaannaannaannaannaannaannaannaannaanna';
const bert = 'bertbertbertbertbertbertbertbertbertbertbertbertbertbert';

void main() {
  late Directory tmp;
  late String pfad;
  late Uint8List schluessel;
  late EncryptedDatabase db;
  late ChatRepository chats;

  ChatRepository oeffne() {
    db = EncryptedDatabase.open(pfad, schluessel);
    return ChatRepository(db, SignalStoreRepository(db));
  }

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('bitdm_blockiert');
    pfad = '${tmp.path}/t.db';
    schluessel = (await KeyDerivation.fromMnemonic(Bip39.generate())).databaseKey;
    chats = oeffne();
  });

  tearDown(() {
    db.close();
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  final t0 = DateTime.utc(2026, 12, 20, 12);

  test('LEER, SOLANGE NIEMAND BLOCKIERT IST', () {
    expect(chats.blockierte(), isEmpty);
    expect(chats.istBlockiert(anna), isFalse);
  });

  test('BLOCKIEREN, NACHSEHEN, AUFHEBEN', () {
    chats.blockiere(BlockierteAdresse(adresse: anna, seit: t0, name: 'Anna'));
    chats.blockiere(BlockierteAdresse(adresse: bert, seit: t0));
    expect(chats.istBlockiert(anna), isTrue);
    expect(chats.istBlockiert(bert), isTrue);
    expect(chats.blockierte().map((b) => b.adresse), [anna, bert],
        reason: 'in der Reihenfolge des Blockierens');
    expect(chats.blockierte().first.name, 'Anna');
    expect(chats.blockierte().first.seit, t0);

    expect(chats.hebeBlockierungAuf(anna), isTrue);
    expect(chats.istBlockiert(anna), isFalse);
    expect(chats.istBlockiert(bert), isTrue,
        reason: 'Aufheben trifft nur die eine Adresse');
    expect(chats.hebeBlockierungAuf(anna), isFalse,
        reason: 'zweimal aufheben ist kein Fehler, aendert aber nichts');
  });

  test('ZWEIMAL BLOCKIEREN BEHAELT DEN ERSTEN EINTRAG', () {
    chats.blockiere(BlockierteAdresse(adresse: anna, seit: t0, name: 'Anna'));
    chats.blockiere(BlockierteAdresse(
        adresse: anna, seit: t0.add(const Duration(days: 1))));
    expect(chats.blockierte(), hasLength(1));
    expect(chats.blockierte().single.seit, t0);
    expect(chats.blockierte().single.name, 'Anna');
  });

  test('DIE LISTE UEBERLEBT DEN NEUSTART', () {
    chats.blockiere(BlockierteAdresse(adresse: anna, seit: t0, name: 'Anna'));
    db.close();

    chats = oeffne();
    expect(chats.istBlockiert(anna), isTrue,
        reason: 'eine Blockierung, die ein Neustart aufhebt, ist keine');
    expect(chats.blockierte().single.name, 'Anna');
  });

  test('SIE LIEGT VERSCHLUESSELT, NICHT IM KLARTEXT', () {
    // Eine Adresse, die sonst nirgends in der Datei stehen kann.
    const marke = 'blockiertblockiertblockiertblockiertblockiertblockiert12';
    chats.blockiere(BlockierteAdresse(adresse: marke, seit: t0, name: 'MARKE'));
    db.close();

    for (final f in tmp.listSync().whereType<File>()) {
      final inhalt = latin1.decode(f.readAsBytesSync());
      expect(inhalt.contains(marke), isFalse, reason: f.path);
      expect(inhalt.contains('MARKE'), isFalse, reason: f.path);
    }
    chats = oeffne();
    expect(chats.istBlockiert(marke), isTrue);
  });

  test('EIN KAPUTTER EINTRAG HEBT DIE ANDEREN NICHT AUF', () {
    chats.blockiere(BlockierteAdresse(adresse: anna, seit: t0));
    final roh = jsonDecode(db.meta('blockiert')!) as List;
    db.transaction((raw) => raw.execute(
        "UPDATE meta SET value = ? WHERE key = 'blockiert'",
        [jsonEncode([...roh, 'kein Eintrag', {'a': 5}])]));

    expect(chats.istBlockiert(anna), isTrue);
    expect(chats.blockierte(), hasLength(1));
  });

  // EINE AELTERE SICHERUNG HOLT KEINEN BLOCKIERTEN ZURUECK. Bis 21.12.2026
  // stand er danach als aktiver Chat in der Liste, mit Verlauf, waehrend das
  // Geraet alles von ihm still verwarf, und zugleich unter "Blockiert".
  test('EINSPIELEN LAESST BLOCKIERTE SAMT VERLAUF DRAUSSEN', () {
    const ich = 'ichichichichichichichichichichichichichichichichichichic';
    void lege(String chat, String id) => chats.speichereEigene(Message(
          id: id,
          chatId: chat,
          senderId: ich,
          text: 'an $chat',
          isMine: true,
          timestamp: t0,
        ));
    chats.speichereKontakt(Contact(
        id: anna, addedAt: t0, state: ContactState.active, displayName: 'Anna'));
    chats.speichereKontakt(
        Contact(id: bert, addedAt: t0, state: ContactState.active));
    lege(anna, 'a1');
    lege(bert, 'b1');
    final sicherung = chats.sicherungsInhalt();

    // Blockieren wie im Kern: erst in die Liste, dann der Kontakt weg.
    chats.blockiere(BlockierteAdresse(adresse: anna, seit: t0, name: 'Anna'));
    chats.entferneKontakt(anna);
    chats.entferneKontakt(bert);

    final neu = chats.spieleSicherungEin(sicherung);

    expect(chats.kontakt(anna), isNull,
        reason: 'der blockierte Kontakt ist wieder da');
    expect(chats.verlauf(anna), isEmpty,
        reason: 'der Verlauf mit dem Blockierten ist wieder da');
    expect(chats.istBlockiert(anna), isTrue,
        reason: 'die Blockierung gilt weiter, wie eingestellt');
    expect(chats.kontakt(bert), isNotNull, reason: 'der Rest kommt zurueck');
    expect(chats.verlauf(bert).map((m) => m.id), ['b1']);
    expect(neu, 1, reason: 'nur die Nachricht an Bert zaehlt');
  });

  // Ohne das fragte ein neues Geraet jeden noch einmal an, der schon
  // abgelehnt hat: die Anfrage steht seit 22.12.2026 weiter in der Liste.
  test('EINE ABGELEHNTE ANFRAGE RUHT AUCH NACH DEM EINSPIELEN', () {
    void frage(String a) => chats.speichereKontakt(
        Contact(id: a, addedAt: t0, state: ContactState.outgoingPending));
    frage(anna);
    frage(bert);
    chats
      ..lasseAnfrageRuhen(anna)
      ..lasseAnfrageRuhen(bert);
    final sicherung = chats.sicherungsInhalt();

    chats.entferneKontakt(anna);
    // Bert wurde inzwischen von Hand noch einmal gefragt: das gilt.
    chats.weckeAnfrage(bert);
    expect(chats.ruhendeAnfragen(), isEmpty);

    chats.spieleSicherungEin(sicherung);
    expect(chats.kontakt(anna)?.state, ContactState.outgoingPending);
    expect(chats.ruhendeAnfragen(), {anna});

    // Eine Sicherung von 2.2.0 kennt den Vermerk nicht.
    chats.spieleSicherungEin({...sicherung}..remove('anfragen_ruhen'));
    expect(chats.ruhendeAnfragen(), {anna});
  });
}
