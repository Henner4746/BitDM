// sicherung_erinnerung_test.dart — die Sicherung wird auffindbar.
//
// Zwei Dinge kamen im Dezember 2026 dazu (Erstnutzer-Bewertung vom
// 20.12.2026):
//
//  - NACH DEM WIEDERHERSTELLEN mit den zwoelf Woertern bietet die App das
//    Einspielen gleich an (AppState.sicherungAnbieten).
//  - NACH 7 TAGEN OHNE SICHERUNG erinnert sie EINMAL daran, abschaltbar
//    (AppPreferences.sicherungFaellig). "Einmal" heisst: bis zur naechsten
//    Sicherung nicht noch einmal.
//
// Alles nur auf diesem Geraet; es geht nichts hinaus.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/store/chat_repository.dart';
import 'package:bitdm/core/store/encrypted_database.dart';
import 'package:bitdm/core/store/signal_store_repository.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/relay_attrappe.dart';
import '../support/signal_hilfe.dart';

void main() {
  final t0 = DateTime.utc(2026, 12, 1, 12);
  const tag = Duration(days: 1);

  group('WANN DIE ERINNERUNG DRAN IST', () {
    test('ohne Startzeit nie — die setzt AppState beim Oeffnen', () {
      expect(const AppPreferences().sicherungFaellig(t0.add(tag * 100)), isFalse);
    });

    test('vor 7 Tagen nicht, ab 7 Tagen ja', () {
      final p = AppPreferences(sicherungSeit: t0);
      expect(p.sicherungFaellig(t0.add(tag * 6)), isFalse);
      expect(p.sicherungFaellig(t0.add(tag * 7 - const Duration(minutes: 1))),
          isFalse);
      expect(p.sicherungFaellig(t0.add(tag * 7)), isTrue);
      expect(p.sicherungFaellig(t0.add(tag * 40)), isTrue);
    });

    test('ab Werk an, abgeschaltet nie', () {
      expect(const AppPreferences().sicherungErinnern, isTrue);
      final aus = AppPreferences(sicherungSeit: t0, sicherungErinnern: false);
      expect(aus.sicherungFaellig(t0.add(tag * 40)), isFalse);
    });

    test('EINMAL: nach "Nicht jetzt" nicht mehr, auch nicht Wochen spaeter', () {
      final erinnert = AppPreferences(
          sicherungSeit: t0, sicherungErinnert: t0.add(tag * 8));
      expect(erinnert.sicherungFaellig(t0.add(tag * 9)), isFalse);
      expect(erinnert.sicherungFaellig(t0.add(tag * 60)), isFalse);
    });

    test('nach einer neuen Sicherung beginnt die Woche von vorn', () {
      // Erinnert am Tag 8, gesichert am Tag 10.
      final p = AppPreferences(
          sicherungSeit: t0.add(tag * 10), sicherungErinnert: t0.add(tag * 8));
      expect(p.sicherungFaellig(t0.add(tag * 16)), isFalse);
      expect(p.sicherungFaellig(t0.add(tag * 17)), isTrue,
          reason: 'eine Woche nach der neuen Sicherung darf sie wieder kommen');
    });

    test('copyWith behaelt die drei Angaben', () {
      final p = AppPreferences(
          sicherungSeit: t0, sicherungErinnert: t0, sicherungErinnern: false);
      final q = p.copyWith(tor: true);
      expect(q.sicherungSeit, t0);
      expect(q.sicherungErinnert, t0);
      expect(q.sicherungErinnern, isFalse);
    });
  });

  group('GESPEICHERT IN DER ABLAGE', () {
    late Directory tmp;
    late EncryptedDatabase db;
    late ChatRepository chats;

    setUp(() async {
      tmp = Directory.systemTemp.createTempSync('bitdm_sich_erinnern');
      final k = await KeyDerivation.fromMnemonic(Bip39.generate());
      db = EncryptedDatabase.open('${tmp.path}/t.db', k.databaseKey);
      chats = ChatRepository(db, SignalStoreRepository(db));
    });
    tearDown(() {
      db.close();
      try {
        tmp.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows gibt Handles verzoegert frei.
      }
    });

    test('ohne Eintrag: an, ohne Startzeit, nie erinnert', () {
      final p = chats.ladeEinstellungen();
      expect(p.sicherungErinnern, isTrue);
      expect(p.sicherungSeit, isNull);
      expect(p.sicherungErinnert, isNull);
    });

    test('alle drei Angaben kommen zurueck', () {
      chats.speichereEinstellungen(AppPreferences(
          sicherungErinnern: false,
          sicherungSeit: t0,
          sicherungErinnert: t0.add(tag * 8)));
      final p = chats.ladeEinstellungen();
      expect(p.sicherungErinnern, isFalse);
      expect(p.sicherungSeit, t0);
      expect(p.sicherungErinnert, t0.add(tag * 8));

      // Und wieder an, ohne Zeitpunkte: die leeren Eintraege sind null.
      chats.speichereEinstellungen(const AppPreferences());
      final q = chats.ladeEinstellungen();
      expect(q.sicherungErinnern, isTrue);
      expect(q.sicherungSeit, isNull);
      expect(q.sicherungErinnert, isNull);
    });
  });

  group('IN DER APP', () {
    setUpAll(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              const MethodChannel('bitdm/fenster'), (_) async => null);
    });

    test('NACH DEM WIEDERHERSTELLEN wird das Einspielen angeboten', () async {
      final st = AppState(FakeMessengerCore());
      addTearDown(st.dispose);
      await st.boot();
      expect(st.sicherungAnbieten, isFalse);

      expect(await st.identitaetWiederherstellen(Bip39.generate()), isTrue);
      expect(st.sicherungAnbieten, isTrue);
      expect(st.sicherungErinnerungFaellig, isFalse,
          reason: 'nicht zwei Sicherungs-Karten auf einmal');

      st.sicherungAngebotWeg();
      expect(st.sicherungAnbieten, isFalse);
    });

    test('DAS ANGEBOT UEBERLEBT DEN NEUSTART und geht mit der ersten Nachricht',
        () async {
      final kern = FakeMessengerCore();
      final st = AppState(kern);
      addTearDown(st.dispose);
      await st.boot();
      await st.identitaetWiederherstellen(Bip39.generate());

      // "Neustart": ein neuer Zustand mit denselben gespeicherten Einstellungen.
      final kern2 = FakeMessengerCore()..simulateExistingIdentity = true;
      await kern2.setPreferences(await kern.getPreferences());
      final neu = AppState(kern2);
      addTearDown(neu.dispose);
      await neu.boot();
      expect(neu.sicherungAnbieten, isTrue,
          reason: 'nach dem Neustart war die Karte weg, vor dem Einspielen');

      await neu.senden(neu.aktiveKontakte.first.id, 'Hallo');
      expect(neu.sicherungAnbieten, isFalse);
      await pumpEventQueue();
      expect((await kern2.getPreferences()).sicherungAngebot, isFalse);
    });

    test('AUCH IM ECHTEN KERN stehen die beiden Merker sofort in der Datenbank',
        () async {
      // Sie werden still geschrieben (AppState._merkeVorab): scheiterte das
      // hier, merkte es sonst niemand.
      await signalBereit();
      final ordner = Directory.systemTemp.createTempSync('bitdm_merker');
      addTearDown(() {
        try {
          ordner.deleteSync(recursive: true);
        } on FileSystemException {
          // Windows gibt Handles verzoegert frei.
        }
      });
      final lage = Relaylage();
      Future<(AppState, RealMessengerCore)> neu(String name) async {
        final kern = RealMessengerCore(
          secretStore: SpeicherImKopf(),
          databasePath: '${ordner.path}${Platform.pathSeparator}$name.db',
          relayUri: Uri.parse('http://127.0.0.1:1'),
          relayFactory: (uri, id) => RelayAttrappe(id, lage),
        );
        final st = AppState(kern)..updateBenachrichtigen = false;
        addTearDown(st.dispose);
        await st.boot();
        return (st, kern);
      }

      final (a, kernA) = await neu('angelegt');
      await a.identitaetAnlegen(ungesichert: true);
      expect(a.einstellungen.woerterPruefen, isTrue);
      expect(a.sicherungAnbieten, isFalse);
      expect((await kernA.getPreferences()).woerterPruefen, isTrue);
      expect((await kernA.getPreferences()).schutzAnbieten, isTrue);
      a.merkeWoerterGesichert(true);
      expect(a.einstellungen.woerterPruefen, isFalse, reason: 'die Karte geht sofort weg');
      for (var i = 0; i < 50 && (await kernA.getPreferences()).woerterPruefen; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect((await kernA.getPreferences()).woerterPruefen, isFalse);

      final (b, kernB) = await neu('zurueck');
      expect(await b.identitaetWiederherstellen(Bip39.generate()), isTrue);
      expect(b.sicherungAnbieten, isTrue);
      expect(b.einstellungen.woerterPruefen, isFalse);
      expect((await kernB.getPreferences()).sicherungAngebot, isTrue);
      expect((await kernB.getPreferences()).schutzAnbieten, isTrue);
    });

    test('eine NEU angelegte Identitaet bekommt kein Angebot', () async {
      final st = AppState(FakeMessengerCore());
      addTearDown(st.dispose);
      await st.boot();
      await st.identitaetAnlegen();
      expect(st.sicherungAnbieten, isFalse);
    });

    test('beim Oeffnen beginnt die Woche, und erst danach wird erinnert',
        () async {
      final kern = FakeMessengerCore();
      final st = AppState(kern);
      addTearDown(st.dispose);
      await st.boot();
      await st.identitaetAnlegen();
      final seit = st.einstellungen.sicherungSeit;
      expect(seit, isNotNull, reason: 'ohne Startzeit erinnert die App nie');
      expect((await kern.getPreferences()).sicherungSeit, seit,
          reason: 'die Startzeit muss gespeichert sein, sonst beginnt die '
              'Woche bei jedem Start von vorn');
      expect(st.sicherungErinnerungFaellig, isFalse);

      // Acht Tage spaeter, noch immer keine Sicherung.
      await st.setzeEinstellungen(st.einstellungen.copyWith(
          sicherungSeit: DateTime.now().toUtc().subtract(tag * 8)));
      expect(st.sicherungErinnerungFaellig, isTrue);

      // "Nicht jetzt": weg, und gemerkt.
      await st.sicherungErinnerungWeg();
      expect(st.sicherungErinnerungFaellig, isFalse);
      expect((await kern.getPreferences()).sicherungErinnert, isNotNull);
    });

    test('nichts zu sichern: keine Erinnerung', () async {
      final st = AppState(FakeMessengerCore());
      addTearDown(st.dispose);
      await st.boot();
      await st.identitaetAnlegen();
      await st.setzeEinstellungen(st.einstellungen.copyWith(
          sicherungSeit: DateTime.now().toUtc().subtract(tag * 8)));
      expect(st.sicherungErinnerungFaellig, isTrue,
          reason: 'der Entwurfskern hat Kontakte — sonst prueft das hier nichts');
      st.kontakte = const [];
      st.gruppen = const [];
      expect(st.sicherungErinnerungFaellig, isFalse);
    });

    test('eine gespeicherte Sicherung startet die Woche neu', () async {
      final st = AppState(FakeMessengerCore());
      addTearDown(st.dispose);
      await st.boot();
      await st.identitaetAnlegen();
      await st.setzeEinstellungen(st.einstellungen.copyWith(
          sicherungSeit: DateTime.now().toUtc().subtract(tag * 8)));
      expect(st.sicherungErinnerungFaellig, isTrue);
      await st.sicherungGemacht();
      expect(st.sicherungErinnerungFaellig, isFalse);
      expect(
          DateTime.now().toUtc().difference(st.einstellungen.sicherungSeit!),
          lessThan(const Duration(minutes: 1)));
    });

    test('abgeschaltet: keine Erinnerung', () async {
      final st = AppState(FakeMessengerCore());
      addTearDown(st.dispose);
      await st.boot();
      await st.identitaetAnlegen();
      await st.setzeEinstellungen(st.einstellungen.copyWith(
          sicherungErinnern: false,
          sicherungSeit: DateTime.now().toUtc().subtract(tag * 8)));
      expect(st.sicherungErinnerungFaellig, isFalse);
    });
  });
}
