// pc_meldung_klick_test.dart — ein Klick auf die Meldung holt das Fenster.
//
// GEFUNDEN im Nachttest vom 22.12.2026 (t14-linux Fund 10, k5-windows Fund 8):
// am PC verschwand beim Klick nur die Meldung, das Fenster blieb hinten.
//
// Ob es wirklich nach vorn kommt, macht das Startprogramm
// (linux/runner/fenster.cc, windows/runner/einzelstart.cpp).

import 'package:bitdm/core/benachrichtigungen.dart';
import 'package:bitdm/core/fenster.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

/// Merkt sich nur, wen es bei einem Klick rufen soll.
class _Klickbar extends Fake implements FlutterLocalNotificationsPlugin {
  DidReceiveNotificationResponseCallback? klick;

  @override
  Future<bool?> initialize({
    required InitializationSettings settings,
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback?
        onDidReceiveBackgroundNotificationResponse,
  }) async {
    klick = onDidReceiveNotificationResponse;
    return true;
  }

  @override
  T? resolvePlatformSpecificImplementation<
          T extends FlutterLocalNotificationsPlatform>() =>
      null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const kanal = MethodChannel('bitdm/fenster');
  final bote = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final rufe = <String>[];

  setUp(() {
    rufe.clear();
    bote.setMockMethodCallHandler(kanal, (a) async {
      rufe.add(a.method);
      return true;
    });
  });
  tearDown(() => bote.setMockMethodCallHandler(kanal, null));

  Future<List<String>> klickeAuf(MeldeWeg weg) async {
    final plugin = _Klickbar();
    await Benachrichtigungen.fuerTest(plugin: plugin, weg: weg).starte();
    plugin.klick?.call(const NotificationResponse(
        notificationResponseType: NotificationResponseType.selectedNotification,
        id: 1));
    await pumpEventQueue();
    return rufe;
  }

  test('LINUX: das Fenster kommt nach vorn', () async {
    expect(await klickeAuf(MeldeWeg.linux), ['nachVorn']);
  });

  test('WINDOWS: ebenso', () async {
    expect(await klickeAuf(MeldeWeg.windows), ['nachVorn']);
  });

  test('ANDROID oeffnet die App selbst, der Kanal bleibt still', () async {
    expect(await klickeAuf(MeldeWeg.android), isEmpty);
  });

  test('ohne Kanal (Test, macOS) wirft nichts', () async {
    bote.setMockMethodCallHandler(kanal, null);
    expect(await Fenster.nachVorn(), isFalse);
  });
}
