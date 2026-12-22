// woerter.dart — die eingetippten Woerter einer Wallet pruefen und sagen, WAS
// daran nicht stimmt.
//
// Bis 2.2.0 hiess es nur "keine 12 gueltigen Woerter", das Feld war danach
// leer, und drei Woerter gingen als Wallet durch (Nachttest vom 22.12.2026,
// t03 Fund 8). An Ableitung und Pruefsumme aendert sich hier nichts
// (crypto/bip39.dart).

import '../crypto/bip39.dart';
import '../crypto/wordlist_english.dart';

/// Die Laengen nach BIP39. Kuerzere hat keine Wallet, und drei Woerter raet
/// ein Rechner in Sekunden.
const walletWortzahlen = {12, 15, 18, 21, 24};

/// Zerlegt die Eingabe. Nummern vom Zettel ("1. abandon") zaehlen nicht mit;
/// in der Wortliste gibt es keine Ziffern.
List<String> walletWoerterAus(String text) => text
    .toLowerCase()
    .replaceAll(RegExp(r'[0-9]+[.):]?'), ' ')
    .split(RegExp(r'[\s,;]+'))
  ..removeWhere((w) => w.isEmpty);

enum WoerterFehler { leer, unbekanntesWort, anzahl, pruefsumme }

/// Was an [woerter] nicht stimmt, oder null. [stelle] zaehlt ab 1.
({WoerterFehler art, int stelle, String wort})? pruefeWalletWoerter(List<String> woerter) {
  if (woerter.isEmpty) return (art: WoerterFehler.leer, stelle: 0, wort: '');
  // ERST DAS FALSCHE WORT, dann die Anzahl: ein Leerzeichen zu viel macht aus
  // einem Wort zwei, und dann hilft das Wort mehr als die Zahl.
  for (var i = 0; i < woerter.length; i++) {
    if (!bip39EnglishWordlist.contains(woerter[i])) {
      return (art: WoerterFehler.unbekanntesWort, stelle: i + 1, wort: woerter[i]);
    }
  }
  if (!walletWortzahlen.contains(woerter.length)) {
    return (art: WoerterFehler.anzahl, stelle: woerter.length, wort: '');
  }
  return Bip39.validate(woerter)
      ? null
      : (art: WoerterFehler.pruefsumme, stelle: 0, wort: '');
}
