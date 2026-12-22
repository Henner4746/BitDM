// n_zeit_ablage_test.dart — Entwuerfe, geplante Nachrichten, "Rueckgaengig",
// "Chat leeren" und das Ende einer Umfrage in der verschluesselten Ablage
// (Testlauf t04 und t05, 22.12.2026).

import 'dart:convert';
import 'dart:io';

import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/net/payload.dart';
import 'package:bitdm/core/store/chat_repository.dart';
import 'package:bitdm/core/store/encrypted_database.dart';
import 'package:bitdm/core/store/gruppen_ablage.dart';
import 'package:bitdm/core/store/signal_store_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/signal_hilfe.dart';

void main() {
  setUpAll(signalBereit);

  late Directory tmp;
  late DerivedKeys schluessel;
  late EncryptedDatabase db;
  late ChatRepository chats;

  void oeffne() {
    db = EncryptedDatabase.open('${tmp.path}/t.db', schluessel.databaseKey);
    chats = ChatRepository(db, SignalStoreRepository(db));
  }

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('bitdm_nzeit2');
    schluessel = await KeyDerivation.fromMnemonic(Bip39.generate());
    oeffne();
    for (final id in ['anna', 'bert']) {
      chats.speichereKontakt(Contact(id: id, addedAt: DateTime.utc(2026)));
    }
  });

  tearDown(() {
    db.close();
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  // Auf die Millisekunde, wie die Datenbank: sonst fehlt nachher ein Rest.
  final jetzt = DateTime.fromMillisecondsSinceEpoch(
      DateTime.now().millisecondsSinceEpoch,
      isUtc: true);
  DateTime in_(int minuten) => jetzt.add(Duration(minutes: minuten));

  void eigene(String id,
          {String chat = 'anna', DateTime? geplant, MessageKind art = MessageKind.text, String? text,
          MessageStatus status = MessageStatus.sending}) =>
      chats.speichereEigene(Message(
          id: id, chatId: chat, senderId: 'ich', text: text ?? 'Text $id',
          kind: art, isMine: true, timestamp: geplant ?? jetzt,
          geplantFuer: geplant, status: status));

  List<String> da([String chat = 'anna']) =>
      [for (final m in chats.verlauf(chat)) m.id];

  group('Entwuerfe', () {
    test('UEBERLEBEN EINEN NEUSTART, mit Bezug, und stehen nie im Klartext da', () {
      const text = 'Halber Absatz ueber das Sommerfest';
      chats.speichereEntwurf('anna', (text: text, antwortAuf: 'm1'));
      chats.speichereEntwurf('bert', (text: 'zwei', antwortAuf: null));
      db.close();
      for (final f in tmp.listSync().whereType<File>()) {
        expect(latin1.decode(f.readAsBytesSync()).contains('Sommerfest'), isFalse,
            reason: '${f.path} verraet den Entwurf');
      }
      oeffne();
      expect(chats.entwuerfe(), {
        'anna': (text: text, antwortAuf: 'm1'),
        'bert': (text: 'zwei', antwortAuf: null),
      });
    });

    test('GEHEN MIT DEM SENDEN und mit dem Kontakt', () {
      chats.speichereEntwurf('anna', (text: 'a', antwortAuf: null));
      chats.speichereEntwurf('bert', (text: 'b', antwortAuf: null));
      chats.speichereEntwurf('anna', null);
      expect(chats.entwuerfe().keys, ['bert']);
      chats.entferneKontakt('bert');
      expect(chats.entwuerfe(), isEmpty);
    });
  });

  group('Geplantes', () {
    test('DIE LISTE EINES CHATS, nach Zeit; Gesendetes und Zurueckgenommenes nicht', () {
      eigene('spaet', geplant: in_(90));
      eigene('frueh', geplant: in_(30));
      eigene('fremd', chat: 'bert', geplant: in_(30));
      eigene('gewoehnlich');
      eigene('weg', geplant: in_(40));
      chats.loescheNachrichtJeder('anna', 'weg');
      expect(chats.geplanteIn('anna').map((m) => m.id), ['frueh', 'spaet']);
      expect(chats.geplanteIn('bert').map((m) => m.id), ['fremd']);
    });

    test('VERSCHIEBEN aendert auch die Zeit, die beim Empfaenger steht', () {
      eigene('a', geplant: in_(30));
      expect(chats.verschiebeGeplante('anna', 'ich', 'a', in_(120), jetzt), isTrue);
      final m = chats.geplanteIn('anna').single;
      expect(m.geplantFuer!.difference(jetzt).inMinutes, 120);
      expect(m.timestamp, m.geplantFuer);
      expect(chats.unversandt(), isEmpty, reason: 'sie ginge sonst schon jetzt');
    });

    test('JETZT SENDEN gibt sie dem Nachversand; was schon hinaus ist, bleibt', () {
      eigene('a', geplant: in_(30));
      expect(chats.verschiebeGeplante('anna', 'ich', 'a', jetzt, jetzt), isTrue);
      expect(chats.geplanteIn('anna'), isEmpty);
      expect(chats.unversandt().map((m) => m.id), ['a']);
      chats.setzeStatus('anna', 'ich', 'a', MessageStatus.sent);
      expect(chats.verschiebeGeplante('anna', 'ich', 'a', in_(60), jetzt), isFalse);
      eigene('nie-geplant');
      expect(chats.verschiebeGeplante('anna', 'ich', 'nie-geplant', in_(60), jetzt), isFalse);
    });
  });

  group('Loeschen', () {
    test('RUECKGAENGIG legt alles an dieselbe Stelle: Stern, Reaktion, Reihenfolge', () {
      for (final id in ['a', 'b', 'c']) {
        eigene(id, status: MessageStatus.sent);
      }
      chats.setzeStern('anna', 'b', true);
      chats.setzeReaktion('anna', 'b', 'anna', '👍', jetzt);
      final h = chats.nimmHeraus('anna', 'b');
      expect(da(), ['a', 'c']);
      expect(chats.reaktionen('anna'), isEmpty);
      chats.legeZurueck(h);
      expect(da(), ['a', 'b', 'c']);
      expect(chats.reaktionen('anna'), {'b': {'anna': '👍'}});
      expect(chats.verlauf('anna')[1].sternAm, isNotNull);
      // Zweimal schadet nicht.
      chats.legeZurueck(h);
      expect(da(), ['a', 'b', 'c']);
    });

    test('RUECKGAENGIG IN EINER GRUPPE: wer sie bekommt und wer sie hat, bleibt', () {
      const gid = 'g-NNNNNNNNNNNNNNNNNNNNNN';
      eigene('b', chat: gid, status: MessageStatus.sent);
      expect(chats.merkeEmpfaenger(gid, 'b', ['anna', 'bert'], 'ich'), {'anna', 'bert'});
      final h = chats.nimmHeraus(gid, 'b');
      expect(chats.empfaengerVon(gid, 'b', 'ich'), isNull);
      chats.legeZurueck(h);
      expect(chats.empfaengerVon(gid, 'b', 'ich'), {'anna', 'bert'},
          reason: 'ohne die Liste kommen die zwei Haken nie mehr');
    });

    test('CHAT LEEREN trifft nur diesen Chat, auch Geplantes, und laesst den Kontakt', () {
      eigene('a', status: MessageStatus.sent);
      eigene('geplant', geplant: in_(30));
      eigene('bei-bert', chat: 'bert', status: MessageStatus.sent);
      chats.setzeReaktion('anna', 'a', 'anna', '👍', jetzt);
      expect(chats.leereChat('anna').nachrichten, 2);
      expect(da(), isEmpty);
      expect(chats.geplanteIn('anna'), isEmpty);
      expect(chats.reaktionen('anna'), isEmpty);
      expect(da('bert'), ['bei-bert']);
      expect(chats.alleKontakte().map((k) => k.id), containsAll(['anna', 'bert']));
    });
  });

  group('Umfrage beenden', () {
    final frage = const Umfrage('Wann?', ['Heute', 'Morgen']).alsText();
    setUp(() => eigene('u', art: MessageKind.umfrage, text: frage, status: MessageStatus.sent));

    test('NUR WER SIE STELLTE; danach zaehlt keine neue Stimme, eine alte schon', () {
      expect(chats.setzeStimme('anna', 'u', 'anna', [0], jetzt), isTrue);
      expect(chats.beendeUmfrage('anna', 'u', 'anna', in_(1)), isFalse,
          reason: 'die Gegenseite beendet meine Umfrage nicht');
      expect(chats.beendeUmfrage('anna', 'u', 'ich', in_(1)), isTrue);
      expect(chats.setzeStimme('anna', 'u', 'anna', [1], in_(2)), isFalse);
      expect(chats.stimmen('anna')['u'], {'anna': [0]});
      // Vorher abgegeben, erst danach angekommen.
      expect(chats.setzeStimme('anna', 'u', 'ich', [1], in_(0)), isTrue);
      expect(chats.beendeUmfrage('anna', 'u', 'ich', in_(5)), isFalse,
          reason: 'das Ende steht fest');
    });

    test('EINE STIMME VON DANACH, die schon da war, faellt weg', () {
      chats.setzeStimme('anna', 'u', 'anna', [1], in_(3));
      expect(chats.beendeUmfrage('anna', 'u', 'ich', in_(1)), isTrue);
      expect(chats.stimmen('anna')['u'] ?? const {}, isEmpty);
    });

    test('WER SEINE UHR WEIT VORSTELLT, schiebt das Ende nicht hinaus', () {
      expect(chats.umfrageEnde('anna', 'u', jetzt), jetzt);
      chats.setzeStimme('anna', 'u', 'anna', [1], in_(600));
      expect(chats.umfrageEnde('anna', 'u', jetzt), jetzt);
    });

    test('DAS FORMAT: alte Fassungen lesen die Umfrage und die Stimme weiter', () {
      // Eine laufende Umfrage sieht aus wie immer.
      expect(jsonDecode(frage), {'f': 'Wann?', 'o': ['Heute', 'Morgen']});
      final u = Umfrage.lies(frage)!.beendet(jetzt);
      final gelesen = Umfrage.lies(u.alsText())!;
      expect(gelesen.beendetAm!.millisecondsSinceEpoch, jetzt.millisecondsSinceEpoch);
      expect(gelesen.optionen, ['Heute', 'Morgen']);
      for (final z in ['"x"', '-1', '9e30', '99999999999999999']) {
        expect(Umfrage.lies('{"f":"F","o":["a","b"],"z":$z}')?.beendetAm, isNull);
      }
      // Das Ende ist eine gewoehnliche Stimme mit einem Zusatz. Ohne das
      // Zusatzfeld bleibt genau das uebrig, was 2.0.0 bis 2.2.0 kennen.
      final p = Payload.fromBytes(
          Payload.stimme('0123456789abcdef', 'fedcba9876543210', [1], jetzt, ende: true)
              .toBytes());
      expect(p.kind, PayloadKind.stimme);
      expect(p.auswahl, [1]);
      expect(p.umfrageEnde, isTrue);
      final ohne = utf8.decode(
          Payload.stimme('0123456789abcdef', 'fedcba9876543210', [1], jetzt).toBytes(),
          allowMalformed: true);
      expect(ohne.contains('ue'), isFalse);
    });
  });
}
