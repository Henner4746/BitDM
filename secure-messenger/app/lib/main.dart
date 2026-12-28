import 'dart:async';

import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:path_provider/path_provider.dart';

import 'app_state.dart';
import 'core/nah/funk.dart';
import 'core/real_messenger_core.dart';
import 'core/fido/stick_zugang.dart';
import 'core/glas.dart';
import 'core/glas_stand_eigen.dart';
import 'core/material_farben.dart';
import 'core/lock/geraete_fach.dart';
import 'core/lock/key_vault.dart';
import 'core/lock/vault_store.dart';
import 'core/geraetespeicher.dart' show vergissVorigeInstallation;
import 'core/secret_store.dart';
import 'core/browser/adress_wechsel.dart';
import 'core/browser/browser_zugang.dart';
import 'core/browser/dateien_zugang.dart';
import 'core/browser/dateisystem.dart';
import 'core/browser/melder.dart';
import 'core/browser/identitaets_wache.dart';
import 'core/browser/im_browser.dart' show speicherZusage;
import 'core/browser/tab_draht.dart';
import 'core/benachrichtigungen.dart';
import 'core/dateien.dart' show SystemDateiWahl;
import 'core/einladung_eingang.dart';
import 'core/empfang.dart';
import 'core/empfangswecker.dart';
import 'core/passwortmanager.dart';
import 'core/passwortmanager_zugang.dart';
import 'core/push.dart';
import 'core/store/sqlite_zugang.dart' show datenbankFestschreiben;
import 'core/update/update_ablauf.dart';
import 'core/update/update_einrichter.dart';
import 'core/update/update_laden.dart';
import 'core/update/update_schluessel.dart';
import 'fassung.dart';
import 'themen.dart';
import 'oberflaeche/app_thema.dart';
import 'oberflaeche/apple_stil.dart';
import 'oberflaeche/buehne.dart';
import 'oberflaeche/doppeltipp.dart';
import 'oberflaeche/glas_bewegung.dart' show AppleRollen;
import 'oberflaeche/glas_start.dart';
import 'oberflaeche/home.dart';
import 'oberflaeche/lesbar.dart';
import 'oberflaeche/m3_stil.dart';
import 'oberflaeche/meldetexte.dart';
import 'oberflaeche/retro_stil.dart';
import 'oberflaeche/retro_teile.dart';
import 'oberflaeche/sprach_ort.dart';
import 'oberflaeche/tab_hinweis.dart';
import 'oberflaeche/tab_titel.dart';

export 'oberflaeche/app_thema.dart' show anzeigeThema, bitThema;
export 'oberflaeche/einbrennschutz.dart';
export 'oberflaeche/home.dart' show Home, zugriffsZeilen, zeilenArt;

/// Wohin sich die App verbindet, solange niemand in den Einstellungen einen
/// anderen Server waehlt (core/serverwechsel.dart).
///
/// Ueberschreibbar beim Bauen:
///   flutter build apk --dart-define=BITDM_RELAY=https://relay.example.org
///
/// Der Relay darf NIE hinter einem Proxy wie Cloudflare stehen — der saehe
/// sonst zu jeder Verbindung, wer wann mit wem spricht. Genau die Angabe, die
/// diese App vermeiden soll.
const String relayBasis = String.fromEnvironment(
  'BITDM_RELAY',
  defaultValue: 'https://relay.bitdm.net',
);

/// Wo die Anhaenge liegen, wenn es nicht aus dem Relay folgt.
///
/// Leer heisst: aus dem Relay ableiten (relay.X -> dateien.X), wie in jeder
/// Freigabe. Gebraucht wird es fuer den Emulatorlauf gegen den eigenen
/// Rechner: dort laufen Relay (8080) und Lager (8099) unter derselben Adresse
/// auf zwei Ports, und aus 10.0.2.2:8080 laesst sich 8099 nicht erraten.
///   flutter build apk --dart-define=BITDM_RELAY=http://10.0.2.2:8080
///                     --dart-define=BITDM_LAGER=http://10.0.2.2:8099
const String lagerBasis = String.fromEnvironment('BITDM_LAGER');

/// Der Relay als Onion-Dienst — benutzt, wenn "Ueber Tor verbinden" an ist.
///
/// Nur fuer den eingebauten Relay: wer mit einem eigenen BITDM_RELAY baut,
/// bekommt nicht stillschweigend die Onion-Adresse von bitdm.net, sondern
/// gibt seine eigene mit BITDM_RELAY_ONION an (oder keine — dann geht es
/// ueber einen Tor-Ausgang zur normalen Adresse).
const String relayOnion = String.fromEnvironment('BITDM_RELAY_ONION');
// HTTPS SEIT 1.8.1: auch im Onion-Dienst TLS mit dem Zertifikat von
// relay.bitdm.net (Netzweg.zertifikatsName) — der Weg bis Orbot ist sonst ein
// Klartext-Socket, den eine andere App belegen koennte.
const String _relayOnionStandard =
    'https://tpbryhlguq6bhrxzv3qlcqk2ogkrv4hot7auqa54pnmeksaoiwsnuqqd.onion';
Uri? get relayTorUri => relayOnion.isNotEmpty
    ? Uri.parse(relayOnion)
    : (relayBasis == 'https://relay.bitdm.net' ? Uri.parse(_relayOnionStandard) : null);

/// Laeuft die App als Android-App (nicht im Browser auf einem Telefon)?
bool get _aufAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

/// Laeuft sie auf einem iPhone oder iPad (nicht im Browser dort)?
bool get _aufIphone => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

/// [args] sind die Startargumente am Rechner. Gelesen wird daraus nur ein
/// Einladungslink (`bitdm://add/<ID>`, siehe core/einladung_eingang.dart);
/// unter Android und im Browser ist die Liste leer.
Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();

  // EINLADUNGSLINKS VOM START. Im Browser aus der Adresse (/app/#add=<ID>),
  // am Rechner aus den Startargumenten. Android bringt seinen Link selbst
  // ueber den Kanal (Home). Die ID wartet nur im Arbeitsspeicher, bis die
  // App offen ist, und fuellt dann "Kontakt hinzufuegen" vor — mehr nicht.
  final einladungen = Einladungseingang()
    ..nimmId(kIsWeb ? idAusWebAdresse(Uri.base) : idAusStartargumenten(args));

  // Und der Link, der in einem schon offenen Tab aufgeht.
  if (kIsWeb) {
    WidgetsBinding.instance.addObserver(AdressWechsel(einladungen.nimmId));
  }

  // Gefragt wird erst, wenn die Oberflaeche steht (Home.initState), benutzt nur auf Tipp.
  Passwortmanager.dieser = passwortmanagerHier();

  // IM BROWSER ARBEITET NUR EIN TAB (core/browser/tab_waechter.dart). Ist
  // schon einer da, haelt main() HIER an und zeigt nur den Hinweis: weder die
  // Datenbank noch eine Verbindung sind bis dahin aufgemacht.
  final tabs = kIsWeb ? browserTabWaechter() : null;
  if (tabs != null) await warteAufTab(tabs, einladungen);
  if (kIsWeb) await browserDateienBereit();

  // Ein Verzeichnis, das dem Betriebssystem gehoert und nicht in Sicherungen
  // oder in den Dateimanager wandert.
  //
  // IM BROWSER GIBT ES DAS NICHT, und der Versuch war bis zum 30.07.2026 der
  // Grund, warum die Web-Fassung nur eine weisse Seite war. path_provider hat
  // keine Web-Umsetzung — path_provider_web steht nicht in pubspec.lock —, und
  // in Chrome kam an dieser Zeile wortwoertlich:
  //   MissingPluginException(No implementation found for method
  //   getApplicationSupportDirectory on channel plugins.flutter.io/path_provider)
  // Gemessen war zu dem Zeitpunkt: <flutter-view> stand da, aber 0 <canvas>,
  // kein <flt-scene-host>, `indexedDB.databases()` leer und sqlite3mc.wasm nie
  // angefragt — main() starb vor dem ersten Bildaufbau.
  //
  // Der leere Weg ist im Browser kein Notbehelf, sondern das Richtige: der
  // Datenbankpfad ist dort nur ein NAME im virtuellen Dateisystem von
  // package:sqlite3 (siehe Kopf von core/store/sqlite_zugang_web.dart — das
  // VFS liegt in IndexedDB, nicht auf einer Platte).
  final String ablageWeg =
      kIsWeb ? '' : (await getApplicationSupportDirectory()).path;

  // iPhone, erster Start nach dem Laden: was ein frueher geloeschtes BitDM im
  // Schluesselbund liess, geht weg (core/geraetespeicher.dart). Vor allem, was
  // den Schluesselbund liest.
  if (_aufIphone) {
    await vergissVorigeInstallation(ablageWeg, '$ablageWeg/bitdm.db');
  }

  // Solange kein Faktor eingerichtet ist, liegt die Entropie im
  // Schluesselspeicher des Geraets und die App oeffnet ohne Rueckfrage. Mit
  // dem ersten Faktor wandert sie in ein Schluesselfach und ist ohne ihn nicht
  // mehr zu haben — auch nicht mit Root, auch nicht mit der Datei in der Hand.
  final tresor = VaultSecretStore(
    // IM BROWSER GIBT ES KEINE FACHDATEI, sondern einen Eintrag in
    // localStorage. Bis 25.09.2026 stand hier `File(vaultDateiname)` — das
    // uebersetzt, aber schon das erste `existsSync()` wirft im Browser
    // UnsupportedError (io_patch.dart), und `VaultSecretStore.write` fragt
    // genau das zuerst. "Identitaet erstellen" konnte im Browser also nie
    // gelingen. Was im Eintrag steht, ist so wenig geheim wie die Datei: die
    // Faecher sind mit dem Passwort verschluesselt (browser_zugang_web.dart).
    datei: kIsWeb ? null : vaultDateiIn(ablageWeg),
    ablage: kIsWeb ? browserFachAblage(vaultDateiname) : null,
    // IM BROWSER LIEGT DIE ENTROPIE OHNE APP-PASSWORT NUR IM ARBEITSSPEICHER.
    //
    // Das ist eine Entscheidung, keine Luecke. flutter_secure_storage legt
    // sie im Browser zwar AES-GCM-verschluesselt in localStorage ab — aber
    // den AES-Schluessel gleich daneben, im selben localStorage (nachgelesen
    // in flutter_secure_storage_web-2.1.1/lib/flutter_secure_storage_web.dart:
    // generateKey, exportKey('raw'), dann unter "publicKey" abgelegt). Wer
    // das Browserprofil hat, hat damit die zwoelf Woerter, und mit ihnen den
    // Schluessel der Datenbank. "Verschluesselt im Browser gespeichert" waere
    // in dieser Form eine Behauptung, die nichts traegt.
    //
    // Also: ohne Passwort ueberlebt die Identitaet das Neuladen der Seite
    // NICHT, und die Oberflaeche sagt das dauerhaft an (_WebHinweis). Die
    // Datenbank bleibt verschluesselt in IndexedDB liegen und geht mit den
    // zwoelf Woertern wieder auf. MIT App-Passwort wandert die Entropie wie
    // auf dem Rechner in ein Fach, das nur das Passwort oeffnet (Argon2id),
    // und dann bleibt alles ueber den Neustart erhalten — verschluesselt.
    basis: kIsWeb ? InMemorySecretStore() : DeviceSecretStore(),
    jetzt: () => DateTime.now().millisecondsSinceEpoch,
  );

  final core = RealMessengerCore(
    secretStore: tresor,
    databasePath: kIsWeb ? 'bitdm.db' : '$ablageWeg/bitdm.db',
    relayUri: Uri.parse(relayBasis),
    relayUriTor: relayTorUri,
    lagerUri: lagerBasis.isEmpty ? null : Uri.parse(lagerBasis),
  );

  final zustand = AppState(
    core,
    tresor: tresor,
    dateien: kIsWeb ? browserDateiWahl() : const SystemDateiWahl(),
    stickZugang: (weg) => stickOeffner(weg)(),
    // Die Fachschluessel liegen neben der Fachdatei, verschluesselt mit
    // einem Schluessel aus dem gesicherten Bereich des Geraets.
    //
    // Im Browser bleibt der Weg leer und dieser Rueckruf ungenutzt: er gilt nur
    // fuer Geraetesperre und Biometrie, und [_faktorGehtHier] laesst dort nur
    // 'pw' durch — beide Faktoren sind an [_nurAufAndroid] gebunden.
    ablagen: (art) => GeraeteFach(
      art == UnlockFactorKind.deviceCredential
          ? GeraeteArt.geraetesperre
          : GeraeteArt.biometrie,
      verzeichnis: ablageWeg,
    ),
  )
    // DER HINTERGRUNDEMPFANG IST ANDROID. Am Rechner und im Browser gibt es
    // den Kanal bitdm/empfang nicht; mit dem Dienst hier trennte das
    // Verdecken des Fensters die Verbindung und sah danach nur alle 15
    // Minuten nach. Dort bleibt die Leitung einfach stehen.
    ..empfangsDienst = _aufAndroid ? EmpfangsDienst() : null
    ..empfangswecker = _aufAndroid ? Empfangswecker() : null
    //
    // AUF DEM IPHONE BLEIBT SIE NICHT: iOS haelt eine verdeckte App nach ein
    // paar Sekunden an. Damit der Relay sie nicht noch eine Weile fuer
    // erreichbar haelt, trennt BitDM vorher selbst.
    ..verbindungImHintergrund = !_aufAndroid && !_aufIphone
    ..trenntBeimWeglegen = _aufIphone
    ..webPush = browserWebPush()
    // Die Bluetooth-Strecke. Hier angehaengt und nicht im Konstruktor
    // verlangt, weil sie in Tests fehlt: `flutter test` hat keine
    // Plattformkanaele, und ein Pflichtfeld haette jeden Zustandstest an
    // Bluetooth gebunden.
    //
    // IM BROWSER GAR NICHT: `horcheAuf()` legt sich auf den EventChannel
    // bitdm/nahfunk_ereignisse, und den gibt es dort nicht. Gemessen am
    // 30.07.2026 in Chrome, wortwoertlich in der Konsole bei jedem Start:
    // "MissingPluginException(No implementation found for method listen on
    // channel bitdm/nahfunk_ereignisse)". Toedlich war das nicht — der Wurf
    // kommt aus einem unbeobachteten Future und die App baute trotzdem auf —,
    // aber nachbaubar ist Nahfunk im Browser eben auch nicht: Web Bluetooth
    // kennt kein Werben und kein Lauschen. `funk` bleibt also null, und alle
    // Aufrufer pruefen darauf (app_state.dart:1129, 1145, 1169).
    //
    // AUF DEM DESKTOP EBENSO NICHT (seit 25.09.2026): der Kanal existiert nur in
    // NahfunkKanal.kt, und die Windows-Fassung schrieb bei jedem Start dieselbe
    // MissingPluginException ins Protokoll.
    ..funk = _aufAndroid ? (Nahfunk()..horcheAuf()) : null;

  // DER SPERRBILDSCHIRM in der gewaehlten Sprache, im gewaehlten Thema, so gross
  // und kraeftig wie eingestellt. Das steht sonst nur in der Datenbank, und die
  // ist dann noch zu.
  zustand.anzeigeAblage = kIsWeb
      ? browserFachAblage(AnzeigeMerker.dateiname)
      : AnzeigeMerker.ablageIn(ablageWeg);
  await zustand.ladeAnzeige();

  // Benachrichtigungen vorbereiten. Die ERLAUBNIS wird bewusst nicht hier
  // abgefragt: eine App, die vor dem ersten Bildschirm danach fragt, bekommt
  // meistens ein Nein. Gefragt wird, wenn die erste Unterhaltung zustande
  // kommt — dann ist klar, wofuer.
  //
  // NACH [ladeAnzeige]: der Meldungskanal soll gleich in der richtigen Sprache
  // heissen.
  final sprache = zustand.anzeigeSprache ??
      WidgetsBinding.instance.platformDispatcher.locale.languageCode;
  await benenneMeldekanal(sprache == 'de' ? 'de' : 'en');
  browserMelderEinsetzen();
  await Benachrichtigungen.instanz.starte();

  // AUF MAC UND IPHONE VORHER FRAGEN: das Thema "Liquid Glass" gibt es erst mit den Farben
  // des Systems, und das erste Bild soll schon stimmen.
  if (_aufIphone || !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS) {
    await Glas.instanz.frage();
  } else {
    // Ueberall sonst heisst es "Glas", und BitDM zeichnet es selbst.
    await EigenerGlasStand.starte();
  }
  // Und "Material" mit den Farben des Systems.
  await MaterialFarben.instanz.starte();
  for (final thema in bauThemen(
      glas: Glas.instanz.stand.value,
      material: MaterialFarben.instanz.stand.value,
      hoherKontrast: zustand.anzeigeKontrast)) {
    if (thema.id == zustand.anzeigeThemaId) anzeigeThema.value = thema;
  }

  // OHNE BILDSCHIRM GESTARTET: Android hat BitDM geweckt, um nachzusehen (oder
  // ein Anstoss kam, oder das Handy ist neu gestartet). Siehe
  // app_state_empfang.dart und BitdmMaschine.kt.
  final imHintergrund = _aufAndroid && args.contains(hintergrundArgument);
  // Schrift, Zeichen und Brechung von "Glas" sollen im ersten Bild schon da sein. Sieht niemand
  // hin, kommen sie erst mit dem Fenster ([GlasZuerst]).
  if (!imHintergrund) await glasVorDemBild();
  if (imHintergrund) await setzeMeldetexteVomMerkzettel(zustand);
  Benachrichtigungen.instanz.beiAntippen = zustand.nimmAntippen;
  zustand.empfangswecker
      ?.horche(blick: zustand.blick, beiEnde: zustand.empfangBeendet);

  // Die Rueckrufe des Verteilers MUESSEN bei jedem Start stehen, nicht erst
  // wenn der Nutzer etwas einstellt: ein Anstoss kann kommen, bevor er die App
  // ueberhaupt angefasst hat — er kann der Grund fuer diesen Start sein.
  zustand.push = PushAnbindung(
    beiEndpunkt: (e) => unawaited(zustand.nimmPushEndpunkt(e)),
    beiAnstoss: () => unawaited(zustand.beiAnstoss()),
    beiAbmeldung: () => unawaited(zustand.pushAbgemeldet()),
    beiFehlschlag: zustand.pushFehlgeschlagen,
  );

  if (tabs != null) {
    final wache = IdentitaetsWache(
        nurImTab: browserNurHier,
        behalten: ({required eingerichtet}) async => speicherZusage.value =
            await browserSpeicherBehalten(eingerichtet: eingerichtet));
    void pruefe() => wache.pruefe(
          bereit: zustand.bereit,
          hatIdentitaet: zustand.hatIdentitaet,
          hatPasswort: zustand.faktoren.isNotEmpty,
        );
    zustand.addListener(pruefe);
    browserNetzHorchen(zustand.netzGemeldet);
    // DIREKT AM BROWSER und nicht nur ueber MaterialApp: ein verdeckter Tab
    // zeichnet nicht, und gerade dort braucht es die Zahl.
    zustand.addListener(() {
      browserTitel(tabTitel(zustand.ungelesenGesamt));
      browserSymbol(neu: zustand.ungelesenGesamt > 0);
    });
    // Nach dem Abgeben laedt sich der Tab selbst neu. Der Browser fragt dabei
    // nicht noch einmal: das hat der andere Tab schon getan (tab_hinweis.dart).
    void ohneRueckfrage() {
      zustand.removeListener(pruefe);
      browserNurHier(false);
    }

    tabs
      ..beiVerdraengt = ohneRueckfrage
      ..beiAbgabe = () async {
        ohneRueckfrage();
        await zustand.gibAb();
        await BrowserDateisystem.aktiv?.festschreiben();
        await datenbankFestschreiben();
      };
  }

  // DER UPDATER, NUR IM ECHTEN BitDM. Wer mit einem eigenen Relay baut, bekaeme sonst sein
  // Programm durch eines ersetzt, das mit unserem Server redet. Er tut erst etwas, wenn der
  // Relay eine neuere Fassung nennt (core/update/update_ablauf.dart).
  zustand.ebenAktualisiert = args.contains(nachUpdateArgument);
  if (updateProbe || relayBasis == 'https://relay.bitdm.net') {
    if (UpdateEinrichter.hier() case final e?) {
      zustand.update = UpdateAblauf(
          einrichter: e,
          lader: UpdateLader(basis: Uri.parse(updateBasis)),
          schluessel: updateSchluessel,
          eigene: appFassung,
          probe: updateProbe,
          pause: updateProbe ? () => const Duration(seconds: 2) : null)
        ..ebenMisslungen = args.contains(updateMisslungenArgument);
    }
  }
  // "ICH LAUFE", an die Wache unter Linux (linux/runner/update_tausch.cc). HIER, also bevor die
  // Datenbank aufgeht: eine neue Fassung hebt sie vielleicht an, und dann kann die alte sie
  // nicht mehr lesen. Zurueck geht es nur bis zu dieser Stelle.
  if (zustand.ebenAktualisiert) await UpdateEinrichter.frage<void>('gestartet');

  // VOR DEN RUECKRUFEN DES VERTEILERS: ab hier weiss der Zustand, dass
  // niemand hinsieht.
  if (imHintergrund) unawaited(zustand.starteImHintergrund());
  if (_aufAndroid) unawaited(zustand.push!.starte());

  final app = BitApp(state: zustand, einladungen: einladungen);
  runApp(_aufAndroid
      ? Buehne(
          state: zustand, offen: !imHintergrund, oberflaeche: (_) => GlasZuerst(child: app))
      : app);
}

class BitApp extends StatelessWidget {
  const BitApp({super.key, required this.state, this.einladungen});

  final AppState state;

  /// Wo ein Einladungslink vom Start wartet (siehe main).
  final Einladungseingang? einladungen;

  @override
  Widget build(BuildContext context) {
    // LESBARKEIT (lib/oberflaeche/lesbar.dart): Schriftgroesse und "Hoher
    // Kontrast" kommen aus den Einstellungen und gelten fuer die ganze App,
    // auch fuer Dialoge und Blaetter — die haengen unter dem MaterialApp.
    return ListenableBuilder(
      listenable: state,
      builder: (_, _) {
        return ValueListenableBuilder<Thema>(
          valueListenable: anzeigeThema,
          builder: (_, thema, _) => MaterialApp(
            title: kIsWeb ? tabTitel(state.ungelesenGesamt) : 'BitDM',
            debugShowCheckedModeBanner: false,
            // Am Ende einer Liste nachgeben wie bei Apple, nur in diesem Thema.
            scrollBehavior: thema.apple != null && appleHand
                ? const AppleRollen()
                : thema.retro != null ? const RetroRollen() : null,
            // Kalender, Uhr und ihre Knoepfe in der Sprache der App.
            locale: sprachOrt(
                state.anzeigeSprache, WidgetsBinding.instance.platformDispatcher.locale),
            supportedLocales: appSprachen,
            localizationsDelegates: appSprachpakete,
            theme: switch ((lesbarePalette(thema.pal, hoch: state.anzeigeKontrast), thema.apple, thema.m3)) {
              (final p, final apple?, _) => appleThemaDaten(p, apple),
              (_, _, final m3?) => m3.themaDaten,
              _ when thema.retro != null => retroThemaDaten(thema.retro!),
              (final p, _, _) => bitThema(p,
                  dunkel: thema.dunkel, mono: thema.monoSchrift, text: thema.textSchrift),
            },
            // HELL UND DUNKEL WECHSELT MATERIAL OHNE UEBERBLENDEN: das Fenster von Home blendet
            // auch nicht, und ein Dialog darueber haette sonst kurz die alten Farben.
            themeAnimationDuration:
                thema.m3 == null && thema.retro == null ? kThemeAnimationDuration : Duration.zero,
            builder: (context, kind) {
              final schrift = LesbarSkalierer(
                  MediaQuery.textScalerOf(context), schriftFaktorVon(state.anzeigeSchrift));
              return MediaQuery(
                data: MediaQuery.of(context).copyWith(
                    textScaler:
                        thema.apple != null && appleHand ? AppleSkalierer(schrift) : schrift),
                child: AppleStil(
                    farben: thema.apple,
                    child: M3Stil(
                        farben: thema.m3,
                        child: RetroStil(
                            farben: thema.retro,
                            child: DoppeltippSchutz(
                                child: M3Stil.gespiegeltImTest
                                    ? Directionality(textDirection: TextDirection.rtl, child: kind!)
                                    : kind ?? const SizedBox.shrink())))),
              );
            },
            navigatorObservers: [DoppeltippBeobachter()],
            // Statt `home`: diese Seite laesst sich nicht schliessen.
            onGenerateRoute: (s) => s.name == Navigator.defaultRouteName
                ? Grundseite(
                    settings: s,
                    builder: (_) => Home(state: state, einladungen: einladungen))
                : null,
          ),
        );
      },
    );
  }
}
