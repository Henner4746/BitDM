// wallet.dart — die eingebaute Bitcoin-Wallet (EXPERIMENTELL, NICHT AUDITIERT).
//
// Was sie kann: eigene zwoelf Woerter anlegen oder einspielen, Adressen nach
// BIP84 ableiten (Native SegWit), Guthaben und Verlauf ueber einen
// Esplora-Server lesen, eine Zahlung bauen, signieren und senden.
//
// WAS SIE NIE TUT:
//   * die zwoelf Woerter der BitDM-Identitaet benutzen. Sie hat eigene, aus
//     eigenem Zufall (Bip39.generate). Werden beim Einspielen die Woerter der
//     Identitaet eingegeben, lehnt AppState das ab (wallet_ablage.dart).
//   * ohne ausdrueckliche Bestaetigung im Mainnet laufen. Vorgabe ist Signet.
//   * etwas ins Netz schicken, ohne dass der Nutzer die fertige Zahlung
//     (Ziel, Betrag, Gebuehr) gesehen und bestaetigt hat.

import 'dart:async';
import 'dart:convert';

import '../crypto/bip39.dart';
import 'adresse.dart';
import 'esplora.dart';
import 'schluessel.dart';
import 'transaktion.dart';

/// Baut den Esplora-Zugang zu [d] — Tests schieben hier eine Attrappe unter.
typedef EsploraZugangFabrik = EsploraZugang Function(WalletDaten d);

/// Was gespeichert wird: Woerter, Netz, Server. Als JSON im
/// Schluesselspeicher des Systems (wallet_ablage.dart).
class WalletDaten {
  const WalletDaten({required this.woerter, required this.netz, required this.esplora});

  final List<String> woerter;
  final BitcoinNetz netz;
  final String esplora;

  String alsJson() => jsonEncode({
        'v': 1,
        'w': woerter.join(' '),
        'n': netz.code,
        'e': esplora,
      });

  static WalletDaten? lies(String? json) {
    if (json == null) return null;
    try {
      final j = jsonDecode(json);
      if (j is! Map || j['v'] != 1) return null;
      final w = (j['w'] as String).split(' ');
      final n = BitcoinNetz.vonCode(j['n']);
      final e = j['e'];
      if (n == null || e is! String || !Bip39.validate(w)) return null;
      return WalletDaten(woerter: w, netz: n, esplora: e);
    } on Object {
      return null;
    }
  }

  WalletDaten mit({BitcoinNetz? netz, String? esplora}) => WalletDaten(
      woerter: woerter, netz: netz ?? this.netz, esplora: esplora ?? this.esplora);
}

/// Eine Buchung im Verlauf: was die Transaktion fuer DIESE Wallet bedeutet.
class WalletBuchung {
  const WalletBuchung({
    required this.txid,
    required this.saldo,
    required this.bestaetigt,
    this.hoehe,
    this.zeit,
    this.gebuehr = 0,
  });

  final String txid;

  /// Satoshi, positiv = eingegangen.
  final int saldo;
  final bool bestaetigt;
  final int? hoehe;
  final DateTime? zeit;
  final int gebuehr;
}

/// Der Stand nach einer Abfrage.
class WalletStand {
  const WalletStand({
    required this.bestaetigt,
    required this.unbestaetigt,
    required this.empfangsAdresse,
    required this.wechselAdresse,
    required this.muenzen,
    required this.verlauf,
    required this.zeit,
  });

  final int bestaetigt;
  final int unbestaetigt;
  final String empfangsAdresse;
  final String wechselAdresse;
  final List<Muenze> muenzen;
  final List<WalletBuchung> verlauf;
  final DateTime zeit;

  int get gesamt => bestaetigt + unbestaetigt;
}

class Wallet {
  Wallet._(this.daten, this._konto, this.zugang);

  final WalletDaten daten;
  final HdSchluessel _konto;
  final EsploraZugang zugang;

  BitcoinNetz get netz => daten.netz;

  /// Wie viele unbenutzte Adressen in Folge die Suche beendet (BIP44).
  static const int luecke = 20;

  /// Baut die Wallet aus [daten]. Der Seed (PBKDF2, 2048 Runden) wird hier
  /// einmal gerechnet; danach liegt nur der Kontoschluessel im Speicher.
  static Future<Wallet> aus(WalletDaten daten,
      {EsploraZugang? zugang,
      bool Function()? torAn,
      bool Function()? nahbereichAn}) async {
    final seed = await Bip39.mnemonicToSeed(daten.woerter);
    final konto = HdSchluessel.ausSeed(seed).pfad(daten.netz.kontoPfad);
    seed.fillRange(0, seed.length, 0);
    return Wallet._(daten, konto,
        zugang ?? EsploraHttp(daten.esplora, torAn: torAn, nahbereichAn: nahbereichAn));
  }

  /// Neue Woerter — aus EIGENEM Zufall, unabhaengig von allem anderen.
  static List<String> neueWoerter() => Bip39.generate();

  final _schluessel = <String, HdSchluessel>{};

  /// Kette 0 = Empfang, 1 = Wechselgeld.
  HdSchluessel schluessel(int kette, int index) => _schluessel.putIfAbsent(
      '$kette/$index', () => _konto.kind(kette).kind(index));

  String adresse(int kette, int index) =>
      p2wpkhAdresse(schluessel(kette, index).oeffentlicherSchluessel, netz);

  WalletStand? _stand;
  WalletStand? get stand => _stand;

  /// Fragt den Server: welche Adressen benutzt sind, Guthaben, Verlauf.
  Future<WalletStand> aktualisiere() async {
    final eigene = <String, (int, int)>{};
    final benutzt = <String>[];
    final naechste = <int, int>{};
    for (final kette in [0, 1]) {
      var i = 0;
      var frei = 0;
      var letzte = -1;
      while (frei < luecke) {
        // Zehn auf einmal: eine Wallet mit wenigen Adressen ist so in zwei
        // Runden durch statt in zwanzig.
        final stapel = [for (var j = i; j < i + 10; j++) j];
        final zahlen = await Future.wait(stapel.map((j) {
          final a = adresse(kette, j);
          eigene[a] = (kette, j);
          return zugang.anzahlTransaktionen(a);
        }));
        for (var k = 0; k < stapel.length; k++) {
          if (zahlen[k] > 0) {
            benutzt.add(adresse(kette, stapel[k]));
            letzte = stapel[k];
            frei = 0;
          } else {
            frei++;
          }
        }
        i += 10;
      }
      naechste[kette] = letzte + 1;
    }

    final muenzen = <Muenze>[];
    final txs = <String, Map<String, Object?>>{};
    await Future.wait(benutzt.map((a) async {
      final (kette, index) = eigene[a]!;
      for (final u in await zugang.utxos(a)) {
        muenzen.add(Muenze(
            txid: u.txid, vout: u.vout, wert: u.wert,
            schluessel: schluessel(kette, index), bestaetigt: u.bestaetigt));
      }
      for (final t in await zugang.transaktionen(a)) {
        final id = t['txid'];
        if (id is String) txs[id] = t;
      }
    }));

    final verlauf = [for (final t in txs.values) _buchung(t, eigene.keys.toSet())]
      ..sort((a, b) {
        if (a.bestaetigt != b.bestaetigt) return a.bestaetigt ? 1 : -1;
        return (b.hoehe ?? 0).compareTo(a.hoehe ?? 0);
      });
    final s = WalletStand(
      bestaetigt: muenzen.where((m) => m.bestaetigt).fold(0, (s, m) => s + m.wert),
      unbestaetigt: muenzen.where((m) => !m.bestaetigt).fold(0, (s, m) => s + m.wert),
      empfangsAdresse: adresse(0, naechste[0]!),
      wechselAdresse: adresse(1, naechste[1]!),
      muenzen: muenzen,
      verlauf: verlauf,
      zeit: DateTime.now().toUtc(),
    );
    _stand = s;
    return s;
  }

  static int _zahl(Object? o) => o is num ? o.toInt() : 0;

  static WalletBuchung _buchung(Map<String, Object?> t, Set<String> eigene) {
    var rein = 0, raus = 0;
    for (final o in (t['vout'] as List? ?? const [])) {
      if (o is Map && eigene.contains(o['scriptpubkey_address'])) rein += _zahl(o['value']);
    }
    for (final i in (t['vin'] as List? ?? const [])) {
      final p = i is Map ? i['prevout'] : null;
      if (p is Map && eigene.contains(p['scriptpubkey_address'])) raus += _zahl(p['value']);
    }
    final st = t['status'] is Map ? t['status'] as Map : const {};
    final bt = st['block_time'];
    return WalletBuchung(
      txid: t['txid'] as String,
      saldo: rein - raus,
      bestaetigt: st['confirmed'] == true,
      hoehe: st['block_height'] is int ? st['block_height'] as int : null,
      zeit: bt is int ? DateTime.fromMillisecondsSinceEpoch(bt * 1000, isUtc: true) : null,
      gebuehr: raus > 0 ? _zahl(t['fee']) : 0,
    );
  }

  /// Baut (und signiert) eine Zahlung an [ziel] — schickt sie NICHT.
  /// [betrag] in Satoshi, null = alles.
  ///
  /// Wirft [ArgumentError], wenn [ziel] keine Adresse dieses Netzes ist, und
  /// [BauFehlerException], wenn das Geld nicht reicht.
  GebauteZahlung baue({required String ziel, required int? betrag, required num satProVbyte}) {
    final s = _stand;
    if (s == null) throw StateError('erst aktualisieren');
    final skript = skriptFuer(ziel.trim(), netz);
    if (skript == null) throw ArgumentError.value(ziel, 'ziel', 'keine Adresse in ${netz.code}');
    if (satProVbyte < 1 || satProVbyte > 1000) {
      throw ArgumentError.value(satProVbyte, 'satProVbyte');
    }
    final wechsel = skriptFuer(s.wechselAdresse, netz)!;
    return baueZahlung(
        muenzen: s.muenzen, ziel: skript, betrag: betrag,
        wechselSkript: wechsel, satProVbyte: satProVbyte);
  }

  /// Schickt eine gebaute Zahlung ins Netz. Liefert die txid.
  Future<String> sende(GebauteZahlung z) async {
    final id = await zugang.senden(z.hex);
    if (id != z.txid) {
      // Esplora antwortet mit der txid; weicht sie ab, ist etwas sehr falsch.
      throw EsploraFehler('Server meldet andere txid: $id');
    }
    // DIE AUSGEGEBENEN MUENZEN SOFORT WEG aus dem Stand: sonst waehlte eine
    // zweite Zahlung vor der naechsten Abfrage dieselben noch einmal, und der
    // Server lehnte sie als Doppelausgabe ab (Review von PR #51).
    final s = _stand;
    if (s != null) {
      final weg = {for (final m in z.eingaenge) '${m.txid}:${m.vout}'};
      final rest = [for (final m in s.muenzen) if (!weg.contains('${m.txid}:${m.vout}')) m];
      _stand = WalletStand(
        bestaetigt: rest.where((m) => m.bestaetigt).fold(0, (a, m) => a + m.wert),
        unbestaetigt: rest.where((m) => !m.bestaetigt).fold(0, (a, m) => a + m.wert),
        empfangsAdresse: s.empfangsAdresse,
        wechselAdresse: s.wechselAdresse,
        muenzen: rest,
        verlauf: s.verlauf,
        zeit: s.zeit,
      );
    }
    return id;
  }

  /// Wie viele Bestaetigungen [txid] hat (0 = im Mempool), null = unbekannt.
  /// Dazu, wie viel davon an [adresse] ging.
  Future<({int? bestaetigungen, int anAdresse, DateTime? zeit})> pruefeZahlung(
      String txid, String adresse) async {
    final t = await zugang.transaktion(txid);
    if (t == null) return (bestaetigungen: null, anAdresse: 0, zeit: null);
    var an = 0;
    for (final o in (t['vout'] as List? ?? const [])) {
      if (o is Map && o['scriptpubkey_address'] == adresse) an += _zahl(o['value']);
    }
    final st = t['status'] is Map ? t['status'] as Map : const {};
    if (st['confirmed'] != true) return (bestaetigungen: 0, anAdresse: an, zeit: null);
    final h = await zugang.blockhoehe();
    final bt = st['block_time'];
    return (
      bestaetigungen: h - _zahl(st['block_height']) + 1,
      anAdresse: an,
      zeit: bt is int ? DateTime.fromMillisecondsSinceEpoch(bt * 1000, isUtc: true) : null,
    );
  }

  /// Gebuehrensaetze fuer schnell (1-2 Bloecke), normal (6), langsam (24+).
  Future<({double schnell, double normal, double langsam})> gebuehren() async {
    final g = await zugang.gebuehren();
    double nimm(List<int> ziele, double sonst) {
      for (final z in ziele) {
        final v = g[z];
        if (v != null && v > 0) return v < 1 ? 1 : v;
      }
      return sonst;
    }
    return (
      schnell: nimm([1, 2, 3], 5),
      normal: nimm([6, 5, 4], 2),
      langsam: nimm([24, 144, 25, 12], 1),
    );
  }
}

/// Satoshi als BTC-Text ohne Nullen hinten.
String btcText(int sat) {
  final neg = sat < 0;
  final t = sat.abs().toString().padLeft(9, '0');
  final ganz = t.substring(0, t.length - 8);
  final bruch = t.substring(t.length - 8).replaceFirst(RegExp(r'0+$'), '');
  return '${neg ? '-' : ''}$ganz${bruch.isEmpty ? '' : '.$bruch'}';
}

/// "0.0015" (BTC) → Satoshi, oder null.
int? satAusBtc(String text) {
  final t = text.trim().replaceFirst(',', '.');
  final m = RegExp(r'^([0-9]{1,8})(?:\.([0-9]{1,8}))?$').firstMatch(t);
  if (m == null) return null;
  final v = int.parse(m.group(1)!) * 100000000 +
      int.parse((m.group(2) ?? '').padRight(8, '0'));
  return v > 0 && v <= 2100000000000000 ? v : null;
}

