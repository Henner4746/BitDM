// lager_web.dart — das Zwischenlager im Browser. Dieselben drei Wege und
// dieselben Fehler wie in anhang/lager_client.dart, nur ohne HttpClient.
//
// HOCHLADEN MIT XMLHttpRequest, HOLEN MIT fetch: nur XHR sagt, wie viel schon
// hinausging, und nur fetch gibt heraus, was vor einem Abriss ankam — ohne das
// finge jedes Fortsetzen (anhang_empfang.dart) wieder vorn an.
//
// DAS LAGER MUSS DEN BROWSER ERLAUBEN (CORS): es liegt auf einer anderen
// Adresse als die Web-App. Die Zeilen fuer nginx stehen in
// deploy/webapp/README.md, "Dateien im Browser".
import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../anhang/abbruch.dart';
import '../anhang/lager_client.dart';

class LagerImBrowser extends LagerClient {
  LagerImBrowser(Uri basis) : super.ohneNetz(basis);

  @override
  Future<void> lege(Marke m, Uint8List geheim,
      {void Function(int)? fortschritt, Abbruch? abbruch}) async {
    if (geheim.length != m.groesse) {
      throw LagerException(
          'Stueck ist ${geheim.length} Byte, die Marke gilt fuer ${m.groesse}');
    }
    final x = web.XMLHttpRequest();
    final fertig = Completer<void>();
    Timer? steht;
    void scheitere(Object e) {
      if (!fertig.isCompleted) fertig.completeError(e);
    }

    void lebt() {
      steht?.cancel();
      steht = Timer(stille, () => scheitere(const LagerException('Uebertragung steht')));
    }

    x.open('PUT', pfadZu('ablegen', m.kennung).toString());
    x
      ..setRequestHeader('X-Bitdm-Size', '${m.groesse}')
      ..setRequestHeader('X-Bitdm-Expires', '${m.ablauf}')
      ..setRequestHeader('X-Bitdm-Token', m.marke)
      ..setRequestHeader('Content-Type', 'application/octet-stream');
    x.upload.onprogress = ((web.ProgressEvent e) {
      lebt();
      if (!fertig.isCompleted) fortschritt?.call(e.loaded.toInt());
    }).toJS;
    x.onload = ((web.Event _) {
      if (x.status == 507) return scheitere(const LagerVoll());
      if (x.status != 200) {
        return scheitere(LagerException('Ablegen abgelehnt', status: x.status));
      }
      if (!fertig.isCompleted) fertig.complete();
    }).toJS;
    x.onerror = ((web.Event _) =>
        scheitere(const LagerException('das Lager antwortet nicht'))).toJS;
    lebt();
    x.send(geheim.toJS);
    try {
      await (abbruch == null ? fertig.future : abbruch.oder(fertig.future));
    } catch (_) {
      fertig.future.ignore();
      x.abort();
      rethrow;
    } finally {
      steht?.cancel();
    }
  }

  @override
  Future<Uint8List> hole(
    String kennung, {
    required int erwarteteGroesse,
    int abByte = 0,
    Uint8List? ziel,
    void Function(int)? fortschritt,
    Abbruch? abbruch,
  }) async {
    final platz = ziel ?? Uint8List(erwarteteGroesse - abByte);
    if (platz.length != erwarteteGroesse - abByte) {
      throw ArgumentError('ziel hat ${platz.length} Byte, es fehlen '
          '${erwarteteGroesse - abByte}');
    }
    final halt = web.AbortController();
    Future<T> warte<T>(Future<T> f, String grund) {
      final mitFrist =
          f.timeout(stille, onTimeout: () => throw LagerException(grund));
      return abbruch == null ? mitFrist : abbruch.oder(mitFrist);
    }

    var geschrieben = 0;
    try {
      final antwort = await warte(
          _fetch(
              pfadZu('blob', kennung),
              web.RequestInit(
                method: 'GET',
                signal: halt.signal,
                cache: 'no-store',
                credentials: 'omit',
                referrerPolicy: 'no-referrer',
                headers: abByte > 0
                    ? (JSObject()..['Range'] = 'bytes=$abByte-'.toJS)
                    : JSObject(),
              )),
          'keine Antwort');
      if (antwort.status == 404) throw const LagerLeer();
      if (antwort.status != (abByte > 0 ? 206 : 200)) {
        throw LagerException('Holen abgelehnt', status: antwort.status);
      }
      final leser = antwort.body!.getReader() as web.ReadableStreamDefaultReader;
      while (true) {
        final r = await warte(
            leser.read().toDart.onError<Object>(
                (_, _) => throw const LagerException('die Leitung riss ab')),
            'Uebertragung steht');
        if (r.done) break;
        final stueck = (r.value! as JSUint8Array).toDart;
        if (geschrieben + stueck.length > platz.length) throw const LagerZuViel();
        platz.setAll(geschrieben, stueck);
        geschrieben += stueck.length;
        fortschritt?.call(geschrieben);
      }
    } finally {
      halt.abort();
    }
    if (geschrieben != platz.length) {
      throw LagerException('nur $geschrieben von ${platz.length} Byte angekommen');
    }
    return platz;
  }

  static Future<web.Response> _fetch(Uri ziel, web.RequestInit wie) =>
      web.window.fetch(ziel.toString().toJS, wie).toDart.onError<Object>(
          (_, _) => throw const LagerException('das Lager antwortet nicht'));

  @override
  Future<void> wirfWeg(String kennung) async {
    try {
      await _fetch(pfadZu('wegwerfen', kennung),
              web.RequestInit(method: 'DELETE', credentials: 'omit'))
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      // Nicht schlimm: das Lager raeumt nach vierzehn Tagen selbst auf.
    }
  }

  @override
  void schliesse() {}
}
