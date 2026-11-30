// zahlungsanfrage.dart — eine Empfangsadresse oder Rechnung als Nachricht.
//
// ════════════════════════════════════════════════════════ WAS DAS IST, WAS NICHT
//
// Jemand schickt in einer Unterhaltung, WOHIN er Geld haben moechte: eine
// Bitcoin-Adresse, eine Lightning-Rechnung oder eine Monero-Adresse, auf
// Wunsch mit Betrag und Notiz. Der Empfaenger sieht eine Karte mit QR-Code,
// kann die Adresse kopieren oder seine EIGENE Wallet-App damit oeffnen.
//
// BITDM IST KEINE WALLET. Es verwahrt kein Geld, kennt keine privaten
// Schluessel, fragt keine Guthaben ab und spricht mit keinem Knoten, keinem
// Block-Explorer, keiner Boerse. Diese Datei rechnet nur nach, ob eine
// Zeichenkette eine gueltige Adresse ist — ohne Netz, auf dem Geraet.
//
// UND SIE KOMMT NICHT IN DIE NAEHE DER 12 WOERTER. Die Identitaet von BitDM
// entsteht aus einer BIP39-Phrase, und dieselbe Art Phrase ist auch der
// Generalschluessel jeder Bitcoin-Wallet. Daraus Zahlungsschluessel
// abzuleiten waere technisch ein Einzeiler — und hiesse, dass jeder, der je
// die Woerter gesehen hat, auch an das Geld kaeme, und dass eine Adresse
// die Identitaet verraten koennte. Deshalb importiert nichts unter
// lib/core/zahlung/ etwas aus der Schluesselableitung; ein Test liest die
// Importzeilen nach (test/zahlung/zahlung_ohne_identitaet_test.dart). Die
// Wortliste wird nur benutzt, um eine versehentlich eingefuegte Phrase
// ABZUWEISEN (siehe [siehtAusWieWoerter]).
//
// ═══════════════════════════════════════════════════════════ WIE ES REIST
//
// Als gewoehnliche Textnachricht (PayloadKind.text), deren Text eine lesbare
// Fassung ist ([alsKlartext]) — mit dem Zahlungslink darin. Die
// eigentlichen Daten stehen daneben im Feld `z` der Nutzlast ([alsJson]).
// Eine aeltere App kennt `z` nicht, ueberliest es und zeigt den Text: der
// Empfaenger sieht, dass und wohin jemand Geld moechte, und kann den Link
// abschreiben. Eine neue Art (Code 21) haette eine alte App still
// VERWORFEN (payload.dart, PayloadKind.byCode) — der Absender saehe zwei
// Haken, der Empfaenger nichts.
//
// `v` ist die Fassung dieses Formats. Diese App liest nur 1; eine spaetere
// Fassung, die sie nicht versteht, landet als Text im Verlauf statt als
// Karte mit halb verstandenen Angaben.

import 'dart:convert';

import '../crypto/wordlist_english.dart';
import 'base58.dart';
import 'bech32.dart';

/// Was angefragt wird. Die Codes reisen mit und duerfen sich nie aendern.
enum Waehrung {
  bitcoin('btc', 'Bitcoin', 'BTC', 8),
  lightning('ln', 'Lightning', 'BTC', 11),
  monero('xmr', 'Monero', 'XMR', 12);

  const Waehrung(this.code, this.anzeigename, this.einheit, this.nachkomma);

  /// Steht im Feld `w`.
  final String code;

  /// Der Name in der Oberflaeche — in jeder Sprache derselbe.
  final String anzeigename;

  /// Die Einheit hinter dem Betrag.
  final String einheit;

  /// Wie viele Nachkommastellen die kleinste Einheit hat (Satoshi:
  /// 8, Millisatoshi: 11, Piconero: 12).
  final int nachkomma;

  /// Das Schema des Zahlungslinks: BIP21, BOLT11, Monero-URI.
  String get schema => switch (this) {
        Waehrung.bitcoin => 'bitcoin',
        Waehrung.lightning => 'lightning',
        Waehrung.monero => 'monero',
      };

  static Waehrung? vonCode(Object? c) {
    for (final w in values) {
      if (w.code == c) return w;
    }
    return null;
  }
}

/// Warum eine Eingabe keine Zahlungsanfrage ergibt. Die Oberflaeche macht
/// daraus einen Satz (data.dart, `payErr_<name>`).
enum ZahlungsFehler {
  /// Nichts eingegeben.
  leer,

  /// Keine Adresse oder Rechnung dieser Waehrung.
  unbekannt,

  /// Aussehen stimmt, Pruefsumme nicht — fast immer ein Tippfehler.
  pruefsumme,

  /// Testnetz, Regtest oder Stagenet. Dorthin geschicktes echtes Geld
  /// gibt es nicht, und umgekehrt waere eine Testadresse in einer echten
  /// Wallet ein Fehler, den man erst nach dem Senden bemerkt.
  testnetz,

  /// Eine gueltige Adresse — aber einer ANDEREN Waehrung als gewaehlt.
  falscheWaehrung,

  /// Kein tauglicher Betrag (keine Zahl, zu viele Nachkommastellen, null,
  /// mehr als es von der Waehrung je geben kann).
  betrag,

  /// Notiz zu lang.
  notiz,

  /// Die Lightning-Rechnung ist schon abgelaufen.
  abgelaufen,

  /// Die Eingabe sieht aus wie Wiederherstellungswoerter.
  woerter,
}

/// Das Ergebnis von [Zahlungsanfrage.pruefe]: entweder eine Anfrage oder ein
/// Fehler — und welche Waehrung die Eingabe zu sein scheint.
class ZahlungsPruefung {
  const ZahlungsPruefung._(this.anfrage, this.fehler, this.erkannt);
  final Zahlungsanfrage? anfrage;
  final ZahlungsFehler? fehler;

  /// Welche Waehrung die Eingabe nach ihrem Aussehen ist, sofern erkennbar.
  /// Die Oberflaeche schaltet damit beim Einfuegen von selbst um.
  final Waehrung? erkannt;

  bool get ok => anfrage != null;
}

/// Die Angaben einer Lightning-Rechnung, soweit die Karte sie zeigt.
///
/// DIE SIGNATUR WIRD NICHT GEPRUEFT. Sie beweist nur, dass der Knoten im
/// Feld `n` (oder der aus ihr errechnete) die Rechnung ausgestellt hat —
/// und diesen Knoten kennt hier niemand. Die Wallet prueft sie ohnehin vor
/// dem Bezahlen. Was diese Datei schuetzt, ist die Bech32-Pruefsumme gegen
/// Tippfehler, das Netz (nur Mainnet) und die Frist.
class LightningRechnung {
  const LightningRechnung({
    required this.betragMsat,
    required this.erstellt,
    required this.gueltig,
    this.beschreibung,
  });

  /// Betrag in Millisatoshi, oder null bei einer Rechnung ohne Betrag.
  final BigInt? betragMsat;
  final DateTime erstellt;
  final Duration gueltig;

  /// Die Beschreibung aus dem Feld `d`, bereinigt — oder null (auch, wenn
  /// nur ein Hash `h` darin steht).
  final String? beschreibung;

  DateTime get ablauf => erstellt.add(gueltig);
  bool abgelaufen(DateTime jetzt) => !jetzt.toUtc().isBefore(ablauf);

  /// Die laengste Rechnung, die angenommen wird. BOLT11 kennt keine Grenze;
  /// mit vielen Routenhinweisen kommen echte Rechnungen auf gut 1000
  /// Zeichen. 2048 passt noch gut in einen QR-Code (alphanumerisch, Stufe
  /// M: bis 3391 Zeichen) und in eine Nachricht (kMaxTextBytes = 4096).
  static const int maxLaenge = 2048;

  static ({LightningRechnung? rechnung, ZahlungsFehler? fehler}) lies(
      String s) {
    ({LightningRechnung? rechnung, ZahlungsFehler? fehler}) fehler(
            ZahlungsFehler f) =>
        (rechnung: null, fehler: f);
    final klein = s.toLowerCase();
    if (!klein.startsWith('ln')) return fehler(ZahlungsFehler.unbekannt);
    // REGTEST VOR MAINNET PRUEFEN: "lnbcrt" beginnt mit "lnbc".
    if (klein.startsWith('lnbcrt') ||
        klein.startsWith('lntb') ||
        klein.startsWith('lnsb')) {
      return fehler(ZahlungsFehler.testnetz);
    }
    if (!klein.startsWith('lnbc')) return fehler(ZahlungsFehler.unbekannt);
    final t = bech32Lesen(s, hoechstens: maxLaenge);
    if (t == null || t.art != Bech32Art.bech32) {
      return fehler(ZahlungsFehler.pruefsumme);
    }
    final m = RegExp(r'^lnbc(?:([1-9][0-9]*)([munp]?))?$').firstMatch(t.hrp);
    if (m == null) return fehler(ZahlungsFehler.unbekannt);
    BigInt? msat;
    if (m.group(1) != null) {
      final n = BigInt.parse(m.group(1)!);
      msat = switch (m.group(2)) {
        'm' => n * BigInt.from(100000000),
        'u' => n * BigInt.from(100000),
        'n' => n * BigInt.from(100),
        // "p" ist ein Zehntel Millisatoshi; BOLT11 verlangt, dass es aufgeht.
        'p' => n % BigInt.from(10) == BigInt.zero ? n ~/ BigInt.from(10) : null,
        _ => n * BigInt.from(100000000000),
      };
      if (msat == null) return fehler(ZahlungsFehler.unbekannt);
      if (msat > _maxMsat) return fehler(ZahlungsFehler.betrag);
    }
    final w = t.woerter;
    // 35 Bit Zeitstempel vorn, 520 Bit (104 Woerter) Signatur hinten.
    if (w.length < 7 + 104) return fehler(ZahlungsFehler.unbekannt);
    var zeit = 0;
    for (var i = 0; i < 7; i++) {
      zeit = zeit * 32 + w[i];
    }
    // Wie oft die Pflichtfelder vorkommen. BOLT11: GENAU EIN Zahlungs-Hash
    // `p` und GENAU EIN Zahlungsgeheimnis `s`, je 52 Woerter; zwei
    // verschiedene `p` waeren zwei Rechnungen in einer, und welche die
    // Wallet nimmt, wuesste niemand vorher.
    var hash = 0;
    var geheimnis = 0;
    var beschreibungsHash = false;
    String? beschreibung;
    int? frist;
    var i = 7;
    final ende = w.length - 104;
    while (i < ende) {
      if (i + 3 > ende) return fehler(ZahlungsFehler.unbekannt);
      final typ = w[i];
      final laenge = w[i + 1] * 32 + w[i + 2];
      final von = i + 3;
      final bis = von + laenge;
      if (bis > ende) return fehler(ZahlungsFehler.unbekannt);
      final feld = w.sublist(von, bis);
      switch (bech32Alphabet[typ]) {
        case 'p':
          // Ein Feld mit falscher Laenge ueberspringt ein Leser laut BOLT11.
          if (laenge == 52) hash++;
        case 's':
          if (laenge == 52) geheimnis++;
        case 'n':
          // Der Knotenschluessel: 33 Byte = 53 Woerter, sonst ungueltig.
          if (laenge != 53) return fehler(ZahlungsFehler.unbekannt);
        case 'h':
          if (laenge == 52) beschreibungsHash = true;
        case 'd':
          final bytes = bitsUmpacken(feld, 5, 8);
          if (bytes == null) return fehler(ZahlungsFehler.unbekannt);
          try {
            beschreibung = utf8.decode(bytes);
          } on FormatException {
            return fehler(ZahlungsFehler.unbekannt);
          }
        case 'x':
          if (laenge > 7) return fehler(ZahlungsFehler.unbekannt);
          var x = 0;
          for (final v in feld) {
            x = x * 32 + v;
          }
          frist = x;
      }
      i = bis;
    }
    if (hash != 1 || geheimnis != 1) return fehler(ZahlungsFehler.unbekannt);
    if (beschreibung == null && !beschreibungsHash) {
      return fehler(ZahlungsFehler.unbekannt);
    }
    final sauber =
        beschreibung == null ? null : Zahlungsanfrage.bereinigeText(beschreibung);
    return (
      rechnung: LightningRechnung(
        betragMsat: msat,
        erstellt: DateTime.fromMillisecondsSinceEpoch(zeit * 1000, isUtc: true),
        // Hoechstens zehn Jahre: eine absurde Frist soll beim Rechnen nicht
        // ueberlaufen und wird ohnehin nie erreicht.
        gueltig: Duration(seconds: (frist ?? 3600).clamp(0, 315360000)),
        beschreibung: (sauber == null || sauber.isEmpty) ? null : sauber,
      ),
      fehler: null,
    );
  }

  /// 21 Millionen BTC in Millisatoshi.
  static final BigInt _maxMsat = BigInt.from(21000000) * BigInt.from(100000000000);
}

/// Eine Zahlungsanfrage: Waehrung, Ziel, wahlweise Betrag und Notiz.
///
/// UNVERAENDERLICH NACH DEM ABSENDEN. Eine Bearbeitung, die nachtraeglich die
/// Adresse austauscht, waere der naheliegende Betrug — der Empfaenger hat sie
/// vielleicht schon mit dem Absender abgeglichen. Der Kern nimmt
/// Bearbeitungen deshalb nur fuer MessageKind.text an.
class Zahlungsanfrage {
  const Zahlungsanfrage._(this.waehrung, this.ziel, this.betrag, this.notiz,
      [this.testnetz]);

  final Waehrung waehrung;

  /// Adresse oder Rechnung in der kanonischen Schreibweise: Bech32 klein,
  /// Base58 wie es ist.
  final String ziel;

  /// Der Betrag als Dezimalzahl in der Haupteinheit ("0.0015"), ohne
  /// ueberfluessige Nullen — oder null (offen). Bei Lightning immer null: der
  /// Betrag steht in der Rechnung.
  final String? betrag;

  /// Eine kurze Notiz, bereinigt — oder null.
  final String? notiz;

  /// Nur Bitcoin: ein TESTNETZ ('test', 'signet', 'regtest') — oder null
  /// (Mainnet). Steht als `t` im Format und nur, wenn der Absender es
  /// ausdruecklich so gemeint hat (Anfrage aus der eingebauten Wallet in
  /// einem Testnetz). Ohne `t` wird jede Testadresse abgewiesen wie bisher;
  /// eine App ohne diese Kennung (Fassung mit nur Stufe 1/2) zeigt sie als
  /// Text, weil sie die Adresse nicht annimmt. Die Karte warnt gross.
  final String? testnetz;

  static const testnetze = {'test', 'signet', 'regtest'};

  /// Die Fassung des Formats in `v`.
  static const int fassung = 1;

  /// Die laengste Notiz, in Zeichen.
  static const int maxNotiz = 140;

  // ═══════════════════════════════════════════════════════════ Eingabe

  /// Prueft, was jemand eingegeben oder eingefuegt hat.
  ///
  /// Grosszuegig beim Format der EINGABE: Leerzeichen und Zeilenumbrueche in
  /// der Adresse (aus einer Mail kopiert), unsichtbare Zeichen, ein
  /// vorangestellter Zahlungslink ("bitcoin:…?amount=…"), ein Komma statt
  /// eines Punkts im Betrag. Streng bei der SACHE: Pruefsumme, Netz,
  /// Laengen, Betrag.
  static ZahlungsPruefung pruefe(
    Waehrung waehrung,
    String zielEingabe, {
    String betragEingabe = '',
    String notizEingabe = '',
    DateTime? jetzt,
    String? testnetz,
  }) {
    if (testnetz != null &&
        (waehrung != Waehrung.bitcoin || !testnetze.contains(testnetz))) {
      throw ArgumentError.value(testnetz, 'testnetz');
    }
    ZahlungsPruefung fehler(ZahlungsFehler f, [Waehrung? erkannt]) =>
        ZahlungsPruefung._(null, f, erkannt);

    if (siehtAusWieWoerter(zielEingabe) || siehtAusWieWoerter(notizEingabe)) {
      return fehler(ZahlungsFehler.woerter);
    }
    var ziel = zielEingabe
        .replaceAll(_unsichtbar, '')
        .replaceAll(_tagZeichen, '')
        .replaceAll(RegExp(r'\s'), '');
    if (ziel.isEmpty) return fehler(ZahlungsFehler.leer);

    // Ein eingefuegter Zahlungslink: Schema ab, Betrag aus der Abfrage.
    var betrag = betragEingabe.trim();
    final schemaTreffer = RegExp(r'^(bitcoin|lightning|monero):(.*)$',
            caseSensitive: false)
        .firstMatch(ziel);
    if (schemaTreffer != null) {
      final rest = schemaTreffer.group(2)!;
      final frage = rest.indexOf('?');
      ziel = frage < 0 ? rest : rest.substring(0, frage);
      if (frage >= 0 && betrag.isEmpty) {
        final Map<String, String> abfrage;
        try {
          abfrage = Uri.splitQueryString(rest.substring(frage + 1));
        } on Object {
          return fehler(ZahlungsFehler.unbekannt);
        }
        betrag = abfrage['amount'] ?? abfrage['tx_amount'] ?? '';
      }
    }
    if (ziel.isEmpty) return fehler(ZahlungsFehler.leer);
    // Was nach dem Bereinigen nicht sichtbares ASCII ist, gehoert in keine
    // dieser Adressen — etwa ein kyrillisches "\u0430", das wie ein "a" aussieht.
    if (ziel.codeUnits.any((c) => c < 0x21 || c > 0x7e)) {
      return fehler(ZahlungsFehler.unbekannt);
    }

    final erkannt = erkenne(ziel);
    final geprueft = _pruefeZiel(waehrung, ziel, testnetz);
    if (geprueft.fehler != null) {
      // Eine einwandfreie Adresse der FALSCHEN Waehrung sagt das so — und
      // nicht "unbekanntes Format", als waere sie kaputt.
      if (erkannt != null &&
          erkannt != waehrung &&
          _pruefeZiel(erkannt, ziel).fehler == null) {
        return fehler(ZahlungsFehler.falscheWaehrung, erkannt);
      }
      return fehler(geprueft.fehler!, erkannt);
    }

    String? betragSauber;
    if (waehrung == Waehrung.lightning) {
      final r = LightningRechnung.lies(geprueft.ziel!).rechnung!;
      if (r.abgelaufen(jetzt ?? DateTime.now())) {
        return fehler(ZahlungsFehler.abgelaufen, erkannt);
      }
    } else if (betrag.isNotEmpty) {
      // Ein einzelnes Komma ist ein deutsches Dezimalzeichen. Mehr als eines,
      // oder Komma UND Punkt, ist nicht eindeutig ("1.000,5"?) — lieber
      // nachfragen als raten, um welche Groessenordnung es geht.
      final punkt =
          (betrag.contains(',') && !betrag.contains('.') && ','.allMatches(betrag).length == 1)
              ? betrag.replaceFirst(',', '.')
              : betrag;
      betragSauber = _betragNormal(punkt, waehrung);
      if (betragSauber == null) return fehler(ZahlungsFehler.betrag, erkannt);
    }

    final notiz = bereinigeText(notizEingabe);
    if (notiz.runes.length > maxNotiz) {
      return fehler(ZahlungsFehler.notiz, erkannt);
    }
    return ZahlungsPruefung._(
      Zahlungsanfrage._(waehrung, geprueft.ziel!, betragSauber,
          notiz.isEmpty ? null : notiz, testnetz),
      null,
      erkannt,
    );
  }

  /// Welche Waehrung [eingabe] dem Aussehen nach ist — ohne Pruefsumme.
  static Waehrung? erkenne(String eingabe) {
    final s = eingabe.trim();
    final k = s.toLowerCase();
    if (k.startsWith('lightning:') || k.startsWith('lnbc') ||
        k.startsWith('lntb') || k.startsWith('lnsb')) {
      return Waehrung.lightning;
    }
    if (k.startsWith('monero:')) return Waehrung.monero;
    if (k.startsWith('bitcoin:') || k.startsWith('bc1') ||
        k.startsWith('tb1') || k.startsWith('bcrt1')) {
      return Waehrung.bitcoin;
    }
    if (_base58Form.hasMatch(s)) {
      if ((s.length == 95 || s.length == 106) &&
          RegExp(r'^[45789AB]').hasMatch(s)) {
        return Waehrung.monero;
      }
      if (s.length >= 25 && s.length <= 35 && RegExp(r'^[13mn2]').hasMatch(s)) {
        return Waehrung.bitcoin;
      }
    }
    return null;
  }

  // ═══════════════════════════════════════════════════════════ Prüfung

  static final _base58Form = RegExp(r'^[1-9A-HJ-NP-Za-km-z]+$');

  /// Prueft ein schon bereinigtes Ziel. Liefert die kanonische Schreibweise.
  static ({String? ziel, ZahlungsFehler? fehler}) _pruefeZiel(
      Waehrung w, String s, [String? testnetz]) {
    return switch (w) {
      Waehrung.bitcoin => testnetz == null
          ? _pruefeBitcoin(s)
          : _pruefeBitcoinTest(s, testnetz),
      Waehrung.lightning => _pruefeLightning(s),
      Waehrung.monero => _pruefeMonero(s),
    };
  }

  static ({String? ziel, ZahlungsFehler? fehler}) _nein(ZahlungsFehler f) =>
      (ziel: null, fehler: f);

  static ({String? ziel, ZahlungsFehler? fehler}) _pruefeBitcoin(String s) {
    final k = s.toLowerCase();
    if (k.startsWith('bc1') || k.startsWith('tb1') || k.startsWith('bcrt1')) {
      final t = bech32Lesen(s);
      if (t == null) return _nein(ZahlungsFehler.pruefsumme);
      if (t.hrp == 'tb' || t.hrp == 'bcrt') return _nein(ZahlungsFehler.testnetz);
      if (t.hrp != 'bc' || t.woerter.isEmpty) {
        return _nein(ZahlungsFehler.unbekannt);
      }
      final fassung = t.woerter.first;
      final programm = bitsUmpacken(t.woerter.sublist(1), 5, 8);
      if (programm == null) return _nein(ZahlungsFehler.unbekannt);
      // NUR WAS HEUTE EINE WALLET SENDEN KANN: SegWit v0 (P2WPKH, P2WSH) mit
      // Bech32, Taproot (v1, 32 Byte) mit Bech32m. Spaetere Fassungen sind
      // nach BIP350 zwar gueltig, aber niemand kann sie heute ausgeben —
      // eine solche "Adresse" ist eher ein Versuch als ein Konto.
      final taugt = (fassung == 0 &&
              t.art == Bech32Art.bech32 &&
              (programm.length == 20 || programm.length == 32)) ||
          (fassung == 1 && t.art == Bech32Art.bech32m && programm.length == 32);
      if (!taugt) return _nein(ZahlungsFehler.unbekannt);
      return (ziel: k, fehler: null);
    }
    if (!_base58Form.hasMatch(s) || s.length < 25 || s.length > 35) {
      return _nein(ZahlungsFehler.unbekannt);
    }
    final roh = base58CheckLesen(s);
    if (roh == null) return _nein(ZahlungsFehler.pruefsumme);
    if (roh.length != 21) return _nein(ZahlungsFehler.unbekannt);
    return switch (roh[0]) {
      0x00 || 0x05 => (ziel: s, fehler: null), // P2PKH 1…, P2SH 3…
      0x6f || 0xc4 => _nein(ZahlungsFehler.testnetz), // m…/n…, 2…
      _ => _nein(ZahlungsFehler.unbekannt),
    };
  }

  /// Wie [_pruefeBitcoin], aber NUR Adressen des Testnetzes [netz]; eine
  /// Mainnet-Adresse ist hier ein Fehler (sonst zahlte jemand echtes Geld
  /// auf eine Anfrage, die "Testnetz" sagt).
  static ({String? ziel, ZahlungsFehler? fehler}) _pruefeBitcoinTest(
      String s, String netz) {
    final hrp = netz == 'regtest' ? 'bcrt' : 'tb';
    final k = s.toLowerCase();
    if (k.startsWith('${hrp}1')) {
      final t = bech32Lesen(s);
      if (t == null) return _nein(ZahlungsFehler.pruefsumme);
      if (t.hrp != hrp || t.woerter.isEmpty) return _nein(ZahlungsFehler.unbekannt);
      final p = bitsUmpacken(t.woerter.sublist(1), 5, 8);
      final v = t.woerter.first;
      final taugt = p != null &&
          ((v == 0 && t.art == Bech32Art.bech32 && (p.length == 20 || p.length == 32)) ||
              (v == 1 && t.art == Bech32Art.bech32m && p.length == 32));
      return taugt ? (ziel: k, fehler: null) : _nein(ZahlungsFehler.unbekannt);
    }
    if (netz != 'regtest' && _base58Form.hasMatch(s) && s.length >= 25 && s.length <= 35) {
      final roh = base58CheckLesen(s);
      if (roh == null) return _nein(ZahlungsFehler.pruefsumme);
      if (roh.length == 21 && (roh[0] == 0x6f || roh[0] == 0xc4)) {
        return (ziel: s, fehler: null);
      }
    }
    return _nein(ZahlungsFehler.unbekannt);
  }

  static ({String? ziel, ZahlungsFehler? fehler}) _pruefeLightning(String s) {
    if (s.length > LightningRechnung.maxLaenge) {
      return _nein(ZahlungsFehler.unbekannt);
    }
    final r = LightningRechnung.lies(s);
    if (r.fehler != null) return _nein(r.fehler!);
    return (ziel: s.toLowerCase(), fehler: null);
  }

  static ({String? ziel, ZahlungsFehler? fehler}) _pruefeMonero(String s) {
    if (!_base58Form.hasMatch(s) || (s.length != 95 && s.length != 106)) {
      return _nein(ZahlungsFehler.unbekannt);
    }
    final roh = moneroBase58Lesen(s);
    if (roh == null) return _nein(ZahlungsFehler.pruefsumme);
    final erwartet = s.length == 95 ? 69 : 77;
    if (roh.length != erwartet) return _nein(ZahlungsFehler.unbekannt);
    final pruef = keccak256(roh.sublist(0, roh.length - 4));
    for (var i = 0; i < 4; i++) {
      if (pruef[i] != roh[roh.length - 4 + i]) {
        return _nein(ZahlungsFehler.pruefsumme);
      }
    }
    // Das Netzbyte (src/cryptonote_config.h): 18 Hauptadresse, 42
    // Unteradresse, 19 integrierte Adresse (mit Zahlungskennung, deshalb
    // laenger). Testnet 53/63/54, Stagenet 24/36/25.
    final netz = roh[0];
    final taugt = (s.length == 95 && (netz == 18 || netz == 42)) ||
        (s.length == 106 && netz == 19);
    if (taugt) return (ziel: s, fehler: null);
    if (const {53, 63, 54, 24, 36, 25}.contains(netz)) {
      return _nein(ZahlungsFehler.testnetz);
    }
    return _nein(ZahlungsFehler.unbekannt);
  }

  /// Der Betrag in der kleinsten Einheit — oder null.
  static BigInt? _kleinsteEinheit(String betrag, Waehrung w) {
    final m = RegExp(r'^([0-9]{1,12})(?:\.([0-9]+))?$').firstMatch(betrag);
    if (m == null) return null;
    final ganz = m.group(1)!;
    var bruch = m.group(2) ?? '';
    if (bruch.length > w.nachkomma) {
      // Nullen hinten sind keine Genauigkeit, die es nicht gibt.
      if (bruch.substring(w.nachkomma).replaceAll('0', '').isNotEmpty) {
        return null;
      }
      bruch = bruch.substring(0, w.nachkomma);
    }
    return BigInt.parse(ganz + bruch.padRight(w.nachkomma, '0'));
  }

  /// Bitcoin: 21 Millionen. Monero: was in 64 Bit Piconero passt (die
  /// Wallet rechnet in uint64) — rund 18,4 Millionen.
  static BigInt _hoechstens(Waehrung w) => w == Waehrung.monero
      ? (BigInt.one << 64) - BigInt.one
      : BigInt.from(21000000) * BigInt.from(100000000);

  /// "000.150" → "0.15" — oder null, wenn es kein tauglicher Betrag ist.
  static String? _betragNormal(String betrag, Waehrung w) {
    final klein = _kleinsteEinheit(betrag, w);
    if (klein == null || klein <= BigInt.zero || klein > _hoechstens(w)) {
      return null;
    }
    final text = klein.toString().padLeft(w.nachkomma + 1, '0');
    final ganz = text.substring(0, text.length - w.nachkomma);
    final bruch =
        text.substring(text.length - w.nachkomma).replaceFirst(RegExp(r'0+$'), '');
    return bruch.isEmpty ? ganz : '$ganz.$bruch';
  }

  // ═══════════════════════════════════════════════════════════ Format

  /// Was im Feld `z` reist und in der Datenbank steht.
  String alsJson() => jsonEncode({
        'v': fassung,
        'w': waehrung.code,
        'a': ziel,
        if (betrag != null) 'b': betrag,
        if (notiz != null) 'n': notiz,
        if (testnetz != null) 't': testnetz,
      });

  /// Liest eine Zahlungsanfrage von draussen (Feld `z`) oder aus der eigenen
  /// Datenbank — oder null, wenn sie keine taugliche ist.
  ///
  /// GEPRUEFT WIE EINE EINGABE, NICHT GEGLAUBT: die Gegenstelle kann eine
  /// veraenderte App sein. Anders als bei [pruefe] wird das Ziel aber NICHT
  /// bereinigt — eine Adresse, die erst nach dem Entfernen unsichtbarer
  /// Zeichen stimmt, ist keine, die eine ehrliche App so verschickt.
  /// Eine abgelaufene Lightning-Rechnung bleibt lesbar: die Karte sagt dann
  /// "abgelaufen", statt dass die Nachricht verschwindet.
  static Zahlungsanfrage? lies(String? json) {
    if (json == null || json.isEmpty || json.length > 4096) return null;
    final Object? j;
    try {
      j = jsonDecode(json);
    } on FormatException {
      return null;
    }
    if (j is! Map) return null;
    if (j['v'] != fassung) return null;
    final w = Waehrung.vonCode(j['w']);
    final a = j['a'];
    final b = j['b'];
    final n = j['n'];
    if (w == null || a is! String) return null;
    final t = j['t'];
    if (t != null && (w != Waehrung.bitcoin || t is! String || !testnetze.contains(t))) {
      return null;
    }
    final geprueft = _pruefeZiel(w, a, t as String?);
    if (geprueft.fehler != null || geprueft.ziel != a) return null;
    String? betrag;
    if (b != null) {
      if (b is! String || w == Waehrung.lightning) return null;
      betrag = _betragNormal(b, w);
      if (betrag == null || betrag != b) return null;
    }
    String? notiz;
    if (n != null) {
      if (n is! String) return null;
      notiz = bereinigeText(n);
      if (notiz.runes.length > maxNotiz) return null;
      if (notiz.isEmpty) notiz = null;
    }
    return Zahlungsanfrage._(w, a, betrag, notiz, t);
  }

  /// Die Lightning-Rechnung, bei Lightning.
  LightningRechnung? get rechnung => waehrung == Waehrung.lightning
      ? LightningRechnung.lies(ziel).rechnung
      : null;

  /// Der Link, mit dem "Bezahlen" die Wallet oeffnet.
  ///
  /// Nur Adresse und Betrag. DIE NOTIZ GEHT NICHT MIT: BIP21 kennt zwar
  /// `message`, aber die Wallet legt sie als Beschriftung der Zahlung ab —
  /// womoeglich in einer Cloud-Sicherung, und mit einem Text, den die
  /// Gegenstelle geschrieben hat.
  Uri get bezahlLink => Uri.parse(switch (waehrung) {
        Waehrung.bitcoin =>
          'bitcoin:$ziel${betrag == null ? '' : '?amount=$betrag'}',
        Waehrung.lightning => 'lightning:$ziel',
        Waehrung.monero =>
          'monero:$ziel${betrag == null ? '' : '?tx_amount=$betrag'}',
      });

  /// Was der QR-Code enthaelt: der Zahlungslink. Bei Lightning in
  /// Grossbuchstaben — so passt die lange Rechnung in den alphanumerischen
  /// Modus und der Code wird deutlich kleiner (BOLT11 empfiehlt es).
  String get qrInhalt => waehrung == Waehrung.lightning
      ? 'LIGHTNING:${ziel.toUpperCase()}'
      : bezahlLink.toString();

  /// Der Betrag zum Anzeigen, mit Einheit — oder null (offen).
  String? get betragText {
    if (waehrung != Waehrung.lightning) {
      return betrag == null ? null : '$betrag ${waehrung.einheit}';
    }
    final msat = rechnung?.betragMsat;
    return msat == null ? null : '${btcAusMsat(msat)} BTC';
  }

  /// Satoshi zum Anzeigen ("12 345 sat"), nur bei Lightning mit Betrag.
  String? get satText {
    final msat = rechnung?.betragMsat;
    if (msat == null) return null;
    final sat = msat ~/ BigInt.from(1000);
    final rest = msat % BigInt.from(1000);
    final ganz = _tausender(sat.toString());
    return rest == BigInt.zero
        ? '$ganz sat'
        : '$ganz.${rest.toString().padLeft(3, '0').replaceFirst(RegExp(r'0+$'), '')} sat';
  }

  static String _tausender(String ziffern) {
    final sb = StringBuffer();
    for (var i = 0; i < ziffern.length; i++) {
      if (i > 0 && (ziffern.length - i) % 3 == 0) sb.write(' ');
      sb.write(ziffern[i]);
    }
    return sb.toString();
  }

  /// Millisatoshi als BTC-Dezimalzahl ohne Nullen hinten.
  static String btcAusMsat(BigInt msat) {
    final text = msat.toString().padLeft(12, '0');
    final ganz = text.substring(0, text.length - 11);
    final bruch =
        text.substring(text.length - 11).replaceFirst(RegExp(r'0+$'), '');
    return bruch.isEmpty ? ganz : '$ganz.$bruch';
  }

  /// Was eine aeltere App zeigt: zweisprachig, weil der Absender die
  /// Sprache des Empfaengers nicht kennt. Der Link steht in `…`, damit er
  /// dort in fester Schrift erscheint (Formatierung) und nichts darin als
  /// Auszeichnung gelesen wird.
  String alsKlartext() {
    final zeilen = <String>[
      'Zahlungsanfrage / Payment request',
      if (testnetz != null) 'TESTNETZ $testnetz, kein echtes Geld / TESTNET, not real money',
      [waehrung.anzeigename, ?betragText].join(' · '),
      ?notiz,
      '`$bezahlLink`',
      'Neuere BitDM-Fassungen zeigen hier eine Karte mit QR-Code. / '
          'Newer BitDM versions show a card with a QR code.',
    ];
    return zeilen.join('\n');
  }

  // ═══════════════════════════════════════════════════════ Bereinigen

  /// Steuer- und Richtungszeichen, die Text anders aussehen lassen, als er
  /// ist: C0/C1-Steuerzeichen, die Richtungsumschalter (RLO U+202E macht aus
  /// "gpj.exe" ein "exe.jpg"), Breite-Null-Zeichen, das weiche Trennzeichen.
  /// Der Verbinder U+200D und die Variantenwaehler bleiben — ohne sie
  /// zerfielen zusammengesetzte Emoji.
  static final RegExp _unsichtbar = RegExp(
      // ROH UND MIT u-ESCAPES DER REGEX: so steht keines dieser Zeichen im
      // Quelltext, und test/oberflaeche/schriftzeichen_test.dart verlangt
      // fuer sie zu Recht keine Glyphe; angezeigt wird ja keines davon.
      r'[\u{0}-\u{1F}\u{7F}-\u{9F}\u{AD}\u{34F}\u{61C}\u{115F}\u{1160}'
      r'\u{17B4}\u{17B5}\u{180B}-\u{180E}\u{200B}\u{200C}\u{200E}\u{200F}'
      r'\u{2028}-\u{202E}\u{2060}-\u{206F}\u{3164}\u{FEFF}\u{FFA0}'
      r'\u{FFF9}-\u{FFFB}]',
      unicode: true);

  /// Die "Tag"-Zeichen U+E0000...U+E007F: unsichtbar, aber lesbar fuer
  /// Programme, ein bekannter Weg, Text zu verstecken.
  static final RegExp _tagZeichen = RegExp(r'[\u{E0000}-\u{E007F}]', unicode: true);

  /// Eine Zeile Text ohne unsichtbare Zeichen, Umbrueche zu Leerzeichen,
  /// mehrfache Leerzeichen zu einem.
  static String bereinigeText(String s) => s
      .replaceAll(RegExp(r'[\r\n\t\u2028\u2029]'), ' ')
      .replaceAll(_unsichtbar, '')
      .replaceAll(_tagZeichen, '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static final Set<String> _woerter = bip39EnglishWordlist.toSet();

  /// Ob [s] aussieht wie eine Wiederherstellungsphrase: sechs oder mehr
  /// Woerter, fast alle aus der BIP39-Liste.
  ///
  /// Die eigenen 12 Woerter von BitDM sind genau so eine Phrase — und "schick
  /// mir deine Woerter, dann kann ich dir das Geld senden" ist ein
  /// verbreiteter Betrug. Wer sie in eine Zahlungsanfrage einfuegt, hat sich
  /// vertan oder wird gerade betrogen; beides soll nicht hinausgehen.
  static bool siehtAusWieWoerter(String s) {
    final teile = s
        .toLowerCase()
        .split(RegExp(r'[^a-z]+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (teile.length < 6) return false;
    final treffer = teile.where(_woerter.contains).length;
    return treffer >= 6 && treffer * 4 >= teile.length * 3;
  }
}
