// sicherung_gruppen_test.dart — die Gruppen in der Sicherung (Stand 2).
//
// Bis Dezember 2026 nahm die Sicherung Kontakte, Nachrichten, Reaktionen,
// Stimmen und Anhaenge mit, die Gruppen aber nicht: nach einem Umzug lagen
// die Gruppennachrichten in einer Unterhaltung, die es nirgends zu oeffnen
// gab (Erstnutzer-Bewertung vom 20.12.2026). Gemessen wird hier:
//
//  - HIN UND ZURUECK: eine Gruppe kommt Spalte fuer Spalte wieder, samt ihrer
//    Nachrichten und Reaktionen, auch durch die echte Verschluesselung.
//  - DAS ALTE FORMAT (ohne `stand`, ohne `gruppen`) spielt sich weiter ein.
//  - `v` BLEIBT 1: eine aeltere App liest die neue Sicherung und ueberliest
//    nur die Gruppen.
//  - NICHTS WIRD UEBERSCHRIEBEN: eine Gruppe, die es schon gibt, bleibt.
//  - EINE KAPUTTE ZEILE faellt weg, der Rest kommt trotzdem, und die
//    Gruppenliste laesst sich danach lesen.

import 'dart:convert';
import 'dart:io';

import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/models.dart';
import 'package:bitdm/core/store/chat_repository.dart';
import 'package:bitdm/core/store/encrypted_database.dart';
import 'package:bitdm/core/store/sicherung.dart';
import 'package:bitdm/core/store/signal_store_repository.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';

const _gid = 'g-CCCCCCCCCCCCCCCCCCCCCC';
const _gid2 = 'g-DDDDDDDDDDDDDDDDDDDDDD';
const _anna = 'bitdmaaaa';
const _bert = 'bitdmbbbb';
const _ich = 'bitdmiiii';

void main() {
  late Directory tmp;
  late DerivedKeys schluessel;
  var n = 0;

  setUpAll(() async {
    schluessel = await KeyDerivation.fromMnemonic(Bip39.generate());
  });
  setUp(() => tmp = Directory.systemTemp.createTempSync('bitdm_sich_gruppen'));
  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  /// Eine frische, leere Ablage — "das neue Telefon".
  ChatRepository ablage() {
    final db = EncryptedDatabase.open(
        '${tmp.path}/s_${n++}.db', schluessel.databaseKey);
    addTearDown(db.close);
    return ChatRepository(db, SignalStoreRepository(db));
  }

  /// Durch JSON, so wie die Datei es tut — danach ist alles Map und List.
  Map<String, Object?> durchJson(Map<String, Object?> inhalt) =>
      jsonDecode(jsonEncode(inhalt)) as Map<String, Object?>;

  const gruppe = Gruppe(
    id: _gid,
    name: 'Wanderung mit Ümlaut',
    admin: _anna,
    mitglieder: [_anna, _ich, _bert],
    version: 7,
    angeheftet: true,
    stumm: true,
    fristSekunden: 0,
    aufgenommen: {_bert: 5},
  );

  /// Das alte Telefon: ein Kontakt, eine Gruppe mit zwei Nachrichten und
  /// einer Reaktion, dazu eine verlassene Gruppe.
  ChatRepository altesTelefon() {
    final chats = ablage();
    chats.speichereKontakt(Contact(id: _anna, addedAt: DateTime.now().toUtc()));
    chats.speichereGruppe(gruppe);
    chats.speichereGruppe(const Gruppe(
        id: _gid2,
        name: 'Alte Runde',
        admin: _anna,
        mitglieder: [_anna, _bert],
        version: 3,
        aktiv: false,
        verlassen: true));
    final t0 = DateTime.utc(2026, 12, 1, 12);
    chats.speichereEigene(Message(
        id: 'g1', chatId: _gid, senderId: _anna, text: 'Treffpunkt 9 Uhr',
        isMine: false, timestamp: t0));
    chats.speichereEigene(Message(
        id: 'g2', chatId: _gid, senderId: _ich, text: 'Bin dabei',
        isMine: true, timestamp: t0.add(const Duration(minutes: 1))));
    chats.setzeReaktion(_gid, 'g1', _bert, '👍', t0.add(const Duration(minutes: 2)));
    return chats;
  }

  void erwarteGleich(Gruppe? g, Gruppe soll) {
    expect(g, isNotNull, reason: 'die Gruppe ${soll.id} fehlt nach dem Einspielen');
    expect(g!.name, soll.name);
    expect(g.admin, soll.admin);
    expect(g.mitglieder, soll.mitglieder, reason: 'Reihenfolge zaehlt (Gruppe.nachfolger)');
    expect(g.version, soll.version);
    expect(g.aktiv, soll.aktiv);
    expect(g.angeheftet, soll.angeheftet);
    expect(g.archiviert, soll.archiviert);
    expect(g.stumm, soll.stumm);
    expect(g.fristSekunden, soll.fristSekunden);
    expect(g.verlassen, soll.verlassen);
    expect(g.aufgenommen, soll.aufgenommen);
  }

  test('die neue Sicherung traegt v = 1, stand = 2 und die Gruppen', () {
    final inhalt = altesTelefon().sicherungsInhalt();
    expect(inhalt['v'], 1,
        reason: 'mit v = 2 meldete eine aeltere App "andere Identitaet"');
    expect(inhalt['stand'], 2);
    expect(Sicherung.stand, 2);
    final gruppen = (inhalt['gruppen']! as List).cast<Map<String, Object?>>();
    expect(gruppen.map((g) => g['id']), containsAll([_gid, _gid2]));
  });

  test('HIN UND ZURUECK: Gruppe, Nachrichten und Reaktion kommen wieder', () {
    final inhalt = durchJson(altesTelefon().sicherungsInhalt());
    final neu = ablage();
    expect(neu.spieleSicherungEin(inhalt), 2);

    erwarteGleich(neu.gruppe(_gid), gruppe);
    // AUCH DIE VERLASSENE, und sie bleibt verlassen — sonst holte sie der
    // naechste veraltete Stand ihres Admins wieder herein.
    final alt = neu.gruppe(_gid2);
    expect(alt, isNotNull);
    expect(alt!.verlassen, isTrue);
    expect(alt.aktiv, isFalse);

    expect(neu.verlauf(_gid).map((m) => m.text),
        ['Treffpunkt 9 Uhr', 'Bin dabei']);
    expect(neu.reaktionen(_gid)['g1'], {_bert: '👍'});
    expect(neu.alleGruppen(), hasLength(2),
        reason: 'die Gruppenliste muss sich nach dem Einspielen lesen lassen');

    // Zweimal einspielen legt nichts doppelt an.
    expect(neu.spieleSicherungEin(inhalt), 0);
    expect(neu.alleGruppen(), hasLength(2));
  });

  test('HIN UND ZURUECK DURCH DIE ECHTE VERSCHLUESSELUNG', () async {
    final key = SecretKey(List<int>.generate(32, (i) => i));
    final datei =
        await Sicherung.verpacke(altesTelefon().sicherungsInhalt(), key);
    final neu = ablage();
    neu.spieleSicherungEin(await Sicherung.entpacke(datei, key));
    erwarteGleich(neu.gruppe(_gid), gruppe);
  });

  test('DAS ALTE FORMAT (Stand 1, ohne Gruppen) spielt sich weiter ein',
      () async {
    // So sah eine Sicherung bis Dezember 2026 aus: kein `stand`, keine
    // `gruppen`. Nachgestellt, indem beides aus einer neuen herausfaellt.
    final alt = durchJson(altesTelefon().sicherungsInhalt())
      ..remove('stand')
      ..remove('gruppen');
    expect(Sicherung.standVon(alt), 1);

    // Durch die echte Verschluesselung: entpacke darf sie nicht abweisen.
    final key = SecretKey(List<int>.generate(32, (i) => 255 - i));
    final datei = await Sicherung.verpacke(alt, key);
    final neu = ablage();
    expect(neu.spieleSicherungEin(await Sicherung.entpacke(datei, key)), 2);
    expect(neu.kontakt(_anna), isNotNull);
    expect(neu.verlauf(_gid).map((m) => m.text),
        ['Treffpunkt 9 Uhr', 'Bin dabei'],
        reason: 'die Nachrichten kamen schon immer mit');
    expect(neu.alleGruppen(), isEmpty,
        reason: 'eine alte Sicherung hat keine Gruppen — und das ist kein Fehler');
  });

  test('Stand 1 mit einer Gruppenliste: die Liste wird nicht gelesen', () {
    // Der Stand entscheidet, nicht ein zufaellig vorhandenes Feld.
    final inhalt = durchJson(altesTelefon().sicherungsInhalt())
      ..['stand'] = 1;
    final neu = ablage();
    neu.spieleSicherungEin(inhalt);
    expect(neu.alleGruppen(), isEmpty);
  });

  test('eine Fassung, die diese App nicht kennt, wird abgewiesen', () async {
    final key = SecretKey(List<int>.generate(32, (i) => 7));
    final datei = await Sicherung.verpacke({'v': 2, 'kontakte': []}, key);
    await expectLater(Sicherung.entpacke(datei, key),
        throwsA(isA<SicherungPasstNichtException>()));
  });

  test('NICHTS WIRD UEBERSCHRIEBEN: eine vorhandene Gruppe bleibt, wie sie ist',
      () {
    final inhalt = durchJson(altesTelefon().sicherungsInhalt());
    final neu = ablage();
    // Hier ist die Gruppe schon weiter: umbenannt, Fassung 9.
    neu.speichereGruppe(gruppe.copyWith(name: 'Neuer Name', version: 9));
    neu.spieleSicherungEin(inhalt);
    expect(neu.gruppe(_gid)!.name, 'Neuer Name');
    expect(neu.gruppe(_gid)!.version, 9);
  });

  test('EINE KAPUTTE ZEILE faellt weg, der Rest kommt trotzdem', () {
    final inhalt = durchJson(altesTelefon().sicherungsInhalt());
    final gruppen = (inhalt['gruppen']! as List).cast<Map<String, Object?>>();
    final heil = gruppen.firstWhere((g) => g['id'] == _gid);
    inhalt['gruppen'] = [
      heil,
      {...heil, 'id': 'g-EEEEEEEEEEEEEEEEEEEEEE', 'mitglieder': 'kein json'},
      {...heil, 'id': 'g-FFFFFFFFFFFFFFFFFFFFFF', 'version': 'sieben'},
      {...heil, 'id': 'keine-gruppe'},
      {...heil, 'id': 'g-GGGGGGGGGGGGGGGGGGGGGG', 'frist': 'nie', 'aktiv': 'ja'},
    ];
    final neu = ablage();
    expect(neu.spieleSicherungEin(inhalt), 2);
    final ids = neu.alleGruppen().map((g) => g.id).toSet();
    expect(ids, {_gid, 'g-GGGGGGGGGGGGGGGGGGGGGG'},
        reason: 'unlesbare Mitglieder, eine Fassung als Text und eine fremde '
            'Kennung fallen weg; falsche Schalter stehen auf dem Normalwert');
    final g = neu.gruppe('g-GGGGGGGGGGGGGGGGGGGGGG')!;
    expect(g.fristSekunden, isNull);
    expect(g.aktiv, isTrue);
  });
}
