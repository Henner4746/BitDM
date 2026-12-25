// anfrage_wartet_test.dart — ob eine Kontaktanfrage noch hier liegt, weiss BitDM
// auch nach einem Neustart ohne Netz. Echter Kern, echter Relay.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/nutzer.dart';
import '../support/relay_attrappe.dart' show SpeicherImKopf;
import '../support/relay_process.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // Die Bindung antwortet sonst auf jede Netzanfrage selbst.
  HttpOverrides.global = null;
  Relay? relay;
  late Directory ordner;
  late SpeicherImKopf speicher;

  setUpAll(() async => relay = await Relay.starten());
  tearDownAll(() async => relay?.beenden());
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    ordner = Directory.systemTemp.createTempSync('bitdm-wartet');
    speicher = SpeicherImKopf();
  });
  tearDown(() {
    try {
      ordner.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  Future<AppState> starte({required bool netz}) async {
    final st = AppState(RealMessengerCore(
        secretStore: speicher,
        databasePath: '${ordner.path}/a.db',
        relayUri: netz ? relay!.uri : Uri.parse('http://127.0.0.1:1')));
    await st.boot();
    return st;
  }

  Future<void> beende(AppState st) async {
    final kern = st.core;
    st.dispose();
    await kern.dispose();
  }

  test('OHNE NETZ GESTELLT, OHNE NETZ NEU GESTARTET: sie wartet noch; einmal hinaus, '
      'wartet sie nie wieder', () async {
    final bob = Nutzer('bob', '${ordner.path}/b.db', relay!.uri);
    addTearDown(bob.aufraeumen);
    await bob.starten();
    await bob.core.createIdentity();
    await bob.core.connect();
    final id = bob.core.myId;
    bool wartet(AppState st) =>
        st.anfrageWartetAufNetz(st.kontakte.firstWhere((k) => k.id == id));

    var st = await starte(netz: false);
    await st.identitaetAnlegen();
    await st.kontaktHinzufuegen(id);
    expect(wartet(st), isTrue);
    await beende(st);

    st = await starte(netz: false);
    expect(wartet(st), isTrue, reason: 'nach dem Neustart stand wieder "gesendet" da');
    await beende(st);

    st = await starte(netz: true);
    expect(
        await Nutzer.warteBis(() => bob.kontaktEreignisse
            .any((e) => e.type == ContactEventType.incomingRequest)),
        isTrue);
    expect(wartet(st), isFalse);
    // Den Vermerk loescht erst die Antwort des Relays.
    expect(
        await Nutzer.warteBis(
            () => !(st.core as RealMessengerCore).anfrageUngesendet(id)),
        isTrue);
    await beende(st);

    st = await starte(netz: false);
    expect(wartet(st), isFalse);
    await st.entferneKontakt(id);
    await beende(st);
  });
}
