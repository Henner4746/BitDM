// sicherung_dazu_test.dart — was beim Umzug still fehlte: Sterne,
// Blockierungen, Verteilerlisten, Einstellungen (Nachttest vom 22.12.2026).
// Den ganzen Weg ueber zwei echte Kerne misst test/net/sicherung_test.dart.

import 'dart:convert';
import 'dart:io';

import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/models.dart';
import 'package:bitdm/core/store/chat_repository.dart';
import 'package:bitdm/core/store/encrypted_database.dart';
import 'package:bitdm/core/store/sicherung_dazu.dart';
import 'package:bitdm/core/store/signal_store_repository.dart';
import 'package:flutter_test/flutter_test.dart';

const _anna = 'bitdmaaaa';
const _bert = 'bitdmbbbb';

void main() {
  late Directory tmp;
  late DerivedKeys schluessel;
  var n = 0;

  setUpAll(() async => schluessel = await KeyDerivation.fromMnemonic(Bip39.generate()));
  setUp(() => tmp = Directory.systemTemp.createTempSync('bitdm_sich_dazu'));
  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  ChatRepository ablage() {
    final db =
        EncryptedDatabase.open('${tmp.path}/d_${n++}.db', schluessel.databaseKey);
    addTearDown(db.close);
    return ChatRepository(db, SignalStoreRepository(db));
  }

  Map<String, Object?> durchJson(Map<String, Object?> inhalt) =>
      jsonDecode(jsonEncode(inhalt)) as Map<String, Object?>;

  Contact kontakt(String a, ContactState s) =>
      Contact(id: a, addedAt: DateTime.utc(2026, 1, 1), state: s);

  final gesperrt = BlockierteAdresse(
      adresse: _bert, seit: DateTime.utc(2026, 11, 3), name: 'Bert');

  Map<String, Object?> alt([AppPreferences e = const AppPreferences()]) {
    final r = ablage()
      ..blockiere(gesperrt)
      ..speichereVerteiler(
          const [Verteiler(id: 'v-1', name: 'Freunde', mitglieder: [_anna])]);
    return durchJson(sicherungDazu(r, e));
  }

  test('BLOCKIERT BLEIBT BLOCKIERT, samt Tag und Name', () {
    final neu = ablage();
    final soll = nochZuBlockieren(neu, alt()).single;
    expect((soll.adresse, soll.seit, soll.name), (_bert, gesperrt.seit, 'Bert'));
  });

  test('eine offene Anfrage zaehlt nicht als Kontakt, ein angenommener schon', () {
    final neu = ablage()..speichereKontakt(kontakt(_bert, ContactState.incomingPending));
    expect(nochZuBlockieren(neu, alt()), hasLength(1));
    neu.speichereKontakt(kontakt(_bert, ContactState.active));
    expect(nochZuBlockieren(neu, alt()), isEmpty,
        reason: 'auf diesem Geraet angenommen, das ist juenger als die Sicherung');
  });

  test('VERTEILERLISTEN kommen dazu, zweimal legt nichts doppelt an', () {
    final neu = ablage()
      ..speichereVerteiler(const [Verteiler(id: 'v-2', name: 'Hier', mitglieder: [])]);
    spieleMarkenEin(neu, alt());
    spieleMarkenEin(neu, alt());
    expect(neu.verteiler().map((v) => v.name), ['Hier', 'Freunde']);
  });

  test('EINSTELLUNGEN: was abgeschaltet war, ist es wieder', () {
    final e = einstellungenAusSicherung(
        const AppPreferences(thema: 'hier', sicherungAngebot: true),
        alt(const AppPreferences(
            readReceipts: false,
            messageLifetime: Duration(days: 7),
            bilderHolen: 'nie',
            ruheAn: true,
            ruheVon: 60,
            tor: true,
            nurNahbereich: true,
            thema: 'dort')));
    expect(e.readReceipts, isFalse);
    expect(e.messageLifetime, const Duration(days: 7));
    expect(e.bilderHolen, 'nie');
    expect((e.ruheAn, e.ruheVon), (true, 60));
    // An diesem Geraet haengt: hier bleibt es, wie es ist.
    expect((e.tor, e.nurNahbereich, e.thema, e.sicherungAngebot),
        (false, false, 'hier', true));
  });

  test('... und was hier schon umgestellt wurde, bleibt', () {
    final e = einstellungenAusSicherung(
        const AppPreferences(bilderHolen: 'immer', messageLifetime: Duration(hours: 1)),
        alt(const AppPreferences(bilderHolen: 'nie', messageLifetime: Duration(days: 7))));
    expect(e.bilderHolen, 'immer');
    expect(e.messageLifetime, const Duration(hours: 1));
  });

  test('ALTE SICHERUNG AUF EINEM GERAET IN GEBRAUCH: sie schaltet nichts zurueck',
      () {
    final damals = alt(const AppPreferences(
        readReceipts: false,
        tarnverkehr: true,
        blockScreenshots: false,
        tippAnzeige: true,
        messageLifetime: Duration(days: 1)));
    final e = einstellungenAusSicherung(const AppPreferences(), damals, inGebrauch: true);
    expect(e.blockScreenshots, isTrue, reason: 'der Schutz ging still wieder aus');
    expect(e.tippAnzeige, isFalse);
    expect(e.messageLifetime, isNull,
        reason: 'neue Nachrichten loeschten sich still wieder von selbst');
    // Was weniger verraet, kommt trotzdem.
    expect((e.readReceipts, e.tarnverkehr), (false, true));
    // Beim Umzug kommt alles.
    final neu = einstellungenAusSicherung(const AppPreferences(), damals);
    expect((neu.blockScreenshots, neu.messageLifetime), (false, const Duration(days: 1)));
  });

  test('in Gebrauch ist ein Geraet erst mit einer eigenen Nachricht', () {
    final r = ablage()..speichereKontakt(kontakt(_anna, ContactState.active));
    Message m(String id, {required bool meine}) => Message(
        id: id, chatId: _anna, senderId: meine ? 'ich' : _anna, text: 'x',
        timestamp: DateTime.utc(2026, 5, 1), isMine: meine,
        status: MessageStatus.delivered);
    expect(schonInGebrauch(r), isFalse);
    r.speichereEigene(m('m-1', meine: false));
    expect(schonInGebrauch(r), isFalse);
    r.speichereEigene(m('m-2', meine: true));
    expect(schonInGebrauch(r), isTrue);
  });

  test('eine alte Sicherung ohne diese Teile und eine kaputte: nichts passiert', () {
    final neu = ablage();
    for (final inhalt in <Map<String, Object?>>[
      {},
      {
        'sterne': 'x',
        'blockiert': [1, {'a': 5}],
        'verteiler': [{'id': 3}],
        'einstellungen': {'readReceipts': 'nein', 'messageLifetime': -4, 'ruheVon': 99999,
          'bilderHolen': 'quatsch'},
      },
    ]) {
      spieleMarkenEin(neu, inhalt);
      expect(nochZuBlockieren(neu, inhalt), isEmpty);
      final e = einstellungenAusSicherung(const AppPreferences(), inhalt);
      expect(e.readReceipts, isTrue);
      expect(e.messageLifetime, isNull);
      expect(e.bilderHolen, 'wlan');
      expect(e.ruheVon, 22 * 60);
    }
    expect(neu.verteiler(), isEmpty);
  });
}
