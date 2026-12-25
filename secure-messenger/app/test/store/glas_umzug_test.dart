// glas_umzug_test.dart — aus dem Schalter "Liquid Glass" wurde ein Thema.
//
// Die Mac-Vorschau vom Dezember 2026 hatte dafuer einen eigenen Schalter
// (`pref_glas`). Wer ihn an hatte, bekommt das Thema; der Schalter selbst ist weg.

import 'dart:io';

import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/store/chat_repository.dart';
import 'package:bitdm/core/store/encrypted_database.dart';
import 'package:bitdm/core/store/signal_store_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory tmp;
  late EncryptedDatabase db;
  late ChatRepository chats;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('bitdm_glas');
    final derived = await KeyDerivation.fromMnemonic(Bip39.generate());
    db = EncryptedDatabase.open('${tmp.path}/t.db', derived.databaseKey);
    chats = ChatRepository(db, SignalStoreRepository(db));
  });

  tearDown(() {
    db.close();
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  void alt(String schluessel, String wert) => db.raw.execute(
      'INSERT INTO meta (key, value) VALUES (?,?) '
      'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
      ['pref_$schluessel', wert]);

  test('WER GLAS AN HATTE, bekommt das Thema', () {
    alt('thema', 'papier');
    alt('glas', '1');
    expect(chats.ladeEinstellungen().thema, 'liquidGlass');
  });

  test('und wer danach etwas anderes waehlt, behaelt es', () {
    alt('thema', 'papier');
    alt('glas', '1');
    chats.speichereEinstellungen(chats.ladeEinstellungen().copyWith(thema: 'enigma'));
    expect(chats.ladeEinstellungen().thema, 'enigma',
        reason: 'der alte Schalter holte das Glas bei jedem Start zurueck');
  });

  test('aus oder nie gesetzt: es bleibt beim Thema, das war', () {
    expect(chats.ladeEinstellungen().thema, 'nocturne', reason: 'ab Werk nicht gewaehlt');
    alt('thema', 'papier');
    alt('glas', '0');
    expect(chats.ladeEinstellungen().thema, 'papier');
  });
}
