// n_tasten_fenster_test.dart — unter Linux sagt GTK, ob das Fenster den Fokus
// hat, nicht Flutter allein (r8-linux der Nacht 2026-12-22, Fund 4).
//
// Openbox setzt `_NET_WM_STATE_FOCUSED` nicht. Flutter meldete dort beim
// Wechsel in den Browser nichts, und nach dem Verkleinern nur `inactive`.

import 'dart:async';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/n_dialoge_hilfe.dart' show demoEins, demoId, oeffneDemoChat;

const _fenster = MethodChannel('window_manager');

/// Schreibt mit, wofuer eine Lesebestaetigung hinausginge — daran sieht man,
/// ob die App meint, dass jemand hinsieht.
class _Kern extends FakeMessengerCore {
  final _strom = StreamController<Message>.broadcast();
  final gelesen = <String>[];
  int gesperrt = 0;

  @override
  Stream<Message> get incomingMessages => _strom.stream;

  void herein(String chatId) => _strom.add(Message(
        id: 'm${DateTime.now().microsecondsSinceEpoch}',
        chatId: chatId,
        senderId: chatId,
        text: 'da',
        isMine: false,
        timestamp: DateTime.now().toUtc(),
        status: MessageStatus.delivered,
      ));

  @override
  Future<void> markRead(String contactId) async => gelesen.add(contactId);

  @override
  Future<void> lock() {
    gesperrt++;
    return super.lock();
  }

  @override
  Future<void> dispose() async {
    await _strom.close();
    await super.dispose();
  }
}

void main() {
  late _Kern kern;
  late AppState st;

  /// Was GTK auf die Frage nach dem Fokus antwortet.
  var gtkFokus = true;

  TestDefaultBinaryMessenger bote() =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    gtkFokus = true;
    bote().setMockMethodCallHandler(
        const MethodChannel('bitdm/fenster'), (_) async => true);
    bote().setMockMethodCallHandler(
        _fenster, (c) async => c.method == 'isFocused' ? gtkFokus : null);
    kern = _Kern()..simulateExistingIdentity = true;
    // Wie in main.dart am Rechner: die Leitung bleibt auch verdeckt stehen.
    st = AppState(kern)..verbindungImHintergrund = true;
  });

  tearDown(() {
    bote().setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    bote().setMockMethodCallHandler(_fenster, null);
    st.dispose();
  });

  Future<void> warte(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> starte(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(() =>
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.runAsync(() async => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
    await tester.pump(const Duration(seconds: 1));
    await oeffneDemoChat(tester);
    expect(st.offeneUnterhaltung, demoId(st, demoEins));
  }

  /// Was window_manager bei focus-in und focus-out schickt.
  Future<void> gtk(WidgetTester tester, String ereignis) async {
    gtkFokus = ereignis == 'focus';
    await bote().handlePlatformMessage(
        _fenster.name,
        const StandardMethodCodec().encodeMethodCall(
            MethodCall('onEvent', {'eventName': ereignis})),
        (_) {});
    await warte(tester);
  }

  /// Wie Flutter es im Betrieb meldet: ueber `inactive`, ohne Pause dazwischen.
  void verkleinere(WidgetTester tester) {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
  }

  void auf(TargetPlatform plattform, String name,
      Future<void> Function(WidgetTester) koerper) {
    testWidgets('$name [${plattform.name}]', (tester) async {
      debugDefaultTargetPlatformOverride = plattform;
      try {
        await koerper(tester);
        if (tester.binding.lifecycleState == AppLifecycleState.hidden) {
          tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        }
        if (tester.binding.lifecycleState != AppLifecycleState.resumed) {
          tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        }
        await warte(tester);
        await tester.pump(const Duration(seconds: 3));
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  auf(TargetPlatform.linux, 'OHNE FOKUS GILT NICHTS ALS GELESEN, UND ES SPERRT NICHT',
      (tester) async {
    // MUTATION: `_fensterFokus.hoere()` in home.dart streichen.
    await starte(tester);
    final gesperrtVorher = kern.gesperrt;

    await gtk(tester, 'blur');
    expect(st.fensterImFokus, isFalse,
        reason: 'das Fenster hinter dem Browser zaehlte weiter als angesehen');
    kern.gelesen.clear();
    kern.herein(demoId(st, demoEins));
    await warte(tester);
    expect(kern.gelesen, isEmpty, reason: 'niemand hat hingesehen');
    expect(st.gesperrt, isFalse);
    expect(kern.gesperrt, gesperrtVorher, reason: 'ein Fensterwechsel sperrt nicht');

    await gtk(tester, 'focus');
    expect(st.fensterImFokus, isTrue);
    expect(kern.gelesen, contains(demoId(st, demoEins)));
  });

  auf(TargetPlatform.linux, 'OPENBOX: NACH DEM VERKLEINERN IST DIE APP WIEDER DA',
      (tester) async {
    await starte(tester);
    // Verkleinert, und zurueck: es kommt nur `inactive`, nie `resumed`.
    gtkFokus = false;
    verkleinere(tester);
    await warte(tester);
    gtkFokus = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await warte(tester);
    expect(st.fensterImFokus, isTrue,
        reason: 'GTK sagt Fokus, und die App glaubte Flutter');

    // Und sie weiss, dass jemand davor sitzt: eine neue Nachricht im offenen
    // Chat ist gelesen.
    final id = demoId(st, demoEins);
    kern.gelesen.clear();
    kern.herein(id);
    await warte(tester);
    expect(kern.gelesen, contains(id),
        reason: 'die App hielt sich noch fuer weggelegt');
  });

  auf(TargetPlatform.linux, 'EINE SPAETE ANTWORT HOLT EIN VERKLEINERTES FENSTER NICHT NACH VORN',
      (tester) async {
    // GTK sagte im Augenblick des Verkleinerns noch "Fokus". Zaehlte das,
    // liefe die Sperrfrist nicht.
    await starte(tester);
    gtkFokus = true;
    verkleinere(tester);
    await warte(tester);
    final id = demoId(st, demoEins);
    kern.gelesen.clear();
    kern.herein(id);
    await warte(tester);
    expect(kern.gelesen, isEmpty);
  });

  auf(TargetPlatform.windows, 'UNTER WINDOWS BLEIBT ES BEI FLUTTER', (tester) async {
    await starte(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await warte(tester);
    expect(st.fensterImFokus, isFalse);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await warte(tester);
    expect(st.fensterImFokus, isTrue);
  });
}
