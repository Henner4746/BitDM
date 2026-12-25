// rucksack_test.dart — die Obergrenzen, und ob sie einen Neustart ueberstehen.

import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:bitdm/core/nah/reisepaket.dart';
import 'package:bitdm/core/nah/rucksack.dart';
import 'package:bitdm/core/store/encrypted_database.dart';
import 'package:bitdm/core/store/rucksack_ablage.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/handyfeld.dart';

final _r = Random(3);

/// Ein Paket, das nur aussieht wie eines. Fuer die Buchfuehrung genuegt das.
Reisepaket attrappe({int spruenge = 5, Uint8List? quittung}) {
  final b = umschlag(_r, Reisepaket.groesse)
    ..[0] = Reisepaket.fassung
    ..[1] = spruenge;
  if (quittung != null) b.setAll(26, Reisepaket.schlossZu(quittung));
  return Reisepaket.lies(b)!;
}

/// Eine Ablage, die auf Wunsch nicht schreibt, wie bei vollem Speicher.
class _Wackelig extends SpeicherAblage {
  bool kaputt = false;
  @override
  void schreibe(Rucksackaenderung a) =>
      kaputt ? throw StateError('Platte voll') : super.schreibe(a);
}

void main() {
  final t0 = DateTime.utc(2026, 12, 24, 12);
  const klein = Reisegrenzen(
      fremdeBytes: 10 * Reisepaket.groesse, eigeneMax: 2, gemerktMax: 20);

  bool fremd(Rucksack s, Reisepaket p, {int gruppe = 1, DateTime? jetzt}) =>
      s.lege(p, art: Packart.fremd, gruppe: gruppe, jetzt: jetzt ?? t0);

  test('die Voreinstellung: 5 MB, 48 Stunden', () {
    const g = Reisegrenzen();
    expect(g.fremdeMax, 1280);
    expect(g.fremdeMax * Reisepaket.groesse, lessThanOrEqualTo(5 * 1024 * 1024));
    expect(g.haltbarkeit, const Duration(hours: 48));
    expect(g.gemerktMax, greaterThan(g.fremdeMax + g.eigeneMax + g.fuerMichMax));
    expect(g.merkdauer, greaterThan(g.haltbarkeit * 2));
  });

  test('jedes Paket nur einmal, auch wenn es laengst wieder weg ist', () {
    final s = Rucksack(SpeicherAblage(), grenzen: klein);
    final p = attrappe();
    expect(fremd(s, p), isTrue);
    expect(fremd(s, p), isFalse);
    expect(fremd(s, p.mitSpruengen(2)), isFalse,
        reason: 'anderer Zaehlerstand, dasselbe Paket');
    s.raeumeAuf(t0.add(const Duration(hours: 49)));
    expect(s.pakete, isEmpty);
    expect(fremd(s, p, jetzt: t0.add(const Duration(hours: 49))), isFalse);
  });

  test('ALTER: nach 48 Stunden ist es weg, vorher nicht', () {
    final s = Rucksack(SpeicherAblage(), grenzen: klein);
    fremd(s, attrappe());
    s.lege(attrappe(), art: Packart.eigen, gruppe: 0, jetzt: t0, kennung: 'x');
    s.raeumeAuf(t0.add(const Duration(hours: 47)));
    expect(s.pakete, hasLength(2));
    s.raeumeAuf(t0.add(const Duration(hours: 48, seconds: 1)));
    expect(s.pakete, isEmpty);
  });

  test('ALTER: was auf den Kern wartet, bleibt laenger, aber nicht ewig', () {
    final s = Rucksack(SpeicherAblage(), grenzen: klein);
    s.lege(attrappe(), art: Packart.fuerMich, gruppe: 1, jetzt: t0);
    s.raeumeAuf(t0.add(const Duration(days: 13)));
    expect(s.pakete, hasLength(1));
    s.raeumeAuf(t0.add(const Duration(days: 15)));
    expect(s.pakete, isEmpty);
  });

  test('ALTER: eine zurueckgesprungene Uhr macht nichts unsterblich', () {
    final s = Rucksack(SpeicherAblage(), grenzen: klein);
    fremd(s, attrappe(), jetzt: t0.add(const Duration(days: 300)));
    s.raeumeAuf(t0);
    s.raeumeAuf(t0.add(const Duration(hours: 49)));
    expect(s.pakete, isEmpty);
  });

  test('GROESSE: nie mehr als erlaubt, das Aelteste weicht', () {
    final s = Rucksack(SpeicherAblage(), grenzen: klein);
    final erste = attrappe();
    fremd(s, erste);
    for (var i = 1; i <= 30; i++) {
      fremd(s, attrappe(), jetzt: t0.add(Duration(minutes: i)));
      expect(s.zahl(Packart.fremd), lessThanOrEqualTo(10));
    }
    expect(s.zahl(Packart.fremd), 10);
    expect(s.paket(erste.id), isNull);
  });

  test('GROESSE: wer viel hineinschuettet, verdraengt zuerst sich selbst', () {
    final s = Rucksack(SpeicherAblage(), grenzen: klein);
    final andere = [attrappe(), attrappe(), attrappe()];
    for (final p in andere) {
      fremd(s, p, gruppe: 1);
    }
    for (var i = 1; i <= 200; i++) {
      fremd(s, attrappe(), gruppe: 2, jetzt: t0.add(Duration(minutes: i)));
    }
    for (final p in andere) {
      expect(s.paket(p.id), isNotNull, reason: 'aelter, aber nicht von ihm');
    }
  });

  test('eigene weichen nie einem fremden und haben ihre eigene Grenze', () {
    final s = Rucksack(SpeicherAblage(), grenzen: klein);
    bool eigen() => s.lege(attrappe(),
        art: Packart.eigen, gruppe: 0, jetzt: t0, kennung: 'k');
    expect([eigen(), eigen(), eigen()], [true, true, false]);
    for (var i = 0; i < 50; i++) {
      fremd(s, attrappe());
    }
    expect(s.zahl(Packart.eigen), 2);
  });

  test('MERKLISTE: sie waechst nicht und vergisst nichts, was noch da ist', () {
    final s = Rucksack(SpeicherAblage(), grenzen: klein);
    for (var i = 0; i < 100; i++) {
      fremd(s, attrappe(), jetzt: t0.add(Duration(minutes: i)));
      expect(s.gemerkt.length, lessThanOrEqualTo(20));
    }
    for (final p in s.pakete) {
      expect(s.kennt(p.id), isTrue);
    }
  });

  test('SCHEITERT DAS SCHREIBEN, ist das Paket nicht halb drin', () {
    final ablage = _Wackelig();
    final s = Rucksack(ablage, grenzen: klein);
    final vorher = attrappe(), p = attrappe();
    fremd(s, vorher);
    bool eigen() =>
        s.lege(p, art: Packart.eigen, gruppe: 0, jetzt: t0, kennung: 'k');
    ablage.kaputt = true;
    expect(eigen, throwsStateError);
    expect(s.pakete.map((x) => hex(x.id)), [hex(vorher.id)]);
    ablage.kaputt = false;
    expect(eigen(), isTrue, reason: 'der zweite Versuch gelingt');
    expect(s.paket(p.id), isNotNull);
  });

  group('Quittung', () {
    final q = umschlag(_r, Reisepaket.quittungLaenge);

    test('die richtige loescht, auch eine verdorbene Kopie', () {
      final s = Rucksack(SpeicherAblage(), grenzen: klein);
      final echt = attrappe(quittung: q);
      final kopie =
          Reisepaket.lies(Uint8List.fromList(echt.bytes)..[3000] ^= 1)!;
      fremd(s, echt);
      fremd(s, kopie);
      fremd(s, attrappe());
      s.nimmQuittung(q, t0);
      expect(s.pakete, hasLength(1));
    });

    test('eine erfundene loescht nichts und wird nicht gemerkt', () {
      final s = Rucksack(SpeicherAblage(), grenzen: klein);
      fremd(s, attrappe(quittung: q));
      for (var i = 0; i < 100; i++) {
        s.nimmQuittung(umschlag(_r, 16), t0);
      }
      expect(s.pakete, hasLength(1));
      expect(s.gemerkt, hasLength(1));
      expect(s.gemerkt.single.quittung, isNull);
    });
  });

  group('In der verschluesselten Datenbank', () {
    late Directory tmp;
    final schluessel = Uint8List.fromList(List.filled(32, 7));
    setUp(() => tmp = Directory.systemTemp.createTempSync('bitdm_rucksack'));
    tearDown(() => tmp.deleteSync(recursive: true));

    test('NEUSTART: alles ist noch da, Alter und Quittung eingeschlossen', () {
      final pfad = '${tmp.path}/a.db';
      final q = umschlag(_r, 16);
      var db = EncryptedDatabase.open(pfad, schluessel);
      var s = Rucksack(DatenbankRucksack(db), grenzen: klein);
      final f = attrappe(spruenge: 3),
          e = attrappe(),
          m = attrappe(spruenge: 0),
          weg = attrappe(quittung: q);
      fremd(s, f, gruppe: 42);
      s.lege(e, art: Packart.eigen, gruppe: 0, jetzt: t0, kennung: 'nachricht-1');
      s.lege(m, art: Packart.fuerMich, gruppe: 9, jetzt: t0);
      fremd(s, weg);
      s.nimmQuittung(q, t0);
      db.close();

      db = EncryptedDatabase.open(pfad, schluessel);
      addTearDown(db.close);
      s = Rucksack(DatenbankRucksack(db), grenzen: klein);
      expect(s.pakete, hasLength(3));
      Rucksackpaket finde(Reisepaket p) =>
          s.pakete.firstWhere((x) => hex(x.id) == hex(p.id));
      expect(finde(f).gruppe, 42);
      expect(finde(f).spruenge, 3);
      expect(finde(f).seit, t0);
      expect(finde(e).kennung, 'nachricht-1');
      expect(finde(m).art, Packart.fuerMich);
      expect(s.paket(f.id)!.bytes, f.bytes);
      expect(s.kennt(weg.id), isTrue);
      expect(
          s.gemerkt.firstWhere((g) => hex(g.id) == hex(weg.id)).quittung, q);

      // Die Haltbarkeit laeuft ueber den Neustart weiter.
      s.raeumeAuf(t0.add(const Duration(hours: 49)));
      expect(s.pakete.map((p) => p.art), [Packart.fuerMich]);
      expect(db.raw.select('SELECT count(*) c FROM reise_rucksack').first['c'], 1);
    });

    test('die Datei enthaelt kein Paket im Klartext', () {
      final pfad = '${tmp.path}/b.db';
      final db = EncryptedDatabase.open(pfad, schluessel);
      final p = attrappe();
      fremd(Rucksack(DatenbankRucksack(db)), p);
      db.close();
      expect(
          enthaelt(File(pfad).readAsBytesSync(), p.bytes.sublist(100, 116)),
          isFalse);
    });

    test('eine Datenbank ohne Weiterreichen bekommt keine Tabelle', () {
      final db = EncryptedDatabase.open('${tmp.path}/c.db', schluessel);
      addTearDown(db.close);
      expect(
          db.raw.select(
              "SELECT name FROM sqlite_master WHERE name LIKE 'reise%'"),
          isEmpty);
    });
  });
}
