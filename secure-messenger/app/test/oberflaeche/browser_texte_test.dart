// browser_texte_test.dart — Texte, die im Browser etwas anderes sagen muessen
// als in der App (Nachttest vom 22.12.2026: "Ohne Schutz weiter?" versprach im
// Browser den Schluesselbund, dabei ist nach dem Neuladen alles weg).

import 'dart:io';

import 'package:bitdm/data.dart';
import 'package:bitdm/texte/alle.dart';
import 'package:bitdm/texte/n_webtabs.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('jede Browser-Fassung ersetzt einen Text, den es gibt, in beiden Sprachen', () {
    expect(browserFassung['de']!.keys.toSet(), browserFassung['en']!.keys.toSet());
    for (final sprache in ['de', 'en']) {
      for (final MapEntry(key: k, value: v) in browserFassung[sprache]!.entries) {
        final app = strings[sprache]![k] ??
            zusatzTexte.map((t) => t[sprache]?[k]).nonNulls.firstOrNull;
        expect(app, isNotNull, reason: '$sprache/$k gibt es nicht mehr');
        expect(v, isNot(app), reason: '$sprache/$k');
        expect(textFuer(sprache, k, browser: true), v);
        expect(textFuer(sprache, k, telefon: true, browser: false), app);
        // Wie jeder Text, der auch am PC steht.
        expect(v, isNot(matches(RegExp(r'Telefon|\bphone'))), reason: '$sprache/$k');
        expect(v, isNot(matches(RegExp(r'\b(fuer|ueber|koenn|loesch|schliess)'))),
            reason: '$sprache/$k: echte Umlaute');
      }
    }
  });

  // Seit dem Paket "meldungen" (22.12.2026) kann der Browser melden; die Hilfe
  // sagte weiter "Benachrichtigungen gibt es dort nicht".
  test('die Hilfe sagt, was der Browser bei neuen Nachrichten zeigt', () {
    final de = textFuer('de', 'hilfe.hintergrund.antwort', browser: true);
    expect(de, isNot(contains('gibt es dort nicht')));
    expect(de, contains('roter Punkt am Symbol'));
    expect(de, contains('Erlaubst du Hinweise'));
    final en = textFuer('en', 'hilfe.hintergrund.antwort', browser: true);
    expect(en, isNot(contains('no notifications')));
    expect(en, contains('red dot'));
  });

  // kIsWeb ist hier immer false, darum am Quelltext: vor dem Schalter darf
  // keine Browser-Weiche mehr stehen, denn auch der Browser meldet jetzt.
  test('die Ruhezeit steht auch im Browser in den Einstellungen', () {
    final q =
        File('lib/oberflaeche/home/einstellungen.dart').readAsStringSync();
    final stelle = q.indexOf("t('quietHours')");
    expect(stelle, greaterThan(200));
    expect(q.substring(stelle - 200, stelle), isNot(contains('kIsWeb')));
  });

  // Dateien gehen seit Dezember 2026 auch im Browser, Sprachnachrichten nicht.
  test('KEIN TEXT IM BROWSER SAGT NOCH, DATEIEN GINGEN NICHT', () {
    final nein = RegExp(
        r'(Dateien|Anhänge)[^.]*(nur in der App|nicht darin|gibt es nicht)|'
        r'(files|attachments)[^.]*(app-only|not included|do not work)',
        caseSensitive: false);
    for (final sprache in ['de', 'en']) {
      for (final k in {'attachWeb', 'sicherung.untertitel',
          ...browserFassung[sprache]!.keys}) {
        expect(textFuer(sprache, k, browser: true), isNot(matches(nein)),
            reason: '$sprache/$k');
      }
    }
    expect(textFuer('de', 'hilfe.hintergrund.antwort', browser: true), contains('Sprachnachrichten'));
    expect(textFuer('de', 'hilfe.sicherung.antwort', browser: true), contains('Mit Dateien'));
  });

  test('ohne App-Passwort: im Browser kein Schluesselbund, kein "ohne Rueckfrage"', () {
    for (final k in ['secureSkipBody', 'minOne', 'n_einstieg.s2Passwort']) {
      final de = textFuer('de', k, browser: true);
      expect(de, isNot(contains('Schlüsselbund')), reason: k);
      expect(de, isNot(contains('ohne Rückfrage')), reason: k);
      expect(de, contains('neu lädst'), reason: k);
      final en = textFuer('en', k, browser: true);
      expect(en, isNot(contains('keychain')), reason: k);
      expect(en, isNot(contains('without asking')), reason: k);
      expect(en, contains('reload'), reason: k);
    }
  });

  test('die zwoelf Woerter: die eine Webseite, auf der man sie braucht, steht dabei', () {
    expect(textFuer('de', 'hilfe.woerter.antwort'), contains('bitdm.net/app'));
    expect(textFuer('en', 'hilfe.woerter.antwort'), contains('bitdm.net/app'));
  });

  test('die Hilfe schickt im Browser niemanden nach "Empfang" oder zu Obtainium', () {
    for (final k in ['hilfe.hintergrund.antwort', 'hilfe.updates.antwort']) {
      final de = textFuer('de', k, browser: true);
      expect(de, isNot(contains('› Empfang')), reason: k);
      expect(de, isNot(contains('Obtainium')), reason: k);
      expect(de, contains('Im Browser'), reason: k);
    }
  });
}
