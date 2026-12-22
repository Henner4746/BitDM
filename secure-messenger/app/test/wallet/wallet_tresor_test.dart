// wallet_tresor_test.dart — die Woerter der Wallet liegen verschlossen,
// hinter derselben Sperre wie die Nachrichten (seit 18.12.2026).
//
// Bis 2.1.0 lag in der Ablage das Klartext-JSON mit den Woertern
// (Analyse vom 18.12.2026). Geprueft wird hier: der Umschlag selbst, dass die
// App nie mehr Klartext schreibt, dass eine alte Ablage beim Laden umgestellt
// wird und dass eine gesperrte App die Wallet nicht oeffnet.

import 'dart:convert';
import 'dart:typed_data';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/wallet/adresse.dart';
import 'package:bitdm/core/wallet/wallet.dart';
import 'package:bitdm/core/wallet/wallet_ablage.dart';
import 'package:bitdm/core/wallet/wallet_tresor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Das Loeschen stellt auch den Bildschirmfoto-Schutz zurueck.
  TestWidgetsFlutterBinding.ensureInitialized();
  final k = List<int>.generate(32, (i) => i);

  /// Keines der Woerter steht im Umschlag, weder lesbar noch als Base64.
  ///
  /// Ohne den festen Kopf: "bitdm-wallet-tresor" enthaelt selbst "all" und
  /// "wall", und beide stehen in der Wortliste. Rund jeder dreissigste Lauf war
  /// deshalb rot. Im Base64 zaehlen Woerter ab fuenf Buchstaben, kuerzere
  /// kommen dort auch zufaellig vor.
  void ohneWoerter(String roh, List<String> woerter) {
    final werte = (jsonDecode(roh) as Map<String, dynamic>)
      ..removeWhere((name, _) => name == 'art' || name == 'v');
    expect(werte.keys.toSet(), {'n', 'c', 'm'});
    for (final wert in werte.values.cast<String>()) {
      final inhalt = latin1.decode(base64.decode(wert));
      for (final w in woerter) {
        expect(inhalt, isNot(contains(w)));
        if (w.length >= 5) expect(wert, isNot(contains(w)));
      }
    }
  }

  group('WalletTresor', () {
    test('Rundlauf; der Umschlag verraet die Woerter nicht', () async {
      final woerter = Wallet.neueWoerter();
      final klar = WalletDaten(
              woerter: woerter, netz: BitcoinNetz.signet, esplora: BitcoinNetz.signet.esploraVorgabe)
          .alsJson();
      final roh = await WalletTresor.verschliesse(klar, k);
      expect(WalletTresor.istVerschlossen(roh), isTrue);
      ohneWoerter(roh, woerter);
      expect(await WalletTresor.oeffne(roh, k), klar);
    });

    test('jedes Verschliessen nimmt einen frischen Nonce', () async {
      final a = await WalletTresor.verschliesse('gleich', k);
      final b = await WalletTresor.verschliesse('gleich', k);
      expect(a, isNot(b));
    });

    test('falscher Schluessel und veraenderter Umschlag werden abgewiesen', () async {
      final roh = await WalletTresor.verschliesse('geheim', k);
      final falsch = List<int>.generate(32, (i) => 255 - i);
      await expectLater(WalletTresor.oeffne(roh, falsch), throwsA(isA<WalletTresorFehler>()));
      final kaputt = roh.replaceFirst('"v":1', '"v":2');
      await expectLater(WalletTresor.oeffne(kaputt, k), throwsA(isA<WalletTresorFehler>()));
      await expectLater(WalletTresor.oeffne('kein json', k), throwsA(isA<WalletTresorFehler>()));
    });

    test('die Klartext-Ablage von 2.1.0 gilt nicht als verschlossen', () {
      expect(WalletTresor.istVerschlossen('{"v":1,"w":"a b c","n":"signet","e":"x"}'), isFalse);
      expect(WalletTresor.istVerschlossen('kaputt'), isFalse);
    });

    test('ein Schluessel mit falscher Laenge wird nicht angenommen', () async {
      await expectLater(WalletTresor.verschliesse('x', [1, 2, 3]), throwsArgumentError);
    });
  });

  test('Wallet-Ablageschluessel: eigenes Label, fest, nicht der Ablageschluessel', () async {
    final a = Uint8List.fromList(List<int>.filled(32, 9));
    final w = await KeyDerivation.walletKeyFrom(a);
    expect(w.length, 32);
    expect(w, isNot(equals(a)));
    expect(await KeyDerivation.walletKeyFrom(a), w);
    expect(KeyDerivation.walletInfo, isNot(KeyDerivation.attachmentInfo));
  });

  group('AppState', () {
    late FakeMessengerCore kern;
    late SpeicherWalletAblage ablage;
    late AppState st;

    setUp(() async {
      kern = FakeMessengerCore();
      await kern.createIdentity(); // "entsperrt": der Kern hat seine Schluessel
      ablage = SpeicherWalletAblage();
      st = AppState(kern)..walletAblage = ablage;
    });

    tearDown(() => st.dispose());

    test('eine neue Wallet wird nie im Klartext abgelegt', () async {
      final woerter = await st.legeWalletAn(BitcoinNetz.signet);
      final roh = (await ablage.lies())!;
      expect(WalletTresor.istVerschlossen(roh), isTrue);
      ohneWoerter(roh, woerter);
    });

    test('nach einem Neustart oeffnet die entsperrte App die Wallet wieder', () async {
      final woerter = await st.legeWalletAn(BitcoinNetz.signet);
      final neu = AppState(kern)..walletAblage = ablage;
      addTearDown(neu.dispose);
      await neu.ladeWallet();
      expect(neu.walletWoerter, woerter);
      expect(neu.walletFehler, isNull);
    });

    test('gesperrt bleibt die Wallet zu', () async {
      await st.legeWalletAn(BitcoinNetz.signet);
      await kern.lock();
      final neu = AppState(kern)..walletAblage = ablage;
      addTearDown(neu.dispose);
      await neu.ladeWallet();
      expect(neu.wallet, isNull);
    });

    test('eine Klartext-Ablage von 2.1.0 wird beim Laden verschlossen', () async {
      final woerter = Wallet.neueWoerter();
      await ablage.schreibe(WalletDaten(
              woerter: woerter, netz: BitcoinNetz.signet, esplora: BitcoinNetz.signet.esploraVorgabe)
          .alsJson());
      await st.ladeWallet();
      expect(st.walletWoerter, woerter);
      final roh = (await ablage.lies())!;
      expect(WalletTresor.istVerschlossen(roh), isTrue);
      expect(roh, isNot(contains(woerter.first)));
    });

    // Nachttest r1 vom 22.12.2026: ein altes Handy von fern abgemeldet, und
    // seine Wallet war weg. Niemand hatte das gesagt.
    test('ABGEMELDET bleibt die Wallet verschlossen liegen', () async {
      final woerter = await st.legeWalletAn(BitcoinNetz.signet);
      final roh = await ablage.lies();
      await st.nachAbmeldung();
      expect(st.wallet, isNull);
      expect(st.hatIdentitaet, isFalse);
      expect(await ablage.lies(), roh);
      expect(await st.alteWalletDa(), isTrue);

      final neu = AppState(kern)..walletAblage = ablage;
      addTearDown(neu.dispose);
      await neu.ladeWallet();
      expect(neu.walletWoerter, woerter, reason: 'mit derselben Identitaet geht sie wieder auf');
    });

    test('ABGEMELDET geht eine unverschlossene Ablage weg', () async {
      await ablage.schreibe(WalletDaten(
              woerter: Wallet.neueWoerter(),
              netz: BitcoinNetz.signet,
              esplora: BitcoinNetz.signet.esploraVorgabe)
          .alsJson());
      await st.nachAbmeldung();
      expect(await ablage.lies(), isNull);
    });

    test('"Alles loeschen" nimmt die Wallet weiter mit', () async {
      await st.legeWalletAn(BitcoinNetz.signet);
      await st.allesLoeschen();
      expect(await ablage.lies(), isNull);
      expect(await st.alteWalletDa(), isFalse);
    });

    test('wer die alten Daten verwirft, verwirft auch die alte Wallet', () async {
      await st.legeWalletAn(BitcoinNetz.signet);
      await st.nachAbmeldung();
      final neu = AppState(FakeMessengerCore())..walletAblage = ablage;
      addTearDown(neu.dispose);
      await neu.identitaetAnlegen(alteDatenVerwerfen: true);
      expect(await ablage.lies(), isNull);
      expect(neu.walletUnlesbar, isFalse);
    });
  });
}
