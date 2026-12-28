// ganzer_server.dart — ein eigener Server, wie ihn jemand aufsetzt: Relay und
// Zwischenlager UNTER EINEM NAMEN, davor ein Stueck, das die Wege aufteilt.
//
// WOZU, WENN ES relay_process UND lager_process GIBT: wer in der App einen
// Server einstellt, nennt nur ihn. Wo das Lager liegt, leitet die App daraus ab
// (eigener_server.dart, lagerZu). Mit zwei Ports waere genau das nicht geprueft.
//
// Nur der Teil davor ist nachgebaut (im Betrieb nginx); dahinter laufen
// relay_server.py und blob_server.py.

import 'dart:async';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

import 'lager_process.dart';
import 'relay_process.dart';

class GanzerServer {
  GanzerServer._(this.relay, this.lager, this._vorbau);

  final Relay relay;
  final Lager? lager;
  final HttpServer _vorbau;

  Uri get uri => Uri.parse('http://127.0.0.1:${_vorbau.port}');

  /// Null, wenn Python oder die Abhaengigkeiten fehlen.
  static Future<GanzerServer?> starten(
      {bool mitLager = true, Map<String, String>? umgebung}) async {
    final lager = mitLager ? await Lager.starten() : null;
    if (mitLager && lager == null) return null;
    final relay = await Relay.starten(
        blobGeheimnis: mitLager ? Lager.geheimnis : null,
        umgebung: {
          if (!mitLager) 'BITDM_BLOB_SECRET_FILE': '/gibt/es/nicht',
          ...?umgebung
        });
    if (relay == null) {
      await lager?.beenden();
      return null;
    }
    final vorbau = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final s = GanzerServer._(relay, lager, vorbau);
    final weiter = HttpClient()..autoUncompress = false;
    vorbau.listen((a) => unawaited(s._bediene(a, weiter).catchError((Object _) {})));
    return s;
  }

  Future<void> _bediene(HttpRequest a, HttpClient weiter) async {
    final erstes = a.uri.pathSegments.firstOrNull;
    if (erstes == 'ws') return _leitung(a);
    final ziel = const {'ablegen', 'blob', 'wegwerfen'}.contains(erstes)
        ? lager?.uri
        : relay.uri;
    if (ziel == null) {
      a.response.statusCode = 404;
      return a.response.close();
    }
    final r = await weiter.openUrl(
        a.method, ziel.replace(path: a.uri.path, query: a.uri.query.isEmpty ? null : a.uri.query));
    a.headers.forEach((name, werte) {
      if (name != 'host') r.headers.set(name, werte);
    });
    await r.addStream(a);
    final antwort = await r.close();
    a.response.statusCode = antwort.statusCode;
    if (antwort.headers.contentType case final c?) a.response.headers.contentType = c;
    await antwort.pipe(a.response);
  }

  /// Die WebSocket, Rahmen fuer Rahmen, samt Schlusscode.
  Future<void> _leitung(HttpRequest a) async {
    final innen = await WebSocket.connect(
        relay.uri.replace(scheme: 'ws', path: '/ws', query: a.uri.query).toString(),
        compression: CompressionOptions.compressionOff);
    final aussen = await WebSocketTransformer.upgrade(a,
        compression: CompressionOptions.compressionOff);
    aussen.listen(innen.add, onDone: () => _schliesse(innen, aussen.closeCode));
    innen.listen(aussen.add, onDone: () => _schliesse(aussen, innen.closeCode));
  }

  /// Nur die eigenen Schlusscodes des Relays (4000 aufwaerts) sagen der App
  /// etwas; manche andere laesst dart:io gar nicht verschicken.
  static void _schliesse(WebSocket ws, int? code) =>
      unawaited(ws.close(code != null && code >= 4000 ? code : 1000));

  /// Was der Relay in seiner Datenbank stehen hat. Fuer alles, was ein Kontakt
  /// oder der alte Server NICHT wissen soll: von aussen ist das nicht zu sehen.
  List<Row> frage(String sql, [List<Object?> werte = const []]) {
    final db = oeffne();
    try {
      return db.select(sql, werte);
    } finally {
      db.close();
    }
  }

  Database oeffne() => sqlite3.open('${relay.datenverzeichnis.path}/relay.db');

  bool kennt(String id) =>
      frage('SELECT 1 FROM identities WHERE user_id = ?', [id]).isNotEmpty;

  Future<void> beenden() async {
    await _vorbau.close(force: true);
    await relay.beenden();
    await lager?.beenden();
  }
}
