// loeschen_schluesselbund_test.dart — "Alles loeschen", Panik-Wort und
// Fernloeschung, wenn der Schluesselbund nicht antwortet oder nein sagt.
//
// Am Mac kann er nach dem Passwort fragen. Bis jemand antwortet, duerfen weder
// Datenbank noch Wallet noch der offene Chat stehen bleiben, und nach einem
// Nein auch nicht.

import 'dart:async';
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/nah/nahbereich.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/core/wallet/adresse.dart';
import 'package:bitdm/core/wallet/wallet_ablage.dart';
import 'package:bitdm/core/push.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/funk_attrappe.dart';
import '../support/relay_attrappe.dart';

/// Der Schluesselbund. [vorher] laeuft vor jedem Loeschen.
class _Bund implements SecretStore {
  Uint8List? inhalt;
  Future<void> Function()? vorher;
  int versuche = 0;

  @override
  Future<Uint8List?> read() async => inhalt;
  @override
  Future<void> write(Uint8List e) async => inhalt = e;
  @override
  Future<void> delete() async {
    versuche++;
    await vorher?.call();
    inhalt = null;
  }
}

class _Nah extends Nahbereich {
  _Nah() : super(funk: FunkAttrappe());
  Future<void> Function() beimHalt = () async {};
  @override
  Future<void> halt() => beimHalt();
}

/// Ein Vermerk, den ein anderes Programm festhaelt, solange [fest] gilt.
class _Festgehalten implements File {
  _Festgehalten(this._datei, this._fest);
  final File _datei;
  final bool Function() _fest;

  void _pruefe() {
    if (_fest()) throw FileSystemException('in Benutzung', path);
  }

  @override
  String get path => _datei.path;
  @override
  Uri get uri => _datei.uri;
  @override
  bool existsSync() => _datei.existsSync();
  @override
  Uint8List readAsBytesSync() => _datei.readAsBytesSync();
  @override
  void deleteSync({bool recursive = false}) {
    _pruefe();
    _datei.deleteSync();
  }

  @override
  void writeAsBytesSync(List<int> bytes,
      {FileMode mode = FileMode.write, bool flush = false}) {
    _pruefe();
    _datei.writeAsBytesSync(bytes, mode: mode, flush: flush);
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

base class _Dateien extends IOOverrides {
  bool fest = false;
  @override
  File createFile(String path) {
    final f = super.createFile(path);
    return path.contains('rest-') ? _Festgehalten(f, () => fest) : f;
  }
}

class _Push extends PushAnbindung {
  _Push() : super(beiEndpunkt: (_) {}, beiAnstoss: () {}, beiAbmeldung: () {});
  int abgemeldet = 0;
  @override
  Future<void> starte() async {}
  @override
  Future<void> melde_ab() async => abgemeldet++;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pw = 'ein ziemlich langes Passwort 123';
  const panik = 'weg damit';
  late Directory ordner;
  late File db;
  late _Bund bund;
  late _Nah nah;
  late RealMessengerCore kern;
  late AppState st;

  RealMessengerCore bau(SecretStore speicher) => RealMessengerCore(
      secretStore: speicher,
      databasePath: db.path,
      relayUri: Uri.parse('http://127.0.0.1:1'),
      nahFactory: () => nah);

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    ordner = Directory.systemTemp.createTempSync('bitdm_loeschen');
    db = File('${ordner.path}/t.db');
    bund = _Bund();
    nah = _Nah();
  });
  tearDown(() async {
    nah.beimHalt = () async {};
    st.dispose();
    try {
      ordner.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows gibt Handles verzoegert frei.
    }
  });

  /// Eine Identitaet mit Wallet, und der Chat mit sich selbst ist offen.
  Future<void> auf({bool sperre = false}) async {
    final tresor =
        VaultSecretStore(datei: vaultDateiIn(ordner.path), basis: bund, jetzt: () => 1);
    kern = bau(tresor);
    st = AppState(kern, tresor: tresor)
      ..walletAblage = SpeicherWalletAblage()
      ..loeschPausen = const [Duration(milliseconds: 50), Duration(milliseconds: 50)];
    await st.boot();
    await st.identitaetAnlegen();
    if (sperre) {
      await st.fuegePasswortHinzu(pw);
      expect(await st.bestaetigeMitPasswort(pw), isTrue);
      await st.setzePanikPasswort(panik);
    }
    await st.legeWalletAn(BitcoinNetz.regtest);
    final notizen = await st.notizenOeffnen();
    await kern.sendMessage(notizen, 'geheime Notiz');
    await st.unterhaltungOeffnen(kern.myId);
    expect(st.verlaeufe.values.expand((v) => v), isNotEmpty);
    expect(st.walletWoerter, isNotNull);
  }

  /// Was noch auf der Platte liegt, ohne die Sperrdatei gegen ein zweites BitDM.
  Iterable<String> reste() => ordner
      .listSync(recursive: true)
      .whereType<File>()
      .map((f) => f.path)
      .where((p) => !p.endsWith('.sperre'));

  void nichtsMehrImSpeicher() {
    expect(() => kern.datenbankFuerTest, throwsA(anything), reason: 'Datenbank offen');
    expect(st.wallet, isNull, reason: 'Wallet im Speicher');
    expect(st.verlaeufe, isEmpty, reason: 'Chat im Klartext');
    expect(st.kontakte, isEmpty);
    expect(st.hatIdentitaet, isFalse);
  }

  for (final sperre in [false, true]) {
    test('ANTWORTET ER NICHT, ist trotzdem gleich alles zu, und die Dateien gehen '
        '(App-Passwort: $sperre)', () async {
      await auf(sperre: sperre);
      final antwort = Completer<void>();
      bund.vorher = () => antwort.future;
      final lauf = st.allesLoeschen();
      nichtsMehrImSpeicher();
      await Future<void>.delayed(const Duration(milliseconds: 2500));
      expect(db.existsSync(), isFalse, reason: 'die Dateien warten hoechstens zwei Sekunden');
      nichtsMehrImSpeicher();
      antwort.complete();
      await lauf;
      expect(bund.inhalt, isNull);
      expect(reste(), isEmpty);
      nichtsMehrImSpeicher();
    });
  }

  test('antwortet er nie, gilt das Loeschen nicht als fertig', () async {
    await auf();
    bund.vorher = () => Completer<void>().future;
    kern
      ..schluesselFrist = const Duration(milliseconds: 100)
      ..schluesselGeduld = const Duration(milliseconds: 200);
    await expectLater(st.allesLoeschen(), throwsA(isA<TimeoutException>()));
    expect(db.existsSync(), isFalse);
    nichtsMehrImSpeicher();
  });

  test('SAGT ER NEIN, ist trotzdem alles vergessen, und der Fehler kommt an', () async {
    await auf();
    bund.vorher = () async => throw PlatformException(code: '-128');
    await expectLater(st.allesLoeschen(), throwsA(isA<PlatformException>()));
    nichtsMehrImSpeicher();
    expect(await st.walletAblage.lies(), isNull);
    expect(db.existsSync(), isFalse);

    // Von Hand noch einmal, wie die Oberflaeche es anbietet.
    bund.vorher = null;
    await st.allesLoeschen();
    expect(bund.inhalt, isNull);
  });

  test('PANIK-WORT: nach einem Nein versucht BitDM es von selbst wieder', () async {
    await auf(sperre: true);
    var nein = 2;
    bund.inhalt = Uint8List(16);
    bund.vorher = () async {
      if (nein-- > 0) throw PlatformException(code: '-128');
    };
    expect(await st.bestaetigeMitPasswort(panik), isFalse);
    nichtsMehrImSpeicher();
    expect(st.gesperrt, isFalse);
    expect(bund.inhalt, isNotNull);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(bund.inhalt, isNull, reason: 'kein weiterer Versuch');
    expect(reste(), isEmpty);
  });

  test('FERNLOESCHUNG: dasselbe, ohne dass jemand etwas antippt', () async {
    kern = bau(bund);
    await kern.initialize();
    await kern.createIdentity();
    await kern.setzeFernloeschung(Fernloeschung(
        an: true, faellig: DateTime.now().toUtc().add(const Duration(milliseconds: 600))));
    st = AppState(kern)
      ..walletAblage = SpeicherWalletAblage()
      ..loeschPausen = const [Duration(milliseconds: 50)];
    var nein = 1;
    bund.vorher = () async {
      if (nein-- > 0) throw PlatformException(code: '-128');
    };
    // Nach dem Oeffnen bleiben volle 60 Sekunden, hier auf eine halbe gekuerzt.
    await runZoned(st.boot,
        zoneSpecification: ZoneSpecification(
            createTimer: (_, eltern, zone, dauer, f) => eltern.createTimer(
                zone,
                dauer == AppState.fernNachfrist ? const Duration(milliseconds: 500) : dauer,
                f)));
    expect(st.hatIdentitaet, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    expect(st.hatIdentitaet, isFalse);
    expect(bund.versuche, 2);
    expect(bund.inhalt, isNull);
  });

  test('BLIEB DER EINTRAG STEHEN, geht er beim naechsten Start', () async {
    await auf();
    bund.vorher = () async => throw PlatformException(code: '-128');
    await expectLater(st.allesLoeschen(), throwsA(anything));
    expect(bund.inhalt, isNotNull);
    await kern.dispose();

    bund.vorher = null;
    final neu = bau(bund);
    addTearDown(neu.dispose);
    expect(await neu.initialize(), isFalse, reason: 'die alte Identitaet waere wieder da');
    expect(bund.inhalt, isNull);
    expect(reste(), isEmpty);
  });

  test('WURDE BITDM DABEI BEENDET, meldet der naechste Start auch den Anstoss ab', () async {
    await auf();
    bund.vorher = () async => throw PlatformException(code: '-128');
    await expectLater(st.allesLoeschen(), throwsA(anything));
    await kern.dispose();

    bund.vorher = null;
    final push = _Push();
    final neu = AppState(bau(bund))
      ..walletAblage = SpeicherWalletAblage()
      ..push = push;
    addTearDown(neu.dispose);
    await neu.boot();
    expect(neu.hatIdentitaet, isFalse);
    expect(push.abgemeldet, 1);
  });

  /// Der Vermerk fuer den naechsten Start: genau einer, ein Name ohne Sinn und
  /// 16 Bytes, die nach Zufall aussehen.
  ///
  /// Nach einer Abmeldung liegt noch der leere daneben, der beim naechsten Start
  /// "Dieses Geraet wurde abgemeldet" sagt (sqlite_zugang_native.dart).
  File vermerk() {
    final da = [
      for (final p in reste())
        // Der Name und nicht der Weg: unter Windows schreibt ihn listSync anders.
        if (!const {'t.db', 't.db-abgemeldet'}.contains(File(p).uri.pathSegments.last)) File(p)
    ];
    expect(da, hasLength(1), reason: '$da');
    expect(da.single.uri.pathSegments.last, matches(RegExp(r'^rest-[0-9a-f]{8}$')));
    expect(da.single.readAsBytesSync(), hasLength(16));
    return da.single;
  }

  Future<void> scheitertUndEndet() async {
    bund.vorher = () async => throw PlatformException(code: '-128');
    await expectLater(st.allesLoeschen(), throwsA(anything));
    await kern.dispose();
    bund.vorher = null;
  }

  test('DER VERMERK VERRAET NICHT, was hier war', () async {
    await auf();
    await scheitertUndEndet();
    expect(db.existsSync(), isFalse);
    vermerk();
  });

  test('HIELT JEMAND DIE DATENBANK FEST, gehen beide beim naechsten Start', () async {
    await auf();
    final kopie = db.readAsBytesSync();
    await scheitertUndEndet();
    db.writeAsBytesSync(kopie);
    final neu = bau(bund);
    addTearDown(neu.dispose);
    expect(await neu.initialize(), isFalse, reason: 'die alte Identitaet waere wieder da');
    expect(bund.inhalt, isNull);
    expect(reste(), isEmpty);
  });

  test('NEBEN EINER NEUEN DATENBANK gilt ein alter Vermerk nicht', () async {
    await auf();
    await scheitertUndEndet();
    final alt = vermerk().readAsBytesSync();
    final andere = _Bund();
    final daneben = Directory.systemTemp.createTempSync('bitdm_daneben');
    addTearDown(() {
      try {
        daneben.deleteSync(recursive: true);
      } on FileSystemException {
        // Windows gibt Handles verzoegert frei.
      }
    });
    final quelle = File('${daneben.path}/t.db');
    final neueste = RealMessengerCore(
        secretStore: andere,
        databasePath: quelle.path,
        relayUri: Uri.parse('http://127.0.0.1:1'));
    await neueste.initialize();
    await neueste.createIdentity();
    final adresse = neueste.myId;
    await neueste.dispose();
    quelle.copySync(db.path);
    expect(db.readAsBytesSync().sublist(0, 16), isNot(alt));
    bund.inhalt = andere.inhalt;

    final neu = bau(bund);
    addTearDown(neu.dispose);
    expect(await neu.initialize(), isTrue);
    expect(neu.myId, adresse);
    expect(bund.inhalt, isNotNull);
    expect(reste().where((p) => p.contains('rest-')), isEmpty);
  });

  test('ABGEMELDET, und der Schluesselbund sagt nein: beim naechsten Start geht der '
      'Eintrag, die Datenbank bleibt', () async {
    kern = RealMessengerCore(
        secretStore: bund,
        databasePath: db.path,
        relayUri: Uri.parse('http://127.0.0.1:1'),
        relayFactory: (uri, id) => RelayAttrappe(
            id,
            Relaylage()
              ..liste = []
              ..kenntListen = true));
    st = AppState(kern);
    await kern.initialize();
    await kern.createIdentity();
    await kern.connect();
    bund.vorher = () async => throw PlatformException(code: '-128');
    await kern.meldeDiesesGeraetAb();
    expect(kern.geraeteStand, ListenStand.abgemeldet);
    expect(bund.inhalt, isNotNull);
    await kern.dispose();
    bund.vorher = null;
    expect(vermerk().readAsBytesSync(), db.readAsBytesSync().sublist(0, 16));

    final neu = bau(bund);
    addTearDown(neu.dispose);
    expect(await neu.initialize(), isFalse);
    expect(bund.inhalt, isNull);
    // Die Namen und nicht die Wege: unter Windows schreibt listSync sie anders.
    expect(reste().map((p) => File(p).uri.pathSegments.last),
        unorderedEquals(['t.db', 't.db-abgemeldet']));
    expect(neu.warAbgemeldet, isTrue);
    // Wer BitDM erst jetzt oeffnet, erfaehrt es auf der Startseite.
    final app = AppState(neu);
    addTearDown(app.dispose);
    await app.boot();
    expect(app.abgemeldetHinweis, isTrue);

    // Und "Alles loeschen" nimmt beide mit.
    await neu.wipeEverything();
    expect(reste(), isEmpty);
  });

  test('ZURUECK MIT DEN WOERTERN AUF DERSELBEN DATENBANK: laesst sich der Vermerk nicht '
      'entfernen, faengt BitDM gar nicht erst an', () async {
    final dateien = _Dateien();
    await IOOverrides.runWithIOOverrides(() async {
      kern = RealMessengerCore(
          secretStore: bund,
          databasePath: db.path,
          relayUri: Uri.parse('http://127.0.0.1:1'),
          relayFactory: (uri, id) => RelayAttrappe(
              id,
              Relaylage()
                ..liste = []
                ..kenntListen = true));
      st = AppState(kern);
      await kern.initialize();
      final woerter = await kern.createIdentity();
      final adresse = kern.myId;
      await kern.connect();
      bund.vorher = () async {
        // Der Vermerk steht, ab jetzt haelt ihn jemand fest.
        dateien.fest = true;
      };
      await kern.meldeDiesesGeraetAb();
      expect(bund.inhalt, isNull);
      vermerk();

      await expectLater(
          kern.restoreIdentity(woerter), throwsA(isA<OrdnerFestException>()));
      expect(bund.inhalt, isNull, reason: 'nichts angefangen');
      expect(kern.alteDatenDa, isTrue, reason: 'die Nachrichten sind noch da');

      // Losgelassen: derselbe Knopf noch einmal, ohne Neustart.
      dateien.fest = false;
      expect(await kern.restoreIdentity(woerter), adresse);
      expect(reste().where((p) => p.contains('rest-') || p.contains('abgemeldet')),
          isEmpty);
      await kern.dispose();

      final neu = bau(bund);
      addTearDown(neu.dispose);
      expect(await neu.initialize(), isTrue, reason: 'beim naechsten Start noch da');
      expect(neu.myId, adresse);
    }, dateien);
  });

  test('NEUE IDENTITAET GLEICH DANACH: das alte Loeschen nimmt sie nicht mit', () async {
    await auf();
    final antwort = Completer<void>();
    var erster = true;
    bund.vorher = () async {
      if (!erster) return;
      erster = false;
      await antwort.future;
    };
    kern
      ..schluesselFrist = const Duration(milliseconds: 100)
      ..schluesselGeduld = const Duration(milliseconds: 200);
    await expectLater(st.allesLoeschen(), throwsA(anything));
    kern.schluesselGeduld = const Duration(seconds: 10);
    final anlegen = st.identitaetAnlegen();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(bund.inhalt, isNotNull, reason: 'der alte Eintrag, noch nicht geloescht');
    final alt = bund.inhalt;
    antwort.complete();
    await anlegen;
    expect(st.hatIdentitaet, isTrue);
    expect(bund.inhalt, allOf(isNotNull, isNot(alt)));
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(bund.inhalt, isNotNull);
  });

  test('ein Funk, der nicht antwortet, haelt Wallet und Chat nicht auf', () async {
    await auf();
    await st.setzeEinstellungen(st.einstellungen.copyWith(naheAn: true));
    await Future<void>.delayed(const Duration(milliseconds: 300));
    nah.beimHalt = () => Completer<void>().future;
    final lauf = st.allesLoeschen();
    nichtsMehrImSpeicher();
    await lauf;
  });
}
