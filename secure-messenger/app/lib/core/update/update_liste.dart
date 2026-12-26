// update_liste.dart — die unterschriebene Liste einer Fassung: pruefen und lesen.
//
// WORAUF SICH DER UPDATER VERLAESST, und auf nichts sonst. Weder unser Server noch GitHub noch
// Cloudflare soll BitDM allein eine Datei unterschieben koennen. Also gilt nur, was in dieser
// Liste steht, und die Liste gilt nur mit der Unterschrift eines Schluessels, der fest in der
// App steht (update_schluessel.dart). Sein privater Teil liegt bei Henrik und sonst nirgends.
//
//   BitDM-Update 1
//   fassung 3.0.1
//   gueltig-bis 2027-07-15
//   datei linux-x64 bitdm-linux-x64-3.0.1.tar.gz 16984746 <64 Hexzeichen>
//   ende
//   unterschrift e325b01c <Base64>
//
// ZEILEN UND KEIN JSON: Henrik soll lesen koennen, was er unterschreibt, und es gibt fuer
// dieselbe Liste nur eine Schreibweise. Unterschrieben sind die Bytes bis einschliesslich
// "ende\n".
//
// ERST DIE UNTERSCHRIFT, DANN DER INHALT. Vorher wird nur nachgesehen, wo die Unterschrift
// anfaengt. OHNE NETZ UND OHNE PLATTE, damit sich jeder boese Fall im Test nachstellen laesst.
//
// DAS FORMAT LIEGT MIT 3.0.0 FEST: eine App, die schon draussen ist, liest nur dieses.

import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/dart.dart';

import '../../fassung.dart';

/// Ein oeffentlicher RSA-Schluessel mit dem Exponenten 65537.
class UpdateSchluessel {
  const UpdateSchluessel(this.kennung, this.modulus);

  /// Die ersten acht Zeichen vom Fingerabdruck (SHA-256) des Zertifikats.
  final String kennung;

  /// Als Hexzeichen, ohne fuehrende Null.
  final String modulus;
}

/// Warum eine Liste nicht gilt.
enum ListenGrund {
  /// Fehlt, passt nicht, oder die Datei ist gar keine Liste.
  unterschrift(true),

  /// Echt, aber von einer anderen Fassung als angesagt, oder nicht neuer als die eigene: jemand
  /// legt eine alte Liste an die Stelle der neuen.
  andereFassung(true),

  /// Echt, aber abgelaufen. Oder die Uhr dieses Geraets geht weit vor.
  abgelaufen(false),

  /// Echt, aber in einem Format, das erst eine spaetere App kennt.
  formatZuNeu(false),

  /// Echt, aber unlesbar. Dann hat sich BitDM beim Ausstellen vertan.
  unlesbar(false),

  /// Echt, aber ohne eine brauchbare Datei fuer dieses System. So schaltet Henrik den Updater
  /// eines Systems ab, ohne die anderen anzuhalten.
  nichtsFuerHier(false);

  const ListenGrund(this.verdaechtig);

  /// Ob jemand etwas untergeschoben haben koennte. Dann bietet BitDM auch die Webseite nicht an.
  final bool verdaechtig;
}

class ListeGiltNicht implements Exception {
  const ListeGiltNicht(this.grund);
  final ListenGrund grund;
  @override
  String toString() => 'ListeGiltNicht: ${grund.name}';
}

/// Eine Datei aus der Liste.
class UpdateDatei {
  const UpdateDatei({required this.name, required this.groesse, required this.sha256});
  final String name;
  final int groesse;

  /// 64 kleine Hexzeichen.
  final String sha256;
}

/// Mehr hat eine Liste nie. Was groesser ist, wird nicht einmal gelesen.
const int updateListeHoechstens = 16 * 1024;

/// Mehr hat ein Paket nie (die APK 3.0.0 hat 60 MB).
const int updatePaketHoechstens = 200 * 1000 * 1000;

final _fassungsForm = RegExp(r'^[0-9]{1,4}\.[0-9]{1,4}\.[0-9]{1,4}$');

/// Ob [f] so aussieht, dass daraus eine Adresse werden darf. Strenger als `liesFassung` in
/// relay_client.dart: eine Vorabfassung bekommt ueber diesen Weg niemand.
bool updateFassungTaugt(String f) => _fassungsForm.hasMatch(f);

class UpdateListe {
  UpdateListe._(this.fassung, this.gueltigBis, this._zeilen);

  final String fassung;

  /// Der erste Augenblick, in dem sie nicht mehr gilt (UTC).
  final DateTime gueltigBis;

  /// Die Zeilen "datei", ohne dieses Wort.
  final List<List<String>> _zeilen;

  /// Prueft die Unterschrift und liest dann. Wirft [ListeGiltNicht].
  factory UpdateListe.lies(Uint8List roh, {required List<UpdateSchluessel> schluessel}) {
    const falsch = ListeGiltNicht(ListenGrund.unterschrift);
    if (roh.length > updateListeHoechstens) throw falsch;
    // Nur druckbares ASCII und das Zeilenende von Unix. Sonst gaebe es zwei Listen, die gleich
    // aussehen und es nicht sind.
    if (roh.any((b) => b != 0x0a && (b < 0x20 || b > 0x7e))) throw falsch;
    final text = ascii.decode(roh);
    const schluss = '\nende\n';
    final stelle = text.indexOf(schluss);
    if (stelle < 0) throw falsch;
    final bis = stelle + schluss.length;

    final unten = text.substring(bis);
    if (!unten.endsWith('\n')) throw falsch;
    final zeilen = unten.substring(0, unten.length - 1).split('\n');
    // Mehrere, damit ein Wechsel des Schluessels kein neues Format braucht: eine Zeile mit dem
    // alten, eine mit dem neuen. Eine unbekannte Kennung zaehlt nicht.
    if (zeilen.length > 3) throw falsch;
    var gilt = false;
    final unterschrieben = Uint8List.sublistView(roh, 0, bis);
    for (final z in zeilen) {
      final m = _unterschrift.firstMatch(z);
      if (m == null) throw falsch;
      for (final s in schluessel) {
        if (s.kennung != m[1]) continue;
        final Uint8List u;
        try {
          u = base64.decode(m[2]!);
        } on FormatException {
          throw falsch;
        }
        gilt = gilt || unterschriftGilt(unterschrieben, u, s);
      }
    }
    if (!gilt) throw falsch;

    return _liesInhalt(text.substring(0, stelle).split('\n'));
  }

  static final _unterschrift = RegExp(r'^unterschrift ([0-9a-f]{8}) ([A-Za-z0-9+/=]{4,2000})$');

  static UpdateListe _liesInhalt(List<String> zeilen) {
    const unlesbar = ListeGiltNicht(ListenGrund.unlesbar);
    final kopf = RegExp(r'^BitDM-Update ([0-9]{1,4})$').firstMatch(zeilen.first);
    if (kopf == null) throw unlesbar;
    if (kopf[1] != '1') throw const ListeGiltNicht(ListenGrund.formatZuNeu);

    String? fassung;
    DateTime? gueltigBis;
    final dateien = <List<String>>[];
    for (final z in zeilen.skip(1)) {
      final w = z.split(' ');
      switch (w.first) {
        case 'fassung':
          if (fassung != null || w.length != 2 || !updateFassungTaugt(w[1])) throw unlesbar;
          fassung = w[1];
        case 'gueltig-bis':
          if (gueltigBis != null || w.length != 2) throw unlesbar;
          gueltigBis = _tagDanach(w[1]) ?? (throw unlesbar);
        case 'datei':
          dateien.add(w.sublist(1));
        // ALLES ANDERE WIRD UEBERGANGEN. Es ist ja unterschrieben, und eine spaetere App kann
        // damit etwas anfangen, ohne dass diese hier stehen bleibt.
      }
    }
    if (fassung == null || gueltigBis == null) throw unlesbar;
    return UpdateListe._(fassung, gueltigBis, dateien);
  }

  /// "2027-07-15" gilt bis zum Ende dieses Tages in UTC.
  static DateTime? _tagDanach(String s) {
    final m = RegExp(r'^(2[0-9]{3})-([0-9]{2})-([0-9]{2})$').firstMatch(s);
    if (m == null) return null;
    final [j, mo, t] = [for (var i = 1; i <= 3; i++) int.parse(m[i]!)];
    final tag = DateTime.utc(j, mo, t);
    // Den 31. Februar machte DateTime still zum 3. Maerz.
    if (tag.month != mo || tag.day != t) return null;
    return DateTime.utc(j, mo, t + 1);
  }

  /// Die Datei fuer dieses System, oder [ListeGiltNicht].
  ///
  /// [angesagt] hat der Relay genannt, [eigene] laeuft gerade. [name] bildet die App selbst
  /// (update_art.dart): aus der Liste wird nie ein Pfad.
  UpdateDatei fuer({
    required String angesagt,
    required String eigene,
    required String system,
    required String name,
    required DateTime jetzt,
  }) {
    // NIE ZURUECK. Eine alte, echte Fassung mit einer Luecke darin waere sonst der einfachste Weg.
    if (fassung != angesagt || !istNeuereFassung(fassung, eigen: eigene)) {
      throw const ListeGiltNicht(ListenGrund.andereFassung);
    }
    if (!jetzt.toUtc().isBefore(gueltigBis)) throw const ListeGiltNicht(ListenGrund.abgelaufen);
    final hier = [for (final z in _zeilen) if (z.firstOrNull == system) z];
    if (hier.isEmpty) throw const ListeGiltNicht(ListenGrund.nichtsFuerHier);
    const unlesbar = ListeGiltNicht(ListenGrund.unlesbar);
    if (hier.length != 1 || hier.single.length != 4) throw unlesbar;
    final [_, dort, groesse, sha] = hier.single;
    final g = RegExp(r'^[1-9][0-9]{0,8}$').hasMatch(groesse) ? int.parse(groesse) : 0;
    if (dort != name ||
        g == 0 ||
        g > updatePaketHoechstens ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(sha)) {
      throw unlesbar;
    }
    return UpdateDatei(name: name, groesse: g, sha256: sha);
  }
}

/// Ob [unterschrift] von [s] stammt und zu [daten] gehoert: RSA nach PKCS #1 v1.5 mit SHA-256.
///
/// ES WIRD NICHTS ZERLEGT. Der Block, der herauskommen muss, steht vorher fest; verglichen
/// werden alle Bytes. Wer die Unterschrift stattdessen aufmacht und nur den Pruefwert
/// heraussucht, uebersieht Muell davor oder dahinter, und genau so wurden solche
/// Unterschriften schon gefaelscht.
///
/// SELBST GESCHRIEBEN, weil es kein Paket hier so tut: `cryptography` kann diese Art nicht, und
/// `pointycastle` laesst eine zweite Schreibweise gelten. Geheim ist hier nichts, die Rechnung
/// darf also dauern, solange sie will.
bool unterschriftGilt(Uint8List daten, Uint8List unterschrift, UpdateSchluessel s) {
  final n = BigInt.parse(s.modulus, radix: 16);
  final laenge = (n.bitLength + 7) ~/ 8;
  if (unterschrift.length != laenge) return false;
  final zahl = BigInt.parse(hexVon(unterschrift), radix: 16);
  if (zahl >= n) return false;
  final heraus = zahl.modPow(BigInt.from(65537), n).toRadixString(16).padLeft(laenge * 2, '0');

  // SHA-256 in ASN.1 (RFC 8017, 9.2).
  const vorspann = '3031300d060960864801650304020105000420';
  final ende = '00$vorspann${hexVon(const DartSha256().hashSync(daten).bytes)}';
  final auffuellen = laenge * 2 - 4 - ende.length;
  if (auffuellen < 16) return false;
  return heraus == '0001${'f' * auffuellen}$ende';
}

String hexVon(List<int> b) => [for (final x in b) x.toRadixString(16).padLeft(2, '0')].join();
