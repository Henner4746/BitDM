// hilfen.dart — was die Tests dieses Ordners gemeinsam brauchen.

import 'dart:async';
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/app_lock.dart';
import 'package:bitdm/core/benachrichtigungen.dart';
import 'package:bitdm/core/dateien.dart';
import 'package:bitdm/core/empfang.dart';
import 'package:bitdm/core/empfangswecker.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/lock/keystore_factor.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeBasis implements SecretStore {
  Uint8List? inhalt = Uint8List.fromList(List.generate(16, (i) => i));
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

/// Der Vordergrunddienst. [erlaubt] false: Android sagt nein.
class FakeDienst implements EmpfangsDienst {
  bool erlaubt = true;
  final List<String> texte = [];
  int gestoppt = 0;
  @override
  bool laeuft = false;

  @override
  Future<void> starte({required String titel, required String text}) async {
    texte.add(text);
    laeuft = erlaubt;
  }

  @override
  Future<void> stoppe() async {
    gestoppt++;
    laeuft = false;
  }
}

/// Was Android gesagt bekam.
class FakeWecker implements Empfangswecker {
  final List<EmpfangsPlan> plaene = [];
  Merkzettel zettel = const Merkzettel();
  EmpfangsPlan get plan => plaene.last;

  /// Android braucht dafuer einen Moment.
  Future<void> Function()? beimPlanen;

  @override
  Future<void> plane(EmpfangsPlan p) async {
    if (beimPlanen case final warte?) await warte();
    plaene.add(p);
  }

  @override
  Future<Merkzettel> merkzettel() async => zettel;
  int einstellungenGeoeffnet = 0;
  bool einstellungenDa = true;
  @override
  Future<bool> oeffneHinweisEinstellungen() async {
    einstellungenGeoeffnet++;
    return einstellungenDa;
  }

  @override
  void horche({
    required Future<void> Function() blick,
    required void Function(String was) beiEnde,
  }) {}
}

/// Ein Kern, der mitzaehlt und dessen Netz ausfallen kann.
class ZaehlKern extends FakeMessengerCore {
  int verbunden = 0;
  int getrennt = 0;
  bool netz = true;

  /// Die App-Sperre ist eingerichtet und noch niemand hat entsperrt.
  bool verschlossen = false;

  @override
  Future<bool> initialize() async {
    if (verschlossen) throw const LockedException();
    return super.initialize();
  }

  /// Wie der echte Kern: ist schon ein Aufbau im Gang, kehrt er sofort zurueck.
  @override
  Future<void> connect() async {
    verbunden++;
    if (connectionState == ConnectionState.connecting) return;
    if (netz) await super.connect();
  }

  /// Haelt das Einspielen einer Sicherung an, bis der Test es weiterlaesst.
  Completer<void>? einspielenHaelt;
  int eingespielt = 0;

  @override
  Future<int> spieleSicherungEin(Uint8List daten) async {
    eingespielt++;
    await einspielenHaelt?.future;
    return super.spieleSicherungEin(daten);
  }

  @override
  Future<void> disconnect() async {
    getrennt++;
    await super.disconnect();
  }
}

/// Der Android-Teil des Plugins: die Erlaubnis.
class AndroidTeil extends Fake implements AndroidFlutterLocalNotificationsPlugin {
  /// Was in den Einstellungen des Geraets steht.
  bool an = true;

  /// Was der Mensch antwortet, wenn Android fragt.
  bool antwort = true;
  int gefragt = 0;

  /// Jeder Aufruf: eine schon vergebene Kennung benennt Android nur um.
  final List<AndroidNotificationChannel> kanaele = [];

  @override
  Future<void> createNotificationChannel(AndroidNotificationChannel c) async =>
      kanaele.add(c);
  @override
  Future<bool?> areNotificationsEnabled() async => an;
  @override
  Future<bool?> requestNotificationsPermission() async {
    gefragt++;
    return an = an || antwort;
  }
}

/// Ein Meldungs-Plugin, das nur mitschreibt.
class MeldePlugin extends Fake implements FlutterLocalNotificationsPlugin {
  final List<({int id, String text, String? marke})> gezeigt = [];
  final List<int> weg = [];
  final android = AndroidTeil();
  DidReceiveNotificationResponseCallback? antippen;

  List<String> get texte => [for (final m in gezeigt) m.text];

  @override
  Future<bool?> initialize({
    required InitializationSettings settings,
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback?
        onDidReceiveBackgroundNotificationResponse,
  }) async {
    antippen = onDidReceiveNotificationResponse;
    return true;
  }

  @override
  T? resolvePlatformSpecificImplementation<
          T extends FlutterLocalNotificationsPlatform>() =>
      T == AndroidFlutterLocalNotificationsPlugin ? android as T : null;

  @override
  Future<NotificationAppLaunchDetails?> getNotificationAppLaunchDetails() async =>
      null;

  @override
  Future<void> show({
    required int id,
    String? title,
    String? body,
    NotificationDetails? notificationDetails,
    String? payload,
  }) async =>
      gezeigt.add((id: id, text: body ?? '', marke: payload));

  @override
  Future<void> cancel({required int id, String? tag}) async => weg.add(id);

  @override
  Future<void> cancelAll() async {}
}

/// Ein ganzer Zustand mit allem, was dazugehoert.
class Aufbau {
  Aufbau._(this.verzeichnis, this.basis, this.ablage, this.meldungen);

  final Directory verzeichnis;
  final FakeBasis basis;
  final FakeAblage ablage;
  final MeldePlugin meldungen;

  /// Woher Dateien kommen und wohin sie gehen. Wirkt ab [neuerProzess].
  DateiWahl dateien = const SystemDateiWahl();
  late ZaehlKern kern;
  late FakeDienst dienst;
  late FakeWecker wecker;
  late AppState st;
  final _alte = <AppState>[];

  static Future<Aufbau> neu() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => null);
    final plugin = MeldePlugin();
    Benachrichtigungen.instanz =
        Benachrichtigungen.fuerTest(plugin: plugin, weg: MeldeWeg.android);
    await Benachrichtigungen.instanz.starte();
    final a = Aufbau._(Directory.systemTemp.createTempSync('bitdm-meldungen'),
        FakeBasis(), FakeAblage(), plugin);
    a.neuerProzess();
    return a;
  }

  /// Wie nach einem Neustart: derselbe Speicher, aber nichts im Arbeitsspeicher.
  void neuerProzess() {
    kern = ZaehlKern()..simulateExistingIdentity = true;
    dienst = FakeDienst();
    wecker = FakeWecker();
    st = AppState(
      kern,
      tresor: VaultSecretStore(
          datei: vaultDateiIn(verzeichnis.path), basis: basis, jetzt: () => 1000),
      ablagen: (_) => ablage,
      dateien: dateien,
    )
      ..empfangsDienst = dienst
      ..empfangswecker = wecker
      ..blickOffen = const Duration(milliseconds: 30)
      ..blickPause = const Duration(milliseconds: 5);
    _alte.add(st);
  }

  void raeumeAuf() {
    for (final s in _alte) {
      s.dispose();
    }
    try {
      verzeichnis.deleteSync(recursive: true);
    } catch (_) {}
  }
}

/// Laesst laufen, was schon angestossen ist.
Future<void> ruhig([int ms = 60]) => Future<void>.delayed(Duration(milliseconds: ms));
