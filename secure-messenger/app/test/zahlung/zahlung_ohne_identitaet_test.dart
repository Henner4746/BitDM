// zahlung_ohne_identitaet_test.dart — die 12 Woerter bleiben draussen.
//
// Die Identitaet von BitDM entsteht aus einer BIP39-Phrase, und dieselbe Art
// Phrase ist der Generalschluessel jeder Bitcoin-Wallet. Wer daraus je
// Zahlungsschluessel ableitete, haette jedem, der die Woerter einmal sah,
// auch das Geld gegeben. Dieser Test liest die Quelltexte der Zahlungs-
// funktion und schlaegt an, sobald einer etwas aus der Schluesselableitung,
// dem Schluesselspeicher oder der App-Sperre einbindet.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final dateien = [
    ...Directory('lib/core/zahlung').listSync().whereType<File>(),
    File('lib/oberflaeche/home/zahlung.dart'),
  ];

  test('es gibt die Dateien (sonst prueft dieser Test nichts)', () {
    expect(dateien.length, greaterThanOrEqualTo(4));
    for (final f in dateien) {
      expect(f.existsSync(), isTrue, reason: f.path);
    }
  });

  test('KEIN IMPORT aus Schluesselableitung, Schluesselspeicher oder Sperre', () {
    final verboten = RegExp(
        r'''^import\s+['"][^'"]*(bip39|key_derivation|secret_store|signal_identity|sitzungsdatensatz|/lock/|teilgeheimnis|geheime_ablage)[^'"]*['"]''',
        multiLine: true);
    for (final f in dateien) {
      final treffer = verboten.allMatches(f.readAsStringSync()).map((m) => m[0]);
      expect(treffer, isEmpty, reason: f.path);
    }
  });

  test('kein Zugriff auf Phrase, Entropie oder Schluessel im Code', () {
    // Nur Code, keine Kommentare: die Kommentare erklaeren ja gerade, warum.
    final verboten = RegExp(
        r'\b(mnemonic|Bip39|KeyDerivation|seedPhrase|phrase|entropie|entropy|privateKey|SecretStore|meineWoerter)\b',
        caseSensitive: false);
    for (final f in dateien) {
      final code = f
          .readAsLinesSync()
          .map((z) => z.replaceFirst(RegExp(r'//.*$'), ''))
          .join('\n');
      final treffer = verboten.allMatches(code).map((m) => m[0]).toList();
      expect(treffer, isEmpty, reason: f.path);
    }
  });

  test('die Wortliste nur zum Abweisen', () {
    final z = File('lib/core/zahlung/zahlungsanfrage.dart').readAsStringSync();
    expect(RegExp(r'bip39EnglishWordlist').allMatches(z).length, 1,
        reason: 'genau eine Verwendung: die Menge in siehtAusWieWoerter');
  });
}
