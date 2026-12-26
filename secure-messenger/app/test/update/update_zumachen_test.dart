// update_zumachen_test.dart — vor dem Neustart ist alles zu, und nichts geht verloren.
//
// Mit dem ECHTEN Kern und einer echten Datenbank: die neue Fassung oeffnet sie gleich darauf in
// einem anderen Prozess. Haelt die alte dann noch die Sperrdatei, wiese die neue sich selbst ab.

import 'dart:convert';
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/core/store/instanz_sperre.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/python_befehl.dart';

/// Nimmt die Sperrdatei argv[1] und sagt "ja" oder "nein".
const _nimm = '''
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
''';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory ordner;
  late String pfad;
  final speicher = InMemorySecretStore(Uint8List.fromList(List.generate(16, (i) => i)));

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    ordner = Directory.systemTemp.createTempSync('bitdm-zu');
    pfad = '${ordner.path}${Platform.pathSeparator}bitdm.db';
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    try {
      ordner.deleteSync(recursive: true);
    } on FileSystemException {
      // Unter Windows haelt sie vielleicht noch jemand.
    }
  });

  RealMessengerCore kern() => RealMessengerCore(
      secretStore: speicher, databasePath: pfad, relayUri: Uri.parse('http://127.0.0.1:1'));

  Future<String> andererProzess() async {
    final p = await startePython(['-c', _nimm, InstanzSperre.pfadFuer(pfad)]);
    final antwort = await p.stdout.transform(utf8.decoder).join();
    await p.exitCode;
    return antwort.trim();
  }

  test('DER ANGEFANGENE TEXT IST GESICHERT, DIE DATENBANK ZU UND DIE SPERRDATEI FREI', () async {
    final st = AppState(kern());
    await st.boot();
    expect(st.hatIdentitaet, isTrue);
    final ich = st.meineAdresse;
    expect(await andererProzess(), 'nein', reason: 'solange BitDM laeuft');

    // Ohne auf das Schreiben zu warten, wie beim Tippen.
    const Entwurf entwurf = (text: 'halb fertig', antwortAuf: null);
    st.merkeEntwurf(ich, entwurf);
    await st.schliesseFuerUpdate();

    expect(await andererProzess(), 'ja', reason: 'die neue Fassung kaeme sonst nicht hinein');
    // Nichts vom Schreiben laeuft noch nach.
    expect(File('$pfad-wal').existsSync() && File('$pfad-wal').lengthSync() > 0, isFalse);

    final neu = kern();
    addTearDown(neu.dispose);
    expect(await neu.initialize(), isTrue);
    expect((await neu.getEntwuerfe())[ich]?.text, 'halb fertig');
  });

  test('EIN SCHRITT SCHEITERT: die anderen laufen trotzdem, und es kommt zurueck', () async {
    final k = _Stoerrisch(secretStore: speicher, databasePath: pfad);
    final st = AppState(k);
    await st.boot();
    await st.schliesseFuerUpdate();
    expect(k.entsorgt, isTrue);
  });
}

class _Stoerrisch extends RealMessengerCore {
  _Stoerrisch({required super.secretStore, required super.databasePath})
      : super(relayUri: Uri.parse('http://127.0.0.1:1'));
  var entsorgt = false;
  @override
  Future<void> lock() async => throw StateError('geht nicht');
  @override
  Future<void> dispose() async {
    entsorgt = true;
    await super.dispose();
  }
}
