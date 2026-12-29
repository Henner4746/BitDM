// eigener_server_test.dart — was als Adresse eines Servers durchgeht.

import 'package:bitdm/core/net/eigener_server.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String? lies(String s, {bool http = false}) =>
      EigenerServer.lies(s, httpErlaubt: http).server?.adresse;
  ServerFehler? fehler(String s, {bool http = false}) =>
      EigenerServer.lies(s, httpErlaubt: http).fehler;
  final onion = '${'a' * 56}.onion';

  test('OHNE VORSATZ IST ES https, bei .onion http', () {
    expect(lies('relay.beispiel.de'), 'https://relay.beispiel.de');
    expect(lies('  Relay.Beispiel.DE/ \n'), 'https://relay.beispiel.de');
    expect(lies('https://relay.beispiel.de.'), 'https://relay.beispiel.de');
    expect(lies('relay.beispiel.de:8443'), 'https://relay.beispiel.de:8443');
    expect(lies('https://relay.beispiel.de:443'), 'https://relay.beispiel.de');
    expect(lies(onion), 'http://$onion');
    expect(lies('https://$onion'), 'https://$onion');
    expect(lies('192.0.2.7'), 'https://192.0.2.7');
  });

  test('http NUR IN ENTWICKLUNGSBAUTEN, und nur ins eigene Netz', () {
    for (final s in ['http://relay.beispiel.de', 'http://192.168.1.5', 'http://localhost:8080']) {
      expect(fehler(s), ServerFehler.nurHttps, reason: s);
    }
    expect(lies('http://192.168.1.5:8080', http: true), 'http://192.168.1.5:8080');
    expect(lies('http://localhost:8080', http: true), 'http://localhost:8080');
    expect(fehler('http://relay.beispiel.de', http: true), ServerFehler.nurHttps);
    expect(fehler('http://10.beispiel.org', http: true), ServerFehler.nurHttps);
  });

  test('WAS KEINE ADRESSE IST', () {
    expect(fehler('  '), ServerFehler.leer);
    for (final s in [
      'beispiel',
      'relay beispiel.de',
      'ftp://relay.beispiel.de',
      'wss://relay.beispiel.de',
      'https://relay.beispiel.de/pfad',
      'https://relay.beispiel.de?x=1',
      'https://relay.beispiel.de#x',
      // Fuehrt zu boese.example, sieht aber nach bitdm.net aus.
      'https://bitdm.net@boese.example',
      // Kyrillisches а.
      'https://rel\u0430y.bitdm.net',
      'https://-relay.beispiel.de',
      'https://relay..de',
      'https://256.1.1.1',
      'https://relay.beispiel.de:0',
      'https://relay.beispiel.de:99999',
      'https://',
      'bitdm://add/abc',
      'a' * 400,
    ]) {
      expect(fehler(s), ServerFehler.unlesbar, reason: s);
    }
  });

  test('DIE NAMEN DES MITGELIEFERTEN sind kein eigener Server', () {
    final relay = Uri.parse('https://relay.bitdm.net');
    final tor = Uri.parse('https://$onion');
    bool ist(String s) =>
        istMitgelieferterServer(EigenerServer.lies(s).server!, relay, tor);
    for (final s in ['relay.bitdm.net', 'bitdm.net', 'https://BitDM.net/', onion]) {
      expect(ist(s), isTrue, reason: s);
    }
    for (final s in ['relay.bitdm.net:8443', 'dateien.bitdm.net', 'relay.bitdm.net.example.org']) {
      expect(ist(s), isFalse, reason: s);
    }
  });

  test('DAS LAGER STEHT DANEBEN ODER UNTER DEMSELBEN NAMEN', () {
    expect('${lagerZu(Uri.parse('https://relay.beispiel.de:8443'))}',
        'https://dateien.beispiel.de:8443');
    expect('${lagerZu(Uri.parse('https://chat.beispiel.de'))}', 'https://chat.beispiel.de');
  });

  test('AUS DER DATENBANK: hin und zurueck, und Unlesbares ist keiner', () {
    final s = EigenerServer(Uri.parse('https://relay.beispiel.de'),
        push: const ['push.beispiel.de']);
    final wieder = EigenerServer.ausText(s.alsText())!;
    expect(wieder.relay, s.relay);
    expect(wieder.push, s.push);
    for (final t in [null, '', 'x', '{}', '{"relay":7}', '{"relay":"ftp://x"}', '[]']) {
      expect(EigenerServer.ausText(t), isNull, reason: t);
    }
  });

  test('PUSH NUR BEIM GENANNTEN SERVER, und nur echte Namen werden uebernommen', () {
    final s = EigenerServer(Uri.parse('https://relay.beispiel.de'),
        push: EigenerServer.pushNamen(['push.beispiel.de', 'x y', 7, 'https://a.de']));
    expect(s.push, ['push.beispiel.de']);
    expect(s.nimmtPush('https://push.beispiel.de/upABC'), isTrue);
    expect(s.nimmtPush('http://push.beispiel.de/upABC'), isFalse);
    expect(s.nimmtPush('https://push.bitdm.net/upABC'), isFalse);
    expect(s.nimmtPush('https://push.beispiel.de/anderes'), isFalse);
  });
}
