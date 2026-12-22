// verlauf_lesen_store_test.dart — was die Speicherschicht fuer lange Verlaeufe
// hergibt: mehr als 50, und einzelne Nachrichten, egal wie weit zurueck.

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
  late EncryptedDatabase db;
  late ChatRepository chats;
  final t0 = DateTime.utc(2026, 9, 25, 12);

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('bitdm_verlauf');
    final derived = await KeyDerivation.fromMnemonic(Bip39.generate());
    db = EncryptedDatabase.open('${tmp.path}/t.db', derived.databaseKey);
    chats = ChatRepository(db, SignalStoreRepository(db));
    for (final id in ['anna', 'bert']) {
      chats.speichereKontakt(Contact(id: id, addedAt: t0));
    }
    for (var i = 0; i < 700; i++) {
      chats.speichereEigene(Message(
          id: 'm$i', chatId: 'anna', senderId: 'ich', text: 'Zeile $i',
          isMine: true, timestamp: t0.add(Duration(minutes: i))));
    }
    chats.speichereEigene(Message(
        id: 'm3', chatId: 'bert', senderId: 'ich', text: 'an Bert',
        isMine: true, timestamp: t0));
  });

  tearDown(() {
    db.close();
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  test('DER VERLAUF REICHT SO WEIT ZURUECK, WIE MAN FRAGT', () {
    expect(chats.verlauf('anna').first.text, 'Zeile 650');
    expect(chats.verlauf('anna', limit: 200).first.text, 'Zeile 500');
    final alles = chats.verlauf('anna', limit: 5000);
    expect(alles, hasLength(700));
    expect(alles.first.text, 'Zeile 0');
    expect(alles.last.text, 'Zeile 699');
  });

  test('EINZELNE: die gefragten und alle angehefteten, nur aus diesem Chat', () {
    expect(chats.einzelne('anna', const {}), isEmpty);
    chats.hefteAn('anna', 'm7', true, t0.add(const Duration(days: 1)));
    chats.hefteAn('anna', 'm8', true, t0.add(const Duration(days: 1)));
    chats.hefteAn('anna', 'm8', false, t0.add(const Duration(days: 2)));
    expect(chats.einzelne('anna', const {}).map((m) => m.id), ['m7']);
    final m = chats.einzelne('anna', const {'m3', 'm600', 'gibt es nicht'});
    expect(m.map((x) => x.text), ['Zeile 3', 'Zeile 7', 'Zeile 600']);
  });

  test('EINZELNE: auch sehr viele auf einmal', () {
    final ids = {for (var i = 0; i < 700; i++) 'm$i'};
    expect(chats.einzelne('anna', ids), hasLength(700));
  });
}
