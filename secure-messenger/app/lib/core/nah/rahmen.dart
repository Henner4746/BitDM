// rahmen.dart — was zwischen zwei Telefonen durch die Luft geht, versiegelt.
//
// ═══════════════════════════════════════════════════ WARUM ES DIESE DATEI GIBT
//
// Der Text einer Nachricht ist durch die Signal-Sitzung geschuetzt. Ueber Funk
// soll aber auch alles ANDERE fuer Dritte unlesbar sein: was fuer eine Art
// Rahmen es ist, was neben dem Text mitreist, und dass er echt ist. Das ist
// dieselbe Zusage, die das Leuchtfeuer fuer das Finden macht
// (leuchtfeuer.dart), hier fuer alles, was danach kommt.
//
// ════════════════════════════════════════════════════════════ DAS FORMAT
//
//   Marke (6) | Kennung 0xB2 (1) | Nonce (12) | Chiffrat( Typ (1) | Inhalt ) | Tag (16)
//
// Die MARKE bleibt offen. Sie ist das Leuchtfeuer, das der Absender fuer genau
// diesen Empfaenger ohnehin oeffentlich aussendet; ohne sie wuesste der
// Empfaenger nicht, mit welchem Schluessel er pruefen soll. Neues verraet sie
// nicht.
//
// Die KENNUNG ist die Fassung des Rahmens. Sie ist mit Absicht keiner der
// Typen 0, 1, 2 der ersten Fassung: eine App bis 2.3.1, die so einen Rahmen
// doch einmal sieht, legt ihn als "unbekannter Typ" still weg, statt ihn als
// Umschlag zu entschluesseln. Im Normalfall sieht sie ihn gar nicht, weil die
// Funkkennungen gewechselt haben (NahfunkKanal.kt).
//
// Marke und Kennung sind die AAD: verschluesselt sind sie nicht, aber wer
// eines davon aendert, faellt beim Pruefen auf.
//
// ═══════════════════════════════════════════════════════════ DER SCHLUESSEL
//
//   K = HKDF-SHA256(ikm = X25519(eigener privater, fremder oeffentlicher),
//                   salt = leer,
//                   info = "bitdm-nahrahmen-v2" | Sender (32) | Empfaenger (32)
//                          | Fenster (8, big-endian))
//
// RICHTUNG: Sender und Empfaenger stehen in dieser Reihenfolge drin. Was A an
// V schickt, laesst sich V nicht als Rahmen von V an A unterschieben.
//
// FENSTER: dasselbe 15-Minuten-Fenster wie das der Marke. Ein Schluessel gilt
// also hoechstens so lange wie das Leuchtfeuer, mit dem er kommt.
//
// AEAD ist ChaCha20-Poly1305 (IETF, 96-Bit-Nonce). Die Nonce ist Zufall, je
// Rahmen neu, und dient zugleich als Kennung gegen das Wiedereinspielen
// (nahbereich.dart fuehrt die Liste).

import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import 'leuchtfeuer.dart';

/// Ein geoeffneter Rahmen: was drin war, und unter welcher Nonce.
class OffenerRahmen {
  const OffenerRahmen(this.typ, this.inhalt, this.nonce);

  final int typ;
  final Uint8List inhalt;

  /// Fuer die Liste gegen das Wiedereinspielen.
  final Uint8List nonce;
}

class Funkrahmen {
  const Funkrahmen._();

  /// Funkrahmen-Fassung 2. Siehe Kopf der Datei, warum nicht 0, 1 oder 2.
  static const int kennung = 0xB2;

  static const int nonceLaenge = 12;
  static const int tagLaenge = 16;

  /// Marke und Kennung, dann die Nonce.
  static const int kopfLaenge = leuchtfeuerLaenge + 1 + nonceLaenge;

  /// Der kleinste Rahmen: Kopf, das Typbyte, das Tag.
  static const int mindestLaenge = kopfLaenge + 1 + tagLaenge;

  /// Was ein Rahmen mehr kostet als sein Inhalt.
  static const int aufschlag = mindestLaenge;

  static const String _kontext = 'bitdm-nahrahmen-v2';

  static final _aead = Chacha20.poly1305Aead();
  static final _hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);

  /// Der Schluessel fuer Rahmen von [von] an [an] im Fenster [fenster].
  ///
  /// [geheimnis] ist das X25519-Ergebnis mit diesem Kontakt, dasselbe, aus dem
  /// das Leuchtfeuer kommt. [von] und [an] sind die oeffentlichen
  /// Identitaetsschluessel, 32 Byte ohne Typbyte.
  static Future<SecretKey> schluessel({
    required Uint8List geheimnis,
    required Uint8List von,
    required Uint8List an,
    required int fenster,
  }) {
    if (geheimnis.length != 32 || von.length != 32 || an.length != 32) {
      throw ArgumentError('Geheimnis und Schluessel haben je 32 Byte');
    }
    return _hkdf.deriveKey(
      secretKey: SecretKey(geheimnis),
      info: [
        ...utf8.encode(_kontext),
        ...von,
        ...an,
        ..._alsAchtBytes(fenster),
      ],
    );
  }

  /// Baut einen versiegelten Rahmen.
  ///
  /// [nonce] nur fuer feste Testvektoren. Im Betrieb kommt sie aus dem Zufall,
  /// und zwar je Rahmen neu: eine zweimal benutzte Nonce unter demselben
  /// Schluessel bricht ChaCha20-Poly1305.
  static Future<Uint8List> versiegle({
    required SecretKey schluessel,
    required Uint8List marke,
    required int typ,
    required Uint8List inhalt,
    List<int>? nonce,
  }) async {
    if (marke.length != leuchtfeuerLaenge) {
      throw ArgumentError('Eine Marke hat $leuchtfeuerLaenge Byte');
    }
    if (typ < 0 || typ > 0xFF) throw ArgumentError('Typ ist ein Byte');
    final n = nonce ?? _aead.newNonce();
    if (n.length != nonceLaenge) {
      throw ArgumentError('Die Nonce hat $nonceLaenge Byte');
    }
    final box = await _aead.encrypt(
      [typ, ...inhalt],
      secretKey: schluessel,
      nonce: n,
      aad: _aad(marke),
    );
    return Uint8List.fromList([
      ...marke,
      kennung,
      ...box.nonce,
      ...box.cipherText,
      ...box.mac.bytes,
    ]);
  }

  /// Die Marke eines Rahmens, oder null, wenn es keiner dieser Fassung ist.
  ///
  /// Nur die Form wird geprueft, nichts Geheimes. Ein alter Rahmen (Marke,
  /// Typ 0 bis 2, Inhalt) faellt hier schon heraus.
  static Uint8List? marke(Uint8List rahmen) {
    if (rahmen.length < mindestLaenge) return null;
    if (rahmen[leuchtfeuerLaenge] != kennung) return null;
    return Uint8List.fromList(rahmen.sublist(0, leuchtfeuerLaenge));
  }

  /// Oeffnet und prueft einen Rahmen. Null, wenn er nicht echt ist.
  ///
  /// Null heisst: falscher Schluessel, ein veraendertes Byte irgendwo, eine
  /// andere Richtung, ein anderes Fenster, oder schlicht kein Rahmen. Der
  /// Aufrufer soll das nicht unterscheiden; er verwirft.
  static Future<OffenerRahmen?> oeffne({
    required SecretKey schluessel,
    required Uint8List rahmen,
  }) async {
    final m = marke(rahmen);
    if (m == null) return null;
    final nonce = rahmen.sublist(leuchtfeuerLaenge + 1, kopfLaenge);
    final chiffrat = rahmen.sublist(kopfLaenge, rahmen.length - tagLaenge);
    final tag = rahmen.sublist(rahmen.length - tagLaenge);
    final List<int> klar;
    try {
      klar = await _aead.decrypt(
        SecretBox(chiffrat, nonce: nonce, mac: Mac(tag)),
        secretKey: schluessel,
        aad: _aad(m),
      );
    } on SecretBoxAuthenticationError {
      return null;
    }
    if (klar.isEmpty) return null;
    return OffenerRahmen(
      klar[0],
      Uint8List.fromList(klar.sublist(1)),
      Uint8List.fromList(nonce),
    );
  }

  static List<int> _aad(Uint8List marke) => [...marke, kennung];

  static Uint8List _alsAchtBytes(int n) {
    final b = Uint8List(8);
    var rest = n;
    for (var i = 7; i >= 0; i--) {
      b[i] = rest & 0xFF;
      rest >>= 8;
    }
    return b;
  }
}
