// esplora.dart — mit einem Esplora-Server reden (Blockstream/mempool.space-API).
//
// DER SERVER SIEHT, WELCHE ADRESSEN DIESE WALLET ABFRAGT, und von welcher IP.
// Das ist der Preis einer leichten Wallet ohne eigenen Knoten; die Oberflaeche
// sagt es und laesst den Server einstellen (eigener Knoten, eigenes Esplora
// oder mempool.space). Nachrichten, Kontakte und die Identitaet gehen hier nie
// mit — nur Adressen, Transaktionen und Gebuehrenfragen.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../net/eigenes_netz.dart';
import 'esplora_takt.dart';

/// Was die Wallet vom Netz braucht. Eine Schnittstelle, damit Tests einen
/// Server ohne Netz unterschieben koennen.
abstract class EsploraZugang {
  /// Wie viele Transaktionen es zu [adresse] gibt (bestaetigt + Mempool).
  Future<int> anzahlTransaktionen(String adresse);

  /// Die unverbrauchten Ausgaenge an [adresse].
  Future<List<Utxo>> utxos(String adresse);

  /// Die Transaktionen zu [adresse], neueste zuerst (hoechstens 25 + Mempool).
  Future<List<Map<String, Object?>>> transaktionen(String adresse);

  /// Eine Transaktion als JSON — oder null, wenn der Server sie nicht kennt.
  Future<Map<String, Object?>?> transaktion(String txid);

  Future<int> blockhoehe();

  /// Ziel in Bloecken → sat/vB.
  Future<Map<int, double>> gebuehren();

  /// Schickt die Transaktion ins Netz. Liefert die txid.
  Future<String> senden(String rohHex);
}

class Utxo {
  const Utxo(this.txid, this.vout, this.wert, this.bestaetigt);
  final String txid;
  final int vout;
  final int wert;
  final bool bestaetigt;
}

class EsploraFehler implements Exception {
  const EsploraFehler(this.text, [this.status, this.warten]);
  final String text;
  final int? status;

  /// Wie lange der Server bei 429 um Ruhe bittet (Retry-After), oder null.
  final Duration? warten;
  @override
  String toString() => 'EsploraFehler(${status ?? '-'}): $text';
}

/// Es kam gar keine Verbindung zustande. DARAN HAENGT MEHR ALS EIN SATZ: nur
/// hier ist sicher, dass nichts hinausging (Wallet.sendeRoh).
class EsploraUnerreichbar extends EsploraFehler {
  const EsploraUnerreichbar(super.text);
}

/// Geworfen, solange die Wallet GAR KEINEN Server fragen darf. Kein
/// Netzfehler, sondern eine Einstellung — [text] ist der Schluessel des
/// Satzes, der das sagt.
sealed class WalletOhneNetz implements Exception {
  const WalletOhneNetz(this.text);
  final String text;
}

/// Solange BitDM ueber Tor laufen soll: dart:io spricht kein SOCKS5, und ein
/// stiller Weg vorbei an Tor verriete IP und Adressen zugleich (Review von
/// PR #51).
class TorGesperrt extends WalletOhneNetz {
  const TorGesperrt() : super('walletTor');
}

/// Solange "Nur in der Naehe" an ist. Der Schalter verspricht "ueberhaupt
/// keinen Server"; bis 2.2.0 fragte die Wallet trotzdem (Nachttest vom
/// 22.12.2026) und zeigte dem Wallet-Server IP und Adressen.
class NahbereichGesperrt extends WalletOhneNetz {
  const NahbereichGesperrt() : super('n_sicher.walletNahbereich');
}

/// Ob [url] als Esplora-Server taugt: https, oder http nur auf diesem
/// Geraet, im eigenen Netz oder zu einer .onion-Adresse.
bool esploraUrlTaugt(String url) {
  final u = Uri.tryParse(url.trim());
  if (u == null) return false;
  return serverWegTaugt(u);
}

/// Esplora ueber HTTP(S). Nicht im Browser (dart:io).
class EsploraHttp implements EsploraZugang {
  EsploraHttp(String basis,
      {HttpClient? client, this.torAn, this.nahbereichAn, EsploraTakt? takt})
      : basis = basis.endsWith('/') ? basis.substring(0, basis.length - 1) : basis,
        _takt = takt ?? EsploraTakt(),
        _client = client ?? (HttpClient()..connectionTimeout = const Duration(seconds: 15));

  final String basis;
  final HttpClient _client;
  final EsploraTakt _takt;

  /// Liefert true, solange BitDM ueber Tor laufen soll — dann [TorGesperrt].
  final bool Function()? torAn;

  /// Liefert true, solange "Nur in der Naehe" an ist — dann
  /// [NahbereichGesperrt].
  final bool Function()? nahbereichAn;

  /// Antworten sind klein; mehr als 4 MiB ist kein Esplora.
  static const int _hoechstens = 4 << 20;

  /// Alles geht durch den Takt. Eine Zahlung vor den Fragen, die schon warten.
  /// Sie nach einem 429 noch einmal zu schicken ist harmlos: dieselbe
  /// Transaktion kann nur einmal gelten.
  Future<String> _hole(String pfad, {String? post}) =>
      _takt.nimm(() => _einmal(pfad, post: post), vorrang: post != null);

  Future<String> _einmal(String pfad, {String? post}) async {
    if (nahbereichAn?.call() ?? false) throw const NahbereichGesperrt();
    if (torAn?.call() ?? false) throw const TorGesperrt();
    if (!esploraUrlTaugt(basis)) throw const EsploraFehler('https erforderlich');
    final uri = Uri.parse('$basis$pfad');
    final HttpClientRequest anfrage;
    try {
      anfrage = post == null ? await _client.getUrl(uri) : await _client.postUrl(uri);
    } on Object catch (e) {
      throw EsploraUnerreichbar('$e');
    }
    anfrage.headers.set(HttpHeaders.userAgentHeader, 'BitDM');
    if (post != null) {
      // Mit Laenge statt "chunked": nicht jeder Server vor einem Knoten
      // versteht Teilstuecke (der Regtest-Pruefstand tat es nicht).
      final bytes = utf8.encode(post);
      anfrage.headers.contentType = ContentType.text;
      anfrage.contentLength = bytes.length;
      anfrage.add(bytes);
    }
    final antwort = await anfrage.close().timeout(const Duration(seconds: 30));
    final teile = <int>[];
    // Auch mitten in der Antwort kann ein Server stehenbleiben.
    await for (final s in antwort.timeout(const Duration(seconds: 30))) {
      teile.addAll(s);
      if (teile.length > _hoechstens) throw const EsploraFehler('Antwort zu gross');
    }
    final text = utf8.decode(teile, allowMalformed: true);
    if (antwort.statusCode != 200) {
      final sek = int.tryParse(antwort.headers.value(HttpHeaders.retryAfterHeader) ?? '');
      throw EsploraFehler(text.length > 300 ? text.substring(0, 300) : text,
          antwort.statusCode, sek == null ? null : Duration(seconds: sek));
    }
    return text;
  }

  Future<Object?> _json(String pfad) async => jsonDecode(await _hole(pfad));

  static int _zahl(Object? o) => o is int ? o : (o is num ? o.toInt() : 0);

  @override
  Future<int> anzahlTransaktionen(String adresse) async {
    final j = await _json('/address/${Uri.encodeComponent(adresse)}');
    if (j is! Map) throw const EsploraFehler('kein Objekt');
    final c = j['chain_stats'], m = j['mempool_stats'];
    return (c is Map ? _zahl(c['tx_count']) : 0) + (m is Map ? _zahl(m['tx_count']) : 0);
  }

  @override
  Future<List<Utxo>> utxos(String adresse) async {
    final j = await _json('/address/${Uri.encodeComponent(adresse)}/utxo');
    if (j is! List) throw const EsploraFehler('keine Liste');
    return [
      for (final u in j)
        if (u is Map && u['txid'] is String)
          Utxo(u['txid'] as String, _zahl(u['vout']), _zahl(u['value']),
              (u['status'] is Map) && (u['status'] as Map)['confirmed'] == true),
    ];
  }

  @override
  Future<List<Map<String, Object?>>> transaktionen(String adresse) async {
    final j = await _json('/address/${Uri.encodeComponent(adresse)}/txs');
    if (j is! List) throw const EsploraFehler('keine Liste');
    return [for (final t in j) if (t is Map) t.cast<String, Object?>()];
  }

  @override
  Future<Map<String, Object?>?> transaktion(String txid) async {
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(txid)) return null;
    try {
      final j = await _json('/tx/$txid');
      return j is Map ? j.cast<String, Object?>() : null;
    } on EsploraFehler catch (e) {
      if (e.status == 404 || e.status == 400) return null;
      rethrow;
    }
  }

  @override
  Future<int> blockhoehe() async => int.parse((await _hole('/blocks/tip/height')).trim());

  @override
  Future<Map<int, double>> gebuehren() async {
    final j = await _json('/fee-estimates');
    if (j is! Map) throw const EsploraFehler('kein Objekt');
    return {
      for (final e in j.entries)
        if (int.tryParse('${e.key}') != null && e.value is num)
          int.parse('${e.key}'): (e.value as num).toDouble(),
    };
  }

  @override
  Future<String> senden(String rohHex) async => (await _hole('/tx', post: rohHex)).trim();
}
