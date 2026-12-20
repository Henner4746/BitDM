// zahlung_nutzlast_test.dart — wie eine Zahlungsanfrage reist und liegt.
//
// Drei Zusagen:
//  * eine aeltere App sieht eine lesbare Textnachricht, kein Nichts;
//  * was nicht taugt, wird Text und kein Absturz;
//  * die Speicherschicht laesst sie nicht umschreiben, und die Sicherung
//    bricht eine aeltere App nicht.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/net/payload.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/store/chat_repository.dart';
import 'package:bitdm/core/store/encrypted_database.dart';
import 'package:bitdm/core/store/signal_store_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/zahlung_hilfe.dart';

Zahlungsanfrage anfrage({String betrag = '0.0015', String notiz = 'Pizza'}) =>
    Zahlungsanfrage.pruefe(Waehrung.bitcoin, btcP2wpkh,
            betragEingabe: betrag, notizEingabe: notiz)
        .anfrage!;

/// Die JSON-Felder einer Nutzlast, so wie JEDE Fassung sie aus den Bytes
/// holt: Art-Byte, dann JSON bis zur Endmarke 0x80.
(int, Map<String, Object?>) roh(Uint8List b) {
  var ende = b.length;
  while (b[ende - 1] == 0) {
    ende--;
  }
  return (
    b[0],
    (jsonDecode(utf8.decode(b.sublist(1, ende - 1))) as Map).cast<String, Object?>()
  );
}

void main() {
  final t0 = DateTime.utc(2026, 11, 30, 12);

  group('Auf der Leitung', () {
    test('Art 1 (Text) mit lesbarem Text — und die Daten daneben in "z"', () {
      final z = anfrage();
      final bytes = Payload.zahlung('m1', z, t0).toBytes();
      final (art, j) = roh(bytes);
      expect(art, PayloadKind.text.code,
          reason: 'eine neue Art verwirft eine aeltere App still');
      expect(j['x'], z.alsKlartext());
      expect(j['x'], contains('bitcoin:$btcP2wpkh?amount=0.0015'));
      expect(Zahlungsanfrage.lies(j['z'] as String)!.ziel, btcP2wpkh);
    });

    test('ALTE APP: dieselben Bytes ohne Wissen ueber "z" sind eine Textnachricht', () {
      // Was 2.0.1 liest: alle Felder ausser "z" — also genau eine
      // gewoehnliche Textnachricht mit der lesbaren Fassung.
      final bytes = Payload.zahlung('m1', anfrage(), t0).toBytes();
      final (art, j) = roh(bytes);
      j.remove('z');
      final alt = Payload.fromBytes(Uint8List.fromList(
          [art, ...utf8.encode(jsonEncode(j)), 0x80]));
      expect(alt.kind, PayloadKind.text);
      expect(alt.text, startsWith('Zahlungsanfrage / Payment request'));
      expect(alt.zahlungsanfrage, isNull);
    });

    test('Rundlauf: neue App liest die Anfrage', () {
      final p = Payload.fromBytes(
          Payload.zahlung('m1', anfrage(), t0, antwortAuf: 'm0').toBytes());
      expect(p.kind, PayloadKind.text);
      expect(p.antwortAuf, 'm0');
      expect(p.zahlungsanfrage!.betrag, '0.0015');
      expect(p.zahlungsanfrage!.notiz, 'Pizza');
    });

    Payload mitZ(Object? z, {PayloadKind art = PayloadKind.text}) {
      final j = {'id': 'm1', 't': t0.millisecondsSinceEpoch, 'x': 'hallo', 'z': z,
        if (art == PayloadKind.reaktion) 'r': ['m0']};
      return Payload.fromBytes(Uint8List.fromList(
          [art.code, ...utf8.encode(jsonEncode(j)), 0x80]));
    }

    test('ein "z", das nicht taugt, faellt still weg — die Nachricht bleibt Text', () {
      for (final z in [
        'kaputt',
        5,
        jsonEncode({'v': 2, 'w': 'btc', 'a': btcP2wpkh}),
        jsonEncode({'v': 1, 'w': 'btc', 'a': btcRegtest}),
        jsonEncode({'v': 1, 'w': 'btc', 'a': '${btcP2wpkh.substring(0, 41)}q'}),
      ]) {
        final p = mitZ(z);
        expect(p.kind, PayloadKind.text);
        expect(p.text, 'hallo');
        expect(p.zahlung, isNull, reason: '$z');
      }
    });

    test('"z" an einer anderen Art zaehlt nicht', () {
      final p = mitZ(anfrage().alsJson(), art: PayloadKind.reaktion);
      expect(p.zahlung, isNull);
    });

    test('in Spiegel und Gruppe bleibt "z" in der inneren Nutzlast', () {
      final innen = Payload.zahlung('m1', anfrage(), t0);
      final gruppe = Payload.fromBytes(
          Payload.inGruppe('g-AAAAAAAAAAAAAAAAAAAAAA', innen).toBytes());
      expect(gruppe.innere.zahlungsanfrage!.ziel, btcP2wpkh);
    });

    test('der Nachversand schickt dieselbe Anfrage noch einmal', () {
      final z = anfrage();
      final m = Message(id: 'm1', chatId: 'c', senderId: 'ich', text: z.alsJson(),
          isMine: true, timestamp: t0, kind: MessageKind.zahlung);
      final p = RealMessengerCore.nachversand(m, null);
      expect(p.kind, PayloadKind.text);
      expect(p.zahlung, z.alsJson());
      expect(p.text, z.alsKlartext());
      expect(
          () => RealMessengerCore.nachversand(
              Message(id: 'm2', chatId: 'c', senderId: 'ich', text: '{}',
                  isMine: true, timestamp: t0, kind: MessageKind.zahlung),
              null),
          throwsStateError,
          reason: 'lieber gescheitert als anders hinaus, als die Blase zeigt');
    });
  });

  group('In der Datenbank', () {
    late Directory tmp;
    late EncryptedDatabase db;
    late ChatRepository chats;
    late DerivedKeys schluessel;
    const anna = 'anna';

    setUp(() async {
      tmp = Directory.systemTemp.createTempSync('bitdm_zahlung');
      schluessel = await KeyDerivation.fromMnemonic(Bip39.generate());
      db = EncryptedDatabase.open('${tmp.path}/t.db', schluessel.databaseKey);
      chats = ChatRepository(db, SignalStoreRepository(db));
      chats.speichereKontakt(Contact(id: anna, addedAt: DateTime.now().toUtc()));
    });

    tearDown(() {
      db.close();
      try {
        tmp.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows gibt Handles verzoegert frei.
      }
    });

    void lege(String id, {String text = '', DateTime? am}) =>
        chats.speichereEigene(Message(
          id: id,
          chatId: anna,
          senderId: anna,
          text: text.isEmpty ? anfrage().alsJson() : text,
          isMine: false,
          timestamp: am ?? DateTime.now().toUtc(),
          kind: MessageKind.zahlung,
        ));

    test('KEINE BEARBEITUNG: die Adresse laesst sich nicht austauschen', () {
      lege('z1');
      // Gegenprobe: eine Textnachricht derselben Gegenstelle, gleich alt,
      // laesst sich bearbeiten — es liegt also an der Art, nicht an der Frist.
      chats.speichereEigene(Message(id: 't1', chatId: anna, senderId: anna,
          text: 'Hallo', isMine: false, timestamp: DateTime.now().toUtc()));
      expect(
          chats.bearbeite(anna, anna, 't1', 'Hallo!', DateTime.now().toUtc(),
              hoechstens: kMaxBearbeitungen, frist: kBearbeitungsFrist),
          isTrue);
      final anders = jsonEncode({'v': 1, 'w': 'btc', 'a': btcP2tr});
      final ging = chats.bearbeite(anna, anna, 'z1', anders, DateTime.now().toUtc(),
          hoechstens: kMaxBearbeitungen, frist: kBearbeitungsFrist);
      expect(ging, isFalse);
      expect(Zahlungsanfrage.lies(chats.nachricht(anna, anna, 'z1')!.text)!.ziel,
          btcP2wpkh);
    });

    test('die Art bleibt beim Lesen erhalten (Zahl 3, kein neues Schema)', () {
      lege('z1');
      expect(MessageKind.zahlung.index, 3,
          reason: 'die Zahl steht in der Datenbank und darf nie wandern');
      expect(chats.verlauf(anna).single.kind, MessageKind.zahlung);
      // 17 kam mit der Wiederaufnahme in Gruppen (gruppen.aufgenommen, #33),
      // 18 mit dem Weiterleiten (messages.weitergeleitet) — keine mit den
      // Zahlungsanfragen.
      expect(EncryptedDatabase.schemaVersion, 18,
          reason: 'Zahlungsanfragen brauchen keine neue Schemastufe');
    });

    test('SICHERUNG: als Text fuer aeltere Apps, als Karte zurueck in dieser', () {
      lege('z1');
      final inhalt = chats.sicherungsInhalt();
      final zeile = (inhalt['nachrichten'] as List).cast<Map<String, Object?>>().single;
      expect(zeile['kind'], MessageKind.text.index,
          reason: 'eine aeltere App kennt die Art 3 nicht');
      expect(zeile['body'], anfrage().alsKlartext());
      expect(Zahlungsanfrage.lies(zeile['zahlung'] as String)!.ziel, btcP2wpkh);

      // Eine aeltere App spielt nur ihre Spalten ein — dafuer reicht es,
      // `zahlung` wegzulassen. Hier zuerst die neue App:
      final tmp2 = Directory.systemTemp.createTempSync('bitdm_zahlung2');
      addTearDown(() => tmp2.deleteSync(recursive: true));
      final db2 = EncryptedDatabase.open('${tmp2.path}/t.db', schluessel.databaseKey);
      addTearDown(db2.close);
      final chats2 = ChatRepository(db2, SignalStoreRepository(db2));
      expect(chats2.spieleSicherungEin(jsonDecode(jsonEncode(inhalt)) as Map<String, Object?>), 1);
      final zurueck = chats2.verlauf(anna).single;
      expect(zurueck.kind, MessageKind.zahlung);
      expect(Zahlungsanfrage.lies(zurueck.text)!.betrag, '0.0015');

      // ... und die aeltere: dieselbe Zeile ohne `zahlung` bleibt Text.
      final ohne = {
        ...inhalt,
        'nachrichten': [
          {...zeile}..remove('zahlung')
        ],
      };
      final tmp3 = Directory.systemTemp.createTempSync('bitdm_zahlung3');
      addTearDown(() => tmp3.deleteSync(recursive: true));
      final db3 = EncryptedDatabase.open('${tmp3.path}/t.db', schluessel.databaseKey);
      addTearDown(db3.close);
      final chats3 = ChatRepository(db3, SignalStoreRepository(db3));
      chats3.spieleSicherungEin(ohne);
      final alt = chats3.verlauf(anna).single;
      expect(alt.kind, MessageKind.text);
      expect(alt.text, contains('bitcoin:$btcP2wpkh'));
    });

    test('eine unbekannte Art aus einer spaeteren Fassung wird beim Einspielen Text', () {
      lege('z1');
      final inhalt = chats.sicherungsInhalt();
      final zeile = (inhalt['nachrichten'] as List).cast<Map<String, Object?>>().single;
      final tmp2 = Directory.systemTemp.createTempSync('bitdm_zahlung4');
      addTearDown(() => tmp2.deleteSync(recursive: true));
      final db2 = EncryptedDatabase.open('${tmp2.path}/t.db', schluessel.databaseKey);
      addTearDown(db2.close);
      final chats2 = ChatRepository(db2, SignalStoreRepository(db2));
      chats2.spieleSicherungEin({
        ...inhalt,
        'nachrichten': [
          {...zeile, 'kind': 99}..remove('zahlung')
        ],
      });
      expect(chats2.verlauf(anna).single.kind, MessageKind.text);
    });
  });
}
