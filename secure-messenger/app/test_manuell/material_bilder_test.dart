// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
// material_bilder_test.dart: die Bildschirme im Thema "Material", gezeichnet von der App selbst,
// zum Ansehen.
//
//   flutter test test_manuell/material_bilder_test.dart --dart-define=ZIEL=/tmp/bilder \
//       --dart-define=BITDM_SPRUNGKNOPF=false
//
// Mit --dart-define=NUR=360-hell-100 nur eine Lage, mit --dart-define=FARBEN=gruen die Farben
// eines anderen Hintergrundbilds. Keine echten Konten, nichts geht ins Netz.

import 'package:bitdm/core/messenger_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'm3_bilder_hilfe.dart';

const _passwort = 'Kupfer-Regen-Turm-Zaun-9042';

void main() => jedeLage(_bilder);

Future<void> _bilder(Bilderbuehne b) async {
  final Bilderbuehne(:tester, :groesse, :st, :verlauf, :warte, :bild) = b;
  await bild('1-liste');

  final ben = find.byKey(ValueKey('chat-${verlauf.ben}'));
  if (ben.evaluate().isEmpty) {
    await tester.scrollUntilVisible(ben, 100,
        scrollable: find
            .descendant(of: find.byKey(const PageStorageKey('m3-chatliste')), matching: find.byType(Scrollable))
            .first);
  }
  await Scrollable.ensureVisible(tester.element(ben), alignment: .3);
  await tester.pump();
  await tester.tap(ben, warnIfMissed: false);
  await warte();
  await bild('2-chat');
  await tester.enterText(find.byKey(const ValueKey('schreibfeld')), 'Bis gleich am Steg!');
  await warte(2);
  final letzte = st.verlaufVon(verlauf.ben).lastWhere((m) => !m.isMine && m.kind == MessageKind.text);
  final text = find.textContaining(letzte.text.split('*').first.split('\n').first, findRichText: true);
  if (text.evaluate().isNotEmpty) {
    await tester.longPress(text.last, warnIfMissed: false);
    await warte(3);
    await bild('3-menue');
    await tester.tapAt(Offset(groesse.width - 4, groesse.height - 4));
    await warte(3);
  }
  if (find.byKey(const ValueKey('plus-knopf')).evaluate().isNotEmpty) {
    await tester.tap(find.byKey(const ValueKey('plus-knopf')), warnIfMissed: false);
    await warte(3);
    await bild('4-plus');
    await tester.tapAt(const Offset(4, 4));
    await warte(3);
  }
  // Mit offener Tastatur.
  tester.view.viewInsets = FakeViewPadding(bottom: (groesse.height * .36) * 2);
  await warte(2);
  await bild('5-tastatur');
  tester.view.resetViewInsets();
  await warte(2);

  if (find.byKey(const ValueKey('reiter-set')).evaluate().isEmpty) {
    await tester.binding.handlePopRoute();
    await warte();
  }
  await tester.tap(find.byKey(const ValueKey('reiter-set')), warnIfMissed: false);
  await warte();
  await bild('6-einst');
  final roll = find.descendant(
      of: find.byKey(const ValueKey('einst-uebersicht')), matching: find.byType(Scrollable));
  if (roll.evaluate().isNotEmpty) {
    await tester.drag(roll.first, const Offset(0, -900), warnIfMissed: false);
    await warte(3);
    await bild('7-einst-unten');
    await tester.drag(roll.first, const Offset(0, 2000), warnIfMissed: false);
    await warte(3);
  }
  final aussehen = find.byKey(const ValueKey('einst-aussehen'));
  if (aussehen.evaluate().isNotEmpty) {
    await Scrollable.ensureVisible(tester.element(aussehen), alignment: .5);
    await tester.pump();
    await tester.tap(aussehen, warnIfMissed: false);
    await warte();
    await bild('8-aussehen');
  }

  await tester.runAsync(() async {
    await st.fuegePasswortHinzu(_passwort);
    await st.bestaetigeMitPasswort(_passwort);
    await st.sperreWieder();
  });
  await warte();
  await bild('9-sperre');
  await tester.enterText(find.byKey(const ValueKey('sperre-passwort')), 'falsch');
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await warte(30);
  await bild('9b-sperre-falsch');
}
