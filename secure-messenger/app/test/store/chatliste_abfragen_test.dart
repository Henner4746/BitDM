// chatliste_abfragen_test.dart — was die Chatliste aus der Datenbank holt: die
// Vorschauen, die Suche und "als ungelesen markieren", an der echten Datei.

import 'dart:convert';
import 'dart:io';

import 'package:bitdm/core/chat_vorschau.dart';
import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/store/chat_repository.dart';
import 'package:bitdm/core/store/encrypted_database.dart';
import 'package:bitdm/core/store/signal_store_repository.dart';
import 'package:flutter_test/flutter_test.dart';

const ich = 'ich';
const anna = 'anna';
const ben = 'ben';

void main() {
  late Directory tmp;
  late EncryptedDatabase db;
  late ChatRepository chats;

  final frueher = DateTime.utc(2026, 1, 1);

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('bitdm_liste');
    final derived = await KeyDerivation.fromMnemonic(Bip39.generate());
    db = EncryptedDatabase.open('${tmp.path}/t.db', derived.databaseKey);
    chats = ChatRepository(db, SignalStoreRepository(db));
    chats.speichereKontakt(Contact(id: anna, addedAt: frueher));
    chats.speichereKontakt(
        Contact(id: ben, addedAt: frueher.add(const Duration(days: 1))));
  });

  tearDown(() {
    db.close();
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  var zaehler = 0;
  void lege(String chat, String text,
      {String? von, DateTime? am, DateTime? geplant}) {
    chats.speichereEigene(Message(
      id: 'm${zaehler++}',
      chatId: chat,
      senderId: von ?? ich,
      text: text,
      isMine: (von ?? ich) == ich,
      // Jede einen Augenblick spaeter: die Datenbank zaehlt in Millisekunden.
      timestamp: geplant ??
          am ??
          DateTime.now().toUtc().add(Duration(milliseconds: 5 * zaehler - 1000)),
      geplantFuer: geplant,
    ));
  }

  List<String> folge() => ordneChats(
      [for (final k in chats.alleKontakte()) (id: k.id, angeheftet: false, seit: k.addedAt)],
      chats.vorschauen());

  group('Vorschauen', () {
    test('JE CHAT DIE NEUESTE NACHRICHT, OHNE NACHRICHT DER TAG DES HINZUFUEGENS', () {
      lege(anna, 'alt', am: DateTime.utc(2026, 2, 1));
      lege(anna, 'neu', am: DateTime.utc(2026, 2, 2));
      final v = chats.vorschauen();
      expect(v[anna]!.nachricht!.text, 'neu');
      expect(v[anna]!.aktiv, DateTime.utc(2026, 2, 2));
      expect(v[ben]!.nachricht, isNull);
      expect(v[ben]!.aktiv, frueher.add(const Duration(days: 1)));
    });

    test('EINE NEUE NACHRICHT SCHIEBT DEN CHAT NACH OBEN', () {
      expect(folge(), [ben, anna], reason: 'Ben kam spaeter dazu');
      lege(anna, 'Hallo');
      expect(folge(), [anna, ben]);
      lege(ben, 'Hallo zurueck');
      expect(folge(), [ben, anna]);
    });

    test('AUCH GRUPPEN, UND EINE NEUE GRUPPE STEHT OBEN', () {
      lege(anna, 'Hallo');
      final g = 'g-${'x' * 22}';
      chats.speichereGruppe(
          Gruppe(id: g, name: 'Wandern', admin: ich, mitglieder: const [ich, anna]));
      final v = chats.vorschauen();
      expect(v[g]!.nachricht, isNull);
      expect(v[g]!.aktiv.isBefore(v[anna]!.aktiv), isFalse);
      lege(g, 'Samstag?', von: anna);
      expect(chats.vorschauen()[g]!.nachricht!.text, 'Samstag?');
    });

    test('EINE GEPLANTE NACHRICHT ZAEHLT ERST, WENN SIE DRAN IST', () {
      lege(anna, 'gesagt', am: DateTime.utc(2026, 2, 1));
      lege(anna, 'fuer morgen',
          geplant: DateTime.now().toUtc().add(const Duration(days: 1)));
      expect(chats.vorschauen()[anna]!.nachricht!.text, 'gesagt');
      expect(chats.vorschauen()[anna]!.aktiv, DateTime.utc(2026, 2, 1));

      db.raw.execute("UPDATE messages SET faellig = 1 WHERE body = 'fuer morgen'");
      expect(chats.vorschauen()[anna]!.nachricht!.text, 'fuer morgen');
    });

    test('EMPFANGENES ZAEHLT AB DER ANKUNFT, NICHT AB DER FREMDEN UHR', () {
      final inEinemJahr = DateTime.now().toUtc().add(const Duration(days: 365));
      lege(anna, 'Gruss', von: anna, am: inEinemJahr);
      // Wie beim echten Empfang: `received_at` setzt dieses Geraet.
      db.raw.execute('UPDATE messages SET received_at = ?',
          [DateTime.now().toUtc().millisecondsSinceEpoch]);
      final v = chats.vorschauen()[anna]!;
      expect(v.aktiv.isBefore(DateTime.now().toUtc().add(const Duration(minutes: 1))),
          isTrue, reason: 'eine vorgestellte Uhr haelt den Chat ein Jahr oben');
    });

    test('DREIHUNDERT CHATS: EIN SPRUNG JE CHAT, KEIN GANZER DURCHLAUF', () {
      db.transaction((raw) {
        for (var c = 0; c < 300; c++) {
          raw.execute(
              'INSERT INTO contacts (address, added_at, state) VALUES (?,?,0)',
              ['k$c', c]);
          for (var n = 0; n < 100; n++) {
            raw.execute(
                'INSERT INTO messages (id, chat_id, sender_id, body, kind, '
                ' is_mine, sent_at, status) VALUES (?,?,?,?,0,1,?,1)',
                ['k$c-$n', 'k$c', ich, 'Satz $n', 1000 + c * 100 + n]);
          }
        }
      });
      // Die Zahl misst die Uhr, der Plan sagt warum: `messages` darf nur ueber
      // einen Index gelesen werden.
      final uhr = Stopwatch()..start();
      final v = chats.vorschauen();
      uhr.stop();
      expect(v, hasLength(302));
      expect(v['k299']!.nachricht!.text, 'Satz 99');
      expect(uhr.elapsedMilliseconds, lessThan(500));

      final plan = db.raw
          .select('EXPLAIN QUERY PLAN SELECT n.seq FROM messages n '
              "WHERE n.chat_id = 'k1' AND (n.faellig IS NULL OR n.faellig <= 5) "
              'ORDER BY n.seq DESC LIMIT 1')
          .map((r) => '${r['detail']}')
          .join(' | ');
      expect(plan, contains('idx_messages_chat'), reason: plan);
      expect(plan, isNot(contains('TEMP B-TREE')), reason: plan);
    });
  });

  group('Suche', () {
    test('UMLAUTE, AKZENTE UND GROSS/KLEIN SIND EGAL', () {
      lege(anna, 'Grüße aus Zürich');
      lege(anna, 'Straße gesperrt');
      lege(ben, 'Café um acht');
      List<String> finde(String s) => chats.suche(s).map((m) => m.text).toList();
      for (final s in ['zürich', 'ZUERICH', 'zurich', 'Zu\u0308rich']) {
        expect(finde(s), ['Grüße aus Zürich'], reason: s);
      }
      expect(finde('strasse'), ['Straße gesperrt']);
      expect(finde('cafe'), ['Café um acht']);
      expect(finde('gibt es nicht'), isEmpty);
      expect(finde('   '), isEmpty);
    });

    test('DIE NEUESTEN ZUERST UND HOECHSTENS SO VIELE WIE ERLAUBT', () {
      for (var i = 0; i < 5; i++) {
        lege(anna, 'Treffer $i', am: DateTime.utc(2026, 2, i + 1));
      }
      expect(chats.suche('treffer', limit: 2).map((m) => m.text),
          ['Treffer 4', 'Treffer 3']);
      expect(chats.suche('treffer', chatId: ben), isEmpty);
    });
  });

  group('Nach dem Einspielen einer Sicherung', () {
    /// Der Stand jetzt, als Sicherung, und danach eine leere Datenbank.
    Map<String, Object?> sichereUndLeere() {
      final inhalt = jsonDecode(jsonEncode(chats.sicherungsInhalt()))
          as Map<String, Object?>;
      db.transaction((raw) {
        raw.execute('DELETE FROM messages');
        raw.execute('DELETE FROM gelesen');
      });
      return inhalt;
    }

    test('IST DER ALTE VERLAUF NICHT UNGELESEN, NEUES DANACH SCHON', () {
      for (final s in ['a', 'b', 'c']) {
        lege(anna, s, von: anna);
        lege(ben, s, von: ben);
      }
      final inhalt = sichereUndLeere();
      expect(chats.spieleSicherungEin(inhalt), 6);
      expect(chats.ungelesenJeChat(), isEmpty);
      expect(chats.vorschauen()[anna]!.nachricht!.text, 'c');

      lege(anna, 'neu', von: anna);
      expect(chats.ungelesenJeChat(), {anna: 1});
    });

    test('BLEIBT EINE NACHRICHT UNGELESEN, DIE VORHER SCHON DA WAR', () {
      lege(anna, 'alt', von: anna);
      final inhalt = sichereUndLeere();
      lege(anna, 'eben gekommen', von: anna);
      expect(chats.spieleSicherungEin(inhalt), 1);
      expect(chats.ungelesenJeChat()[anna], greaterThan(0));
    });
  });

  group('Als ungelesen markieren', () {
    test('ZAEHLT DIE NEUESTE FREMDE NACHRICHT WIEDER, BIS MAN SIE LIEST', () {
      lege(anna, 'eins', von: anna);
      lege(anna, 'zwei', von: anna);
      lege(anna, 'meine Antwort');
      chats.merkeGelesen(anna);
      expect(chats.ungelesenJeChat()[anna] ?? 0, 0);

      expect(chats.merkeUngelesen(anna), isTrue);
      expect(chats.ungelesenJeChat()[anna], 1);
      chats.merkeGelesen(anna);
      expect(chats.ungelesenJeChat()[anna] ?? 0, 0);
    });

    test('MACHT AUS DREI UNGELESENEN NICHT EINE', () {
      for (final s in ['a', 'b', 'c']) {
        lege(anna, s, von: anna);
      }
      expect(chats.ungelesenJeChat()[anna], 3);
      chats.merkeUngelesen(anna);
      expect(chats.ungelesenJeChat()[anna], 3);
    });

    test('OHNE FREMDE NACHRICHT GESCHIEHT NICHTS', () {
      lege(anna, 'nur ich');
      expect(chats.merkeUngelesen(anna), isFalse);
      expect(chats.ungelesenJeChat()[anna] ?? 0, 0);
    });
  });
}
