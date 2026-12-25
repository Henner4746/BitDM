// reisepaket.dart — eine Nachricht, die fremde Telefone tragen duerfen.
//
// Du → Fremder → Freund. Der Fremde traegt etwas mit sich herum, das er weder
// lesen noch zuordnen kann. Diese Datei legt fest, wie das aussieht, und sonst
// nichts: wer was wie lange traegt, steht in rucksack.dart, und wer wem was
// gibt, in weiterreichen.dart.
//
// ═══════════════════════════════════════ WARUM DER SIGNAL-UMSCHLAG NICHT REICHT
//
// Der Inhalt ist die bestehende Signal-Sitzung und bleibt es. Signal schuetzt
// den Text; der Umschlag darum hat aber einen Kopf und eine Laenge, und ein
// Fremder soll nicht einmal sehen, was zusammengehoert. Deshalb steckt der
// Umschlag hier in einer Huelle fester Groesse, die nur der Empfaenger oeffnen
// kann. NEU ERFUNDEN IST DARAN NICHTS: dasselbe X25519-Geheimnis wie beim
// Leuchtfeuer (leuchtfeuer.dart), HKDF-SHA256 und ChaCha20-Poly1305 aus
// demselben Paket, dieselbe Bauart wie der Funkrahmen (rahmen.dart).
// Vertraulichkeit und Vorwaertsschutz des Textes haengen weiter allein an
// Signal; die Huelle versteckt, wer mit wem.
//
// DER PREIS, DEN DIE HUELLE HAT: ihr Schluessel haengt am dauerhaften
// Geheimnis zweier Kontakte. Wer spaeter an den privaten Schluessel EINES der
// beiden kommt, kann mitgeschnittene Huellen zwischen ihnen oeffnen und sieht
// dann, dass sie einander geschrieben haben. Den Text sieht er nicht.
//
// ═════════════════════════════════════════════════════════════ DAS FORMAT
//
//   0       Fassung (1)
//   1       Uebergaben, die noch erlaubt sind,
//           diese eingeschlossen               AENDERT SICH UNTERWEGS
//   2-17    Zufallszahl
//   18-25   Pruefwert   HMAC(Geheimnis, "pruefwert" | von | an | Zufallszahl)
//   26-41   Schloss     SHA-256(Quittung), siehe unten
//   42-..   ChaCha20-Poly1305( Laenge (2) | Umschlag | Nullen )
//   ..4095  Tag (16)
//
// Alles ist fuer jedes Paket neu: Zufallszahl gewuerfelt, der Rest daraus
// gerechnet. Zwei Pakete derselben Leute sehen fuer Dritte aus wie zwei
// beliebige.
//
// DER PRUEFWERT ersetzt die Adresse. Der Empfaenger rechnet ihn je Kontakt
// einmal nach; passt er, ist das Paket von diesem Kontakt. Ein Leuchtfeuer
// taugt dafuer nicht, obwohl es denselben Zweck hat: das sendet der Absender
// im selben Augenblick oeffentlich aus, und wer beides sieht, haette die Marke
// auf dem Paket einem Telefon zugeordnet. Es gilt ausserdem nur 15 Minuten.
//
// DAS SCHLOSS UND DIE QUITTUNG loesen ein Problem, das man leicht uebersieht:
// der Fremde soll seine Kopie loeschen, wenn das Paket angekommen ist, darf
// aber nicht jedem glauben, der das behauptet. Sonst raeumte ein Angreifer mit
// erfundenen Bestaetigungen alles ab. Die Quittung kann nur nennen, wer das
// Geheimnis hat; ob sie zum Schloss auf dem Paket passt, kann jeder pruefen.
//
// DER SPRUNGZAEHLER GEHOERT NICHT IN DIE PRUEFUNG der Huelle, weil jeder
// Traeger ihn aendern muss. Wer ihn faelscht, laesst ein Paket weiter oder
// weniger weit laufen, mehr nicht.

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';

import 'leuchtfeuer.dart';

/// Der Umschlag passt nicht in ein Reisepaket.
///
/// Kein Fehlschlag, den man wiederholt: diese Nachricht geht nicht ueber
/// Fremde. Ein groesseres Paket waere die falsche Antwort — die Groesse
/// verriete dann wieder, was fuer eine Nachricht es ist.
class ReisepaketZuGross implements Exception {
  const ReisepaketZuGross(this.laenge);
  final int laenge;
  @override
  String toString() => 'ReisepaketZuGross: $laenge Byte, erlaubt sind '
      '${Reisepaket.umschlagMax}';
}

/// Ein Paket, wie es durch die Luft geht. Immer [groesse] Byte.
class Reisepaket {
  Reisepaket._(this.bytes)
      : id = _hash([bytes.sublist(0, 1), bytes.sublist(2)]);

  static const int fassung = 1;

  /// Jedes Paket ist genau so gross.
  ///
  /// 4096, WEIL DIE ERSTNACHRICHT HINEINMUSS: seit PQXDH ist sie rund 1760
  /// Byte groesser als der Text darin (gemessen: 256 → 2019, 2048 → 3811).
  /// Kleiner hiesse, dass zwei Leute ueber Fremde nie ins Gespraech kaemen;
  /// groesser kostete bei jedem Sprung Funkzeit fuer Nullen.
  static const int groesse = 4096;

  static const int _zufallLaenge = 16;
  static const int _pruefwertLaenge = 8;
  static const int schlossLaenge = 16;
  static const int quittungLaenge = 16;
  static const int _tagLaenge = 16;

  static const int _abZufall = 2;
  static const int _abPruefwert = _abZufall + _zufallLaenge;
  static const int _abSchloss = _abPruefwert + _pruefwertLaenge;
  static const int _abHuelle = _abSchloss + schlossLaenge;

  /// Der groesste Umschlag, der hineinpasst.
  static const int umschlagMax = groesse - _abHuelle - _tagLaenge - 2;

  /// Mehr Spruenge darf kein Paket mehr vor sich haben.
  ///
  /// ZWANZIG, NICHT SIEBEN. Der Entwurf sah 7 vor. Nachgerechnet am 24.12.2026
  /// (tool/weiterreichen_simulation.dart, Teil "kette", nur gerechnet): stehen
  /// auf einem Kilometer alle 50 m Handys, die 100 m weit funken, kamen damit
  /// 2 von 100 Nachrichten an, mit 12 waren es 15, mit 16 dann 78 und mit 20
  /// alle. Ein Kilometer in Schritten von 50 m sind eben 20 Uebergaben.
  static const int spruengeMax = 20;

  static const String _kontext = 'bitdm-reise-v1';

  static final _aead = Chacha20.poly1305Aead();

  final Uint8List bytes;

  /// Woran man dasselbe Paket wiedererkennt: 16 Byte SHA-256 ueber alles
  /// ausser dem Sprungzaehler.
  ///
  /// UEBER ALLES und nicht nur ueber die Zufallszahl. Mit ihr allein koennte
  /// ein Angreifer ein Paket verdorben weiterreichen, und jeder, der die
  /// kaputte Kopie zuerst bekommt, lehnte das echte als "hab ich schon" ab.
  /// So ist die verdorbene Kopie einfach ein anderes Paket.
  final Uint8List id;

  int get spruenge => bytes[1];

  /// Das Schloss, zu dem die Quittung passen muss.
  Uint8List get schloss => Uint8List.sublistView(bytes, _abSchloss, _abHuelle);

  /// Liest ein Paket. Null, wenn es keines sein kann.
  ///
  /// Null und keine Ausnahme: diese Bytes kommen von Fremden, und Unsinn ist
  /// hier Alltag. Ein Zaehlerstand von 0 ist lesbar, aber nichts fuer die
  /// Strecke: so liegt ein Paket nur noch beim Empfaenger im Rucksack.
  static Reisepaket? lies(Uint8List roh) {
    if (roh.length != groesse || roh[0] != fassung) return null;
    if (roh[1] > spruengeMax) return null;
    return Reisepaket._(Uint8List.fromList(roh));
  }

  /// Packt [umschlag] fuer [an]. [spruenge] waehlt der Aufrufer, siehe
  /// weiterreichen.dart.
  ///
  /// [zufallszahl] nur fuer feste Testvektoren. Im Betrieb ist sie je Paket
  /// neu: an ihr haengen Schluessel und Nonce der Huelle.
  static Future<Reisepaket> packe({
    required Uint8List umschlag,
    required NahKontakt an,
    required Uint8List eigenerOeffentlicher,
    required int spruenge,
    Uint8List? zufallszahl,
  }) async {
    if (umschlag.isEmpty) throw ArgumentError('leerer Umschlag');
    if (umschlag.length > umschlagMax) {
      throw ReisepaketZuGross(umschlag.length);
    }
    if (spruenge < 1 || spruenge > spruengeMax) {
      throw ArgumentError('Spruenge: 1 bis $spruengeMax, nicht $spruenge');
    }
    final zufall = zufallszahl ?? _wuerfle(_zufallLaenge);
    if (zufall.length != _zufallLaenge) {
      throw ArgumentError('Die Zufallszahl hat $_zufallLaenge Byte');
    }
    final weg = _Weg(an.geheimnis, eigenerOeffentlicher, an.identitaet, zufall);

    final aus = Uint8List(groesse)
      ..[0] = fassung
      ..[1] = spruenge
      ..setAll(_abZufall, zufall)
      ..setAll(_abPruefwert, weg.pruefwert)
      ..setAll(_abSchloss, schlossZu(weg.quittung));
    final klar = Uint8List(2 + umschlagMax);
    ByteData.sublistView(klar).setUint16(0, umschlag.length);
    klar.setAll(2, umschlag);
    final box = await _aead.encrypt(
      klar,
      secretKey: await weg.schluessel(),
      nonce: zufall.sublist(0, 12),
      aad: _aad(aus),
    );
    aus
      ..setAll(_abHuelle, box.cipherText)
      ..setAll(groesse - _tagLaenge, box.mac.bytes);
    return Reisepaket._(aus);
  }

  /// Ob dieses Paket von [von] an uns ist. Eine kurze Rechnung je Kontakt,
  /// ohne die Huelle anzufassen.
  bool istVon(NahKontakt von, Uint8List eigenerOeffentlicher) {
    final soll = _wegVon(von, eigenerOeffentlicher).pruefwert;
    var anders = 0;
    for (var i = 0; i < _pruefwertLaenge; i++) {
      anders |= soll[i] ^ bytes[_abPruefwert + i];
    }
    return anders == 0;
  }

  /// Oeffnet das Paket als Empfaenger. Null, wenn es nicht von [von] an uns
  /// ist oder unterwegs veraendert wurde.
  Future<Uint8List?> oeffne(NahKontakt von, Uint8List eigenerOeffentlicher) async {
    final weg = _wegVon(von, eigenerOeffentlicher);
    final List<int> klar;
    try {
      klar = await _aead.decrypt(
        SecretBox(
          Uint8List.sublistView(bytes, _abHuelle, groesse - _tagLaenge),
          nonce: weg.zufall.sublist(0, 12),
          mac: Mac(bytes.sublist(groesse - _tagLaenge)),
        ),
        secretKey: await weg.schluessel(),
        aad: _aad(bytes),
      );
    } on SecretBoxAuthenticationError {
      return null;
    }
    // Die Laenge ist mitgeprueft, kommt aber vom Kontakt. Auch der darf uns
    // nicht ueber das Ende lesen lassen.
    final laenge = klar[0] << 8 | klar[1];
    if (laenge == 0 || laenge > umschlagMax) return null;
    return Uint8List.fromList(klar.sublist(2, 2 + laenge));
  }

  /// Die Quittung, die zum [schloss] passt. Rechnen koennen sie nur die beiden
  /// Beteiligten.
  Uint8List quittungFuer(NahKontakt von, Uint8List eigenerOeffentlicher) =>
      _wegVon(von, eigenerOeffentlicher).quittung;

  /// Dasselbe Paket mit einem anderen Sprungzaehler.
  Reisepaket mitSpruengen(int n) =>
      Reisepaket._(Uint8List.fromList(bytes)..[1] = n);

  /// Welches Schloss [quittung] oeffnet. Das kann jeder nachrechnen, auch der
  /// Fremde, der das Paket traegt.
  static Uint8List schlossZu(Uint8List quittung) => _hash([
        utf8.encode('$_kontext schloss'),
        quittung,
      ]);

  _Weg _wegVon(NahKontakt von, Uint8List ich) => _Weg(von.geheimnis,
      von.identitaet, ich, bytes.sublist(_abZufall, _abPruefwert));

  /// Mitgeprueft wird der ganze Kopf ausser dem Sprungzaehler.
  static List<int> _aad(Uint8List b) => [b[0], ...b.sublist(_abZufall, _abHuelle)];

  static Uint8List _hash(List<List<int>> teile) => Uint8List.fromList(
      const DartSha256().hashSync([for (final t in teile) ...t]).bytes.sublist(0, 16));

  static final _wuerfel = Random.secure();
  static Uint8List _wuerfle(int n) =>
      Uint8List.fromList([for (var i = 0; i < n; i++) _wuerfel.nextInt(256)]);
}

/// Was sich aus Geheimnis, Richtung und Zufallszahl ergibt.
///
/// DIE RICHTUNG STECKT IN ALLEN DREI WERTEN, wie beim Leuchtfeuer: ein Paket
/// von A an B laesst sich A nicht als eines von B unterschieben.
class _Weg {
  _Weg(this.geheimnis, this.von, this.an, this.zufall) {
    if (geheimnis.length != 32 || von.length != 32 || an.length != 32) {
      throw ArgumentError('Geheimnis und Schluessel haben je 32 Byte');
    }
  }

  final Uint8List geheimnis, von, an, zufall;

  Uint8List get pruefwert =>
      _mac('pruefwert').sublist(0, Reisepaket._pruefwertLaenge);

  Uint8List get quittung =>
      _mac('quittung').sublist(0, Reisepaket.quittungLaenge);

  Future<SecretKey> schluessel() =>
      Hkdf(hmac: Hmac.sha256(), outputLength: 32).deriveKey(
        secretKey: SecretKey(geheimnis),
        nonce: zufall,
        info: [...utf8.encode('${Reisepaket._kontext} huelle'), ...von, ...an],
      );

  Uint8List _mac(String zweck) => Uint8List.fromList(DartHmac.sha256()
      .calculateMacSync(
        [
          ...utf8.encode('${Reisepaket._kontext} $zweck'),
          ...von,
          ...an,
          ...zufall,
        ],
        secretKeyData: SecretKeyData(geheimnis),
        nonce: const [],
      )
      .bytes);
}
