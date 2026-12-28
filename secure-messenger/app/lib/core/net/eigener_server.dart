// eigener_server.dart — der Server, den jemand in der App einstellt
// (docs/EIGENER-SERVER.md).
//
// Hier steht nur, WAS EINE ADRESSE IST: lesen, was jemand tippt oder scannt,
// und die Form, in der sie in der Datenbank liegt. Gefragt wird niemand; ob
// dort wirklich ein BitDM-Server steht, prueft server_pruefung.dart.

import 'dart:convert';

import 'package:flutter/foundation.dart' show kDebugMode;

import 'eigenes_netz.dart';

/// Warum aus einer Eingabe keine Adresse wird.
enum ServerFehler {
  leer,
  unlesbar,

  /// http:// ins offene Netz. Dort laese jeder dazwischen mit, wer schreibt.
  nurHttps,
}

/// Ob [server] ein Onion-Dienst ist, also nur ueber Tor zu erreichen.
bool istOnion(Uri server) => server.host.toLowerCase().endsWith('.onion');

/// relay.bitdm.net → dateien.bitdm.net, 127.0.0.1:8099 → 127.0.0.1:8099.
///
/// Der zweite Fall: beides auf demselben Namen, so im Test und auf vielen
/// eigenen Servern.
Uri lagerZu(Uri relay) => relay.host.startsWith('relay.')
    ? relay.replace(host: 'dateien.${relay.host.substring(6)}')
    : relay;

/// Ob [s] der mitgelieferte Server ist, gleich unter welchem seiner Namen:
/// "relay.bitdm.net", "bitdm.net" oder seine Onion-Adresse.
bool istMitgelieferterServer(EigenerServer s, Uri mitgeliefert, Uri? tor) =>
    s.relay.authority == mitgeliefert.authority ||
    s.relay.host == tor?.host ||
    mitgeliefert.host == 'relay.${s.relay.host}' && !s.relay.hasPort;

/// Wie der mitgelieferte Server in der App heisst: "bitdm.net", so kennt ihn
/// jeder. Wer BitDM mit einem eigenen baut, sieht dessen Namen.
String mitgelieferterName(Uri mitgeliefert) =>
    mitgeliefert.host == 'relay.bitdm.net'
        ? 'bitdm.net'
        : EigenerServer(mitgeliefert).name;

/// Statt einer Verbindung zu .onion ohne Tor: gar nicht erst nach dem Namen
/// fragen. Den sieht sonst der DNS-Server, und .onion kennt er ohnehin nicht.
const String onionOhneTorGrund = '.onion geht nur ueber Tor';

class EigenerServer {
  const EigenerServer(this.relay, {this.push = const []});

  /// `https://name[:port]` oder `http(s)://….onion`, ohne Pfad.
  final Uri relay;

  /// Die Push-Server, die er annimmt (`server.push`, relay_server.py). Leer:
  /// keiner, oder er sagt es nicht.
  final List<String> push;

  bool get onion => istOnion(relay);

  /// So steht er in der App. Der Port nur, wenn er vom ueblichen abweicht.
  String get name =>
      relay.hasPort ? '${relay.host}:${relay.port}' : relay.host;

  /// Was man eintippen oder als QR-Code zeigen kann.
  String get adresse => relay.toString();

  /// Ob [endpunkt] bei einem Push-Server liegt, den dieser Server annimmt.
  bool nimmtPush(String endpunkt) {
    final u = Uri.tryParse(endpunkt);
    return u != null &&
        u.scheme == 'https' &&
        push.contains(u.host) &&
        u.path.startsWith('/up');
  }

  String alsText() => jsonEncode({
        'relay': relay.toString(),
        if (push.isNotEmpty) 'push': push,
      });

  /// Aus der Datenbank. Unlesbares ergibt null, also den mitgelieferten
  /// Server: die Zeile wird beim Oeffnen gelesen, und wer dort scheitert, kommt
  /// nie wieder an die Einstellung heran.
  static EigenerServer? ausText(String? text) {
    if (text == null) return null;
    try {
      final m = jsonDecode(text) as Map<String, Object?>;
      final u = Uri.parse(m['relay']! as String);
      if (u.host.isEmpty || !const {'http', 'https'}.contains(u.scheme)) {
        return null;
      }
      return EigenerServer(u, push: pushNamen(m['push']));
    } on Object {
      return null;
    }
  }

  /// Hoechstens ein paar Namen, und nur, was ein Name ist: es kommt vom Server.
  static List<String> pushNamen(Object? roh) => [
        if (roh is List)
          for (final n in roh.take(4))
            if (n is String && _name.hasMatch(n)) n,
      ];

  static final _name =
      RegExp(r'^(?=.{1,253}$)([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z0-9-]{2,63}$');
  static final _zahl = RegExp(r'^\d+(\.\d+)*$');

  /// Liest, was jemand eintippt oder scannt. Genau eines von beiden ist gesetzt.
  ///
  /// OHNE VORSATZ IST ES https (bei .onion http, dort verschluesselt Tor).
  ///
  /// NUR EINFACHE LATEINISCHE ZEICHEN: "аpple.com" mit kyrillischem а sieht aus
  /// wie eine Adresse, der man traut. Kein Pfad, kein Benutzername, nichts
  /// hinter ? oder #: der Server liegt immer an der Wurzel, und was mehr
  /// traegt, ist eine andere Adresse als die, die der Mensch zu sehen glaubt.
  ///
  /// [httpErlaubt]: http im eigenen Netz, nur in Entwicklungsbauten.
  static ({EigenerServer? server, ServerFehler? fehler}) lies(String eingabe,
      {bool httpErlaubt = kDebugMode}) {
    ({EigenerServer? server, ServerFehler? fehler}) nein(ServerFehler f) =>
        (server: null, fehler: f);
    var s = eingabe.trim();
    if (s.isEmpty) return nein(ServerFehler.leer);
    if (s.length > 300 || RegExp(r'[^\x21-\x7e]').hasMatch(s)) {
      return nein(ServerFehler.unlesbar);
    }
    if (!s.contains('://')) {
      final host = s.split(RegExp(r'[/:?#]')).first.toLowerCase();
      s = '${host.endsWith('.onion') ? 'http' : 'https'}://$s';
    }
    final u = Uri.tryParse(s);
    if (u == null ||
        !const {'http', 'https'}.contains(u.scheme) ||
        s.contains('@') ||
        u.hasQuery ||
        u.hasFragment ||
        !const {'', '/'}.contains(u.path) ||
        u.port < 1 ||
        u.port > 65535) {
      return nein(ServerFehler.unlesbar);
    }
    var host = u.host.toLowerCase();
    if (host.endsWith('.')) host = host.substring(0, host.length - 1);
    // Ein Name aus lauter Zahlen ist eine IP-Adresse oder ein Tippfehler darin.
    final ip = _zahl.hasMatch(host) || host.contains(':');
    if (ip) {
      try {
        host.contains(':') ? Uri.parseIPv6Address(host) : Uri.parseIPv4Address(host);
      } on FormatException {
        return nein(ServerFehler.unlesbar);
      }
    } else if (host != 'localhost' && !_name.hasMatch(host)) {
      return nein(ServerFehler.unlesbar);
    }
    final fertig =
        Uri(scheme: u.scheme, host: host, port: u.hasPort ? u.port : null);
    if (u.scheme == 'http' &&
        !istOnion(fertig) &&
        !(httpErlaubt && hostImEigenenNetz(host))) {
      return nein(ServerFehler.nurHttps);
    }
    return (server: EigenerServer(fertig), fehler: null);
  }
}
