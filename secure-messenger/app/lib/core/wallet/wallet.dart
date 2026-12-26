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
import 'sendefehler.dart';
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
    this.wechselUnterwegs = 0,
  });

  final int bestaetigt;
  final int unbestaetigt;

  /// Davon eigenes Wechselgeld (die Kette 1 gibt BitDM nie heraus, dort zahlt
  /// nur diese Wallet ein). Es gehoert zum Guthaben: sonst stand nach jeder
  /// Zahlung "0 BTC" da, bis der naechste Block kam.
  final int wechselUnterwegs;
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

  /// Weiter sucht BitDM je Kette nicht. Der Server sagt, welche Adressen
  /// benutzt sind; ohne Grenze entschiede er, wie lange gesucht wird.
  static const int hoechstAdressen = 1000;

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

  /// Wie weit eine schnelle Abfrage hinter die letzte benutzte Adresse sieht.
  static const int _kurzeLuecke = 5;

  /// Adressen, die schon einmal benutzt waren: das bleiben sie, danach muss
  /// niemand mehr fragen.
  final _bekannt = <(int, int)>{};

  /// Ob die ganze Luecke seit dem Start schon einmal abgesucht wurde.
  bool _gruendlich = false;

  /// Muenzen, die diese Wallet eben ausgegeben hat. Eine Abfrage, die vor der
  /// Zahlung losging oder die der Server noch von vorher beantwortet, braechte
  /// sie zurueck — und die naechste Zahlung verdraengte dann die erste.
  final _ausgegeben = <String, DateTime>{};
  static const _ausgegebenGilt = Duration(minutes: 10);

  /// Fragt den Server: welche Adressen benutzt sind, Guthaben, Verlauf.
  ///
  /// [schnell]: fuer die Abfragen, die von selbst kommen (Oeffnen der Seite,
  /// nach dem Senden). Sie brauchen rund ein Dutzend Fragen statt vierzig;
  /// die erste seit dem Start ist immer gruendlich.
  ///
  /// [gilt] sagt, ob das Ergebnis noch jemand will. Nach dem Sperren hoert die
  /// Suche auf ([AbfrageAbgebrochen]), statt die Schluessel im Speicher zu
  /// halten.
  Future<WalletStand> aktualisiere({bool schnell = false, bool Function()? gilt}) async {
    final kurz = schnell && _gruendlich;
    final weite = kurz ? _kurzeLuecke : luecke;
    final schritt = kurz ? _kurzeLuecke : 10;
    final eigene = <String, (int, int)>{};
    final benutzt = <String>[];
    final naechste = <int, int>{};
    for (final kette in [0, 1]) {
      var i = 0;
      var frei = 0;
      var letzte = -1;
      // Mindestens bis zur hoechsten schon bekannten: hinter einem Loch faende
      // die kurze Suche sie sonst nicht wieder.
      final bis = [for (final (k, j) in _bekannt) if (k == kette) j]
          .fold(-1, (a, b) => a > b ? a : b);
      while (frei < weite || i <= bis) {
        if (!(gilt?.call() ?? true)) throw const AbfrageAbgebrochen();
        if (i >= hoechstAdressen) {
          _bekannt.removeWhere((x) => x.$1 == kette);
          throw const EsploraFehler('zu viele benutzte Adressen');
        }
        // Zehn auf einmal: eine Wallet mit wenigen Adressen ist so in zwei
        // Runden durch statt in zwanzig. Wie viele davon zugleich
        // hinausgehen, sagt der Takt (esplora_takt.dart).
        final stapel = [for (var j = i; j < i + schritt; j++) j];
        final zahlen = await Future.wait(stapel.map((j) {
          final a = adresse(kette, j);
          eigene[a] = (kette, j);
          return _bekannt.contains((kette, j))
              ? Future.value(1)
              : zugang.anzahlTransaktionen(a);
        }));
        for (var k = 0; k < stapel.length; k++) {
          if (zahlen[k] > 0) {
            benutzt.add(adresse(kette, stapel[k]));
            _bekannt.add((kette, stapel[k]));
            letzte = stapel[k];
            frei = 0;
          } else {
            frei++;
          }
        }
        i += schritt;
      }
      naechste[kette] = letzte + 1;
    }
    if (!kurz) _gruendlich = true;
    if (!(gilt?.call() ?? true)) throw const AbfrageAbgebrochen();

    final muenzen = <Muenze>[];
    final wechsel = <String>{};
    final txs = <String, Map<String, Object?>>{};
    await Future.wait(benutzt.map((a) async {
      final (kette, index) = eigene[a]!;
      for (final u in await zugang.utxos(a)) {
        if (kette == 1 && !u.bestaetigt) wechsel.add('${u.txid}:${u.vout}');
        muenzen.add(Muenze(
            txid: u.txid, vout: u.vout, wert: u.wert,
            schluessel: schluessel(kette, index), bestaetigt: u.bestaetigt));
      }
      for (final t in await zugang.transaktionen(a)) {
        final id = t['txid'];
        if (id is String) txs[id] = t;
      }
    }));
    // ERST GANZ ZUM SCHLUSS: die Zahlung kann hinausgegangen sein, waehrend
    // diese Abfrage lief.
    muenzen.removeWhere((m) => _ebenAusgegeben('${m.txid}:${m.vout}'));

    // DIE NAECHSTE ADRESSE HOECHSTENS EINE LUECKE HINTER DER LETZTEN, die in
    // einer Buchung vorkommt: so weit sucht jede Wallet mit denselben Woertern.
    final belegt = <int, int>{};
    for (final a in txs.values.expand(_genannt)) {
      if (eigene[a] case (final kette, final index)) {
        if (index > (belegt[kette] ?? -1)) belegt[kette] = index;
      }
    }
    for (final kette in [0, 1]) {
      final weit = (belegt[kette] ?? -1) + luecke;
      if (naechste[kette]! > weit) naechste[kette] = weit;
    }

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
      wechselUnterwegs: muenzen
          .where((m) => wechsel.contains('${m.txid}:${m.vout}'))
          .fold(0, (s, m) => s + m.wert),
    );
    _stand = s;
    return s;
  }

  bool _ebenAusgegeben(String muenze) {
    final seit = _ausgegeben[muenze];
    return seit != null && DateTime.now().difference(seit) < _ausgegebenGilt;
  }

  static int _zahl(Object? o) => o is num ? o.toInt() : 0;

  /// Die Adressen, an die [t] zahlt oder aus denen es zahlt.
  static Iterable<Object?> _genannt(Map<String, Object?> t) sync* {
    if (t['vout'] case final List<Object?> aus) {
      yield* aus.whereType<Map>().map((o) => o['scriptpubkey_address']);
    }
    if (t['vin'] case final List<Object?> ein) {
      yield* ein
          .whereType<Map>()
          .map((i) => i['prevout'])
          .whereType<Map>()
          .map((p) => p['scriptpubkey_address']);
    }
  }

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

  /// Schickt eine gebaute Zahlung ins Netz. Liefert die txid. Wirft wie
  /// [sendeRoh].
  Future<String> sende(GebauteZahlung z) async {
    await sendeRoh(z.hex, z.txid);
    // DIE AUSGEGEBENEN MUENZEN SOFORT WEG aus dem Stand: sonst waehlte eine
    // zweite Zahlung vor der naechsten Abfrage dieselben noch einmal, und der
    // Server lehnte sie als Doppelausgabe ab (Review von PR #51).
    final weg = {for (final m in z.eingaenge) '${m.txid}:${m.vout}'};
    final jetzt = DateTime.now();
    for (final m in weg) {
      _ausgegeben[m] = jetzt;
    }
    final s = _stand;
    if (s != null) {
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
    return z.txid;
  }

  /// Schickt die fertige Transaktion [hex] und kehrt nur zurueck, wenn der
  /// Server sie hat. Dieselbe noch einmal zu schicken ist gefahrlos: sie kann
  /// nur einmal gelten.
  ///
  /// DREI AUSGAENGE, DIE NIEMAND VERWECHSELN DARF (Nachttest vom 22.12.2026):
  ///   * [ZahlungNichtGesendet] / [WalletOhneNetz]: sicher nichts hinaus;
  ///   * [ZahlungAbgelehnt]: der Server hat geantwortet, und zwar nein;
  ///   * [ZahlungUnklar]: alles andere. Eine Antwort, die ausbleibt, sagt
  ///     nichts darueber, ob die Zahlung ankam.
  Future<void> sendeRoh(String hex, String txid) async {
    Object fehler;
    try {
      final id = await zugang.senden(hex);
      if (id == txid) return;
      // Esplora antwortet mit der txid; weicht sie ab, ist etwas sehr falsch.
      fehler = EsploraFehler('Server meldet andere txid: $id');
    } on WalletOhneNetz {
      rethrow;
    } on EsploraFehler catch (e) {
      // 429 kommt vom Tuersteher vor dem Server: er hat sie nicht angesehen.
      if (e is EsploraUnerreichbar || e.status == 429) throw ZahlungNichtGesendet(e);
      if (schonBekannt(e.text)) return;
      fehler = e;
    } on Object catch (e) {
      fehler = e;
    }
    // NACHFRAGEN, BEVOR ES "UNKLAR" HEISST: oft kam nur die Antwort nicht an.
    try {
      if (await zugang.transaktion(txid).timeout(const Duration(seconds: 10)) != null) return;
    } on Object {
      // Auch darauf keine Antwort: dann bleibt es dabei.
    }
    final status = fehler is EsploraFehler ? fehler.status : null;
    if (status != null && status >= 400 && status < 500 && status != 408) {
      throw ZahlungAbgelehnt((fehler as EsploraFehler).text, status);
    }
    throw ZahlungUnklar('$fehler', txid);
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

/// Niemand will das Ergebnis der Abfrage mehr: gesperrt, geloescht oder ein
/// anderer Server ([Wallet.aktualisiere]).
class AbfrageAbgebrochen implements Exception {
  const AbfrageAbgebrochen();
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

