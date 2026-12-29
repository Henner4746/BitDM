// kontaktweg_ui_test.dart — der Weg von der Anfrage bis zum ersten Haken, wie
// man ihn antippt.
//
// DIE LUECKEN (T07, G5, 22.12.2026): die eigene offene Anfrage war eine
// Sackgasse (nicht antippbar, nicht zurueckzuziehen, kein Datum), einen Namen
// gab es erst nach der Annahme, die Kopfzeile im Chat ging nur auf den
// Buchstaben auf, und einer verlorenen Nachricht sah man nichts an.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/freund_einladen.dart' show einladungsText;
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/home/einladen_blatt.dart';
import 'package:bitdm/texte/n_kontaktweg.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../support/zeichen_finder.dart';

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

/// Der Uebungskern, dazu eine eigene Anfrage, die niemand beantwortet (sonst
/// nimmt er nach 1,2 s von selbst an), und ein Verlauf nach Mass.
class Kern extends FakeMessengerCore {
  static const an = 'abcdefghijklmnopqrstuvwxyz0123456789';

  Contact? offen = Contact(
      id: an,
      addedAt: DateTime.now().toUtc().subtract(const Duration(days: 1)),
      state: ContactState.outgoingPending);
  List<Message> Function(String id)? verlauf;
  final entfernt = <String>[];

  /// ERST AB HIER VERBINDET ER. Die Tests starten den Zustand vorab in
  /// echter Zeit, und die App startet ihn danach noch einmal unter der
  /// Testuhr. Verbaende er sich beide Male, kaemen "online" und die fremde
  /// Anfrage doppelt, das zweite Mal nach der echten Uhr und damit mitten in
  /// irgendeinen Schritt.
  bool verbindet = false;

  @override
  Future<void> connect() async {
    if (verbindet) await super.connect();
  }

  /// Ab dann meldet er kein "online" mehr: nach dem gespielten Abbruch versucht
  /// es die App von selbst wieder.
  bool ohneNetz = false;

  @override
  Stream<ConnectionState> get connectionStateChanges => super
      .connectionStateChanges
      .where((c) => !ohneNetz || c != ConnectionState.online);

  @override
  Future<List<Contact>> getContacts() async =>
      [...await super.getContacts(), ?offen];

  @override
  Future<void> setzeSpitzname(String contactId, String? name) async {
    if (contactId != an || offen == null) {
      return super.setzeSpitzname(contactId, name);
    }
    offen = offen!.copyWith(displayName: Spitzname.bereinigt(name));
  }

  @override
  Future<void> removeContact(String contactId) async {
    entfernt.add(contactId);
    if (contactId == an) {
      offen = null;
      return;
    }
    return super.removeContact(contactId);
  }

  @override
  Future<List<Message>> getMessages(String contactId,
          {int limit = 50, DateTime? before}) async =>
      verlauf?.call(contactId) ??
      await super.getMessages(contactId, limit: limit, before: before);
}

void main() {
  late AppState st;
  late Kern kern;

  TestDefaultBinaryMessenger bote() =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  // DIE ECHTEN SCHRIFTEN. Ohne sie zeichnet flutter_test jedes Zeichen als
  // Quadrat, und ob bei doppelter Schrift etwas ueberlaeuft, waere geraten.
  setUpAll(() async {
    for (final (name, datei) in const [
      ('Doto', 'Doto.ttf'),
      ('Chivo Mono', 'ChivoMono.ttf'),
      ('BitDM Symbole', 'NotoSansSymbols2-BitDM.ttf'),
      ('BitDM Mathe', 'NotoSansMath-BitDM.ttf'),
    ]) {
      final daten = await File('assets/fonts/$datei').readAsBytes();
      await (FontLoader(name)..addFont(Future.value(ByteData.sublistView(daten))))
          .load();
    }
  });

  setUp(() {
    bote().setMockMethodCallHandler(
        const MethodChannel('bitdm/fenster'), (_) async => true);
    kern = Kern()..simulateExistingIdentity = true;
    st = AppState(kern)..funk = FunkAttrappe();
  });

  tearDown(() {
    bote().setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  String en(String k) => textFuer('en', k);

  Finder textEgalWie(String teil) => find.byWidgetPredicate((w) =>
      w is Text &&
      (w.data ?? w.textSpan?.toPlainText() ?? '')
          .toUpperCase()
          .contains(teil.toUpperCase()));

  Future<void> warte(WidgetTester tester, [int ms = 400]) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(Duration(milliseconds: ms ~/ 2));
    }
  }

  Future<void> starte(WidgetTester tester,
      {Size groesse = const Size(411, 891),
      double schrift = 1.0,
      String sprache = 'en'}) async {
    tester.view.physicalSize = groesse;
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = schrift;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.runAsync(() async {
      await st.boot();
      if (sprache != 'en') {
        await st.setzeEinstellungen(
            st.einstellungen.copyWith(sprache: sprache));
      }
    });
    kern.verbindet = true;
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
    // Die fremde Anfrage kommt beim Uebungskern kurz nach dem Verbinden und
    // ist das Letzte, was er von selbst tut.
    for (var i = 0; i < 400 && st.offeneAnfragen.isEmpty; i++) {
      await warte(tester, 100);
    }
    expect(st.offeneAnfragen, isNotEmpty);
    await warte(tester);
  }

  /// Holt eine Zeile der Chatliste ins Bild. Die Liste baut nur, was zu sehen
  /// ist, und bei grosser Schrift fuellt die fremde Anfrage den Bildschirm.
  Future<void> hole(WidgetTester tester, Finder f) async {
    if (f.evaluate().isEmpty) {
      await tester.scrollUntilVisible(f, 120,
          scrollable: find
              .descendant(
                  of: find.byType(ListView), matching: find.byType(Scrollable))
              .first);
    }
    await warte(tester);
  }

  Finder offeneZeile() => find.byKey(const ValueKey('eigene-anfrage-${Kern.an}'));

  Future<void> tippe(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(f);
    await warte(tester);
  }

  Future<void> zumBlatt(WidgetTester tester) async {
    await hole(tester, offeneZeile());
    await tippe(tester, offeneZeile());
    expect(find.byKey(const ValueKey('anfrage-blatt')), findsOneWidget,
        reason: 'die eigene Anfrage laesst sich nicht oeffnen');
  }

  group('eigene offene Anfrage', () {
    testWidgets('sagt, seit wann sie wartet', (tester) async {
      await starte(tester);
      await hole(tester, offeneZeile());
      expect(textEgalWie('since yesterday'), findsOneWidget);
    });

    testWidgets('NAME GEBEN im Blatt, und er steht in der Liste',
        (tester) async {
      await starte(tester);
      await zumBlatt(tester);
      await tippe(
          tester,
          find.descendant(
              of: find.byKey(const ValueKey('anfrage-blatt')),
              matching: textEgalWie('Add name')));
      await tester.enterText(
          find.byKey(const ValueKey('spitzname-feld')), 'Grandma Erna');
      await tester.pump();
      await tippe(tester, find.byKey(const ValueKey('spitzname-speichern')));
      expect(st.spitznameVon(Kern.an), 'Grandma Erna');
      expect(
          find.descendant(
              of: offeneZeile(), matching: find.text('Grandma Erna')),
          findsOneWidget);
    });

    testWidgets('ZURUECKZIEHEN fragt nach und nimmt sie weg', (tester) async {
      await starte(tester);
      await zumBlatt(tester);
      await tippe(tester, textEgalWie(en('n_kontaktweg.zurueckziehen')));
      expect(find.text(en('n_kontaktweg.zurueckziehenText')), findsOneWidget);

      // Abbrechen laesst sie stehen.
      await tippe(tester, find.text(en('cancel')).last);
      expect(kern.entfernt, isEmpty);
      expect(offeneZeile(), findsOneWidget);

      await zumBlatt(tester);
      await tippe(tester, textEgalWie(en('n_kontaktweg.zurueckziehen')));
      await tippe(tester, find.byKey(const ValueKey('anfrage-zurueckziehen-ja')));
      expect(kern.entfernt, [Kern.an]);
      expect(offeneZeile(), findsNothing);
    });

    testWidgets('IN DER ZWISCHENZEIT ANGENOMMEN: Zurueckziehen loescht keine '
        'Unterhaltung', (tester) async {
      await starte(tester);
      await zumBlatt(tester);
      await tippe(tester, textEgalWie(en('n_kontaktweg.zurueckziehen')));
      kern.offen = kern.offen!.copyWith(state: ContactState.active);
      await tester.runAsync(() => st.setzeSpitzname(Kern.an, null));
      await tippe(tester, find.byKey(const ValueKey('anfrage-zurueckziehen-ja')));
      expect(kern.entfernt, isEmpty);
    });

    testWidgets('DIE EINLADUNG NOCH EINMAL: am PC liegt sie in der Ablage',
        (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      final kopiert = <String>[];
      bote().setMockMethodCallHandler(SystemChannels.platform, (ruf) async {
        if (ruf.method == 'Clipboard.setData') {
          kopiert.add((ruf.arguments as Map)['text'] as String);
        }
        return null;
      });
      try {
        await starte(tester, groesse: const Size(1280, 800));
        await zumBlatt(tester);
        await tippe(tester, textEgalWie(en('n_kontaktweg.nochEinladen')));
        expect(find.byKey(const ValueKey('anfrage-blatt')), findsNothing,
            reason: 'die Meldung laege sonst hinter dem Blatt');
        // Dasselbe Blatt wie "Freund einladen": dort liegt der Knopf.
        expect(find.byType(EinladenBlatt), findsOneWidget);
        await tester.ensureVisible(find.byKey(const ValueKey('einladen-teilen')));
        await tippe(tester, find.byKey(const ValueKey('einladen-teilen')));
        expect(kopiert.single, einladungsText(st.meineAdresse, 'en'));
        // Die Meldung raeumt sich weg, bevor der Test endet.
        await tester.pump(const Duration(seconds: 6));
        await tester.pump(const Duration(seconds: 1));
      } finally {
        debugDefaultTargetPlatformOverride = null;
        bote().setMockMethodCallHandler(SystemChannels.platform, null);
      }
    });
  });

  testWidgets('OHNE NETZ steht nicht "Anfrage gesendet" da', (tester) async {
    await starte(tester);
    await tippe(tester, zeichen('+'));
    // Erst das "online" vom Start abwarten: kam es unter Last danach, war die
    // Verbindung wieder da, und der Satz, um den es geht, erschien nie.
    for (var i = 0; i < 100 && st.verbindung != ConnectionState.online; i++) {
      await warte(tester, 20);
    }
    expect(st.verbindung, ConnectionState.online);
    kern.ohneNetz = true;
    st.verbindung = ConnectionState.disconnected;
    await tester.enterText(
        find.byType(TextField).last, 'zyxwvutsrqponmlkjihgfedcba9876543210');
    await tester.pump();
    await tester.tap(find.text(en('sendReq').toUpperCase()));
    // Auf den Text warten und nicht auf die Uhr: der Rechner ist mal voll.
    for (var i = 0;
        i < 200 && find.text(en('n_kontaktweg.wartetAufNetz')).evaluate().isEmpty;
        i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 50)));
      // DIE TESTUHR KAUM WEITER: nach 1,2 s nimmt der Uebungskern an, und dann
      // steht hier nur noch "angenommen". Auf einem vollen Rechner war das
      // schneller als der Text, um den es geht.
      await tester.pump(const Duration(milliseconds: 5));
    }
    expect(find.text(en('n_kontaktweg.wartetAufNetz')), findsOneWidget);
    expect(find.text(en('reqSentNote')), findsNothing);

    // Verbunden: jetzt ist sie hinaus.
    st.verbindung = ConnectionState.online;
    await tester.runAsync(() => st.setzeSpitzname(Kern.an, null));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(en('n_kontaktweg.wartetAufNetz')), findsNothing);
    expect(find.text(en('reqSentNote')), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  group('Name', () {
    testWidgets('BEIM HINZUFUEGEN gleich mitgeben', (tester) async {
      const neu = 'zyxwvutsrqponmlkjihgfedcba9876543210';
      await starte(tester);
      await tippe(tester, zeichen('+'));
      expect(find.byKey(const ValueKey('neuer-name')), findsNothing,
          reason: 'ohne ID gibt es noch niemanden zu benennen');
      await tester.enterText(find.byType(TextField).last, neu);
      await tester.pump();
      await tester.enterText(
          find.byKey(const ValueKey('neuer-name')), '  Uncle   Karl ');
      await tester.pump();
      await tippe(tester, find.text(en('sendReq').toUpperCase()));
      expect(st.spitznameVon(neu), 'Uncle Karl');
      expect(find.textContaining('Uncle Karl'), findsOneWidget,
          reason: 'die Karte nennt ihn, und das Feld ist wieder leer');
      // Der Uebungskern nimmt nach 1,2 s an.
      await tester.pump(const Duration(seconds: 2));
      await warte(tester);
      expect(st.spitznameVon(neu), 'Uncle Karl');
    });

    test('ein alter Name bleibt, wenn man noch einmal hinzufuegt', () async {
      await st.boot();
      final id = st.aktiveKontakte.first.id;
      await st.setzeSpitzname(id, 'Alt');
      await st.kontaktHinzufuegen(id, name: 'Neu');
      expect(st.spitznameVon(id), 'Alt');
      final ohne = st.aktiveKontakte.last.id;
      await st.kontaktHinzufuegen(ohne, name: '   ');
      expect(st.spitznameVon(ohne), isNull);
    });

    testWidgets('AN DER FREMDEN ANFRAGE, vor dem Annehmen', (tester) async {
      await starte(tester);
      final id = st.offeneAnfragen.single.id;
      await tippe(tester, find.byKey(ValueKey('anfrage-name-$id')));
      await tester.enterText(
          find.byKey(const ValueKey('spitzname-feld')), 'Carol');
      await tester.pump();
      await tippe(tester, find.byKey(const ValueKey('spitzname-speichern')));
      expect(find.text('Carol'), findsOneWidget);
      await tester.runAsync(() => st.anfrageAnnehmen(id));
      await warte(tester);
      expect(st.spitznameVon(id), 'Carol',
          reason: 'beim Annehmen ging der Name verloren');
    });
  });

  group('Ablehnen', () {
    Message von(String id, {required bool ich}) => Message(
        id: ich ? 'm-ich' : 'm-er',
        chatId: id,
        senderId: ich ? kern.myId : id,
        text: 'Bis Sonntag',
        timestamp: DateTime.now().toUtc(),
        isMine: ich,
        status: MessageStatus.delivered);

    testWidgets('MIT EINEM GESPRAECH DAHINTER fragt es erst nach', (tester) async {
      await starte(tester);
      final id = st.offeneAnfragen.single.id;
      kern.verlauf = (x) => [if (x == id) von(id, ich: true)];
      await tippe(tester, find.text(en('decline').toUpperCase()));
      expect(find.byKey(const ValueKey('ablehnen-frage')), findsOneWidget,
          reason: 'ein Tipp loeschte den ganzen Verlauf');
      await tippe(tester, find.text(en('cancel')));
      expect(st.offeneAnfragen, hasLength(1));

      await tippe(tester, find.text(en('decline').toUpperCase()));
      await tippe(tester, find.byKey(const ValueKey('ablehnen-frage-ja')));
      expect(st.offeneAnfragen, isEmpty);
    });

    testWidgets('EIN FREMDER, der nur vorweg schrieb: ohne Umweg', (tester) async {
      await starte(tester);
      final id = st.offeneAnfragen.single.id;
      kern.verlauf = (x) => [if (x == id) von(id, ich: false)];
      await tippe(tester, find.text(en('decline').toUpperCase()));
      expect(find.byKey(const ValueKey('ablehnen-frage')), findsNothing);
      expect(st.offeneAnfragen, isEmpty);
    });
  });

  testWidgets('DIE KOPFZEILE geht auch neben dem Namen auf', (tester) async {
    await starte(tester);
    await tippe(tester, textEgalWie('2L-X').first);
    expect(kopfDetails, findsWidgets);
    // Rechts neben "DETAILS": dort steht nichts, und dort tippt der Daumen.
    final details = tester.getRect(kopfDetails.first);
    // In "Material" steht dort das "i", und daneben ist der Rand.
    await tester.tapAt(inMaterial ? details.center : Offset(details.right + 60, details.center.dy));
    await warte(tester, 600);
    expect(find.byKey(const ValueKey('spitzname-bereich')), findsOneWidget,
        reason: 'das Kontaktblatt ging nicht auf');
  });

  group('nicht bestaetigt', () {
    testWidgets('steht unter der Nachricht', (tester) async {
      kern.verlauf = (id) => [
            Message(
                id: 'weg',
                chatId: id,
                senderId: 'ich',
                text: 'Bist du da?',
                isMine: true,
                timestamp:
                    DateTime.now().toUtc().subtract(const Duration(days: 2)),
                status: MessageStatus.sent),
          ];
      await starte(tester);
      await tippe(tester, textEgalWie('2L-X').first);
      expect(find.byKey(const ValueKey('zustellhinweis-weg')), findsOneWidget);
      expect(find.text(en('n_kontaktweg.nochNicht')), findsOneWidget);
    });

    testWidgets('IN DEN NOTIZEN NIE: dort gibt es keinen Empfaenger',
        (tester) async {
      kern.verlauf = (id) => [
            Message(
                id: 'notiz',
                chatId: id,
                senderId: id,
                text: 'Milch kaufen',
                isMine: true,
                timestamp:
                    DateTime.now().toUtc().subtract(const Duration(days: 2)),
                status: MessageStatus.sent),
          ];
      await starte(tester);
      await tippe(tester, textEgalWie(en('notes')).first);
      expect(textEgalWie('Milch kaufen'), findsWidgets);
      expect(find.byKey(const ValueKey('zustellhinweis-notiz')), findsNothing);
    });
  });

  test('ueber eine Absage steht nirgends etwas', () {
    for (final texte in texteKontaktweg.values) {
      for (final e in texte.entries) {
        // Die Rueckfrage beim EIGENEN Ablehnen verraet niemandem etwas.
        if (e.key.startsWith('n_kontaktweg.ablehnen')) continue;
        expect(e.value.toLowerCase(),
            isNot(anyOf(contains('ablehn'), contains('abgelehnt'), contains('declin'))),
            reason: e.key);
      }
    }
  });

  group('passt auf jeden Bildschirm', () {
    for (final groesse in const [Size(360, 640), Size(411, 891), Size(1280, 800)]) {
      for (final schrift in [1.0, 1.5, 2.0]) {
        for (final sprache in ['de', 'en']) {
          testWidgets('${groesse.width.round()}x${groesse.height.round()}, '
              'Schrift $schrift, $sprache', (tester) async {
            debugDefaultTargetPlatformOverride =
                groesse.width > 1000 ? TargetPlatform.windows : null;
            try {
              // Ueberlaeufe wirft Flutter im Test als Fehler; es genuegt, die
              // Bildschirme zu zeigen.
              kern.offen = kern.offen!
                  .copyWith(displayName: 'Grossmutter Ernestine aus Oberammergau');
              kern.verlauf = (id) => [
                    Message(
                        id: 'weg',
                        chatId: id,
                        senderId: 'ich',
                        text: 'Bist du da?',
                        isMine: true,
                        timestamp: DateTime.now()
                            .toUtc()
                            .subtract(const Duration(days: 2)),
                        status: MessageStatus.sent),
                    Message(
                        id: 'da',
                        chatId: id,
                        senderId: 'ich',
                        text: 'Hallo?',
                        isMine: true,
                        timestamp: DateTime.now().toUtc(),
                        status: MessageStatus.delivered),
                  ];
              await starte(tester,
                  groesse: groesse, schrift: schrift, sprache: sprache);
              await hole(tester, offeneZeile());
              expect(textEgalWie(sprache == 'de' ? 'Wartet seit' : 'since yesterday'),
                  findsOneWidget);
              await zumBlatt(tester);
              await tippe(tester,
                  textEgalWie(textFuer(sprache, 'n_kontaktweg.zurueckziehen')));
              await tippe(tester, find.text(textFuer(sprache, 'cancel')).last);

              await tippe(tester, zeichen('+'));
              await tester.enterText(find.byType(TextField).last, Kern.an);
              await warte(tester);
              await tester
                  .ensureVisible(find.byKey(const ValueKey('neuer-name')));
              await warte(tester);
              expect(find.byKey(const ValueKey('neuer-name')), findsOneWidget);

              if (zeichen('‹').evaluate().isNotEmpty) {
                await tippe(tester, zeichen('‹').first);
              }
              await hole(tester, textEgalWie('2L-X'));
              await tippe(tester, textEgalWie('2L-X').first);
              expect(find.text(textFuer(sprache, 'n_kontaktweg.uebersprungen')),
                  findsOneWidget);
            } finally {
              debugDefaultTargetPlatformOverride = null;
            }
          });
        }
      }
    }
  });
}
