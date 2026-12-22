// abmelden_beim_loeschen_test.dart — "Alles loeschen" sagt dem Relay Bescheid.
//
// Bis 22.12.2026 blieben Schluessel, wartende Post und die Anstoss-Adresse
// eines geloeschten Geraets dreissig Tage beim Relay liegen, und Freunde
// schickten weiter an ein Geraet, das es nicht mehr gibt. Das Loeschen selbst
// darf davon nie aufgehalten werden.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/nutzer.dart';
import '../support/python_befehl.dart';
import '../support/relay_attrappe.dart';
import '../support/relay_process.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Die Testumgebung von Flutter beantwortet jede Anfrage mit 400; der letzte
  // Fall spricht mit einem echten Relay.
  HttpOverrides.global = null;
  late Directory ordner;

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    ordner = Directory.systemTemp.createTempSync('bitdm_abschied');
  });
  tearDown(() {
    try {
      ordner.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  group('Ohne Relay', () {
    late Relaylage lage;
    late RealMessengerCore kern;
    late AppState st;

    setUp(() async {
      lage = Relaylage();
      kern = RealMessengerCore(
        secretStore: SpeicherImKopf(),
        databasePath: '${ordner.path}${Platform.pathSeparator}t.db',
        relayUri: Uri.parse('http://127.0.0.1:1'),
        relayFactory: (uri, id) {
          final r = RelayAttrappe(id, lage);
          lage.gebaut.add(r);
          return r;
        },
      );
      st = AppState(kern)..updateBenachrichtigen = false;
      await st.boot();
      await st.identitaetAnlegen();
      final ende = DateTime.now().add(const Duration(seconds: 5));
      while (st.verbindung != ConnectionState.online &&
          DateTime.now().isBefore(ende)) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(st.verbindung, ConnectionState.online);
    });

    tearDown(() => st.dispose());

    test('DER NUTZER LOESCHT: das Geraet meldet sich ab', () async {
      await st.allesLoeschen(abmelden: true);
      expect(lage.abgemeldet, 1);
      expect(st.hatIdentitaet, isFalse);
      expect(lage.gebaut.every((r) => !r.verbunden), isTrue,
          reason: 'die Verbindung blieb offen');
    });

    test('EIN RELAY, DER NIE ANTWORTET, haelt das Loeschen nicht auf', () async {
      lage.kenntAbmelden = false;
      final uhr = Stopwatch()..start();
      await st.allesLoeschen(abmelden: true);
      expect(uhr.elapsed, lessThan(const Duration(milliseconds: 1500)));
      expect(lage.abgemeldet, 1);
      expect(File('${ordner.path}${Platform.pathSeparator}t.db').existsSync(),
          isFalse);
      // Und danach geht auch die Leitung zu.
      await Future<void>.delayed(const Duration(milliseconds: 2300));
      expect(lage.gebaut.every((r) => !r.verbunden), isTrue);
    });

    test('PANIK-WEG UND FERNLOESCHUNG fragen niemanden', () async {
      await st.allesLoeschen();
      expect(lage.abgemeldet, 0);
      expect(st.hatIdentitaet, isFalse);
    });

    test('OHNE VERBINDUNG geht es genauso', () async {
      await kern.disconnect();
      await st.allesLoeschen(abmelden: true);
      expect(lage.abgemeldet, 0);
      expect(st.hatIdentitaet, isFalse);
    });
  });

  test('AM ECHTEN RELAY: Schluessel und Post sind sofort weg', () async {
    final relay = await Relay.starten();
    if (relay == null) return;
    addTearDown(relay.beenden);
    final alice = Nutzer('alice', '${ordner.path}/alice.db', relay.uri);
    addTearDown(alice.aufraeumen);
    await alice.starten();
    await alice.core.createIdentity();
    await alice.core.connect();
    expect(
        await Nutzer.warteBis(
            () => alice.core.connectionState == ConnectionState.online),
        isTrue);
    final ich = alice.core.myId;

    Future<String> zeilen() async {
      final r = await fuehrePythonAus([
        '-c',
        'import sqlite3,sys; c=sqlite3.connect(sys.argv[1]); '
            'print(c.execute("SELECT (SELECT COUNT(*) FROM identities WHERE '
            'user_id=?1) + (SELECT COUNT(*) FROM one_time_prekeys WHERE '
            'user_id=?1)", (sys.argv[2],)).fetchone()[0])',
        '${relay.datenverzeichnis.path}/relay.db'.replaceAll('\\', '/'),
        ich,
      ]);
      expect(r.exitCode, 0, reason: '${r.stderr}');
      return (r.stdout as String).trim();
    }

    expect(await zeilen(), isNot('0'), reason: 'ohne Eintrag misst der Fall nichts');
    alice.core.verabschiedeVomRelay();
    await alice.core.wipeEverything();
    var rest = '';
    for (var i = 0; i < 20 && rest != '0'; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      rest = await zeilen();
    }
    expect(rest, '0', reason: 'der Relay kennt das geloeschte Geraet noch');
  }, timeout: const Timeout(Duration(minutes: 2)));
}
