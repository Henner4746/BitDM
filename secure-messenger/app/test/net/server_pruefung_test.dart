// server_pruefung_test.dart — was "Prüfen" vor dem Umschalten sagt.
//
// DAS GUTE ERGEBNIS KOMMT VOM ECHTEN relay_server.py und blob_server.py. Nur
// was die nicht sein koennen (zu alt, kaputt, fremd), ist nachgestellt.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bitdm/core/net/eigener_server.dart';
import 'package:bitdm/core/net/netzweg.dart';
import 'package:bitdm/core/net/server_pruefung.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/ganzer_server.dart';

/// Eine Pruefstelle, ein guter Name dafuer (localhost), einer mit abgelaufenem
/// und einer mit fremdem Zertifikat. Bei jedem Lauf frisch: so liegt kein
/// Schluessel im Quelltext, und nichts laeuft von selbst ab.
///
/// MIT openssl, weil es ueberall da ist, wo gebaut wird (auf Windows bringt Git
/// es mit), und mit `ca`, weil nur das in jeder Fassung ein Ende in der
/// Vergangenheit annimmt.
void _zertifikate(Directory ort) {
  void openssl(List<String> a) {
    final r = Process.runSync('openssl', a, workingDirectory: ort.path);
    if (r.exitCode != 0) throw StateError('openssl ${a.first}: ${r.stderr}');
  }

  File datei(String name) => File('${ort.path}/$name');
  datei('index.txt').writeAsStringSync('');
  datei('serial').writeAsStringSync('01\n');
  datei('c.cnf').writeAsStringSync('''
[req]
distinguished_name = leer
x509_extensions = selbst
[selbst]
basicConstraints = critical,CA:TRUE
[leer]
[ca]
default_ca = stelle
[stelle]
database = index.txt
new_certs_dir = .
serial = serial
default_md = sha256
policy = egal
unique_subject = no
[egal]
commonName = supplied
''');
  List<String> neu(String n) => [
        'req', '-config', 'c.cnf', '-newkey', 'ec', '-pkeyopt', //
        'ec_paramgen_curve:prime256v1',
        // Das openssl des Macs schreibt sonst die ganze Kurve hinein, und die liest Dart nicht.
        '-pkeyopt', 'ec_param_enc:named_curve', '-nodes', '-keyout', '$n.key', '-subj', '/CN=$n',
      ];
  openssl([...neu('ca'), '-x509', '-days', '30', '-out', 'ca.pem']);
  String zeit(int tage) {
    final d = DateTime.now().toUtc().add(Duration(days: tage)).toIso8601String();
    return '${d.substring(0, 19).replaceAll(RegExp('[-:T]'), '')}Z';
  }

  for (final (n, von, bis, name) in [
    ('gut', -2, 2, 'localhost'),
    ('abgelaufen', -20, -1, 'localhost'),
    ('fremd', -2, 2, 'anderswo.example'),
  ]) {
    openssl([...neu(n), '-out', '$n.csr']);
    datei('$n.ext').writeAsStringSync(
        // Den Zweck verlangt der Mac.
        'subjectAltName = DNS:$name\nextendedKeyUsage = serverAuth\n');
    openssl([
      'ca', '-batch', '-notext', '-config', 'c.cnf', '-cert', 'ca.pem', //
      '-keyfile', 'ca.key', '-in', '$n.csr', '-out', '$n.pem',
      '-startdate', zeit(von), '-enddate', zeit(bis), '-extfile', '$n.ext',
    ]);
  }
}

void main() {
  EigenerServer server(Uri u) => EigenerServer(u);
  Future<ServerErgebnis> pruefe(Uri u, {SocksZiel? socks}) =>
      pruefeServer(server(u), socks: socks, frist: const Duration(seconds: 10));

  /// Ein Webserver, der antwortet, was [antworte] sagt.
  Future<Uri> attrappe(FutureOr<void> Function(HttpRequest) antworte,
      {SecurityContext? tls}) async {
    final s = tls == null
        ? await HttpServer.bind(InternetAddress.loopbackIPv4, 0)
        : await HttpServer.bindSecure(InternetAddress.loopbackIPv4, 0, tls);
    addTearDown(() => s.close(force: true));
    s.listen((a) async {
      try {
        await a.drain<void>();
        await antworte(a);
        await a.response.close();
      } on Object {
        // Die App hat aufgelegt.
      }
    }, onError: (Object _) {});
    return Uri.parse('${tls == null ? 'http://127.0.0.1' : 'https://localhost'}:${s.port}');
  }

  /// Antwortet wie ein BitDM-Server, bis auf das, was [anders] sagt.
  void Function(HttpRequest) bitdm(
          {Map<String, Object?> auskunft = const {},
          String liste = 'keine Geraeteliste'}) =>
      (a) {
        a.response.headers.contentType = ContentType.json;
        if (a.uri.path == '/register/challenge') {
          a.response.write(jsonEncode({
            'nonce': base64.encode(List.filled(32, 7)),
            if (auskunft.isNotEmpty) 'server': auskunft,
          }));
        } else {
          a.response.statusCode = 404;
          a.response.write(jsonEncode({'detail': liste}));
        }
      };

  group('AM ECHTEN SERVER', () {
    test('mit Lager und Push-Server: alles da, und NIEMAND WURDE ANGEMELDET', () async {
      final s = await GanzerServer.starten(
          umgebung: {'BITDM_PUSH_HOSTS': 'push.beispiel.de, nicht gueltig'});
      expect(s, isNotNull, reason: 'Python fehlt');
      addTearDown(s!.beenden);
      final e = await pruefe(s.uri);
      expect(e.befund, ServerBefund.gut);
      expect(e.anhaenge, isTrue);
      expect(e.push, isTrue);
      expect(e.server.push, ['push.beispiel.de']);
      expect(s.frage('SELECT * FROM identities'), isEmpty);
      expect(await s.lager!.anzahlBloecke(), 0);
    });

    test('ohne Lager und Push: gut, und beides steht dabei', () async {
      final s = await GanzerServer.starten(mitLager: false);
      expect(s, isNotNull, reason: 'Python fehlt');
      addTearDown(s!.beenden);
      final e = await pruefe(s.uri);
      expect(e.befund, ServerBefund.gut);
      expect(e.anhaenge, isFalse);
      expect(e.push, isFalse);
    });
  });

  test('EIN SERVER BIS 3.0 passt und sagt nur nichts ueber Push', () async {
    final e = await pruefe(await attrappe(bitdm()));
    expect(e.befund, ServerBefund.gut);
    expect(e.push, isNull);
    expect(e.anhaenge, isFalse);
  });

  test('FALSCHE ADRESSE: da ist niemand', () async {
    final s = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = s.port;
    await s.close();
    expect((await pruefe(Uri.parse('http://127.0.0.1:$port'))).befund,
        ServerBefund.nichtErreichbar);
    expect((await pruefe(Uri.parse('https://gibt-es-nicht.invalid'))).befund,
        ServerBefund.nichtErreichbar);
  });

  test('NIMMT AN UND SCHWEIGT: die Frist greift', () async {
    final s = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(s.close);
    final offen = <Socket>[];
    s.listen(offen.add);
    addTearDown(() {
      for (final x in offen) {
        x.destroy();
      }
    });
    final e = await pruefeServer(server(Uri.parse('http://127.0.0.1:${s.port}')),
        frist: const Duration(seconds: 1));
    expect(e.befund, ServerBefund.nichtErreichbar);
  });

  group('KEIN BITDM-SERVER', () {
    final faelle = <String, FutureOr<void> Function(HttpRequest)>{
      'eine Webseite': (a) => a.response.write('<html>Hallo</html>'),
      'ein 404': (a) => a.response.statusCode = 404,
      'JSON ohne Aufgabe': (a) => a.response.write('{"ok":true}'),
      'eine zu kurze Aufgabe': (a) => a.response.write('{"nonce":"AAAA"}'),
      'keine Zeichenkette': (a) => a.response.write('{"nonce":7}'),
      // Der Mensch hat DIESE Adresse eingegeben.
      'eine Weiterleitung': (a) => a.response
          .redirect(Uri.parse('http://127.0.0.1:1/x'), status: 307),
      // Ein Server, der nicht aufhoert zu reden.
      'ohne Ende': (a) async {
        for (var i = 0; i < 4096; i++) {
          a.response.add(List.filled(4096, 32));
          await a.response.flush();
        }
      },
    };
    faelle.forEach((name, antworte) {
      test(name, () async {
        expect((await pruefe(await attrappe(antworte))).befund, ServerBefund.keinBitdm);
      });
    });

    test('spricht gar kein HTTP', () async {
      final s = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(s.close);
      s.listen((x) {
        x.write('220 smtp.beispiel.de bereit\r\n');
        x.close();
      });
      expect((await pruefe(Uri.parse('http://127.0.0.1:${s.port}'))).befund,
          ServerBefund.keinBitdm);
    });
  });

  test('ZU ALTER SERVER: kennt keine Geraetelisten', () async {
    final e = await pruefe(await attrappe(bitdm(liste: 'Not Found')));
    expect(e.befund, ServerBefund.serverZuAlt);
  });

  test('ZU ALTE APP: der Server verlangt mehr', () async {
    final e = await pruefe(await attrappe(
        bitdm(auskunft: {'fassung': 9, 'mindestens': appServerFassung + 1})));
    expect(e.befund, ServerBefund.appZuAlt);
  });

  test('AUSGELASTET', () async {
    for (final status in [429, 502, 503]) {
      final e = await pruefe(await attrappe((a) => a.response.statusCode = status));
      expect(e.befund, ServerBefund.ausgelastet, reason: '$status');
    }
  });

  group('ZERTIFIKAT', () {
    late Directory ort;

    setUpAll(() {
      ort = Directory.systemTemp.createTempSync('bitdm_zert');
      _zertifikate(ort);
      // Nur diese Pruefstelle, nur in diesem Testlauf.
      SecurityContext.defaultContext.setTrustedCertificates('${ort.path}/ca.pem');
    });
    tearDownAll(() => ort.deleteSync(recursive: true));

    SecurityContext tls(String n) => SecurityContext()
      ..useCertificateChain('${ort.path}/$n.pem')
      ..usePrivateKey('${ort.path}/$n.key');

    test('ein gueltiges geht durch — sonst sagten die beiden darunter nichts', () async {
      expect((await pruefe(await attrappe(bitdm(), tls: tls('gut')))).befund,
          ServerBefund.gut);
    });
    test('ABGELAUFEN', () async {
      expect((await pruefe(await attrappe(bitdm(), tls: tls('abgelaufen')))).befund,
          ServerBefund.zertifikat);
    });
    test('AUF EINEN ANDEREN NAMEN', () async {
      expect((await pruefe(await attrappe(bitdm(), tls: tls('fremd')))).befund,
          ServerBefund.zertifikat);
    });
  });

  group('TOR', () {
    final onion = Uri.parse('http://${'a' * 56}.onion');

    test('.onion OHNE TOR wird nicht einmal versucht', () async {
      expect((await pruefe(onion)).befund, ServerBefund.torNoetig);
    });

    test('Tor ist an und antwortet nicht', () async {
      final s = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final port = s.port;
      await s.close();
      expect((await pruefe(onion, socks: SocksZiel('127.0.0.1', port))).befund,
          ServerBefund.torStumm);
    });

    test('MIT TOR GEHT JEDE FRAGE DARUEBER, der Name aufgeloest wird dort', () async {
      final ziel = await attrappe(bitdm());
      final gefragt = <String>[];
      final proxy = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(proxy.close);
      proxy.listen((s) {
        Socket? weiter;
        var schritt = 0;
        s.listen((d) async {
          if (schritt == 0) {
            schritt = 1;
            s.add([5, 0]);
          } else if (schritt == 1) {
            schritt = 2;
            gefragt.add(utf8.decode(d.sublist(5, 5 + d[4])));
            weiter = await Socket.connect(ziel.host, ziel.port);
            weiter!.listen(s.add, onDone: s.destroy, onError: (Object _) {});
            s.add([5, 0, 0, 1, 0, 0, 0, 0, 0, 0]);
          } else {
            weiter!.add(d);
          }
        }, onDone: () => weiter?.destroy(), onError: (Object _) {});
      });
      final e = await pruefe(onion, socks: SocksZiel('127.0.0.1', proxy.port));
      expect(e.befund, ServerBefund.gut);
      expect(gefragt.toSet(), {onion.host});
      expect(Netzweg.proxy, isNull, reason: 'die Pruefung stellt nichts um');
    });
  });
}
