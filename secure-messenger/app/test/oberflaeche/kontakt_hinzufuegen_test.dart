// kontakt_hinzufuegen_test.dart — sagt der Hinzufuegen-Bildschirm, was
// wirklich passiert ist?
//
// DIE LUECKE, DIE ES HIERHER GEBRACHT HAT
//
// Bis 15.10.2026 gab `kontaktHinzufuegen` immer true zurueck, und der
// Bildschirm sagte "Anfrage gesendet" — auch mit "nur in der Naehe", wo eine
// Kontaktanfrage nie hinausgeht (nahweg_test "EIN NEUER KONTAKT ENTSTEHT NICHT
// UEBER FUNK"), und auch bei jemandem, der laengst Kontakt war.
//
// Was der Kern dabei tut, steht in real_core_test ("WER EINE ANFRAGE HAT UND
// SELBST HINZUFUEGT"). Hier steht, was der Nutzer davon zu lesen bekommt.

import 'dart:io' show FileSystemException;

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart' show ConnectionState, Contact;
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../support/woerter_probe_hilfe.dart';

/// Der Datentraeger ist voll, solange [voll] steht.
class _VollerKern extends FakeMessengerCore {
  bool voll = false;
  @override
  Future<Contact> addContact(String address, {String? displayName}) async {
    if (voll) throw const FileSystemException('voll');
    return super.addContact(address, displayName: displayName);
  }
}

void main() {
  late _VollerKern kern;
  late AppState st;

  /// Eine gueltige Adresse fuer den Uebungskern, die noch niemand hat.
  const neu = 'abcdefghijklmnopqrstuvwxyz0123456789';

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    st = AppState(kern = _VollerKern());
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  String en(String k) => strings['en']![k]!;

  /// Bis zum Hinzufuegen-Bildschirm, derselbe Weg wie am Telefon.
  Future<void> zumHinzufuegen(WidgetTester tester) async {
    await tester.runAsync(() async => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('CREATE IDENTITY'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 600));
    await woerterNotiert(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('SKIP FOR NOW'));
    await tester.pump(const Duration(milliseconds: 400));
    // Seit 23.11.2026 fragt die App, bevor es ohne Schutz weitergeht (SEC-H1).
    await tester.tap(find.byKey(const ValueKey('ohne-schutz-weiter')));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('CHATS').first);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('+'));
    await tester.pump(const Duration(milliseconds: 600));
  }

  Future<void> sendeAnfrage(WidgetTester tester, String adresse) async {
    // Das Feld fuer die ID — nicht das fuer den Namen, das darunter erscheint,
    // sobald eine ID dasteht.
    await tester.enterText(
        find
            .byWidgetPredicate((w) =>
                w is TextField && w.key != const ValueKey('neuer-name'))
            .last,
        adresse);
    await tester.pump();
    await tester.tap(find.text(en('sendReq').toUpperCase()));
    await tester.runAsync(
        () async => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('NUR IN DER NAEHE steht da NICHT "Anfrage gesendet"',
      (tester) async {
    await zumHinzufuegen(tester);
    await tester.runAsync(() async => st.setzeEinstellungen(
        st.einstellungen.copyWith(naheAn: true, nurNahbereich: true)));
    await tester.pump();

    await sendeAnfrage(tester, neu);

    expect(find.text(en('reqSentNote')), findsNothing,
        reason: 'gesendet wurde nichts — die Anfrage braucht den Relay');
    expect(find.text(en('reqWaitsNote')), findsOneWidget,
        reason: 'der Nutzer muss erfahren, wann sie hinausgeht');
    // Der Uebungskern nimmt nach 1,2 s von selbst an.
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('VOLLER DATENTRAEGER: es steht da, dass die Anfrage nicht hinausging',
      (tester) async {
    await zumHinzufuegen(tester);
    kern.voll = true;
    await sendeAnfrage(tester, neu);
    final satz = find.text(textFuer('en', 'n_einstieg.anfrageGingNicht'));
    expect(satz, findsOneWidget);
    expect(find.text(en('sendReq').toUpperCase()), findsOneWidget,
        reason: 'die ID bleibt stehen, fuer den zweiten Versuch');

    kern.voll = false;
    await sendeAnfrage(tester, neu);
    expect(satz, findsNothing);
    await tester.pump(const Duration(seconds: 2));
  });

  group('was kontaktHinzufuegen meldet', () {
    Future<void> bereit() async {
      await st.boot();
      await st.identitaetAnlegen();
    }

    test('mit Internet: angefragt', () async {
      await bereit();
      // Noch im Verbinden: hinaus ging sie dann noch nicht.
      expect((await st.kontaktHinzufuegen(neu)).art,
          Hinzugefuegt.wartetAufNetz);
      for (var i = 0; i < 60 && st.verbindung != ConnectionState.online; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect((await st.kontaktHinzufuegen(neu)).art, Hinzugefuegt.angefragt);
    });

    test('nur in der Naehe: wartet', () async {
      await bereit();
      await st.setzeEinstellungen(
          st.einstellungen.copyWith(naheAn: true, nurNahbereich: true));
      expect((await st.kontaktHinzufuegen(neu)).art, Hinzugefuegt.wartet);
    });

    test('ein bestaetigter Kontakt: schon Kontakt, nichts gesendet', () async {
      await bereit();
      final k = st.aktiveKontakte.first;
      expect((await st.kontaktHinzufuegen(k.id)).art,
          Hinzugefuegt.schonKontakt);
    });

    test('wer schon angefragt hat: angenommen, mit Kennung', () async {
      await bereit();
      // Der Uebungskern meldet kurz nach dem Verbinden eine Anfrage.
      for (var i = 0; i < 60 && st.offeneAnfragen.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      final id = st.offeneAnfragen.single.id;

      final r = await st.kontaktHinzufuegen(id);
      expect(r.art, Hinzugefuegt.angenommen);
      expect(r.id, id, reason: 'ohne Kennung kann der Chat nicht aufgehen');
      expect(st.aktiveKontakte.map((k) => k.id), contains(id));
      expect(st.offeneAnfragen, isEmpty);
    });
  });

  testWidgets('MIT INTERNET bleibt es bei "Anfrage gesendet"', (tester) async {
    // DIE GEGENPROBE: der neue Satz darf nicht den alten ersetzen, wo der
    // alte stimmt.
    await zumHinzufuegen(tester);
    await sendeAnfrage(tester, neu);

    expect(find.text(en('reqSentNote')), findsOneWidget);
    expect(find.text(en('reqWaitsNote')), findsNothing);
    expect(find.byKey(const ValueKey('blockiert-hinzufuegen-frage')),
        findsNothing, reason: 'nicht blockiert: keine Rueckfrage');
    await tester.pump(const Duration(seconds: 2));
  });

  group('DIE KARTE FOLGT DER ANFRAGE', () {
    final ausstehend = find.text(en('pending').toUpperCase());
    final chatOeffnen = find.text(textFuer('en', 'openChat').toUpperCase());

    /// Der Uebungskern nimmt nach 1,2 s von selbst an.
    Future<void> gegenseiteNimmtAn(WidgetTester tester) async {
      await tester.pump(const Duration(milliseconds: 1500));
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 400));
      expect(st.aktiveKontakte.map((k) => k.id), contains(neu),
          reason: 'die Voraussetzung stimmt nicht: noch nicht angenommen');
    }

    // Zweiertest der Web-Fassung am 21.12.2026: angenommen, die erste
    // Nachricht war schon da, und hier stand weiter "Ausstehend".
    testWidgets('ANGENOMMEN: "Ausstehend" geht weg, "Chat öffnen" fuehrt hinein',
        (tester) async {
      await zumHinzufuegen(tester);
      await sendeAnfrage(tester, neu);
      expect(ausstehend, findsOneWidget);
      expect(chatOeffnen, findsNothing,
          reason: 'vor der Annahme gibt es keinen Chat');

      await gegenseiteNimmtAn(tester);

      expect(ausstehend, findsNothing,
          reason: 'die Karte sagt weiter "Ausstehend", obwohl angenommen ist');
      expect(find.text(en('reqSentNote')), findsNothing);
      expect(find.text(en('reqAccepted').toUpperCase()), findsOneWidget);
      expect(find.text(en('reqAcceptedNote')), findsOneWidget);

      await tester.tap(chatOeffnen);
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text(en('sendReq').toUpperCase()), findsNothing,
          reason: 'der Knopf fuehrt nicht in den Chat');
      expect(st.offeneUnterhaltung, neu);
    });

    testWidgets('ABGELEHNT: dann steht nichts mehr aus', (tester) async {
      await zumHinzufuegen(tester);
      await sendeAnfrage(tester, neu);
      expect(ausstehend, findsOneWidget);
      await tester.runAsync(() => st.core.declineRequest(neu));
      await tester.pump(const Duration(milliseconds: 400));
      expect(ausstehend, findsNothing);
      expect(find.text(en('reqSentNote')), findsNothing);
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('AUF EINEM KLEINEN TELEFON MIT TASTATUR ist "Chat öffnen" '
        'zu erreichen', (tester) async {
      await zumHinzufuegen(tester);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 640);
      tester.view.viewInsets = const FakeViewPadding(bottom: 270);
      addTearDown(tester.view.reset);
      await tester.pump(const Duration(milliseconds: 400));
      await sendeAnfrage(tester, neu);
      await gegenseiteNimmtAn(tester);

      await tester.ensureVisible(chatOeffnen);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(chatOeffnen);
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 400));
      expect(st.offeneUnterhaltung, neu);
    });
  });

  test('KEIN TEXT VERSPRICHT, dass der Chat von selbst aufgeht', () {
    // Bis 21.12.2026 stand das an fuenf Stellen, und es stimmte nie.
    for (final (sprache, falsch) in [
      ('de', RegExp('Chat öffnet sich')),
      ('en', RegExp('chat (only )?opens', caseSensitive: false)),
    ]) {
      for (final k in const [
        'reqSentNote',
        'reqWaitsNote',
        'hilfe.finden.antwort',
        'hilfe.wartet.antwort',
        'leere_chatliste.schritt3_text',
      ]) {
        final text = textFuer(sprache, k);
        expect(text, isNot(k), reason: '$k fehlt in "$sprache"');
        expect(text, isNot(contains(falsch)), reason: '$sprache: $k');
      }
    }
  });

  // EINE BLOCKIERTE ID HEBT DIE BLOCKIERUNG NICHT STILL AUF. Ein
  // Einladungslink kann das Feld vorfuellen, auch einer, den die blockierte
  // Person selbst geschickt hat; bis 21.12.2026 hob "Anfrage senden" die
  // Blockierung dann ohne ein Wort auf.
  testWidgets('BLOCKIERTE ID: erst die Frage, Abbrechen laesst die Blockierung',
      (tester) async {
    await zumHinzufuegen(tester);
    await tester.runAsync(() async => st.blockiere(neu));
    await tester.pump();
    expect(st.istBlockiert(neu), isTrue);

    // Mit Strichen und gross geschrieben: dieselbe ID.
    final geschrieben = neu.toUpperCase().replaceAllMapped(
        RegExp(r'.{4}'), (m) => '${m[0]}-');
    await sendeAnfrage(tester, geschrieben);
    expect(find.byKey(const ValueKey('blockiert-hinzufuegen-frage')),
        findsOneWidget, reason: 'die Anfrage ging ohne Rueckfrage hinaus');
    expect(find.text(textFuer('en', 'blockieren.hinzufuegenText')),
        findsOneWidget);
    await tester.tap(find.text(textFuer('en', 'cancel')).last);
    await tester.runAsync(
        () async => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump(const Duration(milliseconds: 400));

    expect(st.istBlockiert(neu), isTrue,
        reason: 'Abbrechen hat die Blockierung aufgehoben');
    expect(find.text(en('reqSentNote')), findsNothing);

    // Jetzt wirklich: aufheben und senden.
    await sendeAnfrage(tester, neu);
    await tester.tap(
        find.byKey(const ValueKey('blockiert-hinzufuegen-bestaetigen')));
    await tester.runAsync(
        () async => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump(const Duration(milliseconds: 400));

    expect(st.istBlockiert(neu), isFalse);
    expect(find.text(en('reqSentNote')), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });
}
