// teilen_nach_bitdm_test.dart — aus einer anderen App an BitDM teilen.
//
// Der Kanal bitdm/teilen wird hier nachgestellt; was Kotlin dahinter tut
// (TeilenKanal.kt, TeilenEmpfang.kt), laeuft im Widget-Test nicht. Geprueft
// wird, was BitDM danach verspricht:
//
//   * erst die Frage "an wen?", und gesendet wird NICHTS, bevor jemand auf
//     den Knopf tippt — weder der Text noch das Bild;
//   * ein geteiltes Foto geht ohne Ort und Kamera hinaus und unter neutralem
//     Namen, genau wie ein angehaengtes (AppState.anhangSenden);
//   * ist die App gesperrt, wird erst entsperrt. Der Sperrbildschirm sagt
//     nur, DASS etwas wartet, nicht was.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/anhang/offener_versand.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/lock/keystore_factor.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/sende_stelle.dart';
import '../support/zeichen_finder.dart';

class FakeBasis implements SecretStore {
  Uint8List? inhalt = Uint8List.fromList(List.generate(16, (i) => i + 7));
  @override
  Future<Uint8List?> read() async => inhalt;
  @override
  Future<void> write(Uint8List e) async => inhalt = e;
  @override
  Future<void> delete() async => inhalt = null;
}

class FakeAblage implements SchluesselAblage {
  final Map<String, String> daten = {};
  @override
  Future<String?> lies(String k) async => daten[k];
  @override
  Future<void> schreibe(String k, String v) async => daten[k] = v;
  @override
  Future<void> loesche(String k) async => daten.remove(k);
}

/// Merkt sich, was als Anhang wirklich beim Kern ankam — Name und Bytes.
class MerkKern extends FakeMessengerCore {
  final gesendet = <({String name, Uint8List bytes})>[];

  @override
  Future<Message> sendeAnhang(String contactId, File datei,
      {String? name,
      int? groesse,
      bool einmal = false,
      bool weitergeleitet = false}) {
    gesendet.add((name: name ?? '', bytes: datei.readAsBytesSync()));
    return super.sendeAnhang(contactId, datei,
        name: name, groesse: groesse, einmal: einmal, weitergeleitet: weitergeleitet);
  }
}

bool enthaelt(Uint8List b, String text) {
  final t = text.codeUnits;
  aussen:
  for (var i = 0; i + t.length <= b.length; i++) {
    for (var k = 0; k < t.length; k++) {
      if (b[i + k] != t[k]) continue aussen;
    }
    return true;
  }
  return false;
}

const echtes = 'Kupfer-Regen-Turm-Zaun-9042';
const kanal = MethodChannel('bitdm/teilen');

void main() {
  late Directory verzeichnis;
  late MerkKern kern;
  late AppState st;

  /// Was der nachgestellte Kanal beim naechsten "hole" herausgibt.
  Map<String, Object?>? naechstes;

  TestDefaultBinaryMessenger bote() =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    naechstes = null;
    verzeichnis = Directory.systemTemp.createTempSync('bitdm-teilen-ui');
    bote().setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    // Fuer die bereinigte Kopie (getTemporaryDirectory in AppState).
    bote().setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'), (_) async => verzeichnis.path);
    bote().setMockMethodCallHandler(kanal, (aufruf) async {
      if (aufruf.method != 'hole') return null;
      final g = naechstes;
      naechstes = null;
      return g;
    });
    kern = MerkKern()..simulateExistingIdentity = true;
    final ablage = FakeAblage();
    st = AppState(
      kern,
      tresor: VaultSecretStore(
        datei: vaultDateiIn(verzeichnis.path),
        basis: FakeBasis(),
        jetzt: () => 1000,
      ),
      ablagen: (_) => ablage,
    );
  });

  tearDown(() {
    bote().setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    bote().setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), null);
    bote().setMockMethodCallHandler(kanal, null);
    st.dispose();
    try {
      verzeichnis.deleteSync(recursive: true);
    } catch (_) {}
  });

  Future<void> warte(WidgetTester tester, [int ms = 400]) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(Duration(milliseconds: ms ~/ 2));
    }
  }

  /// Wartet, bis [fertig] gilt — Dateien und Argon2id laufen in echter Zeit.
  Future<void> bisDa(WidgetTester tester, bool Function() fertig, {int runden = 80}) async {
    for (var i = 0; i < runden && !fertig(); i++) {
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> starte(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.runAsync(() => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
  }

  /// Schiebt "neu" den Weg hoch, den auch TeilenKanal.kt nimmt.
  Future<void> meldeNeu() => bote().handlePlatformMessage(
      kanal.name, const StandardMethodCodec().encodeMethodCall(const MethodCall('neu')), (_) {});

  /// Eine Kopie, wie TeilenKanal.kt sie im Zwischenspeicher anlegt: hier das
  /// Probefoto MIT Ort, Kamera und Kommentar.
  File fotoKopie() => File('${verzeichnis.path}/geteilt-0.bin')
    ..writeAsBytesSync(File('test/anhang/proben/mit_gps.jpg').readAsBytesSync());

  testWidgets('AN WEN? DANN TEXT IM FELD UND BILD BEREIT — HINAUS GEHT ES ERST AUF KNOPFDRUCK, OHNE ORT',
      (tester) async {
    final foto = fotoKopie();
    expect(enthaelt(foto.readAsBytesSync(), 'TestCam'), isTrue, reason: 'die Probe hat keine Metadaten');
    const link = 'https://example.org/artikel';
    naechstes = {
      'text': link,
      'gekuerzt': false,
      'bilder': [
        {'pfad': foto.path, 'name': 'PXL_20261220_142233.jpg', 'groesse': foto.lengthSync()},
      ],
      'uebersprungen': 0,
    };
    await starte(tester);

    // Die Frage steht da, mit dem geteilten Text.
    expect(find.byKey(const ValueKey('teilen-text')), findsOneWidget);
    final ziel = st.aktiveKontakte.first.id;
    final zeile = find.byKey(ValueKey('teilen-ziel-$ziel'));
    expect(zeile, findsOneWidget);
    expect(kern.gesendet, isEmpty);

    await tester.ensureVisible(zeile);
    await tester.tap(zeile);
    await warte(tester);

    // Der Chat ist offen, der Text steht im Feld, das Bild liegt bereit.
    expect(find.byKey(const ValueKey('teilen-text')), findsNothing, reason: 'die Frage blieb stehen');
    expect(
        find.byWidgetPredicate((w) => w is TextField && w.controller?.text == link), findsOneWidget,
        reason: 'der geteilte Text steht nicht im Eingabefeld');
    expect(find.byKey(const ValueKey('teilen-leiste')), findsOneWidget);
    // UND NICHTS IST GESENDET.
    expect(kern.gesendet, isEmpty, reason: 'das Bild ging ohne Knopfdruck hinaus');
    expect(st.verlaufVon(ziel).where((m) => m.text == link || m.kind == MessageKind.anhang), isEmpty,
        reason: 'etwas Geteiltes stand ohne Knopfdruck im Verlauf');

    await tester.tap(find.byKey(const ValueKey('teilen-senden')));
    await bisDa(tester, () => kern.gesendet.isNotEmpty && !foto.existsSync());
    await warte(tester);

    final raus = kern.gesendet.single;
    for (final spur in ['TestCam', 'Geheim 3000', 'Kommentar mit Ort']) {
      expect(enthaelt(raus.bytes, spur), isFalse, reason: '"$spur" ging mit hinaus');
    }
    expect(raus.name, matches(RegExp(r'^bild-[0-9a-f]{4}\.jpg$')),
        reason: 'der Originalname (Telefon, Sekunde) ging mit');
    expect(foto.existsSync(), isFalse, reason: 'die Kopie blieb im Zwischenspeicher');
    expect(find.byKey(const ValueKey('teilen-leiste')), findsNothing);
    // Der Text wartet weiter im Feld — er geht mit dem gewoehnlichen Senden.
    expect(st.verlaufVon(ziel).where((m) => m.text == link), isEmpty);
  });

  testWidgets('LEERES FELD UND EIN BILD BEREIT: AUCH DER KNOPF "SENDEN" SCHICKT ES',
      (tester) async {
    final foto = fotoKopie();
    naechstes = {
      'gekuerzt': false,
      'bilder': [
        {'pfad': foto.path, 'name': 'foto.jpg', 'groesse': foto.lengthSync()},
      ],
      'uebersprungen': 0,
    };
    await starte(tester);
    final zeile = find.byKey(ValueKey('teilen-ziel-${st.aktiveKontakte.first.id}'));
    await tester.ensureVisible(zeile);
    await tester.tap(zeile);
    await warte(tester);
    expect(find.byKey(const ValueKey('teilen-leiste')), findsOneWidget);
    expect(kern.gesendet, isEmpty);

    await tippeMikro(tester, 'senden-knopf');
    await bisDa(tester, () => kern.gesendet.isNotEmpty && !foto.existsSync());
    await warte(tester);
    expect(kern.gesendet, hasLength(1));
    expect(find.byKey(const ValueKey('teilen-leiste')), findsNothing);
  });

  testWidgets('ZWEI BILDER, UND DAZWISCHEN STELLT SICH EINE DATEI AN: BEIDE GEHEN',
      (tester) async {
    final fotos = [
      for (final i in [0, 1])
        File('${verzeichnis.path}/geteilt-$i.bin')
          ..writeAsBytesSync(File('test/anhang/proben/mit_gps.jpg').readAsBytesSync()),
    ];
    naechstes = {
      'gekuerzt': false,
      'bilder': [
        for (final f in fotos)
          {'pfad': f.path, 'name': 'foto.jpg', 'groesse': f.lengthSync()},
      ],
      'uebersprungen': 0,
    };
    await starte(tester);
    final ziel = st.aktiveKontakte.first.id;
    final zeile = find.byKey(ValueKey('teilen-ziel-$ziel'));
    await tester.ensureVisible(zeile);
    await tester.tap(zeile);
    await warte(tester);

    await tester.tap(find.byKey(const ValueKey('teilen-senden')));
    final plan = File('${verzeichnis.path}/plan.txt')..writeAsBytesSync([1, 2, 3]);
    await tester.runAsync(() => st.versende(
        OffenerVersand(ziel, [(datei: plan, name: 'plan.txt', groesse: 3)])));
    expect(st.offeneVersande.single.wartet, isTrue);
    await bisDa(tester, () => kern.gesendet.length == 3);
    await warte(tester);
    expect([for (final g in kern.gesendet) g.name.split('.').last], ['jpg', 'jpg', 'txt'],
        reason: 'die Datei draengelte sich vor, und das zweite Bild blieb liegen');
    expect(find.byKey(const ValueKey('teilen-leiste')), findsNothing);
  });

  testWidgets('GESPERRT: ERST ENTSPERREN, DANN DIE FRAGE — UND ABBRECHEN VERWIRFT',
      (tester) async {
    await starte(tester);
    await tester.runAsync(() => st.fuegePasswortHinzu(echtes));
    await tester.runAsync(() => st.sperreWieder());
    await warte(tester);
    expect(st.gesperrt, isTrue);

    const text = 'Hallo aus dem Browser';
    naechstes = {'text': text};
    await meldeNeu();
    await warte(tester);

    expect(find.byKey(const ValueKey('teilen-erst-entsperren')), findsOneWidget);
    expect(find.byKey(const ValueKey('teilen-text')), findsNothing,
        reason: 'die Frage stand vor dem Entsperren da');
    expect(find.textContaining(text), findsNothing,
        reason: 'der Sperrbildschirm zeigte, was geteilt wurde');

    await tester.runAsync(() => st.entsperreMitPasswort(echtes));
    await bisDa(tester, () => !st.gesperrt);
    await warte(tester);
    expect(find.byKey(const ValueKey('teilen-text')), findsOneWidget,
        reason: 'nach dem Entsperren kam die Frage nicht');

    await tester.tap(find.text('CANCEL').last);
    await warte(tester);
    expect(find.byKey(const ValueKey('teilen-text')), findsNothing);
    expect(
        find.byWidgetPredicate((w) => w is TextField && (w.controller?.text ?? '').contains(text)),
        findsNothing,
        reason: 'abgebrochen und trotzdem im Eingabefeld');
  });

  testWidgets('AUCH AUF "KONTAKT HINZUFUEGEN" KOMMT DIE FRAGE', (tester) async {
    // Android-Probe vom 21.12.2026: dort zuletzt gewesen, dann geteilt, und
    // BitDM kam nach vorn, ohne etwas zu sagen.
    await starte(tester);
    await tester.tap(find.text('CHATS').first);
    await warte(tester);
    await tester.tap(zeichen('+').first);
    await warte(tester);
    expect(find.text('SEND REQUEST'), findsOneWidget, reason: 'nicht auf Kontakt hinzufuegen');

    naechstes = {'text': 'Hallo'};
    await meldeNeu();
    await warte(tester);
    expect(find.byKey(const ValueKey('teilen-text')), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('NUR ABGELEHNTES: EINE AUSKUNFT STATT DER FRAGE', (tester) async {
    naechstes = {'uebersprungen': 2};
    await starte(tester);
    expect(find.textContaining('Nothing arrived'), findsOneWidget);
    expect(find.textContaining('2 could not be taken over'), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w.key is ValueKey<String> &&
        (w.key! as ValueKey<String>).value.startsWith('teilen-ziel-')), findsNothing);
    // Der Entwurfskern verbindet mit 900 ms Verzoegerung; der Wecker muss
    // vor dem Ende des Tests ablaufen.
    await tester.pump(const Duration(seconds: 2));
  });
}
