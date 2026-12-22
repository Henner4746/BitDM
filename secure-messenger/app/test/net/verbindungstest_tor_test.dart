// verbindungstest_tor_test.dart — "Ueber Tor verbinden" an, Orbot aus.
//
// Seit 27.09.2026. Auf einem S25 stand Tor an, ohne dass Orbot lief. Der
// Verbindungstest sagte nur "keine offene Verbindung zum Relay"; der Schalter,
// der es verursachte, kam nirgends vor. Jetzt gibt es einen eigenen Schritt,
// der den Proxy mit dem SOCKS5-Gruss fragt.

import 'dart:io';

import 'package:bitdm/core/anhang/lager_client.dart';
import 'package:bitdm/core/net/netzweg.dart';
import 'package:bitdm/core/net/relay_client.dart';
import 'package:bitdm/core/verbindungstest.dart';
import 'package:bitdm/data.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ein Relay, der steht und die eigene Adresse kennt.
class _Relay extends Fake implements RelayClient {
  @override
  bool get isConnected => true;
  @override
  dynamic noSuchMethod(Invocation i) =>
      i.memberName == #fetchBundle ? Future<Never>.error('egal') : super.noSuchMethod(i);
}

class _Umgebung implements TestUmgebung {
  _Umgebung(this.torProxy,
      {this.relayClient, String relay = 'https://relay.example'})
      : relay = Uri.parse(relay);

  @override
  final SocksZiel? torProxy;
  @override
  final Uri relay;
  @override
  Uri get lager => Uri.parse('https://dateien.example');
  @override
  String? get eigeneAdresse => 'a' * 56;
  @override
  final RelayClient? relayClient;
  @override
  bool get nurNahbereich => false;
  @override
  bool get naheAn => false;
  @override
  bool get naheLaeuft => false;
  @override
  int get naheKontakte => 0;
  @override
  int get naheInReichweite => 0;
  @override
  HttpClient httpClient() => HttpClient();
  @override
  LagerClient lagerClient() => LagerClient(basis: lager);
}

Future<int> _freierPort() async {
  final s = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final p = s.port;
  await s.close();
  return p;
}

void main() {
  test('SELBST GEBAUT MIT http NACH DRAUSSEN: der Grund steht da, nicht nur "keine Verbindung"', () async {
    final falsch = await Verbindungstest(_Umgebung(null, relay: 'http://relay.example')).lauf();
    expect(falsch.schritte.firstWhere((s) => s.schluessel == 'pruefRelay').detail, contains('https'));
    final richtig = await Verbindungstest(_Umgebung(null)).lauf();
    expect(richtig.schritte.firstWhere((s) => s.schluessel == 'pruefRelay').detail,
        isNot(contains('https')));
  });

  test('TOR AN, NIEMAND AUF DEM PORT: eigener Schritt, klarer Grund, Rest uebersprungen', () async {
    final port = await _freierPort();
    final b = await Verbindungstest(_Umgebung(SocksZiel('127.0.0.1', port))).lauf();
    final tor = b.schritte.firstWhere((s) => s.schluessel == 'pruefTor');
    expect(tor.befund, Befund.schlecht);
    expect(tor.detail, contains('Orbot'));
    expect(tor.detail, contains('127.0.0.1:$port'));
    expect(tor.detail, contains('ausschalten'));
    for (final k in ['pruefRelay', 'pruefAngemeldet', 'pruefLager']) {
      expect(b.schritte.firstWhere((s) => s.schluessel == k).befund, Befund.uebersprungen);
    }
  });

  test('AUF DEM PORT LAEUFT ETWAS, ABER KEIN SOCKS5: auch schlecht', () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    server.listen((c) {
      c.listen((_) {
        c.add('HTTP/1.1 400 Bad Request\r\n\r\n'.codeUnits);
        c.close();
      });
    });
    final b = await Verbindungstest(_Umgebung(SocksZiel('127.0.0.1', server.port))).lauf();
    final tor = b.schritte.firstWhere((s) => s.schluessel == 'pruefTor');
    expect(tor.befund, Befund.schlecht);
    expect(tor.detail, contains('kein SOCKS5'));
  });

  test('ORBOT ANTWORTET: der Schritt ist gut, weiter geht es zum Relay', () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    server.listen((c) {
      c.listen((d) {
        if (d.length >= 3 && d[0] == 5) c.add(const [5, 0]);
      });
    });
    final b = await Verbindungstest(_Umgebung(SocksZiel('127.0.0.1', server.port))).lauf();
    expect(b.schritte.firstWhere((s) => s.schluessel == 'pruefTor').befund, Befund.gut);
    // Der Relay ist in dieser Umgebung nicht verbunden — der naechste Schritt
    // wird also wirklich ausgefuehrt und scheitert, statt uebersprungen zu werden.
    expect(b.schritte.firstWhere((s) => s.schluessel == 'pruefRelay').befund, Befund.schlecht);
  });

  // Nachttest vom 22.12.2026: im Browser stand bei Bluetooth "der Schalter
  // steht auf aus", den es dort nicht gibt, und beim Zwischenlager ein rotes
  // Ausrufezeichen mit "im Browser nicht moeglich".
  test('IM BROWSER: Funk und Anhaenge gibt es dort nicht, und das ist kein Fehler', () async {
    final b = await Verbindungstest(_Umgebung(null, relayClient: _Relay()),
            imBrowser: true)
        .lauf();
    for (final k in ['pruefFunk', 'pruefLager']) {
      final s = b.schritte.firstWhere((s) => s.schluessel == k);
      expect(s.befund, Befund.uebersprungen, reason: k);
      expect(s.detail, isNull, reason: k);
      expect(textFuer('de', s.hinweis!), contains('Browser'), reason: k);
    }
  });

  test('TOR AUS: kein Tor-Schritt', () async {
    final b = await Verbindungstest(_Umgebung(null)).lauf();
    expect(b.schritte.any((s) => s.schluessel == 'pruefTor'), isFalse);
  });
}
