// kanal_name_test.dart — der Meldungskanal heisst in den Android-Einstellungen
// so, wie die Sprache der App es vorgibt.

import 'dart:io';

import 'package:bitdm/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

import 'hilfen.dart';

import '../support/einst.dart';

void main() {
  late Aufbau a;
  setUp(() async => a = await Aufbau.neu());
  tearDown(() => a.raeumeAuf());

  Future<void> warte(WidgetTester t) async {
    for (var i = 0; i < 4; i++) {
      await t.runAsync(() => ruhig(20));
      await t.pump(const Duration(milliseconds: 200));
    }
  }

  testWidgets('DER KANAL FOLGT DER SPRACHE, und es bleibt derselbe', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 1800));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.runAsync(() => a.st.boot());
    await t.runAsync(() =>
        a.st.setzeEinstellungen(a.st.einstellungen.copyWith(sprache: 'en')));
    await t.pumpWidget(BitApp(state: a.st));
    await warte(t);
    final kanaele = a.meldungen.android.kanaele;
    expect(kanaele.last.name, 'Messages');
    expect(kanaele.last.description, 'Tells you that a new message is there. Never what it says.');

    await t.tap(find.text('SETTINGS'));
    await warte(t);
    await oeffneGruppe(t, 'aussehen');
    final deutsch = find.text('Deutsch');
    await t.ensureVisible(deutsch.first);
    await t.pump();
    await t.tap(deutsch.first);
    await warte(t);
    expect(kanaele.last.name, 'Nachrichten');
    expect(kanaele.last.description, 'Sagt, dass eine neue Nachricht da ist. Nie, was drinsteht.');

    // Dieselbe Kennung und Wichtigkeit: dann aendert Android nur Name und
    // Beschreibung, und was der Nutzer eingestellt hat, bleibt.
    expect(kanaele.map((k) => k.id).toSet(), {'bitdm_nachrichten'});
    expect(kanaele.map((k) => k.importance).toSet(), {Importance.high});
    final bisher = kanaele.length;
    await warte(t);
    expect(kanaele.length, bisher, reason: 'nur bei einem Wechsel');
  });

  test('ohne Dart (Oeffnungshinweis.kt) gibt es ihn auch auf Englisch', () {
    final quelle = File(
            'android/app/src/main/kotlin/com/bitdm/bitdm/Oeffnungshinweis.kt')
        .readAsStringSync();
    expect(quelle, contains('if (englisch) "Messages" else "Nachrichten"'));
  });
}
