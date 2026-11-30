// esplora_attrappe.dart — ein Esplora-Server ohne Netz fuer Wallet-Tests.

import 'package:bitdm/core/wallet/esplora.dart';
import 'package:bitdm/core/wallet/schluessel.dart' show sha256d;

/// Ein Esplora ohne Netz: Adresse → (Anzahl Transaktionen, UTXOs).
class EsploraAttrappe implements EsploraZugang {
  final anzahl = <String, int>{};
  final muenzen = <String, List<Utxo>>{};
  final gesendet = <String>[];
  String? antwortTxid;

  /// Antwortet wie ein echter Server mit der txid der gesendeten Bytes.
  bool echo = false;

  @override
  Future<int> anzahlTransaktionen(String a) async => anzahl[a] ?? 0;
  @override
  Future<List<Utxo>> utxos(String a) async => muenzen[a] ?? const [];
  @override
  Future<List<Map<String, Object?>>> transaktionen(String a) async => const [];
  final txs = <String, Map<String, Object?>>{};
  @override
  Future<Map<String, Object?>?> transaktion(String txid) async => txs[txid];
  @override
  Future<int> blockhoehe() async => 100;
  @override
  Future<Map<int, double>> gebuehren() async => {1: 12.5, 6: 4.0, 144: 1.0};
  @override
  Future<String> senden(String roh) async {
    gesendet.add(roh);
    return antwortTxid ?? (echo ? txidAusRoh(roh) : '');
  }
}


/// Die txid einer SegWit-Transaktion: SHA-256d ohne Marke und Zeugen.
String txidAusRoh(String hex) {
  final b = [for (var i = 0; i < hex.length; i += 2) int.parse(hex.substring(i, i + 2), radix: 16)];
  var o = 4;
  final segwit = b[4] == 0 && b[5] == 1;
  if (segwit) o += 2;
  int varint() {
    final v = b[o++];
    if (v < 0xfd) return v;
    final n = b[o] | (b[o + 1] << 8);
    o += 2;
    return n;
  }
  final anfang = o;
  final ein = varint();
  for (var i = 0; i < ein; i++) {
    o += 36;
    // ERST lesen, DANN addieren: "o += varint()" liest o vor dem Weiterzaehlen.
    final skript = varint();
    o += skript + 4;
  }
  final aus = varint();
  for (var i = 0; i < aus; i++) {
    o += 8;
    final skript = varint();
    o += skript;
  }
  final ende = o;
  final ohne = [...b.sublist(0, 4), ...b.sublist(anfang, ende), ...b.sublist(b.length - 4)];
  return sha256d(ohne).reversed.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
}
