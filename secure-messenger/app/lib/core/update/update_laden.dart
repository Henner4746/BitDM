// update_laden.dart — die Liste und das Paket holen.
//
// WAS DER SERVER DABEI ERFAEHRT: die Adresse des Anschlusses, welche Fassung und welches System.
// Mehr steht nicht in der Anfrage: keine ID, kein Geraetename, nicht die eigene Fassung, und den
// Namen des Programms, den Dart sonst mitschickt, nehmen wir heraus.
//
// IMMER UEBER [Netzweg]: ist Tor an, geht es durch Tor, und steht der Proxy nicht, geht gar
// nichts. Einen zweiten Weg gibt es hier nicht.
//
// Geprueft wird in update_liste.dart (die Liste) und hier (Groesse und Pruefwert des Pakets).

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/dart.dart';
import 'package:flutter/foundation.dart' show compute;

import '../anhang/abbruch.dart';
import '../net/eigenes_netz.dart';
import '../net/netzweg.dart';
import 'update_liste.dart';

/// Es ging gerade nicht: kein Netz, der Server antwortet nicht, oder dort liegt nichts. Spaeter
/// vielleicht schon.
class UpdateNetzfehler implements Exception {
  const UpdateNetzfehler(this.grund, {this.fehlt = false});
  final String grund;

  /// Der Server ist da, hat zu dieser Fassung aber nichts (404).
  final bool fehlt;
  @override
  String toString() => 'UpdateNetzfehler: $grund';
}

/// Kein Platz auf dem Geraet.
class UpdateKeinPlatz implements Exception {
  const UpdateKeinPlatz();
}

/// Was ankam, ist nicht die Datei aus der Liste, auch beim zweiten Versuch nicht.
class UpdateFalscheDatei implements Exception {
  const UpdateFalscheDatei();
}

class UpdateLader {
  UpdateLader({
    required this.basis,
    HttpClient Function()? client,
    this.stille = const Duration(seconds: 60),
    this.listenFrist = const Duration(seconds: 20),
  }) : _client = client ?? Netzweg.httpClient;

  /// `https://dateien.bitdm.net` (update_schluessel.dart).
  final Uri basis;
  final HttpClient Function() _client;

  /// So lange darf beim Paket GAR NICHTS kommen. Keine Grenze fuer das Ganze: ueber eine duenne
  /// Leitung darf es eine Stunde dauern.
  final Duration stille;

  /// So lange darf die Liste insgesamt brauchen. Sie hat ein paar hundert Byte.
  final Duration listenFrist;

  Uri _adresse(String fassung, String name) {
    if (!updateFassungTaugt(fassung)) throw const UpdateNetzfehler('keine Fassung');
    // Klartext nur im eigenen Netz, wie bei Relay und Zwischenlager.
    if (!serverWegTaugt(basis)) throw const UpdateNetzfehler(serverWegGrund);
    return basis.replace(path: '/update/$fassung/$name');
  }

  /// Die Liste zu [fassung], so wie sie ankam. Geprueft ist daran noch nichts.
  Future<Uint8List> liste(String fassung, {Abbruch? abbruch}) =>
      _mitClient(abbruch, (client) async {
        final antwort = await _frage(client, _adresse(fassung, 'liste'), listenFrist);
        if (antwort.statusCode != 200) throw _absage(antwort.statusCode);
        // ZU GROSS IST KEINE LISTE, und niemand schickt uns damit den Speicher voll.
        const falsch = ListeGiltNicht(ListenGrund.unterschrift);
        if (antwort.contentLength > updateListeHoechstens) throw falsch;
        final aus = BytesBuilder(copy: false);
        await for (final b in antwort) {
          aus.add(b);
          if (aus.length > updateListeHoechstens) throw falsch;
        }
        return aus.takeBytes();
      }, frist: listenFrist);

  /// Holt [datei] nach [ordner] und gibt sie erst her, wenn Groesse und Pruefwert stimmen.
  ///
  /// SOLANGE SIE UNTERWEGS IST, heisst sie `<name>.teil`; reisst es ab, geht es dort weiter.
  /// Liegt sie schon fertig da (von vor einem Neustart), wird nur geprueft.
  Future<File> paket(
    UpdateDatei datei, {
    required String fassung,
    required Directory ordner,
    void Function(double anteil)? fortschritt,
    Abbruch? abbruch,
  }) async {
    final fertig = File('${ordner.path}${Platform.pathSeparator}${datei.name}');
    final teil = File('${fertig.path}.teil');
    try {
      await ordner.create(recursive: true);
      if (await fertig.exists()) {
        if (await istDatei(fertig, datei)) return fertig;
        await fertig.delete();
      }
      for (var versuch = 1;; versuch++) {
        try {
          await _holeRest(datei, _adresse(fassung, datei.name), teil, fortschritt, abbruch);
          if (await istDatei(teil, datei)) return await teil.rename(fertig.path);
        } on UpdateFalscheDatei {
          // Mehr, als die Liste sagt. Weiter wie bei einem falschen Pruefwert.
        }
        // NOCH EINMAL VON VORN: der Anfang kann von einem frueheren Tag stammen, als unter
        // demselben Namen etwas anderes lag.
        if (await teil.exists()) await teil.delete();
        if (versuch == 2) throw const UpdateFalscheDatei();
      }
    } on FileSystemException catch (e) {
      if (!istVoll(e)) throw UpdateNetzfehler('Platte: ${e.osError?.errorCode}');
      // Den Platz wieder hergeben: gebraucht wird er gerade fuer Nachrichten.
      try {
        await teil.delete();
      } on FileSystemException {
        // Dann raeumt es der naechste Versuch.
      }
      throw const UpdateKeinPlatz();
    }
  }

  Future<void> _holeRest(UpdateDatei datei, Uri von, File teil,
      void Function(double)? fortschritt, Abbruch? abbruch) async {
    var da = await teil.exists() ? await teil.length() : 0;
    if (da > datei.groesse) {
      await teil.delete();
      da = 0;
    }
    if (da == datei.groesse) return;
    await _mitClient(abbruch, (client) async {
      final antwort = await _frage(client, von, stille, ab: da);
      // MANCHER SERVER KANN NUR VON VORN und schickt dann alles. Und "ab hier" zaehlt nur, wenn
      // er auch dieselbe Stelle meint.
      if (da > 0 &&
          !(antwort.statusCode == 206 &&
              (antwort.headers.value(HttpHeaders.contentRangeHeader) ?? '')
                  .startsWith('bytes $da-'))) {
        if (antwort.statusCode != 200) {
          // Etwa 416. Beim naechsten Mal ganz von vorn, statt fuer immer hier zu haengen.
          await teil.delete();
          throw _absage(antwort.statusCode);
        }
        da = 0;
      } else if (da == 0 && antwort.statusCode != 200) {
        throw _absage(antwort.statusCode);
      }
      if (antwort.contentLength > datei.groesse - da) throw const UpdateFalscheDatei();

      final aus = await teil.open(mode: da == 0 ? FileMode.writeOnly : FileMode.writeOnlyAppend);
      try {
        await for (final b in antwort.timeout(stille)) {
          // Beim ersten Byte zu viel ist Schluss: mehr als angekuendigt schreibt hier niemand.
          if (da + b.length > datei.groesse) throw const UpdateFalscheDatei();
          await aus.writeFrom(b);
          da += b.length;
          fortschritt?.call(da / datei.groesse);
          if (abbruch?.ausgeloest ?? false) break;
        }
        await aus.flush();
      } finally {
        await aus.close();
      }
      abbruch?.pruefe();
      if (da != datei.groesse) throw const UpdateNetzfehler('abgerissen');
    });
  }

  static UpdateNetzfehler _absage(int status) =>
      UpdateNetzfehler('HTTP $status', fehlt: status == 404 || status == 410);

  static Future<HttpClientResponse> _frage(HttpClient client, Uri wohin, Duration frist,
      {int ab = 0}) async {
    final anfrage = await client.getUrl(wohin).timeout(frist);
    // KEINE UMLEITUNG: wohin es geht, steht fest im Programm.
    anfrage.followRedirects = false;
    anfrage.headers.removeAll(HttpHeaders.userAgentHeader);
    anfrage.headers.removeAll(HttpHeaders.acceptEncodingHeader);
    if (ab > 0) anfrage.headers.set(HttpHeaders.rangeHeader, 'bytes=$ab-');
    return anfrage.close().timeout(frist);
  }

  /// Ein Client fuer eine Anfrage. Bei [abbruch] geht die Leitung sofort zu, auch wenn gerade
  /// nichts fliesst.
  Future<T> _mitClient<T>(Abbruch? abbruch, Future<T> Function(HttpClient) tu,
      {Duration? frist}) async {
    abbruch?.pruefe();
    final client = _client()
      ..connectionTimeout = const Duration(seconds: 20)
      ..userAgent = null
      ..autoUncompress = false;
    var lauf = tu(client);
    if (frist != null) lauf = lauf.timeout(frist);
    try {
      return await (abbruch == null ? lauf : abbruch.oder(lauf));
    } on AnhangAbgebrochen {
      client.close(force: true);
      // BIS DIE DATEI ZU IST: gleich darauf will sie jemand loeschen oder fortsetzen. Mit Frist,
      // denn ein Verbindungsaufbau durch Tor laesst sich nicht abbrechen.
      await lauf
          .then<void>((_) {}, onError: (_) {})
          .timeout(const Duration(seconds: 5), onTimeout: () {});
      rethrow;
    } on TimeoutException {
      throw const UpdateNetzfehler('keine Antwort');
    } on SocketException catch (e) {
      throw UpdateNetzfehler('Netz: ${e.osError?.errorCode}');
    } on HttpException catch (e) {
      throw UpdateNetzfehler(e.message);
    } on TlsException {
      throw const UpdateNetzfehler('TLS');
    } on SocksException {
      throw const UpdateNetzfehler('Tor');
    } finally {
      client.close(force: true);
    }
  }
}

/// Ob [e] heisst: die Platte ist voll (ENOSPC und EDQUOT, unter Windows ERROR_HANDLE_DISK_FULL
/// und ERROR_DISK_FULL).
bool istVoll(FileSystemException e) =>
    (Platform.isWindows ? const {39, 112} : const {28, 122, 69}).contains(e.osError?.errorCode);

/// Ob in [f] genau das steht, was die Liste zu [soll] sagt.
Future<bool> istDatei(File f, UpdateDatei soll) async {
  if (await f.length() != soll.groesse) return false;
  return await compute(_pruefwertVon, f.path) == soll.sha256;
}

/// In einem eigenen Isolate: bei 60 MB stuende sonst die Oberflaeche.
String _pruefwertVon(String pfad) {
  final summe = const DartSha256().newHashSink();
  final f = File(pfad).openSync();
  try {
    final stueck = Uint8List(1 << 18);
    for (int n; (n = f.readIntoSync(stueck)) > 0;) {
      summe.addSlice(stueck, 0, n, false);
    }
  } finally {
    f.closeSync();
  }
  summe.close();
  return hexVon(summe.hashBytes);
}
