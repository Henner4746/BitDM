// n_zeit_sperre_test.dart — was von einem angefangenen Satz eine Sperre
// uebersteht (Gegenpruefung vom 22.12.2026).
//
// Der Text blieb im Feld, aber wozu er gehoerte, war weg: die Antwort ging
// ohne Zitat hinaus, und wer mitten im Bearbeiten war, schickte den alten Text
// als neue Nachricht.

import 'dart:io';
import 'dart:typed_data';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/lock/keystore_factor.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/verlauf_hilfe.dart';
import '../support/zeit_kern.dart';

class _Ablage implements SchluesselAblage {
  final Map<String, String> daten = {};
  @override
  Future<String?> lies(String k) async => daten[k];
  @override
  Future<void> schreibe(String k, String v) async => daten[k] = v;
  @override
  Future<void> loesche(String k) async => daten.remove(k);
}

const _passwort = 'Kupfer-Regen-Turm-Zaun-9042';

void main() {
  late Directory verzeichnis;
  late ZeitKern kern;
  late AppState st;

  setUp(() async {
    meldeFensterkanal();
    final basis = InMemorySecretStore();
    await basis.write(Uint8List(16));
    verzeichnis = Directory.systemTemp.createTempSync('bitdm-nzeit-sperre');
    kern = ZeitKern();
    final ablage = _Ablage();
    st = AppState(kern,
        tresor: VaultSecretStore(
            datei: vaultDateiIn(verzeichnis.path),
            basis: basis,
            jetzt: () => 1000),
        ablagen: (_) => ablage)
      ..funk = FunkAttrappe();
  });
  tearDown(() {
    raeumeFensterkanal();
    st.dispose();
    try {
      verzeichnis.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  Future<void> auf(WidgetTester tester) async {
    stelleGroesse(tester, const Size(411, 891));
    await bisZumPartner(tester, st, kern);
    await st.setzeEinstellungen(st.einstellungen.copyWith(sprache: 'de'));
    await tester.runAsync(() => st.fuegePasswortHinzu(_passwort));
    await warte(tester);
    kern.verlauf.addAll([
      kern.baue('Kommst du?', id: 'frage'),
      kern.baue('Tipfehler', id: 'm', eigene: true),
    ]);
    await oeffnePartner(tester);
  }

  Future<void> waehle(WidgetTester tester, String nachricht, String eintrag) async {
    await tester.longPress(zeileMit(nachricht).last);
    await warte(tester, 600);
    await tester.ensureVisible(find.text(eintrag));
    await tester.tap(find.text(eintrag));
    await warte(tester, 600);
  }

  Future<void> sperreUndOeffne(WidgetTester tester) async {
    // Beim Entsperren findet der Kern die Identitaet von eben vor.
    kern.simulateExistingIdentity = true;
    await tester.runAsync(() => st.sperreWieder());
    await warte(tester, 2000);
    expect(st.gesperrt, isTrue);
    expect(st.entwuerfe, isEmpty, reason: 'Klartext hinter der Sperre');
    expect(await tester.runAsync(() => st.entsperreMitPasswort(_passwort)), isTrue);
    await warte(tester, 600);
  }

  String imFeld(WidgetTester tester) =>
      tester.widget<EditableText>(find.descendant(
          of: schreibfeld, matching: find.byType(EditableText))).controller.text;

  testWidgets('EINE ANGEFANGENE ANTWORT behaelt ihr Zitat', (tester) async {
    await auf(tester);
    await waehle(tester, 'Kommst du?', 'Antworten');
    await tester.enterText(schreibfeld, 'Ja, um acht');
    await tester.pump();
    await sperreUndOeffne(tester);
    expect(imFeld(tester), 'Ja, um acht');
    await tippeSenden(tester);
    await warte(tester, 600);
    expect(kern.verlauf.last.text, 'Ja, um acht');
    expect(kern.verlauf.last.antwortAuf, 'frage', reason: 'das Zitat ging verloren');
    await warte(tester, 2400);
  });

  testWidgets('EINE HALBE BEARBEITUNG bleibt eine', (tester) async {
    await auf(tester);
    await tester.enterText(schreibfeld, 'angefangen');
    await tester.pump();
    await waehle(tester, 'Tipfehler', 'Bearbeiten');
    await tester.enterText(schreibfeld, 'Tippfehler');
    await tester.pump();
    await sperreUndOeffne(tester);
    await tippeSenden(tester);
    await warte(tester, 600);
    expect(kern.verlauf.map((m) => m.text), ['Kommst du?', 'Tippfehler'],
        reason: 'sie ging als neue Nachricht hinaus');
    expect(imFeld(tester), 'angefangen');
    await warte(tester, 2400);
  });
}
