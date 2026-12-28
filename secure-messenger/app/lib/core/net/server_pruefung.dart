// server_pruefung.dart — steht unter dieser Adresse ein BitDM-Server, mit dem
// diese App etwas anfangen kann? Gefragt wird VOR dem Umschalten.
//
// OHNE DIE EIGENE ID. Wer nur nachsieht, hat sich noch nicht entschieden, und
// der Server soll bis dahin nicht wissen, wer da klopft. Wo eine ID noetig ist,
// steht eine frisch ausgewuerfelte. Angemeldet wird nichts.
//
// MISSTRAUISCH: unter der Adresse kann alles stehen. Hoechstens [_hoechstens]
// Bytes, eine Frist je Frage, und keiner Weiterleitung nach: geprueft wird die
// Adresse, die dasteht, nicht die, auf die sie zeigt.
//
// KEIN "TROTZDEM VERBINDEN" bei einem falschen Zertifikat. Die Pruefung macht
// das System (dart:io), und dieser Weg hier kennt keinen Schalter dafuer.
//
// Im Browser wird das nie gerufen: dort geht nur der Server, der die Seite
// ausliefert (Einstellungen, "Server").

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../crypto/address.dart';
import 'eigener_server.dart';
import 'eigenes_netz.dart';
import 'netzweg.dart';

/// Was diese App von einem Server verlangt und versteht. Das Gegenstueck ist
/// SERVER_FASSUNG in relay_server.py.
const int appServerFassung = 1;

enum ServerBefund {
  gut,

  /// .onion, aber "Ueber Tor verbinden" ist aus.
  torNoetig,

  /// Tor ist an, antwortet aber nicht.
  torStumm,
  nichtErreichbar,

  /// Fehlt, abgelaufen, auf einen anderen Namen oder selbst gemacht.
  zertifikat,
  keinBitdm,

  /// Vor 2.0.0: er kennt keine Geraetelisten.
  serverZuAlt,

  /// Er verlangt mehr, als diese App kann.
  appZuAlt,
  ausgelastet,
}

class ServerErgebnis {
  const ServerErgebnis(this.befund, this.server,
      {this.anhaenge = false, this.push});

  final ServerBefund befund;

  /// Der gepruefte Server, bei [ServerBefund.gut] mit seinen Push-Servern.
  final EigenerServer server;

  /// Ob das Zwischenlager fuer Fotos und Dateien antwortet.
  final bool anhaenge;

  /// Ob er Push anbietet. Null: er sagt es nicht (Server vor 3.1).
  final bool? push;

  bool get gut => befund == ServerBefund.gut;
}

/// Prueft [server]. [socks]: der Weg ueber Tor, wenn eingeschaltet — er wird
/// hereingereicht und nicht aus [Netzweg.proxy] gelesen, weil im Einstieg noch
/// niemand die Einstellungen geladen hat. Wirft nie.
Future<ServerErgebnis> pruefeServer(EigenerServer server,
    {SocksZiel? socks, Duration? frist}) async {
  if (server.onion && socks == null) {
    return ServerErgebnis(ServerBefund.torNoetig, server);
  }
  final f = _Frager(socks, frist ?? Duration(seconds: socks == null ? 15 : 75));
  try {
    return await _pruefe(server, f);
  } on TlsException {
    return ServerErgebnis(ServerBefund.zertifikat, server);
  } on _Unverstaendlich {
    return ServerErgebnis(ServerBefund.keinBitdm, server);
  } on _Ausgelastet {
    return ServerErgebnis(ServerBefund.ausgelastet, server);
  } on Object {
    // Kein Name, keine Leitung, keine Antwort. Welches davon, hilft niemandem;
    // ob es an Tor liegt, schon.
    final stumm = socks != null && !await _torAntwortet(socks);
    return ServerErgebnis(
        stumm ? ServerBefund.torStumm : ServerBefund.nichtErreichbar, server);
  } finally {
    f.schliesse();
  }
}

Future<ServerErgebnis> _pruefe(EigenerServer server, _Frager f) async {
  final zufall = Random.secure();
  final id = BitdmAddress.encode(
      Uint8List.fromList(List.generate(32, (_) => zufall.nextInt(256))));

  // 1. DIE AUFGABE. Nur ein BitDM-Server antwortet hierauf mit 32 Byte.
  final a = await f.frage('POST', server.relay.replace(path: '/register/challenge'),
      json: jsonEncode({'user_id': id}));
  final aufgabe = a.json;
  if (a.status != 200 || aufgabe == null) throw const _Unverstaendlich();
  final nonce = aufgabe['nonce'];
  try {
    if (nonce is! String || base64.decode(nonce).length != 32) {
      throw const _Unverstaendlich();
    }
  } on FormatException {
    throw const _Unverstaendlich();
  }
  final sagt = aufgabe['server'];
  final auskunft = sagt is Map ? sagt : const <Object?, Object?>{};
  final mindestens = auskunft['mindestens'];
  if (mindestens is int && mindestens > appServerFassung) {
    return ServerErgebnis(ServerBefund.appZuAlt, server);
  }

  // 2. DIE GERAETELISTE. Ein Server ab 2.0.0 sagt "keine Geraeteliste", ein
  // aelterer kennt den Pfad nicht und antwortet mit einem gewoehnlichen 404.
  final g = await f.frage('GET', server.relay.replace(path: '/geraeteliste/$id'));
  if (g.status != 404 || g.json?['detail'] != 'keine Geraeteliste') {
    return ServerErgebnis(ServerBefund.serverZuAlt, server);
  }

  final push = EigenerServer.pushNamen(auskunft['push']);
  return ServerErgebnis(
    ServerBefund.gut,
    EigenerServer(server.relay, push: push),
    anhaenge: auskunft['lager'] != false && await _lagerDa(server, f, zufall),
    push: auskunft['push'] is List ? push.isNotEmpty : null,
  );
}

/// Ob dort ein Zwischenlager steht. Eine erfundene Marke weist es auf seine
/// eigene Art ab; irgendein Webserver sagt etwas anderes. Abgelegt wird nichts.
Future<bool> _lagerDa(EigenerServer server, _Frager f, Random zufall) async {
  final lager = lagerZu(server.relay);
  if (!serverWegTaugt(lager)) return false;
  const zeichen = 'abcdefghijklmnopqrstuvwxyz234567';
  final kennung = List.generate(52, (_) => zeichen[zufall.nextInt(32)]).join();
  try {
    final a = await f.frage('PUT', lager.replace(path: '/ablegen/$kennung'),
        kopf: const {
          'x-bitdm-size': '1',
          'x-bitdm-expires': '0',
          'x-bitdm-token': '0',
        });
    return a.status == 403 && a.json?['detail'] == 'Marke ungueltig';
  } on Object {
    return false;
  }
}

Future<bool> _torAntwortet(SocksZiel z) async {
  try {
    (await Socket.connect(z.host, z.port, timeout: const Duration(seconds: 3)))
        .destroy();
    return true;
  } on Object {
    return false;
  }
}

class _Unverstaendlich implements Exception {
  const _Unverstaendlich();
}

class _Ausgelastet implements Exception {
  const _Ausgelastet();
}

const int _hoechstens = 64 * 1024;

class _Frager {
  _Frager(SocksZiel? socks, this._frist)
      : _http = Netzweg.httpClient(ueber: socks)..connectionTimeout = _frist;

  final HttpClient _http;
  final Duration _frist;

  void schliesse() => _http.close(force: true);

  Future<({int status, Map<String, Object?>? json})> frage(
          String methode, Uri uri,
          {String? json, Map<String, String> kopf = const {}}) =>
      _frage(methode, uri, json, kopf).timeout(_frist);

  Future<({int status, Map<String, Object?>? json})> _frage(
      String methode, Uri uri, String? json, Map<String, String> kopf) async {
    final HttpClientResponse antwort;
    try {
      final req = await _http.openUrl(methode, uri)
        ..followRedirects = false;
      kopf.forEach(req.headers.set);
      if (json == null) {
        req.contentLength = 0;
      } else {
        req.headers.contentType = ContentType.json;
        req.write(json);
      }
      antwort = await req.close();
    } on HttpException {
      // Es ist jemand da, aber er spricht kein HTTP.
      throw const _Unverstaendlich();
    }
    if (const {429, 502, 503, 504}.contains(antwort.statusCode)) {
      throw const _Ausgelastet();
    }
    final bytes = BytesBuilder(copy: false);
    await for (final teil in antwort) {
      bytes.add(teil);
      if (bytes.length > _hoechstens) throw const _Unverstaendlich();
    }
    Object? m;
    try {
      m = jsonDecode(utf8.decode(bytes.takeBytes()));
    } on FormatException {
      m = null;
    }
    return (
      status: antwort.statusCode,
      json: m is Map ? m.cast<String, Object?>() : null,
    );
  }
}
