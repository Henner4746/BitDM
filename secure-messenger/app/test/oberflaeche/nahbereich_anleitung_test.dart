// nahbereich_anleitung_test.dart — sagt die Hilfe zum Nahbereich das, was der Kern tut?
//
// Bis 15.10.2026 stand ganz oben in der Anleitung "DIE ZUSTELLUNG UEBER FUNK IST NOCH NICHT
// GEBAUT", zweieinhalb Monate, nachdem sie bewiesen war. Die Anleitung war bis 28.12.2026 eine
// eigene Seite; seitdem stehen ihre Schritte in der Hilfe (hilfe.funk, hilfe.verbindung).
//
// Was die Schritte inhaltlich behaupten, haengt am Kern und ist dort festgehalten (nahweg_test,
// "EIN NEUER KONTAKT ENTSTEHT NICHT UEBER FUNK").

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/foundation.dart' show ValueKey;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../support/einst.dart';
import '../support/woerter_probe_hilfe.dart';
import '../support/zeichen_finder.dart';

class FunkAttrappe implements Nahfunk {
  @override
  Future<Funkzustand> zustand() async => const Funkzustand(
      zuAlt: false, vorhanden: true, an: true, rechte: true, jeWerbung: 20);
  @override
  Future<Rechtelage> fordereRechte() async => Rechtelage.erteilt;
  @override
  Future<void> oeffneEinstellungen() async {}
  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnsupportedError('${i.memberName} wird hier nicht gebraucht');
}

void main() {
  late AppState st;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    st = AppState(FakeMessengerCore())..funk = FunkAttrappe();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  /// Ueber die Einstellungen in die Hilfe — derselbe Weg wie am Telefon.
  ///
  /// Der Block "In der Naehe" steht nur unter Android; flutter_test meldet
  /// ab Werk Android als Plattform, deshalb ist er hier zu sehen.
  Future<void> inDieAnleitung(WidgetTester tester) async {
    await tester.runAsync(() async => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('GET STARTED'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 600));
    await bisInDieChats(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('SETTINGS'));
    await tester.pump(const Duration(milliseconds: 400));
    await oeffneGruppe(tester, 'verbindung');

    await tester.tap(find.byKey(const ValueKey('mehr-dazu-verbindung')));
    await tester.pump(const Duration(milliseconds: 400));
    await bisSieSteht(tester);
  }

  testWidgets('DAS FRAGEZEICHEN FUEHRT ZUR ANTWORT, und sie weist den Weg zu den Schritten',
      (tester) async {
    await inDieAnleitung(tester);
    final antwort = find.byKey(const ValueKey('hilfe-verbindung-antwort'));
    expect(antwort, findsOneWidget);
    expect(textFuer('en', 'hilfe.verbindung.antwort'), contains(textFuer('en', 'hilfe.funk.frage')));
    expect(textFuer('de', 'hilfe.verbindung.antwort'), contains(textFuer('de', 'hilfe.funk.frage')));
  });

  test('ERST KONTAKTE WERDEN, DANN EINSCHALTEN, und was es braucht', () {
    // Die Reihenfolge ist Teil der Aussage: mit "Nur in der Naehe" geht eine Anfrage nicht mehr
    // hinaus. Den Standort fragt BitDM nie ab (Manifest).
    for (final (sprache, worte) in [
      ('de', ['1. Werdet vorher Kontakte', '2. ', '3. ', 'Standort fragt es nie', 'Android 12', 'Bluetooth 5', 'brauchen Internet']),
      ('en', ['1. Become contacts first', '2. ', '3. ', 'never asks for your location', 'Android 12', 'Bluetooth 5', 'need the internet']),
    ]) {
      final a = textFuer(sprache, 'hilfe.funk.antwort');
      var ab = 0;
      for (final w in worte) {
        final i = a.indexOf(w, ab);
        expect(i, isNonNegative, reason: '$sprache: "$w" fehlt oder steht an der falschen Stelle');
        ab = i;
      }
      expect(a, contains(strings[sprache]!['nearbyUse']!));
      expect(a, contains(strings[sprache]!['nearOnly']!));
      expect(a, contains(strings[sprache]!['nearOthers']!));
    }
  });

  test('JEDER TEXT DES NAHBEREICHS STEHT IN BEIDEN SPRACHEN', () {
    // t() faellt auf den nackten Schluessel zurueck. Fehlt eine Uebersetzung,
    // steht da "nearOnlyWarn" — kein Absturz, kein
    // Test rot, nur ein Satz, den niemand lesen kann.
    Set<String> nah(String sprache) =>
        strings[sprache]!.keys.where((k) => k.startsWith('near')).toSet();
    expect(nah('de').difference(nah('en')), isEmpty);
    expect(nah('en').difference(nah('de')), isEmpty);
    expect(nah('en'), contains('nearOnlyWarn'));
  });
}
