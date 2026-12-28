// woerter_pruefen_einstellung_test.dart — "Spaeter" bei den zwoelf Woertern
// ueberlebt einen Neustart (AppPreferences.woerterPruefen), ebenso die Merker
// fuer die eine Frage und die Karte "App-Passwort".
//
// Direkt an der Speicherschicht: die Karte soll auch beim NAECHSTEN Start
// dastehen, also muss die Marke in der verschluesselten Datenbank stehen und
// nicht nur im Speicher der laufenden App.

import 'dart:io';

import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/store/chat_repository.dart';
import 'package:bitdm/core/store/encrypted_database.dart';
import 'package:bitdm/core/store/signal_store_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tmp;

  setUp(() => tmp = Directory.systemTemp.createTempSync('bitdm_woerter'));
  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  test('AB WERK AUS, GESETZT BLEIBT GESETZT, GELOESCHT BLEIBT GELOESCHT',
      () async {
    final derived = await KeyDerivation.fromMnemonic(Bip39.generate());
    final pfad = '${tmp.path}/t.db';

    var db = EncryptedDatabase.open(pfad, derived.databaseKey);
    var chats = ChatRepository(db, SignalStoreRepository(db));
    expect(chats.ladeEinstellungen().woerterPruefen, isFalse,
        reason: 'ohne "Spaeter" darf keine Erinnerung kommen');
    expect(chats.ladeEinstellungen().sicherungAngebot, isFalse);
    chats.speichereEinstellungen(chats.ladeEinstellungen()
        .copyWith(
            woerterPruefen: true,
            woerterGefragt: true,
            schutzAnbieten: true,
            sicherungAngebot: true));
    db.close();

    // "Neustart": dieselbe Datei, neu geoeffnet.
    db = EncryptedDatabase.open(pfad, derived.databaseKey);
    chats = ChatRepository(db, SignalStoreRepository(db));
    final p = chats.ladeEinstellungen();
    expect(p.woerterPruefen, isTrue,
        reason: '"Spaeter" ging beim Neustart verloren — die Erinnerung kaeme nie');
    expect(p.woerterGefragt, isTrue, reason: 'die eine Frage kaeme noch einmal');
    expect(p.schutzAnbieten, isTrue);
    expect(p.sicherungAngebot, isTrue,
        reason: 'das Angebot "Sicherung einspielen" ueberlebt den Neustart nicht');
    // Die anderen Einstellungen bleiben, wie sie waren.
    expect(p.blockScreenshots, isTrue);
    expect(p.readReceipts, isTrue);

    chats.speichereEinstellungen(
        p.copyWith(woerterPruefen: false, sicherungAngebot: false));
    db.close();
    db = EncryptedDatabase.open(pfad, derived.databaseKey);
    chats = ChatRepository(db, SignalStoreRepository(db));
    expect(chats.ladeEinstellungen().woerterPruefen, isFalse,
        reason: 'die Karte kaeme wieder, obwohl sie gesichert sind');
    expect(chats.ladeEinstellungen().sicherungAngebot, isFalse);
    db.close();
  });

  test('copyWith ohne Angabe laesst die Marke stehen', () {
    const an = AppPreferences(woerterPruefen: true);
    expect(an.copyWith(thema: 'enigma').woerterPruefen, isTrue);
    expect(an.copyWith(woerterPruefen: false).woerterPruefen, isFalse);
    expect(const AppPreferences().woerterPruefen, isFalse);
  });
}
