// zahlungsbeleg.dart — "ich habe bezahlt": txid, Betrag, Adresse.
//
// Schickt die eingebaute Wallet (lib/core/wallet/) nach einer Zahlung aus dem
// Chat automatisch an die Gegenstelle. Der Beleg BEWEIST NICHTS — die
// Gegenstelle prueft mit ihrer eigenen Wallet, ob die Transaktion existiert
// und wie viel davon an ihre Adresse ging (Wallet.pruefeZahlung). Die Karte
// sagt deshalb "laut Absender", bis die Pruefung etwas anderes ergibt.
//
// EIGENES FELD `zb` UND NICHT `z`: eine App, die nur Zahlungsanfragen kennt,
// liest `z` als Anfrage — ein Beleg darin saehe aus wie eine Bitte, an die
// EIGENE Adresse zu zahlen. `zb` ueberliest sie und zeigt den Text.

import 'dart:convert';

import 'zahlungsanfrage.dart';

class Zahlungsbeleg {
  const Zahlungsbeleg._(this.adresse, this.sat, this.txid, this.testnetz, this.anfrage);

  /// Wohin bezahlt wurde (die Adresse aus der Anfrage).
  final String adresse;
  final int sat;
  final String txid;

  /// Wie bei [Zahlungsanfrage.testnetz].
  final String? testnetz;

  /// Kennung der Anfrage, auf die er antwortet — oder null.
  final String? anfrage;

  static final _txid = RegExp(r'^[0-9a-f]{64}$');
  static final _kennung = RegExp(r'^[A-Za-z0-9_-]{1,64}$');

  /// Baut einen Beleg — oder null, wenn die Angaben nicht taugen. Die Adresse
  /// wird wie in einer Anfrage geprueft.
  static Zahlungsbeleg? baue({
    required String adresse,
    required int sat,
    required String txid,
    String? testnetz,
    String? anfrage,
  }) {
    if (sat <= 0 || sat > 2100000000000000 || !_txid.hasMatch(txid)) return null;
    if (anfrage != null && !_kennung.hasMatch(anfrage)) return null;
    final z = Zahlungsanfrage.pruefe(Waehrung.bitcoin, adresse, testnetz: testnetz);
    if (!z.ok || z.anfrage!.ziel != adresse) return null;
    return Zahlungsbeleg._(adresse, sat, txid, testnetz, anfrage);
  }

  String alsJson() => jsonEncode({
        'v': 1,
        'a': adresse,
        's': sat,
        'x': txid,
        if (testnetz != null) 't': testnetz,
        if (anfrage != null) 'r': anfrage,
      });

  static Zahlungsbeleg? lies(String? json) {
    if (json == null || json.isEmpty || json.length > 1024) return null;
    try {
      final j = jsonDecode(json);
      if (j is! Map || j['v'] != 1) return null;
      final a = j['a'], s = j['s'], x = j['x'], t = j['t'], r = j['r'];
      if (a is! String || s is! int || x is! String) return null;
      if (t != null && t is! String) return null;
      if (r != null && r is! String) return null;
      return baue(adresse: a, sat: s, txid: x, testnetz: t as String?, anfrage: r as String?);
    } on Object {
      return null;
    }
  }

  String get betragText {
    final t = sat.toString().padLeft(9, '0');
    final ganz = t.substring(0, t.length - 8);
    final bruch = t.substring(t.length - 8).replaceFirst(RegExp(r'0+$'), '');
    return '$ganz${bruch.isEmpty ? '' : '.$bruch'} BTC';
  }

  /// Was eine aeltere App zeigt.
  String alsKlartext() => [
        'Zahlung gesendet / Payment sent',
        if (testnetz != null) 'TESTNETZ $testnetz / TESTNET',
        'Bitcoin · $betragText',
        '`$adresse`',
        'txid `$txid`',
      ].join('\n');
}
