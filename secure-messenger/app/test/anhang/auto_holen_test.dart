// auto_holen_test.dart — Fotos und Sprachnachrichten von selbst holen
// (lib/core/anhang/auto_holen.dart, AppState.holeVonSelbst; Nachtlauf vom
// 22.12.2026).
//
// Geprueft wird vor allem, wann es NICHT geschieht: nie ueber Tor, nie bei
// "Nur in der Naehe", nie von Fremden, nie ohne freies Netz.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/anhang/auto_holen.dart';
import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/dateien.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/store/chat_repository.dart';
import 'package:bitdm/core/store/encrypted_database.dart';
import 'package:bitdm/core/store/signal_store_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class NetzWahl extends DateiWahl {
  bool frei = true;
  int gefragt = 0;
  @override
  Future<GewaehlteDatei?> waehlen() async => null;
  @override
  Future<void> gibFrei(String zettel) async {}
  @override
  Future<bool> oeffne(String pfad, {String? name}) async => false;
  @override
  Future<bool> ohneDatenlimit() async {
    gefragt++;
    return frei;
  }
}

class ZaehlKern extends FakeMessengerCore {
  final geholt = <String>[];
  @override
  Future<AnhangEintrag> holeAnhang(String contactId, String messageId) {
    geholt.add(messageId);
    return super.holeAnhang(contactId, messageId);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Die Regel', () {
    AnhangEintrag foto({
      String name = 'bild-1.jpg',
      int groesse = 2000000,
      bool einmal = false,
      AnhangZustand zustand = AnhangZustand.angekuendigt,
    }) =>
        AnhangEintrag(
            messageId: 'm', chatId: 'c', senderId: 's', name: name,
            groesse: groesse, zustand: zustand, einmal: einmal);

    bool darf(AnhangEintrag a,
            {BilderHolen wahl = BilderHolen.immer,
            bool bestaetigt = true,
            bool tor = false,
            bool nah = false}) =>
        autoHolbar(a,
            wahl: wahl, absenderBestaetigt: bestaetigt, tor: tor, nurNahbereich: nah);

    test('ein Foto und eine Sprachnachricht: ja', () {
      expect(darf(foto()), isTrue);
      expect(darf(foto(name: 'Sprachnachricht-20261222-011500.m4a')), isTrue);
      expect(darf(foto(groesse: autoHolGrenze)), isTrue);
    });

    test('NIE UEBER TOR, NIE BEI "NUR IN DER NAEHE", NIE VON FREMDEN', () {
      expect(darf(foto(), tor: true), isFalse);
      expect(darf(foto(), nah: true), isFalse);
      expect(darf(foto(), bestaetigt: false), isFalse);
    });

    test('"Nie" heisst nie', () => expect(darf(foto(), wahl: BilderHolen.nie), isFalse));

    test('kein Video, kein Dokument, nichts Grosses, keine Einmal-Ansicht', () {
      expect(darf(foto(name: 'film.mp4')), isFalse);
      expect(darf(foto(name: 'bild.jpg.exe')), isFalse);
      expect(darf(foto(name: 'musik.m4a')), isFalse);
      expect(darf(foto(groesse: autoHolGrenze + 1)), isFalse);
      expect(darf(foto(einmal: true)), isFalse);
    });

    test('nur, was noch nie versucht wurde', () {
      for (final z in AnhangZustand.values) {
        expect(darf(foto(zustand: z)), z == AnhangZustand.angekuendigt, reason: z.name);
      }
    });

    test('AB WERK "NUR WLAN", und Unbekanntes auch', () {
      expect(const AppPreferences().bilderHolen, 'wlan');
      expect(BilderHolen.aus(null), BilderHolen.wlan);
      expect(BilderHolen.aus('quatsch'), BilderHolen.wlan);
      expect(BilderHolen.aus('nie'), BilderHolen.nie);
      expect(BilderHolen.aus('immer'), BilderHolen.immer);
    });
  });

  test('DIE WAHL UEBERLEBT EINEN NEUSTART', () async {
    final tmp = Directory.systemTemp.createTempSync('bitdm_holen');
    addTearDown(() {
      try {
        tmp.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows gibt Handles verzoegert frei.
      }
    });
    final derived = await KeyDerivation.fromMnemonic(Bip39.generate());
    final pfad = '${tmp.path}/t.db';
    var db = EncryptedDatabase.open(pfad, derived.databaseKey);
    var chats = ChatRepository(db, SignalStoreRepository(db));
    expect(chats.ladeEinstellungen().bilderHolen, 'wlan');
    chats.speichereEinstellungen(chats.ladeEinstellungen().copyWith(bilderHolen: 'nie'));
    db.close();
    db = EncryptedDatabase.open(pfad, derived.databaseKey);
    chats = ChatRepository(db, SignalStoreRepository(db));
    expect(chats.ladeEinstellungen().bilderHolen, 'nie');
    db.close();
  });

  group('In der App', () {
    late ZaehlKern kern;
    late AppState st;
    late NetzWahl netz;
    late String an, fremd;

    setUp(() async {
      kern = ZaehlKern();
      netz = NetzWahl();
      st = AppState(kern, dateien: netz);
      await st.boot();
      await st.identitaetAnlegen();
      await kern.connect();
      await Future<void>.delayed(Duration.zero);
      final alle = await kern.getContacts();
      an = alle.firstWhere((k) => k.state == ContactState.active).id;
      fremd = 'fremder';
    });
    tearDown(() => st.dispose());

    void kommt(String id, {String? von, String? chat, String name = 'bild-1.jpg'}) {
      final c = chat ?? an;
      kern.simuliereAnhang(
          Message(
              id: id, chatId: c, senderId: von ?? c, text: name,
              kind: MessageKind.anhang, isMine: false,
              timestamp: DateTime.now(), status: MessageStatus.delivered),
          AnhangEintrag(
              messageId: id, chatId: c, senderId: von ?? c, name: name,
              groesse: 4000, zustand: AnhangZustand.angekuendigt));
    }

    Future<void> ruhe() => Future<void>.delayed(const Duration(milliseconds: 900));

    Future<void> oeffne(String id) async {
      st.offeneUnterhaltung = id;
      await st.unterhaltungOeffnen(id);
    }

    test('IN DER OFFENEN UNTERHALTUNG, EINS NACH DEM ANDEREN', () async {
      expect(st.verbindung, ConnectionState.online);
      kommt('f1');
      kommt('f2');
      await ruhe();
      expect(kern.geholt, isEmpty, reason: 'niemand hat die Unterhaltung offen');
      await oeffne(an);
      await ruhe();
      expect(kern.geholt, unorderedEquals(['f1', 'f2']));
      expect(st.anhangZu(an, 'f1')!.zustand, AnhangZustand.da);
      expect(st.letzterFehler, isNull);
    });

    test('KOMMT ES AN, WAEHREND MAN HINSIEHT, AUCH', () async {
      await oeffne(an);
      kommt('f3');
      await ruhe();
      expect(kern.geholt, ['f3']);
    });

    test('OHNE FREIES NETZ NICHT — MIT "IMMER" SCHON', () async {
      netz.frei = false;
      await oeffne(an);
      kommt('f1');
      await ruhe();
      expect(kern.geholt, isEmpty);
      expect(netz.gefragt, greaterThan(0));

      await st.setzeEinstellungen(st.einstellungen.copyWith(bilderHolen: 'immer'));
      await st.holeVonSelbst();
      expect(kern.geholt, ['f1']);
    });

    test('"NIE", TOR UND "NUR IN DER NAEHE" WERDEN BEACHTET', () async {
      for (final p in [
        st.einstellungen.copyWith(bilderHolen: 'nie'),
        st.einstellungen.copyWith(bilderHolen: 'immer', tor: true),
        st.einstellungen.copyWith(bilderHolen: 'immer', nurNahbereich: true),
      ]) {
        st.einstellungen = p;
        await oeffne(an);
        kommt('f${p.hashCode}');
        await ruhe();
        expect(kern.geholt, isEmpty,
            reason: '${p.bilderHolen} tor=${p.tor} nah=${p.nurNahbereich}');
      }
    });

    test('VON JEMANDEM, DER KEIN KONTAKT IST, NICHT', () async {
      await oeffne(an);
      kommt('f1', von: fremd);
      await ruhe();
      expect(kern.geholt, isEmpty);
    });

    test('ABGEBROCHEN BLEIBT ABGEBROCHEN', () async {
      await oeffne(an);
      kommt('f1');
      for (var i = 0; i < 50 && kern.geholt.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      await st.brichHolenAb(an, 'f1');
      await ruhe();
      await oeffne(an);
      await ruhe();
      expect(kern.geholt, ['f1'], reason: 'es holte gegen den Willen des Nutzers nach');
      expect(st.anhangZu(an, 'f1')!.zustand, AnhangZustand.angekuendigt);
    });
  });
}
