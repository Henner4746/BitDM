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
// AUF DEM SPERRBILDSCHIRM SICHTBAR (seit 22.12.2026). Bis dahin verbarg BitDM
// dort jede Meldung ganz. Das schuetzte niemanden: im Text steht nichts, was
// ein Fremder nicht wissen duerfte — aber wer sein Telefon auf den Tisch legt,
// hielt BitDM fuer kaputt, weil es nie etwas sagte. Wer auch "BitDM, Neue
// Nachricht" nicht zeigen will, stellt es in den Systemeinstellungen ab. Die
// Warnung vor einer Fernloeschung und der Hinweis auf eine neue Fassung
// bleiben verborgen.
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
// Alle Wege bleiben auf dem Geraet: Linux spricht ueber D-Bus mit dem
// Benachrichtigungsdienst des Desktops, Windows ueber die eigene
// Toast-Schnittstelle, der Mac ueber die Mitteilungszentrale. Kein Netz, kein Dienst von aussen.
//
// WINDOWS SCHREIBT DABEI IN DIE REGISTRY (das Plugin, beim Start): unter
// HKCU\Software\Classes\AppUserModelId\<windowsKennung> Name und
// Rueckruf-Kennung, unter HKCU\...\PushNotifications\Backup\<windowsKennung>
// die Grundeinstellung. Ohne das zeigt Windows einer App ohne Paket keine
// Meldung. Der Installer raeumt die Schluessel beim Deinstallieren weg
// (windows/bitdm.iss, [Registry]).

import 'dart:async';
import 'dart:io' show File, Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'fenster.dart';

/// Wohin die Meldungen gehen.
///
/// [anderer] sind der Browser und das iPhone: dort richtet BitDM nichts
/// Eigenes ein. AUF DEM IPHONE WAERE ES EIN LEERES VERSPRECHEN: iOS haelt eine
/// verdeckte App nach Sekunden an, sie erfaehrt also nichts, was sie melden
/// koennte. Nach der Erlaubnis zu fragen, ohne je zu melden, laesst BitDM.
enum MeldeWeg {
  android,
  linux,
  windows,
  mac,
  anderer;

  /// Am PC zaehlt fuers Melden, ob das FENSTER den Fokus hat — nicht nur,
  /// ob die App offen ist. Siehe `AppState.fensterFokus`.
  bool get amPc =>
      this == MeldeWeg.linux || this == MeldeWeg.windows || this == MeldeWeg.mac;
}

class Benachrichtigungen {
  Benachrichtigungen._(this._plugin) : _festerWeg = null;

  /// Nicht `final`, damit ein Test ein eigenes einsetzen kann ([fuerTest]).
  static Benachrichtigungen instanz =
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

  // Die Kennungen. Jede Art hat ihre eigene, und jede ersetzt nur sich
  // selbst: es steht nie mehr als EINE je Art da. 2 und 3 sind die
  // Fernloeschung und die neue Fassung.
  static const _nachricht = 1;
  static const _vielleicht = 4;
  static const _anfrage = 5;
  static const _zusage = 6;
  static const _empfang = 7;
  static const _gruppe = 11;

  /// Welche der [_hinweise] gerade stehen, soweit dieser Lauf das weiss.
  final _stehen = <int>{};
  static const _hinweise = [_vielleicht, _anfrage, _zusage, _empfang, _gruppe];

  /// Eine Meldung wurde angetippt. Uebergeben wird die Kennung, die ihr
  /// mitgegeben wurde (melde_ziele.dart), oder null.
  void Function(String? marke)? beiAntippen;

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
      TargetPlatform.macOS => MeldeWeg.mac,
      _ => MeldeWeg.anderer,
    };
  }

  /// Ein einziger Kanal. Mehrere waeren nur dann sinnvoll, wenn sie sich
  /// unterschiedlich stumm schalten liessen — und dafuer muessten sie
  /// unterschiedliche Dinge ankuendigen.
  static const _kanalId = 'bitdm_nachrichten';

  ///
  /// NAME UND BESCHREIBUNG IN DER SPRACHE DER APP ([benenneKanal]). Mit
  /// derselben Kennung angelegt, aendert Android an einem Kanal nur diese
  /// beiden; Ton und Wichtigkeit bleiben, wie der Nutzer sie eingestellt hat.
  /// Der Name in den Details unten zaehlt nur, wenn es den Kanal nicht gibt.
  var _kanal = const AndroidNotificationChannel(
    _kanalId,
    'Nachrichten',
    importance: Importance.high,
  );

  /// Wie der Kanal in den Einstellungen von Android heisst. Vor [starte] nur
  /// gemerkt, danach gleich umbenannt. Wirft nie.
  Future<void> benenneKanal({required String name, required String beschreibung}) async {
    if (_kanal.name == name && _kanal.description == beschreibung) return;
    _kanal = AndroidNotificationChannel(
      _kanalId,
      name,
      description: beschreibung,
      importance: Importance.high,
    );
    if (!_bereit) return;
    try {
      await _legeKanalAn();
    } catch (_) {
      // Dann heisst er weiter wie vorher; melden geht trotzdem.
    }
  }

  /// Nur Android kennt Kanaele; anderswo geschieht hier nichts.
  Future<void> _legeKanalAn() async => _plugin
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(_kanal);

  /// Unter dieser Kennung kennt Windows BitDM: in den Einstellungen unter
  /// "Benachrichtigungen" und in der Registry. NIE AENDERN — wer BitDM dort
  /// stummgeschaltet hat, bekaeme mit einer neuen Kennung ungefragt wieder
  /// Meldungen, und die alte bliebe als Leiche stehen. Steht genauso in
  /// windows/bitdm.iss.
  static const windowsKennung = 'BitDM.Messenger';

  /// Die COM-Kennung, unter der Windows einen Klick auf die Meldung
  /// zurueckmeldet. Eigens fuer BitDM erzeugt; ebenfalls nie aendern.
  static const windowsGuid = 'a11736b7-de2b-4c8a-b870-2d9a054e0c80';

  /// Die Einrichtung fuer alle vier Plattformen auf einmal.
  ///
  /// Linux: `defaultActionName` verlangt das Plugin; es ist die Beschriftung
  /// fuer "auf die Meldung klicken", die die meisten Desktops gar nicht
  /// zeigen. Der Name statt "Oeffnen": er braucht keine Uebersetzung.
  @visibleForTesting
  static InitializationSettings get einrichtung => InitializationSettings(
    // EINFARBIG (res/drawable/ic_meldung.xml). Mit dem bunten App-Symbol stand
    // in der Statusleiste ein weisses Quadrat.
    android: const AndroidInitializationSettings('ic_meldung'),
    linux: LinuxInitializationSettings(
        defaultActionName: 'BitDM',
        defaultIcon: !kIsWeb && defaultTargetPlatform == TargetPlatform.linux
            ? linuxSymbol(Platform.resolvedExecutable)
            : null),
    windows: const WindowsInitializationSettings(
      appName: 'BitDM',
      appUserModelId: windowsKennung,
      guid: windowsGuid,
    ),
    // OHNE HIER ZU FRAGEN: die Vorgabe des Pakets fragte beim Start nach der
    // Erlaubnis. Gefragt wird in [frageErlaubnis]. Kein Zaehler am Dock-Symbol:
    // den sieht jeder, der am Bildschirm vorbeigeht.
    macOS: const DarwinInitializationSettings(
      requestAlertPermission: false,
      requestSoundPermission: false,
      requestBadgePermission: false,
      defaultPresentBadge: false,
    ),
  );

  /// Das Symbol der Meldung unter Linux: data/bitdm.png im Ordner von
  /// [programm], dasselbe wie am Fenster (linux/runner/fenster.cc). Ohne das
  /// zeigte der Desktop ein allgemeines Info-Zeichen. Fehlt die Datei, bleibt
  /// es dabei.
  ///
  /// ALS file://-ADRESSE: so steht es in der Vorgabe von freedesktop.org, und
  /// so geht es auch mit einem Leerzeichen im Pfad.
  @visibleForTesting
  static LinuxNotificationIcon? linuxSymbol(String programm) {
    final bild = File('${File(programm).parent.path}/data/bitdm.png');
    return bild.existsSync() ? FilePathLinuxIcon(bild.absolute.uri.toString()) : null;
  }

  /// Eine neue Nachricht.
  @visibleForTesting
  static const nachrichtDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      _kanalId,
      'Nachrichten',
      importance: Importance.high,
      priority: Priority.high,
      // Auch auf dem Sperrbildschirm lesbar: der Text ist neutral. Siehe
      // oben, "Auf dem Sperrbildschirm sichtbar".
      visibility: NotificationVisibility.public,
      // Keine Vorschau, kein Absender — also auch keine Gruppierung
      // nach Gespraech, die wieder verriete, mit wem. EINE GRUPPE TRAEGT SIE
      // TROTZDEM: ohne buendelt Android sie von selbst mit "Empfangsbereit"
      // (EmpfangsDienst.kt), und ein Tipp auf das Buendel oeffnet nur die
      // Liste statt des Chats (Nachttest r3, 22.12.2026).
      groupKey: 'nachricht',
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

  /// Alles, was BitDM ueber sich selbst sagt: es wartet vielleicht etwas,
  /// jemand moechte schreiben, der Empfang ist schwaecher als eingestellt.
  ///
  /// `onlyAlertOnce`: kommt dieselbe Meldung noch einmal, waehrend sie schon
  /// dasteht, klingelt nichts. Ein Verteiler, der zehnmal anstoesst, soll
  /// nicht zehnmal Laerm machen.
  @visibleForTesting
  static const hinweisDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      _kanalId,
      'Nachrichten',
      importance: Importance.high,
      priority: Priority.high,
      visibility: NotificationVisibility.public,
      groupKey: 'hinweis',
      showWhen: false,
      onlyAlertOnce: true,
    ),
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
        settings: einrichtung,
        onDidReceiveNotificationResponse: _angeklickt,
      );
      await _legeKanalAn();
      // Windows meldet ein Scheitern als false statt als Wurf. Vorher hiess
      // jede Antwort "bereit" — das bleibt so fuer alle, die null liefern.
      //
      // AM MAC HEISST FALSE NICHTS: dort gibt das Paket die Antwort auf die
      // Frage nach der Erlaubnis zurueck, und gefragt wird hier mit Absicht
      // nicht ([einrichtung]) — also immer false. Bis 24.12.2026 kam am Mac
      // deshalb nie eine Meldung, und die Einstellungen wussten von nichts.
      _bereit = ok != false || weg == MeldeWeg.mac;
    } catch (_) {
      // Kein Plugin (Test, Browser ohne Berechtigung, iPhone) oder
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
    beiAntippen?.call(antwort.payload);
  }

  /// Fragt die Erlaubnis an. Ab Android 13 noetig.
  ///
  /// BEWUSST NICHT BEIM START: eine App, die vor dem ersten Bildschirm nach
  /// Benachrichtigungen fragt, bekommt meistens ein Nein. Gefragt wird, wenn
  /// die erste Unterhaltung zustande kommt — dann ist klar, wofuer.
  ///
  /// Windows und Linux fragen nicht: dort schaltet man Meldungen in den
  /// Systemeinstellungen ab, nicht in der App. macOS fragt einmal, wie Android. Der Browser fragt selbst —
  /// aber nur, wenn man ihn darum bittet, und das tat BitDM bis 22.12.2026
  /// nicht: im Browser kam deshalb nie eine Meldung.
  Future<bool> frageErlaubnis() async {
    if (!_bereit) return false;
    try {
      if (kIsWeb) {
        return await _plugin
                .resolvePlatformSpecificImplementation<
                    WebFlutterLocalNotificationsPlugin>()
                ?.requestNotificationsPermission() ??
            false;
      }
      if (weg == MeldeWeg.mac) {
        return await _plugin
                .resolvePlatformSpecificImplementation<
                    MacOSFlutterLocalNotificationsPlugin>()
                ?.requestPermissions(alert: true, sound: true) ??
            false;
      }
      final ok = await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Ob BitDM gerade melden darf. Null heisst: laesst sich nicht sagen —
  /// dann behauptet die Oberflaeche auch nichts.
  Future<bool?> darfMelden() async {
    if (!_bereit) return null;
    try {
      if (kIsWeb) {
        final web = _plugin.resolvePlatformSpecificImplementation<
            WebFlutterLocalNotificationsPlugin>();
        return web == null
            ? null
            : web.permissionStatus == WebNotificationPermission.granted;
      }
      if (weg == MeldeWeg.mac) {
        return (await _plugin
                .resolvePlatformSpecificImplementation<
                    MacOSFlutterLocalNotificationsPlugin>()
                ?.checkPermissions())
            ?.isEnabled;
      }
      if (weg != MeldeWeg.android) return null;
      return await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.areNotificationsEnabled();
    } catch (_) {
      return null;
    }
  }

  /// Ob die App gerade durch das Antippen einer Meldung aufging, und die
  /// Kennung dieser Meldung. [beiAntippen] erfaehrt davon nichts: da gab es
  /// noch niemanden, der horchte.
  Future<String?> startMarke() async {
    if (!_bereit || weg != MeldeWeg.android) return null;
    try {
      final d = await _plugin.getNotificationAppLaunchDetails();
      if (d == null || !d.didNotificationLaunchApp) return null;
      return d.notificationResponse?.payload;
    } catch (_) {
      return null;
    }
  }

  Future<void> _zeigeHinweis(int id, String text, String? marke) async {
    if (!_bereit) return;
    try {
      await _plugin.show(
        id: id,
        title: 'BitDM',
        body: text,
        notificationDetails: hinweisDetails,
        payload: marke,
      );
      _stehen.add(id);
    } catch (_) {
      // Keine Erlaubnis. Dass es daran liegt, sagt die Oberflaeche
      // ([darfMelden]).
    }
  }

  /// Bei GESPERRTER App kam ein Anstoss: es wartet vielleicht etwas. Mehr
  /// weiss BitDM nicht — ohne Schluessel gibt der Relay nichts heraus.
  Future<void> zeigeVielleicht({required String text}) =>
      _zeigeHinweis(_vielleicht, text, null);

  /// Jemand moechte schreiben. Ohne zu sagen, wer.
  Future<void> zeigeAnfrage({required String text, String? marke}) =>
      _zeigeHinweis(_anfrage, text, marke);

  /// Eine eigene Anfrage wurde angenommen.
  Future<void> zeigeZusage({required String text, String? marke}) =>
      _zeigeHinweis(_zusage, text, marke);

  /// Jemand hat einen in eine Gruppe aufgenommen, oder man verwaltet jetzt
  /// eine. Ohne den Namen der Gruppe und ohne zu sagen, wer.
  Future<void> zeigeGruppe({required String text, String? marke}) =>
      _zeigeHinweis(_gruppe, text, marke);

  /// Der Empfang im Hintergrund ist schwaecher als eingestellt.
  Future<void> zeigeEmpfang({required String text}) =>
      _zeigeHinweis(_empfang, text, null);

  /// Meldet, dass etwas angekommen ist — ohne zu sagen, was oder von wem.
  ///
  /// [anzahl] ist die Zahl noch nicht gelesener Nachrichten. Mehrere
  /// Meldungen zu stapeln waere schlechter: jede einzelne verriete einen
  /// Zeitpunkt, und aus Zeitpunkten laesst sich ein Gespraechsverlauf
  /// ablesen, auch ohne Inhalt.
  ///
  /// [marke] ist die Kennung fuers Antippen (melde_ziele.dart).
  Future<void> zeigeNeueNachricht(
      {required int anzahl, required String text, String? marke}) async {
    if (!_bereit) return;
    try {
      await _plugin.show(
        // Immer dieselbe Kennung: die neue Meldung ersetzt die alte, statt
        // sich zu stapeln. Jede einzelne verriete sonst einen Zeitpunkt, und
        // aus Zeitpunkten laesst sich ein Gespraechsverlauf ablesen.
        id: _nachricht,
        title: 'BitDM',
        body: text,
        notificationDetails: nachrichtDetails,
        payload: marke,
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
  ///
  /// [auchFremde]: auch Hinweise, die ein frueherer Lauf hinterlassen hat und
  /// von denen dieser nichts weiss — beim Oeffnen der App.
  Future<void> raeumeAuf({bool auchFremde = false}) async {
    if (!_bereit) return;
    try {
      await _plugin.cancel(id: _nachricht);
      for (final id in _hinweise) {
        // [_vielleicht] zeigt auch Android selbst (Oeffnungshinweis.kt), und
        // davon weiss [_stehen] nichts.
        if (auchFremde ||
            (id == _vielleicht && weg == MeldeWeg.android) ||
            _stehen.contains(id)) {
          await _plugin.cancel(id: id);
        }
      }
      _stehen.clear();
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
