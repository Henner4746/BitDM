// Das Dateisystem fuer den Browser (core/browser/dateisystem.dart), hier ueber
// einem nachgebauten IndexedDB. Der echte Anhang-Weg laeuft darauf unveraendert:
// genau das ist der Sinn der Sache.
//
// IndexedDB, Auswahl und `fetch` selbst prueft nur ein Browser
// (tools/web_zwei_browser.py).

import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:bitdm/core/anhang/ruhe_datei.dart';
import 'package:bitdm/core/browser/dateisystem.dart';
import 'package:flutter_test/flutter_test.dart';

/// Wie IndexedDB: alles mit Warten, und was geschrieben ist, ueberlebt.
class Speicher implements DateiSpeicher {
  final zeilen = <String, DateiZeile>{};
  final stuecke = <(int, int), Uint8List>{};
  bool voll = false;

  /// Loeschen scheitert (die Verbindung zu IndexedDB ist weg).
  bool streikt = false;

  /// Das Loeschen von allem antwortet nie.
  bool haengt = false;

  Future<void> _kurz() => Future<void>.delayed(Duration.zero);

  @override
  Future<Map<String, DateiZeile>> liste() async => {...zeilen};
  @override
  Future<Uint8List?> stueck(int id, int nr) async {
    await _kurz();
    return stuecke[(id, nr)];
  }

  @override
  Future<void> legeStueck(int id, int nr, Uint8List daten) async {
    await _kurz();
    if (voll) throw const BrowserVoll();
    stuecke[(id, nr)] = Uint8List.fromList(daten);
  }

  @override
  Future<void> setzeZeile(String pfad, DateiZeile zeile) async {
    await _kurz();
    zeilen[pfad] = zeile;
  }

  @override
  Future<void> benenneUm(String alt, String neu, DateiZeile zeile) async {
    await _kurz();
    zeilen
      ..remove(alt)
      ..[neu] = zeile;
  }

  @override
  Future<void> vernichte() async {
    if (haengt) await Completer<void>().future;
    await _kurz();
    if (streikt) throw const FileSystemException('IndexedDB', 'UnknownError');
    zeilen.clear();
    stuecke.clear();
  }

  @override
  Future<void> loesche(String pfad, int id) async {
    await _kurz();
    if (streikt) throw const FileSystemException('IndexedDB', 'UnknownError');
    if (zeilen[pfad]?.id == id) zeilen.remove(pfad);
    stuecke.removeWhere((k, _) => k.$1 == id);
  }

  @override
  Future<void> raeumeAuf(Set<int> bekannt) async =>
      stuecke.removeWhere((k, _) => !bekannt.contains(k.$1));
}

class Quelle implements LeseQuelle {
  Quelle(this.b);
  final Uint8List b;
  final gelesen = <(int, int)>[];
  @override
  int get laenge => b.length;
  @override
  Future<Uint8List> lies(int ab, int bis) async {
    gelesen.add((ab, bis));
    return Uint8List.sublistView(b, ab, bis);
  }
}

Uint8List zufall(int n, [int saat = 1]) {
  final r = Random(saat);
  return Uint8List.fromList(List.generate(n, (_) => r.nextInt(256)));
}

void main() {
  late Speicher sp;
  late BrowserDateisystem d;
  setUp(() async => d = await BrowserDateisystem.oeffne(sp = Speicher()));

  Future<T> hier<T>(Future<T> Function() tun) =>
      IOOverrides.runWithIOOverrides(tun, d);

  const mb = BrowserDateisystem.stueckGroesse;

  test('was im Speicher liegt: anhaenge ja, Klartextkopien und Auswahl nie', () {
    expect(BrowserDateisystem.dauerhaft('anhaenge/x.jpg'), isTrue);
    expect(BrowserDateisystem.dauerhaft('anhaenge/.klar/x.jpg'), isFalse);
    expect(BrowserDateisystem.dauerhaft('zwischen/x.jpg'), isFalse);
    expect(BrowserDateisystem.dauerhaft('wahl/1/x.jpg'), isFalse);
    expect(BrowserDateisystem.normal('./anhaenge//a/../x'), 'anhaenge/x');
  });

  test('schreiben und lesen ueber Stueckgrenzen, auch nach dem Neuladen', () => hier(() async {
        final daten = zufall(2 * mb + 777);
        final f = File('./anhaenge/a.bin');
        final g = await f.open(mode: FileMode.writeOnly);
        // In krummen Haeppchen, wie es der Empfang tut.
        for (var i = 0; i < daten.length;) {
          final n = min(300001, daten.length - i);
          await g.writeFrom(daten, i, i + n);
          i += n;
        }
        await g.flush();
        await g.close();
        expect(await f.length(), daten.length);
        expect(await f.readAsBytes(), daten);

        final neu = await BrowserDateisystem.oeffne(sp);
        final n = neu.createFile('anhaenge/a.bin');
        expect(await n.readAsBytes(), daten);
        final r = await n.open();
        await r.setPosition(mb - 3);
        expect(await r.read(6), daten.sublist(mb - 3, mb + 3));
        await r.setPosition(daten.length - 2);
        expect(await r.read(100), daten.sublist(daten.length - 2));
        expect(await r.read(100), isEmpty);
        await r.close();
      }));

  test('KLARTEXT KOMMT NICHT IN DEN BROWSERSPEICHER', () => hier(() async {
        await File('anhaenge/.klar/geheim.txt').writeAsString('streng geheim');
        await File('zwischen/bild.jpg').writeAsBytes(zufall(mb + 5));
        await d.festschreiben();
        expect(sp.zeilen, isEmpty);
        expect(sp.stuecke, isEmpty);
        expect(await File('anhaenge/.klar/geheim.txt').readAsString(), 'streng geheim');
      }));

  test('die Ablage laeuft darauf unveraendert: verschluesseln, umbenennen, oeffnen',
      () => hier(() async {
        final wurzel = zufall(32, 7);
        final daten = zufall(3 * mb + 11, 8);
        final teil = File('anhaenge/x.jpg.teil');
        await RuheDatei.verschluessle(Stream.value(daten), teil, wurzel);
        await teil.rename('anhaenge/x.jpg');
        expect(File('anhaenge/x.jpg.teil').existsSync(), isFalse);
        expect(sp.zeilen.keys, ['anhaenge/x.jpg']);
        // Im Speicher steht nur Rauschen mit dem Kopf der Ablage.
        final roh = await File('anhaenge/x.jpg').readAsBytes();
        expect(String.fromCharCodes(roh.take(10)), 'BITDM-RUHE');

        final neu = await BrowserDateisystem.oeffne(sp);
        await IOOverrides.runWithIOOverrides(() async {
          final f = File('anhaenge/x.jpg');
          expect(await RuheDatei.istVerschluesselt(f), isTrue);
          expect(await RuheDatei.entschluessleInSpeicher(f, wurzel), daten);
          final klar = File('anhaenge/.klar/k.jpg');
          await RuheDatei.entschluessleDatei(f, klar, wurzel);
          expect(await klar.readAsBytes(), daten);
          await expectLater(RuheDatei.entschluessleInSpeicher(f, zufall(32, 9)),
              throwsA(isA<RuheDateiKaputt>()));
        }, neu);
        expect(sp.zeilen.keys, ['anhaenge/x.jpg']);
      }));

  test('ohne Warten geloescht heisst sofort weg, und danach auch im Speicher',
      () => hier(() async {
        for (final n in ['a', 'b', '.klar/c']) {
          await File('anhaenge/$n').writeAsBytes(zufall(10));
        }
        await File('zwischen/d').writeAsBytes([1]);
        final ordner = Directory('./anhaenge');
        expect(ordner.existsSync(), isTrue);
        expect(ordner.listSync().whereType<File>().map((f) => f.path),
            unorderedEquals(['anhaenge/a', 'anhaenge/b']));
        expect(Directory('anhaenge/.klar').listSync(), hasLength(1));

        ordner.deleteSync(recursive: true);
        expect(ordner.existsSync(), isFalse);
        expect(File('anhaenge/a').existsSync(), isFalse);
        await d.festschreiben();
        expect(sp.zeilen, isEmpty);
        expect(sp.stuecke, isEmpty);
        expect(File('zwischen/d').existsSync(), isTrue);
      }));

  test('ein Tab, der mitten im Schreiben zugeht, laesst nichts liegen', () async {
    await hier(() async {
      await File('anhaenge/fertig').writeAsBytes(zufall(20));
      final g = await File('anhaenge/halb').open(mode: FileMode.write);
      await g.writeFrom(zufall(2 * mb));
      await d.festschreiben();
    });
    expect(sp.stuecke.keys.map((k) => k.$1).toSet(), hasLength(2));
    final neu = await BrowserDateisystem.oeffne(sp);
    await neu.festschreiben();
    expect(neu.createFile('anhaenge/halb').existsSync(), isFalse);
    expect(sp.stuecke.keys.map((k) => k.$1).toSet(), {sp.zeilen['anhaenge/fertig']!.id});
  });

  test('KEIN PLATZ MEHR kommt beim Schreiben an, und danach geht es weiter',
      () => hier(() async {
        sp.voll = true;
        await expectLater(File('anhaenge/x').writeAsBytes(zufall(2 * mb)),
            throwsA(isA<FileSystemException>()));
        sp.voll = false;
        await File('anhaenge/y').writeAsBytes([1, 2, 3]);
        expect(await File('anhaenge/y').readAsBytes(), [1, 2, 3]);
      }));

  test('eine gewaehlte Datei wird nur stueckweise gelesen und nie veraendert',
      () => hier(() async {
        final q = Quelle(zufall(3 * mb + 1));
        final pfad = d.stelleHin('Urlaub/Strand.jpg', q);
        final f = File(pfad);
        expect(f.uri.pathSegments.last, 'Urlaub_Strand.jpg');
        expect(await f.length(), q.b.length);
        expect(q.gelesen, isEmpty);
        final alles = BytesBuilder();
        await for (final s in f.openRead()) {
          expect(s.length, lessThanOrEqualTo(mb));
          alles.add(s);
        }
        expect(alles.takeBytes(), q.b);
        d.vergiss(pfad);
        expect(f.existsSync(), isFalse);
      }));

  test('ohne IndexedDB geht es im Arbeitsspeicher', () async {
    final ohne = await BrowserDateisystem.oeffne(null);
    await IOOverrides.runWithIOOverrides(() async {
      final teil = File('anhaenge/x.teil');
      await teil.writeAsBytes(zufall(mb + 1));
      await teil.rename('anhaenge/x');
      expect(await File('anhaenge/x').length(), mb + 1);
      await File('anhaenge/x').delete();
      expect(File('anhaenge/x').existsSync(), isFalse);
    }, ohne);
  });

  group('LOESCHEN, DAS SCHEITERT', () {
    test('kommt an, und beim naechsten Start geht es weg', () => hier(() async {
          for (final n in ['a', 'b', 'c']) {
            await File('anhaenge/$n').writeAsBytes(zufall(10));
          }
          sp.streikt = true;
          await expectLater(
              File('anhaenge/a').delete(), throwsA(isA<FileSystemException>()));
          expect(File('anhaenge/a').existsSync(), isFalse, reason: 'hier sofort weg');
          File('anhaenge/b').deleteSync();
          await d.festschreiben();
          expect(sp.zeilen, hasLength(3), reason: 'dort noch nicht');

          sp.streikt = false;
          final neu = await BrowserDateisystem.oeffne(sp);
          await IOOverrides.runWithIOOverrides(() async {
            await File('anhaenge/frisch').writeAsBytes([1]);
            // Nur an c haengt noch eine Nachricht. Was seit dem Start dazukam,
            // steht noch nirgends und bleibt trotzdem.
            neu.raeumeVerwaiste(['./anhaenge/c']);
            await neu.festschreiben();
            expect(sp.zeilen.keys, unorderedEquals(['anhaenge/c', 'anhaenge/frisch']));
            neu.raeumeVerwaiste(const []);
            await neu.festschreiben();
            expect(sp.zeilen, hasLength(2), reason: 'nur einmal je Start');
          }, neu);
        }));

    test('danach geht das naechste wieder', () => hier(() async {
          await File('anhaenge/a').writeAsBytes([1]);
          sp.streikt = true;
          await expectLater(File('anhaenge/a').delete(), throwsA(anything));
          sp.streikt = false;
          await File('anhaenge/b').writeAsBytes([2]);
          await File('anhaenge/b').delete();
          expect(sp.zeilen.keys, ['anhaenge/a']);
        }));
  });

  group('ALLES LOESCHEN', () {
    test('auch, was das Verzeichnis nicht kennt', () => hier(() async {
          await File('anhaenge/a').writeAsBytes(zufall(10));
          sp.stuecke[(7, 0)] = Uint8List(3);
          await File('zwischen/k').writeAsBytes([1]);
          await d.vernichte();
          expect(sp.zeilen, isEmpty);
          expect(sp.stuecke, isEmpty);
          expect(File('zwischen/k').existsSync(), isFalse);
          await File('anhaenge/neu').writeAsBytes([1, 2]);
          expect(sp.zeilen.keys, ['anhaenge/neu'], reason: 'danach geht es weiter');
        }));

    test('WER ANTWORTET NICHT: nach der Frist geht es weiter, und es steht da',
        () => hier(() async {
              await File('anhaenge/a').writeAsBytes(zufall(10));
              sp.haengt = true;
              await expectLater(
                  d.vernichte(frist: const Duration(milliseconds: 30)),
                  throwsA(isA<BrowserDateienNochDa>()));
              expect(File('anhaenge/a').existsSync(), isFalse);
              sp
                ..haengt = false
                ..streikt = true;
              await expectLater(d.vernichte(), throwsA(isA<BrowserDateienNochDa>()));
            }));

    test('was gerade noch schreibt, legt danach nichts mehr ab', () => hier(() async {
          final g = await File('anhaenge/halb').open(mode: FileMode.write);
          await g.writeFrom(zufall(10));
          await d.vernichte();
          await expectLater(g.writeFrom([1]), throwsA(isA<FileSystemException>()));
          await expectLater(g.close(), completes);
          await d.festschreiben();
          expect(sp.stuecke, isEmpty);
          expect(sp.zeilen, isEmpty);
        }));

    test('auch wenn der Speicher beim Start nicht aufging', () async {
      var weg = 0;
      final ohne = await BrowserDateisystem.oeffne(null, vernichte: () async => weg++);
      expect(ohne.klemmt, isTrue);
      expect(d.klemmt, isFalse);
      await ohne.vernichte();
      expect(weg, 1);
    });
  });

  test('was es nicht gibt, wirft wie auf dem Geraet', () => hier(() async {
        expect(() => File('anhaenge/weg').lengthSync(), throwsA(isA<FileSystemException>()));
        await expectLater(File('anhaenge/weg').open(), throwsA(isA<FileSystemException>()));
        expect(await RuheDatei.istVerschluesselt(File('anhaenge/weg')), isFalse);
        expect(() => Directory('nirgends').listSync(), throwsA(isA<FileSystemException>()));
      }));
}
