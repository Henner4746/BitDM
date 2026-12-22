// alte_daten_im_browser_test.dart — "ich konnte nicht nachsehen" ist im Browser
// kein "hier liegt nichts" (Gegenpruefung vom 22.12.2026).
//
// Der Kern fragt dort IndexedDB, ob eine alte Datenbank daliegt. Klemmte das
// beim Druck auf "Identitaet erstellen", galt es als leer, und die Datenbank
// einer frueheren Identitaet war ohne Rueckfrage weg.
//
// Echter Kern, echte Datenbank, kein Netz; nur die Antwort von IndexedDB ist
// gestellt ([RealMessengerCore.indexedDbFuerTests]).

import 'dart:async';
import 'dart:io';

import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory ordner;
  late String pfad;

  RealMessengerCore neuerKern() => RealMessengerCore(
        secretStore: InMemorySecretStore(),
        databasePath: pfad,
        relayUri: Uri.parse('http://127.0.0.1:1'),
      );

  setUp(() {
    ordner = Directory.systemTemp.createTempSync('bitdm-idb');
    pfad = '${ordner.path}${Platform.pathSeparator}b.db';
  });

  tearDown(() {
    try {
      ordner.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  group('IndexedDB klemmt', () {
    late List<String> alteWoerter;
    late String alteAdresse;
    late RealMessengerCore kern;
    var klemmt = true;

    setUp(() async {
      final vorher = neuerKern();
      await vorher.initialize();
      alteWoerter = await vorher.createIdentity();
      alteAdresse = vorher.myId;
      await vorher.dispose();
      klemmt = true;
      kern = neuerKern()
        ..indexedDbFuerTests = () async {
          if (klemmt) throw StateError('IndexedDB antwortet nicht');
          return File(pfad).existsSync();
        };
      expect(await kern.initialize(), isFalse, reason: 'die Startseite steht trotzdem');
    });

    tearDown(() => kern.dispose());

    Future<void> nochDa() async {
      klemmt = false;
      expect(await kern.restoreIdentity(alteWoerter), alteAdresse);
    }

    test('ANLEGEN scheitert, statt die alte Datenbank zu loeschen', () async {
      await expectLater(kern.createIdentity(), throwsStateError);
      expect(kern.hasIdentity, isFalse);
      await nochDa();
    });

    test('... und fragt beim naechsten Druck, sobald es wieder geht', () async {
      klemmt = false;
      await expectLater(kern.createIdentity(), throwsA(isA<AlteDatenException>()));
      await nochDa();
    });

    test('WIEDERHERSTELLEN mit anderen Woertern ebenso', () async {
      final fremd = Bip39.generate();
      await expectLater(kern.restoreIdentity(fremd), throwsStateError);
      klemmt = false;
      await expectLater(kern.restoreIdentity(fremd), throwsA(isA<AlteDatenException>()));
      await nochDa();
    });
  });

  testWidgets('antwortet IndexedDB gar nicht, kommt die Startseite trotzdem', (tester) async {
    final kern = neuerKern()..indexedDbFuerTests = () => Completer<bool>().future;
    bool? da;
    unawaited(kern.initialize().then((v) => da = v));
    await tester.pump(const Duration(seconds: 11));
    expect(da, isFalse);
    await tester.runAsync(kern.dispose);
  });
}
