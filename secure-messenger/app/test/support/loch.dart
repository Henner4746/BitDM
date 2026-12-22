// loch.dart — eine Leitung, die auf Kommando alles schluckt.
//
// Steht zwischen der App und dem echten Relay. Startet der Router neu oder
// wechselt ein VPN, schliesst niemand die Verbindung: die Bytes gehen hinaus,
// und es kommt nichts zurueck. Ein beendeter Relay oder ein geschlossener
// Socket ist ein ANDERER Fall — den merkt die App sofort.

import 'dart:io';

class Loch {
  Loch._(this._server, this._zielPort) {
    _server.listen(_nimm);
  }

  static Future<Loch> vor(int zielPort) async => Loch._(
      await ServerSocket.bind(InternetAddress.loopbackIPv4, 0), zielPort);

  final ServerSocket _server;
  final int _zielPort;
  final _offen = <Socket>[];

  /// Nichts mehr von der App zum Relay.
  bool schlucktHin = false;

  /// Nichts mehr vom Relay zur App.
  bool schlucktZurueck = false;

  /// Wie oft die App neu angeklopft hat.
  int verbindungen = 0;

  Uri get uri => Uri.parse('http://127.0.0.1:${_server.port}');

  void auf() => schlucktHin = schlucktZurueck = false;
  void zu() => schlucktHin = schlucktZurueck = true;

  Future<void> _nimm(Socket app) async {
    verbindungen++;
    _offen.add(app);
    final Socket relay;
    try {
      relay = await Socket.connect('127.0.0.1', _zielPort);
    } on SocketException {
      app.destroy();
      return;
    }
    _offen.add(relay);
    // EINE EINMAL TOTE LEITUNG BLEIBT TOT, auch wenn das Netz wieder geht:
    // der Router kennt sie nicht mehr.
    var tot = false;
    void leite(Socket von, Socket nach, bool Function() schluckt) {
      von.listen((b) {
        if (tot || schluckt()) {
          tot = true;
          return;
        }
        nach.add(b);
      }, onDone: () {
        // close und nicht destroy: das wuerfe weg, was noch hinaus soll.
        if (!tot) nach.close();
      }, onError: (_) {
        if (!tot) nach.destroy();
      }, cancelOnError: true);
      nach.done.catchError((_) {});
    }

    leite(app, relay, () => schlucktHin);
    leite(relay, app, () => schlucktZurueck);
  }

  Future<void> schliesse() async {
    await _server.close();
    for (final s in _offen) {
      s.destroy();
    }
  }
}
