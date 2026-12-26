// verbindungstest_tor_test.dart — "Ueber Tor verbinden" an, Orbot aus.
//
// Seit 27.09.2026. Auf einem S25 stand Tor an, ohne dass Orbot lief. Der
// Verbindungstest sagte nur "keine offene Verbindung zum Relay"; der Schalter,
// der es verursachte, kam nirgends vor. Jetzt gibt es einen eigenen Schritt,
// der den Proxy mit dem SOCKS5-Gruss fragt.

import 'dart:async';
import 'dart:io';

import 'package:bitdm/core/anhang/lager_client.dart';
import 'package:bitdm/core/net/netz_zugang.dart';
import 'package:bitdm/core/net/netzweg.dart';
import 'package:bitdm/core/net/relay_client.dart';
import 'package:bitdm/core/verbindungstest.dart';
import 'package:bitdm/data.dart';
import 'package:flutter_test/flutter_test.dart';

String _satz(Schritt s) {
  var satz = textFuer('de', s.hinweis!);
  s.werte.forEach((k, v) => satz = satz.replaceAll('{$k}', v));
  return satz;
}

/// Ohne echte Namensaufloesung: hier geht es um die Schritte danach.
Verbindungstest _test(TestUmgebung u, {bool imBrowser = false}) =>
    Verbindungstest(u,
        imBrowser: imBrowser,
        netzlage: (_, {ohneNamen = false}) async => Netzlage.da);

/// Ein Relay, der steht und die eigene Adresse kennt.
class _Relay extends Fake implements RelayClient {
  @override
  bool get isConnected => true;
  @override
  Future<bool> lebt({Duration? frist, Duration hoechstensStill = Duration.zero}) async => true;
  @override
  dynamic noSuchMethod(Invocation i) =>
      i.memberName == #fetchBundle ? Future<Never>.error('egal') : super.noSuchMethod(i);
}

/// Eine frische Leitung, auf der noch nichts zurueckkommt: der Relay raeumt
/// erst die alte weg (relay_client.dart, `anlaufFrist`).
class _StummesRelay extends _Relay {
  @override
  Future<bool> lebt({Duration? frist, Duration hoechstensStill = Duration.zero}) =>
      Completer<bool>().future;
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
    final falsch = await _test(_Umgebung(null, relay: 'http://relay.example')).lauf();
    expect(falsch.schritte.firstWhere((s) => s.schluessel == 'pruefRelay').hinweis, 'n_leitung.nurHttps');
    final richtig = await _test(_Umgebung(null)).lauf();
    expect(richtig.schritte.firstWhere((s) => s.schluessel == 'pruefRelay').hinweis,
        'n_leitung.serverWeg');
  });

  test('TOR AN, NIEMAND AUF DEM PORT: eigener Schritt, klarer Grund, Rest uebersprungen', () async {
    final port = await _freierPort();
    final b = await _test(_Umgebung(SocksZiel('127.0.0.1', port))).lauf();
    final tor = b.schritte.firstWhere((s) => s.schluessel == 'pruefTor');
    expect(tor.befund, Befund.schlecht);
    expect(_satz(tor), contains('127.0.0.1:$port'));
    expect(textFuer('de', tor.rat!), allOf(contains('Orbot'), contains('schalte')));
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
    final b = await _test(_Umgebung(SocksZiel('127.0.0.1', server.port))).lauf();
    final tor = b.schritte.firstWhere((s) => s.schluessel == 'pruefTor');
    expect(tor.befund, Befund.schlecht);
    expect(_satz(tor), contains('kein Tor-Proxy'));
  });

  test('ORBOT ANTWORTET: der Schritt ist gut, weiter geht es zum Relay', () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    server.listen((c) {
      c.listen((d) {
        if (d.length >= 3 && d[0] == 5) c.add(const [5, 0]);
      });
    });
    final b = await _test(_Umgebung(SocksZiel('127.0.0.1', server.port))).lauf();
    expect(b.schritte.firstWhere((s) => s.schluessel == 'pruefTor').befund, Befund.gut);
    // Der Relay ist in dieser Umgebung nicht verbunden — der naechste Schritt
    // wird also wirklich ausgefuehrt und scheitert, statt uebersprungen zu werden.
    expect(b.schritte.firstWhere((s) => s.schluessel == 'pruefRelay').befund, Befund.schlecht);
  });

  // Nachttest vom 22.12.2026: im Browser stand bei Bluetooth "der Schalter
  // steht auf aus", den es dort nicht gibt, und beim Zwischenlager ein rotes
  // Ausrufezeichen mit "im Browser nicht moeglich".
  test('IM BROWSER: Funk gibt es dort nicht, und das ist kein Fehler', () async {
    final b = await _test(_Umgebung(null, relayClient: _Relay()),
            imBrowser: true)
        .lauf();
    final s = b.schritte.firstWhere((s) => s.schluessel == 'pruefFunk');
    expect(s.befund, Befund.uebersprungen);
    expect(s.detail, isNull);
    expect(textFuer('de', s.hinweis!), contains('Browser'));
    // Das Zwischenlager wird dort seit 25.12.2026 wirklich geprueft.
    expect(b.schritte.firstWhere((s) => s.schluessel == 'pruefLager').befund,
        isNot(Befund.uebersprungen));
  });

  // Nachttest vom 22.12.2026 (t03, Fund 14): ohne Netz stand nur "keine offene
  // Verbindung zum Relay" da.
  test('OHNE NETZ: eine einzige rote Zeile, und die nennt das Netz', () async {
    for (final (lage, satz) in [
      (Netzlage.keinNetz, 'n_leitung.keinNetz'),
      (Netzlage.keinInternet, 'n_leitung.keinInternet'),
    ]) {
      final b = await Verbindungstest(_Umgebung(null),
          imBrowser: false,
          netzlage: (_, {ohneNamen = false}) async => lage).lauf();
      expect(b.ersterFehler!.schluessel, 'n_leitung.pruefInternet');
      expect(b.ersterFehler!.hinweis, satz);
      expect(b.ersterFehler!.rat, isNotNull);
      expect(b.schritte.where((s) => s.befund == Befund.schlecht), hasLength(1));
      expect(b.schritte.map((s) => s.schluessel),
          containsAllInOrder(['n_leitung.pruefInternet', 'pruefRelay', 'pruefLager']));
    }
  });

  test('NETZ DA, SERVER WEG: das Internet ist gut, der Server nicht', () async {
    final b = await _test(_Umgebung(null)).lauf();
    expect(b.schritte.firstWhere((s) => s.schluessel == 'n_leitung.pruefInternet').befund,
        Befund.gut);
    expect(b.ersterFehler!.schluessel, 'pruefRelay');
    expect(b.ersterFehler!.rat, 'n_leitung.ratServer');
  });

  // Die Leitung stand eben noch: dann ist es nicht das fremde Netz, und "nimm
  // ein anderes" waere der falsche Rat.
  test('LEITUNG OFFEN, ABER NOCH STUMM: gleich noch einmal, nicht das Netz wechseln',
      () async {
    final b = await Verbindungstest(_Umgebung(null, relayClient: _StummesRelay()),
        imBrowser: false,
        zeitgrenze: const Duration(milliseconds: 200),
        netzlage: (_, {ohneNamen = false}) async => Netzlage.da).lauf();
    expect(b.ersterFehler!.schluessel, 'pruefRelay');
    expect(b.ersterFehler!.hinweis, 'n_leitung.keineAntwort');
    expect(b.ersterFehler!.rat, 'n_leitung.ratGleich');
  });

  test('UEBER TOR wird kein Name aufgeloest', () async {
    bool? ohne;
    await Verbindungstest(_Umgebung(SocksZiel('127.0.0.1', await _freierPort())),
        imBrowser: false, netzlage: (_, {ohneNamen = false}) async {
      ohne = ohneNamen;
      return Netzlage.da;
    }).lauf();
    expect(ohne, isTrue);
  });

  test('DIE ECHTE PRUEFUNG: ein Name, den es nicht gibt', () async {
    expect(await pruefeNetzlage(Uri.parse('https://gibt-es-nicht.invalid')),
        isNot(Netzlage.da));
    expect(await pruefeNetzlage(Uri.parse('http://127.0.0.1:8611')), Netzlage.da);
  });

  test('HAT DER SERVER ABGESAGT, steht sein Grund da', () async {
    for (final a in RelayAbsage.values) {
      final b = await Verbindungstest(_Umgebung(null),
          imBrowser: false,
          absage: a,
          netzlage: (_, {ohneNamen = false}) async => Netzlage.da).lauf();
      final s = b.schritte.firstWhere((s) => s.schluessel == 'pruefRelay');
      expect(textFuer('de', s.hinweis!), isNot(s.hinweis), reason: '$a');
      expect(s.hinweis, startsWith('relay.'));
    }
  });

  test('NICHTS DEUTSCHES IM ENGLISCHEN: jeder Satz kommt aus der Tabelle', () async {
    final port = await _freierPort();
    for (final b in [
      await _test(_Umgebung(null)).lauf(),
      await _test(_Umgebung(null, relayClient: _Relay())).lauf(),
      await _test(_Umgebung(null, relayClient: _Relay()), imBrowser: true).lauf(),
      await _test(_Umgebung(SocksZiel('127.0.0.1', port))).lauf(),
    ]) {
      for (final s in b.schritte) {
        for (final k in [s.schluessel, ?s.hinweis, ?s.rat]) {
          expect(textFuer('en', k), isNot(k), reason: k);
          if (k != 'n_leitung.pruefInternet') {
            expect(textFuer('en', k), isNot(textFuer('de', k)), reason: k);
          }
        }
        expect(s.detail ?? '', isNot(contains(RegExp('[äöüß]|nicht|kein'))));
        if (s.befund == Befund.schlecht) expect(s.hinweis, isNotNull);
      }
    }
  });

  test('TOR AUS: kein Tor-Schritt', () async {
    final b = await _test(_Umgebung(null)).lauf();
    expect(b.schritte.any((s) => s.schluessel == 'pruefTor'), isFalse);
  });
}
