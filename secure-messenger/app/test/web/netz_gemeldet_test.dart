// netz_gemeldet_test.dart — der Browser meldet "offline" und "online".
//
// Bis 22.12.2026 stand ohne Netz minutenlang "Verbunden" da, und zurueck am
// Netz dauerte es bis zum naechsten Takt des Wiederverbindens.

import 'dart:async';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Verbindet nur, solange das Netz da ist, und zaehlt die Versuche.
class _Kern extends FakeMessengerCore {
  var netz = true;
  var versuche = 0;
  @override
  Future<void> connect() async {
    versuche++;
    if (netz) return super.connect();
  }
}

void main() {
  // Ohne Antwort dieses Kanals (Screenshot-Schutz) bliebe der Start stehen.
  setUp(() => TestWidgetsFlutterBinding.ensureInitialized()
      .defaultBinaryMessenger
      .setMockMethodCallHandler(
          const MethodChannel('bitdm/fenster'), (_) async => null));

  testWidgets('offline steht sofort da, online verbindet sofort', (tester) async {
    final kern = _Kern()..simulateExistingIdentity = true;
    final st = AppState(kern)..verbindungImHintergrund = true;
    unawaited(st.boot());
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(st.verbindung, ConnectionState.online);

    kern.netz = false;
    st.netzGemeldet(false);
    await tester.pump();
    expect(st.verbindung, ConnectionState.disconnected);

    // Lange weg: der Abstand zwischen den Versuchen ist laengst bei 30 s.
    await tester.pump(const Duration(minutes: 5));
    kern.netz = true;
    final vorher = kern.versuche;
    st.netzGemeldet(true);
    await tester.pump();
    expect(kern.versuche, vorher + 1);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(st.verbindung, ConnectionState.online);

    st.dispose();
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('faelschlich "offline" gemeldet: es verbindet sich von selbst wieder',
      (tester) async {
    final kern = _Kern()..simulateExistingIdentity = true;
    final st = AppState(kern)..verbindungImHintergrund = true;
    unawaited(st.boot());
    await tester.pump(const Duration(seconds: 2));
    st.netzGemeldet(false);
    await tester.pump();
    expect(st.verbindung, ConnectionState.disconnected);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 1));
    expect(st.verbindung, ConnectionState.online);
    st.dispose();
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('ohne Identitaet verbindet sich nichts', (tester) async {
    final kern = _Kern();
    final st = AppState(kern);
    unawaited(st.boot());
    await tester.pump(const Duration(seconds: 2));
    st.netzGemeldet(false);
    st.netzGemeldet(true);
    await tester.pump(const Duration(seconds: 2));
    expect(kern.versuche, 0);
    st.dispose();
  });
}
