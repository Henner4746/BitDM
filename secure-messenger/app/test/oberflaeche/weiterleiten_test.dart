// weiterleiten_test.dart — Nachrichten weiterleiten, von AppState und vom
// Nachrichtenmenue aus (Erstnutzer-Paket, Dezember 2026).
//
// Gegen den Entwurfskern, der mitschreibt, was er senden soll. Gemessen wird,
// WAS hinausgeht (der Text bzw. die Datei, der Vermerk, kein Antwortbezug,
// der eigene Absender) und was NICHT hinausgeht: Einmal-Ansichten,
// Nachrichten, die sich selbst loeschen, und Teile der zwoelf Woerter. Dass
// der Vermerk auf der Gegenseite ankommt, prueft
// test/net/weiterleiten_ende_zu_ende_test.dart.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/woerter_probe_hilfe.dart';

/// Ein Entwurfskern, der mitschreibt, was gesendet werden soll.
class MerkKern extends FakeMessengerCore {
  final texte = <({String an, String text, bool weitergeleitet, String? antwortAuf})>[];
  final dateien = <({String an, String? name, bool einmal, bool weitergeleitet, Uint8List inhalt})>[];

  @override
  Future<Message> sendMessage(String contactId, String text,
      {String? antwortAuf,
      DateTime? um,
      bool geheim = false,
      bool weitergeleitet = false}) {
    texte.add((
      an: contactId,
      text: text,
      weitergeleitet: weitergeleitet,
      antwortAuf: antwortAuf,
    ));
    return super.sendMessage(contactId, text,
        antwortAuf: antwortAuf,
        um: um,
        geheim: geheim,
        weitergeleitet: weitergeleitet);
  }

  @override
  Future<Message> sendeAnhang(String contactId, File datei,
      {String? name,
      int? groesse,
      bool einmal = false,
      bool weitergeleitet = false}) async {
    dateien.add((
      an: contactId,
      name: name,
      einmal: einmal,
      weitergeleitet: weitergeleitet,
      inhalt: await datei.readAsBytes(),
    ));
    return super.sendeAnhang(contactId, datei,
        name: name,
        groesse: groesse,
        einmal: einmal,
        weitergeleitet: weitergeleitet);
  }
}

class FunkAttrappe implements Nahfunk {
  @override
  Future<Funkzustand> zustand() async => const Funkzustand(
      zuAlt: false, vorhanden: true, an: true, rechte: true, jeWerbung: 20);
  @override
  Future<Rechtelage> fordereRechte() async => Rechtelage.erteilt;
  @override
  Future<void> oeffneEinstellungen() async {}
  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnsupportedError('${i.memberName} wird hier nicht gebraucht');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
  });

  group('AppState', () {
    late Directory tmp;
    late MerkKern kern;
    late AppState st;
    late String anna;
    late String bob;

    setUp(() async {
      tmp = Directory.systemTemp.createTempSync('bitdm_weiterleiten');
      kern = MerkKern();
      st = AppState(kern);
      await st.boot();
      await st.identitaetAnlegen();
      final aktiv = st.aktiveKontakte.map((k) => k.id).toList();
      expect(aktiv, hasLength(2), reason: 'der Entwurfskern hat zwei Kontakte');
      // Anna ist die mit den Beispielnachrichten.
      final mitNachrichten = <String>[
        for (final id in aktiv)
          if ((await kern.getMessages(id)).isNotEmpty) id,
      ];
      anna = mitNachrichten.single;
      bob = aktiv.firstWhere((id) => id != anna);
      await st.unterhaltungOeffnen(anna);
    });

    tearDown(() {
      st.dispose();
      try {
        tmp.deleteSync(recursive: true);
      } catch (_) {}
    });

    File datei(String name) => File('${tmp.path}/$name')
      ..writeAsBytesSync(List.generate(512, (i) => i % 7));

    test('EIN TEXT GEHT ALS NEUE NACHRICHT MIT VERMERK HINAUS', () async {
      final original =
          st.verlaufVon(anna).firstWhere((m) => m.text == 'Did you get the file?');
      expect(original.isMine, isFalse, reason: 'sonst prueft der Test nichts');

      expect(await st.leiteWeiter(anna, original, bob), isTrue);

      expect(kern.texte, hasLength(1));
      final raus = kern.texte.single;
      expect(raus.an, bob);
      expect(raus.text, 'Did you get the file?');
      expect(raus.weitergeleitet, isTrue);
      expect(raus.antwortAuf, isNull,
          reason: 'die Kennung der alten Nachricht hat drueben nichts verloren');

      final neu = st.verlaufVon(bob).last;
      expect(neu.isMine, isTrue);
      expect(neu.senderId, st.meineAdresse,
          reason: 'die Weiterleitung kommt von MIR, nicht von Anna');
      expect(neu.id, isNot(original.id));
      expect(neu.weitergeleitet, isTrue);
    });

    test('EINE DATEI GEHT NEU HINAUS, MIT NAME UND VERMERK', () async {
      await st.anhangSenden(anna, datei('plan.bin'), name: 'plan.bin');
      final original = st.verlaufVon(anna).last;
      expect(original.kind, MessageKind.anhang);
      expect(st.weiterleitsperreFuer(anna, original), isNull);

      expect(await st.leiteWeiter(anna, original, bob), isTrue);

      final raus = kern.dateien.last;
      expect(raus.an, bob);
      expect(raus.name, 'plan.bin');
      expect(raus.weitergeleitet, isTrue);
      expect(raus.einmal, isFalse);
      expect(raus.inhalt, kern.dateien.first.inhalt,
          reason: 'es ging nicht dieselbe Datei hinaus');
      expect(st.verlaufVon(bob).last.weitergeleitet, isTrue);
      expect(st.verlaufVon(bob).last.kind, MessageKind.anhang);
    });

    test('EINE EINMAL-ANSICHT GEHT NICHT WEITER', () async {
      await st.anhangSenden(anna, datei('foto.bin'),
          name: 'foto.bin', einmal: true);
      final einmal = st.verlaufVon(anna).last;
      expect(st.weiterleitsperreFuer(anna, einmal), Weiterleitsperre.einmal);
      final vorher = st.verlaufVon(bob).length;

      expect(await st.leiteWeiter(anna, einmal, bob), isFalse);

      expect(kern.dateien, hasLength(1),
          reason: 'nur der eigene Versand, keine Weiterleitung');
      expect(st.verlaufVon(bob), hasLength(vorher));
    });

    test('EINE NACHRICHT, DIE SICH SELBST LOESCHT, GEHT NICHT WEITER', () async {
      final jetzt = DateTime.now().toUtc();
      final verschwindet = Message(
        id: 'bald-weg',
        chatId: anna,
        senderId: anna,
        text: 'Nur kurz lesbar',
        isMine: false,
        timestamp: jetzt,
        verfaelltAm: jetzt.add(const Duration(minutes: 5)),
      );
      expect(st.weiterleitsperreFuer(anna, verschwindet), Weiterleitsperre.frist);
      expect(await st.leiteWeiter(anna, verschwindet, bob), isFalse);
      expect(kern.texte, isEmpty);
    });

    test('EIN TEIL DER ZWOELF WOERTER GEHT NICHT WEITER', () async {
      final teil = Message(
        id: 'teil',
        chatId: anna,
        senderId: anna,
        text: 'Bitte gut aufheben:\n\nBITDM-TEIL-2-3-1-ABCD-EFGH-IJKL-MNOP',
        isMine: false,
        timestamp: DateTime.now().toUtc(),
      );
      expect(await st.leiteWeiter(anna, teil, bob), isFalse);
      expect(kern.texte, isEmpty);
    });

    test('ZIELE: Notizen, Kontakte, Gruppen — nie die eigene Unterhaltung',
        () async {
      expect(st.weiterleitZiele(anna), [bob]);
      final notizen = await st.notizenOeffnen();
      final gruppe = await st.legeGruppeAn('Wanderung', [bob]);
      expect(st.weiterleitZiele(anna), [notizen, bob, gruppe],
          reason: 'Notizen zuerst, dann Kontakte, dann Gruppen');
      expect(st.weiterleitZiele(bob), isNot(contains(bob)));

      final original = st.verlaufVon(anna).first;
      expect(await st.leiteWeiter(anna, original, anna), isFalse,
          reason: 'in dieselbe Unterhaltung waere kein Weiterleiten');
      expect(await st.leiteWeiter(anna, original, 'bitdmUNBEKANNT'), isFalse);
      expect(kern.texte, isEmpty);
    });
  });

  group('Nachrichtenmenue', () {
    late AppState st;

    setUp(() {
      st = AppState(FakeMessengerCore())..funk = FunkAttrappe();
    });
    tearDown(() => st.dispose());

    Finder textEgalWie(String teil) => find.byWidgetPredicate((w) =>
        w is Text && (w.data ?? '').toUpperCase().contains(teil.toUpperCase()));

    /// Wie in nachricht_menue_test.dart: mehrere Frames, weil der
    /// Einbrennschutz einen Dauerwecker hat und `pumpAndSettle` nicht geht.
    Future<void> warte(WidgetTester tester, [int ms = 400]) async {
      for (var i = 0; i < 4; i++) {
        await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(Duration(milliseconds: ms ~/ 2));
      }
    }

    Future<void> inDieUnterhaltung(WidgetTester tester) async {
      await tester.runAsync(() async => st.boot());
      await tester.pumpWidget(BitApp(state: st));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('CREATE IDENTITY'));
      await tester.pump(const Duration(milliseconds: 600));
      await warte(tester, 600);
      await woerterNotiert(tester);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('SKIP FOR NOW'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byKey(const ValueKey('ohne-schutz-weiter')));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('CHATS'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(
          find.byWidgetPredicate(
              (w) => w is Text && (w.data ?? '').contains('2L-X')).first,
          warnIfMissed: false);
      await warte(tester, 600);
    }

    /// Die offene Unterhaltung: die mit der Beispielnachricht.
    String offen() => st.verlaeufe.entries
        .firstWhere(
            (e) => e.value.any((m) => m.text == 'Did you get the file?'))
        .key;

    testWidgets('LANGER DRUCK, ZIEL WAEHLEN, BESTAETIGEN — MIT VERMERK',
        (tester) async {
      await inDieUnterhaltung(tester);
      final von = offen();
      final ziel = st.weiterleitZiele(von).single;

      await tester.longPress(find.text('Did you get the file?').last);
      await warte(tester);
      await tester.tap(find.text('Forward'));
      await warte(tester);
      expect(find.text('Forward to …'), findsOneWidget,
          reason: 'die Auswahl erschien nicht');

      await tester.tap(find.byKey(ValueKey('weiterleiten-ziel-$ziel')));
      await warte(tester);
      expect(textEgalWie('is not sent along'), findsOneWidget,
          reason: 'die Rueckfrage sagt nicht, was mitgeht');
      expect(st.verlaufVon(ziel).where((m) => m.weitergeleitet), isEmpty,
          reason: 'vor dem Bestaetigen darf nichts hinausgehen');

      await tester.tap(find.byKey(const ValueKey('weiterleiten-ja')));
      await warte(tester);
      final neu = st.verlaufVon(ziel).last;
      expect(neu.text, 'Did you get the file?');
      expect(neu.weitergeleitet, isTrue);
      expect(find.text('Forwarded.'), findsOneWidget);
      await warte(tester, 2400); // die Antwort des Entwurfskerns abwarten
    });

    testWidgets('DIE BLASE SAGT "WEITERGELEITET"', (tester) async {
      await inDieUnterhaltung(tester);
      final von = offen();
      final ziel = st.weiterleitZiele(von).single;
      // Eine Nachricht aus der ANDEREN Unterhaltung hierher weiterleiten.
      Message? neu;
      await tester.runAsync(() async {
        await st.senden(ziel, 'Treffen um acht');
        expect(await st.leiteWeiter(ziel, st.verlaufVon(ziel).last, von), isTrue);
        neu = st.verlaufVon(von).last;
      });
      await warte(tester);
      expect(find.byKey(ValueKey('weitergeleitet-${neu!.id}')), findsOneWidget);
      expect(find.text('Forwarded'), findsOneWidget);
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 1300)));
    });

    testWidgets('EINE NACHRICHT MIT FRIST BIETET KEIN WEITERLEITEN AN',
        (tester) async {
      await inDieUnterhaltung(tester);
      final von = offen();
      final jetzt = DateTime.now().toUtc();
      st.verlaeufe[von] = [
        ...st.verlaufVon(von),
        Message(
          id: 'bald-weg',
          chatId: von,
          senderId: von,
          text: 'Nur kurz lesbar',
          isMine: false,
          timestamp: jetzt,
          verfaelltAm: jetzt.add(const Duration(minutes: 5)),
        ),
      ];
      // Neu zeichnen lassen.
      st.setzeFehler('x');
      st.vergissFehler();
      await warte(tester);

      await tester.longPress(find.text('Nur kurz lesbar').last);
      await warte(tester);
      expect(textEgalWie('Delete for me'), findsOneWidget,
          reason: 'das Menue ging nicht auf');
      expect(find.text('Forward'), findsNothing);
    });
  });
}
