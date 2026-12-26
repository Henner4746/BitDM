// web_einstieg_test.dart — Einstieg ueber Webseite und Web-App.
//   * wann der Hinweis "Zum Home-Bildschirm hinzufuegen" erscheint,
//   * dass er sich schliessen laesst und das gemerkt wird,
//   * dass die Texte in beiden Sprachen da sind,
//   * dass manifest.json, Ladebildschirm und Webseite zu BitDM passen.

import 'dart:convert';
import 'dart:io';

import 'package:bitdm/core/browser/home_hinweis.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/oberflaeche/home/ios_hinweis.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _iphoneSafari =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 17_4 like Mac OS X) AppleWebKit/605.1.15 '
    '(KHTML, like Gecko) Version/17.4 Mobile/15E148 Safari/604.1';
const _iphoneChrome =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 17_4 like Mac OS X) AppleWebKit/605.1.15 '
    '(KHTML, like Gecko) CriOS/124.0 Mobile/15E148 Safari/604.1';
const _androidChrome =
    'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/124.0 Mobile Safari/537.36';
const _macSafari =
    'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 '
    '(KHTML, like Gecko) Version/17.4 Safari/605.1.15';
const _macChrome =
    'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36';

bool _noetig(String ua,
        {int punkte = 5, bool app = false, bool zu = false}) =>
    homeHinweisNoetig(
        userAgent: ua, beruehrpunkte: punkte, alsApp: app, geschlossen: zu);

/// Der Ordner mit website/, oder null — auf dem Pruefrechner liegt nur app/
/// und server/, dann wird der Webseiten-Test uebersprungen.
String? _wurzel() {
  var d = Directory.current.absolute;
  while (!File('${d.path}/website/index.html').existsSync()) {
    final oben = d.parent;
    if (oben.path == d.path) return null;
    d = oben;
  }
  return d.path;
}

void main() {
  group('Wann der Home-Bildschirm-Hinweis erscheint', () {
    test('Safari auf dem iPhone: ja', () => expect(_noetig(_iphoneSafari), isTrue));
    test('iPad im Desktop-Modus (meldet sich als Mac, hat Beruehrung): ja', () {
      expect(_noetig(_macSafari, punkte: 5), isTrue);
    });
    // Safari raeumt auch am Mac nach 7 Tagen auf; dort heisst es "Zum Dock".
    test('Safari am Mac: ja, mit eigenem Text; Chrome am Mac: nein', () {
      expect(_noetig(_macSafari, punkte: 0), isTrue);
      expect(safariAmMac(userAgent: _macSafari, beruehrpunkte: 0), isTrue);
      expect(safariAmMac(userAgent: _macSafari, beruehrpunkte: 5), isFalse,
          reason: 'das ist ein iPad');
      expect(safariAmMac(userAgent: _iphoneSafari, beruehrpunkte: 5), isFalse);
      expect(_noetig(_macChrome, punkte: 0), isFalse);
    });
    test('Chrome auf dem iPhone: nein', () => expect(_noetig(_iphoneChrome), isFalse));
    test('Android: nein', () => expect(_noetig(_androidChrome), isFalse));
    test('schon als App geoeffnet: nein',
        () => expect(_noetig(_iphoneSafari, app: true), isFalse));
    test('schon geschlossen: nein',
        () => expect(_noetig(_iphoneSafari, zu: true), isFalse));
  });

  group('Der Hinweis als Widget', () {
    Widget bau(bool Function() noetig, VoidCallback merken) => MaterialApp(
          home: Scaffold(
            body: IosHinweis(
              text: 'Hinweistext',
              schliessenText: 'Schließen',
              fuellung: Colors.black,
              rand: Colors.white,
              schrift: Colors.white,
              noetig: noetig,
              merken: merken,
            ),
          ),
        );

    testWidgets('nicht noetig: nichts zu sehen', (t) async {
      await t.pumpWidget(bau(() => false, () {}));
      expect(find.byKey(const ValueKey('ios-home-hinweis')), findsNothing);
    });

    testWidgets('Schliessen blendet aus und merkt es genau einmal', (t) async {
      var gemerkt = 0;
      await t.pumpWidget(bau(() => true, () => gemerkt++));
      expect(find.text('Hinweistext'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('ios-home-hinweis-zu')));
      await t.pump();
      expect(find.text('Hinweistext'), findsNothing);
      expect(gemerkt, 1);
    });
  });

  group('Texte', () {
    test('beide Sprachen haben beide Schluessel', () {
      for (final l in ['de', 'en']) {
        for (final k in ['web_einstieg.homeHinweis', 'web_einstieg.homeHinweisZu']) {
          final s = textFuer(l, k);
          expect(s, isNotEmpty, reason: '$l/$k');
          expect(s, isNot(k), reason: '$l/$k fehlt');
        }
      }
      expect(textFuer('de', 'web_einstieg.homeHinweis'), contains('Home-Bildschirm'));
      // Der Grund gehoert dazu: Safari loescht nach 7 Tagen ohne Besuch.
      for (final k in ['web_einstieg.homeHinweis', 'n_webtabs.macHinweis']) {
        expect(textFuer('de', k), contains('7 Tage'));
        expect(textFuer('en', k), contains('7 days'));
      }
    });
  });

  group('Web-App und Webseite', () {
    test('manifest.json: Name BitDM, eigene Beschreibung, BitDM-Farben', () {
      final m = jsonDecode(File('web/manifest.json').readAsStringSync())
          as Map<String, dynamic>;
      expect(m['name'], 'BitDM');
      expect(m['short_name'], 'BitDM');
      expect(m['description'], isNot(contains('Flutter')));
      expect(m['background_color'], '#0b0c12');
      expect(m['theme_color'], '#0b0c12');
    });

    test('app/web/index.html: BitDM statt Flutter-Platzhalter, ohne fremde Quellen', () {
      final h = File('web/index.html').readAsStringSync();
      expect(h, isNot(contains('A new Flutter project')));
      expect(h, contains('<title>BitDM</title>'));
      expect(h, contains('id="lade"'));
      expect(h, isNot(RegExp(r'<script[^>]*src="https?:')));
      expect(h, isNot(RegExp(r'https?://(?!www\.w3\.org)[a-z]')),
          reason: 'kein CDN, keine fremde Adresse (ausser Kommentar-Links)');
    });

    // Riss die Leitung beim Laden, lief der Balken endlos (22.12.2026).
    test('Ladebildschirm: lade.js zuerst, kein Skript im Dokument, der Start meldet sich', () {
      final h = File('web/index.html').readAsStringSync();
      for (final id in ['lade', 'lade-text', 'lade-knopf']) {
        expect(h, contains('id="$id"'));
      }
      final skripte = RegExp(r'<script([^>]*)>([^<]*)</script>').allMatches(h).toList();
      expect(skripte.map((m) => RegExp(r'src="([^"]+)"').firstMatch(m.group(1)!)?.group(1)),
          ['lade.js', 'libsignal_ohne_eval.js', 'feld_fokus.js', 'zurueck.js', 'flutter_bootstrap.js']);
      expect(skripte.map((m) => m.group(2)!.trim()), everyElement(isEmpty),
          reason: 'die CSP von bitdm.net/app/ laesst kein Skript im Dokument zu');

      final lade = File('web/lade.js').readAsStringSync();
      expect(lade, contains("addEventListener('error'"));
      expect(lade, contains("addEventListener('online'"));
      expect(lade, contains('20000'));
      expect(lade, contains('Noch einmal'));
      expect(lade, contains('rund 5 MB'));
      expect(lade, isNot(contains('innerHTML')));

      final start = File('web/flutter_bootstrap.js').readAsStringSync();
      expect(start, contains('fontFallbackBaseUrl: "fontfallback/"'));
      for (final s in ['schritt("app")', 'schritt("motor")', 'schritt("bereit")', 'lade.fehler()']) {
        expect(start, contains(s));
      }
      // Fehlt lade.js, startet die App trotzdem.
      expect(start, contains('window.bitdmLade ||'));
    });

    // Ohne die Datei ging mit Vorlesehilfe je Chat oft nur EINE Nachricht
    // hinaus. Ob sie wirkt, zeigt nur ein echter Browser; hier steht fest,
    // dass sie sich an das Merkmal haelt, das Flutter seinen Feldern gibt.
    test('feld_fokus.js: nur Felder der Vorlesehilfe, der Klick bleibt heil', () {
      final s = File('web/feld_fokus.js').readAsStringSync();
      expect(s, contains("addEventListener('mousedown'"));
      expect(s, contains("getAttribute('data-semantics-role') !== 'text-field'"));
      expect(s, contains('ziel !== feld && ziel.contains(feld)'));
      expect(s, isNot(contains('stopPropagation')));
      // Welches von Flutters Feldern den Fokus bekommt, entscheidet der Ort. Mit
      // "das letzte" ging nach einem Foto alles in die Bildunterschrift (B-012);
      // den echten Ablauf prueft tools/web_zwei_browser.py.
      expect(s, contains('liegtIn(alle[i], feld)'));
      expect(s, isNot(contains('alle.length - 1')));
      // Und ein Feld, das den Fokus hat, aber nicht mehr an Flutter haengt, wird
      // wieder angehaengt (nach einem Tabwechsel ging sonst die erste Nachricht weg).
      expect(s, contains('if (haengtAnFlutter(feld))'));
    });

    // Der echte Knopf braucht ein echtes Firefox (tools/web_zurueck.py). Hier: wann welcher
    // Eintrag entsteht.
    test('zurueck.js: in Firefox kommt der zweite Eintrag erst mit dem ersten Tipp', () {
      List<dynamic> verlauf(String browser, {bool schonGetippt = false}) {
        final aus = Process.runSync(_node()!, ['-e', '''
          const liste = [], horcht = {};
          class Verlauf {
            pushState(s) { liste.push('neu ' + s); }
            replaceState(s) { liste.push('statt ' + s); }
          }
          const history = new Verlauf();
          const navigator = { userAgent: process.argv[1],
              userActivation: { hasBeenActive: process.argv[2] === 'true' } };
          const window = { addEventListener: (a, f) => { horcht[a] = f; },
              removeEventListener: (a) => { delete horcht[a]; } };
          ${File('web/zurueck.js').readAsStringSync()}
          history.replaceState('unten');
          history.pushState('oben');
          history.replaceState('oben, mit Namen');
          liste.push('|');
          if (horcht.keydown) horcht.keydown();   // eine Taste, die nicht zaehlt
          liste.push('|');
          navigator.userActivation.hasBeenActive = true;
          if (horcht.click) horcht.click();
          liste.push('|', Object.keys(horcht).length);
          history.replaceState('danach');
          process.stdout.write(JSON.stringify(liste));
        ''', browser, '$schonGetippt']);
        expect(aus.exitCode, 0, reason: '${aus.stderr}');
        return jsonDecode(aus.stdout as String) as List;
      }

      const firefox = 'Mozilla/5.0 (X11; Linux x86_64; rv:140.0) Gecko/20100101 Firefox/140.0';
      const sofort = ['statt unten', 'neu oben', 'statt oben, mit Namen', '|', '|', '|', 0,
          'statt danach'];
      expect(verlauf(firefox),
          ['statt unten', '|', '|', 'neu oben, mit Namen', '|', 0, 'statt danach']);
      expect(verlauf(firefox, schonGetippt: true), sofort);
      expect(verlauf('Mozilla/5.0 AppleWebKit/537.36 Chrome/140.0 Safari/537.36'), sofort);
    }, skip: _node() == null ? 'node fehlt auf diesem Rechner' : false);

    test('Symbol mit Punkt fuer neue Nachrichten liegt bei und ist gleich gross', () {
      (int, int) masse(String datei) {
        final b = File(datei).readAsBytesSync().buffer.asByteData();
        return (b.getUint32(16), b.getUint32(20));
      }

      expect(masse('web/favicon-neu.png'), masse('web/favicon.png'));
      expect(File('web/index.html').readAsStringSync(),
          contains(RegExp(r'<link rel="icon"[^>]*href="favicon\.png"')),
          reason: 'browserSymbol() sucht genau dieses Element');
    });

    test('Webseite: Browsersprache, gemerkte Wahl zuerst, Kasten, Hilfe, Linux, Etiketten', () {
      final h = File('${_wurzel()}/website/index.html').readAsStringSync();
      expect(h, contains(r"/^de/i.test((navigator.language || ''))"));
      // Die Erkennung kommt erst, wenn keine gemerkte Wahl da ist.
      expect(h.indexOf("l !== 'de' && l !== 'en'"),
          lessThan(h.indexOf('navigator.language')));
      // Die Erkennung wird nicht gespeichert.
      expect(h, contains("setLang(root.getAttribute('data-lang') === 'de' ? 'de' : 'en', false)"));
      expect(h, contains('id="schritte"'));
      expect(h, contains('So geht es'));
      expect(h, contains('12 Wörter aufschreiben.'));
      // So heisst der Schalter auf deutschem Android 17 (22.12.2026).
      expect(h, contains('„Dieser Quelle vertrauen“'));
      expect(h, contains('Weitere'));
      expect(h, contains('Trotzdem ausführen'));
      // Ob die Datei echt ist, zeigen nur die Pruefwerte; unsigniert ist nur
      // Windows, die APK ist signiert.
      expect(h, isNot(contains('nicht weil etwas nicht stimmt')));
      expect(h, isNot(contains('unsignierten App')));
      // DIE LINUX-DATEI IN DERSELBEN FASSUNG WIE DIE SEITE. Verglichen wird
      // die Seite mit sich selbst und nicht mit [appFassung]: die Downloads
      // ziehen erst NACH dem Release nach, dazwischen ist die App schon
      // weiter. Fest hineingeschrieben (2.1.0) machte der Test am 21.12.2026
      // genau das Nachziehen rot.
      final fassung = RegExp(r'"softwareVersion": "(\d+\.\d+\.\d+)"')
          .firstMatch(h)
          ?.group(1);
      expect(fassung, isNotNull, reason: 'softwareVersion fehlt');
      final linux = RegExp(r'bitdm-linux-x64-(\d+\.\d+\.\d+)\.tar\.gz')
          .allMatches(h)
          .map((m) => m.group(1))
          .toList();
      expect(linux, isNotEmpty, reason: 'die Linux-Datei steht nicht da');
      expect(linux, everyElement(fassung));
      // Benachrichtigungen unter Linux: dabei, aber ungeprueft, und ohne
      // Termin (website/README.md).
      expect(h, contains(RegExp(r'Benachrichtigungen\s+sind dabei, auf einem '
          r'echten Rechner aber noch nicht\s+geprüft')));
      expect(h, isNot(contains('kommen erst mit der nächsten Fassung')));
      for (final e in ['vollständig', 'gut als Zweitgerät', 'zum Ausprobieren']) {
        expect(h, contains(e));
      }
      // Pruefwerte bleiben aufklappbar: Android, Windows, Mac, Linux.
      expect('Prüfwerte</span><span class="en">Check values</span></summary>'
          .allMatches(h).length, 4);
    }, skip: _wurzel() == null ? 'website/ liegt hier nicht' : false);

    test('Webseite: Herunterladen ohne Sackgasse (k3-installation, 22.12.2026)', () {
      final h = File('${_wurzel()}/website/index.html')
          .readAsStringSync()
          .replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '')
          .replaceAll(RegExp(r'\s+'), ' ');
      String teil(String von, String bis) {
        final a = h.indexOf(von);
        expect(a, isNonNegative, reason: von);
        return h.substring(a, h.indexOf(bis, a));
      }

      // Die Warnung steht schon am Knopf im ersten Bildschirm, mit dem Weg zu
      // den Pruefwerten, in beiden Sprachen.
      final oben = teil('<div class="held-dl" data-fuer="android">', '</div>');
      for (final s in [
        '„Die Datei könnte schädlich sein“',
        '„Trotzdem herunterladen“',
        '“File might be harmful”',
        '“Download anyway”',
        'href="#pruefwerte"',
      ]) {
        expect(oben, contains(s));
      }
      expect(h, contains('<details class="pruef-auf" id="pruefwerte">'));

      // Jeder Knopf, der nach dem Tippen etwas zeigt, hat seinen Satz, und der
      // ist bis dahin versteckt.
      final saetze = RegExp('data-(?:laedt|fehlt)="([^"]+)"')
          .allMatches(h).map((m) => m[1]!).toList();
      expect(saetze, ['held-laedt', 'dl-laedt', 'fehlt-fdroid', 'fehlt-obtainium']);
      for (final id in saetze) {
        expect(h, contains('id="$id" role="status" hidden'), reason: id);
      }
      // F-Droid ist ein Knopf, Obtainium nur noch ein Verweis.
      expect(h, contains('class="btn" data-fehlt="fehlt-fdroid"'));
      expect(h, isNot(matches(RegExp('class="btn[^>]*obtainium:'))));

      // Linux: der Knopf laedt die Datei, der Pruefwert steht dabei.
      final version = RegExp(r'"softwareVersion": "([\d.]+)"').firstMatch(h)![1]!;
      final datei = 'https://github.com/Henner4746/BitDM/releases/download/'
          'v$version/bitdm-linux-x64-$version.tar.gz';
      expect('href="$datei"'.allMatches(h).length, 2);
      final linux = teil('<article class="dl" data-plattform="linux">', '</article>');
      expect(linux, matches(RegExp('<code>[0-9a-f]{64}</code> <code class="befehl">'
          'sha256sum bitdm-linux-x64-${RegExp.escape(version)}\\.tar\\.gz</code>')));
      // Dass die Datei von GitHub kommt, steht schon am Knopf im ersten
      // Bildschirm: wer ihn drueckt, spricht mit einem Dritten.
      final obenLinux = teil('<div class="held-dl" data-fuer="linux">', '</div>');
      expect(obenLinux, contains('direkt von GitHub'));
      expect(obenLinux, contains('straight from GitHub'));

      // Play Protect meldet sich nur auf manchen Handys; dann steht hier, was
      // zu tun ist, mit denselben Worten wie in der Einladung.
      final android = teil('<article class="dl" data-plattform="android">', '</article>');
      for (final s in ['Play Protect', '„Weitere Details“', '“More details”']) {
        expect(android, contains(s));
      }
      // Am PC hilft kein F-Droid-Knopf, sondern der QR-Code.
      final fehlt = teil('id="fehlt-fdroid"', '</p>');
      expect(fehlt, contains('scanne mit dem Handy den QR-Code'));
      expect(fehlt, contains('scan the QR code'));
    }, skip: _wurzel() == null ? 'website/ liegt hier nicht' : false);
  });
}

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
