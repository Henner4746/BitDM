// schluessel_pruefung_test.dart — laesst sich die Pruefnummer festhalten?
//
// DIE LUECKE, DIE ES HIERHER GEBRACHT HAT
//
// `setVerified` stand seit jeher im Kern, und die Oberflaeche rief es nie
// (Erstnutzer-Bewertung vom 20.12.2026). Man konnte die 60 Ziffern
// vergleichen, aber nirgends sagen "stimmt". Und das Blatt nannte als
// Protokoll "Double-Ratchet, X25519" — den Stand vor 2.0.0.
//
// Wie in kontakt_entfernen_test.dart tippt dieser Test wirklich: eine
// Funktion im Kern, die niemand ruft, besteht sonst jeden Test.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/models.dart';
import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/core/qr_bild.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/qr_scan_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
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

/// Der Kanal der Kamera. Ohne Antwort darauf endete der Scanner im Test in
/// einer MissingPluginException; mit `null` meldet er "keine Kamera", und der
/// Test reicht das Gelesene selbst zurueck (siehe [scanne]).
const _kamera = MethodChannel('plugins.flutter.io/camera');

void main() {
  late AppState st;
  // ERST IM TEST ABGEHOLT, nicht beim Laden der Datei: vorher steht die
  // Testbindung noch nicht.
  TestDefaultBinaryMessenger bote() =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() async {
    bote().setMockMethodCallHandler(
        const MethodChannel('bitdm/fenster'), (_) async => true);
    bote().setMockMethodCallHandler(_kamera, (_) async => null);
    st = AppState(FakeMessengerCore())..funk = FunkAttrappe();
  });

  tearDown(() {
    bote().setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    bote().setMockMethodCallHandler(_kamera, null);
    st.dispose();
  });

  Finder textEgalWie(String teil) => find.byWidgetPredicate(
      (w) => w is Text && (w.data ?? '').toUpperCase().contains(teil.toUpperCase()));

  /// Baut die App, geht durchs Onboarding und oeffnet die Unterhaltung.
  Future<String> inDieUnterhaltung(WidgetTester tester) async {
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
    await tester.tap(
        find.byWidgetPredicate(
            (w) => w is Text && (w.data ?? '').contains('2L-X')).first,
        warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 600));
    await bisSieSteht(tester);
    final id = st.offeneUnterhaltung;
    expect(id, isNotNull, reason: 'die Unterhaltung ist nicht aufgegangen');
    return id!;
  }

  /// Oeffnet das Verschluesselungs-Blatt ueber die Kopfzeile.
  Future<void> oeffneBlatt(WidgetTester tester) async {
    final kopf = kopfDetails;
    expect(kopf, findsWidgets, reason: 'die Kopfzeile ist nicht zu finden');
    await tester.tap(kopf.first, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<void> tippe(WidgetTester tester, Finder f) async {
    expect(f, findsOneWidget);
    await tester.ensureVisible(f);
    await tester.pump();
    await tester.tap(f, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 100));
  }

  /// Oeffnet den Scanner und laesst ihn [gelesen] zurueckgeben — als haette
  /// die Kamera genau diesen Code gefunden.
  Future<void> scanne(WidgetTester tester, String gelesen) async {
    await tippe(tester, textEgalWie('Scan their code'));
    await tester.pump(const Duration(milliseconds: 600));
    final scanner = find.byType(QrScanScreen);
    expect(scanner, findsOneWidget, reason: 'der Scanner ging nicht auf');
    // Verbotene Kamera ist nicht "keine Kamera": hier hilft die Einstellung.
    expect(tester.widget<QrScanScreen>(scanner).keinZugriff, isNotNull);
    Navigator.of(tester.element(scanner)).pop(gelesen);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 100));
  }

  final kopfAbzeichen = find.byKey(const ValueKey('kopf-geprueft'));
  final blattAbzeichen = find.byKey(const ValueKey('blatt-geprueft'));

  testWidgets('"MEINEN CODE ZEIGEN" ZEIGT IHN GANZ, auch im niedrigen Fenster (AP-036)',
      (tester) async {
    await inDieUnterhaltung(tester);
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(411, 560);
    addTearDown(tester.view.reset);
    await tester.pump(const Duration(milliseconds: 300));
    await oeffneBlatt(tester);
    final knopf = textEgalWie('Show my code');
    // DER KNOPF STEHT GANZ UNTEN im Blatt, der Code erscheint darunter.
    await Scrollable.ensureVisible(tester.element(knopf), alignment: 1);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(knopf);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final code = tester.getRect(find.byKey(const ValueKey('pruef-qr')));
    final blatt = tester.getRect(find
        .ancestor(of: find.byKey(const ValueKey('pruef-qr')), matching: find.byType(Scrollable))
        .first);
    expect(blatt.height, greaterThan(code.height), reason: 'sonst prueft der Fall nichts');
    expect(code.top, greaterThanOrEqualTo(blatt.top));
    expect(code.bottom, lessThanOrEqualTo(blatt.bottom));
    expect(code.bottom, lessThanOrEqualTo(560));
  });

  testWidgets('DAS BLATT NENNT DAS ECHTE PROTOKOLL', (tester) async {
    await inDieUnterhaltung(tester);
    await oeffneBlatt(tester);

    expect(find.text('Signal Protocol'), findsOneWidget);
    expect(find.textContaining('Double-Ratchet, X25519'), findsNothing,
        reason: 'der Stand vor 2.0.0');
    expect(find.textContaining('session key'), findsNothing,
        reason: 'einen Sitzungsschluessel zeigt die App nicht');
  });

  test('beide Sprachen nennen dieselben Bausteine', () {
    for (final sprache in ['en', 'de']) {
      final text = textFuer(sprache, 'hilfe.pruefnummer.antwort');
      for (final teil in ['libsignal', 'PQXDH', 'X25519', 'Kyber-1024', 'Double Ratchet']) {
        expect(text, contains(teil), reason: '$sprache: $teil');
      }
    }
  });

  testWidgets('ALS GEPRUEFT MARKIEREN UND ZURUECKNEHMEN', (tester) async {
    final id = await inDieUnterhaltung(tester);
    expect(st.istGeprueft(id), isFalse, reason: 'ab Werk ist niemand geprueft');
    expect(kopfAbzeichen, findsNothing);

    await oeffneBlatt(tester);
    expect(blattAbzeichen, findsNothing);
    await tippe(tester, textEgalWie('Mark as verified'));

    expect(st.istGeprueft(id), isTrue,
        reason: 'DAS IST DIE GANZE LUECKE: setVerified wurde nie gerufen');
    expect(st.kontakte.singleWhere((k) => k.id == id).verified, isTrue);
    expect(blattAbzeichen, findsOneWidget);
    expect(kopfAbzeichen, findsOneWidget,
        reason: 'das Abzeichen gehoert auch in die Kopfzeile');
    expect(textEgalWie('Mark as verified'), findsNothing);

    await tippe(tester, textEgalWie('Clear verification'));
    expect(st.istGeprueft(id), isFalse, reason: 'zuruecknehmen muss gehen');
    expect(blattAbzeichen, findsNothing);
    expect(kopfAbzeichen, findsNothing);
    expect(textEgalWie('Mark as verified'), findsOneWidget);
  });

  testWidgets('der eigene Pruef-QR laesst sich zeigen und verbergen',
      (tester) async {
    final id = await inDieUnterhaltung(tester);
    await oeffneBlatt(tester);
    final qr = find.byKey(const ValueKey('pruef-qr'));
    expect(qr, findsNothing, reason: 'erst auf Wunsch');

    await tippe(tester, textEgalWie('Show my code'));
    expect(qr, findsOneWidget);
    expect(tester.widget<QrBild>(qr).inhalt,
        SafetyNumber.pruefQr(st.meineAdresse, id),
        reason: 'erst der eigene Teil, dann der der Gegenseite');

    await tippe(tester, textEgalWie('Hide code'));
    expect(qr, findsNothing);
  });

  testWidgets('DER CODE DER GEGENSEITE PASST: geprueft', (tester) async {
    final id = await inDieUnterhaltung(tester);
    await oeffneBlatt(tester);

    // Die Gegenseite traegt dieselben zwei Teile umgekehrt.
    await scanne(tester, SafetyNumber.pruefQr(id, st.meineAdresse));

    expect(find.byKey(const ValueKey('qr-passt')), findsOneWidget);
    expect(st.istGeprueft(id), isTrue);
    expect(kopfAbzeichen, findsOneWidget);
  });

  testWidgets('ein Code, der nicht passt, warnt und markiert nichts',
      (tester) async {
    final id = await inDieUnterhaltung(tester);
    await oeffneBlatt(tester);

    // Das eigene Spiegelbild: genau der Code, den dieses Geraet selbst zeigt.
    await scanne(tester, SafetyNumber.pruefQr(st.meineAdresse, id));

    expect(find.byKey(const ValueKey('qr-passt-nicht')), findsOneWidget);
    expect(find.byKey(const ValueKey('qr-passt')), findsNothing);
    expect(st.istGeprueft(id), isFalse);
    expect(kopfAbzeichen, findsNothing);
  });

  testWidgets('ein Fehlscan nimmt eine fruehere Pruefung nicht weg',
      (tester) async {
    // Der haeufigste Grund fuer "passt nicht": das andere Telefon zeigt
    // gerade einen anderen Chat. Dafuer soll niemand seine Pruefung verlieren.
    final id = await inDieUnterhaltung(tester);
    await oeffneBlatt(tester);
    await tippe(tester, textEgalWie('Mark as verified'));
    expect(st.istGeprueft(id), isTrue);

    await scanne(tester, SafetyNumber.pruefQr('jemand-anderes', st.meineAdresse));

    expect(find.byKey(const ValueKey('qr-passt-nicht')), findsOneWidget);
    expect(st.istGeprueft(id), isTrue);
  });
}
