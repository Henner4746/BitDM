// schluessel_probe_test.dart — EncryptedDatabase.schluesselPasst.
//
// Die Probe laeuft am Sperrbildschirm mit Woertern, die vielleicht falsch
// sind. Sie darf deshalb nichts anlegen und nichts aendern — auch dann nicht,
// wenn nach einem Absturz noch ein WAL-Rest neben der Datenbank liegt.
import 'dart:io';
import 'dart:typed_data';

import 'package:bitdm/core/store/encrypted_database.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List schluessel(int w) => Uint8List.fromList(List.filled(32, w));

void main() {
  late Directory tmp;
  late String pfad;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('bitdm_probe');
    pfad = '${tmp.path}/b.db';
  });
  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  void fuelle(String p) {
    final db = EncryptedDatabase.open(p, schluessel(1));
    db.transaction((raw) {
      raw.execute('CREATE TABLE probe (t TEXT)');
      raw.execute("INSERT INTO probe VALUES ('da')");
    });
    db.close();
  }

  List<String> lies(String p) {
    final db = EncryptedDatabase.open(p, schluessel(1));
    final zeilen = db.raw.select('SELECT t FROM probe');
    db.close();
    return [for (final z in zeilen) z['t'] as String];
  }

  test('der richtige Schluessel passt, ein falscher nicht', () {
    fuelle(pfad);
    final vorher = File(pfad).readAsBytesSync();
    expect(EncryptedDatabase.schluesselPasst(pfad, schluessel(1)), isTrue);
    expect(EncryptedDatabase.schluesselPasst(pfad, schluessel(2)), isFalse);
    expect(File(pfad).readAsBytesSync(), vorher, reason: 'nur nachgesehen');
    expect(lies(pfad), ['da']);
  });

  test('ohne Datei: nein, und es entsteht auch keine', () {
    expect(EncryptedDatabase.schluesselPasst(pfad, schluessel(1)), isFalse);
    expect(File(pfad).existsSync(), isFalse);
  });

  test('eine leere Datei ist kein Ja', () {
    File(pfad).createSync();
    expect(EncryptedDatabase.schluesselPasst(pfad, schluessel(1)), isFalse);
  });

  test('NACH EINEM ABSTURZ: der WAL-Rest uebersteht die Probe mit dem '
      'falschen Schluessel', () {
    // Der Stand, den ein abgeschossener Prozess hinterlaesst: Datenbank und
    // WAL, kopiert, waehrend sie offen ist.
    final db = EncryptedDatabase.open(pfad, schluessel(1));
    db.transaction((raw) => raw.execute('CREATE TABLE probe (t TEXT)'));
    db.transaction((raw) => raw.execute("INSERT INTO probe VALUES ('neu')"));
    final rest = '${tmp.path}/rest.db';
    File(pfad).copySync(rest);
    expect(File('$pfad-wal').existsSync(), isTrue,
        reason: 'ohne WAL prueft dieser Fall nichts');
    File('$pfad-wal').copySync('$rest-wal');
    db.close();

    expect(EncryptedDatabase.schluesselPasst(rest, schluessel(2)), isFalse);
    expect(EncryptedDatabase.schluesselPasst(rest, schluessel(1)), isTrue);
    expect(lies(rest), ['neu']);
  });
}
