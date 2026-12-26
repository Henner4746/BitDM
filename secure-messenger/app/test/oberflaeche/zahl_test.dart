// Zahlen so, wie man sie in der Sprache schreibt (Funktionstest vom 25.12.2026,
// B-016): "105.9 MB" stand auch auf Deutsch da, und die Fehlermeldung daneben
// nannte "0,0015" als Beispiel.

import 'package:bitdm/core/zahlung/zahlungsanfrage.dart';
import 'package:bitdm/core/wallet/wallet.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/oberflaeche/home.dart' show groesseText;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/n_dialoge_hilfe.dart';

void main() {
  tearDown(() => dezimalzeichen = '.');

  test('KOMMA AUF DEUTSCH, PUNKT AUF ENGLISCH, und der Kern behaelt den Punkt', () {
    expect(groesseText(105900000, 'en'), '105.9 MB');
    expect(zahl('${btcText(150000)} BTC'), '0.0015 BTC');
    dezimalzeichen = ',';
    expect(groesseText(105900000, 'de'), '105,9 MB');
    expect(groesseText(1250000000, 'de'), '1,25 GB');
    expect(groesseText(12000, 'de'), '12 KB');
    expect(zahl('${btcText(150000)} BTC'), '0,0015 BTC');
    expect(zahl('2 BTC'), '2 BTC');
    // Was in Links und Nachrichten steht, liest eine andere App.
    expect(btcText(150000), '0.0015');
    expect(Zahlungsanfrage.btcAusMsat(BigInt.from(150000000)), '0.0015');
  });

  testWidgets('die Sprache der App entscheidet', (tester) async {
    final st = await starteApp(tester);
    expect(dezimalzeichen, '.');
    await tester.runAsync(
        () => st.setzeEinstellungen(st.einstellungen.copyWith(sprache: 'de')));
    await warte(tester);
    expect(dezimalzeichen, ',');
    await tester.pumpWidget(const SizedBox());
  });
}
