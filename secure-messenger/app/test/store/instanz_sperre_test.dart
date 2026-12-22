// instanz_sperre_test.dart — nur ein BitDM je Datenbank.
//
// GEFUNDEN im Nachttest vom 22.12.2026 (t14-linux Fund 1): zweiter Start bei
// offener App, das erste Fenster war danach tot, und was man dort schrieb, war
// ohne Meldung weg.
//
// Der ANDERE PROZESS ist hier ein echter: Python haelt dieselbe Sperre
// (fcntl unter Linux und macOS, msvcrt unter Windows). Ein zweiter Kern im
// selben Prozess bewiese nichts — die Sperre gehoert dem Prozess.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/core/store/instanz_sperre.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/texte/n_pcstart.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/python_befehl.dart';

/// Haelt die Datei argv[1], bis die Eingabe zugeht. Meldet "ja" oder "nein".
const _halter = '''
import sys
f = open(sys.argv[1], "ab")
try:
    if sys.platform == "win32":
        import msvcrt
        f.seek(0)
        msvcrt.locking(f.fileno(), msvcrt.LK_NBLCK, 1)
    else:
        import fcntl
        fcntl.lockf(f, fcntl.LOCK_EX | fcntl.LOCK_NB)
    print("ja", flush=True)
except OSError:
    print("nein", flush=True)
sys.stdin.read()
''';

void main() {
  late Directory ordner;
  late String pfad;
  final kerne = <RealMessengerCore>[];

  RealMessengerCore neuerKern([SecretStore? speicher]) {
    final k = RealMessengerCore(
      secretStore: speicher ?? InMemorySecretStore(),
      databasePath: pfad,
      relayUri: Uri.parse('http://127.0.0.1:1'),
    );
    kerne.add(k);
    return k;
  }

  /// Startet den anderen Prozess und sagt, ob ER die Sperre bekam.
  Future<(Process, bool)> andererProzess() async {
    final p = await startePython(['-c', _halter, InstanzSperre.pfadFuer(pfad)]);
    final antwort = await p.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .first;
    return (p, antwort.trim() == 'ja');
  }

  Future<void> beende(Process p) async {
    await p.stdin.close();
    await p.exitCode;
  }

  setUp(() async {
    ordner = await Directory.systemTemp.createTemp('bitdm-instanz');
    pfad = '${ordner.path}${Platform.pathSeparator}bitdm.db';
  });

  tearDown(() async {
    for (final k in kerne) {
      await k.dispose();
    }
    kerne.clear();
    try {
      await ordner.delete(recursive: true);
    } catch (_) {}
  });

  test('EIN ANDERER PROZESS HAELT SIE: der Kern oeffnet nichts und raeumt '
      'nichts weg, und nach dessen Ende geht es', () async {
    final (p, bekommen) = await andererProzess();
    expect(bekommen, isTrue);
    // Was das erste Fenster gerade entschluesselt offen hat, gehoert ihm.
    final kopie = File('${ordner.path}/anhaenge/.klar/offen.txt')
      ..createSync(recursive: true)
      ..writeAsStringSync('gehoert dem ersten Fenster');

    final speicher = InMemorySecretStore(Uint8List(16));
    final kern = neuerKern(speicher);
    await expectLater(kern.initialize(), throwsA(isA<SchonOffenException>()));
    await expectLater(kern.createIdentity(), throwsA(isA<SchonOffenException>()));
    expect(File(pfad).existsSync(), isFalse,
        reason: 'die Datenbank darf nicht einmal angelegt werden');
    expect(kopie.existsSync(), isTrue,
        reason: 'dem ersten Fenster wurde die offene Datei weggeraeumt');

    await beende(p);
    expect(await kern.initialize(), isTrue);
  });

  test('ANDERSHERUM: solange der Kern lebt, bekommt sie kein anderer — auch '
      'gesperrt nicht', () async {
    final kern = neuerKern(InMemorySecretStore(Uint8List(16)));
    await kern.initialize();
    var (p, bekommen) = await andererProzess();
    expect(bekommen, isFalse);
    await beende(p);

    await kern.lock();
    (p, bekommen) = await andererProzess();
    expect(bekommen, isFalse,
        reason: 'eine gesperrte App laeuft weiter — ein zweites Fenster ist '
            'auch dann eines zu viel');
    await beende(p);

    await kern.dispose();
    (p, bekommen) = await andererProzess();
    expect(bekommen, isTrue, reason: 'nach dem Ende muss sie frei sein');
    await beende(p);
  });

  test('im selben Prozess wird gezaehlt statt abgewiesen', () {
    expect(InstanzSperre.nimm(pfad), isTrue);
    expect(InstanzSperre.nimm(pfad), isTrue);
    InstanzSperre.gibFrei(pfad);
    InstanzSperre.gibFrei(pfad);
    InstanzSperre.gibFrei(pfad); // einmal zu oft: kein Wurf
  });

  test('laesst sich die Sperrdatei nicht anlegen, geht es ohne', () {
    expect(InstanzSperre.nimm('${ordner.path}/gibt/es/nicht/bitdm.db'), isTrue);
  });

  testWidgets('DAS ZWEITE FENSTER SAGT, WAS LOS IST — kein Onboarding, kein '
      'leeres Fenster, und Erneut versuchen geht', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final bote = tester.binding.defaultBinaryMessenger;
    bote.setMockMethodCallHandler(
        const MethodChannel('bitdm/fenster'), (_) async => true);
    addTearDown(() => bote.setMockMethodCallHandler(
        const MethodChannel('bitdm/fenster'), null));
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    try {
      final (p, bekommen) = (await tester.runAsync(andererProzess))!;
      expect(bekommen, isTrue);
      final st = AppState(neuerKern());
      addTearDown(st.dispose);

      Future<void> warte() async {
        for (var i = 0; i < 4; i++) {
          await tester.runAsync(
              () async => Future<void>.delayed(const Duration(milliseconds: 20)));
          await tester.pump(const Duration(milliseconds: 200));
        }
      }

      // Alle Groessen und Schriften: kein Ueberlauf (der liesse den Test
      // von selbst scheitern).
      for (final groesse in const [Size(360, 480), Size(1280, 720)]) {
        for (final schrift in const [1.0, 1.5, 2.0]) {
          tester.view.physicalSize = groesse;
          tester.platformDispatcher.textScaleFactorTestValue = schrift;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await tester.pumpWidget(BitApp(key: UniqueKey(), state: st));
          await warte();
          expect(find.byKey(const ValueKey('schon-offen')), findsOneWidget);
        }
      }
      tester.platformDispatcher.clearTextScaleFactorTestValue();
      expect(st.schonOffen, isTrue);
      expect(st.bereit, isFalse);
      expect(find.text(texteNPcstart['en']!['n_pcstart.offenText']!), findsOneWidget);
      expect(find.text(strings['en']!['create']!.toUpperCase()), findsNothing,
          reason: 'das Onboarding sagte, es gaebe keine Identitaet');

      await tester.runAsync(() => beende(p));
      await tester.pumpWidget(BitApp(key: UniqueKey(), state: st));
      await warte();
      expect(find.byKey(const ValueKey('schon-offen')), findsNothing);
      expect(st.schonOffen, isFalse);
      expect(st.bereit, isTrue);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
