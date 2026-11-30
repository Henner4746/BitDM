// wallet_regtest_test.dart — die eingebaute Wallet gegen einen ECHTEN bitcoind.
//
// Nur, wenn BITDM_REGTEST_ESPLORA gesetzt ist (tool/wallet_regtest/starte.sh,
// dann BITDM_REGTEST_ESPLORA=http://127.0.0.1:3002). Sonst uebersprungen — die
// gewoehnliche Suite braucht kein bitcoind.
//
// Was er zeigt, und was kein anderer Test zeigen kann: bitcoind nimmt die
// Transaktion an. Der Knoten prueft Signaturen, Skripte, Betraege, Gebuehr und
// Standardregeln (niedriges S, Staub) selbst; eine Zeile falsch, und
// sendrawtransaction lehnt ab.

import 'dart:convert';
import 'dart:io';

import 'package:bitdm/core/wallet/adresse.dart';
import 'package:bitdm/core/wallet/esplora.dart';
import 'package:bitdm/core/wallet/wallet.dart';
import 'package:flutter_test/flutter_test.dart';

final _url = Platform.environment['BITDM_REGTEST_ESPLORA'];

Future<String> _post(String pfad, [Map<String, Object?>? j]) async {
  final c = HttpClient();
  try {
    final r = await c.postUrl(Uri.parse('$_url$pfad'));
    final b = utf8.encode(j == null ? '' : jsonEncode(j));
    r.contentLength = b.length;
    r.add(b);
    final a = await r.close();
    final t = await utf8.decodeStream(a);
    if (a.statusCode != 200) throw StateError('$pfad: ${a.statusCode} $t');
    return t;
  } finally {
    c.close();
  }
}

void main() {
  test('EMPFANGEN, SENDEN MIT WECHSELGELD, BESTAETIGEN — gegen bitcoind', () async {
    final w = await Wallet.aus(WalletDaten(
        woerter: Wallet.neueWoerter(), netz: BitcoinNetz.regtest, esplora: _url!));

    var s = await w.aktualisiere();
    expect(s.gesamt, 0);
    final empfang = s.empfangsAdresse;
    expect(empfang, startsWith('bcrt1q'));

    // bitcoind zahlt 0,5 BTC an die Wallet und baut einen Block.
    await _post('/_regtest/fund', {'adresse': empfang, 'btc': 0.5});
    s = await w.aktualisiere();
    expect(s.bestaetigt, 50000000);
    expect(s.empfangsAdresse, isNot(empfang), reason: 'die benutzte ist verbraucht');

    // Die Wallet zahlt 0,1234 BTC an eine Adresse von bitcoind.
    final ziel = (await _post('/_regtest/neue_adresse')).trim();
    final g = await w.gebuehren();
    final z = w.baue(ziel: ziel, betrag: 12340000, satProVbyte: g.normal);
    expect(z.wechselgeld, greaterThan(0));
    final txid = await w.sende(z);
    expect(txid, z.txid, reason: 'bitcoind hat sie angenommen');

    // Im Mempool: 0 Bestaetigungen, Betrag an das Ziel stimmt.
    var p = await w.pruefeZahlung(txid, ziel);
    expect(p.bestaetigungen, 0);
    expect(p.anAdresse, 12340000);

    await _post('/_regtest/mine');
    p = await w.pruefeZahlung(txid, ziel);
    expect(p.bestaetigungen, 1);

    s = await w.aktualisiere();
    expect(s.gesamt, 50000000 - 12340000 - z.gebuehr,
        reason: 'Wechselgeld zurueck an die eigene Wechseladresse');
    expect(s.verlauf.map((b) => b.saldo).toSet(), {50000000, -(12340000 + z.gebuehr)});

    // Und alles, was uebrig ist, an bitcoind — danach ist die Wallet leer.
    final rest = w.baue(ziel: ziel, betrag: null, satProVbyte: 1);
    await w.sende(rest);
    await _post('/_regtest/mine');
    s = await w.aktualisiere();
    expect(s.gesamt, 0);
  }, skip: _url == null ? 'kein Regtest (BITDM_REGTEST_ESPLORA)' : false,
      timeout: const Timeout(Duration(minutes: 3)));

  test('eine kaputte Transaktion lehnt der Knoten ab, und die Wallet meldet es', () async {
    final e = EsploraHttp(_url!);
    await expectLater(e.senden('0200000000'), throwsA(isA<EsploraFehler>()));
  }, skip: _url == null ? 'kein Regtest (BITDM_REGTEST_ESPLORA)' : false);
}
