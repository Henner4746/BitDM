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

import 'package:bitdm/core/anhang/ruhe_datei.dart';
import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/secret_store.dart';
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

  test('MIT DATEIEN GEHT SIE STUECK FUER STUECK AUF DIE PLATTE, und eine aeltere App '
      'liest sie', () async {
    final ordner = Directory.systemTemp.createTempSync('bitdm-gross');
    addTearDown(() => ordner.deleteSync(recursive: true));
    final kern = RealMessengerCore(
        secretStore: InMemorySecretStore(),
        databasePath: '${ordner.path}/k.db',
        relayUri: Uri.parse('http://127.0.0.1:1'));
    addTearDown(kern.dispose);
    await kern.initialize();
    await kern.createIdentity();
    // Ein Anhang von 80 MB und ein kleiner, wie sie nach dem Holen daliegen.
    Uint8List inhalt(int n) =>
        Uint8List.fromList(List.generate(n, (i) => (i * 7 + i ~/ 251) & 255));
    final stueck = inhalt(1 << 20);
    final klein = inhalt(100001);
    void lege(String id, int groesse, void Function(File) schreibe) {
      final f = File('${ordner.path}/$id');
      schreibe(f);
      final db = kern.datenbankFuerTest.raw;
      db.execute(
          'INSERT INTO messages (id, chat_id, sender_id, body, kind, is_mine, sent_at, status) '
          "VALUES (?, ?, ?, '', 0, 1, 1, 1)",
          [id, kern.myId, kern.myId]);
      db.execute(
          'INSERT INTO anhaenge (message_id, chat_id, sender_id, name, groesse, rezept, '
          "zustand, pfad) VALUES (?, ?, ?, ?, ?, '{}', ?, ?)",
          [id, kern.myId, kern.myId, '$id.bin', groesse, AnhangZustand.da.index, f.path]);
    }

    lege('klein', klein.length, (f) => f.writeAsBytesSync(klein));
    lege('gross', 80 << 20, (f) {
      final z = f.openSync(mode: FileMode.writeOnly);
      for (var i = 0; i < 80; i++) {
        z.writeFromSync(stueck);
      }
      z.closeSync();
    });
    // Passt nicht mehr hinein: 100 MB sind die Grenze.
    lege('zuviel', 90 << 20, (f) => f.writeAsBytesSync(const [1]));

    final vorher = ProcessInfo.maxRss;
    final uhr = Stopwatch()..start();
    final ziel = File('${ordner.path}/s.bitdm');
    final z = await ziel.open(mode: FileMode.writeOnly);
    await for (final s in kern.sicherungsStrom(mitDateien: true)) {
      await z.writeFrom(s);
    }
    await z.close();
    final dazu = (ProcessInfo.maxRss - vorher) >> 20;
    // ignore: avoid_print
    print('80 MB Dateien: $dazu MB dazu, ${uhr.elapsedMilliseconds} ms');
    expect(dazu, lessThan(120));

    // Das Lesen ist unveraendert: ein JSON, die Dateien in base64.
    final wieder = await Sicherung.entpacke(await ziel.readAsBytes(),
        await Sicherung.schluessel(Bip39.mnemonicToEntropy(await kern.getRecoveryPhrase())));
    final dateien = (wieder['dateien']! as List).cast<Map<String, Object?>>();
    expect(dateien.map((d) => d['name']), ['klein.bin', 'gross.bin']);
    expect(kern.sicherungOhne.map((a) => a.name), ['zuviel.bin'],
        reason: 'niemand erfuhr, dass eine Datei fehlt');
    expect(base64.decode(dateien[0]['daten']! as String), klein);
    final gross = base64.decode(dateien[1]['daten']! as String);
    expect(gross.length, 80 << 20);
    expect(Uint8List.sublistView(gross, 79 << 20), stueck);
  }, timeout: const Timeout(Duration(minutes: 4)));

  test('EINE BESCHAEDIGTE KOPIE KOSTET NICHT DIE GANZE SICHERUNG, sie wird genannt', () async {
    final ordner = Directory.systemTemp.createTempSync('bitdm-kaputt');
    addTearDown(() => ordner.deleteSync(recursive: true));
    final kern = RealMessengerCore(
        secretStore: InMemorySecretStore(),
        databasePath: '${ordner.path}/k.db',
        relayUri: Uri.parse('http://127.0.0.1:1'));
    addTearDown(kern.dispose);
    await kern.initialize();
    await kern.createIdentity();
    void lege(String id, String von, int groesse, List<int> bytes) {
      final f = File('${ordner.path}/$id')..writeAsBytesSync(bytes);
      final db = kern.datenbankFuerTest.raw;
      db.execute(
          'INSERT INTO messages (id, chat_id, sender_id, body, kind, is_mine, sent_at, status) '
          "VALUES (?, ?, ?, '', 0, ?, 1, 1)",
          [id, kern.myId, von, von == kern.myId ? 1 : 0]);
      db.execute(
          'INSERT INTO anhaenge (message_id, chat_id, sender_id, name, groesse, rezept, '
          "zustand, pfad) VALUES (?, ?, ?, ?, ?, '{}', ?, ?)",
          [id, kern.myId, von, '$id.bin', groesse, AnhangZustand.da.index, f.path]);
    }

    // Mit unserem Kopf, aber nicht zu entschluesseln: so sieht eine Datei aus,
    // in der ein Stueck verdarb.
    lege('verdorben', kern.myId, 40,
        [...RuheDatei.magie, RuheDatei.fassung, 0, 1, 0, 0, ...List.filled(120, 9)]);
    // Von einem anderen, und nur ein Rest ohne Kopf.
    lege('rest', 'BITD-ANDERER', 5000, const [1, 2, 3, 4, 5]);
    lege('heil', kern.myId, 3, const [7, 8, 9]);

    final gepackt = await kern.erstelleSicherung(mitDateien: true);
    final wieder = await Sicherung.entpacke(gepackt,
        await Sicherung.schluessel(Bip39.mnemonicToEntropy(await kern.getRecoveryPhrase())));
    final dateien = (wieder['dateien']! as List).cast<Map<String, Object?>>();
    expect(dateien.map((d) => d['name']), ['heil.bin']);
    expect(base64.decode(dateien.single['daten']! as String), [7, 8, 9]);
    expect(kern.sicherungOhne.map((a) => a.name), unorderedEquals(['verdorben.bin', 'rest.bin']));
  });

  test('EINSPIELEN GEHT EBENSO STUECK FUER STUECK, auch bei einer aelteren Sicherung',
      () async {
    final ordner = Directory.systemTemp.createTempSync('bitdm-ein');
    addTearDown(() => ordner.deleteSync(recursive: true));
    final kern = RealMessengerCore(
        secretStore: InMemorySecretStore(),
        databasePath: '${ordner.path}/k.db',
        relayUri: Uri.parse('http://127.0.0.1:1'));
    addTearDown(kern.dispose);
    await kern.initialize();
    final ich = await kern.createIdentity().then((_) => kern.myId);
    final schluessel = await Sicherung.schluessel(
        Bip39.mnemonicToEntropy(await kern.getRecoveryPhrase()));
    final klein = Uint8List.fromList(List.generate(3001, (i) => i & 255));
    final datei = File('${ordner.path}/s.bitdm');
    const mb = 80;
    Map<String, Object?> angaben(String id) =>
        {'chat_id': ich, 'sender_id': ich, 'message_id': id, 'name': '$id.bin'};
    final z = await datei.open(mode: FileMode.writeOnly);
    await for (final s in Sicherung.verpackeStrom({
      'v': 1,
      'stand': 2,
      'nachrichten': [
        for (final id in ['klein', 'kaputt', 'gross'])
          {'id': id, 'chat_id': ich, 'sender_id': ich, 'body': '', 'kind': 0,
           'is_mine': 1, 'sent_at': 1, 'status': 1, 'ueber_naehe': 0,
           'bearbeitet_zahl': 0, 'widerrufen': 0, 'angeheftet': 0},
      ],
      'anhaenge': [
        for (final id in ['klein', 'kaputt', 'gross'])
          {'chat_id': ich, 'sender_id': ich, 'message_id': id, 'name': '$id.bin',
           'groesse': 1, 'rezept': '{}'},
      ],
    }, Stream.fromIterable([
      (angaben: angaben('klein'), inhalt: Stream.value(klein)),
      (angaben: angaben('fremd'), inhalt: Stream.value(klein)),
      (
        angaben: angaben('gross'),
        inhalt: Stream.fromIterable(
            Iterable.generate(mb, (i) => Uint8List(1 << 20)..fillRange(0, 1 << 20, i)))
      ),
    ]), schluessel)) {
      await z.writeFrom(s);
    }
    await z.close();

    final vorher = ProcessInfo.maxRss;
    expect(await kern.spieleSicherungAus(datei.openRead, await datei.length()), 3);
    // ignore: avoid_print
    print('einspielen: ${(ProcessInfo.maxRss - vorher) >> 20} MB dazu');
    expect((ProcessInfo.maxRss - vorher) >> 20, lessThan(120));
    await kern.oeffneNotizen();
    final da = await kern.getAnhaenge(ich);
    expect(da['klein']!.zustand, AnhangZustand.da);
    expect(da['kaputt']!.zustand, isNot(AnhangZustand.da));
    expect(await (await kern.entschluesselterAnhang(ich, 'klein')).readAsBytes(), klein);
    var i = 0;
    await for (final s in kern.anhangStuecke(ich, 'gross')) {
      expect((s.length, s.first, s.last), (1 << 20, i, i));
      i++;
    }
    expect(i, mb);
    List<String> teile() => ordner
        .listSync(recursive: true)
        .map((f) => f.path)
        .where((p) => p.endsWith('.teil'))
        .toList();
    expect(teile(), isEmpty, reason: 'was niemand braucht, bleibt nicht liegen');

    // Beschaedigt, ganz am Ende: nichts kommt an, nichts bleibt liegen.
    final roh = await datei.open(mode: FileMode.append);
    await roh.setPosition(await datei.length() - 1);
    await roh.writeFrom([1, 2]);
    await roh.close();
    await expectLater(kern.spieleSicherungAus(datei.openRead, await datei.length()),
        throwsA(isA<SicherungPasstNichtException>()));
    expect(teile(), isEmpty);
  }, timeout: const Timeout(Duration(minutes: 4)));
}
