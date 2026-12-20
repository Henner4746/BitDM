// schema18_test.dart — der Vermerk "weitergeleitet" in der Ablage
// (Schema-Stufe 18, encrypted_database.dart `_schemaV18`, Erstnutzer-Paket
// Dezember 2026).
//
// Die Stufe legt nur eine Spalte an: `messages.weitergeleitet`. Gemessen wird:
//
//  - Bestehende Nachrichten BLEIBEN und gelten als nicht weitergeleitet.
//  - Die Stufe ist WIEDERHOLBAR ([_schemaV8]).
//  - Die Ablage schreibt und liest den Vermerk — und gibt den Verfall
//    (`expires_at`) als Message.verfaelltAm heraus, eigene wie empfangene:
//    daran haengt die Sperre beim Weiterleiten.
//  - Die Sicherung nimmt den Vermerk mit, und eine Sicherung von VOR der
//    Stufe verliert beim Einspielen keine einzige Nachricht.
//
// NACHGESTELLT WIRD DIE ALTE DATEI wie in schema17_test.dart.

import 'dart:io';

import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/models.dart';
import 'package:bitdm/core/store/chat_repository.dart';
import 'package:bitdm/core/store/encrypted_database.dart';
import 'package:bitdm/core/store/signal_store_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/common.dart' show CommonDatabase;

import '../support/signal_hilfe.dart';

Set<String> _spalten(CommonDatabase db, String tabelle) => db
    .select('PRAGMA table_info($tabelle)')
    .map((r) => r['name'] as String)
    .toSet();

const _anna = 'anna';
const _ich = 'ich';

void main() {
  late Directory tmp;
  late DerivedKeys schluessel;
  var n = 0;

  setUpAll(() async {
    await signalBereit();
    schluessel = await KeyDerivation.fromMnemonic(Bip39.generate());
  });
  setUp(() => tmp = Directory.systemTemp.createTempSync('bitdm_schema18'));
  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });
  String neuerPfad() => '${tmp.path}/s18_${n++}.db';

  final t0 = DateTime.utc(2026, 12, 20, 12);

  Message nachricht(String id,
          {String von = _ich, bool weitergeleitet = false}) =>
      Message(
        id: id,
        chatId: _anna,
        senderId: von,
        text: 'Text $id',
        isMine: von == _ich,
        timestamp: t0,
        weitergeleitet: weitergeleitet,
      );

  ChatRepository ablage(EncryptedDatabase db) {
    final r = ChatRepository(db, SignalStoreRepository(db));
    r.speichereKontakt(Contact(id: _anna, addedAt: t0));
    return r;
  }

  test('nach Stufe 18: jede Nachricht bleibt und ist nicht weitergeleitet', () {
    final pfad = neuerPfad();
    final db0 = EncryptedDatabase.open(pfad, schluessel.databaseKey);
    ablage(db0).speichereEigene(nachricht('alt'));
    db0.transaction((raw) {
      raw.execute('ALTER TABLE messages DROP COLUMN weitergeleitet');
      raw.execute("UPDATE meta SET value = '17' WHERE key = 'schema_version'");
    });
    expect(_spalten(db0.raw, 'messages'), isNot(contains('weitergeleitet')));
    db0.close();

    final db = EncryptedDatabase.open(pfad, schluessel.databaseKey);
    addTearDown(db.close);
    expect(db.meta('schema_version'), '${EncryptedDatabase.schemaVersion}');
    expect(_spalten(db.raw, 'messages'), contains('weitergeleitet'));
    final alt = ablage(db).nachricht(_anna, _ich, 'alt')!;
    expect(alt.text, 'Text alt', reason: 'die Nachricht ging verloren');
    expect(alt.weitergeleitet, isFalse);
  });

  test('ist die Spalte schon da, laeuft die Stufe trotzdem durch', () {
    final pfad = neuerPfad();
    final db0 = EncryptedDatabase.open(pfad, schluessel.databaseKey);
    ablage(db0).speichereEigene(nachricht('w', weitergeleitet: true));
    db0.transaction((raw) => raw.execute(
        "UPDATE meta SET value = '17' WHERE key = 'schema_version'"));
    db0.close();

    final db = EncryptedDatabase.open(pfad, schluessel.databaseKey);
    addTearDown(db.close);
    expect(db.meta('schema_version'), '${EncryptedDatabase.schemaVersion}');
    expect(ablage(db).nachricht(_anna, _ich, 'w')!.weitergeleitet, isTrue,
        reason: 'der Vermerk darf beim Wiederholen nicht verlorengehen');
  });

  test('die Ablage schreibt und liest den Vermerk und den Verfall', () async {
    final db = EncryptedDatabase.open(neuerPfad(), schluessel.databaseKey);
    addTearDown(db.close);
    final chats = ablage(db);
    final store = SignalStoreRepository(db)
        .openStore(await KeyDerivation.fromMnemonic(Bip39.generate()));

    final vorher = DateTime.now().toUtc();
    chats.speichereEigene(nachricht('eigen', weitergeleitet: true),
        lebensdauer: const Duration(hours: 1));
    chats.speichereEigene(nachricht('bleibt'));
    chats.speichereEmpfangen(
        nachricht('fremd', von: _anna, weitergeleitet: true), store,
        lebensdauer: const Duration(minutes: 5));

    final eigen = chats.nachricht(_anna, _ich, 'eigen')!;
    expect(eigen.weitergeleitet, isTrue);
    expect(eigen.verfaelltAm, isNotNull);
    expect(
        eigen.verfaelltAm!
            .isAfter(vorher.add(const Duration(minutes: 59))),
        isTrue);

    final bleibt = chats.nachricht(_anna, _ich, 'bleibt')!;
    expect(bleibt.weitergeleitet, isFalse);
    expect(bleibt.verfaelltAm, isNull, reason: 'ohne Frist kein Verfall');

    final fremd = chats.nachricht(_anna, _anna, 'fremd')!;
    expect(fremd.weitergeleitet, isTrue,
        reason: 'der Vermerk der Gegenstelle ging beim Speichern verloren');
    expect(fremd.verfaelltAm, isNotNull,
        reason: 'die Frist der Gegenstelle muss die Sperre ausloesen');
    expect(chats.verlauf(_anna).where((m) => m.weitergeleitet).length, 2);
  });

  test('die Sicherung nimmt den Vermerk mit, und eine alte verliert nichts',
      () {
    final quelle = EncryptedDatabase.open(neuerPfad(), schluessel.databaseKey);
    addTearDown(quelle.close);
    final chats = ablage(quelle);
    chats.speichereEigene(nachricht('w', weitergeleitet: true));
    chats.speichereEigene(nachricht('g'));
    final inhalt = chats.sicherungsInhalt();
    final zeilen =
        (inhalt['nachrichten']! as List).cast<Map<String, Object?>>();
    expect({for (final z in zeilen) z['id']: z['weitergeleitet']},
        {'w': 1, 'g': 0});

    final neu = EncryptedDatabase.open(neuerPfad(), schluessel.databaseKey);
    addTearDown(neu.close);
    final dort = ChatRepository(neu, SignalStoreRepository(neu));
    expect(dort.spieleSicherungEin(inhalt), 2);
    expect(dort.nachricht(_anna, _ich, 'w')!.weitergeleitet, isTrue);
    expect(dort.nachricht(_anna, _ich, 'g')!.weitergeleitet, isFalse);

    // EINE SICHERUNG VON VOR DER STUFE kennt das Feld nicht. NULL in der
    // Spalte NOT NULL haette `INSERT OR IGNORE` die Nachricht still
    // verwerfen lassen.
    final alt = {
      ...inhalt,
      'nachrichten': [
        for (final z in zeilen) {...z}..remove('weitergeleitet'),
      ],
    };
    final leer = EncryptedDatabase.open(neuerPfad(), schluessel.databaseKey);
    addTearDown(leer.close);
    final dort2 = ChatRepository(leer, SignalStoreRepository(leer));
    expect(dort2.spieleSicherungEin(alt), 2,
        reason: 'Nachrichten aus einer alten Sicherung gingen verloren');
    expect(dort2.nachricht(_anna, _ich, 'w')!.weitergeleitet, isFalse);
  });
}
