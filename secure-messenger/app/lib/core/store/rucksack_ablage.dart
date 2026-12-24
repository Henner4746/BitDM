// rucksack_ablage.dart — der Rucksack in der verschluesselten Datenbank.
//
// NICHTS DARIN IST LESBAR, auch nicht mit aufgeschlossener Datenbank: die
// Pakete sind Huellen, die nur der Empfaenger oeffnet, und von wem eines kam,
// steht nicht dabei (nah/rucksack.dart).
//
// OHNE NEUE SCHEMASTUFE. "Fuer andere weiterreichen" ist ab Werk aus; eine
// Stufe legte die Tabellen bei allen an und sperrte jede aeltere Fassung aus,
// fuer etwas, das die meisten nicht benutzen. Sie entstehen deshalb erst mit dem
// Einschalten und verschwinden mit dem Ausschalten ([verwirf]). In die Sicherung
// kommen sie nicht: fremde Pakete gehoeren niemandem, der sie wiederherstellt.

import 'dart:typed_data';

import '../nah/rucksack.dart';
import 'encrypted_database.dart';

class DatenbankRucksack implements RucksackAblage {
  DatenbankRucksack(this._db) {
    _db.transaction((raw) {
      raw.execute('''
        CREATE TABLE IF NOT EXISTS reise_rucksack (
          id       BLOB PRIMARY KEY NOT NULL,
          schloss  BLOB NOT NULL,
          spruenge INTEGER NOT NULL,
          art      TEXT NOT NULL,
          gruppe   INTEGER NOT NULL,
          seit     INTEGER NOT NULL,
          kennung  TEXT,
          bytes    BLOB NOT NULL
        )
      ''');
      raw.execute('''
        CREATE TABLE IF NOT EXISTS reise_gemerkt (
          id          BLOB PRIMARY KEY NOT NULL,
          schloss     BLOB NOT NULL,
          seit        INTEGER NOT NULL,
          quittung    BLOB,
          quittung_ab INTEGER
        )
      ''');
    });
  }

  final EncryptedDatabase _db;

  /// Loescht alles, was dieses Handy fuer andere trug, und was es sich gemerkt
  /// hat.
  static void verwirf(EncryptedDatabase db) => db.transaction((raw) {
        raw.execute('DROP TABLE IF EXISTS reise_rucksack');
        raw.execute('DROP TABLE IF EXISTS reise_gemerkt');
      });

  @override
  ({List<Rucksackpaket> pakete, List<Gemerkt> gemerkt}) lade() => (
        pakete: [
          for (final r in _db.raw.select(
              'SELECT id, schloss, spruenge, art, gruppe, seit, kennung '
              'FROM reise_rucksack ORDER BY seit'))
            Rucksackpaket(
              id: r['id'] as Uint8List,
              schloss: r['schloss'] as Uint8List,
              spruenge: r['spruenge'] as int,
              art: Packart.values.byName(r['art'] as String),
              gruppe: r['gruppe'] as int,
              seit: _zeit(r['seit'] as int),
              kennung: r['kennung'] as String?,
            ),
        ],
        gemerkt: [
          for (final r
              in _db.raw.select('SELECT * FROM reise_gemerkt ORDER BY seit'))
            Gemerkt(
              id: r['id'] as Uint8List,
              schloss: r['schloss'] as Uint8List,
              seit: _zeit(r['seit'] as int),
              quittung: r['quittung'] as Uint8List?,
              quittungAb: switch (r['quittung_ab']) {
                final int ms => _zeit(ms),
                _ => null,
              },
            ),
        ],
      );

  @override
  Uint8List? bytes(Uint8List id) {
    final r =
        _db.raw.select('SELECT bytes FROM reise_rucksack WHERE id = ?', [id]);
    return r.isEmpty ? null : r.first['bytes'] as Uint8List;
  }

  @override
  void schreibe(Rucksackaenderung a) => _db.transaction((raw) {
        // ERST WEG, DANN DAZU: so waechst die Tabelle nie ueber die Grenze.
        for (final id in a.weg) {
          raw.execute('DELETE FROM reise_rucksack WHERE id = ?', [id]);
        }
        for (final id in a.vergessen) {
          raw.execute('DELETE FROM reise_gemerkt WHERE id = ?', [id]);
        }
        for (final (p, bytes) in a.pakete) {
          raw.execute(
              'INSERT OR REPLACE INTO reise_rucksack '
              '(id, schloss, spruenge, art, gruppe, seit, kennung, bytes) '
              'VALUES (?,?,?,?,?,?,?,?)',
              [p.id, p.schloss, p.spruenge, p.art.name, p.gruppe, _ms(p.seit),
                p.kennung, bytes]);
        }
        for (final p in a.geaendert) {
          raw.execute('UPDATE reise_rucksack SET art = ?, seit = ? WHERE id = ?',
              [p.art.name, _ms(p.seit), p.id]);
        }
        for (final g in a.gemerkt) {
          raw.execute(
              'INSERT OR REPLACE INTO reise_gemerkt '
              '(id, schloss, seit, quittung, quittung_ab) VALUES (?,?,?,?,?)',
              [g.id, g.schloss, _ms(g.seit), g.quittung,
                g.quittungAb == null ? null : _ms(g.quittungAb!)]);
        }
      });

  static int _ms(DateTime z) => z.toUtc().millisecondsSinceEpoch;
  static DateTime _zeit(int ms) =>
      DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
}
