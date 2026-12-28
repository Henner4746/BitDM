// glas_schrift_test.dart — laeuft das Thema "Glas" mit seinen freien Schriften so breit und
// so hoch wie das Apple-Thema, und gibt es jedes Zeichen?
//
// Die Breiten sind auf macOS 27.3.1 gemessen (NSAttributedString, SF Pro). Der Test vergleicht
// mit Zahlen, nicht mit Apples Schrift.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:bitdm/oberflaeche/glas_schrift.dart';
import 'package:bitdm/oberflaeche/glas_zeichen.dart';
import 'package:bitdm/oberflaeche/glas_zeichen_tafel.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Text und seine Breite am Mac je (Schriftgrad, Gewicht).
const _amMac = <(String, Map<(int, int), double>)>[
  ('This cannot be sent again. Please send it as a new message.', {(13, 400): 365.5, (13, 600): 379.1, (17, 400): 458.3, (26, 700): 719.9}),
  ('BitDM entsperren', {(13, 400): 106.3, (13, 600): 111.0, (17, 400): 133.8, (26, 700): 213.1}),
  ('The wallet could not be deleted. Restart the device and try again.', {(13, 400): 394.2, (13, 600): 410.2, (17, 400): 493.6, (26, 700): 777.3}),
  ('Deine Bitcoin-Adresse', {(13, 400): 134.7, (13, 600): 140.5, (17, 400): 169.2, (26, 700): 271.1}),
  ('The two entries differ.', {(13, 400): 132.6, (13, 600): 138.8, (17, 400): 165.8, (26, 700): 263.3}),
  ('Set a password now', {(13, 400): 120.9, (13, 600): 125.7, (17, 400): 152.2, (26, 700): 242.1}),
  ('This device cannot show this image. It still counts as not viewed.', {(13, 400): 390.3, (13, 600): 406.7, (17, 400): 488.5, (26, 700): 772.4}),
  ('Nicht gesendet. Bitte versuch es noch einmal.', {(13, 400): 277.3, (13, 600): 288.9, (17, 400): 347.7, (26, 700): 548.8}),
  ('The text was very long and has been shortened.', {(13, 400): 289.9, (13, 600): 301.3, (17, 400): 363.9, (26, 700): 574.2}),
  ('Telefon dieses Kontakts', {(13, 400): 143.7, (13, 600): 150.1, (17, 400): 180.3, (26, 700): 287.4}),
  ('Write your message first. Then you can choose here when it goes out.', {(13, 400): 422.1, (13, 600): 438.5, (17, 400): 529.4, (26, 700): 833.0}),
  ('too many requests', {(13, 400): 112.1, (13, 600): 117.1, (17, 400): 141.0, (26, 700): 224.8}),
  ('Selbstlöschende Nachrichten', {(13, 400): 177.6, (13, 600): 185.6, (17, 400): 223.3, (26, 700): 358.1}),
  ('noch bekam; sie kommt als gewöhnliche Nachricht im Einzelchat an.', {(13, 400): 411.8, (13, 600): 428.8, (17, 400): 516.9, (26, 700): 819.2}),
  ('Why are no messages arriving in the background?', {(13, 400): 301.4, (13, 600): 313.6, (17, 400): 378.5, (26, 700): 600.6}),
  ('zurück: auf dem Startbildschirm „Ich habe schon 12 Wörter“. Alte', {(13, 400): 393.4, (13, 600): 411.7, (17, 400): 493.2, (26, 700): 780.1}),
  ('• Keine Suche nach Telefonnummer oder Namen. Kontakte kommen nur über', {(13, 400): 463.5, (13, 600): 481.4, (17, 400): 583.2, (26, 700): 917.9}),
  ('say a device was stolen unlocked', {(13, 400): 200.8, (13, 600): 208.7, (17, 400): 252.0, (26, 700): 399.5}),
  ('Warum wartet meine Anfrage?', {(13, 400): 182.9, (13, 600): 191.2, (17, 400): 230.3, (26, 700): 367.8}),
  ('This file is empty (0 bytes). There is nothing to send.', {(13, 400): 318.8, (13, 600): 332.4, (17, 400): 398.7, (26, 700): 627.8}),
  ('under your old ID any more. This cannot be undone.', {(13, 400): 313.2, (13, 600): 325.1, (17, 400): 392.9, (26, 700): 615.2}),
  ('dieses Gerät', {(13, 400): 76.4, (13, 600): 79.5, (17, 400): 95.9, (26, 700): 152.5}),
  ('Home-Bildschirm kennt ihn nicht.', {(13, 400): 201.9, (13, 600): 211.2, (17, 400): 253.4, (26, 700): 403.7}),
  ('Zu wenig Geld in der Wallet für Betrag und Gebühr.', {(13, 400): 308.1, (13, 600): 319.5, (17, 400): 386.3, (26, 700): 607.1}),
];

Future<void> _lade(String familie, String datei) =>
    (FontLoader(familie)..addFont(Future.value(ByteData.sublistView(File(datei).readAsBytesSync()))))
        .load();

TextPainter _setze(String s, TextStyle stil) =>
    TextPainter(text: TextSpan(text: s, style: stil), textDirection: TextDirection.ltr)..layout();

void main() {
  setUpAll(() async {
    await _lade(glasText, 'assets/fonts/Inter-BitDM.ttf');
    await _lade(glasFest, 'assets/fonts/GeistMono-BitDM.ttf');
    await _lade('BitDM Glas Zeichen', 'assets/fonts/PhosphorIcons-BitDM.ttf');
  });

  test('TEXT LAEUFT SO BREIT WIE AM MAC', () {
    var soll = 0.0, ist = 0.0;
    final weit = <String>[];
    for (final (s, breiten) in _amMac) {
      for (final MapEntry(key: (g, w), value: mac) in breiten.entries) {
        final b = _setze(s, glasSchrift(g.toDouble(), gewicht: FontWeight(w), genau: true)).width;
        soll += mac;
        ist += b;
        if ((b / mac - 1).abs() > .03) weit.add('$s ($g/$w): $b statt $mac');
      }
    }
    expect(weit, isEmpty);
    expect(ist / soll, closeTo(1, .005));
  });

  test('eine Zeile ist so hoch wie in SF Pro, in beiden Schriften', () {
    for (final fest in [false, true]) {
      final z = _setze('Hg', glasSchrift(13, fest: fest, genau: true)).computeLineMetrics().single;
      expect(z.ascent, closeTo(12.57, .1), reason: 'fest: $fest');
      expect(z.descent, closeTo(2.74, .1), reason: 'fest: $fest');
    }
  });

  test('die Festbreite laeuft wie SF Mono, in jedem Gewicht', () {
    for (final w in [FontWeight.w400, FontWeight.w500, FontWeight.w700]) {
      final b = _setze('0a1B2c3D4e', glasSchrift(13, fest: true, gewicht: w, genau: true)).width;
      expect(b / 10, closeTo(8.036, .02));
    }
  });

  test('das Gewicht wirkt', () {
    double tinte(FontWeight w) => _setze('mmmm', glasSchrift(20, gewicht: w, genau: true)
        .copyWith(letterSpacing: 0)).width;
    expect(tinte(FontWeight.w700), greaterThan(tinte(FontWeight.w400) * 1.03));
  });

  // Ein neues Zeichen im Thema ohne Gegenstueck waere sonst eine leere Stelle auf Android.
  test('JEDES ZEICHEN DES THEMAS GIBT ES AUCH HIER', () {
    final aufruf = RegExp(
        r'''(?:(?<!Retro)Zeichen|_appleRundknopf|_appleZeichenKnopf|_appleErstBeimLoslassen|_appleListenZeile|_neuZeile|_appleZeichenbild)\(\s*(?:[^'()]*\?\s*)?'([a-z0-9.]+)'(?:\s*:\s*'([a-z0-9.]+)')?''');
    final benannt = RegExp(r'''zeichen: (?:[^'\n]*\? )?'([a-z0-9.]+)'(?: : '([a-z0-9.]+)')?''');
    final symbol = RegExp(r'''_symbol\([^,]+, (?:\w+ \? )?'([a-z0-9.]+)'(?: : '([a-z0-9.]+)')?''');
    // Alles mit Punkt, was wie ein Name von Apple beginnt.
    final punkt = RegExp(
        r"'((?:arrow|arrowshape|bell|bubble|chart|checkmark|chevron|doc|exclamationmark|eye|gearshape|hand|info|key|lock|megaphone|message|note|pause|person|pin|play|plus|rectangle|square|star|xmark)(?:\.[a-z0-9]+)+)'");
    final fehlt = <String>{}, da = <String>{};
    for (final f in Directory('lib/oberflaeche').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart') || f.path.contains('glas_zeichen_tafel')) continue;
      // "Retro" zeichnet seine Bilder selbst (retro_zeichen.dart).
      if (f.uri.pathSegments.last.startsWith('retro_')) continue;
      final text = f.readAsStringSync();
      for (final r in [aufruf, benannt, symbol, punkt]) {
        for (final m in r.allMatches(text)) {
          for (var i = 1; i <= m.groupCount; i++) {
            final n = m.group(i);
            if (n == null || n == 'bitdm.app') continue;
            (glasZeichenTafel.containsKey(n) ? da : fehlt).add(n);
          }
        }
      }
    }
    expect(fehlt, isEmpty);
    expect(da.length, greaterThan(55), reason: 'Die Suche findet nichts mehr: $da');
  });

  testWidgets('ein Zeichen nimmt den Platz ein, den es am Mac hat, und malt etwas', (tester) async {
    await tester.pumpWidget(const Center(child: GlasZeichen('plus', groesse: 100, farbe: Colors.red)));
    expect(tester.getSize(find.byType(GlasZeichen)), const Size(106, 98));
    await tester.pumpWidget(const Center(child: GlasZeichen('gibt.es.nicht', groesse: 9, farbe: Colors.red)));
    expect(tester.getSize(find.byType(SizedBox).last), const Size(9, 9));

    await tester.runAsync(() async {
      for (final name in glasZeichenTafel.keys) {
        for (final gewicht in [0.0, .23, .3, .4]) {
          final rec = ui.PictureRecorder();
          maleGlasZeichen(Canvas(rec), const Offset(32, 32), name,
              groesse: 28, farbe: Colors.black, gewicht: gewicht);
          final bild = await rec.endRecording().toImage(64, 64);
          final roh = (await bild.toByteData())!.buffer.asUint8List();
          var tinte = 0, rand = 0;
          for (var y = 0; y < 64; y++) {
            for (var x = 0; x < 64; x++) {
              if (roh[(y * 64 + x) * 4 + 3] < 128) continue;
              tinte++;
              if (x == 0 || y == 0 || x == 63 || y == 63) rand++;
            }
          }
          // Das Ersatzkaestchen einer fehlenden Glyphe gibt es in dieser Schrift nicht.
          expect(tinte, greaterThan(40), reason: '$name $gewicht');
          expect(rand, 0, reason: '$name $gewicht');
        }
      }
    });
  });
}
