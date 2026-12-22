// eigenes_netz_test.dart — unverschluesselt nur im eigenen Netz, wie es
// docs.html verspricht (Nachttest vom 22.12.2026, g6-vertrauen Fund 12).

import 'dart:typed_data';

import 'package:bitdm/core/anhang/lager_client.dart';
import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/crypto/signal_identity.dart';
import 'package:bitdm/core/net/eigenes_netz.dart';
import 'package:bitdm/core/net/relay_client.dart';
import 'package:bitdm/core/wallet/esplora.dart';
import 'package:bitdm/main.dart' show relayBasis, relayTorUri;
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('wohin http darf', () {
    for (final gut in [
      'https://relay.bitdm.net',
      'https://relay.example.org:8443/bitdm',
      // Der Bauweg mit --dart-define=BITDM_RELAY=...
      'http://127.0.0.1',
      'http://127.0.0.1:8080',
      'http://localhost:8611',
      'http://10.0.2.2:8080', // Emulator
      'http://192.168.178.20:8080',
      'http://172.16.0.1',
      'http://172.31.255.254',
      'http://[::1]:8080',
      'http://[fd12:3456::1]:8080',
      'http://[fe80::1]:8080',
      'http://abcdef.onion',
    ]) {
      expect(serverWegTaugt(Uri.parse(gut)), isTrue, reason: gut);
    }
    for (final schlecht in [
      'http://relay.example.org',
      'http://8.8.8.8',
      'http://172.32.0.1',
      'http://192.169.0.1',
      'http://11.0.0.1',
      // Namen, die nur so aussehen.
      'http://10.beispiel.org',
      'http://127.0.0.1.beispiel.org',
      'http://192.168.0.1.beispiel.org',
      'http://localhost.beispiel.org',
      'http://onion',
      'http://[2001:db8::1]',
      'ws://127.0.0.1',
      'ftp://127.0.0.1',
      'relay.bitdm.net',
      '',
    ]) {
      expect(serverWegTaugt(Uri.parse(schlecht)), isFalse, reason: schlecht);
    }
  });

  test('was ausgeliefert wird, taugt', () {
    expect(serverWegTaugt(Uri.parse(relayBasis)), isTrue);
    expect(relayTorUri == null || serverWegTaugt(relayTorUri!), isTrue);
  });

  test('die Wallet faellt auf solche Namen auch nicht mehr herein', () {
    expect(esploraUrlTaugt('http://10.beispiel.org/api'), isFalse);
    expect(esploraUrlTaugt('http://192.168.178.20:3002'), isTrue);
  });

  test('RELAY: weder Anfrage noch WebSocket im Klartext nach draussen', () async {
    final ich = SignalIdentityBridge.fromDerived(
        await KeyDerivation.fromMnemonic(Bip39.generate()),
        registrationId: SignalIdentityBridge.newRegistrationId());
    for (final (wohin, darf) in [('http://relay.example.org', false), ('http://127.0.0.1:1', true)]) {
      final c = RelayClient(baseUri: Uri.parse(wohin), identity: ich);
      addTearDown(c.dispose);
      for (final weg in [c.connect, () => c.fetchBundle(ich.address)]) {
        await expectLater(
            weg(),
            throwsA(isA<RelayException>().having((e) => e.grund == serverWegGrund,
                'an der Regel gescheitert', !darf)),
            reason: wohin);
      }
    }
  });

  test('ZWISCHENLAGER: dasselbe', () async {
    final l = LagerClient(basis: Uri.parse('http://dateien.example.org'));
    addTearDown(l.schliesse);
    final amWeg = throwsA(isA<LagerException>().having((e) => e.grund, 'grund', serverWegGrund));
    await expectLater(l.hole('00', erwarteteGroesse: 1), amWeg);
    await expectLater(
        l.lege(const Marke(kennung: '00', groesse: 1, ablauf: 0, marke: ''), Uint8List(1)), amWeg);
  });
}
