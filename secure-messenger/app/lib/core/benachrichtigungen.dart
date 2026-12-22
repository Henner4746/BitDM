// benachrichtigungen.dart — Hinweise auf neue Nachrichten.
//
// WAS IN EINER BENACHRICHTIGUNG STEHT, UND WAS NICHT
//
// Nichts vom Inhalt. Keine Vorschau, kein Absender im Klartext.
//
// Das ist keine Bequemlichkeitsentscheidung. Eine Benachrichtigung erscheint
// auf dem GESPERRTEN Bildschirm — sie ist die einzige Stelle, an der eine
// Nachricht ohne jede Anmeldung sichtbar wird. Wer neben dem Telefon steht,
// liest sie mit; wer es findet, sieht sie ohne Entsperren. Bei einer App, die
// eine Bildschirmsperre und verschluesselte Datenbanken hat, waere eine
// Textvorschau das offene Fenster in einem sonst verschlossenen Haus.
//
// Dazu kommt: die Nachricht kommt VERSCHLUESSELT an. Sie fuer die
// Benachrichtigung zu entschluesseln, hiesse den Ratchet weiterzudrehen und
// den Klartext auszurechnen — an einer Stelle, wo er hinterher nur angezeigt
// und weggeworfen wird.
//
// Es steht also nur da, DASS etwas da ist. Wer es war und was drinsteht,
// erfaehrt man nach dem Entsperren.
//
// KEIN GOOGLE
// flutter_local_notifications nutzt die Systemschnittstellen von Android,
// nicht Firebase. Kein Push-Dienst, kein Konto, keine Kennung, die
// irgendwohin gemeldet wird.
//
// AM PC (seit Dezember 2026)
//
// Bis dahin richtete [Benachrichtigungen.starte] nur Android ein. Unter
// Windows und Linux warf `initialize()` mangels Einstellung einen
// ArgumentError, `_bereit` blieb false, und es kam nie ein Hinweis
// (docs/LINUX.md, "Benachrichtigungen — heute nein"). Jetzt traegt
// [einrichtung] alle drei; das Plugin nimmt sich, was zum Geraet passt.
//
// DIESELBEN REGELN WIE AUF DEM TELEFON. Derselbe Titel ("BitDM"), derselbe
// Text ("Neue Nachricht" bzw. "3 neue Nachrichten"), kein Absender, kein
// Inhalt, kein Bild. Eine Einstellung "Vorschau mit Inhalt" gibt es in BitDM
// nicht — also gibt es auch am PC keine.
//
// WAS AM PC ANDERS IST, und ehrlich gesagt: Windows und Linux kennen kein
// "auf dem Sperrbildschirm verbergen" je Meldung, wie Android es mit
// [NotificationVisibility.secret] hat. Ob eine Meldung dort erscheint,
// entscheidet die Systemeinstellung. Der Text verraet auch dort nur, DASS
// etwas da ist.
//
// Beide Wege bleiben auf dem Geraet: Linux spricht ueber D-Bus mit dem
// Benachrichtigungsdienst des Desktops, Windows ueber die eigene
// Toast-Schnittstelle. Kein Netz, kein Dienst von aussen.
//
// WINDOWS SCHREIBT DABEI IN DIE REGISTRY (das Plugin, beim Start): unter
// HKCU\Software\Classes\AppUserModelId\<windowsKennung> Name und
// Rueckruf-Kennung, unter HKCU\...\PushNotifications\Backup\<windowsKennung>
// die Grundeinstellung. Ohne das zeigt Windows einer App ohne Paket keine
// Meldung. Der Installer raeumt die Schluessel beim Deinstallieren weg
// (windows/bitdm.iss, [Registry]).

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'fenster.dart';

/// Wohin die Meldungen gehen.
///
/// [anderer] sind der Browser und die Apple-Geraete: dort richtet BitDM
/// nichts Eigenes ein, und es bleibt beim Verhalten von vorher.
enum MeldeWeg {
  android,
  linux,
  windows,
  anderer;

  /// Am PC zaehlt fuers Melden, ob das FENSTER den Fokus hat — nicht nur,
  /// ob die App offen ist. Siehe `AppState.fensterFokus`.
  bool get amPc => this == MeldeWeg.linux || this == MeldeWeg.windows;
}

class Benachrichtigungen {
  Benachrichtigungen._(this._plugin) : _festerWeg = null;
  static final Benachrichtigungen instanz =
      Benachrichtigungen._(FlutterLocalNotificationsPlugin());

  /// Fuer Tests: ein eigenes Plugin und eine feste Plattform. Das echte
  /// Plugin ist ein Einzelstueck mit Plattformkanaelen dahinter, und ein
  /// Test auf Linux kann nicht "Windows" sein.
  @visibleForTesting
  Benachrichtigungen.fuerTest({
    required FlutterLocalNotificationsPlugin plugin,
    required MeldeWeg weg,
  })  : _plugin = plugin, // ignore: prefer_initializing_formals
        _festerWeg = weg;

  final FlutterLocalNotificationsPlugin _plugin;
  final MeldeWeg? _festerWeg;
  var _bereit = false;

  /// Ob die Warnung vor einer Fernloeschung gerade steht — siehe
  /// [raeumeAuf], warum Windows das wissen muss.
  var _warnungSteht = false;

  /// Die Plattform, auf der die App gerade laeuft.
  ///
  /// Bei jedem Aufruf neu ausgerechnet und nicht beim Anlegen gemerkt:
  /// Widget-Tests stellen `defaultTargetPlatform` um, und das Einzelstueck
  /// lebt laenger als ein Test.
  MeldeWeg get weg =>
      _festerWeg ?? wegFuer(web: kIsWeb, plattform: defaultTargetPlatform);

  /// Welche Plattform BitDM fuer Meldungen einrichtet.
  ///
  /// `web` MUSS mitgeprueft werden: im Browser auf einem Android-Telefon
  /// meldet `defaultTargetPlatform` android, Kanaele gibt es dort aber keine.
  static MeldeWeg wegFuer({required bool web, required TargetPlatform plattform}) {
    if (web) return MeldeWeg.anderer;
    return switch (plattform) {
      TargetPlatform.android => MeldeWeg.android,
      TargetPlatform.linux => MeldeWeg.linux,
      TargetPlatform.windows => MeldeWeg.windows,
      _ => MeldeWeg.anderer,
    };
  }

  /// Ein einziger Kanal. Mehrere waeren nur dann sinnvoll, wenn sie sich
  /// unterschiedlich stumm schalten liessen — und dafuer muessten sie
  /// unterschiedliche Dinge ankuendigen.
  static const _kanalId = 'bitdm_nachrichten';

  static const _kanal = AndroidNotificationChannel(
    _kanalId,
    'Nachrichten',
    description: 'Hinweis, dass eine neue Nachricht da ist. Ohne Inhalt.',
    importance: Importance.high,
  );

  /// Unter dieser Kennung kennt Windows BitDM: in den Einstellungen unter
  /// "Benachrichtigungen" und in der Registry. NIE AENDERN — wer BitDM dort
  /// stummgeschaltet hat, bekaeme mit einer neuen Kennung ungefragt wieder
  /// Meldungen, und die alte bliebe als Leiche stehen. Steht genauso in
  /// windows/bitdm.iss.
  static const windowsKennung = 'BitDM.Messenger';

  /// Die COM-Kennung, unter der Windows einen Klick auf die Meldung
  /// zurueckmeldet. Eigens fuer BitDM erzeugt; ebenfalls nie aendern.
  static const windowsGuid = 'a11736b7-de2b-4c8a-b870-2d9a054e0c80';

  /// Die Einrichtung fuer alle drei Plattformen auf einmal.
  ///
  /// Linux: `defaultActionName` verlangt das Plugin; es ist die Beschriftung
  /// fuer "auf die Meldung klicken", die die meisten Desktops gar nicht
  /// zeigen. Der Name statt "Oeffnen": er braucht keine Uebersetzung.
  @visibleForTesting
  static const einrichtung = InitializationSettings(
    android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    linux: LinuxInitializationSettings(defaultActionName: 'BitDM'),
    windows: WindowsInitializationSettings(
      appName: 'BitDM',
      appUserModelId: windowsKennung,
      guid: windowsGuid,
    ),
  );

  /// Eine neue Nachricht.
  @visibleForTesting
  static const nachrichtDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      _kanalId,
      'Nachrichten',
      importance: Importance.high,
      priority: Priority.high,
      // Auf dem Sperrbildschirm gar nichts zeigen. Das ist die
      // eigentliche Entscheidung dieser Datei.
      visibility: NotificationVisibility.secret,
      // Keine Vorschau, kein Absender — also auch keine Gruppierung
      // nach Gespraech, die wieder verriete, mit wem.
      showWhen: false,
      category: AndroidNotificationCategory.message,
    ),
    // Wie `category: message` auf Android: der Desktop darf sie als
    // Nachricht einordnen. Kein Bild, keine Knoepfe, kein Inhalt.
    linux: LinuxNotificationDetails(
      category: LinuxNotificationCategory.imReceived,
      urgency: LinuxNotificationUrgency.normal,
    ),
    windows: WindowsNotificationDetails(),
  );

  /// Die Warnung vor einer Fernloeschung.
  @visibleForTesting
  static const warnungDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      _kanalId,
      'Nachrichten',
      importance: Importance.high,
      priority: Priority.high,
      visibility: NotificationVisibility.secret,
      showWhen: false,
      ongoing: true,
    ),
    // Was auf Android `ongoing` ist: sie bleibt stehen, bis sie weggenommen
    // wird. "critical" laesst sie unter Linux nicht von allein verschwinden.
    linux: LinuxNotificationDetails(
      urgency: LinuxNotificationUrgency.critical,
      timeout: LinuxNotificationTimeout.expiresNever(),
    ),
    windows: WindowsNotificationDetails(
      duration: WindowsNotificationDuration.long,
    ),
  );

  /// Der Hinweis auf eine neue Fassung. Niedrige Prioritaet: nichts daran eilt.
  @visibleForTesting
  static const updateDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      _kanalId,
      'Nachrichten',
      importance: Importance.low,
      priority: Priority.low,
      visibility: NotificationVisibility.secret,
      showWhen: false,
    ),
    linux: LinuxNotificationDetails(urgency: LinuxNotificationUrgency.low),
    windows: WindowsNotificationDetails(),
  );

  Future<void> starte() async {
    if (_bereit) return;
    try {
      final ok = await _plugin.initialize(
          settings: einrichtung, onDidReceiveNotificationResponse: _angeklickt);
      // Nur Android kennt Kanaele; anderswo liefert das hier null.
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.createNotificationChannel(_kanal);
      // Windows meldet ein Scheitern als false statt als Wurf. Vorher hiess
      // jede Antwort "bereit" — das bleibt so fuer alle, die null liefern.
      _bereit = ok != false;
    } catch (_) {
      // Kein Plugin (Test, Browser ohne Berechtigung, Apple-Geraet) oder
      // kein Benachrichtigungsdienst auf dem Desktop. Kein Grund, die App
      // deswegen nicht zu starten.
      _bereit = false;
    }
  }

  /// Jemand hat auf eine Meldung geklickt.
  ///
  /// AM PC MUSS BITDM SEIN FENSTER SELBST HOLEN (22.12.2026). Android oeffnet
  /// die App beim Antippen von allein; unter Linux und Windows verschwand nur
  /// die Meldung, und das Fenster blieb hinten.
  void _angeklickt(NotificationResponse antwort) {
    if (weg.amPc) unawaited(Fenster.nachVorn());
  }

  /// Fragt die Erlaubnis an. Ab Android 13 noetig.
  ///
  /// BEWUSST NICHT BEIM START: eine App, die vor dem ersten Bildschirm nach
  /// Benachrichtigungen fragt, bekommt meistens ein Nein. Gefragt wird, wenn
  /// die erste Unterhaltung zustande kommt — dann ist klar, wofuer.
  ///
  /// Windows und Linux fragen nicht: dort schaltet man Meldungen in den
  /// Systemeinstellungen ab, nicht in der App.
  Future<bool> frageErlaubnis() async {
    if (!_bereit) return false;
    try {
      final ok = await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Meldet, dass etwas angekommen ist — ohne zu sagen, was oder von wem.
  ///
  /// [anzahl] ist die Zahl noch nicht gelesener Nachrichten. Mehrere
  /// Meldungen zu stapeln waere schlechter: jede einzelne verriete einen
  /// Zeitpunkt, und aus Zeitpunkten laesst sich ein Gespraechsverlauf
  /// ablesen, auch ohne Inhalt.
  Future<void> zeigeNeueNachricht({required int anzahl, required String text}) async {
    if (!_bereit) return;
    try {
      await _plugin.show(
        // Immer dieselbe Kennung: die neue Meldung ersetzt die alte, statt
        // sich zu stapeln. Jede einzelne verriete sonst einen Zeitpunkt, und
        // aus Zeitpunkten laesst sich ein Gespraechsverlauf ablesen.
        id: 1,
        title: 'BitDM',
        body: text,
        notificationDetails: nachrichtDetails,
      );
      if (kDebugMode) {
        // ignore: avoid_print
        print('Benachrichtigung: $anzahl neue');
      }
    } catch (_) {
      // Verweigerte Erlaubnis oder fehlendes Plugin. Kein Fehler, der
      // irgendwen aufhalten sollte.
    }
  }

  /// Nimmt den Hinweis auf neue Nachrichten weg — beim Zurueckkommen.
  ///
  /// WINDOWS NIMMT EINE EINZELNE MELDUNG NICHT ZURUECK, solange BitDM ohne
  /// Paket (MSIX) installiert ist — so wie mit dem Installer. `cancel(id)`
  /// tut dann nichts, nur "alle weg" wirkt. Ohne das blieb "3 neue
  /// Nachrichten" im Infobereich stehen, laengst nachdem man sie gelesen
  /// hatte. "Alle" heisst aber auch die Warnung vor einer Fernloeschung, und
  /// die soll stehen bleiben, solange der Countdown laeuft (siehe
  /// [zeigeWarnung]). Steht sie, bleibt unter Windows also auch der
  /// Nachrichtenhinweis — das kleinere Uebel.
  Future<void> raeumeAuf() async {
    if (!_bereit) return;
    try {
      await _plugin.cancel(id: 1);
      if (weg == MeldeWeg.windows && !_warnungSteht) await _plugin.cancelAll();
    } catch (_) {}
  }

  /// Die Warnung vor einer Fernloeschung — mit EIGENER Kennung (2). Bis
  /// 25.09.2026 teilte sie sich die 1 mit den Nachrichten: die naechste
  /// Nachricht ersetzte sie, und [raeumeAuf] beim Oeffnen der App nahm sie
  /// weg, obwohl der Countdown weiterlief. Der Text ist neutral (siehe
  /// AppState.fernWarnText); auch diese Meldung ist auf dem Sperrbildschirm
  /// unsichtbar.
  Future<void> zeigeWarnung({required String text}) async {
    if (!_bereit) return;
    try {
      await _plugin.show(
        id: 2,
        title: 'BitDM',
        body: text,
        notificationDetails: warnungDetails,
      );
      _warnungSteht = true;
    } catch (_) {}
  }

  /// Der Hinweis auf eine neue Fassung — EINMAL je Fassung (das merkt sich
  /// AppState), mit eigener Kennung (3), damit er weder eine Nachricht noch
  /// die Warnung ersetzt. Niedrige Prioritaet: nichts daran eilt.
  Future<void> zeigeUpdate({required String text}) async {
    if (!_bereit) return;
    try {
      await _plugin.show(
        id: 3,
        title: 'BitDM',
        body: text,
        notificationDetails: updateDetails,
      );
    } catch (_) {}
  }

  /// Nimmt die Warnung weg — beim Abbruch der Fernloeschung und danach.
  ///
  /// Unter Windows "alle weg", aus demselben Grund wie in [raeumeAuf]. Hier
  /// ist das richtig: abgebrochen wird in der offenen App nach frischer
  /// Anmeldung, und nach dem Loeschen gibt es nichts mehr anzukuendigen.
  Future<void> nimmWarnungWeg() async {
    _warnungSteht = false;
    if (!_bereit) return;
    try {
      await _plugin.cancel(id: 2);
      if (weg == MeldeWeg.windows) await _plugin.cancelAll();
    } catch (_) {}
  }
}
