// zahlung_ui_test.dart — Zahlungsanfragen in der Oberflaeche.
//
// Was hier zaehlt: eine kaputte Adresse geht nicht hinaus und sagt warum; die
// Karte zeigt QR-Code, Absender und Kopierknopf; "Bezahlen" fragt nach und
// zeigt die GANZE Adresse; erst der zweite Klick gibt den Link weiter; fehlt
// eine Wallet, steht da ein klarer Satz; ein noch nicht angenommener Kontakt
// und eine abgelaufene Rechnung lassen sich nicht bezahlen.

import 'dart:convert';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/core/qr_bild.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/zahlung_hilfe.dart';
import '../support/woerter_probe_hilfe.dart';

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
  late AppState st;
  late FakeMessengerCore kern;
  late List<Uri> geoeffnet;
  var walletDa = true;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    kern = FakeMessengerCore();
    geoeffnet = [];
    walletDa = true;
    st = AppState(kern)
      ..funk = FunkAttrappe()
      ..walletAttrappe = (u) async {
        geoeffnet.add(u);
        return walletDa;
      };
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  Future<void> warte(WidgetTester tester, [int ms = 400]) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(Duration(milliseconds: ms ~/ 2));
    }
  }

  Finder textEgalWie(String teil) => find.byWidgetPredicate((w) =>
      w is Text && (w.data ?? '').toUpperCase().contains(teil.toUpperCase()));

  /// Bis in die Unterhaltung mit dem ersten Kontakt des Entwurfskerns (wie
  /// befehle_test.dart). Liefert dessen Adresse.
  Future<String> inDieUnterhaltung(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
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
    // Seit 23.11.2026 fragt die App, bevor es ohne Schutz weitergeht (SEC-H1).
    await tester.tap(find.byKey(const ValueKey('ohne-schutz-weiter')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('CHATS').last);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(
        find.byWidgetPredicate(
            (w) => w is Text && (w.data ?? '').contains('2L-X')).first,
        warnIfMissed: false);
    await warte(tester, 600);
    return st.aktiveKontakte.firstWhere((k) => k.id.endsWith('q2lx')).id;
  }

  Future<void> oeffneDialog(WidgetTester tester) async {
    await tester.tap(find.text('+').last);
    await warte(tester);
    await tester.tap(textEgalWie('Request payment'));
    await warte(tester);
  }

  Future<void> tippe(WidgetTester tester, String feld, String text) async {
    await tester.enterText(find.byKey(ValueKey(feld)), text);
    await tester.pump();
  }

  Future<void> sende(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('zahlung-senden')));
    await warte(tester);
  }

  String fehlerText(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const ValueKey('zahlung-fehler'))).data!;

  Future<void> drueckeBezahlen(WidgetTester tester, String id) async {
    final f = find.byKey(ValueKey('zahlung-bezahlen-$id'));
    await tester.ensureVisible(f);
    await tester.pump();
    await tester.tap(f);
    await warte(tester);
  }

  /// Laesst den Einbrennschutz-Wecker auslaufen, wie die anderen Tests.
  Future<void> ende(WidgetTester tester) => warte(tester, 2400);

  testWidgets('ANLEGEN: ein Tippfehler geht nicht hinaus, eine gueltige Adresse als Karte',
      (tester) async {
    final cid = await inDieUnterhaltung(tester);
    await oeffneDialog(tester);

    // Ein vertauschtes Zeichen in der Mitte.
    await tippe(tester, 'zahlung-ziel', '${btcP2wpkh.substring(0, 20)}x${btcP2wpkh.substring(21)}');
    await sende(tester);
    expect(fehlerText(tester), contains('checksum'));
    expect(st.verlaufVon(cid).where((m) => m.kind == MessageKind.zahlung), isEmpty);

    await tippe(tester, 'zahlung-ziel', btcP2wpkh);
    await tippe(tester, 'zahlung-betrag', '0,0015');
    await tippe(tester, 'zahlung-notiz', 'Pizza');
    await sende(tester);
    expect(find.byKey(const ValueKey('zahlung-senden')), findsNothing,
        reason: 'der Dialog bleibt offen');

    final m = st.verlaufVon(cid).last;
    expect(m.kind, MessageKind.zahlung);
    final z = Zahlungsanfrage.lies(m.text)!;
    expect([z.waehrung, z.ziel, z.betrag, z.notiz],
        [Waehrung.bitcoin, btcP2wpkh, '0.0015', 'Pizza']);

    await warte(tester);
    expect(find.byKey(ValueKey('zahlung-${m.id}')), findsOneWidget);
    final qr = tester.widget<QrBild>(find.byKey(ValueKey('zahlung-qr-${m.id}')));
    expect(qr.inhalt, 'bitcoin:$btcP2wpkh?amount=0.0015');
    expect(tester.widget<Text>(find.byKey(ValueKey('zahlung-betrag-${m.id}'))).data,
        '0.0015 BTC');
    expect(find.byKey(ValueKey('zahlung-bezahlen-${m.id}')), findsNothing,
        reason: 'die eigene Anfrage bezahlt man nicht');
    await ende(tester);
  });

  testWidgets('ANLEGEN: zwoelf Woerter gehen nicht hinaus', (tester) async {
    final cid = await inDieUnterhaltung(tester);
    await oeffneDialog(tester);
    await tippe(tester, 'zahlung-ziel', zwoelfWoerter);
    await sende(tester);
    expect(fehlerText(tester), contains('recovery words'));
    await tippe(tester, 'zahlung-ziel', btcP2wpkh);
    await tippe(tester, 'zahlung-notiz', zwoelfWoerter);
    await sende(tester);
    expect(fehlerText(tester), contains('recovery words'));
    expect(st.verlaufVon(cid).where((m) => m.kind == MessageKind.zahlung), isEmpty);
    await ende(tester);
  });

  testWidgets('ANLEGEN: eine Monero-Adresse im Bitcoin-Feld schaltet auf Monero',
      (tester) async {
    await inDieUnterhaltung(tester);
    await oeffneDialog(tester);
    expect(tester.widget<ChoiceChip>(find.byKey(const ValueKey('waehrung-btc'))).selected, isTrue);
    await tippe(tester, 'zahlung-ziel', xmrHaupt);
    await warte(tester);
    expect(tester.widget<ChoiceChip>(find.byKey(const ValueKey('waehrung-xmr'))).selected, isTrue);
    expect(find.byKey(const ValueKey('zahlung-fehler')), findsNothing);
    await ende(tester);
  });

  testWidgets('BEZAHLEN: Rueckfrage mit ganzer Adresse, erst der zweite Klick oeffnet die Wallet',
      (tester) async {
    final cid = await inDieUnterhaltung(tester);
    final z = Zahlungsanfrage.pruefe(Waehrung.monero, xmrHaupt, betragEingabe: '1.5').anfrage!;
    final m = kern.simuliereZahlungsanfrage(cid, z);
    await warte(tester, 600);
    expect(find.byKey(ValueKey('zahlung-${m.id}')), findsOneWidget);
    expect(textEgalWie('From ${shortIdVon(cid)}'), findsOneWidget,
        reason: 'die Karte sagt, von wem sie kommt');

    // Abbrechen: nichts geht an das System.
    await drueckeBezahlen(tester, m.id);
    expect(find.byKey(const ValueKey('zahlung-frage-ziel')), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await warte(tester);
    expect(geoeffnet, isEmpty);

    await drueckeBezahlen(tester, m.id);
    final ganz = tester.widget<Text>(find.byKey(const ValueKey('zahlung-frage-ziel'))).data!;
    expect(ganz.replaceAll(' ', ''), xmrHaupt, reason: 'VOLLSTAENDIG, nicht gekuerzt');
    expect(ganz, startsWith('43Qo Jnmd 8uti'), reason: 'in Vierergruppen');
    expect(tester.widget<Text>(find.byKey(const ValueKey('zahlung-frage-von'))).data,
        adresseFormatiert(cid));
    expect(tester.widget<Text>(find.byKey(const ValueKey('zahlung-frage-betrag'))).data,
        '1.5 XMR');
    expect(geoeffnet, isEmpty, reason: 'noch nichts geoeffnet, nur gefragt');

    await tester.tap(find.byKey(const ValueKey('zahlung-wallet-oeffnen')));
    await warte(tester);
    expect(geoeffnet, [Uri.parse('monero:$xmrHaupt?tx_amount=1.5')]);
    expect(find.byKey(const ValueKey('zahlung-keine-wallet')), findsNothing);
    await ende(tester);
  });

  testWidgets('KEINE WALLET: ein klarer Hinweis statt Stille', (tester) async {
    final cid = await inDieUnterhaltung(tester);
    walletDa = false;
    final z = Zahlungsanfrage.pruefe(Waehrung.bitcoin, btcP2tr).anfrage!;
    final m = kern.simuliereZahlungsanfrage(cid, z);
    await warte(tester, 600);
    await drueckeBezahlen(tester, m.id);
    expect(tester.widget<Text>(find.byKey(const ValueKey('zahlung-frage-betrag'))).data,
        contains('Not set'));
    await tester.tap(find.byKey(const ValueKey('zahlung-wallet-oeffnen')));
    await warte(tester);
    expect(geoeffnet, [Uri.parse('bitcoin:$btcP2tr')]);
    expect(tester.widget<Text>(find.byKey(const ValueKey('zahlung-keine-wallet'))).data,
        contains('bitcoin: links'));
    await ende(tester);
  });

  testWidgets('ERST ANNEHMEN: von einer offenen Kontaktanfrage aus wird nicht bezahlt',
      (tester) async {
    final cid = await inDieUnterhaltung(tester);
    final z = Zahlungsanfrage.pruefe(Waehrung.bitcoin, btcP2wpkh, betragEingabe: '0.5').anfrage!;
    final m = kern.simuliereZahlungsanfrage(cid, z);
    kern.simuliereKontaktZustand(cid, ContactState.incomingPending);
    await warte(tester, 600);
    expect(st.zahlungMoeglich(cid, st.verlaufVon(cid).last), isFalse);
    expect(find.byKey(ValueKey('zahlung-erst-annehmen-${m.id}')), findsOneWidget);
    await drueckeBezahlen(tester, m.id);
    expect(find.byKey(const ValueKey('zahlung-frage-ziel')), findsNothing);
    expect(geoeffnet, isEmpty);
    await ende(tester);
  });

  testWidgets('LIGHTNING: abgelaufen laesst sich nicht bezahlen, frisch zeigt die ganze Rechnung',
      (tester) async {
    final cid = await inDieUnterhaltung(tester);
    final alt = Zahlungsanfrage.lies(jsonEncode({'v': 1, 'w': 'ln', 'a': lnKaffee}))!;
    final m1 = kern.simuliereZahlungsanfrage(cid, alt);
    await warte(tester, 600);
    final karte1 = find.byKey(ValueKey('zahlung-${m1.id}'));
    expect(find.descendant(of: karte1, matching: find.text('Invoice expired')), findsOneWidget);
    await drueckeBezahlen(tester, m1.id);
    expect(find.byKey(const ValueKey('zahlung-frage-ziel')), findsNothing);

    final rechnung = testRechnung(betrag: '25u', beschreibung: 'Kaffee');
    final neu = Zahlungsanfrage.pruefe(Waehrung.lightning, rechnung).anfrage!;
    final m2 = kern.simuliereZahlungsanfrage(cid, neu);
    await warte(tester, 600);
    final karte2 = find.byKey(ValueKey('zahlung-${m2.id}'));
    expect(find.descendant(of: karte2, matching: textEgalWie('Valid until')), findsOneWidget);
    expect(find.descendant(of: karte2, matching: find.text('0.000025 BTC')), findsOneWidget);
    expect(find.descendant(of: karte2, matching: find.text('Kaffee')), findsOneWidget);
    await drueckeBezahlen(tester, m2.id);
    expect(tester.widget<Text>(find.byKey(const ValueKey('zahlung-frage-ziel'))).data!
        .replaceAll(' ', ''), rechnung);
    await tester.tap(find.byKey(const ValueKey('zahlung-wallet-oeffnen')));
    await warte(tester);
    expect(geoeffnet, [Uri.parse('lightning:$rechnung')]);
    await ende(tester);
  });

  testWidgets('LIGHTNING: laeuft die Rechnung im offenen Chat ab, sagt die Karte es von selbst',
      (tester) async {
    final cid = await inDieUnterhaltung(tester);
    final anfrage = Zahlungsanfrage.pruefe(Waehrung.lightning, testRechnung(frist: 5)).anfrage!;
    final m = kern.simuliereZahlungsanfrage(cid, anfrage);
    await warte(tester, 600);
    final karte = find.byKey(ValueKey('zahlung-${m.id}'));
    double deckkraft() => tester
        .widget<Opacity>(find.ancestor(
            of: find.byKey(ValueKey('zahlung-qr-${m.id}')), matching: find.byType(Opacity)).first)
        .opacity;
    expect(find.descendant(of: karte, matching: textEgalWie('Valid until')), findsOneWidget);
    expect(deckkraft(), 1);

    final rest = anfrage.rechnung!.ablauf.difference(DateTime.now());
    await tester.runAsync(
        () => Future<void>.delayed(rest + const Duration(milliseconds: 200)));
    await tester.pump(const Duration(seconds: 6));
    await tester.pump();
    expect(find.descendant(of: karte, matching: find.text('Invoice expired')), findsOneWidget);
    expect(deckkraft(), lessThan(1), reason: 'der QR-Code sah noch gueltig aus');
    await ende(tester);
  });
}

/// Die Kurzform, die die Karte nach "From" zeigt.
String shortIdVon(String adresse) {
  final f = adresseFormatiert(adresse);
  return '${f.substring(0, 4)}…${f.substring(f.length - 4)}';
}
