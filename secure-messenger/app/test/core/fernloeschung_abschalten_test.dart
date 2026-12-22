// fernloeschung_abschalten_test.dart — wer die Fernloeschung abschaltet oder
// umstellt, dem wird danach nichts mehr geloescht (Nachttest vom 22.12.2026,
// g6-vertrauen Fund 3).
//
// Mit echtem Kern und echter Datenbank, damit auch der Neustart zaehlt: die
// Faelligkeit steht in der Datenbank, nicht nur im Speicher.

import 'dart:io';
import 'dart:typed_data';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/models.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:flutter/services.dart' show MethodChannel;
import 'package:flutter_test/flutter_test.dart';

/// Ueberlebt den Neustart des Kerns (InMemorySecretStore gehoert ihm allein).
class _Speicher implements SecretStore {
  Uint8List? wert;
  @override
  Future<Uint8List?> read() async => wert == null ? null : Uint8List.fromList(wert!);
  @override
  Future<void> write(Uint8List entropy) async => wert = Uint8List.fromList(entropy);
  @override
  Future<void> delete() async => wert = null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory ordner;
  late _Speicher speicher;
  late AppState st;

  Future<AppState> starte() async {
    final neu = AppState(RealMessengerCore(
      secretStore: speicher,
      databasePath: '${ordner.path}${Platform.pathSeparator}b.db',
      relayUri: Uri.parse('http://127.0.0.1:1'),
    ));
    await neu.boot();
    return neu;
  }

  Future<void> starteNeu() async {
    final kern = st.core;
    st.dispose();
    await kern.dispose();
    st = await starte();
  }

  /// Ein Countdown, der in fuenf Minuten ablaeuft — wie nach zwei Anfragen.
  Fernloeschung laufend({Duration bis = const Duration(minutes: 5)}) => Fernloeschung(
        an: true,
        schwelle: 2,
        vertraute: const ['a', 'b', 'c'],
        anfragen: {'a': DateTime.now().millisecondsSinceEpoch, 'b': DateTime.now().millisecondsSinceEpoch},
        faellig: DateTime.now().toUtc().add(bis),
      );

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    ordner = await Directory.systemTemp.createTemp('bitdm-fern-ab');
    speicher = _Speicher();
    st = await starte();
    await st.identitaetAnlegen();
    await st.core.setzeFernloeschung(laufend());
    await starteNeu();
    expect(st.fernFrist, isNotNull, reason: 'der Countdown ueberlebt den Neustart');
  });

  tearDown(() async {
    final kern = st.core;
    st.dispose();
    await kern.dispose();
    try {
      await ordner.delete(recursive: true);
    } catch (_) {}
  });

  void nichtsLaeuft() {
    expect(st.fernloeschung.faellig, isNull);
    expect(st.fernloeschung.anfragen, isEmpty);
    expect(st.fernFrist, isNull);
  }

  for (final (name, umstellen) in <(String, Fernloeschung Function(Fernloeschung))>[
    ('ABSCHALTEN', (f) => f.copyWith(an: false)),
    ('EINE PERSON WENIGER', (f) => f.copyWith(vertraute: const ['a', 'c'])),
    ('EINE ANDERE PERSON', (f) => f.copyWith(vertraute: const ['a', 'b', 'd'])),
    ('EINE HOEHERE SCHWELLE', (f) => f.copyWith(schwelle: 3)),
  ]) {
    test('$name beendet den Countdown, auch ueber einen Neustart', () async {
      await st.setzeFernloeschung(umstellen(st.fernloeschung));
      nichtsLaeuft();
      await starteNeu();
      nichtsLaeuft();
      expect(st.hatIdentitaet, isTrue);
    });
  }

  test('DIESELBE EINSTELLUNG NOCH EINMAL beendet ihn nicht', () async {
    final vorher = st.fernloeschung.faellig;
    await st.setzeFernloeschung(st.fernloeschung.copyWith(vertraute: const ['c', 'b', 'a']));
    expect(st.fernloeschung.faellig, vorher);
    expect(st.fernFrist, isNotNull);
  });

  test('ABBRECHEN geht weiter wie bisher', () async {
    await st.brichFernloeschungAb();
    nichtsLaeuft();
    expect(st.fernloeschung.an, isTrue);
    await starteNeu();
    nichtsLaeuft();
  });

  test('STAND AUS 2.2.0: abgeschaltet, aber noch faellig — auch ueberfaellig', () async {
    for (final bis in const [Duration(minutes: 5), Duration(minutes: -5)]) {
      await st.core.setzeFernloeschung(laufend(bis: bis).copyWith(an: false));
      await starteNeu();
      nichtsLaeuft();
      expect((await st.core.getFernloeschung()).faellig, isNull,
          reason: 'auch in der Datenbank weg');
      expect(st.hatIdentitaet, isTrue);
    }
  });
}
