// zeichen_finder.dart — ein Bedienzeichen finden, egal in welchem Thema.
//
// Die alten Themen schreiben ihre Zeichen als Text ("‹", "+"), "Material" zeichnet sie. Damit
// laufen die Bedientests in beiden:
//     flutter test --dart-define=BITDM_THEMA=materialAuto

import 'package:bitdm/oberflaeche/apple_zeichen.dart';
import 'package:bitdm/oberflaeche/m3_fenster.dart';
import 'package:bitdm/oberflaeche/m3_stil.dart';
import 'package:bitdm/oberflaeche/m3_teile.dart';
import 'package:bitdm/oberflaeche/retro_stil.dart';
import 'package:bitdm/oberflaeche/retro_teile.dart';
import 'package:bitdm/oberflaeche/retro_zeichen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _gezeichnet = {
  '‹': ['zurueck', 'chevron.left'],
  '+': ['plus'],
  'i': ['info.circle'],
  '×': ['xmark'],
  '?': ['fragezeichen'],
  '★': ['star', 'star.fill'],
  '✓': ['checkmark'],
};

/// Ob die Tests gerade in "Material" laufen (flutter_test_config.dart).
bool get inMaterial => M3Stil.versalienImTest;

/// Oder in "Retro". Dort sind nur die Zeichen gezeichnet, alles andere ist wie in den alten Themen.
bool get inRetro => RetroStil.versalienImTest;

/// [z], geschrieben oder gezeichnet.
Finder zeichen(String z) => find.byWidgetPredicate(
    (w) =>
        w is Text && w.data == z ||
        inRetro && w is RetroZeichen && (_gezeichnet[z]?.contains(w.name) ?? false) ||
        inMaterial &&
            (w is M3Zeichen && _gezeichnet[z]!.contains(w.name) ||
                // Was nicht schon in einem M3Zeichen steckt.
                w is Zeichen && w.genau == false && _gezeichnet[z]!.contains(w.name)),
    description: 'Zeichen "$z"');

/// Der Weg aus dem Kopf des Chats in sein Blatt: "DETAILS", in "Material" das "i".
Finder get kopfDetails => inMaterial
    ? find.byKey(const ValueKey('info-knopf'))
    : inRetro
        ? find.textContaining('DETAILS')
        // Schmal steht dort nur "VERSCHLÜSSELT" (_soVielPasst in unterhaltung.dart).
        : find.byKey(const ValueKey('kopf-unterzeile'));

/// Ein Knopf in einer Rueckfrage, mit dem Wort [text].
Finder rueckfrageKnopf([String? text]) {
  final knopf = find.byWidgetPredicate((w) => w is TextButton || w is M3Knopf || w is RetroKnopf, description: 'Knopf');
  return text == null ? knopf : find.ancestor(of: find.text(text), matching: knopf);
}

/// Der Schalter und die Kontakte zum Ankreuzen im Fenster der Fernloeschung. In jedem Thema: wer
/// eine vorhandene Identitaet startet, bekommt auch im Lauf fuer "Material" das alte Grundthema.
Finder get fernSchalter => find.byWidgetPredicate((w) => w is SwitchListTile || w is M3Schalter);
Finder get fernHaken => find.byWidgetPredicate((w) => w is CheckboxListTile || w is M3Haken);

/// Was ein Fenster mit [text] schliesst. In "Material" am Handy ist es das Kreuz links oben.
Finder fensterZu(String text) => find.byWidgetPredicate(
    (w) => w is Text && w.data == text || w is M3Symbolknopf && w.name == text,
    description: 'Schliessen mit "$text"');

/// Die Zeile "+ New group" am Ende der Chatliste, in "Material" ohne das Plus. Dort heisst die
/// Vorschau einer leeren Gruppe genauso, deshalb ueber den Schluessel.
Finder neueGruppeZeile(String text) => inMaterial || inRetro
    ? find.descendant(of: find.byKey(const ValueKey('gruppe-neu')), matching: find.text(text))
    : find.text('+ $text');

/// Rollt die Chatliste, bis [f] gebaut ist. In "Material" und "Retro" sind ihre Zeilen hoeher als in
/// den alten Themen, und was unter dem Rand liegt, gibt es noch nicht.
Future<void> rolleListeBis(WidgetTester tester, Finder f) => tester.scrollUntilVisible(f, 100,
    scrollable: find
        .descendant(
            of: find.byKey(PageStorageKey(inRetro ? 'retro-chatliste' : 'm3-chatliste')),
            matching: find.byType(Scrollable))
        .first);

/// "Material" wechselt Seiten mit einer Feder: das erste `pump` ist erst ihr erstes Bild, die Seite
/// steht dann noch daneben. In den anderen Themen ist nichts zu warten.
Future<void> bisSieSteht(WidgetTester tester) async {
  if (!inMaterial) return;
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

/// Was an der Anfragekarte in "Material" hinter den drei Punkten steckt.
Future<void> oeffneAnfrageMenue(WidgetTester tester, String id) async {
  if (!inMaterial) return;
  final knopf = find.byKey(ValueKey('anfrage-mehr-$id'));
  await tester.ensureVisible(knopf);
  await tester.pump();
  await tester.tap(knopf);
  await bisSieSteht(tester);
}

/// Was der Eintrag eines Menues mit [text] tut. Null: er ist grau.
VoidCallback? menueTun(WidgetTester tester, Finder text) => inRetro
    ? tester.widget<RetroMenueZeile>(find.ancestor(of: text, matching: find.byType(RetroMenueZeile)).first).onTap
    : inMaterial
    ? tester.widget<M3MenueZeile>(find.ancestor(of: text, matching: find.byType(M3MenueZeile)).first).onTap
    : tester.widget<InkWell>(find.ancestor(of: text, matching: find.byType(InkWell)).first).onTap;

/// Was ein Blatt oder ein Formular schliesst: ein Knopf mit dem Wort [text], in "Material" das ×.
Finder schliesser(Finder text) {
  final x = find.byWidgetPredicate((w) =>
      w.key == const ValueKey('eingabe-zu') || w.key == const ValueKey('blatt-schliessen'));
  return inMaterial && x.evaluate().isNotEmpty ? x : text;
}

/// Neben ein Fenster getippt. IN MATERIAL FUELLT EIN FORMULAR DEN BILDSCHIRM: daneben ist dort nichts,
/// statt dessen das ×.
Future<void> tippeDaneben(WidgetTester tester) {
  final x = find.byKey(const ValueKey('eingabe-zu'));
  return inMaterial && x.evaluate().isNotEmpty ? tester.tap(x) : tester.tapAt(const Offset(4, 4));
}

/// Was der Knopf [f] tut.
VoidCallback? knopfTun(WidgetTester tester, Finder f) =>
    switch (tester.widget(f)) { TextButton(:final onPressed) => onPressed, M3Knopf(:final onTap) => onTap, RetroKnopf(:final onTap) => onTap, _ => null };
