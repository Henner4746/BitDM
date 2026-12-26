// stick_meldung_test.dart — Fehler von Stick und gesichertem Bereich stehen in
// der Sprache der App da.
//
// Bis 22.12.2026 kamen sie als fertige deutsche Saetze aus Kotlin und aus
// core/fido, und die englische Oberflaeche zeigte sie genau so an.
import 'dart:io';

import 'package:bitdm/core/fido/ctap.dart';
import 'package:bitdm/core/fido/stick_zugang.dart';
import 'package:bitdm/core/lock/hardware_key_factor.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/fido_probe_screen.dart';
import 'package:bitdm/oberflaeche/stick_meldung.dart';
import 'package:bitdm/texte/n_sperre.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

String en(String k) => textFuer('en', k);
String de(String k) => textFuer('de', k);

/// Jeder Textschluessel, den [datei] nennt.
Iterable<String> schluesselIn(String datei) => RegExp(r'n_sperre\.[A-Za-z0-9.]+')
    .allMatches(File(datei).readAsStringSync())
    .map((m) => m[0]!)
    .where((k) => !k.endsWith('.') && k != 'n_sperre.dart');

void main() {
  test('jeder bekannte Fehler hat einen Satz in beiden Sprachen', () {
    final fehler = <Object>[
      const KeinStickException('n_sperre.stick.nichtEingesteckt'),
      const StickUngeeignetException('n_sperre.stick.kannNicht'),
      for (final s in [0x21, 0x27, 0x28, 0x2E, 0x31, 0x32, 0x34, 0x36, 0x7F])
        CtapException(s),
      for (final c in ['zu', 'schreiben', 'nichtGefunden', 'verweigert', 'usb'])
        PlatformException(code: c, message: 'Der Stick ist nicht offen'),
      const FormatException('Keine Antwort vom Stick'),
    ];
    for (final e in fehler) {
      final texte = {stickMeldung(e, en), stickMeldung(e, de)};
      expect(texte, hasLength(2), reason: '$e: in beiden Sprachen gleich');
      for (final text in texte) {
        expect(text, isNot(contains('n_sperre.')), reason: '$e');
        expect(text, isNot(contains('Exception')), reason: '$e');
        expect(text, isNot(contains('{')), reason: '$e');
      }
    }
    // Der deutsche Satz aus Kotlin ist nirgends mehr zu sehen.
    expect(
        stickMeldung(
            PlatformException(code: 'zu', message: 'Der Stick ist nicht offen'), en),
        isNot(contains('nicht')));
  });

  test('ein unbekannter Stick-Fehler nennt seine Zahl', () {
    expect(stickMeldung(const CtapException(0x7F), en), contains('0x7f'));
  });

  test('Kotlin und Kern nennen nur Textschluessel, die es gibt', () {
    const kotlin =
        'android/app/src/main/kotlin/com/bitdm/bitdm/SchluesselfachKanal.kt';
    final quelle = File(kotlin).readAsStringSync();
    // TEXT + "keinFinger" und TEXT + if (…) "keinFinger" else "keineSperre"
    final namen = <String>{};
    for (final zeile in quelle.split('\n').where((z) => z.contains('TEXT + '))) {
      final ab = zeile.substring(zeile.indexOf('TEXT + '));
      namen.addAll(RegExp(r'"([A-Za-z0-9]+)"').allMatches(ab).map((m) => m[1]!));
    }
    expect(namen, hasLength(7), reason: '$namen');
    final alle = {
      for (final n in namen) 'n_sperre.geraet.$n',
      ...schluesselIn('lib/core/fido/stick_zugang.dart'),
      ...schluesselIn('lib/core/lock/hardware_key_factor.dart'),
      ...schluesselIn('lib/core/lock/geraete_fach.dart'),
      ...schluesselIn('lib/fido_probe_screen.dart'),
      ...schluesselIn('lib/oberflaeche/stick_meldung.dart'),
    };
    for (final k in alle) {
      expect(texteNSperre['en'], contains(k));
      expect(texteNSperre['de'], contains(k));
    }
  });

  testWidgets('"Stick pruefen" ist auf Englisch englisch', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: FidoProbeScreen(
      titel: en('fidoProbe'),
      anhalten: en('fidoHold'),
      keinNfc: en('fidoNoNfc'),
      schliessen: en('close'),
      text: en,
      p: palDark,
    )));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('USE A CABLE INSTEAD'), findsOneWidget);
    expect(find.textContaining('STATTDESSEN'), findsNothing);
  });

  testWidgets('"Stick pruefen" im hellen Thema hell, und die Knoepfe sind Knoepfe',
      (tester) async {
    final semantik = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(
        home: FidoProbeScreen(
      titel: en('fidoProbe'),
      anhalten: en('fidoHold'),
      keinNfc: en('fidoNoNfc'),
      schliessen: en('close'),
      text: en,
      p: palLight,
    )));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor, palLight.bg);
    for (final name in [en('n_sperre.probe.kabel'), en('close')]) {
      expect(
          tester.getSemantics(find.bySemanticsLabel(name)),
          isSemantics(label: name, isButton: true, isEnabled: true, hasTapAction: true),
          reason: name);
    }
    semantik.dispose();
  });

  test('gleiche Schluessel in beiden Sprachen, kein "phone" und kein "Telefon"', () {
    expect(texteNSperre['en']!.keys.toSet(), texteNSperre['de']!.keys.toSet());
    for (final k in texteNSperre['en']!.keys) {
      expect(k, startsWith('n_sperre.'));
      expect(texteNSperre['en']![k]!.toLowerCase(), isNot(contains('phone')), reason: k);
      expect(texteNSperre['de']![k]!, isNot(contains('Telefon')), reason: k);
      expect(texteNSperre['de']![k]!, isNot(contains('Handy')), reason: k);
    }
  });
}
