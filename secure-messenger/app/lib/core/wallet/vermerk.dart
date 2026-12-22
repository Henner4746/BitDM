// vermerk.dart — was ueber eine eigene Zahlung festgehalten wird, damit
// niemand sie aus Versehen zweimal schickt.
//
// VOR DEM SENDEN GESCHRIEBEN, nicht danach: bricht die Verbindung ab oder
// beendet Android die App, weiss BitDM nach dem Neustart trotzdem, dass da
// eine Zahlung unterwegs sein koennte. Der Beleg im Chat allein reicht nicht:
// er entsteht erst nach der Antwort des Servers, und er laesst sich loeschen.
//
// Liegt als JSON in der verschluesselten Datenbank (MessengerCore
// .walletVermerke), nicht bei den Woertern der Wallet: deren Eintrag wird nie
// ohne Not neu geschrieben.

import 'dart:convert';

class WalletVermerk {
  const WalletVermerk({
    required this.txid,
    required this.ziel,
    required this.sat,
    required this.netz,
    required this.zeit,
    this.chat,
    this.anfrage,
    this.hex,
    this.beleg = false,
  });

  final String txid;
  final String ziel;
  final int sat;

  /// [BitcoinNetz.code].
  final String netz;
  final DateTime zeit;

  /// Die Anfrage im Chat, zu der sie gehoert — oder beides null.
  final String? chat;
  final String? anfrage;

  /// Die fertige Transaktion, SOLANGE UNKLAR IST, ob sie ankam: genau diese
  /// noch einmal zu schicken kann nie doppelt zahlen. Danach null.
  final String? hex;

  /// Ob der Beleg im Chat steht.
  final bool beleg;

  bool get unklar => hex != null;

  WalletVermerk angekommen({required bool beleg}) => WalletVermerk(
      txid: txid, ziel: ziel, sat: sat, netz: netz, zeit: zeit,
      chat: chat, anfrage: anfrage, beleg: beleg);

  Map<String, Object?> _alsMap() => {
        'x': txid,
        'a': ziel,
        's': sat,
        'n': netz,
        'z': zeit.millisecondsSinceEpoch,
        'c': ?chat,
        'r': ?anfrage,
        'h': ?hex,
        if (beleg) 'b': 1,
      };

  static WalletVermerk? _lies(Object? o) => switch (o) {
        {
          'x': final String x,
          'a': final String a,
          's': final int s,
          'n': final String n,
          'z': final int z,
        } =>
          WalletVermerk(
              txid: x,
              ziel: a,
              sat: s,
              netz: n,
              zeit: DateTime.fromMillisecondsSinceEpoch(z, isUtc: true),
              chat: o['c'] as String?,
              anfrage: o['r'] as String?,
              hex: o['h'] as String?,
              beleg: o['b'] == 1),
        _ => null,
      };

  /// So viele abgeschlossene bleiben stehen; unklare immer.
  static const _hoechstens = 300;

  static String alsJson(List<WalletVermerk> alle) {
    final zuviel = alle.length - _hoechstens;
    var weg = 0;
    return jsonEncode([
      for (final v in alle)
        if (v.unklar || weg++ >= zuviel) v._alsMap(),
    ]);
  }

  static List<WalletVermerk> liesAlle(String? json) {
    if (json == null || json.isEmpty) return const [];
    try {
      return [for (final o in jsonDecode(json) as List) ?_lies(o)];
    } on Object {
      return const [];
    }
  }
}
