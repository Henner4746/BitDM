// pc_benachrichtigungen_test.dart — Benachrichtigungen am PC (Windows, Linux).
//
// Bis Dezember 2026 richtete `Benachrichtigungen.starte()` nur Android ein; am
// PC warf `initialize()` einen ArgumentError, und es kam nie ein Hinweis.
//
// WAS HIER GEPRUEFT WIRD: der Dart-Teil — welche Plattform BitDM erkennt, was
// an das Plugin geht, und dass am PC dieselben Regeln gelten wie auf dem
// Telefon (kein Inhalt, kein Absender, kein Bild). Und das Wegraeumen unter
// Windows, das ohne Paket keine einzelne Meldung zuruecknimmt.
//
// WAS HIER NICHT GEPRUEFT WIRD: ob Windows den Toast wirklich zeigt und ob der
// Linux-Desktop die D-Bus-Meldung annimmt. Das geht nur auf einem echten
// Rechner.

import 'dart:io';

import 'package:bitdm/core/benachrichtigungen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ein Plugin, das nur mitschreibt.
///
/// Das echte ist ein Einzelstueck mit Plattformkanaelen (Android), D-Bus
/// (Linux) und einer DLL (Windows) dahinter — nichts davon gibt es im Test.
class SchreibtMit extends Fake implements FlutterLocalNotificationsPlugin {
  InitializationSettings? eingerichtet;
  bool wirft = false;

  /// Was `initialize` antwortet. Am Mac immer false, solange BitDM beim Start
  /// nicht nach der Erlaubnis fragt.
  bool antwort = true;
  final List<String> rufe = [];
  final Map<int, ({String? titel, String? text, NotificationDetails? details})>
      gezeigt = {};

  @override
  Future<bool?> initialize({
    required InitializationSettings settings,
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback?
        onDidReceiveBackgroundNotificationResponse,
  }) async {
    if (wirft) throw ArgumentError('kein Benachrichtigungsdienst');
    eingerichtet = settings;
    return antwort;
  }

  @override
  T? resolvePlatformSpecificImplementation<
          T extends FlutterLocalNotificationsPlatform>() =>
      null;

  @override
  Future<void> show({
    required int id,
    String? title,
    String? body,
    NotificationDetails? notificationDetails,
    String? payload,
  }) async {
    rufe.add('zeige $id');
    gezeigt[id] = (titel: title, text: body, details: notificationDetails);
  }

  @override
  Future<void> cancel({required int id, String? tag}) async =>
      rufe.add('weg $id');

  @override
  Future<void> cancelAll() async => rufe.add('alle weg');
}

void main() {
  group('Plattformwahl', () {
    test('Android, Linux, Windows und der Mac werden erkannt, das iPhone nicht', () {
      MeldeWeg weg(TargetPlatform p, {bool web = false}) =>
          Benachrichtigungen.wegFuer(web: web, plattform: p);

      expect(weg(TargetPlatform.android), MeldeWeg.android);
      expect(weg(TargetPlatform.linux), MeldeWeg.linux);
      expect(weg(TargetPlatform.windows), MeldeWeg.windows);
      expect(weg(TargetPlatform.macOS), MeldeWeg.mac);
      // Eine verdeckte iPhone-App haelt iOS an: sie koennte nie melden.
      expect(weg(TargetPlatform.iOS), MeldeWeg.anderer);
      expect(weg(TargetPlatform.fuchsia), MeldeWeg.anderer);
      // Im Browser meldet ein Telefon android — Kanaele gibt es dort keine.
      expect(weg(TargetPlatform.android, web: true), MeldeWeg.anderer);
      expect(weg(TargetPlatform.windows, web: true), MeldeWeg.anderer);
    });

    test('Windows, Linux und der Mac zaehlen als PC', () {
      expect(MeldeWeg.windows.amPc, isTrue);
      expect(MeldeWeg.linux.amPc, isTrue);
      expect(MeldeWeg.mac.amPc, isTrue);
      expect(MeldeWeg.android.amPc, isFalse,
          reason: 'auf dem Telefon bleibt der Fokus aussen vor');
      expect(MeldeWeg.anderer.amPc, isFalse);
    });

    test('die Einrichtung traegt Android, Linux, Windows UND den Mac', () {
      // MUTATION: `linux:` oder `windows:` aus [einrichtung] streichen —
      // genau so sah es vor Dezember 2026 aus.
      final e = Benachrichtigungen.einrichtung;
      expect(e.android, isNotNull);
      expect(e.linux, isNotNull,
          reason: 'ohne linux: wirft initialize() unter Linux einen ArgumentError');
      expect(e.windows, isNotNull,
          reason: 'ohne windows: wirft initialize() unter Windows einen ArgumentError');
      expect(e.macOS, isNotNull,
          reason: 'ohne macOS: wirft initialize() am Mac einen ArgumentError');
      // Gefragt wird, wenn klar ist, wofuer — nicht beim Start.
      expect(e.macOS!.requestAlertPermission, isFalse);
      expect(e.macOS!.requestSoundPermission, isFalse);
      expect(e.macOS!.requestBadgePermission, isFalse);
    });

    test('Linux zeigt das BitDM-Symbol aus dem Programmordner', () {
      final ordner = Directory.systemTemp.createTempSync('bitdm symbol');
      addTearDown(() => ordner.deleteSync(recursive: true));
      final programm = '${ordner.path}/bitdm';
      expect(Benachrichtigungen.linuxSymbol(programm), isNull,
          reason: 'ohne Bild kein Pfad ins Leere');
      Directory('${ordner.path}/data').createSync();
      File('${ordner.path}/data/bitdm.png').writeAsBytesSync([1]);
      final symbol = Benachrichtigungen.linuxSymbol(programm)!;
      expect(symbol.type, LinuxIconType.filePath);
      expect(symbol.content, startsWith('file:///'));
      expect(symbol.content, endsWith('/data/bitdm.png'));
      expect(symbol.content, isNot(contains(' ')));
    });

    test('Windows bekommt eine gueltige, feste Kennung', () {
      final w = Benachrichtigungen.einrichtung.windows!;
      expect(w.appName, 'BitDM');
      expect(w.appUserModelId, Benachrichtigungen.windowsKennung);
      expect(w.appUserModelId, isNot(contains(' ')),
          reason: 'Windows nimmt keine Leerzeichen in der App-Kennung');
      // Das Plugin prueft nur Laenge und Bindestriche und stuerzt in C++ ab,
      // wenn die GUID sonst nicht stimmt. Hier strenger.
      expect(
          RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$')
              .hasMatch(w.guid),
          isTrue,
          reason: 'keine gueltige GUID: ${w.guid}');
      expect(w.guid, Benachrichtigungen.windowsGuid);
    });
  });

  group('dieselben Regeln wie auf dem Telefon', () {
    final alle = <String, NotificationDetails>{
      'Nachricht': Benachrichtigungen.nachrichtDetails,
      'Hinweis': Benachrichtigungen.hinweisDetails,
      'Warnung': Benachrichtigungen.warnungDetails,
      'Update': Benachrichtigungen.updateDetails,
    };

    for (final MapEntry(key: art, value: d) in alle.entries) {
      test('$art: jede Plattform hat Angaben, und keine bringt Inhalt mit', () {
        expect(d.android, isNotNull);
        expect(d.linux, isNotNull, reason: '$art ohne Linux-Angaben');
        expect(d.windows, isNotNull, reason: '$art ohne Windows-Angaben');

        // Android: Nachricht und Hinweis stehen auch auf dem Sperrbildschirm
        // (der Text ist neutral), Warnung und Update nicht. Alle ohne Uhrzeit.
        expect(
            d.android!.visibility,
            art == 'Nachricht' || art == 'Hinweis'
                ? NotificationVisibility.public
                : NotificationVisibility.secret);
        expect(d.android!.showWhen, isFalse);

        // Linux: kein Bild, kein Symbol, keine Knoepfe.
        expect(d.linux!.icon, isNull);
        expect(d.linux!.actions, isEmpty);
        expect(d.linux!.customHints, isNull);

        // Windows: keine dritte Zeile, keine Bilder, keine Zeilen, keine Knoepfe.
        expect(d.windows!.subtitle, isNull);
        expect(d.windows!.images, isEmpty);
        expect(d.windows!.rows, isEmpty);
        expect(d.windows!.actions, isEmpty);
        expect(d.windows!.inputs, isEmpty);
        expect(d.windows!.bindings, isEmpty);
      });
    }

    test('die Warnung bleibt am PC stehen, bis sie weggenommen wird', () {
      final linux = Benachrichtigungen.warnungDetails.linux!;
      expect(linux.urgency, LinuxNotificationUrgency.critical);
      expect(linux.timeout, const LinuxNotificationTimeout.expiresNever());
      expect(Benachrichtigungen.warnungDetails.windows!.duration,
          WindowsNotificationDuration.long);
    });
  });

  group('an das Plugin', () {
    late SchreibtMit plugin;

    Benachrichtigungen auf(MeldeWeg weg) =>
        Benachrichtigungen.fuerTest(plugin: plugin, weg: weg);

    setUp(() => plugin = SchreibtMit());

    test('am Mac kommt die Meldung, obwohl initialize false sagt', () async {
      plugin.antwort = false;
      final mac = auf(MeldeWeg.mac);
      await mac.starte();
      await mac.zeigeNeueNachricht(anzahl: 1, text: 'eine');
      expect(plugin.gezeigt, isNotEmpty);
    });

    test('unter Windows heisst false weiterhin: geht nicht', () async {
      plugin.antwort = false;
      final windows = auf(MeldeWeg.windows);
      await windows.starte();
      await windows.zeigeNeueNachricht(anzahl: 1, text: 'eine');
      expect(plugin.gezeigt, isEmpty);
    });

    test('Linux: einrichten, melden ohne Inhalt, wegraeumen', () async {
      final b = auf(MeldeWeg.linux);
      await b.starte();
      expect(plugin.eingerichtet?.linux, isNotNull);

      await b.zeigeNeueNachricht(anzahl: 3, text: '3 neue Nachrichten');
      final m = plugin.gezeigt[1];
      expect(m, isNotNull, reason: 'unter Linux kam keine Meldung an');
      expect(m!.titel, 'BitDM');
      expect(m.text, '3 neue Nachrichten',
          reason: 'genau der neutrale Text — kein Absender, kein Inhalt');
      expect(identical(m.details, Benachrichtigungen.nachrichtDetails), isTrue);

      plugin.rufe.clear();
      await b.raeumeAuf();
      expect(plugin.rufe, ['weg 1'],
          reason: 'Linux nimmt die einzelne Meldung zurueck, sonst nichts');

      await b.zeigeWarnung(text: 'Warnung');
      plugin.rufe.clear();
      await b.nimmWarnungWeg();
      expect(plugin.rufe, ['weg 2']);
    });

    test('Windows: ohne Warnung raeumt "alle weg" den Hinweis ab', () async {
      // MUTATION: in raeumeAuf die Zeile mit cancelAll streichen — dann
      // bliebe "3 neue Nachrichten" im Infobereich stehen.
      final b = auf(MeldeWeg.windows);
      await b.starte();
      expect(plugin.eingerichtet?.windows, isNotNull);

      await b.zeigeNeueNachricht(anzahl: 1, text: 'Neue Nachricht');
      expect(plugin.gezeigt[1]?.text, 'Neue Nachricht');

      plugin.rufe.clear();
      await b.raeumeAuf();
      expect(plugin.rufe, ['weg 1', 'alle weg']);
    });

    test('Windows: eine stehende Warnung ueberlebt das Aufraeumen', () async {
      // MUTATION: in raeumeAuf `&& !_warnungSteht` streichen — dann naehme das
      // Zurueckkommen die Warnung weg, obwohl der Countdown weiterlaeuft.
      final b = auf(MeldeWeg.windows);
      await b.starte();
      await b.zeigeWarnung(text: 'Warnung');
      await b.zeigeNeueNachricht(anzahl: 1, text: 'Neue Nachricht');

      plugin.rufe.clear();
      await b.raeumeAuf();
      expect(plugin.rufe, ['weg 1'],
          reason: 'mit stehender Warnung kein "alle weg"');

      plugin.rufe.clear();
      await b.nimmWarnungWeg();
      expect(plugin.rufe, ['weg 2', 'alle weg'],
          reason: 'die Warnung selbst muss auch unter Windows verschwinden');

      // Danach raeumt das Aufraeumen wieder alles ab.
      plugin.rufe.clear();
      await b.raeumeAuf();
      expect(plugin.rufe, ['weg 1', 'alle weg']);
    });

    test('Android raeumt nur die eigene Meldung weg, wie bisher', () async {
      final b = auf(MeldeWeg.android);
      await b.starte();
      await b.raeumeAuf();
      await b.nimmWarnungWeg();
      // 4: "vielleicht neue Nachrichten", das zeigt dort auch Android selbst.
      expect(plugin.rufe, ['weg 1', 'weg 4', 'weg 2']);
    });

    test('ohne Benachrichtigungsdienst startet die App trotzdem, still', () async {
      plugin.wirft = true;
      final b = auf(MeldeWeg.linux);
      await b.starte();
      await b.zeigeNeueNachricht(anzahl: 1, text: 'Neue Nachricht');
      await b.raeumeAuf();
      expect(plugin.rufe, isEmpty,
          reason: 'nach gescheitertem Start darf nichts ans Plugin gehen');
    });
  });
}
