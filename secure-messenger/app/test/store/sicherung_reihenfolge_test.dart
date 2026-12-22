// sicherung_reihenfolge_test.dart — eine Sicherung, eingespielt NACH den ersten
// neuen Nachrichten.
//
// So laeuft es wirklich: neues Handy, zwoelf Woerter, und bevor jemand die
// Datei gefunden hat, schreibt schon der erste Freund. Bis 22.12.2026 standen
// danach die alten Nachrichten unter den neuen, alle als ungelesen.

import 'dart:convert';
import 'dart:io';

import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/models.dart';
import 'package:bitdm/core/store/chat_repository.dart';
import 'package:bitdm/core/store/encrypted_database.dart';
import 'package:bitdm/core/store/sicherung_reihenfolge.dart';
import 'package:bitdm/core/store/signal_store_repository.dart';
import 'package:flutter_test/flutter_test.dart';

const _ich = 'bitdmiiii';
const _anna = 'bitdmaaaa';
const _bert = 'bitdmbbbb';

void main() {
  group('mischeVerlauf', () {
    List<int> misch(List<(int, int)> da, List<(int, int)> dazu, int um) =>
        mischeVerlauf([for (final x in da) (seq: x.$1, zeit: x.$2)],
            [for (final x in dazu) (seq: x.$1, zeit: x.$2)],
            gesichertUm: um);

    test('alt vor neu', () {
      expect(misch([(1, 500), (2, 600)], [(3, 100), (4, 200)], 300), [3, 4, 1, 2]);
    });
    test('eine Luecke in der Mitte wird gefuellt', () {
      expect(misch([(1, 100), (2, 600)], [(3, 200), (4, 300)], 700), [1, 3, 4, 2]);
    });
    test('eine Uhr, die vorgeht, zieht nichts ans Ende', () {
      expect(misch([(1, 500)], [(2, 99999), (3, 200)], 300), [2, 3, 1]);
      expect(misch([(1, 500)], [(2, 100), (3, 99999)], 300), [2, 3, 1]);
    });
    test('eine Uhr, die nachgeht, aendert die eigene Reihenfolge nicht', () {
      expect(misch([(1, 500)], [(2, 200), (3, 1), (4, 250)], 300), [2, 3, 4, 1]);
    });
    test('nichts da oder nichts dazu', () {
      expect(misch([], [(3, 1)], 5), [3]);
      expect(misch([(1, 1)], [], 5), [1]);
    });
  });

  late Directory tmp;
  late DerivedKeys schluessel;
  var n = 0;

  setUpAll(() async => schluessel = await KeyDerivation.fromMnemonic(Bip39.generate()));
  setUp(() => tmp = Directory.systemTemp.createTempSync('bitdm_sich_folge'));
  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  ChatRepository ablage() {
    final db = EncryptedDatabase.open('${tmp.path}/f_${n++}.db', schluessel.databaseKey);
    addTearDown(db.close);
    return ChatRepository(db, SignalStoreRepository(db));
  }

  Map<String, Object?> durchJson(Map<String, Object?> i) =>
      jsonDecode(jsonEncode(i)) as Map<String, Object?>;

  final jetzt = DateTime.now().toUtc();
  Message von(String chat, String id, Duration her, {bool ich = false, DateTime? geplant}) =>
      Message(
          id: id, chatId: chat, senderId: ich ? _ich : chat, text: id, isMine: ich,
          timestamp: geplant ?? jetzt.subtract(her),
          geplantFuer: geplant,
          status: geplant == null ? MessageStatus.sent : MessageStatus.sending);

  Contact kontakt(String id, ContactState s) =>
      Contact(id: id, addedAt: jetzt.subtract(const Duration(days: 90)), state: s);

  // [speichereEigene] auch fuer fremde: die Zeile ist dieselbe, nur ohne
  // Empfangszeit — dann gilt `sent_at`, wie bei allem Eingespielten.

  /// Vier alte Nachrichten mit Anna, vor Tagen gesichert.
  Map<String, Object?> sicherung() {
    final alt = ablage();
    alt.speichereKontakt(kontakt(_anna, ContactState.active));
    alt.speichereEigene(von(_anna, 'alt1', const Duration(days: 9)));
    alt.speichereEigene(von(_anna, 'alt2', const Duration(days: 8), ich: true));
    // Annas Uhr ging ein Jahr vor.
    alt.speichereEigene(von(_anna, 'alt3', const Duration(days: -365)));
    alt.speichereEigene(von(_anna, 'alt4', const Duration(days: 6)));
    return {
      ...durchJson(alt.sicherungsInhalt()),
      'erstellt': jetzt.subtract(const Duration(days: 5)).millisecondsSinceEpoch,
    };
  }

  List<String> folge(ChatRepository c, [String chat = _anna]) =>
      [for (final m in c.verlauf(chat)) m.id];

  test('ALT VOR NEU, und nur das Neue ist ungelesen', () {
    final neu = ablage();
    neu.speichereKontakt(kontakt(_anna, ContactState.incomingPending));
    neu.speichereEigene(von(_anna, 'neu1', const Duration(hours: 2)));
    neu.speichereEigene(von(_anna, 'neu2', const Duration(hours: 1)));
    expect(neu.spieleSicherungEin(sicherung()), 4);

    expect(folge(neu), ['alt1', 'alt2', 'alt3', 'alt4', 'neu1', 'neu2']);
    expect(neu.ungelesenJeChat(), {_anna: 2});
    expect(neu.vorschauen()[_anna]!.nachricht!.id, 'neu2',
        reason: 'die Chatliste zeigte sonst eine Nachricht von letzter Woche');

    // Was danach kommt, steht darunter.
    neu.speichereEigene(von(_anna, 'neu3', Duration.zero));
    expect(folge(neu).last, 'neu3');
    expect(neu.ungelesenJeChat(), {_anna: 3});
    neu.merkeGelesen(_anna);
    expect(neu.ungelesenJeChat(), isEmpty);
  });

  test('schon Gelesenes bleibt gelesen', () {
    final neu = ablage();
    neu.speichereKontakt(kontakt(_anna, ContactState.active));
    neu.speichereEigene(von(_anna, 'neu1', const Duration(hours: 2)));
    neu.merkeGelesen(_anna);
    neu.spieleSicherungEin(sicherung());
    expect(neu.ungelesenJeChat(), isEmpty);
  });

  test('auf einem leeren Geraet ist nichts davon ungelesen', () {
    final neu = ablage();
    neu.spieleSicherungEin(sicherung());
    expect(folge(neu), ['alt1', 'alt2', 'alt3', 'alt4']);
    expect(neu.ungelesenJeChat(), isEmpty);
  });

  test('eine geplante Nachricht bleibt am Ende, andere Chats bleiben, wie sie sind', () {
    final neu = ablage();
    for (final k in [_anna, _bert]) {
      neu.speichereKontakt(kontakt(k, ContactState.active));
    }
    neu.speichereEigene(von(_bert, 'b1', const Duration(hours: 3)));
    neu.speichereEigene(von(_anna, 'neu1', const Duration(hours: 2)));
    neu.speichereEigene(von(_anna, 'geplant', Duration.zero,
        ich: true, geplant: jetzt.add(const Duration(days: 2))));
    neu.spieleSicherungEin(sicherung());
    expect(folge(neu).last, 'geplant');
    expect(neu.offeneGeplante(), isNotNull);
    expect(folge(neu, _bert), ['b1']);
    expect(neu.ungelesenJeChat(), {_anna: 1, _bert: 1});
  });

  test('eine Sicherung ohne "erstellt" (bis 2.2.0) geht genauso', () {
    final neu = ablage();
    neu.speichereKontakt(kontakt(_anna, ContactState.active));
    neu.speichereEigene(von(_anna, 'neu1', const Duration(hours: 2)));
    neu.spieleSicherungEin(sicherung()..remove('erstellt'));
    expect(folge(neu).last, 'neu1');
  });

  test('was zum alten Freund eingestellt war, kommt mit', () {
    final alt = ablage();
    alt.speichereKontakt(kontakt(_anna, ContactState.active)
        .copyWith(verified: true, fristSekunden: 3600));
    final neu = ablage();
    neu.speichereKontakt(kontakt(_anna, ContactState.incomingPending));
    neu.spieleSicherungEin(durchJson(alt.sicherungsInhalt()));
    final k = neu.kontakt(_anna)!;
    expect(k.verified, isTrue);
    expect(k.fristSekunden, 3600,
        reason: 'neue Nachrichten blieben sonst fuer immer stehen');
  });

  test('ein alter Freund mit offener Anfrage wird genannt, sonst niemand', () {
    final genannt = <String>[];
    final neu = ablage();
    neu.speichereKontakt(kontakt(_anna, ContactState.incomingPending));
    neu.speichereKontakt(kontakt(_bert, ContactState.incomingPending));
    neu.spieleSicherungEin(sicherung(), warSchonFreund: genannt.add);
    expect(genannt, [_anna]);
    // Beim zweiten Mal ist er es schon.
    neu.speichereKontakt(kontakt(_anna, ContactState.active));
    genannt.clear();
    neu.spieleSicherungEin(sicherung(), warSchonFreund: genannt.add);
    expect(genannt, isEmpty);
  });
}
