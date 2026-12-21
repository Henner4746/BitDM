// zahlung_nachweis_test.dart — Zahlungsanfrage und Wallet in der ECHTEN App,
// auf dem Geraet (Linux unter Xvfb, Android im Emulator), mit Bildern.
//
//   flutter test integration_test/zahlung_nachweis_test.dart -d linux
//   flutter test integration_test/zahlung_nachweis_test.dart -d emulator-5554
//
// Was hier ECHT ist: die kompilierte App, ihr Zeichnen, der QR-Code, der
// Schluesselspeicher-freie Weg durch die Oberflaeche und vor allem der Aufruf
// von url_launcher — ob das System einen bitcoin:-Link annimmt, entscheidet
// hier das Geraet, keine Attrappe. Was NICHT echt ist: die Gegenstelle (der
// Entwurfskern spielt sie; Ende zu Ende mit echtem Relay pruefen
// test/zahlung/zahlung_ende_zu_ende_test.dart) und der Bitcoin-Server (eine
// Attrappe ohne Netz; gegen bitcoind prueft test/wallet/wallet_regtest_test.dart).
//
// Die Bilder entstehen aus der App selbst (Ebene → PNG) und landen unter
// Linux in /tmp/bitdm-nachweis, unter Android im Cache der App
// (adb exec-out run-as net.bitdm.app cat cache/bitdm-nachweis/…).

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/core/wallet/adresse.dart';
import 'package:bitdm/core/wallet/esplora.dart';
import 'package:bitdm/core/wallet/wallet_ablage.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';

import '../test/support/woerter_probe_hilfe.dart';

class _FunkAus implements Nahfunk {
  @override
  Future<Funkzustand> zustand() async => const Funkzustand(
      zuAlt: false, vorhanden: false, an: false, rechte: false, jeWerbung: 0);
  @override
  dynamic noSuchMethod(Invocation i) => null;
}

/// Ein Bitcoin-Server ohne Netz mit 0,25 BTC auf der ersten Adresse.
class _Server implements EsploraZugang {
  String? erste;
  final gesendet = <String>[];
  @override
  Future<int> anzahlTransaktionen(String a) async => a == erste ? 1 : 0;
  @override
  Future<List<Utxo>> utxos(String a) async =>
      a == erste ? [Utxo('11' * 32, 0, 25000000, true)] : const [];
  @override
  Future<List<Map<String, Object?>>> transaktionen(String a) async => a == erste
      ? [
          {
            'txid': '11' * 32,
            'vin': const [],
            'vout': [
              {'scriptpubkey_address': a, 'value': 25000000}
            ],
            'status': {'confirmed': true, 'block_height': 99, 'block_time': 1764460800},
          }
        ]
      : const [];
  @override
  Future<Map<String, Object?>?> transaktion(String txid) async => null;
  @override
  Future<int> blockhoehe() async => 100;
  @override
  Future<Map<int, double>> gebuehren() async => {1: 6.0, 6: 3.0, 144: 1.0};
  @override
  Future<String> senden(String roh) async {
    gesendet.add(roh);
    throw const EsploraFehler('Nachweis: absichtlich nicht gesendet', 400);
  }
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late Directory ordner;
  Future<void> foto(WidgetTester tester, String name) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    final rv = binding.renderViews.first;
    final ebene = rv.debugLayer! as OffsetLayer;
    // Die Wurzelebene skaliert schon um das Pixelverhaeltnis des Geraets:
    // also die PHYSISCHE Flaeche mit Faktor 1 (sonst doppelt vergroessert,
    // was unter Linux mit Faktor 1 nicht auffiel).
    final bild = await ebene.toImage(
        Offset.zero & (rv.size * rv.flutterView.devicePixelRatio));
    final png = await bild.toByteData(format: ui.ImageByteFormat.png);
    final bytes = png!.buffer.asUint8List();
    File('${ordner.path}/$name.png').writeAsBytesSync(bytes);
    // Android: flutter test deinstalliert die App danach samt Cache. Deshalb
    // geht das Bild zusaetzlich ins Protokoll (tool/nachweis_bilder.py).
    if (Platform.isAndroid) {
      final b64 = base64.encode(bytes);
      for (var i = 0; i < b64.length; i += 800) {
        // ignore: avoid_print
        print('BILD|$name|${b64.substring(i, i + 800 > b64.length ? b64.length : i + 800)}');
      }
    }
    // ignore: avoid_print
    print('NACHWEIS ${ordner.path}/$name.png');
  }

  Future<void> warte(WidgetTester tester, [int ms = 600]) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(Duration(milliseconds: ms ~/ 6));
    }
  }

  Finder text(String teil) => find.byWidgetPredicate((w) =>
      w is Text && (w.data ?? '').toUpperCase().contains(teil.toUpperCase()));

  Future<void> tippe(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f.first);
    await tester.pump();
    await tester.tap(f.first);
    await warte(tester);
  }

  testWidgets('Nachweis: Anfrage, Karte, Rueckfrage, Uebergabe, Wallet, Zahlen aus dem Chat',
      (tester) async {
    ordner = Platform.isAndroid
        ? Directory('${(await getTemporaryDirectory()).path}/bitdm-nachweis')
        : Directory('/tmp/bitdm-nachweis');
    ordner.createSync(recursive: true);

    final kern = FakeMessengerCore();
    final server = _Server();
    final st = AppState(kern)
      ..funk = _FunkAus()
      ..walletAblage = SpeicherWalletAblage()
      ..walletZugang = (_) => server;
    await st.boot();
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
    await tippe(tester, find.text('CREATE IDENTITY'));
    await warte(tester, 1200);
    // Seit 20.12.2026 mit der Kontrolle der zwoelf Woerter dazwischen.
    await woerterNotiert(tester);
    await warte(tester);
    await tippe(tester, find.text('SKIP FOR NOW'));

    // Auf Deutsch, wie Henrik die App benutzt.
    await tippe(tester, find.text('SETTINGS'));
    await tippe(tester, find.text('Deutsch'));
    await tippe(tester, find.text('CHATS').last);
    await tippe(tester, find.byWidgetPredicate((w) => w is Text && (w.data ?? '').contains('2L-X')));
    final cid = st.aktiveKontakte.firstWhere((k) => k.id.endsWith('q2lx')).id;

    // 1) Eine Anfrage kommt an: Bitcoin, Betrag, Notiz.
    final anfrage = Zahlungsanfrage.pruefe(
            Waehrung.bitcoin, 'bc1qcr8te4kr609gcawutmrza0j4xv80jy8z306fyu',
            betragEingabe: '0,0015', notizEingabe: 'Konzertkarte')
        .anfrage!;
    final m = kern.simuliereZahlungsanfrage(cid, anfrage);
    await warte(tester, 1200);
    await tester.ensureVisible(find.byKey(ValueKey('zahlung-${m.id}')));
    await foto(tester, '1-karte-bitcoin');

    // 2) "Bezahlen": die Rueckfrage mit ganzer Adresse.
    await tippe(tester, find.byKey(ValueKey('zahlung-bezahlen-${m.id}')));
    expect(find.byKey(const ValueKey('zahlung-frage-ziel')), findsOneWidget);
    await foto(tester, '2-rueckfrage');

    // 3) "Wallet oeffnen": das GERAET entscheidet. Ohne Wallet-App kommt der
    //    Hinweis; mit einer ginge die Wallet auf (dann kein Hinweis).
    await tippe(tester, find.byKey(const ValueKey('zahlung-wallet-oeffnen')));
    await warte(tester, 2500);
    final keineWallet = find.byKey(const ValueKey('zahlung-keine-wallet')).evaluate().isNotEmpty;
    // ignore: avoid_print
    print('NACHWEIS url_launcher: ${keineWallet ? 'keine Wallet-App -> Hinweis' : 'eine App hat den Link genommen'}');
    await foto(tester, '3-uebergabe');
    if (keineWallet) await tippe(tester, find.text('Schließen'));

    // 4) Lightning und Monero als Karten.
    final xmr = kern.simuliereZahlungsanfrage(
        cid,
        Zahlungsanfrage.pruefe(Waehrung.monero,
                '44AFFq5kSiGBoZ4NMDwYtN18obc8AemS33DBLWs3H7otXft3XjrpDtQGv7SqSsaBYBb98uNbr2VBBEt7f2wfn3RVGQBEP3A',
                betragEingabe: '0.5')
            .anfrage!);
    await warte(tester, 1200);
    await tester.ensureVisible(find.byKey(ValueKey('zahlung-${xmr.id}')));
    await warte(tester);
    await foto(tester, '4-karte-monero');

    // 5) Selbst anfordern: der Dialog, mit einem Tippfehler.
    // Die Eingabezeile hat das LETZTE "+"; am Rechner steht oben links ein
    // zweites (neuer Kontakt).
    await tippe(tester, find.text('+').last);
    await tippe(tester, text('Zahlung anfordern'));
    await tester.enterText(find.byKey(const ValueKey('zahlung-ziel')),
        'bc1qcr8te4kr609gcawutmrza0j4xv80jy8z306fyv');
    await tippe(tester, find.byKey(const ValueKey('zahlung-senden')));
    await foto(tester, '5-anfordern-tippfehler');
    await tippe(tester, find.text('Abbrechen'));

    // 6) Die eingebaute Wallet (Regtest, Server ohne Netz).
    await tester.runAsync(() => st.legeWalletAn(BitcoinNetz.regtest));
    server.erste = st.wallet!.adresse(0, 0);
    await tester.runAsync(() => st.aktualisiereWallet());
    // Am Telefon fuellt der Chat den Schirm: erst zurueck zur Liste.
    for (var i = 0; i < 3 && find.text('EINSTELLUNGEN').evaluate().isEmpty; i++) {
      await tester.binding.handlePopRoute();
      await warte(tester);
    }
    await tippe(tester, find.text('EINSTELLUNGEN').last);
    await tippe(tester, find.byKey(const ValueKey('wallet-zeile')));
    await warte(tester, 1200);
    await foto(tester, '6-wallet');
    await tester.pageBack();
    await warte(tester);

    // 7) Eine Testnetz-Anfrage im Chat mit der eigenen Wallet bezahlen: die
    //    Rueckfrage mit Gebuehr. Gesendet wird hier nicht (der Server lehnt
    //    absichtlich ab) — das echte Senden zeigt der Regtest-Test.
    await tippe(tester, find.text('CHATS').last);
    await tippe(tester, find.byWidgetPredicate((w) => w is Text && (w.data ?? '').contains('2L-X')));
    final t = kern.simuliereZahlungsanfrage(
        cid,
        Zahlungsanfrage.pruefe(Waehrung.bitcoin, 'bcrt1q6rz28mcfaxtmd6v789l9rrlrusdprr9pz3cppk',
                betragEingabe: '0.001', testnetz: 'regtest')
            .anfrage!);
    await warte(tester, 1200);
    await tippe(tester, find.byKey(ValueKey('zahlung-wallet-${t.id}')));
    await warte(tester, 1200);
    expect(find.byKey(const ValueKey('wallet-frage-gesamt')), findsOneWidget);
    await foto(tester, '7-zahlen-aus-dem-chat');
    await tippe(tester, find.text('Abbrechen'));
    expect(server.gesendet, isEmpty);
  });
}
