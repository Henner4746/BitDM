// fernloeschung_frist_test.dart — wer BitDM oeffnet, waehrend eine Fernloeschung
// laeuft, hat immer volle 60 Sekunden zum Stoppen. Und niemand schiebt sie hinaus,
// ohne zu entsperren.

import 'dart:io';
import 'dart:typed_data';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/models.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _Basis implements SecretStore {
  Uint8List? inhalt = Uint8List.fromList(List.generate(16, (i) => i));
  @override
  Future<Uint8List?> read() async => inhalt;
  @override
  Future<void> write(Uint8List e) async => inhalt = e;
  @override
  Future<void> delete() async => inhalt = null;
}

const _pw = 'ein ziemlich langes Passwort 123';

/// Eine Uhr, nach der jeder Wecker viel zu spaet kam: das iPhone hielt BitDM an.
class _Angehalten extends Stopwatch {
  @override
  Duration get elapsed => const Duration(minutes: 5);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory ordner;
  late FakeMessengerCore kern;
  late AppState st;

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    ordner = Directory.systemTemp.createTempSync('bitdm-frist');
    kern = FakeMessengerCore()..simulateExistingIdentity = true;
    st = AppState(kern,
        tresor: VaultSecretStore(
            datei: vaultDateiIn(ordner.path), basis: _Basis(), jetzt: () => 1000));
  });
  tearDown(() {
    AppState.stoppuhr = Stopwatch.new;
    st.dispose();
    try {
      ordner.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  Future<void> faelligIn(Duration d) => kern.setzeFernloeschung(Fernloeschung(
      an: true, vertraute: const ['a', 'b'], faellig: DateTime.now().toUtc().add(d)));

  /// Laesst [d] vergehen und das Loeschen zu Ende laufen.
  Future<void> spaeter(WidgetTester t, Duration d) async {
    await t.pump(d);
    for (var i = 0; i < 5; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump(Duration.zero);
    }
  }

  /// Tut [was]. Der Kern der Attrappe wartet mit Weckern, deshalb laufen echte
  /// und gestellte Zeit abwechselnd weiter.
  Future<void> tu(WidgetTester t, Future<Object?> Function() was) async {
    var fertig = false;
    final lauf = was().whenComplete(() => fertig = true);
    for (var i = 0; !fertig && i < 2000; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
      await t.pump(const Duration(milliseconds: 5));
    }
    expect(fertig, isTrue);
    await lauf;
  }

  void vonVorn() {
    st.vordergrund(false);
    st.vordergrund(true);
  }

  for (final rest in const [Duration(seconds: 10), Duration(seconds: -10)]) {
    testWidgets('GEOEFFNET BEI ${rest.inSeconds} s: volle 60 Sekunden', (t) async {
      await faelligIn(rest);
      await tu(t, st.boot);
      expect(st.fernFrist!.difference(DateTime.now().toUtc()).inSeconds, greaterThan(50));
      await spaeter(t, const Duration(seconds: 50));
      expect(st.hatIdentitaet, isTrue, reason: 'keine Zeit zum Stoppen');
      expect(kern.connectionState, ConnectionState.disconnected);
      await spaeter(t, const Duration(seconds: 11));
      expect(st.hatIdentitaet, isFalse);
    });
  }

  testWidgets('ZURUECKGEHOLT zehn Sekunden vor Schluss: volle 60 Sekunden, aber nur einmal',
      (t) async {
    await faelligIn(Fernloeschung.verzug);
    await tu(t, st.boot);
    // Frueher hinsehen verlaengert nichts und verbraucht nichts.
    vonVorn();
    await spaeter(t, const Duration(minutes: 9, seconds: 45));
    vonVorn();
    await spaeter(t, const Duration(seconds: 50));
    expect(st.hatIdentitaet, isTrue, reason: 'keine Zeit zum Stoppen');
    vonVorn();
    // Auch nicht ueber ein neues Fenster, waehrend BitDM weiterlaeuft.
    await tu(t, st.boot);
    await spaeter(t, const Duration(seconds: 11));
    expect(st.hatIdentitaet, isFalse, reason: 'Weglegen und Zurueckholen hielt sie auf');
  });

  testWidgets('DAS iPHONE HIELT BitDM IN DEN LETZTEN 60 SEKUNDEN AN: der Wecker klingelt beim '
      'Aufwachen, noch bevor BitDM vorn ist. Volle 60 Sekunden, aber nur einmal', (t) async {
    await faelligIn(const Duration(seconds: 70));
    await tu(t, st.boot);
    await spaeter(t, const Duration(seconds: 5));
    AppState.stoppuhr = _Angehalten.new;
    await spaeter(t, const Duration(seconds: 6));
    st.vordergrund(false);
    await spaeter(t, const Duration(seconds: 60));
    expect(st.hatIdentitaet, isTrue, reason: 'beim Aufwachen war alles weg');
    st.vordergrund(true);
    expect(st.fernFrist!.difference(DateTime.now().toUtc()).inSeconds, greaterThan(50));
    await spaeter(t, const Duration(seconds: 50));
    expect(st.hatIdentitaet, isTrue, reason: 'keine Zeit zum Stoppen');
    await spaeter(t, const Duration(seconds: 11));
    expect(st.hatIdentitaet, isFalse);
  });

  testWidgets('DAS GERAET SCHLIEF, der Wecker mit ihm: beim Aufwachen steht nicht 0 im Balken, '
      'und nach 60 Sekunden ist Schluss', (t) async {
    await faelligIn(Fernloeschung.verzug);
    await tu(t, st.boot);
    st.vordergrund(false);
    st.fernFrist = DateTime.now().toUtc().subtract(const Duration(minutes: 3));
    st.vordergrund(true);
    expect(st.fernFrist!.difference(DateTime.now().toUtc()).inSeconds, greaterThan(50));
    await spaeter(t, const Duration(seconds: 50));
    expect(st.hatIdentitaet, isTrue, reason: 'keine Zeit zum Stoppen');
    await spaeter(t, const Duration(seconds: 11));
    expect(st.hatIdentitaet, isFalse);
  });

  testWidgets('NACH DEM ABBRUCH LOESCHT NICHTS MEHR, auch wenn man dabei die App wechselt',
      (t) async {
    await faelligIn(const Duration(seconds: 62));
    await tu(t, st.boot);
    await spaeter(t, const Duration(seconds: 5));
    await tu(t, () {
      final lauf = st.brichFernloeschungAb();
      vonVorn();
      return lauf;
    });
    await spaeter(t, const Duration(minutes: 11));
    expect(st.hatIdentitaet, isTrue);
  });

  group('GESPERRT', () {
    Future<void> zu(WidgetTester t) async {
      await tu(t, st.boot);
      await tu(t, () => st.fuegePasswortHinzu(_pw));
      await faelligIn(Fernloeschung.verzug);
      await tu(t, st.sperreWieder);
      await tu(t, () => st.entsperreMitPasswort(_pw));
      expect(st.fernFrist, isNotNull);
      await tu(t, st.sperreWieder);
      expect(st.gesperrt, isTrue);
    }

    testWidgets('OHNE ZU ENTSPERREN laesst sie sich nicht hinausschieben', (t) async {
      await zu(t);
      // Alle fuenf Sekunden nach vorn holen, dazu ein falsches Passwort.
      await spaeter(t, const Duration(minutes: 9));
      for (var i = 0; i < 11; i++) {
        vonVorn();
        await spaeter(t, const Duration(seconds: 5));
      }
      await tu(t, () async {
        try {
          return await st.entsperreMitPasswort('falsch falsch falsch');
        } on Object {
          return false;
        }
      });
      expect(st.gesperrt, isTrue, reason: 'Voraussetzung');
      for (var i = 0; i < 14; i++) {
        vonVorn();
        await spaeter(t, const Duration(seconds: 5));
      }
      expect(st.hatIdentitaet, isFalse, reason: 'der Sperrbildschirm hielt sie auf');
    });

    testWidgets('ENTSPERRT zehn Sekunden vor Schluss: volle 60 Sekunden', (t) async {
      await zu(t);
      await spaeter(t, const Duration(minutes: 9, seconds: 45));
      vonVorn();
      await faelligIn(const Duration(seconds: 5));
      await tu(t, () => st.entsperreMitPasswort(_pw));
      expect(st.gesperrt, isFalse);
      await spaeter(t, const Duration(seconds: 50));
      expect(st.hatIdentitaet, isTrue, reason: 'keine Zeit zum Stoppen');
      await spaeter(t, const Duration(seconds: 11));
      expect(st.hatIdentitaet, isFalse);
    });
  });

  testWidgets('UHR UM TAGE ZURUECKGESTELLT: hoechstens der Countdown noch einmal, und der '
      'faengt beim naechsten Start nicht wieder an', (t) async {
    await faelligIn(const Duration(days: 3));
    await tu(t, st.boot);
    final frist = st.fernFrist!;
    expect(frist.difference(DateTime.now().toUtc()), lessThanOrEqualTo(Fernloeschung.verzug));
    expect((await kern.getFernloeschung()).faellig, frist);
    await spaeter(t, const Duration(minutes: 10, seconds: 1));
    expect(st.hatIdentitaet, isFalse);
  });
}
