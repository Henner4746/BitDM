// teilen_test.dart — was aus anderen Apps geteilt wird: was der Kanal
// hergeben darf, und dass vor dem Knopfdruck nichts hinausgeht.
//
// Die Kotlin-Seite (TeilenKanal.kt, TeilenEmpfang.kt) laeuft hier nicht. Was
// sie liefert, wird deshalb auf der Dart-Seite noch einmal geprueft — und
// genau das steht hier fest: ein Eintrag mit fremdem Pfad, zu langer Text
// oder zu viele Bilder kommen nicht durch.

import 'dart:io';

import 'package:bitdm/core/teilen.dart';
import 'package:flutter_test/flutter_test.dart';

/// Eine Quelle ohne Android: gibt [naechstes] einmal heraus.
class QuelleAttrappe extends TeilenQuelle {
  Geteiltes? naechstes;
  void Function()? horcher;
  int geholt = 0;

  @override
  Future<Geteiltes?> hole() async {
    geholt++;
    final g = naechstes;
    naechstes = null;
    return g;
  }

  @override
  void horche(void Function()? beiNeuem) => horcher = beiNeuem;
}

void main() {
  late Directory ordner;
  var zaehler = 0;

  setUp(() => ordner = Directory.systemTemp.createTempSync('bitdm-teilen'));
  tearDown(() {
    try {
      ordner.deleteSync(recursive: true);
    } catch (_) {}
  });

  /// Eine Kopie, wie TeilenKanal.kt sie anlegt.
  GeteiltesBild kopie([String name = 'foto.jpg']) {
    final f = File('${ordner.path}/geteilt-${zaehler++}.bin')
      ..writeAsBytesSync(List.filled(32, 7));
    return GeteiltesBild(pfad: f.path, name: name, groesse: 32);
  }

  group('Was der Kanal liefert', () {
    test('Text und Bilder kommen an', () {
      final g = Geteiltes.ausKanal({
        'text': 'https://example.org/artikel',
        'gekuerzt': false,
        'bilder': [
          {'pfad': '/data/cache/geteilt-0.bin', 'name': 'IMG_1.jpg', 'groesse': 1234},
        ],
        'uebersprungen': 0,
      })!;
      expect(g.text, 'https://example.org/artikel');
      expect(g.bilder.single.pfad, '/data/cache/geteilt-0.bin');
      expect(g.bilder.single.name, 'IMG_1.jpg');
      expect(g.bilder.single.groesse, 1234);
      expect(g.leer, isFalse);
    });

    test('NUR KOPIEN DES KANALS: ein fremder Pfad wird nicht uebernommen', () {
      // Sonst koennte ein Fehler im Kanal dazu fuehren, dass BitDM eine
      // beliebige Datei als "geteiltes Bild" anbietet — und spaeter loescht.
      final g = Geteiltes.ausKanal({
        'bilder': [
          {'pfad': '/data/data/com.bitdm.bitdm/files/bitdm.db', 'name': 'x.jpg'},
          {'pfad': '/data/cache/geteilt-3.bin', 'name': 'ok.jpg'},
          {'pfad': '', 'name': 'leer.jpg'},
          'kein Eintrag',
        ],
      })!;
      expect(g.bilder.map((b) => b.pfad), ['/data/cache/geteilt-3.bin']);
      expect(g.uebersprungen, 3);
    });

    test('hoechstens zehn Bilder, der Rest wird gezaehlt', () {
      final g = Geteiltes.ausKanal({
        'bilder': [
          for (var i = 0; i < 13; i++) {'pfad': '/c/geteilt-$i.bin', 'name': '$i.jpg'},
        ],
        'uebersprungen': 1,
      })!;
      expect(g.bilder, hasLength(Geteiltes.hoechstBilder));
      expect(g.uebersprungen, 4);
    });

    test('zu langer Text wird gekuerzt und das wird gesagt', () {
      final g = Geteiltes.ausKanal({'text': 'a' * (Geteiltes.hoechstZeichen + 50)})!;
      expect(g.text!.length, Geteiltes.hoechstZeichen);
      expect(g.gekuerzt, isTrue);
    });

    test('leerer Text zaehlt nicht; nichts heisst null', () {
      expect(Geteiltes.ausKanal({'text': '   \n'}), isNull);
      expect(Geteiltes.ausKanal(null), isNull);
      expect(Geteiltes.ausKanal('Unsinn'), isNull);
      expect(Geteiltes.ausKanal({'bilder': <Object>[]}), isNull);
    });

    test('nur Abgelehntes: kein Inhalt, aber eine Auskunft', () {
      final g = Geteiltes.ausKanal({'uebersprungen': 2})!;
      expect(g.leer, isTrue);
      expect(g.uebersprungen, 2);
    });

    test('der Name kommt von der fremden App und wird gesaeubert', () {
      expect(GeteiltesBild.saubererName('../../geheim/IMG_1.jpg'), 'IMG_1.jpg');
      expect(GeteiltesBild.saubererName(r'C:\a\b.png'), 'b.png');
      expect(GeteiltesBild.saubererName('a\u0000b\u001b.jpg'), 'ab.jpg');
      expect(GeteiltesBild.saubererName(null), 'bild');
      expect(GeteiltesBild.saubererName(''), 'bild');
      expect(GeteiltesBild.saubererName('x' * 300).length, 120);
    });
  });

  group('Der Ablauf', () {
    late QuelleAttrappe quelle;
    late TeilenAblauf ablauf;

    setUp(() {
      quelle = QuelleAttrappe();
      ablauf = TeilenAblauf(quelle);
    });

    tearDown(() {
      try {
        ablauf.dispose();
      } catch (_) {
        // schon im Test entsorgt
      }
    });

    test('der Kanal meldet "neu", und das Geteilte wartet auf die Wahl', () async {
      quelle.naechstes = Geteiltes(text: 'Hallo', bilder: [kopie()]);
      quelle.horcher!();
      await Future<void>.delayed(Duration.zero);
      expect(ablauf.wartend?.text, 'Hallo');
      expect(ablauf.wartend?.bilder, hasLength(1));
    });

    test('ein zweites Teilen ersetzt das erste, dessen Kopie geht weg', () async {
      final alt = kopie();
      quelle.naechstes = Geteiltes(bilder: [alt]);
      await ablauf.pruefe();
      final neu = kopie();
      quelle.naechstes = Geteiltes(bilder: [neu]);
      await ablauf.pruefe();
      expect(ablauf.wartend!.bilder.single.pfad, neu.pfad);
      expect(alt.datei.existsSync(), isFalse, reason: 'die alte Kopie blieb liegen');
      expect(neu.datei.existsSync(), isTrue);
    });

    test('DIE WAHL DES CHATS SENDET NICHTS: Text zurueck, Bilder bereit', () async {
      final b = kopie();
      quelle.naechstes = Geteiltes(text: 'Schau mal', bilder: [b]);
      await ablauf.pruefe();

      expect(ablauf.ordneZu('chat-a'), 'Schau mal');
      expect(ablauf.wartend, isNull);
      expect(ablauf.vorbereitetFuer('chat-a').single.pfad, b.pfad);
      expect(ablauf.vorbereitetFuer('chat-b'), isEmpty);
      expect(b.datei.existsSync(), isTrue);
    });

    test('Abbrechen verwirft, auch die Kopien', () async {
      final b = kopie();
      quelle.naechstes = Geteiltes(bilder: [b]);
      await ablauf.pruefe();
      await ablauf.verwirfWartendes();
      expect(ablauf.wartend, isNull);
      expect(b.datei.existsSync(), isFalse);
    });

    test('Senden: eines nach dem anderen, danach sind die Kopien weg', () async {
      final a = kopie('a.jpg'), b = kopie('b.jpg');
      quelle.naechstes = Geteiltes(bilder: [a, b]);
      await ablauf.pruefe();
      ablauf.ordneZu('chat-a');

      final gesendet = <String>[];
      final n = await ablauf.sendeVorbereitete('chat-a', (bild) async {
        expect(ablauf.sendet, isTrue);
        gesendet.add(bild.name);
        return true;
      });
      expect(n, 2);
      expect(gesendet, ['a.jpg', 'b.jpg']);
      expect(ablauf.vorbereitetFuer('chat-a'), isEmpty);
      expect(ablauf.sendet, isFalse);
      expect(a.datei.existsSync() || b.datei.existsSync(), isFalse);
    });

    test('scheitert eines, bleiben es und der Rest fuer einen neuen Versuch', () async {
      final a = kopie('a.jpg'), b = kopie('b.jpg'), c = kopie('c.jpg');
      quelle.naechstes = Geteiltes(bilder: [a, b, c]);
      await ablauf.pruefe();
      ablauf.ordneZu('chat-a');

      final n = await ablauf.sendeVorbereitete('chat-a', (bild) async => bild.name == 'a.jpg');
      expect(n, 1);
      expect(ablauf.vorbereitetFuer('chat-a').map((x) => x.name), ['b.jpg', 'c.jpg']);
      expect(a.datei.existsSync(), isFalse);
      expect(b.datei.existsSync() && c.datei.existsSync(), isTrue);
    });

    test('an einen anderen Chat als den gewaehlten geht nichts', () async {
      quelle.naechstes = Geteiltes(bilder: [kopie()]);
      await ablauf.pruefe();
      ablauf.ordneZu('chat-a');
      var gerufen = false;
      expect(await ablauf.sendeVorbereitete('chat-b', (_) async => gerufen = true), 0);
      expect(gerufen, isFalse);
    });

    test('waehrend gesendet wird, bleibt neu Geteiltes liegen', () async {
      final a = kopie('a.jpg');
      quelle.naechstes = Geteiltes(bilder: [a]);
      await ablauf.pruefe();
      ablauf.ordneZu('chat-a');
      await ablauf.sendeVorbereitete('chat-a', (_) async {
        quelle.naechstes = Geteiltes(text: 'spaeter');
        await ablauf.pruefe();
        // Die neue Wahl wuerde sonst die Kopie wegraeumen, die gerade geht.
        expect(ablauf.ordneZu('chat-b'), isNull);
        expect(a.datei.existsSync(), isTrue);
        return true;
      });
      expect(ablauf.wartend?.text, 'spaeter');
    });

    test('GEHT DAS FENSTER MITTEN IM SENDEN, bleibt diese Datei bis zum Ende',
        () async {
      // Dart lebt weiter und schickt noch (buehne.dart); bei einem Video
      // dauert das Minuten.
      for (final klappt in [true, false]) {
        final q = QuelleAttrappe();
        final weg = TeilenAblauf(q);
        final a = kopie('a.mp4'), b = kopie('b.mp4');
        q.naechstes = Geteiltes(bilder: [a, b]);
        await weg.pruefe();
        weg.ordneZu('chat-a');
        final gesendet = <String>[];
        await weg.sendeVorbereitete('chat-a', (bild) async {
          gesendet.add(bild.name);
          weg.dispose();
          await Future<void>.delayed(const Duration(milliseconds: 20));
          expect(a.datei.existsSync(), isTrue,
              reason: 'unter dem laufenden Versand geloescht');
          expect(b.datei.existsSync(), isFalse, reason: 'die geht nicht mehr hinaus');
          return klappt;
        });
        expect(gesendet, ['a.mp4']);
        expect(a.datei.existsSync(), isFalse, reason: 'danach bleibt nichts liegen');
      }
    });

    test('das Kreuz verwirft die bereitliegenden Bilder', () async {
      final b = kopie();
      quelle.naechstes = Geteiltes(bilder: [b]);
      await ablauf.pruefe();
      ablauf.ordneZu('chat-a');
      await ablauf.verwirfVorbereitete();
      expect(ablauf.vorbereitetFuer('chat-a'), isEmpty);
      expect(b.datei.existsSync(), isFalse);
    });

    test('nach dem Abbau: alles weg, und der Kanal ist abgemeldet', () async {
      final a = kopie(), b = kopie();
      quelle.naechstes = Geteiltes(bilder: [a]);
      await ablauf.pruefe();
      ablauf.ordneZu('chat-a');
      quelle.naechstes = Geteiltes(bilder: [b]);
      await ablauf.pruefe();

      ablauf.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(quelle.horcher, isNull);
      expect(a.datei.existsSync() || b.datei.existsSync(), isFalse);
    });
  });
}
