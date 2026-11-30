// wallet_ohne_identitaet_test.dart — die Wallet kommt nicht an die Identitaet.
//
// Sie darf den BIP39-ALGORITHMUS benutzen (lib/core/crypto/bip39.dart: Woerter
// erzeugen, pruefen, Seed rechnen), aber nichts, was die Identitaet hat oder
// ableitet: Schluesselableitung, Identitaetsspeicher, Sperre, Teilgeheimnisse.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('kein Import aus Identitaet, Schluesselspeicher oder Sperre', () {
    final dateien = Directory('lib/core/wallet').listSync().whereType<File>().toList();
    expect(dateien.length, greaterThanOrEqualTo(6));
    final verboten = RegExp(
        r'''^import\s+['"][^'"]*(key_derivation|secret_store|signal_identity|sitzungsdatensatz|/lock/|teilgeheimnis|geheime_ablage|real_messenger_core|app_state)[^'"]*['"]''',
        multiLine: true);
    for (final f in dateien) {
      expect(verboten.allMatches(f.readAsStringSync()).map((m) => m[0]), isEmpty, reason: f.path);
    }
  });

  test('ein eigener Eintrag im Schluesselspeicher, nicht der der Identitaet', () {
    final a = File('lib/core/wallet/wallet_ablage.dart').readAsStringSync();
    final i = File('lib/core/secret_store.dart').readAsStringSync();
    final wallet = RegExp(r"_schluessel = '([^']+)'").firstMatch(a)![1];
    final ident = RegExp(r"_schluessel = '([^']+)'").firstMatch(i)![1];
    expect(wallet, 'bitdm_wallet_v1');
    expect(wallet, isNot(ident));
  });
}
