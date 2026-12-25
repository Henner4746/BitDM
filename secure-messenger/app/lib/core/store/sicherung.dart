// sicherung.dart — der Verlauf als verschluesselte Datei.
//
// WAS DRIN IST: Markierungen, Blockierungen, Verteilerlisten und Einstellungen
// (sicherung_dazu.dart), Kontakte (samt Spitznamen), Gruppen (seit Stand 2),
// Nachrichten, Reaktionen, Stimmen und die Anleitungen der Anhaenge (damit
// sich ein Anhang holen laesst, solange er noch im Zwischenlager liegt — 14
// Tage). Die Dateien selbst nur auf Wunsch und bis [Sicherung.dateienGrenze]:
// sie koennen Gigabyte gross sein, und eine Sicherung, die man nicht
// verschicken oder ablegen kann, macht niemand.
//
// WAS BEWUSST NICHT DRIN IST: Schluessel und Signal-Sitzungen. Eine Sitzung
// ist eine Hashkette mit genau einer gueltigen Zukunft (docs/MEHRGERAETE.md
// §0). Spielte man eine alte Sitzung ein, waehrend das alte Geraet noch
// laeuft, rasteten zwei Geraete dieselbe Kette weiter — und Nachrichten
// gingen still verloren. Eingespielt wird deshalb nach dem Wiederherstellen
// mit den zwoelf Woertern: die Identitaet ist dieselbe, die Sitzungen
// entstehen frisch.
//
// DER SCHLUESSEL kommt aus denselben zwoelf Woertern wie alles andere, ueber
// ein eigenes HKDF-Label. Wer die Datei hat, aber nicht die Woerter, hat
// Rauschen; wer die Woerter hat, hat ohnehin die Identitaet. Ein zusaetzliches
// Sicherungspasswort waere ein weiteres Geheimnis, das man verlieren kann,
// ohne dass es etwas schuetzt, was die Woerter nicht schon schuetzen.
//
// FORMAT: "BITDM-SICHERUNG-1" (17 Byte) ‖ Nonce (12) ‖ Chiffretext ‖ MAC (16).
// ChaCha20-Poly1305, die Magie steht als zusaetzliche Daten mit im MAC — eine
// Datei mit vertauschtem Kopf geht nicht auf.
//
// ZWEI ZAHLEN IM INHALT. `v` ([Sicherung.fassung]) ist die Fassung, die ein
// Leser verstehen MUSS — eine andere weist er ab. `stand`
// ([Sicherung.stand]) sagt, welche Teile darin sind: fehlt er, ist es eine
// Sicherung von vor Dezember 2026 (Stand 1, ohne Gruppen). Ein neuer Teil
// erhoeht nur den Stand, nicht `v`: eine aeltere App liest dann alles, was
// sie kennt, und ueberliest den Rest — so wie sie die Zahlungsdaten neben
// einer Nachricht ueberliest (ChatRepository._zahlungAlsText). Mit `v` = 2
// meldete sie dagegen "andere Identitaet oder beschaedigt", und das stimmte
// nicht.

import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../crypto/bip39.dart';
import 'sicherung_lesen.dart';

/// Die Datei ist keine Sicherung dieser Identitaet — andere Woerter,
/// beschaedigt, oder gar keine BitDM-Sicherung.
class SicherungPasstNichtException implements Exception {
  const SicherungPasstNichtException(this.grund);
  final String grund;
  @override
  String toString() => 'SicherungPasstNichtException: $grund';
}

/// Eine Datei fuer die Sicherung: zu welcher Nachricht sie gehoert, und ihr
/// Klartext in Stuecken.
typedef SicherungsDatei = ({
  Map<String, Object?> angaben,
  Stream<List<int>> inhalt,
});

class Sicherung {
  static final Uint8List magie =
      Uint8List.fromList(utf8.encode('BITDM-SICHERUNG-1'));
  static const String info = 'bitdm backup key v1';

  /// Die Fassung, die ein Leser verstehen muss (`v` im Inhalt).
  static const int fassung = 1;

  /// Welche Teile in einer neuen Sicherung stehen (`stand` im Inhalt).
  ///
  /// 1 — bis Dezember 2026: Kontakte, Nachrichten, Reaktionen, Stimmen,
  ///     Anhaenge. Das Feld fehlte damals.
  /// 2 — dazu die Gruppen.
  static const int stand = 2;

  /// Der Stand eines eingelesenen Inhalts; ohne Angabe 1.
  static int standVon(Map<String, Object?> inhalt) {
    final s = inhalt['stand'];
    return s is int && s >= 1 ? s : 1;
  }

  /// Wie viele Bytes Anhangdateien hoechstens in eine Sicherung gehen.
  ///
  /// Im Browser liegt die ganze Sicherung im Speicher, als base64 um ein
  /// Drittel groesser; sonst geht sie Stueck fuer Stueck. 100 MB sind auf
  /// jedem Telefon, auf dem BitDM laeuft, noch unkritisch; ein Gigabyte
  /// waere es nicht.
  static const int dateienGrenze = 100 * 1024 * 1024;
  static final _aead = Chacha20.poly1305Aead();

  /// Der Sicherungsschluessel aus der Entropie der Identitaet.
  static Future<SecretKey> schluessel(Uint8List entropie) async {
    final seed = await Bip39.mnemonicToSeed(Bip39.entropyToMnemonic(entropie));
    final hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
    return hkdf.deriveKey(secretKey: SecretKey(seed), info: utf8.encode(info));
  }

  static Future<Uint8List> verpacke(
          Map<String, Object?> inhalt, SecretKey schluessel) =>
      sammle(verpackeStrom(inhalt, const Stream.empty(), schluessel));

  /// Die Sicherung Stueck fuer Stueck, im selben Format wie immer.
  ///
  /// NIE GANZ IM SPEICHER: als ein Text gebaut brauchten 84 MB Dateien 1,8 GB,
  /// und mit wenig Speicher beendete das System die App (Funktionstest vom
  /// 25.12.2026). [dateien] kommen deshalb als Strom, einer nach dem anderen.
  static Stream<List<int>> verpackeStrom(Map<String, Object?> inhalt,
      Stream<SicherungsDatei> dateien, SecretKey schluessel) async* {
    final nonce = _aead.newNonce();
    yield magie;
    yield nonce;
    late final Mac mac;
    yield* _aead.encryptStream(_alsJson(inhalt, dateien),
        secretKey: schluessel,
        aad: magie,
        nonce: nonce,
        allowUseSameBytes: true,
        onMac: (m) => mac = m);
    yield mac.bytes;
  }

  /// Fuegt die Stuecke zusammen, gleich in Bytes: eine Liste aus Zahlen nahm
  /// fuer jedes Byte acht.
  static Future<Uint8List> sammle(Stream<List<int>> stuecke) async {
    final aus = BytesBuilder(copy: false);
    await for (final s in stuecke) {
      aus.add(s);
    }
    return aus.takeBytes();
  }

  /// [inhalt] als JSON und darin zuletzt die [dateien], ihr Inhalt in base64.
  /// Jedes Stueck gehoert dem Empfaenger, er darf hineinschreiben.
  static Stream<List<int>> _alsJson(
      Map<String, Object?> inhalt, Stream<SicherungsDatei> dateien) async* {
    Uint8List offen(Map<String, Object?> m, String weiter) {
      final j = jsonEncode(m);
      return utf8.encode('${j.substring(0, j.length - 1)}$weiter');
    }

    var erste = true;
    await for (final d in dateien) {
      yield erste ? offen(inhalt, ',"dateien":[') : utf8.encode(',');
      erste = false;
      yield offen(d.angaben, ',"daten":"');
      yield* d.inhalt.cast<List<int>>().transform(base64.encoder).map(ascii.encode);
      yield utf8.encode('"}');
    }
    yield erste ? utf8.encode(jsonEncode(inhalt)) : utf8.encode(']}');
  }

  /// Liest eine Sicherung Stueck fuer Stueck. [lies] gibt die Bytes [von] bis
  /// [bis] der Datei, [laenge] ist ihre Groesse.
  ///
  /// Der Inhalt der mitgesicherten Dateien geht an [datei] (siehe
  /// [DateienSieb.nimm]) und steht im Ergebnis als leerer Text. ERST WENN DAS HIER
  /// FERTIG IST, IST ER ECHT: die Beglaubigung steht ganz am Ende. Wirft es, muss
  /// der Aufrufer alles verwerfen, was [datei] bekam.
  static Future<Map<String, Object?>> entpackeStrom(
      Stream<List<int>> Function(int von, int bis) lies,
      int laenge,
      SecretKey schluessel,
      {required Future<void> Function(int nummer, List<int>? stueck) datei}) async {
    const nonceLaenge = 12;
    const macLaenge = 16;
    final kopfLaenge = magie.length + nonceLaenge;
    if (laenge < kopfLaenge + macLaenge) {
      throw const SicherungPasstNichtException('zu kurz');
    }
    final kopf = await sammle(lies(0, kopfLaenge));
    for (var i = 0; i < magie.length; i++) {
      if (kopf[i] != magie[i]) {
        throw const SicherungPasstNichtException('keine BitDM-Sicherung');
      }
    }
    final mac = await sammle(lies(laenge - macLaenge, laenge));
    final sieb = DateienSieb(datei);
    const fremd = SicherungPasstNichtException(
        'gehoert zu einer anderen Identitaet oder ist beschaedigt');
    var erstes = true;
    try {
      await for (final s in _aead.decryptStream(lies(kopfLaenge, laenge - macLaenge),
          secretKey: schluessel,
          aad: magie,
          nonce: Uint8List.sublistView(kopf, magie.length),
          mac: Mac(mac))) {
        // MIT ANDEREN WOERTERN KOMMT RAUSCHEN. Das faellt meist am ersten
        // Zeichen auf, nicht erst nach der ganzen Datei.
        if (erstes && s.isNotEmpty) {
          if (s.first != 0x7B) throw fremd;
          erstes = false;
        }
        await sieb.gib(s is Uint8List ? s : Uint8List.fromList(s));
      }
    } on SecretBoxAuthenticationError {
      throw fremd;
    }
    return _pruefe(jsonDecode(utf8.decode(sieb.rest())));
  }

  static Map<String, Object?> _pruefe(Object? j) {
    if (j is! Map || j['v'] != fassung) {
      throw const SicherungPasstNichtException('unbekannte Fassung');
    }
    return j.cast<String, Object?>();
  }

  /// Dasselbe auf einmal, fuer kleine Sicherungen.
  static Future<Map<String, Object?>> entpacke(
      Uint8List daten, SecretKey schluessel) async {
    const nonceLaenge = 12;
    const macLaenge = 16;
    if (daten.length < magie.length + nonceLaenge + macLaenge) {
      throw const SicherungPasstNichtException('zu kurz');
    }
    for (var i = 0; i < magie.length; i++) {
      if (daten[i] != magie[i]) {
        throw const SicherungPasstNichtException('keine BitDM-Sicherung');
      }
    }
    final nonce = daten.sublist(magie.length, magie.length + nonceLaenge);
    final chiffre = Uint8List.sublistView(
        daten, magie.length + nonceLaenge, daten.length - macLaenge);
    final mac = daten.sublist(daten.length - macLaenge);
    final List<int> klar;
    try {
      klar = await _aead.decrypt(
          SecretBox(chiffre, nonce: nonce, mac: Mac(mac)),
          secretKey: schluessel,
          aad: magie);
    } on SecretBoxAuthenticationError {
      // DIE HAEUFIGSTE URSACHE ist keine Beschaedigung, sondern eine andere
      // Identitaet: die Sicherung stammt von anderen zwoelf Woertern.
      throw const SicherungPasstNichtException(
          'gehoert zu einer anderen Identitaet oder ist beschaedigt');
    }
    return _pruefe(jsonDecode(utf8.decode(klar)));
  }
}
