// einladungsseite_test.dart — bitdm.net/add (website/add.html), das Ziel jedes
// Einladungslinks.
//
// Die Seite ist fuer die meisten das Erste, was sie von BitDM sehen, und sie
// haelt ein Versprechen: die ID steht hinter dem # und verlaesst das Geraet
// nicht. Geprueft wird die Datei selbst; ihre Lesefunktion laeuft unveraendert
// durch node, mit denselben Links wie in core/einladung_test.dart.

import 'dart:convert';
import 'dart:io';

import 'package:bitdm/core/einladung.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final web = _website();
  if (web == null) {
    // Auf manchem Pruefrechner liegt nur app/ und server/.
    test('Einladungsseite', () {}, skip: 'website/ liegt hier nicht');
    return;
  }
  final seite = File('$web/add.html').readAsStringSync();
  // Ohne Kommentare: dort darf ueber eval, Server und Sprungmarken geredet
  // werden.
  final html = seite.replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');
  final mitte = html.substring(html.indexOf('<main'), html.indexOf('</main>'));

  // Gueltig der Form nach; die Pruefsumme rechnet die Seite nicht nach.
  const id = 'abcdefghijklmnopqrstuvwxyz234567abcdefghijklmnopqrstuvwx';
  final gruppen = RegExp('.{4}').allMatches(id).map((m) => m[0]!).join('-');

  group('Die ID bleibt auf dem Geraet', () {
    test('kein fremdes Skript, kein Bild, keine Anfrage', () {
      expect(html, isNot(contains('<script src')));
      expect(html, isNot(contains('<img')));
      expect(html, isNot(contains('<iframe')));
      expect(html, isNot(contains('<form')));
      for (final weg in [
        'fetch(',
        'XMLHttpRequest',
        'sendBeacon',
        'WebSocket',
        'EventSource',
        'new Image',
        'eval(',
        'innerHTML',
        'document.write',
      ]) {
        expect(html, isNot(contains(weg)), reason: weg);
      }
      expect(RegExp(r'url\(').allMatches(html).length,
          RegExp(r"url\('/fonts/").allMatches(html).length,
          reason: 'das CSS laedt nur die eigenen Schriften');
    });

    test('jeder Knopf in die Web-App traegt sie hinter dem #', () {
      expect(seite, contains("'/app/#add=' + id"));
      expect(html, isNot(contains('app/?add=')));
    });

    test('keine Sprungmarke: sie wuerfe die Einladung aus der Adresse', () {
      expect(mitte, isNot(matches(RegExp('href="#'))));
    });

    test('noindex, kein Referrer und kein og:url', () {
      expect(html, contains('<meta name="robots" content="noindex">'));
      expect(html, contains('<meta name="referrer" content="no-referrer">'));
      // Manche Dienste oeffnen beim Antippen og:url statt des geteilten Links;
      // dann fehlt die ID.
      expect(html, isNot(contains('og:url')));
      expect(html, isNot(contains('canonical')));
    });
  });

  test('In einer Chat-App hat der Link ein Vorschaubild', () {
    for (final m in ['og:title', 'og:description', 'og:image', 'og:image:alt']) {
      expect(html, contains('property="$m"'), reason: m);
    }
    expect(html, contains('name="twitter:card" content="summary_large_image"'));
    // Das Bild muss es auch geben (es kommt mit den Bildern der Startseite).
    final bild = RegExp('property="og:image" content="https://bitdm.net/([^"]+)"')
        .firstMatch(html)![1]!;
    final bilder = Directory('$web/bilder')
        .listSync()
        .map((f) => 'bilder/${f.uri.pathSegments.last}')
        .where((n) => n.startsWith('bilder/vorschau'));
    if (bilder.isEmpty) {
      markTestSkipped('die Vorschaubilder liegen hier noch nicht');
    } else {
      expect(bilder, contains(bild));
    }
  });

  test('Jeder Weg ist da: Android, iPhone, Mac, PC', () {
    for (final weg in ['android', 'iphone', 'mac', 'pc']) {
      expect(html, contains('data-fuer="$weg"'), reason: weg);
      expect(html, contains('html[data-weg="$weg"] .weg[data-fuer="$weg"]'),
          reason: weg);
    }
  });

  test('Die Downloads sind dieselben wie auf der Startseite', () {
    // Steigt die Version, muss die Einladungsseite mit: sonst laedt gerade der
    // Eingeladene eine alte oder gar keine Datei.
    // Seit 27.12.2026 hat jedes System seine eigene Seite.
    final start = [
      for (final s in ['android', 'windows', 'linux'])
        File('$web/install-$s.html').readAsStringSync(),
    ].join();
    final apk = RegExp(r'bitdm-\d+\.\d+\.\d+\.apk');
    final exe = RegExp(r'bitdm-windows-setup-\d+\.\d+\.\d+\.exe');
    final tar = RegExp(r'bitdm-linux-x64-\d+\.\d+\.\d+\.tar\.gz');
    for (final muster in [apk, exe, tar]) {
      final hier = muster.allMatches(html).map((m) => m[0]).toSet();
      expect(hier, hasLength(1), reason: '$muster');
      expect(start, contains(hier.single!), reason: '$muster');
    }
    final version = RegExp(r'\d+\.\d+\.\d+').firstMatch(apk.firstMatch(html)![0]!)![0];
    // Linux direkt auf die Datei, in derselben Version, hier wie dort.
    final linux = 'https://github.com/Henner4746/BitDM/releases/download/'
        'v$version/bitdm-linux-x64-$version.tar.gz';
    expect(RegExp('href="(https://github.com/[^"]*/releases/[^"]*)"')
        .allMatches(html).map((m) => m[1]).toSet(), {linux});
    expect(start, contains('href="$linux"'));
    // Und es steht da, dass die Datei von einem Dritten kommt.
    expect(mitte, contains('Die Datei kommt direkt von GitHub.'));
    expect(mitte, contains('The file comes straight from GitHub.'));
    expect(mitte, contains('>Linux (tar.gz, GitHub)</a>'));
  });

  test('Jeder Text steht in beiden Sprachen da', () {
    final de = RegExp('<span class="de">').allMatches(mitte).length;
    final en = RegExp('<span class="en">').allMatches(mitte).length;
    expect(de, greaterThan(30));
    expect(en, de);
  });

  test('"Einladung öffnen" ohne BitDM: nach 1,5 s sagt die Seite es', () {
    expect(seite, contains('}, 1500);'));
    expect(mitte, contains('Hat sich nichts geöffnet?'));
    // 2.0.0 und 2.1.0 kennen bitdm:// noch nicht: dann ist BitDM da, und
    // trotzdem geht nichts auf.
    expect(mitte, contains('oder deine Version ist zu alt'));
    expect(mitte, contains('or your version is too old'));
    // Und nicht, wenn BitDM aufging: dann ist die Seite weg vom Fenster.
    for (final e in ['visibilitychange', 'pagehide', 'blur']) {
      expect(seite, contains("addEventListener('$e'"), reason: e);
    }
  });

  test('Der erste Knopf: am Android-Handy BitDM laden, sonst der Browser', () {
    String erster(String weg) {
      final ab = mitte.indexOf('<section class="weg" data-fuer="$weg">');
      final teil = mitte.substring(ab, mitte.indexOf('</section>', ab));
      return RegExp('<a class="btn[^>]*>').firstMatch(teil)![0]!;
    }

    expect(erster('android'), contains('id="apk"'));
    // Am PC stand er bis 22.12.2026 ganz unten, unter drei Schritten.
    for (final weg in ['iphone', 'mac', 'pc']) {
      expect(erster(weg), contains('browser-link'), reason: weg);
      expect(erster(weg), contains('btn-primary'), reason: weg);
    }
  });

  test('Android: die Warnung steht offen da, der Schalter heisst richtig', () {
    final offen = mitte.replaceAll(RegExp('<details.*?</details>', dotAll: true), '');
    for (final s in [
      '„Die Datei könnte schädlich sein“',
      '„Trotzdem herunterladen“',
      '“File might be harmful”',
      '“Download anyway”',
    ]) {
      expect(offen, contains(s));
    }
    expect(mitte, contains('„Dieser Quelle vertrauen“'));
    // "Installieren" kommt meist von selbst; wer dann zurueckgeht, bricht ab.
    expect(mitte, contains('Kommt „Installieren“ nicht von selbst, geh einen Schritt zurück'));
    // Nach dem Tippen sagt die Seite, wie es weitergeht.
    expect(mitte, contains('id="apk-laedt" role="status" hidden'));
    expect(seite, contains("el('apk-laedt').hidden = false;"));
  });

  group('Die Seite liest einen Link wie die App', () {
    final knoten = _node();
    // Gelesen wird nur, was zwischen den Marken steht.
    final quelle = RegExp(r'/\*id-aus-hash\*/(.*?)/\*/id-aus-hash\*/', dotAll: true)
        .firstMatch(seite)?[1];

    final gut = <String, String>{
      'nackt': id,
      'mit Strichen': gruppen,
      'gross': id.toUpperCase(),
      'Leerzeichen als %20': gruppen.replaceAll('-', '%20'),
      'Strich am Ende': '$id/',
      'Zusatz mit &': '$id&n=Ben',
      'Zusatz mit ?': '$id?n=Ben&c=1',
      'kaputtes Prozent im Zusatz': '$id&n=%zz',
      'Zusatz mit zweiter ID': '$id&add=${id.split('').reversed.join()}',
    };
    final schlecht = <String, String>{
      'leer': '',
      'nur Zusatz': '&n=Ben',
      'ID erst im Zusatz': 'n=Ben&add=$id',
      'zu kurz': id.substring(1),
      'zu lang': '${id}a',
      'Ziffer 1': '1${id.substring(1)}',
      'kyrillisches a': 'а${id.substring(1)}',
      'Schreibrichtung gedreht': '\u202e$id',
      'kaputtes Prozent in der ID': '%zz$id',
      'Markup': '<img src=x onerror=alert(1)>',
      'verschachtelter Link': 'https://bitdm.net/add#$id',
    };

    test('die Lesefunktion ist zu finden', () {
      expect(quelle, isNotNull);
      expect(quelle, contains('function idAusHash('));
    });

    test('gueltige und ungueltige Links', () {
      final alle = [...gut.values, ...schlecht.values];
      final aus = Process.runSync(knoten!, [
        '-e',
        '$quelle\nprocess.stdout.write(JSON.stringify('
            'JSON.parse(process.argv[1]).map(function(h){return idAusHash("#"+h);})));',
        jsonEncode(alle),
      ]);
      expect(aus.exitCode, 0, reason: '${aus.stderr}');
      final gelesen = (jsonDecode(aus.stdout as String) as List).cast<String>();
      final faelle = [...gut.keys, ...schlecht.keys];
      for (var i = 0; i < faelle.length; i++) {
        expect(gelesen[i], i < gut.length ? id : '', reason: faelle[i]);
      }
    }, skip: knoten == null ? 'node fehlt auf diesem Rechner' : false);

    test('und die App liest die gueltigen genauso', () {
      gut.forEach((name, hash) {
        expect(idAusEinladung('https://bitdm.net/add#$hash'), id, reason: name);
      });
    });
  });
}

/// Der Ordner website/, oder null.
String? _website() {
  var d = Directory.current.absolute;
  while (!File('${d.path}/website/index.html').existsSync()) {
    final oben = d.parent;
    if (oben.path == d.path) return null;
    d = oben;
  }
  return '${d.path}/website';
}

/// Der Aufruf fuer node, oder null.
String? _node() {
  for (final name in ['node', 'nodejs']) {
    try {
      if (Process.runSync(name, ['--version']).exitCode == 0) return name;
    } on ProcessException {
      // gibt es hier nicht
    }
  }
  return null;
}
