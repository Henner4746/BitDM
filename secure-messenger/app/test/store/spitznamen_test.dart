// spitznamen_test.dart — Spitznamen in der Ablage und in der Sicherung.
//
// KEINE NEUE SCHEMA-STUFE: die Spalte `contacts.display_name` gibt es seit
// Stufe 2 (encrypted_database.dart `_schemaV2`); bis Dezember 2026 wurde sie
// nur nie beschrieben. Geprueft wird deshalb, dass sie da ist, dass ein
// Kontakt ohne Namen null liest, und dass der Name Neustart, Loeschen und
// Sicherung so uebersteht, wie versprochen:
//
//  - Er geht MIT in die verschluesselte Sicherung und kommt beim Einspielen
//    zurueck.
//  - Er ueberschreibt beim Einspielen keinen Namen, der hier schon steht
//    (dieselbe Regel wie `INSERT OR IGNORE` fuer alles andere).
//  - Was aus der Datei kommt, wird geglaettet wie beim Setzen — die Datei
//    kann veraendert sein.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/crypto/key_derivation.dart';
import 'package:bitdm/core/models.dart';
import 'package:bitdm/core/spitzname.dart';
import 'package:bitdm/core/store/chat_repository.dart';
import 'package:bitdm/core/store/encrypted_database.dart';
import 'package:bitdm/core/store/sicherung.dart';
import 'package:bitdm/core/store/signal_store_repository.dart';
import 'package:flutter_test/flutter_test.dart';

const anna = 'bitdmanna';
const bob = 'bitdmbob';

void main() {
  late Directory tmp;
  late DerivedKeys ich;
  var n = 0;

  setUpAll(() async {
    ich = await KeyDerivation.fromMnemonic(Bip39.generate());
  });
  setUp(() => tmp = Directory.systemTemp.createTempSync('bitdm_spitznamen'));
  tearDown(() {
    try {
      tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  /// Eine frische Ablage in einer eigenen Datei.
  (EncryptedDatabase, ChatRepository) ablage() {
    final db = EncryptedDatabase.open('${tmp.path}/t${n++}.db', ich.databaseKey);
    addTearDown(db.close);
    return (db, ChatRepository(db, SignalStoreRepository(db)));
  }

  Contact kontakt(String id, {String? name}) =>
      Contact(id: id, addedAt: DateTime.utc(2026, 12, 20), displayName: name);

  group('Ablage', () {
    test('die Spalte ist da, ohne neue Stufe', () {
      final (db, _) = ablage();
      final spalten = db.raw
          .select('PRAGMA table_info(contacts)')
          .map((r) => r['name'] as String)
          .toSet();
      expect(spalten, contains('display_name'));
    });

    test('ohne Namen liest der Kontakt null, mit Namen den Namen', () {
      final (_, chats) = ablage();
      chats.speichereKontakt(kontakt(anna));
      expect(chats.kontakt(anna)!.displayName, isNull);

      chats.speichereKontakt(chats.kontakt(anna)!.copyWith(displayName: 'Oma'));
      expect(chats.kontakt(anna)!.displayName, 'Oma');
    });

    test('LOESCHEN geht: copyWith(displayName: null) nimmt ihn weg', () {
      // Bis Dezember 2026 hiess `displayName ?? this.displayName`: null
      // behielt den alten Namen, und es gab keinen Weg, ihn loszuwerden.
      final (_, chats) = ablage();
      chats.speichereKontakt(kontakt(anna, name: 'Oma'));
      chats.speichereKontakt(chats.kontakt(anna)!.copyWith(displayName: null));
      expect(chats.kontakt(anna)!.displayName, isNull);
    });

    test('ein anderes Feld zu aendern laesst den Namen stehen', () {
      final (_, chats) = ablage();
      chats.speichereKontakt(kontakt(anna, name: 'Oma'));
      chats.speichereKontakt(chats.kontakt(anna)!.copyWith(stumm: true));
      expect(chats.kontakt(anna)!.displayName, 'Oma');
      expect(chats.kontakt(anna)!.stumm, isTrue);
    });

    test('der Name uebersteht das Schliessen der Datei', () {
      final pfad = '${tmp.path}/neustart.db';
      var db = EncryptedDatabase.open(pfad, ich.databaseKey);
      ChatRepository(db, SignalStoreRepository(db))
          .speichereKontakt(kontakt(anna, name: 'Oma Erna'));
      db.close();

      db = EncryptedDatabase.open(pfad, ich.databaseKey);
      addTearDown(db.close);
      expect(ChatRepository(db, SignalStoreRepository(db)).kontakt(anna)!.displayName,
          'Oma Erna');
    });
  });

  group('Sicherung', () {
    test('der Name geht mit hinein und kommt beim Einspielen zurueck', () async {
      final (_, alt) = ablage();
      alt.speichereKontakt(kontakt(anna, name: 'Oma Erna'));
      alt.speichereKontakt(kontakt(bob));

      // DER GANZE WEG, verschluesselt wie in erstelleSicherung: Schluessel
      // aus der Entropie, Datei, wieder auf.
      final entropie = Uint8List.fromList(List.generate(16, (i) => i * 7));
      final schluessel = await Sicherung.schluessel(entropie);
      final datei = await Sicherung.verpacke(alt.sicherungsInhalt(), schluessel);
      expect(utf8.decode(datei, allowMalformed: true), isNot(contains('Oma Erna')),
          reason: 'der Name steht in der Datei im Klartext');

      final (_, neu) = ablage();
      neu.spieleSicherungEin(await Sicherung.entpacke(datei, schluessel));
      expect(neu.kontakt(anna)!.displayName, 'Oma Erna');
      expect(neu.kontakt(bob)!.displayName, isNull);
    });

    test('ein Kontakt, der schon da ist, bekommt den fehlenden Namen', () {
      // Der Fall nach dem Wiederherstellen: Anna hat schon wieder
      // geschrieben, bevor die Sicherung eingespielt wurde.
      final (_, alt) = ablage();
      alt.speichereKontakt(kontakt(anna, name: 'Oma Erna'));
      final (_, neu) = ablage();
      neu.speichereKontakt(kontakt(anna));

      neu.spieleSicherungEin(alt.sicherungsInhalt());
      expect(neu.kontakt(anna)!.displayName, 'Oma Erna');
    });

    test('ein Name, der hier schon steht, bleibt', () {
      final (_, alt) = ablage();
      alt.speichereKontakt(kontakt(anna, name: 'Alter Name'));
      final (_, neu) = ablage();
      neu.speichereKontakt(kontakt(anna, name: 'Neuer Name'));

      neu.spieleSicherungEin(alt.sicherungsInhalt());
      expect(neu.kontakt(anna)!.displayName, 'Neuer Name');
    });

    test('was aus der Datei kommt, wird geglaettet', () {
      final (_, neu) = ablage();
      Map<String, Object?> zeile(String adresse, Object? name) => {
            'address': adresse,
            'added_at': 0,
            'state': ContactState.active.index,
            'verified': 0,
            'zeigt_anwesenheit': 1,
            'angeheftet': 0,
            'archiviert': 0,
            'stumm': 0,
            'frist': null,
            'display_name': name,
          };
      neu.spieleSicherungEin({
        'v': 1,
        'kontakte': [
          zeile(anna, '  Oma\n\u202EErna  ${'x' * 80}'),
          zeile(bob, 42),
          zeile('bitdmcarl', '   '),
        ],
      });
      final a = neu.kontakt(anna)!.displayName!;
      expect(a, startsWith('Oma Erna'));
      expect(a.runes.length, lessThanOrEqualTo(Spitzname.maxLaenge));
      expect(a, isNot(contains('\n')));
      expect(a, isNot(contains('\u202E')));
      expect(neu.kontakt(bob)!.displayName, isNull,
          reason: 'eine Zahl ist kein Name');
      expect(neu.kontakt('bitdmcarl')!.displayName, isNull,
          reason: 'nur Leerzeichen sind kein Name');
    });

    test('eine Sicherung von vorher (ohne Namen) geht weiter auf', () {
      final (_, neu) = ablage();
      neu.spieleSicherungEin({
        'v': 1,
        'kontakte': [
          {
            'address': anna,
            'added_at': 0,
            'state': ContactState.active.index,
            'verified': 0,
            'zeigt_anwesenheit': 1,
            'angeheftet': 0,
            'archiviert': 0,
            'stumm': 0,
            'frist': null,
          },
        ],
      });
      expect(neu.kontakt(anna), isNotNull);
      expect(neu.kontakt(anna)!.displayName, isNull);
    });
  });

  group('Spitzname.bereinigt', () {
    test('leer, nur Leerzeichen und kein Text heissen: kein Name', () {
      expect(Spitzname.bereinigt(null), isNull);
      expect(Spitzname.bereinigt(''), isNull);
      expect(Spitzname.bereinigt('  \t\n '), isNull);
      expect(Spitzname.bereinigt(7), isNull);
    });

    test('Raender weg, Leerraum innen zu einem Leerzeichen', () {
      expect(Spitzname.bereinigt('  Oma   Erna '), 'Oma Erna');
      expect(Spitzname.bereinigt('Oma\nErna'), 'Oma Erna');
    });

    test('Richtungszeichen fliegen raus', () {
      expect(Spitzname.bereinigt('Max\u202E\u2066'), 'Max');
    });

    test('Umlaute und Zeichen ausserhalb der Grundebene bleiben ganz', () {
      expect(Spitzname.bereinigt('Jürgen 😀'), 'Jürgen 😀');
      // Abgeschnitten wird an Codepunkten, nie mitten in einem Ersatzpaar.
      final lang = '😀' * 50;
      final kurz = Spitzname.bereinigt(lang)!;
      expect(kurz.runes.length, Spitzname.maxLaenge);
      expect(kurz, '😀' * Spitzname.maxLaenge);
    });
  });
}
