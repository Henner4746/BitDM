// webseite_skripte_test.dart — auf bitdm.net laeuft nur, was in der Seite selbst steht.
//
// Webseite und Web-App teilen sich eine Adresse und damit den Speicher und die Eintraege im
// Passwortmanager. Warum das so abgesichert ist: deploy/webseite_skripte.py. Hier wird
// unabhaengig davon nachgerechnet.
@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:cryptography/dart.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final seiten = [
    for (final f in Directory('../website').listSync(recursive: true).whereType<File>())
      if (f.path.endsWith('.html') && !f.path.replaceAll('\\', '/').contains('/website/app')) f,
  ];

  test('JEDE SEITE KENNT GENAU IHRE SKRIPTE', () {
    expect(seiten.length, greaterThan(10), reason: 'sonst sucht der Test am falschen Ort');
    for (final f in seiten) {
      final html = f.readAsStringSync().replaceAll('\r\n', '\n');
      final regel = RegExp('<meta http-equiv="Content-Security-Policy" content="([^"]*)">')
          .allMatches(html)
          .toList();
      expect(regel, hasLength(1), reason: '${f.path}: python deploy/webseite_skripte.py website');
      expect(regel.single.start, lessThan(html.indexOf(RegExp('<script|<style|<link'))),
          reason: '${f.path}: die Regel gilt erst fuer das, was nach ihr kommt');
      final text = regel.single.group(1)!;
      expect(text, allOf(isNot(contains('unsafe')), contains("object-src 'none'")));

      final soll = {
        for (final m in RegExp(r'<script(?: type="module")?>([\s\S]*?)</script>').allMatches(html))
          'sha256-${base64.encode(const DartSha256().hashSync(utf8.encode(m.group(1)!)).bytes)}',
      };
      final ist = RegExp("'(sha256-[^']+)'").allMatches(text).map((m) => m.group(1)).toSet();
      expect(ist, soll, reason: '${f.path}: python deploy/webseite_skripte.py website');
      // Die gaebe ein Fingerabdruck nicht frei.
      expect(html, isNot(matches(RegExp(r'<[a-z][^>]*\son[a-z]+\s*=\s*"'))), reason: f.path);
    }
  });
}
