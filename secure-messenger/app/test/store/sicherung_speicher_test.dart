// Eine Sicherung mit Dateien darin darf nicht ein Vielfaches ihrer Groesse an
// Speicher brauchen.
//
// ZWEITERTEST VOM 25.12.2026: beim Verpacken wurde jedes Byte erst ein Eintrag in
// einer Liste, das nimmt achtmal so viel. In WebKit stuerzte die Seite bei einer
// Datei von 40 MB ab, und erlaubt sind 100.
//
// EIGENE DATEI: gemessen wird die Spitze des ganzen Prozesses.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bitdm/core/store/sicherung.dart';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('VERPACKEN UND ENTPACKEN BRAUCHT KEIN VIELFACHES AN SPEICHER', () async {
    final datei = Uint8List(24 << 20);
    for (var i = 0; i < datei.length; i += 997) {
      datei[i] = i & 255;
    }
    final schluessel = SecretKey(List.filled(32, 7));
    final inhalt = <String, Object?>{'v': 1, 'text': 'Grüße', 'daten': base64.encode(datei)};
    // Einmal klein, damit nur die Groesse zaehlt.
    await Sicherung.verpacke({'v': 1}, schluessel);

    final vorher = ProcessInfo.maxRss;
    final gepackt = await Sicherung.verpacke(inhalt, schluessel);
    final dazu = (ProcessInfo.maxRss - vorher) >> 20;
    // ignore: avoid_print
    print('verpacken: $dazu MB fuer ${gepackt.length >> 20} MB');
    expect(dazu, lessThan(250));

    final wieder = await Sicherung.entpacke(gepackt, schluessel);
    expect(wieder['text'], 'Grüße');
    expect(base64.decode(wieder['daten']! as String), datei);
  }, timeout: const Timeout(Duration(minutes: 2)));
}
