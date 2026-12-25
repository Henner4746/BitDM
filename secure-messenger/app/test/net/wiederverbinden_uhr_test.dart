// wiederverbinden_uhr_test.dart — kommt BitDM nach einem Ausfall von selbst
// zurueck, und wie bald? Mit gestellter Uhr, denn es geht um Minuten bis Stunden.
//
// Am Rechner laeuft BitDM tagelang in der Menueleiste, ohne dass jemand das
// Fenster holt. Was dort nicht von selbst zurueckkommt, kommt gar nicht zurueck
// (Versuche vom 25.12.2026, Ausfall und Wechsel auf ein Ersatz-Relay).

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/net/relay_client.dart';
import 'package:bitdm/core/net/relay_protocol.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/relay_attrappe.dart';

/// Wie der echte Relay: hoechstens 50 Kyber- und 200 EC-Einmalschluessel je
/// Buendel (relay_server.py), und ohne Anmeldung 4401.
class _Relay extends RelayAttrappe {
  _Relay(super.identity, super.lage, this.f);
  final _Fall f;
  @override
  Future<int> register(RelayPreKeyBundle b) async {
    if (b.oneTimeKyberPreKeys.length > 50 || b.oneTimePreKeys.length > 200) {
      f.abgelehnt.add((b.oneTimePreKeys.length, b.oneTimeKyberPreKeys.length));
      throw const RelayException('zu lang', statusCode: 422);
    }
    f.kenntMich = true;
    return super.register(b);
  }

  @override
  Future<void> connect() async {
    f.versuche++;
    if (f.absage case final a?) throw a;
    if (!f.kenntMich) throw const RelayUnbekannt();
    return super.connect();
  }
}

class _Fall {
  final lage = Relaylage();
  late RealMessengerCore kern;
  late AppState st;
  late _Relay relay;
  RelayException? absage;
  var versuche = 0;
  var kenntMich = false;
  final abgelehnt = <(int, int)>[];
}

void main() {
  late Directory ordner;
  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => null);
    ordner = Directory.systemTemp.createTempSync('bitdm-wv');
  });
  tearDown(() {
    try {
      ordner.deleteSync(recursive: true);
    } catch (_) {}
  });

  Future<_Fall> start(WidgetTester tester) async {
    final f = _Fall();
    final tresor = SpeicherImKopf();
    RealMessengerCore bau() => RealMessengerCore(
        secretStore: tresor,
        databasePath: '${ordner.path}/t.db',
        relayUri: Uri.parse('http://127.0.0.1:1'),
        relayFactory: (uri, id) => f.relay = _Relay(id, f.lage, f));
    // Anlegen braucht die echte Uhr, alles danach nicht mehr.
    await tester.runAsync(() async {
      final k = bau();
      await k.initialize();
      await k.createIdentity();
      await k.dispose();
    });
    f.kern = bau();
    f.st = AppState(f.kern)
      ..updateBenachrichtigen = false
      ..verbindungImHintergrund = true;
    // In der gestellten Zeit oeffnen: die Wecker der App gehoeren dann ihr.
    final auf = f.st.boot();
    for (var i = 0; i < 400 && f.st.verbindung != ConnectionState.online; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump(const Duration(milliseconds: 20));
    }
    await auf;
    expect(f.st.verbindung, ConnectionState.online, reason: 'kam gar nicht erst online');
    return f;
  }

  Future<void> ende(WidgetTester tester, _Fall f) async {
    f.st.dispose();
    await tester.pump(const Duration(seconds: 5));
  }

  /// Laesst Zeit vergehen. Was die App an Rust und Datenbank abgibt, braucht
  /// dazwischen einen Augenblick echte Zeit.
  Future<Duration?> vergehe(WidgetTester tester, _Fall f, Duration wie, {bool bisDa = false}) async {
    var um = Duration.zero;
    while (um < wie) {
      final takt = um < const Duration(hours: 2) ? const Duration(seconds: 1) : const Duration(seconds: 20);
      await tester.pump(takt);
      um += takt;
      if (f.st.verbindung == ConnectionState.connecting) {
        for (var i = 0; i < 40 && f.st.verbindung == ConnectionState.connecting; i++) {
          await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
          await tester.pump();
        }
      }
      if (bisDa && f.st.verbindung == ConnectionState.online) return um;
    }
    return null;
  }

  Future<Duration?> bisOnline(WidgetTester tester, _Fall f, Duration hoechstens) =>
      vergehe(tester, f, hoechstens, bisDa: true);

  testWidgets('gewoehnlicher Ausfall, 60 Minuten: danach in hoechstens 45 s zurueck', (tester) async {
    final f = await start(tester);
    f.absage = const RelayException('Relay nicht erreichbar');
    f.relay.herein(const RelayDisconnected(1006));
    await vergehe(tester, f, const Duration(minutes: 60));
    f.absage = null;
    final d = await bisOnline(tester, f, const Duration(minutes: 5));
    expect(d, isNotNull);
    expect(d!, lessThanOrEqualTo(const Duration(seconds: 46)));
    await ende(tester, f);
  });

  for (final (name, absage) in [
    ('gesperrt', const RelayException('x', statusCode: 423, code: 'gesperrt')),
    ('geraete_voll', const RelayException('x', statusCode: 507, code: 'geraete_voll')),
  ]) {
    testWidgets('DER ERSATZ SAGT "$name", der Hauptrelay nicht mehr: die App kommt von selbst zurueck',
        (tester) async {
      final f = await start(tester);
      f.absage = absage;
      f.relay.herein(const RelayDisconnected(1006));
      await vergehe(tester, f, const Duration(minutes: 2));
      expect(f.st.abgewiesen, isTrue);
      // Solange die Absage gilt, nur hin und wieder.
      final vorher = f.versuche;
      await vergehe(tester, f, const Duration(hours: 1));
      expect(f.versuche - vorher, inInclusiveRange(1, 5));
      f.absage = null;
      final d = await bisOnline(tester, f, const Duration(minutes: 30));
      await ende(tester, f);
      expect(d, isNotNull, reason: 'kein einziger neuer Versuch');
    });
  }

  testWidgets('DER ERSATZ IST VOLL (503), der Hauptrelay nach einer Minute wieder da', (tester) async {
    final f = await start(tester);
    f.absage = const RelayException('x', statusCode: 503, code: 'relay_voll');
    f.relay.herein(const RelayDisconnected(1006));
    await vergehe(tester, f, const Duration(minutes: 1));
    f.absage = null;
    final d = await bisOnline(tester, f, const Duration(hours: 2));
    await ende(tester, f);
    expect(d, isNotNull);
    expect(d!, lessThan(const Duration(minutes: 10)));
  });

  testWidgets('DER RELAY KENNT DAS GERAET NICHT MEHR, und hier liegen mehr Schluessel, als er je '
      'Anmeldung nimmt: die App meldet sich trotzdem neu an', (tester) async {
    final f = await start(tester);
    // Einmal nachgefuellt, wie nach "prekeys_low" oder der Erneuerung nach sieben Tagen.
    f.relay.herein(const RelayPreKeysLow(3));
    for (var i = 0; i < 100 && f.lage.anmeldungen.length < 2; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(f.lage.anmeldungen, hasLength(2));
    f.kenntMich = false;
    f.relay.herein(const RelayDisconnected(1006));
    final d = await bisOnline(tester, f, const Duration(minutes: 5));
    await ende(tester, f);
    expect(f.abgelehnt, isEmpty, reason: 'das Buendel ist groesser, als der Relay nimmt');
    expect(d, isNotNull);
  });
}
