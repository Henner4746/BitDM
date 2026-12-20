// ausgetretene_test.dart — die oertliche Liste "Ausgetreten" je Gruppe
// (ChatRepository.ausgetretene, Erstnutzer-Bewertung vom 20.12.2026).
//
// Sie liegt als JSON in `meta`, wie die Verteilerlisten. Gemessen wird: sie
// kommt so heraus, wie sie hineinging; leere Gruppen fallen weg; und eine
// kaputte Angabe in der Datei gilt als leer, statt die Gruppen zu sperren.

import 'dart:io';

import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/store/chat_repository.dart';
import 'package:bitdm/core/store/encrypted_database.dart';
import 'package:bitdm/core/store/signal_store_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/signal_hilfe.dart';

void main() {
  late Directory tmp;
  late DerivedKeys ich;
  var n = 0;

  setUpAll(() async {
    await signalBereit();
    ich = await KeyDerivation.fromMnemonic(Bip39.generate());
  });
  setUp(() => tmp = Directory.systemTemp.createTempSync('bitdm_ausgetreten'));
  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  ({EncryptedDatabase db, ChatRepository ablage}) oeffne([String? pfad]) {
    final db = EncryptedDatabase.open(
        pfad ?? '${tmp.path}/a_${n++}.db', ich.databaseKey);
    return (db: db, ablage: ChatRepository(db, SignalStoreRepository(db)));
  }

  test('ohne Eintrag ist die Liste leer', () {
    final (:db, :ablage) = oeffne();
    addTearDown(db.close);
    expect(ablage.ausgetretene(), isEmpty);
  });

  test('geschrieben, gelesen — auch nach dem Wiederoeffnen, in der Reihenfolge',
      () {
    final pfad = '${tmp.path}/a_${n++}.db';
    final erst = oeffne(pfad);
    erst.ablage.speichereAusgetretene({
      'g-AAAAAAAAAAAAAAAAAAAAAA': ['bitdmbbbb', 'bitdmcccc'],
      'g-BBBBBBBBBBBBBBBBBBBBBB': [],
    });
    erst.db.close();

    final (:db, :ablage) = oeffne(pfad);
    addTearDown(db.close);
    expect(ablage.ausgetretene(), {
      'g-AAAAAAAAAAAAAAAAAAAAAA': ['bitdmbbbb', 'bitdmcccc'],
    }, reason: 'eine Gruppe ohne Ausgetretene gehoert nicht in die Datei');
  });

  test('eine kaputte Angabe gilt als leer', () {
    final (:db, :ablage) = oeffne();
    addTearDown(db.close);
    for (final roh in ['kein json', '[1,2]', '{"g-x": "keine Liste"}']) {
      db.transaction((raw) => raw.execute(
          'INSERT INTO meta (key, value) VALUES (?,?) '
          'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
          ['gruppen_ausgetreten', roh]));
      expect(ablage.ausgetretene().values.expand((l) => l), isEmpty,
          reason: roh);
    }
  });
}
