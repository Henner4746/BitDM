// n_wallet_test.dart — die Wallet in der Oberflaeche: nicht zweimal zahlen,
// nichts Getipptes verlieren, sagen, was aus dem Geld wurde (Nachttest vom
// 22.12.2026, t03 Funde 1, 2, 5, 8, 10, 11, 17, 19).
//
// Regtest und Attrappen, nie ein echtes Netz.

import 'dart:async';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/wallet/adresse.dart';
import 'package:bitdm/core/wallet/esplora.dart';
import 'package:bitdm/core/wallet/wallet.dart';
import 'package:bitdm/core/wallet/wallet_ablage.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/echte_schriften.dart';
import '../support/esplora_attrappe.dart';
import '../support/zeichen_finder.dart';

const _ziel = 'bcrt1q6rz28mcfaxtmd6v789l9rrlrusdprr9pz3cppk';

class _Netz extends EsploraAttrappe {
  _Netz() {
    echo = true;
  }

  /// Was "senden" tut, statt zu antworten.
  Object? sendeFehler;
  Completer<void>? halt;
  Object? abfrageFehler;
  int abfragen = 0;

  @override
  Future<int> anzahlTransaktionen(String a) async {
    abfragen++;
    if (abfrageFehler != null) throw abfrageFehler!;
    return super.anzahlTransaktionen(a);
  }

  @override
  Future<String> senden(String roh) async {
    gesendet.add(roh);
    if (halt != null) await halt!.future;
    if (sendeFehler != null) throw sendeFehler!;
    return txidAusRoh(roh);
  }
}

/// Ein Schluesselspeicher, der beim Loeschen nicht antwortet.
class _FesteAblage extends SpeicherWalletAblage {
  bool klemmt = true;

  @override
  Future<void> loesche() async {
    if (klemmt) throw StateError('klemmt');
    await super.loesche();
  }
}

void main() {
  setUpAll(ladeAppSchriften);

  late AppState st;
  late FakeMessengerCore kern;
  late _Netz netz;
  var sprache = 'de';
  String t(String k) => textFuer(sprache, k);

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    sprache = 'de';
    kern = FakeMessengerCore()..simulateExistingIdentity = true;
    netz = _Netz();
    st = AppState(kern)
      ..walletAblage = SpeicherWalletAblage()
      ..walletZugang = ((_) => netz);
  });

  tearDown(() {
    st.dispose();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
  });

  Future<void> warte(WidgetTester tester, [int runden = 4]) async {
    for (var i = 0; i < runden; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  /// Nicht in runAsync: die Vermerke haengen an der Uhr des Tests.
  Future<void> frage(WidgetTester tester) async {
    unawaited(st.aktualisiereWallet());
    await warte(tester);
  }

  Finder k(String s) => find.byKey(ValueKey(s));

  Future<void> tippe(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pump();
    await tester.tap(f);
    await warte(tester);
  }

  Future<void> starte(WidgetTester tester, {bool wallet = true}) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(800, 1400);
    tester.platformDispatcher.localeTestValue = Locale(sprache);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
    if (!wallet) return;
    await tester.runAsync(() async {
      await st.legeWalletAn(BitcoinNetz.regtest);
      final a0 = st.wallet!.adresse(0, 0);
      netz.anzahl[a0] = 1;
      netz.muenzen[a0] = [
        for (var i = 1; i < 5; i++) Utxo('$i$i' * 32, 0, 25000000, true),
      ];
      await st.aktualisiereWallet();
    });
  }

  String chat() => st.aktiveKontakte.firstWhere((c) => c.id.endsWith('q2lx')).id;

  Future<Message> anfrageImChat(WidgetTester tester) async {
    await tester.tap(
        find.byWidgetPredicate((x) => x is Text && (x.data ?? '').contains('2L-X')).first,
        warnIfMissed: false);
    await warte(tester);
    final m = kern.simuliereZahlungsanfrage(
        chat(),
        Zahlungsanfrage.pruefe(Waehrung.bitcoin, _ziel, betragEingabe: '0.001', testnetz: 'regtest')
            .anfrage!);
    await warte(tester);
    return m;
  }

  Future<void> bezahle(WidgetTester tester, Message m) async {
    await tippe(tester, k('zahlung-wallet-${m.id}'));
    await tippe(tester, k('wallet-jetzt-senden'));
  }

  String text(WidgetTester tester, String key) => tester.widget<Text>(k(key)).data!;

  Future<void> oeffneWallet(WidgetTester tester) async {
    await tester.tap(find.text(t('navSet').toUpperCase()).last);
    await warte(tester);
    await tippe(tester, k('wallet-zeile'));
  }

  group('Fund 1: eine Anfrage zahlt man einmal', () {
    testWidgets('bezahlt: die Karte sagt es, noch einmal nur nach Rueckfrage', (tester) async {
      await starte(tester);
      final m = await anfrageImChat(tester);
      expect(k('zahlung-bezahlt-${m.id}'), findsNothing);
      await bezahle(tester, m);
      expect(k('wallet-ergebnis-gesendet'), findsOneWidget, reason: 'das Ergebnis bleibt stehen');
      expect(find.text(t('wpTitle')), findsNothing, reason: '"senden?" fragt niemand mehr');
      await warte(tester, 12);
      expect(k('wallet-ergebnis-gesendet'), findsOneWidget);
      await tippe(tester, k('wallet-ergebnis-zu'));
      expect(text(tester, 'zahlung-bezahlt-${m.id}'), startsWith('✓ Bezahlt am '));

      // Beide Wege fragen jetzt nach — auch der ueber eine fremde Wallet.
      for (final weg in ['zahlung-wallet-${m.id}', 'zahlung-bezahlen-${m.id}']) {
        await tippe(tester, k(weg));
        expect(k('zahlung-schon-bezahlt'), findsOneWidget, reason: weg);
        expect(k('wallet-frage-ziel'), findsNothing);
        expect(k('zahlung-frage-ziel'), findsNothing);
        await tippe(tester, k('zahlung-nicht-nochmal'));
      }
      expect(netz.gesendet, hasLength(1));

      // Wer es ausdruecklich will, kann.
      await tippe(tester, k('zahlung-wallet-${m.id}'));
      await tippe(tester, k('zahlung-trotzdem'));
      await tippe(tester, k('wallet-jetzt-senden'));
      expect(netz.gesendet, hasLength(2));
      expect(netz.gesendet.toSet(), hasLength(2));
      await tippe(tester, k('wallet-ergebnis-zu'));
    });

    testWidgets('auch nach einem Neustart und wenn der Beleg geloescht ist', (tester) async {
      await starte(tester);
      final m = await anfrageImChat(tester);
      await bezahle(tester, m);
      await tippe(tester, k('wallet-ergebnis-zu'));
      final beleg = st.verlaufVon(chat()).last;
      expect(beleg.kind, MessageKind.zahlungsbeleg);
      unawaited(kern.loescheFuerMich(chat(), beleg.id));
      await warte(tester);

      final neu = AppState(kern)..walletAblage = SpeicherWalletAblage();
      addTearDown(neu.dispose);
      unawaited(neu.ladeWallet());
      await warte(tester);
      final b = neu.bezahltStand(chat(), m.id)!;
      expect([b.sicher, b.sat], [true, 100000]);
    });

    testWidgets('ein Beleg vom Zweitgeraet zaehlt, ein fremder in der Gruppe nicht',
        (tester) async {
      await starte(tester);
      final m = await anfrageImChat(tester);
      String beleg(String tx) => Zahlungsbeleg.baue(
              adresse: _ziel, sat: 100000, txid: tx * 32, testnetz: 'regtest', anfrage: m.id)!
          .alsJson();
      kern.simuliereNachricht(Message(id: 'f1', chatId: chat(), senderId: chat(), text: beleg('ab'),
          isMine: false, timestamp: DateTime.now().toUtc(), kind: MessageKind.zahlungsbeleg));
      await warte(tester);
      expect(k('zahlung-bezahlt-${m.id}'), findsNothing);

      // DAS FENSTER IST SCHON OFFEN, als der Beleg vom anderen Geraet kommt.
      await tippe(tester, k('zahlung-wallet-${m.id}'));
      kern.simuliereNachricht(Message(id: 'e1', chatId: chat(), senderId: st.meineAdresse,
          text: beleg('cd'), isMine: true, timestamp: DateTime.now().toUtc(),
          kind: MessageKind.zahlungsbeleg));
      await warte(tester);
      expect(k('zahlung-bezahlt-${m.id}'), findsOneWidget);
      await tippe(tester, k('wallet-jetzt-senden'));
      expect(netz.gesendet, isEmpty);
      expect(text(tester, 'wallet-frage-fehler'), contains('Bezahlt am'));
      expect(tester.widget<TextButton>(k('wallet-jetzt-senden')).onPressed, isNull);
    });

    testWidgets('Doppeltipp auf "Jetzt senden": eine Zahlung', (tester) async {
      await starte(tester);
      final m = await anfrageImChat(tester);
      netz.halt = Completer<void>();
      await tippe(tester, k('zahlung-wallet-${m.id}'));
      await tester.ensureVisible(k('wallet-jetzt-senden'));
      await tester.tap(k('wallet-jetzt-senden'));
      await tester.tap(k('wallet-jetzt-senden'), warnIfMissed: false);
      await warte(tester);
      expect(k('wallet-ergebnis-sendet'), findsOneWidget, reason: '"Wird gesendet …"');
      // Zurueck schliesst jetzt nicht.
      await tester.binding.handlePopRoute();
      await warte(tester);
      expect(k('wallet-ergebnis-sendet'), findsOneWidget);
      netz.halt!.complete();
      await warte(tester);
      expect(k('wallet-ergebnis-gesendet'), findsOneWidget);
      expect(netz.gesendet, hasLength(1));
      await tippe(tester, k('wallet-ergebnis-zu'));
    });
  });

  group('Fund 11: was aus der Zahlung wurde', () {
    testWidgets('abgelehnt: bleibt stehen, sagt den Grund, danach geht es weiter', (tester) async {
      await starte(tester);
      final m = await anfrageImChat(tester);
      netz.sendeFehler = const EsploraFehler(
          'sendrawtransaction RPC error: {"code":-26,"message":"min relay fee not met, 0 < 141"}', 400);
      await bezahle(tester, m);
      await warte(tester, 12);
      final f = text(tester, 'wallet-frage-fehler');
      expect(f, contains('Es wurde nichts gesendet'));
      expect(f, contains('Gebühr ist zu niedrig'));
      expect(f, isNot(contains('Esplora')));
      expect(k('zahlung-bezahlt-${m.id}'), findsNothing);
      netz.sendeFehler = null;
      await tippe(tester, k('wallet-jetzt-senden'));
      expect(k('wallet-ergebnis-gesendet'), findsOneWidget);
      await tippe(tester, k('wallet-ergebnis-zu'));
    });

    testWidgets('keine Antwort: UNKLAR, uebersteht den Neustart, und nur dieselbe noch einmal',
        (tester) async {
      await starte(tester);
      final m = await anfrageImChat(tester);
      netz.sendeFehler = TimeoutException('30 s');
      await bezahle(tester, m);
      expect(k('wallet-ergebnis-unklar'), findsOneWidget);
      expect(find.textContaining('nichts gesendet'), findsNothing);
      await tippe(tester, k('wallet-ergebnis-zu'));
      expect(text(tester, 'zahlung-bezahlt-${m.id}'), startsWith('Vielleicht schon bezahlt'));

      final neu = AppState(kern)..walletAblage = SpeicherWalletAblage();
      addTearDown(neu.dispose);
      unawaited(neu.ladeWallet());
      await warte(tester);
      expect(neu.bezahltStand(chat(), m.id)!.sicher, isFalse);

      // Dieselbe noch einmal: gleiche Bytes, also nie doppelt.
      await tippe(tester, k('zahlung-wallet-${m.id}'));
      expect(k('zahlung-schon-bezahlt'), findsOneWidget);
      await tippe(tester, k('zahlung-dieselbe'));
      netz.sendeFehler = null;
      await tippe(tester, k('wallet-dieselbe'));
      expect(k('wallet-ergebnis-gesendet'), findsOneWidget);
      expect(netz.gesendet, hasLength(2));
      expect(netz.gesendet.toSet(), hasLength(1));
      await tippe(tester, k('wallet-ergebnis-zu'));
      expect(text(tester, 'zahlung-bezahlt-${m.id}'), startsWith('✓ Bezahlt am '));
      expect(st.verlaufVon(chat()).last.kind, MessageKind.zahlungsbeleg);
    });

    testWidgets('kam sie doch an, loest es sich beim Oeffnen der Wallet auf, mit EINEM Beleg',
        (tester) async {
      await starte(tester);
      final m = await anfrageImChat(tester);
      netz.sendeFehler = TimeoutException('30 s');
      await bezahle(tester, m);
      await tippe(tester, k('wallet-ergebnis-zu'));
      final txid = st.unklareZahlungen.single.txid;
      netz.txs[txid] = {'txid': txid};
      await frage(tester);
      await frage(tester);
      expect(st.unklareZahlungen, isEmpty);
      expect(st.bezahltStand(chat(), m.id)!.sicher, isTrue);
      expect(st.verlaufVon(chat()).where((x) => x.kind == MessageKind.zahlungsbeleg), hasLength(1));
    });

    testWidgets('scheitert nur der Beleg, ist die Zahlung trotzdem gesendet', (tester) async {
      await starte(tester);
      final z = st.wallet!.baue(ziel: _ziel, betrag: 100000, satProVbyte: 2);
      String? txid;
      // Diesen Chat gibt es nicht: der Beleg wirft.
      unawaited(st
          .sendeAusWallet(z, chatId: 'weg', zielAdresse: _ziel, anfrageId: 'a1')
          .then((t) => txid = t));
      await warte(tester);
      expect(txid, z.txid);
      expect(st.bezahltStand('weg', 'a1')!.sicher, isTrue);
      await warte(tester);
    });

    testWidgets('steht sie schon unklar da, heisst es nie "nichts gesendet"', (tester) async {
      await starte(tester);
      final m = await anfrageImChat(tester);
      netz.sendeFehler = TimeoutException('30 s');
      await bezahle(tester, m);
      await tippe(tester, k('wallet-ergebnis-zu'));
      // "Trotzdem noch einmal": gleiche Muenzen, gleicher Betrag, also Byte
      // fuer Byte DIESELBE Zahlung. Dieser Versuch kommt nicht einmal zum
      // Server; was aus dem ersten wurde, weiss trotzdem niemand.
      await tippe(tester, k('zahlung-wallet-${m.id}'));
      await tippe(tester, k('zahlung-trotzdem'));
      netz.sendeFehler = const EsploraUnerreichbar('zu');
      await tippe(tester, k('wallet-jetzt-senden'));
      expect(netz.gesendet.toSet(), hasLength(1));
      expect(find.textContaining('nichts gesendet'), findsNothing);
      expect(k('wallet-ergebnis-unklar'), findsOneWidget);
      expect(st.unklareZahlungen, hasLength(1));
      await tippe(tester, k('wallet-ergebnis-zu'));
    });

    testWidgets('anders bezahlt: "dieselbe noch einmal" zahlte jetzt doppelt', (tester) async {
      await starte(tester);
      final m = await anfrageImChat(tester);
      netz.sendeFehler = TimeoutException('30 s');
      await bezahle(tester, m);
      await tippe(tester, k('wallet-ergebnis-zu'));
      // Bezahlt hat inzwischen das andere Geraet, mit anderen Muenzen.
      kern.simuliereNachricht(Message(id: 'e2', chatId: chat(), senderId: st.meineAdresse,
          text: Zahlungsbeleg.baue(adresse: _ziel, sat: 100000, txid: 'cd' * 32,
              testnetz: 'regtest', anfrage: m.id)!.alsJson(),
          isMine: true, timestamp: DateTime.now().toUtc(), kind: MessageKind.zahlungsbeleg));
      await warte(tester);
      await tippe(tester, k('zahlung-wallet-${m.id}'));
      expect(find.text(t('n_wallet.nochmalTitel')), findsOneWidget);
      expect(k('zahlung-dieselbe'), findsNothing);
      await tippe(tester, k('zahlung-nicht-nochmal'));
    });

    testWidgets('von der Wallet-Seite aus: unklar steht oben und laesst sich entfernen',
        (tester) async {
      await starte(tester);
      await oeffneWallet(tester);
      await tester.enterText(k('wallet-senden-ziel'), _ziel);
      await tester.enterText(k('wallet-senden-betrag'), '0,001');
      netz.sendeFehler = TimeoutException('30 s');
      await tippe(tester, find.text(t('walletPrepare').toUpperCase()));
      await tippe(tester, k('wallet-jetzt-senden'));
      await tippe(tester, k('wallet-ergebnis-zu'));
      final v = st.unklareZahlungen.single;
      expect(k('wallet-unklar-${v.txid}'), findsOneWidget);
      expect(tester.widget<TextField>(k('wallet-senden-betrag')).controller!.text, isEmpty,
          reason: 'die ausgefuellten Felder luden zum zweiten Senden ein');
      await tippe(tester, k('wallet-unklar-vergessen-${v.txid}'));
      await tippe(tester, k('wallet-unklar-vergessen-ja'));
      expect(k('wallet-unklar-${v.txid}'), findsNothing);
    });
  });

  group('Fund 5: nichts Getipptes geht verloren', () {
    Future<void> nachricht(WidgetTester tester, String id) async {
      kern.simuliereNachricht(Message(id: id, chatId: chat(), senderId: chat(), text: 'Hallo',
          isMine: false, timestamp: DateTime.now().toUtc()));
      await warte(tester);
    }

    String feld(WidgetTester tester, String key) =>
        tester.widget<TextField>(k(key)).controller!.text;

    testWidgets('Adresse und Betrag beim Senden', (tester) async {
      await starte(tester);
      await oeffneWallet(tester);
      await tester.enterText(k('wallet-senden-ziel'), _ziel);
      await tester.enterText(k('wallet-senden-betrag'), '0,002');
      await nachricht(tester, 'n1');
      netz.abfrageFehler = const EsploraFehler('<html>', 429);
      await frage(tester); // eine Zeile mehr darueber
      expect([feld(tester, 'wallet-senden-ziel'), feld(tester, 'wallet-senden-betrag')],
          [_ziel, '0,002']);
    });

    testWidgets('Server, Netz und Woerter beim Anlegen', (tester) async {
      await starte(tester, wallet: false);
      await oeffneWallet(tester);
      await tippe(tester, k('wallet-wahl-regtest'));
      await tester.enterText(k('wallet-server'), 'http://10.0.0.5:3002');
      await tester.enterText(k('wallet-einspielen-woerter'), 'abandon ability');
      await nachricht(tester, 'n2');
      expect(feld(tester, 'wallet-server'), 'http://10.0.0.5:3002');
      expect(feld(tester, 'wallet-einspielen-woerter'), 'abandon ability');
      expect(tester.widget<ChoiceChip>(k('wallet-wahl-regtest')).selected, isTrue);
    });
  });

  testWidgets('Anfrage ohne Betrag: quer mit Tastatur sichtbar, Unsinn wird genannt', (tester) async {
    await starte(tester);
    await anfrageImChat(tester);
    final m = kern.simuliereZahlungsanfrage(chat(),
        Zahlungsanfrage.pruefe(Waehrung.bitcoin, _ziel, testnetz: 'regtest').anfrage!);
    await warte(tester);
    await tippe(tester, k('zahlung-wallet-${m.id}'));
    tester.view.physicalSize = const Size(800, 360);
    tester.view.viewInsets = const FakeViewPadding(bottom: 180);
    await warte(tester);
    expect(tester.takeException(), isNull);
    for (final f in ['wallet-betrag-frage', 'wallet-betrag-weiter']) {
      expect(tester.getRect(k(f)).bottom, lessThanOrEqualTo(180), reason: f);
    }

    await tester.enterText(k('wallet-betrag-frage'), 'viel');
    await tippe(tester, k('wallet-betrag-weiter'));
    expect(find.text(t('payErr_betrag')), findsOneWidget);
    expect(netz.gesendet, isEmpty);

    await tester.enterText(k('wallet-betrag-frage'), '0,002');
    await tippe(tester, k('wallet-betrag-weiter'));
    tester.view.viewInsets = FakeViewPadding.zero;
    tester.view.physicalSize = const Size(800, 1400);
    await warte(tester);
    expect(text(tester, 'wallet-frage-betrag'), '0,002 BTC');
    expect(netz.gesendet, isEmpty, reason: 'erst nach "Jetzt senden"');
  });

  testWidgets('MAINNET OHNE HAEKCHEN: beide Knoepfe sehen gesperrt aus', (tester) async {
    await starte(tester, wallet: false);
    await oeffneWallet(tester);
    Color farbe(String knopf) =>
        tester.widget<Text>(find.text(t(knopf).toUpperCase())).style!.color!;
    final frei = farbe('walletCreate');
    expect(farbe('walletRestore'), frei);
    await tippe(tester, k('wallet-wahl-${BitcoinNetz.mainnet.code}'));
    for (final knopf in ['walletCreate', 'walletRestore']) {
      expect(farbe(knopf), isNot(frei), reason: '$knopf sah benutzbar aus und tat nichts');
    }
    await tippe(tester, k('wallet-mainnet-ok'));
    expect(farbe('walletCreate'), frei);
    expect(farbe('walletRestore'), frei);
    expect(st.wallet, isNull);
  });

  testWidgets('SERVER OHNE HTTPS: der Satz steht am Serverfeld und geht beim Tippen weg', (tester) async {
    await starte(tester, wallet: false);
    await oeffneWallet(tester);
    // Ein kleines Telefon: vom unteren Knopf aus liegt das Feld ausserhalb.
    tester.view.physicalSize = const Size(360, 330);
    await warte(tester);
    final satz = k('wallet-server-taugt-nicht'), server = k('wallet-server');
    await tester.enterText(server, 'http://beispiel.test/api');
    for (final knopf in ['walletCreate', 'walletRestore']) {
      await tippe(tester, find.text(t(knopf).toUpperCase()));
      expect(text(tester, 'wallet-server-taugt-nicht'), t('walletServerHttps'));
      expect(k('wallet-fehler'), findsNothing);
      expect(tester.getRect(satz).top, greaterThanOrEqualTo(tester.getRect(server).bottom - 1));
      expect(tester.getRect(satz).bottom,
          lessThanOrEqualTo(tester.getRect(find.text(t('walletCreate').toUpperCase())).top));
      expect(server.hitTestable(), findsOneWidget, reason: 'das Feld lag nach $knopf ausserhalb');
    }
    await tester.enterText(server, 'https://beispiel.test/api');
    await warte(tester);
    expect(satz, findsNothing);
    expect(st.wallet, isNull);
  });

  testWidgets('Fund 8: falsche Woerter bleiben stehen, das falsche wird genannt', (tester) async {
    await starte(tester, wallet: false);
    await oeffneWallet(tester);
    final knopf = find.text(t('walletRestore').toUpperCase());
    const falsch = 'legal winer thank year wave sausage worth useful legal winner thank yellow';
    await tester.enterText(k('wallet-einspielen-woerter'), falsch);
    await tippe(tester, knopf);
    expect(text(tester, 'wallet-fehler'), allOf(contains('Wort 2'), contains('„winer“')));
    expect(tester.widget<TextField>(k('wallet-einspielen-woerter')).controller!.text, falsch);

    await tester.enterText(k('wallet-einspielen-woerter'), 'abandon abandon ability');
    await tippe(tester, knopf);
    expect(text(tester, 'wallet-fehler'), contains('Anzahl der Wörter: 3.'));
    expect(st.wallet, isNull);

    await tester.enterText(k('wallet-einspielen-woerter'), 'abandon');
    await tippe(tester, knopf);
    expect(text(tester, 'wallet-fehler'), contains('Anzahl der Wörter: 1.'));

    await tester.enterText(k('wallet-einspielen-woerter'), falsch.replaceFirst('winer', 'winner'));
    await tippe(tester, knopf);
    expect(st.wallet, isNotNull);
  });

  testWidgets('"Neue Wallet anlegen" doppelt getippt ergibt eine', (tester) async {
    await starte(tester, wallet: false);
    await oeffneWallet(tester);
    final knopf = find.text(t('walletCreate').toUpperCase());
    await tester.ensureVisible(knopf);
    await tester.pump();
    await tester.tap(knopf);
    await tester.tap(knopf, warnIfMissed: false);
    await warte(tester);
    expect(find.text(t('walletWordsTitle')), findsOneWidget);
    final gezeigt = [
      for (final x in tester.widgetList<Text>(find.byType(Text)))
        if (RegExp(r'^\d+\. [a-z]+$').hasMatch(x.data ?? '')) x.data!.split(' ').last,
    ];
    expect(gezeigt, st.walletWoerter);
    await tippe(tester, find.text(t('walletWordsDone')));
    expect(find.text(t('walletWordsTitle')), findsNothing);
  });

  testWidgets('Fund 10: beim Oeffnen steht der neue Stand da', (tester) async {
    await starte(tester);
    await oeffneWallet(tester);
    expect(text(tester, 'wallet-guthaben'), '1 BTC');
    await tester.binding.handlePopRoute();
    await warte(tester);
    netz.muenzen[st.wallet!.adresse(0, 0)]!.add(Utxo('99' * 32, 0, 50000000, true));
    await tippe(tester, k('wallet-zeile'));
    expect(text(tester, 'wallet-guthaben'), '1,5 BTC');
  });

  testWidgets('Fund 10: auch vor dem Bezahlen im Chat wird ein alter Stand neu geholt',
      (tester) async {
    await starte(tester);
    final m = await anfrageImChat(tester);
    // Vor einer Stunde war die Wallet leer; das Geld kam erst danach.
    final s = st.walletStand!;
    st.walletStand = WalletStand(bestaetigt: 0, unbestaetigt: 0,
        empfangsAdresse: s.empfangsAdresse, wechselAdresse: s.wechselAdresse,
        muenzen: const [], verlauf: const [],
        zeit: s.zeit.subtract(const Duration(hours: 1)));
    final vorher = netz.abfragen;
    await tippe(tester, k('zahlung-wallet-${m.id}'));
    expect(netz.abfragen, greaterThan(vorher));
    expect(st.walletStand!.bestaetigt, 100000000);
    expect(tester.widget<TextButton>(k('wallet-jetzt-senden')).onPressed, isNotNull);
  });

  testWidgets('Fund 2: bei 429 ein Satz statt HTML, und ein anderer Server nur auf Wunsch',
      (tester) async {
    await starte(tester, wallet: false);
    netz.abfrageFehler = const EsploraFehler('<html><title>429 Too Many Requests</title></html>', 429);
    await tester.runAsync(() => st.legeWalletAn(BitcoinNetz.signet));
    await oeffneWallet(tester);
    expect(text(tester, 'wallet-netz-hinweis'), t('n_wallet.zuViele'));
    expect(find.textContaining('<html>'), findsNothing);
    expect(text(tester, 'wallet-guthaben'), '–', reason: '"…" hiesse, es werde noch geladen');
    expect(st.wallet!.daten.esplora, BitcoinNetz.signet.esploraVorgabe,
        reason: 'von selbst wechselt BitDM nie');

    final woerter = st.walletWoerter;
    await tippe(tester, k('wallet-server-aendern'));
    expect(find.text(t('n_wallet.serverHinweis')), findsOneWidget);
    await tester.enterText(k('wallet-server-feld'), 'http://example.org');
    await tippe(tester, k('wallet-server-nehmen'));
    expect(k('wallet-server-fehler'), findsOneWidget);
    await tippe(tester, k('wallet-server-https://blockstream.info/signet/api'));
    netz.abfrageFehler = null;
    await tippe(tester, k('wallet-server-nehmen'));
    expect(st.wallet!.daten.esplora, 'https://blockstream.info/signet/api');
    expect(st.walletWoerter, woerter);
    expect(text(tester, 'wallet-guthaben'), '0 BTC');
  });

  testWidgets('Fund 17: nach "Aus meiner Wallet" geht wieder jede andere Adresse', (tester) async {
    await starte(tester);
    await anfrageImChat(tester);
    await tester.tap(zeichen('+').last);
    await warte(tester);
    await tester.tap(find.textContaining(t('payReqNew')).last);
    await warte(tester);
    await tippe(tester, k('zahlung-aus-wallet'));
    expect(k('zahlung-fehler'), findsNothing);
    await tester.enterText(k('zahlung-ziel'), 'bc1qcr8te4kr609gcawutmrza0j4xv80jy8z306fyu');
    await warte(tester);
    expect(k('zahlung-fehler'), findsNothing);
  });

  testWidgets('"Aus meiner Wallet" nimmt nach einer Zahlung die naechste Adresse', (tester) async {
    await starte(tester);
    await anfrageImChat(tester);
    Future<void> oeffne() async {
      await tester.tap(zeichen('+').last);
      await warte(tester);
      await tester.tap(find.textContaining(t('payReqNew')).last);
      await warte(tester);
    }

    String ziel() => tester.widget<TextField>(k('zahlung-ziel')).controller!.text;
    final w = st.wallet!;
    await oeffne();
    await tippe(tester, k('zahlung-aus-wallet'));
    expect(ziel(), w.adresse(0, 1));

    // Jemand zahlt darauf; die Wallet-Seite oeffnet niemand.
    netz.anzahl[w.adresse(0, 1)] = 1;
    await tippe(tester, k('zahlung-aus-wallet'));
    expect(ziel(), w.adresse(0, 2));
    expect(st.walletStand!.empfangsAdresse, w.adresse(0, 2),
        reason: 'dieselbe, die auch die Wallet-Seite zeigt');

    // Ohne neue Zahlung wird nicht weitergezaehlt: sonst laege die Adresse
    // irgendwann hinter der Luecke, und die Wallet faende das Geld nicht.
    await tippe(tester, k('zahlung-aus-wallet'));
    expect(ziel(), w.adresse(0, 2));

    // Antwortet der Server nicht, gilt die letzte bekannte.
    netz.abfrageFehler = const EsploraFehler('weg', 500);
    await tippe(tester, k('zahlung-aus-wallet'));
    expect(ziel(), w.adresse(0, 2));
  });

  testWidgets('Laesst sie sich nicht loeschen, bleibt der Satz stehen, bis man ihn wegtippt',
      (tester) async {
    final ablage = _FesteAblage();
    st.walletAblage = ablage;
    await starte(tester);
    await oeffneWallet(tester);
    Future<void> loesche() async {
      await tippe(tester, find.text(t('walletDelete').toUpperCase()));
      await tester.tap(find.text(t('walletDelete')).last);
      await warte(tester);
    }

    final satz = find.text(t('n_sicher.walletNichtGeloescht'));
    await loesche();
    expect(satz, findsOneWidget);
    await tester.pump(const Duration(minutes: 5));
    await warte(tester);
    expect(satz, findsOneWidget, reason: 'nach zwei Sekunden war er weg');
    expect(st.wallet, isNotNull);
    await tester.tap(find.text(t('close')).last);
    await warte(tester);
    expect(satz, findsNothing);

    // Geht es beim naechsten Mal, bleibt kein alter Satz stehen.
    await loesche();
    expect(satz, findsOneWidget);
    ablage.klemmt = false;
    await loesche();
    expect(st.wallet, isNull);
    expect(satz, findsNothing);
  });

  testWidgets('Fund 19: "1 Bestaetigung"', (tester) async {
    await starte(tester);
    final m = await anfrageImChat(tester);
    final meine = st.wallet!.adresse(0, 0);
    netz.txs['ab' * 32] = {
      'txid': 'ab' * 32,
      'vout': [{'scriptpubkey_address': meine, 'value': 200000}],
      'status': {'confirmed': true, 'block_height': 100},
    };
    kern.simuliereNachricht(Message(id: 'b1', chatId: chat(), senderId: chat(),
        text: Zahlungsbeleg.baue(adresse: meine, sat: 200000, txid: 'ab' * 32, testnetz: 'regtest')!
            .alsJson(),
        isMine: false, timestamp: m.timestamp, kind: MessageKind.zahlungsbeleg));
    await warte(tester);
    await tippe(tester, k('beleg-pruefen-b1'));
    expect(text(tester, 'beleg-stand-b1'), startsWith('1 Bestätigung,'));
  });

  for (final s in const ['de', 'en']) {
    for (final (groesse, schrift) in const [
      (Size(360, 640), 1.0),
      (Size(360, 640), 2.0),
      (Size(411, 891), 1.5),
      (Size(1280, 800), 1.0),
    ]) {
      testWidgets('Alles passt hinein: $s ${groesse.width.toInt()}x${groesse.height.toInt()} '
          'Schrift $schrift', (tester) async {
        sprache = s;
        await starte(tester);
        final m = await anfrageImChat(tester);
        netz.sendeFehler = TimeoutException('30 s');
        void klein() {
          tester.view.physicalSize = groesse;
          tester.platformDispatcher.textScaleFactorTestValue = schrift;
        }

        void gross() {
          tester.view.physicalSize = const Size(800, 1400);
          tester.platformDispatcher.textScaleFactorTestValue = 1.0;
        }

        await tippe(tester, k('zahlung-wallet-${m.id}'));
        klein();
        await warte(tester);
        expect(tester.takeException(), isNull, reason: 'Rueckfrage');
        await tippe(tester, k('wallet-jetzt-senden'));
        expect(k('wallet-ergebnis-unklar'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'unklar');
        await tippe(tester, k('wallet-ergebnis-zu'));
        expect(tester.takeException(), isNull, reason: 'Karte');
        gross();
        await warte(tester);
        await tippe(tester, k('zahlung-wallet-${m.id}'));
        klein();
        await warte(tester);
        expect(tester.takeException(), isNull, reason: 'schon bezahlt?');
        await tippe(tester, k('zahlung-nicht-nochmal'));
        gross();
        await warte(tester);
        await tester.binding.handlePopRoute(); // aus dem Chat
        await warte(tester);
        await oeffneWallet(tester);
        klein();
        await warte(tester);
        expect(tester.takeException(), isNull, reason: 'Wallet-Seite');
        await tippe(tester, k('wallet-server-aendern'));
        expect(tester.takeException(), isNull, reason: 'Server aendern');
      });
    }
  }
}
