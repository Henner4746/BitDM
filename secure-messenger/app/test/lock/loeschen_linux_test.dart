// loeschen_linux_test.dart — "Alles loeschen", Panik-Wort und Fernloeschung mit
// dem Schluesselbund unter Linux, und was der naechste Start davon zu Ende
// bringt.
//
// Beide Kanaele sind nachgebaut: der des Pakets (ein Eintrag mit allen Werten als
// JSON, wie in flutter_secure_storage_linux) und "bitdm/schluesselbund" aus
// linux/runner/schluesselbund.cc. Am Schreibtisch gegen gnome-keyring prueft
// tools/linux_loeschen_lauf.sh.

import 'dart:async';
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/lock/fach_ablage.dart' show restVermerk;
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/core/wallet/adresse.dart';
import 'package:bitdm/core/wallet/wallet_ablage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _paket = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
const _eigener = MethodChannel('bitdm/schluesselbund');

const _pw = 'ein ziemlich langes Passwort 123';
const _panik = 'weg damit';

/// Der Schluesselbund: null heisst, es gibt keinen Eintrag von BitDM.
class _Bund {
  Map<String, String>? eintrag;
  bool gesperrt = false;

  /// Antwortet er gar nicht?
  bool stumm = false;

  /// Bis hierhin. Danach laeuft die Reihe der Zugriffe fuer den naechsten Test weiter.
  final ende = Completer<Object?>();

  /// Jeder Aufruf: 'paket:METHODE' oder 'eigen:still' und 'eigen:laut'.
  final rufe = <String>[];

  Future<Object?> paket(MethodCall c) async {
    rufe.add('paket:${c.method}');
    if (stumm) return ende.future;
    if (gesperrt) throw PlatformException(code: 'KeyringLocked');
    final a = (c.arguments as Map).cast<String, Object?>();
    final key = a['key'] as String?;
    switch (c.method) {
      case 'read':
        return eintrag?[key];
      case 'readAll':
        return {...?eintrag};
      case 'write':
        (eintrag ??= {})[key!] = a['value']! as String;
      case 'delete':
        // Das Paket schreibt den Rest zurueck, auch einen leeren.
        eintrag?.remove(key);
    }
    return null;
  }

  Future<Object?> eigen(MethodCall c) async {
    rufe.add((c.arguments as Map)['still'] == true ? 'eigen:still' : 'eigen:laut');
    if (stumm) return ende.future;
    if (gesperrt) return false;
    eintrag = null;
    return true;
  }
}

/// Sagt zum Loeschen immer nein, laesst aber lesen und schreiben. So kann der
/// Mac nach einem Update sein.
class _NurKeinLoeschen implements SecretStore {
  Uint8List? inhalt;
  bool stumm = false;
  @override
  Future<Uint8List?> read() async => inhalt;
  @override
  Future<void> write(Uint8List e) async => inhalt = Uint8List.fromList(e);
  @override
  Future<void> delete() =>
      stumm ? Completer<void>().future : Future.error(PlatformException(code: '-25244'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory ordner;
  late File db;
  late _Bund bund;
  final offen = <AppState>[];

  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    ordner = Directory.systemTemp.createTempSync('bitdm_linux');
    db = File('${ordner.path}/t.db');
    bund = _Bund();
    bote
      ..setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true)
      ..setMockMethodCallHandler(_paket, (c) => bund.paket(c))
      ..setMockMethodCallHandler(_eigener, (c) => bund.eigen(c));
  });
  tearDown(() async {
    for (final st in offen) {
      st.dispose();
    }
    offen.clear();
    bund.ende.complete(false);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    for (final k in const [MethodChannel('bitdm/fenster'), _paket, _eigener]) {
      bote.setMockMethodCallHandler(k, null);
    }
    debugDefaultTargetPlatformOverride = null;
    try {
      ordner.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  /// BitDM wie in main.dart, bis zum Aufruf von [AppState.boot].
  Future<(AppState, RealMessengerCore)> starte({SecretStore? basis}) async {
    final tresor = VaultSecretStore(
        datei: vaultDateiIn(ordner.path),
        basis: basis ?? DeviceSecretStore(),
        jetzt: () => 1);
    final kern = RealMessengerCore(
        secretStore: tresor,
        databasePath: db.path,
        relayUri: Uri.parse('http://127.0.0.1:1'));
    final st = AppState(kern, tresor: tresor)
      ..anzeigeAblage = AnzeigeMerker.ablageIn(ordner.path)
      ..loeschPausen = const [Duration(milliseconds: 100)];
    offen.add(st);
    await st.ladeAnzeige();
    await st.boot();
    return (st, kern);
  }

  Future<void> beende((AppState, RealMessengerCore) app) async {
    offen.remove(app.$1);
    app.$1.dispose();
    await app.$2.dispose();
  }

  /// Eine Identitaet mit Wallet, Nachricht und Anhang, mit [sperre] auch
  /// App-Passwort, Panik-Wort und deutscher Sprache.
  Future<(AppState, RealMessengerCore)> eingerichtet(
      {bool sperre = true, SecretStore? basis}) async {
    final app = await starte(basis: basis);
    final (st, kern) = app;
    await st.identitaetAnlegen();
    if (basis != null) st.walletAblage = SpeicherWalletAblage();
    await st.legeWalletAn(BitcoinNetz.regtest);
    await kern.sendMessage(await st.notizenOeffnen(), 'geheime Notiz');
    File('${ordner.path}/anhaenge/a').createSync(recursive: true);
    if (sperre) {
      await st.fuegePasswortHinzu(_pw);
      expect(await st.bestaetigeMitPasswort(_pw), isTrue);
      await st.setzePanikPasswort(_panik);
      await st.setzeEinstellungen(st.einstellungen.copyWith(sprache: 'de'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(AnzeigeMerker.ablageIn(ordner.path).existiert(), isTrue);
    }
    bund.rufe.clear();
    return app;
  }

  /// Was noch auf der Platte liegt, ohne die Sperrdatei gegen ein zweites BitDM.
  List<String> reste() => ordner
      .listSync(recursive: true)
      .whereType<File>()
      .map((f) => f.uri.pathSegments.last)
      .where((p) => !p.endsWith('.sperre'))
      .toList();
  final vermerk = matches(RegExp(r'^rest-[0-9a-f]{8}$'));

  /// Alles, was gerade im Ordner liegt, um es spaeter zurueckzulegen: so sieht
  /// es aus, wenn BitDM mitten im Loeschen beendet wird.
  Map<String, Uint8List> kopie() => {
        for (final f in ordner.listSync(recursive: true).whereType<File>())
          if (!f.path.endsWith('.sperre')) f.path: f.readAsBytesSync()
      };

  void wieNeu(AppState st) {
    expect(st.bereit, isTrue);
    expect(st.hatIdentitaet, isFalse);
    expect(st.gesperrt, isFalse);
    expect(st.schluesselspeicherZu, isFalse);
    expect(st.alteDaten, isFalse, reason: 'die Startseite spraeche von alten Nachrichten');
    expect(st.faktoren, isEmpty);
    expect(st.anzeigeSprache, isNull, reason: 'die Sprache von vorher');
  }

  group('PANIK-WORT', () {
    for (final gesperrt in [true, false]) {
      test('AUCH WAEHREND DES LOESCHENS steht nie da, dass hier etwas liegt '
          '(${gesperrt ? 'am Sperrbildschirm' : 'offen'})', () async {
        var app = await eingerichtet();
        if (gesperrt) {
          await beende(app);
          app = await starte();
        }
        final (st, _) = app;
        expect(st.gesperrt, gesperrt);
        final gemeldet = <bool>[];
        st.addListener(() {
          if (!st.hatIdentitaet && !st.gesperrt) gemeldet.add(st.alteDaten);
        });
        gesperrt ? await st.entsperreMitPasswort(_panik) : await st.bestaetigeMitPasswort(_panik);
        expect(gemeldet, isNotEmpty);
        expect(gemeldet, everyElement(isFalse));
        wieNeu(st);
      });
    }

    test('Schluesselbund offen: alles weg, auch der ganze Eintrag', () async {
      final (st, _) = await eingerichtet();
      expect(bund.eintrag, isNotNull, reason: 'Voraussetzung: die Wallet steht darin');
      expect(await st.bestaetigeMitPasswort(_panik), isFalse);
      wieNeu(st);
      expect(bund.eintrag, isNull);
      expect(reste(), isEmpty);
    });

    test('GESPERRT: keine Nachfrage, alles andere ist weg, und der Eintrag geht, '
        'sobald er offen ist', () async {
      final (st, _) = await eingerichtet();
      bund.gesperrt = true;
      expect(await st.bestaetigeMitPasswort(_panik), isFalse);
      wieNeu(st);
      expect(reste(), [vermerk]);
      // Das Paket fragte bei jedem Aufruf nach, und "laut" auch.
      expect(bund.rufe, everyElement('eigen:still'));
      expect(bund.rufe, isNotEmpty);

      await Future<void>.delayed(const Duration(milliseconds: 450));
      expect(bund.rufe.length, greaterThan(2), reason: 'er versucht es weiter');
      expect(bund.rufe, everyElement('eigen:still'));
      bund.gesperrt = false;
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(bund.eintrag, isNull);
      expect(reste(), isEmpty);
    });

    test('ANTWORTET ER NICHT: trotzdem gleich wie frisch installiert', () async {
      final (st, _) = await eingerichtet();
      bund.stumm = true;
      final uhr = Stopwatch()..start();
      final lauf = st.bestaetigeMitPasswort(_panik);
      while (reste().any((p) => !p.startsWith('rest-'))) {
        expect(uhr.elapsed, lessThan(const Duration(seconds: 20)), reason: '${reste()}');
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      final weg = uhr.elapsed;
      await lauf;
      wieNeu(st);
      expect(uhr.elapsed - weg, lessThan(const Duration(milliseconds: 1500)),
          reason: 'auf den Schluesselbund gewartet');
      expect(bund.rufe, everyElement('eigen:still'));
    });
  });

  test('FERNLOESCHUNG bei gesperrtem Schluesselbund: auch ohne Nachfrage', () async {
    final app = await eingerichtet(sperre: false);
    final (st, kern) = app;
    await kern.setzeFernloeschung(Fernloeschung(
        an: true, faellig: DateTime.now().toUtc().add(const Duration(milliseconds: 500))));
    await beende(app);
    // Nach dem Oeffnen bleiben volle 60 Sekunden, hier auf eine halbe gekuerzt.
    final (neu, _) = await runZoned(starte,
        zoneSpecification: ZoneSpecification(
            createTimer: (_, eltern, zone, dauer, f) => eltern.createTimer(
                zone,
                dauer == AppState.fernNachfrist ? const Duration(milliseconds: 500) : dauer,
                f)));
    expect(neu.hatIdentitaet, isTrue);
    expect(st, isNot(neu));
    await Future<void>.delayed(const Duration(milliseconds: 200));
    bund
      ..rufe.clear()
      ..gesperrt = true;
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    wieNeu(neu);
    expect(bund.rufe, everyElement('eigen:still'));
    expect(reste(), [vermerk]);
  });

  group('DER NAECHSTE START bringt es still zu Ende', () {
    for (final gesperrt in [false, true]) {
      test('beendet, bevor eine Datei weg war (Schluesselbund '
          '${gesperrt ? 'gesperrt' : 'offen'})', () async {
        final app = await eingerichtet();
        final vorher = kopie();
        bund.gesperrt = true;
        await app.$1.bestaetigeMitPasswort(_panik);
        await beende(app);
        vorher.forEach((pfad, inhalt) => File(pfad)
          ..createSync(recursive: true)
          ..writeAsBytesSync(inhalt));
        bund
          ..gesperrt = gesperrt
          ..rufe.clear();

        final (st, _) = await starte();
        wieNeu(st);
        // Offen darf BitDM danach lesen, wie bei jedem ersten Start.
        if (gesperrt) expect(bund.rufe, everyElement('eigen:still'));
        expect(reste(), gesperrt ? [vermerk] : isEmpty);
        expect(bund.eintrag, gesperrt ? isNotNull : isNull);
        bund.gesperrt = false;
        await Future<void>.delayed(const Duration(milliseconds: 300));
        expect(bund.eintrag, isNull);
        expect(reste(), isEmpty);
      });
    }

    test('ohne App-Sperre, Schluesselbund noch gesperrt: die alte Identitaet '
        'kommt nicht wieder, auch nicht nach dem Entsperren', () async {
      final app = await eingerichtet(sperre: false);
      bund.gesperrt = true;
      await expectLater(app.$1.allesLoeschen(), throwsA(anything));
      await beende(app);
      final (st, _) = await starte();
      wieNeu(st);
      bund.gesperrt = false;
      final woerter = await st.core.createIdentity();
      expect(woerter, hasLength(12));
      expect(bund.eintrag!.keys, ['bitdm_identity_entropy_v1'],
          reason: 'die alte Wallet steht noch da');
      expect(reste().where((p) => p.startsWith('rest-')), isEmpty);
    });
  });

  test('NACH EINER ABMELDUNG fragt BitDM nicht endlos weiter', () async {
    // Dort bleibt die Wallet, es geht also ueber das Paket, und das fragt nach.
    final app = await eingerichtet(sperre: false);
    bund.gesperrt = true;
    await beende(app);
    restVermerk(db).writeAsBytesSync(db.readAsBytesSync().sublist(0, 16));
    bund.rufe.clear();
    final (st, _) = await starte();
    expect(st.hatIdentitaet, isFalse);
    expect(db.existsSync(), isTrue, reason: 'die Datenbank bleibt nach einer Abmeldung');
    final rufe = bund.rufe.length;
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(bund.rufe, hasLength(rufe));
  });

  group('SPEICHER, DER DAS LOESCHEN IMMER VERWEIGERT', () {
    setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.macOS);

    test('Start wie frisch installiert, neu anlegen geht, und die neue bleibt',
        () async {
      final speicher = _NurKeinLoeschen();
      final app = await eingerichtet(sperre: false, basis: speicher);
      final alt = speicher.inhalt;
      await expectLater(app.$1.allesLoeschen(), throwsA(anything));
      await beende(app);
      expect(speicher.inhalt, alt);

      final zweite = await starte(basis: speicher);
      wieNeu(zweite.$1);
      await zweite.$1.identitaetAnlegen();
      final adresse = zweite.$2.myId;
      expect(speicher.inhalt, isNot(alt));
      expect(reste().where((p) => p.startsWith('rest-')), isEmpty);
      await beende(zweite);

      final (st, kern) = await starte(basis: speicher);
      expect(st.hatIdentitaet, isTrue);
      expect(kern.myId, adresse);
    });

    test('mit den Woertern zurueck geht es auch', () async {
      final speicher = _NurKeinLoeschen();
      final app = await eingerichtet(sperre: false, basis: speicher);
      final woerter = await app.$2.getRecoveryPhrase();
      final adresse = app.$2.myId;
      await expectLater(app.$1.allesLoeschen(), throwsA(anything));
      await beende(app);
      final (_, kern) = await starte(basis: speicher);
      expect(await kern.restoreIdentity(woerter), adresse);
    });

    test('antwortet er gar nicht, wartet der Start nicht darauf', () async {
      final speicher = _NurKeinLoeschen();
      final app = await eingerichtet(sperre: false, basis: speicher);
      await expectLater(app.$1.allesLoeschen(), throwsA(anything));
      await beende(app);
      speicher.stumm = true;
      final (st, _) = await starte(basis: speicher).timeout(const Duration(seconds: 6));
      wieNeu(st);
    });
  });

  group('KEIN LEERER EINTRAG', () {
    test('nach dem letzten Wert geht der Eintrag mit', () async {
      await DeviceSecretStore().write(Uint8List(16));
      await GeraeteWalletAblage().schreibe('geld');
      await DeviceSecretStore().delete();
      expect(bund.eintrag, {'bitdm_wallet_v1': 'geld'});
      await GeraeteWalletAblage().loesche();
      expect(bund.eintrag, isNull);
    });

    test('ein Schreiben gleich danach geht nicht verloren', () async {
      await DeviceSecretStore().write(Uint8List(16));
      await (DeviceSecretStore().delete(), GeraeteWalletAblage().schreibe('geld')).wait;
      expect(bund.eintrag, {'bitdm_wallet_v1': 'geld'});
    });

    test('"Alles loeschen" nimmt ihn mit', () async {
      final (st, _) = await eingerichtet(sperre: false);
      await st.allesLoeschen();
      expect(bund.eintrag, isNull);
      expect(reste(), isEmpty);
    });
  });
}
