// home.dart — der Hauptbildschirm: Home, sein Zustand (_HomeState) mit
// Lebenszyklus, Sperren und Aufraeumen, und die Bedienbar-Huelle.
//
// Aus main.dart herausgeloest, Zeichen fuer Zeichen (docs/MAIN-DART-AUFTEILUNG.md).
// Die Bildschirme und Bausteine von _HomeState stehen spaeter als Teile
// (part) in home/*.dart.

import 'dart:async';
import 'dart:convert' show utf8;
import 'dart:io' show File, IOException, Platform, Process;
import 'dart:math' as math;
import 'dart:ui' as ui show Gradient;
import 'package:flutter/foundation.dart'
    show ValueListenable, kDebugMode, kIsWeb, defaultTargetPlatform, listEquals, TargetPlatform, setEquals;
import 'package:flutter/gestures.dart' show DragStartBehavior, GestureBinding, PointerScrollEvent;
import 'package:flutter/cupertino.dart'
    show
        CupertinoDatePicker,
        CupertinoDatePickerMode,
        CupertinoTextThemeData,
        CupertinoTheme,
        CupertinoThemeData;
import 'package:flutter/material.dart' hide ConnectionState, showDialog;
import 'package:flutter/widgets.dart' as flutter show ConnectionState;
import 'package:flutter/rendering.dart'
    show
        BoxHitTestResult,
        BoxParentData,
        RenderCustomMultiChildLayoutBox,
        RenderObjectVisitor,
        RenderShiftedBox;
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/physics.dart' show SpringDescription, SpringSimulation, Tolerance;
import 'package:flutter/semantics.dart' show CustomSemanticsAction, OrdinalSortKey;
import 'package:flutter/services.dart';
import '../app_state.dart';
import '../core/messenger_core.dart';
import '../core/net/relay_client.dart' show RelayAbsage;
import '../core/real_messenger_core.dart';
import '../core/app_lock.dart';
import '../core/chat_export.dart';
import '../core/chat_vorschau.dart';
import '../core/fido/client_pin.dart';
import '../core/fido/stick_zugang.dart';
import '../core/lock/hardware_key_factor.dart';
import '../core/lock/unlock_factor.dart';
import '../core/lock/passwort_staerke.dart';
import '../core/lock/geraete_fach.dart';
import '../core/lock/key_vault.dart';
import '../core/lock/vault_store.dart';
import '../core/browser/browser_zugang.dart';
import '../core/browser/im_browser.dart';
import '../core/dateien.dart' show GewaehlteDatei;
import '../core/anhang/offener_versand.dart';
import '../core/sprache.dart';
import '../core/suchwort.dart';
import '../core/links.dart';
import '../core/teilen.dart';
import '../core/update/update_ablauf.dart';
import '../core/update/update_art.dart';
import '../core/update/update_liste.dart' show UpdateDatei;
import '../core/benachrichtigungen.dart';
import '../bewegung.dart';
import '../masse.dart';
import '../core/crypto/wordlist_english.dart';
import '../core/crypto/address.dart';
import '../core/einladung.dart';
import '../core/einladung_eingang.dart';
import '../core/empfang.dart';
import '../core/freund_einladen.dart';
import '../core/ansagen.dart';
import '../core/bearbeiten.dart';
import '../core/feldnamen.dart';
import '../core/fenster.dart';
import '../core/fenster_fokus.dart';
import '../core/glas.dart';
import '../core/material_farben.dart';
import '../core/geheime_ablage.dart';
import '../core/fern_codewort.dart';
import '../core/meldung.dart';
import '../core/passwortmanager.dart';
import '../core/push.dart';
import '../core/nutzungsregeln.dart';
import '../core/qr_bild.dart';
import '../core/qr_kamera.dart';
import '../core/wallet/adresse.dart';
import '../core/wallet/esplora.dart'
    show EsploraFehler, EsploraUnerreichbar, WalletOhneNetz, esploraUrlTaugt;
import '../core/wallet/sendefehler.dart';
import '../core/wallet/transaktion.dart';
import '../core/wallet/vermerk.dart';
import '../core/wallet/wallet.dart';
import '../core/wallet/woerter.dart';
import '../core/verbindungstest.dart';
import '../core/web_push.dart';
import '../core/webseite.dart';
import '../core/woerter_probe.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data.dart';
import '../emoji_schrift.dart';
import '../texte/hilfe.dart'
    show hilfeFragen, hilfeVersteckt, hilfeKuerzelAnzahl;
import '../texte/hilfe_suche.dart' show einstSuchform, hilfeSuche, suchwoerter;
import '../texte/notlage.dart' show Notlage, notlage, notlageWege;
import '../texte/hilfe_worte.dart' show einstMehrWorte;
import '../geraete_seite.dart';
import '../fassung.dart';
import '../formatierung.dart';
import '../core/crypto/teilgeheimnis.dart';
import '../core/store/encrypted_database.dart' show DatabaseUnlockException;
import '../schluesselbild.dart';
import '../themen.dart';
import '../painters.dart';
import '../fido_probe_screen.dart';
import '../qr_scan_screen.dart';
import '../server_seite.dart';
import '../core/id_finden.dart';
import '../core/qr_aus_bild.dart';
import '../kamera_foto_screen.dart';
import 'app_thema.dart';
import 'apple_bogen.dart';
import 'apple_gleiten.dart';
import 'apple_halten.dart';
import 'apple_haptik.dart';
import 'apple_spiegel.dart';
import 'apple_stil.dart';
import 'apple_teile.dart';
import 'apple_zeichen.dart';
import 'glas_bewegung.dart';
import 'glas_ebene.dart';
import 'glas_eigen.dart';
import 'glas_guete.dart';
import 'glas_rand.dart';
import 'glas_schrift.dart';
import 'systemschrift.dart';
import 'browser_menue.dart';
import 'chat_gesten.dart';
import 'doppeltipp.dart';
import 'einbrennschutz.dart';
import 'feldname.dart';
import 'eingabetaste.dart';
import 'geheim_feld.dart';
import 'geprueftes_bild.dart';
import 'home/einladen_blatt.dart';
import 'home/ios_hinweis.dart';
import 'leisten_saeule.dart';
import 'lesbar.dart';
import 'm3_fenster.dart';
import 'm3_stil.dart';
import 'm3_teile.dart';
import 'retro_stil.dart';
import 'retro_teile.dart';
import 'retro_zeichen.dart';
import 'markierbar.dart';
import 'meldung.dart';
import 'listenzeit.dart';
import 'meldetexte.dart';
import 'stick_meldung.dart';
import 'tor_hinweis.dart';
import 'verlaufsliste.dart';
import 'zustellhinweis.dart';

part 'home/bedienbar.dart';
part 'home/rahmen.dart';
part 'home/thema.dart';
part 'home/bausteine.dart';
part 'home/apple_rahmen.dart';
part 'home/apple_bausteine.dart';
part 'home/apple_chat.dart';
part 'home/apple_hand.dart';
part 'home/apple_info.dart';
part 'home/apple_liste.dart';
part 'home/apple_wallet.dart';
part 'home/apple_woerter.dart';
part 'home/apple_zeit.dart';
part 'home/glas_teile.dart';
part 'home/m3_rahmen.dart';
part 'home/m3_bausteine.dart';
part 'home/m3_liste.dart';
part 'home/m3_chat.dart';
part 'home/m3_einst.dart';
part 'home/m3_seiten.dart';
part 'home/m3_sperre.dart';
part 'home/m3_info.dart';
part 'home/m3_einstieg.dart';
part 'home/m3_kontakt.dart';
part 'home/m3_dialoge.dart';
part 'home/m3_wallet.dart';
part 'home/retro_bausteine.dart';
part 'home/retro_rahmen.dart';
part 'home/retro_liste.dart';
part 'home/retro_chat.dart';
part 'home/retro_einst.dart';
part 'home/retro_sperre.dart';
part 'home/sperre.dart';
part 'home/zugriff.dart';
part 'home/notfall.dart';
part 'home/ostereier.dart';
part 'home/identitaet.dart';
part 'home/passwortmanager.dart';
part 'home/teile_verteilen.dart';
part 'home/wiederherstellung.dart';
part 'home/verschluesselung.dart';
part 'home/schluessel_pruefung.dart';
part 'home/chatliste.dart';
part 'home/chatsuche.dart';
part 'home/listenkarten.dart';
part 'home/update_karte.dart';
part 'home/kontakt_neu.dart';
part 'home/kontaktweg.dart';
part 'home/leitung.dart';
part 'home/spitznamen.dart';
part 'home/gruppen.dart';
part 'home/verteiler.dart';
part 'home/gruppen_hinweise.dart';
part 'home/unterhaltung.dart';
part 'home/nachricht.dart';
part 'home/haken.dart';
part 'home/vorlesen.dart';
part 'home/verlauf_teile.dart';
part 'home/restzeit.dart';
part 'home/geplant.dart';
part 'home/links_oeffnen.dart';
part 'home/befehle.dart';
part 'home/eingabe_dialog.dart';
part 'home/zahlung.dart';
part 'home/melden.dart';
part 'home/wallet.dart';
part 'home/wallet_teile.dart';
part 'home/wallet_zahlung.dart';
part 'home/anhaenge.dart';
part 'home/anhang_mehr.dart';
part 'home/sprach_blase.dart';
part 'home/eingabe_senden.dart';
part 'home/knopf_paar.dart';
part 'home/fotos.dart';
part 'home/datei_vorschau.dart';
part 'home/tor_karte.dart';
part 'home/einst_uebersicht.dart';
part 'home/einstellungen.dart';
part 'home/sicherung_ablauf.dart';
part 'home/nahbereich.dart';
part 'home/hilfe.dart';
part 'home/mehr_dazu.dart';
part 'home/tastatur.dart';
part 'home/navigation.dart';
part 'home/alte_daten.dart';
part 'home/browser_start.dart';
part 'home/einstieg.dart';
part 'home/erster_kontakt.dart';
part 'home/woerter_sichern.dart';
part 'home/blockieren.dart';
part 'home/einladungslink.dart';
part 'home/teilen.dart';
part 'home/sperre_frage.dart';
part 'home/hinweis_erlaubnis.dart';
part 'home/meldung_ziel.dart';
part 'home/gruppen_mitglied.dart';
part 'home/server.dart';
part 'home/beistand.dart';

class Home extends StatefulWidget {
  const Home({super.key, required this.state, this.einladungen});

  final AppState state;

  /// Wo Einladungslinks vom Start warten (main.dart). Ohne: ein eigener,
  /// leerer Eingang — auf Android fuellt ihn der Kanal trotzdem.
  final Einladungseingang? einladungen;

  /// Die Uhr fuer [_HomeState._vergissHalbeWoerter]. Im Test eine gestellte.
  @visibleForTesting
  static DateTime Function() jetzt = DateTime.now;

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver, TickerProviderStateMixin {
  // ── Felder des Kerns: Bildschirm, Lebenszyklus, Zustand (home.dart)

  /// Ob der Schutz fuer den Woerter-Bildschirm gerade angemeldet ist.
  bool _phraseGeschuetzt = false;

  /// Was beim letzten Horchen galt — um den WECHSEL zu erkennen, nicht den
  /// Zustand.
  bool _warGesperrt = false;

  bool _hatteIdentitaet = false;

  // ── Felder von home/tastatur.dart

  /// Faengt den Tastaturfokus ein, wenn ihn sonst niemand hat.
  ///
  /// WARUM DAS NOETIG IST. Tastenereignisse laufen vom fokussierten Knoten nach
  /// OBEN. Hat in der App nichts den Fokus, liegt er auf dem FocusScope der
  /// Route — und das ist ueber [_mitTasten]. Escape und Eingabe kamen dort nie
  /// an, solange niemand vorher geklickt oder getabbt hatte, also genau in dem
  /// Moment, in dem man sie zuerst probiert.
  ///
  /// `skipTraversal`, damit Tab nicht auf diesem unsichtbaren Knoten anfaengt,
  /// sondern beim ersten echten Bedienelement.
  final _tastenFokus =
      FocusNode(debugLabel: 'Tastenfang', skipTraversal: true);

  /// Fuer welchen Bildschirm [_sorgeFuerFokus] den Fokus schon gesetzt hat.
  String? _zuletztFokussiert;

  // ── Felder von home/identitaet.dart

  /// Was der Passwortmanager in Schritt 2 zuletzt gesagt hat, oder null.
  PmStand? _pmErgebnis;

  /// Ob das letzte "Los geht’s" scheiterte: dann steht auf 'onboard',
  /// dass nichts angelegt wurde ([doCreate]).
  bool _anlegenGescheitert = false;

  // ── Felder von home/einstieg.dart

  /// Der Fuss mit den Knoepfen im Einstieg, und wie weit seine Oberkante ueber
  /// dem unteren Rand liegt. Fuer [_meldungsRand].
  final _fussSchluessel = GlobalKey(debugLabel: 'Fuss des Einstiegs');

  double _fussOben = 0;

  // ── Felder von home/erster_kontakt.dart

  /// Ob in Schritt 3 schon etwas geteilt wurde: dann heisst der leise Weg
  /// "Weiter" und nicht mehr "Überspringen".
  bool _erstGeteilt = false;

  /// Ob "Kontakt hinzufuegen" aus Schritt 3 aufging: dorthin fuehrt Zurueck.
  bool _addVonErstkontakt = false;

  // ── Felder von home/woerter_sichern.dart

  /// Die Karte "Sichere deine zwölf Wörter" ist fuer diesen Lauf weggetippt.
  bool _woerterKarteZu = false;

  /// Ob die Identitaet erst in diesem Lauf angelegt oder zurueckgeholt wurde:
  /// dann wartet die Karte "App-Passwort" bis zum naechsten Start.
  bool _ebenEingerichtet = false;

  /// Die Frage nach dem ersten Austausch wird nach diesem Bild gestellt.
  bool _woerterFrageGeplant = false;

  // ── Felder von home/rahmen.dart

  /// Haelt die offene Unterhaltung zusammen, wenn das Fenster ueber die Grenze
  /// zwischen einer und zwei Spalten gezogen wird ([_unterhaltungsFlaeche]).
  final _chatSchluessel = GlobalKey(debugLabel: 'Unterhaltung');

  /// Haelt das Schreibfeld zusammen, wenn "/theme" mitten im Satz die ganze
  /// Oberflaeche wechselt: ohne ihn ginge die Tastatur ins Leere.
  final _feldSchluessel = GlobalKey(debugLabel: 'Schreibfeld');


  /// Die Reiterleiste und ihre gemessene Hoehe, fuer [_meldungsRand].
  final _navSchluessel = GlobalKey(debugLabel: 'Reiterleiste');

  double _navHoehe = 0;

  /// Die Zeile "… geplante Nachricht" im Chat, und wie weit ihre Oberkante ueber
  /// dem unteren Rand liegt (0: nicht da). Auch fuer [_meldungsRand].
  ///
  /// KEIN GlobalKey: in "Liquid Glass" steht die Zeile beim Wechseln kurz zweimal da.
  BuildContext? _geplantOrt;

  double _geplantOben = 0;

  // ── Felder von home/navigation.dart

  /// In welche Richtung zuletzt gewechselt wurde. Steuert, von welcher Seite
  /// der neue Bildschirm hereinkommt.
  int _richtung = 1;

  // ── Felder von home/thema.dart

  /// Das Thema, VON dem gerade gewechselt wird, oder null.
  Thema? _vonThema;

  // In initState angelegt, NICHT faul: ein `late final` mit Initialisierer
  // entstuende sonst erst in dispose() — und wollte dort einen Ticker von
  // einem Baum, den es nicht mehr gibt.
  late final AnimationController _wechsel;

  Timer? _wanderTakt;

  String? _gemeldetesThema;

  /// Ob die naechste Themenaenderung aus einer Wahl in den Einstellungen
  /// kommt. Nur dann wird uebergeblendet; beim Start und nach dem Entsperren
  /// gilt das gespeicherte Thema sofort (siehe [_uebernimmEinstellungen]).
  bool _themaGewaehlt = false;

  int? _gemeldetesWandern;

  /// Die zuletzt angehobene Palette (siehe lib/oberflaeche/lesbar.dart), damit
  /// die vielen Zugriffe auf [p] pro Bild nicht jedes Mal rechnen.
  Pal? _lesbarVon;
  bool _lesbarHoch = false;

  /// Mac oder iPhone mit einem Sensor am gesicherten Bereich ([_faktorGehtHier]).
  bool _touchIdHier = false;

  /// Was er erkennt. Danach heisst es auf dem iPhone Face ID oder Touch ID ([t]).
  BiometrieSorte? _bioSorte;

  /// Mac: das Fenster ist weg, was immer Flutter sagt ([Fenster.horche]).
  bool _fensterWeg = false;

  /// Nur Mac: ob die Screenshot-Sperre hier verlaesslich ist.
  bool _macSperre = false;
  Pal? _lesbarErgebnis;

  /// Siehe [_mitPalette].
  Pal? _palDarin;

  // ── Nur im Thema "Liquid Glass" (home/apple_*.dart)

  GlasStand _glasStand = Glas.instanz.stand.value;

  /// Wie hoch der Kopf in "Liquid Glass" gerade ist. Gesetzt, waehrend der Inhalt
  /// darunter gebaut wird ([_AppleRahmen._appleInhalt]).
  double _appleKopfHoehe = 0;

  /// Dasselbe fuer die Leiste unten, nur unter dem Finger (home/apple_hand.dart).
  double _appleFussHoehe = 0;

  // ── Nur im Thema "Material" (home/m3_*.dart)

  /// Hell oder dunkel und die Farben des Systems.
  MaterialStand _materialStand = MaterialFarben.instanz.stand.value;

  /// Je Seite: wie weit sie gerollt ist. Daran haengt der kleine Titel im Kopf und sein Grund.
  final _m3Gerollt = <String, ValueNotifier<double>>{};
  final _m3Feste = <String, GlobalKey>{};

  /// Das Glas des Fensters.
  final _glas = GlasFormen();

  /// Unter dem Finger: wie weit die Chatliste gerollt ist (home/apple_hand.dart).
  late final _handLauf = ScrollController();

  /// Der Knopf "nach unten" steht auf dem Glas, die Liste darunter.
  final _nachUntenStand = ValueNotifier<({int neue, VoidCallback tun})?>(null);

  /// iPhone: ob der Verlauf eben nach unten gerollt wurde ([_AppleChat._verlaufRollt]).
  final _pfeilRollt = ValueNotifier(false);
  Timer? _pfeilZeit;

  // ── Felder von home/zugriff.dart

  /// Welche Zeile im Zugriffs-Bildschirm gerade arbeitet.
  ///
  /// Ohne diese Anzeige sieht ein Antippen aus wie ein Antippen ins Leere —
  /// und genau so wurde es am 25.07.2026 gemeldet.
  String? laeuftZeile;

  // ── Felder von home/notfall.dart

  final codeCtl = TextEditingController();

  /// Ob das letzte "Alles löschen" abbrach: dann sagt es die Rueckfrage, die
  /// dafuer wieder aufgeht ([doWipe]).
  bool _loeschenGescheitert = false;


  /// Gerade wird alles geloescht ([doWipe]).
  bool _loescht = false;

  // ── Felder von home/update_karte.dart

  /// Gerade wird eine neue Fassung eingerichtet ([_UpdateKarten._neuStarten]).
  bool _richtetEin = false;

  /// Was ein Neustart hier abschneiden wuerde und AppState nicht sehen kann
  /// ([AppState.updateHindernisOben]). Ausgewaehlte Fotos stehen in einem eigenen Fenster vor
  /// allem anderen, an "Neu starten" kommt dann niemand.
  UpdateHindernis? _updateHindernisHier() => _aufnahmeSeit != null
      ? UpdateHindernis.aufnahme
      : _bearbeitungsZiel != null || _bezugOffen?.bearbeitung == true
          ? UpdateHindernis.bearbeitung
          : _sendetGerade || _teilen.wartend != null
              ? UpdateHindernis.versand
              : null;

  /// Zeichnet den Balken nach, solange eine Fernloeschung laeuft — einmal je
  /// Minute, in der letzten Minute jede Sekunde. Ohne Wecker stand "10 Min."
  /// bis zur Loeschung da.
  Timer? _fernAnzeigeTakt;

  // ── Felder von home/verschluesselung.dart

  /// Die Pruefnummer der offenen Unterhaltung. Wird beim Oeffnen des
  /// Verschluesselungs-Blatts geladen — sie zu berechnen kostet 5200 Runden
  /// SHA-512 und lohnt nicht auf Vorrat.
  SafetyNumber? pruefnummer;

  String? pruefnummerFehler;

  // ── Felder von home/schluessel_pruefung.dart

  /// Ob der eigene Pruef-QR im Verschluesselungs-Blatt aufgeklappt ist.
  bool _pruefQrZeigen = false;

  /// Was der letzte Scan eines Pruef-QR ergab: null (noch keiner), true
  /// (passt) oder false (passt nicht).
  bool? _qrAbgleich;

  // ── Felder von home/unterhaltung.dart

  /// Ob die Schreibzeile beim letzten Tastendruck mit "/" begann.
  bool _warBefehl = false;

  /// Welcher Befehl der Liste mit den Pfeiltasten gewaehlt ist, und ob Escape
  /// sie zugemacht hat (befehle.dart).
  int? _befehlStelle;
  bool _befehleZu = false;

  /// Welche der angehefteten Nachrichten die Leiste gerade zeigt.
  int _angeheftetStelle = 0;

  /// Die Entwuerfe je Unterhaltung: der ungesendete Text und worauf er
  /// antwortet. Der des offenen Chats hinkt dem Feld etwas hinterher
  /// ([_sichereEntwurf]).
  Map<String, Entwurf> get _entwuerfe => st.entwuerfe;

  /// Sichert den Entwurf, sobald das Tippen kurz ruht ([_sichereEntwurf]).
  Timer? _entwurfTakt;

  // ── Felder von home/nachricht.dart

  /// Wann eine eintreffende Nachricht sich zu entschluesseln begann.
  final Map<String, DateTime> _entschluesseltSeit = {};

  /// Ergebnis von "Pruefen" an einem Zahlungsbeleg, je Nachricht.
  final Map<String, String> _belegPruefung = {};

  // ── Felder von home/anhaenge.dart

  Timer? _aufnahmeTakt;

  // ── Felder von home/einladungslink.dart

  /// Wo ein Einladungslink wartet, bis die App ihn zeigen darf.
  late final Einladungseingang _einladungen =
      widget.einladungen ?? Einladungseingang();

  /// Der Draht zu Android, oder null.
  EinladungsKanal? _einladungsKanal;

  /// Ob nach dem naechsten Bild schon ein Blick auf den wartenden Link
  /// geplant ist ([_planeEinladung]).
  bool _einladungGeplant = false;

  /// Die ID, die zuletzt aus einem Link ins Feld kam — fuer den Hinweis
  /// darunter. Faellt weg, sobald im Feld etwas anderes steht.
  String? _einladungsId;

  // ── Felder von home/hinweis_erlaubnis.dart und home/meldung_ziel.dart

  /// Ob BitDM melden darf. Null: unbekannt, dann sagt die Oberflaeche nichts.
  bool? _hinweiseAn;
  bool _hinweisFrageOffen = false;

  /// "Einschalten" fuehrte nirgends hin; dann steht der Weg als Text da.
  bool _hinweisWegFehlt = false;
  bool _sprungGeplant = false;

  /// Die Frage "Auch für andere weiterreichen?" steht gerade da oder wird
  /// gleich gestellt (home/nahbereich.dart).
  bool _weiterFrageOffen = false;

  // ── Felder von home/teilen.dart

  /// Was aus einer anderen App geteilt wurde und noch auf Chat oder Senden
  /// wartet. Gehoert der Oberflaeche wie der Entwurf im Eingabefeld: ein
  /// Sperren behaelt es, ein Loeschen der Identitaet nicht.
  late final TeilenAblauf _teilen;

  // ── Felder, die mehrere Teile benutzen

  String _screen = 'onboard';

  /// Siehe [_AppleHand._mitSchirm].
  String? _schirmDarin;

  String get screen => _schirmDarin ?? _screen;
  set screen(String s) {
    if (s == _screen) return;
    // DIE RICHTUNG HIER und nicht in go(): Chat, Treffer der Suche und Wiederherstellen setzen
    // den Bildschirm selbst.
    final von = reiter.indexOf(_screen), nach = reiter.indexOf(s);
    _richtung = von >= 0 && nach >= 0
        ? (nach > von ? 1 : -1)
        : _tiefe(s) >= _tiefe(_screen)
            ? 1
            : -1;
    _wechselZahl++;
    _davor = _screen;
    _perTaste = HardwareKeyboard.instance.logicalKeysPressed.any(const [
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.numpadEnter,
      LogicalKeyboardKey.space,
      LogicalKeyboardKey.escape,
    ].contains);
    _screen = s;
  }

  /// Woher es zuletzt kam, und ob eine Taste den Wechsel ausgeloest hat ([_haltNachTaste]).
  String _davor = '';
  bool _perTaste = false;

  /// Wie oft der Bildschirm gewechselt hat. Der erste nach dem Start steht einfach da.
  int _wechselZahl = 0;

  String? _chat;

  /// Die offene Unterhaltung. Ein Wechsel tauscht den Entwurf im Eingabefeld
  /// aus ([_wechsleEntwurf], unterhaltung.dart) — an JEDER Stelle, die den
  /// Chat setzt, ohne dass sie daran denken muss.
  String? get chat => _chat;

  set chat(String? neu) {
    if (neu == _chat) return;
    _wechsleEntwurf(_chat, neu);
    if (_aufnahmeSeit != null) unawaited(_haltAufnahmeAn());
    _chat = neu;
  }

  bool sheet = false, panic = false, wiped = false, copied = false;

  /// Wann die zwoelf Woerter auf 'phrase' zuletzt kopiert wurden: solange die
  /// Ablage sie noch haelt, steht der Hinweis unter dem Knopf (identitaet.dart,
  /// _woerterKopierknopf). NICHT WIE OFT: bis 25.12.2026 stand er nach "Wörter
  /// noch einmal zeigen" wieder da, obwohl die Ablage laengst leer war.
  DateTime? woerterKopiert;

  /// Der Passwortmanager ist gerade dran: ein zweiter Tipp tut nichts.
  bool _pmLaeuft = false;

  /// Zaehlt weiter, sobald ein laufendes Holen nichts mehr gilt: weggegangen, gesperrt, geloescht.
  int _pmLauf = 0;

  /// Die zwoelf Woerter im Feld kamen aus dem Passwortmanager (home/passwortmanager.dart).
  bool _pmGeholt = false;

  /// Was das letzte "Anfrage senden" bewirkt hat; null, solange es nichts zu
  /// sagen gibt. Bis 15.10.2026 ein bool, und "wahr" hiess immer "Anfrage
  /// gesendet" — siehe [Hinzugefuegt].
  ///
  /// MIT DER KENNUNG DES KONTAKTS: wie es um die Anfrage JETZT steht, sagt
  /// der Kontakt und nicht dieses Ergebnis (kontakt_neu.dart, _anfrageKarte).
  ({Hinzugefuegt art, String? id})? reqErgebnis;

  /// Ob der Nutzer gerade selbst etwas abgeschickt hat. Dann folgt die Liste
  /// auch von weit oben ([Verlaufsliste.eigene]).
  ///
  /// GEMESSEN, NICHT ERSCHLOSSEN. Erst stand hier "ist die letzte Nachricht
  /// von mir" — das faellt um, sobald das Gegenueber schnell antwortet: dann
  /// ist die letzte Nachricht die Antwort, und das eigene Senden zaehlte
  /// ploetzlich als fremdes Eintreffen. Beim Testen sprang die Zaehlung um
  /// zwei statt um eins, und daran war es zu sehen.
  bool _selbstGeschrieben = false;

  /// Siehe [Verlaufsliste.ansEnde].
  int _ansEndeNr = 0;

  /// Die Sprache: gewaehlt (in den Einstellungen gespeichert) oder die des
  /// Systems. Bis 25.09.2026 stand hier fest 'en', und nichts davon ueberlebte
  /// einen Neustart — wer Deutsch wollte, stellte es jedes Mal neu ein.
  String lang = _systemSprache;

  static String get _systemSprache =>
      WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'de' ? 'de' : 'en';

  // ═════════════════════════════════════════════════════════════ Themen
  //
  // Siehe lib/themen.dart. Hier liegt nur, welches gerade gilt und wie weit
  // ein Wechsel ist.

  List<Thema> _themen = bauThemen(
      glas: Glas.instanz.stand.value, material: MaterialFarben.instanz.stand.value);

  late Thema _thema = _themen.first;

  String? enroll;

  /// Was beim Sperren zuletzt schiefging, im Klartext fuer den Nutzer.
  String? lockFehler;

  /// Warum sich der Empfang nicht umstellen liess (Einstellungen, Empfang).
  String? empfangFehler;

  /// Ob der Sperrbildschirm den Ausweg zeigt: die zwoelf Woerter und das
  /// Zuruecksetzen (home/sperre.dart). Gilt nur, solange gesperrt ist.
  bool _sperrHilfe = false;

  /// iPhone in "Liquid Glass": ob die lange Erklaerung am Sperrschirm aufgeklappt ist.
  bool _sperrMehr = false;

  /// Ob am Sperrbildschirm gerade etwas geoeffnet wird. Argon2id rechnet im
  /// Browser spuerbar lang, und ein zweites Druecken stiesse alles noch
  /// einmal an.
  bool _oeffnetGerade = false;

  /// Fuer die Passwortfelder: das auf dem Sperrbildschirm oder das erste beim
  /// Einrichten, und das zweite beim Einrichten. Knoten statt `autofocus`,
  /// weil im Fenster schon der Tastenfang den Fokus hat (siehe
  /// [_sorgeFuerFokus]).
  final _pwFokus = FocusNode();

  /// "Entsperren" unter dem Passwortfeld (home/sperre.dart, [_zeigeEntsperrKnopf]).
  final _entsperrKnopf = GlobalKey();
  final _pwFokus2 = FocusNode();

  /// Ob das Passwort, das gerade eingerichtet wird, das alte ersetzt.
  bool _pwErsetzt = false;

  /// Ob gerade ein Passwort-Fach angelegt wird (siehe [_passwortAnlegen]).
  bool _pwLaeuft = false;

  /// Was bei der Wiederherstellung schiefging, im Klartext.
  String? restoreFehler;

  /// Wie der Stick angeschlossen ist. Einstecken ist der Standard: der Kontakt
  /// kann dabei nicht abreissen, und beim Anlegen sind zwei Beruehrungen
  /// noetig — bei NFC ist das die haeufigste Fehlerquelle.
  StickWeg stickWeg = StickWeg.usb;

  /// Woran gerade gearbeitet wird. Null heisst: nichts laeuft.
  String? stickSchritt;

  final draftCtl = TextEditingController();

  /// Worauf die naechste Nachricht antwortet, oder welche gerade bearbeitet
  /// wird. Hoechstens eines von beiden: eine Bearbeitung antwortet nicht neu.
  Message? _antwortZiel;

  Message? _bearbeitungsZiel;

  /// Eines davon, solange nur die Kennung da ist und die Nachricht noch aus der
  /// Ablage kommt ([_holeBezug]).
  ({String chat, String id, bool bearbeitung})? _bezugOffen;

  /// Zeigt die Chatliste das Archiv statt der gewoehnlichen Unterhaltungen?
  bool _zeigeArchiv = false;

  /// Wie weit die Einstellungen gerollt waren (knopf_paar.dart, [_MerktStelle]).
  double _einstellungenStelle = 0;

  /// Dasselbe fuer jede Gruppe darin (home/einst_uebersicht.dart).
  final _einstStellen = <String, double>{};

  /// Das Suchfeld der Einstellungen.
  final einstSuchCtl = TextEditingController();

  /// Welche Einstellung nach einem Treffer ins Bild rollt und aufleuchtet.
  String? _einstZiel;

  /// Welche Frage der Hilfe schon offen ist, wenn man aus der Suche oder von einem
  /// "Mehr dazu" kommt.
  String? _hilfeOffen;

  /// Die Suche in der Hilfe: erst da, wenn jemand auf die Lupe tippt.
  bool _hilfeSucht = false;
  final hilfeSuchCtl = TextEditingController();
  final _hilfeSuchFokus = FocusNode();

  /// Von welcher Seite es in die Hilfe oder den Verbindungstest ging: dorthin fuehrt Zurueck.
  String _einstVon = 'set';

  /// Ob die Sammelzeile "3 offene Anfragen" aufgeklappt ist (kontaktweg.dart).
  bool _eigeneAnfragenOffen = false;

  final suchCtl = TextEditingController();

  /// Fuer Strg + F (home/tastatur.dart, [_zurSuche]).
  final _suchFokus = FocusNode(debugLabel: 'Suche');

  final addCtl = TextEditingController();

  /// Was zuletzt in [addCtl] stand, siehe [_addGeaendert].
  String _addZuletzt = '';
  /// Der Name, den man beim Hinzufuegen gleich mitgibt (home/kontaktweg.dart).
  final nameCtl = TextEditingController();

  /// Nur fuer den sichtbaren Fokusrahmen der beiden mehrzeiligen Felder.
  ///
  /// Beide liegen in einem Container, der den Rahmen zeichnet und vom Feld
  /// darin nichts weiss. Ohne diese Knoten sah man auf einem leeren Feld
  /// nicht, dass es am Zug ist — mit Tab-Bedienung ist das der Unterschied
  /// zwischen bedienbar und nicht.
  final _phraseFokus = FocusNode();

  final _addFokus = FocusNode();

  /// Linux: ob das Fenster den Fokus hat (core/fenster_fokus.dart).
  late final _fensterFokus = FensterFokus(_beiFensterFokus);

  /// Der Fokus der Schreibzeile (home/unterhaltung.dart).
  ///
  /// EIN EIGENER KNOTEN, damit wir ihn zurueckholen koennen: bis 22.12.2026
  /// gehoerte er dem Feld selbst, und nach jedem Senden, nach einem Befehl und
  /// nach einer Fehlermeldung war er weg. Der naechste Satz ging ins Leere,
  /// ein "?" oeffnete die Tastenhilfe.
  final _entwurfFokus = FocusNode();

  /// Ob gerade eine Nachricht angenommen wird. Der Text bleibt solange im
  /// Feld stehen, und ein zweites Eingabe wuerde ihn noch einmal schicken.
  bool _sendetGerade = false;

  /// Seit wann aufgenommen wird, oder null.
  DateTime? _aufnahmeSeit;

  /// In welcher Unterhaltung. DORT gehoert die Aufnahme hin, auch wenn
  /// inzwischen eine andere offen ist.
  String? _aufnahmeChat;

  /// Ob die laufende Aufnahme als Einmal-Ansicht hinausgeht (Schalter "1×").
  bool _spracheEinmal = false;

  /// Einmal-Ansichten, die gerade aufgehen (siehe oeffneEinmal).
  final _einmalGehtAuf = <(String, String)>{};

  String _filter = 'alle';

  // setState IST @protected. Die Bildschirme und Bausteine stehen als
  // `extension on _HomeState` in home/*.dart (part); jeder Aufruf von dort
  // gaebe die Warnung invalid_use_of_protected_member, und die CI bricht bei
  // Warnungen ab. Dieser Override tut nichts anderes als State.setState.
  @override
  void setState(VoidCallback fn) => super.setState(fn);

  AppState get st => widget.state;

  @override
  void initState() {
    super.initState();
    // Der Kern verbindet nur nach, solange die App sichtbar ist. Im
    // Hintergrund weiterzuprobieren waere der schnellste Weg, den Akku zu
    // leeren; das gehoert an den Vordergrunddienst, den es noch nicht gibt.
    // DIE ZEICHEN VOR DEN MENUEPUNKTEN, in jedem Thema (glas_schrift.dart).
    if (eigenesGlas) {
      unawaited(GlasSchriften.ladeZeichen().then((neu) => neu && mounted ? setState(() {}) : null));
    }
    WidgetsBinding.instance.addObserver(this);
    _fensterFokus.hoere();
    if (_glasHier) {
      Glas.instanz.stand.addListener(_glasGeaendert);
      unawaited(Glas.instanz.frage());
      unawaited(_frageTouchId());
    } else {
      // Den Stand fuellt core/glas_stand_eigen.dart, wo BitDM das Glas selbst zeichnet.
      Glas.instanz.stand.addListener(_glasGeaendert);
    }
    if (_amMac) {
      Feldnamen.horche();
      Ansagen.horche();
      Bearbeiten.horche();
      Fenster.horche(seite: _ausDemMenue, sichtbar: (da) {
        if (!mounted || _fensterWeg == !da) return;
        _fensterWeg = !da;
        // Zurueck: hat es den Fokus, wird daraus `resumed`; sonst liegt es
        // offen hinter etwas anderem. Auch dann ist es wieder da, und die
        // Sperrfrist wird geprueft ([AppState.vordergrund]).
        final stand = WidgetsBinding.instance.lifecycleState;
        didChangeAppLifecycleState(da
            ? AppLifecycleState.resumed
            : AppLifecycleState.hidden);
        if (da && stand == AppLifecycleState.inactive) st.fensterFokus(false);
      });
      unawaited(Fenster.sperreMoeglichAmMac().then((ja) {
        if (mounted && ja != _macSperre) setState(() => _macSperre = ja);
      }));
    }
    _wechsel = AnimationController(vsync: this)
      ..addListener(_wechselTakt)
      ..addStatusListener((z) {
        if (z == AnimationStatus.completed && mounted) {
          setState(() => _vonThema = null);
          anzeigeThema.value = _thema;
        }
      });
    // Geteiltes aus anderen Apps: gleich beim Start nachsehen (die App kann
    // durch das Teilen erst gestartet worden sein), danach meldet der Kanal.
    // VOR dem Horchen am Zustand: [_aktualisiere] greift schon darauf zu.
    _teilen = TeilenAblauf(const SystemTeilenQuelle())..addListener(_teilenGeaendert);
    unawaited(_teilen.pruefe());
    st.addListener(_aktualisiere);
    st.frageOhneBereinigung = _frageMetadaten;
    st.updateHindernisOben = _updateHindernisHier;
    // Schon das erste Bild so, wie es zuletzt war (main.dart, ladeAnzeige).
    if (anzeigeThema.value.id == st.anzeigeThemaId) {
      _thema = _gewaehltesThema;
      _ziehThemaNach();
    }
    lang = st.anzeigeSprache ?? lang;
    // Material You: hell und dunkel und die Farben des Systems, jetzt und bei jeder Aenderung.
    MaterialFarben.instanz.stand.addListener(_materialGeaendert);
    unawaited(MaterialFarben.instanz.starte());
    // Ob es einen Mikrofonknopf gibt, entscheidet die Plattform — einmal
    // gefragt, beim Start.
    unawaited(st.pruefeSprache());
    // Ebenso, ob die zwoelf Woerter in einen Passwortmanager koennen.
    unawaited(Passwortmanager.dieser.frage().then((_) {
      if (mounted && Passwortmanager.dieser.weg != PmWeg.keiner) setState(() {});
    }));
    // Der Rahmen der beiden mehrzeiligen Felder haengt am Fokus, also muss ein
    // Fokuswechsel neu zeichnen lassen.
    //
    // NUR IM FENSTER, und das ist keine Vorsicht, sondern der Punkt: auf dem
    // Telefon tippt man IMMER ins Feld, um zu schreiben. Dort waere jeder
    // Fokuswechsel ein setState des ganzen _HomeState — Einbrennschutz-Transform
    // und kompletter Neubau — fuer eine Rahmenfarbe, die dort niemand bestellt
    // hat. Die Farbe selbst haengt an derselben Weiche (wiederherstellenScreen
    // und addScreen), damit Android Pixel fuer Pixel bleibt, wie es war.
    if (_imFenster) {
      _phraseFokus.addListener(_aktualisiere);
      _addFokus.addListener(_aktualisiere);
      FocusManager.instance.addListener(_fokusNachfassen);
      FocusManager.instance.addLateKeyEventHandler(_spaeteTaste);
    }
    addCtl.addListener(_addGeaendert);
    _setzeMeldetexte();
    // Einladungslinks: vom Start (main.dart) und jeder spaetere — von Android,
    // oder am Rechner von einem zweiten Start, der sich hier meldet.
    _einladungen.addListener(_einladungAngekommen);
    if (!kIsWeb) {
      _einladungsKanal = EinladungsKanal()..horche(_einladungen.nimmLink);
    }
    _starte();
  }

  /// Ein Einladungslink ist angekommen. Neu bauen genuegt: das plant den
  /// Blick darauf ([_planeEinladung]) und zeigt auf Sperr- und Startbildschirm,
  /// dass er wartet.
  ///
  /// HIER UND NICHT IN home/einladungslink.dart: ein Horcher muss sich beim
  /// Abbau wieder abmelden lassen, und das geht nur mit derselben Methode.
  /// Eine Methode aus einer Extension ergibt bei jedem Abgreifen eine neue.
  void _einladungAngekommen() {
    if (mounted) setState(() {});
  }

  /// DIE AUSKUNFT UNTER "ANFRAGE SENDEN" GEHOERT ZU DER ID, DIE IM FELD
  /// STAND. Aendert sich das Feld, geht sie weg: "Steht schon in deinen
  /// Kontakten" stand sonst auch unter der naechsten, ganz anderen ID.
  void _addGeaendert() {
    // Auch ein Cursorsprung meldet sich hier.
    if (addCtl.text == _addZuletzt) return;
    _addZuletzt = addCtl.text;
    if (!mounted) return;
    if (reqErgebnis != null) setState(() => reqErgebnis = null);
    st.vergissAdressFehler();
  }

  /// Startet den Zustand und waehlt danach den ersten Bildschirm — beim
  /// Oeffnen und ueber "Erneut versuchen", wenn der Schluesselspeicher zu war
  /// (AppState.schluesselspeicherZu) oder ein zweites Fenster die Datenbank
  /// hatte (AppState.schonOffen).
  void _starte() {
    st.boot().then((_) {
      if (!mounted) return;
      // Wer schon eine Identitaet hat, sieht das Onboarding nicht wieder.
      setState(() => screen = st.hatIdentitaet ? 'chats' : 'onboard');
      unawaited(_leseHinweise());
      _bioFaellig = st.gesperrt;
      _frageBioVonSelbst();
    });
  }

  void _aktualisiere() {
    if (!mounted) return;
    // GERADE ZUGESPERRT ODER GELOESCHT: alles, was UEBER dem Bildschirm liegt,
    // muss mit. Der Sperrbildschirm ersetzt nur den Inhalt von Home — ein
    // offener Dialog, ein Blatt, das Einmal-Bild oder die Teile der zwoelf
    // Woerter lagen bis hierher als eigene Route DARUEBER und blieben
    // sichtbar und bedienbar.
    final gesperrtJetzt = st.gesperrt;
    final identitaetJetzt = st.hatIdentitaet;
    final gesperrtWorden = gesperrtJetzt && !_warGesperrt;
    final entsperrtWorden = !gesperrtJetzt && _warGesperrt;
    final geloeschtWorden = st.bereit && !identitaetJetzt && _hatteIdentitaet;
    _warGesperrt = gesperrtJetzt;
    _hatteIdentitaet = identitaetJetzt;
    if (gesperrtWorden || geloeschtWorden) _raeumeOberflaecheAuf(geloescht: geloeschtWorden);
    if (entsperrtWorden) unawaited(_holeBezug());
    // DIE IDENTITAET IST WEG — dann auch die Woerter aus der Zwischenablage,
    // falls sie dort noch stehen. Nach einer Panik- oder Fernloeschung holten
    // sie sonst genau das zurueck, was gerade geloescht wurde. Beim SPERREN
    // nicht: die App sperrt im Hintergrund, und das ist der Moment, in dem
    // jemand die Woerter in seinen Passwortmanager einfuegt.
    if (geloeschtWorden) unawaited(GeheimeAblage.raeumeJetzt());
    // Was geteilt wurde, gehoerte zur alten Identitaet.
    if (geloeschtWorden) unawaited(_teilen.verwirfAlles());
    // MIT DEM LETZTEN CHAT SCHLIESST SICH DAS ARCHIV: zurueckgeholt, entfernt
    // oder verlassen. Die leere Liste danach sah aus, als waeren alle Chats weg.
    if (_zeigeArchiv && _imArchiv == 0) _zeigeArchiv = false;
    _bezugWieErJetztIst();
    if (geloeschtWorden) {
      // Filter und Suche der alten Identitaet gehoeren nicht zur neuen.
      _filter = 'alle';
      _zeigeArchiv = false;
      _eigeneAnfragenOffen = false;
      // Ein wartender Einladungslink auch nicht: nach einer Panik- oder
      // Fernloeschung soll die App aussehen wie frisch installiert.
      _einladungen.vergiss();
      // Und die Entwuerfe: ungesendeter Text der alten Identitaet hat in der
      // neuen nichts verloren — auch nicht im Speicher.
      _entwuerfe.clear();
      _entwurfTakt?.cancel();
      // 'creating' ausgenommen: dort loescht der Nutzer selbst, und was
      // danach kommt, steht schon fest ([doWipe], [_machPlatzFuerWoerter]).
      if (screen != 'creating') _wieFrischInstalliert();
    }
    // DIE IDENTITAET IST WEG — etwa durch eine Fernloeschung, die ablief,
    // waehrend die Chatliste offen war. Dann gehoert der Bildschirm zum
    // Anfang, nicht zu Unterhaltungen, die es nicht mehr gibt.
    if (st.bereit && !st.hatIdentitaet && !st.gesperrt &&
        const {'chats', 'chat', 'id', 'set'}.contains(schirmArt(screen))) {
      screen = 'onboard';
      chat = null;
    }
    _planeFernAnzeige();
    _uebernimmEinstellungen();
    // IM BROWSER MIT GERADE GESETZTEM PASSWORT zugesperrt, waehrend die zwoelf
    // Woerter dastanden: die sind danach vergessen, und die Seite waere leer.
    // Dann geht es mit Schritt 3 weiter; die Karte ueber den Chats bleibt.
    if (entsperrtWorden && screen == 'phrase' && st.frischePhrase == null) {
      _zumErstenKontakt();
    }
    // NICHT NUR BEIM BAUEN: ohne Fenster zeichnet Flutter nichts.
    _meldeLeiste();
    setState(() {});
    _frageBioVonSelbst();
  }

  // ── Felder mit Geheimnissen: _raeumeOberflaecheAuf (gleich darunter) leert
  //    sie beim Sperren und Loeschen.

  final stickPinCtl = TextEditingController();

  final pwCtl = TextEditingController();

  final pwCtl2 = TextEditingController();

  final phraseCtl = TextEditingController();

  /// Meldet der Menueleiste, wenn BitDM eine Minute ohne Verbindung ist.
  Timer? _leisteTakt;

  /// Nur Mac: was das Zeichen in der Menueleiste zeigt.
  ///
  /// GESPERRT BLEIBT ES STEHEN, WIE ES WAR: die Einstellung liegt in der
  /// Datenbank, und die ist dann zu. Aber es sagt, dass nichts ankommt, denn den
  /// Sperrbildschirm sieht bei geschlossenem Fenster niemand.
  void _meldeLeiste() {
    _leisteTakt?.cancel();
    if (!_amMac) return;
    final gesperrt = st.gesperrt && st.hatIdentitaet;
    final seit = st.hatIdentitaet && !gesperrt ? st.ohneNetzSeit : null;
    // Ein kurzer Aussetzer ist keine Zeile wert. IST DIE MINUTE UM, SAGT DAS NIEMAND:
    // lehnt der Relay ab, meldet AppState bis zu 20 Minuten lang nichts.
    final rest = seit == null
        ? null
        : const Duration(minutes: 1) - DateTime.now().difference(seit);
    if (rest != null && rest > Duration.zero) _leisteTakt = Timer(rest, _meldeLeiste);
    unawaited(Fenster.menueleiste(
        an: gesperrt ? null : st.hatIdentitaet && st.einstellungen.menueleiste,
        oeffnen: t('n_apple.leisteOeffnen'),
        beenden: t('n_apple.leisteBeenden'),
        gesperrt: gesperrt,
        hinweis: gesperrt
            ? t('n_apple.leisteGesperrt')
            : seit != null && rest! <= Duration.zero
                ? t('n_apple.leisteOhneNetz').replaceFirst('{zeit}', zeitVon(seit))
                : null));
  }

  /// Schliesst alles, was ueber dem Bildschirm liegt, und vergisst, was
  /// eingetippt oder angezeigt war — beim Sperren und beim Loeschen.
  void _raeumeOberflaecheAuf({bool geloescht = false}) {
    // Das Kamerafenster gehoert dem Mac, der Navigator kennt es nicht.
    if (_amMac) unawaited(QrKamera.schliesse());
    // Gleich geht auch die Frage nach dem Weiterreichen zu. Das ist keine
    // Antwort (home/nahbereich.dart).
    _weiterFrageOffen = false;
    try {
      Navigator.maybeOf(context)?.popUntil((r) => r.isFirst);
    } catch (_) {
      // Mitten in einem anderen Navigatorschritt: dann eben ein Bild spaeter.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.maybeOf(context)?.popUntil((r) => r.isFirst);
      });
    }
    ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
    Melder.raeume();
    sheet = false;
    panic = false;
    lockFehler = null;
    empfangFehler = null;
    _sperrHilfe = false;
    _sperrMehr = false;
    enroll = null;
    stickSchritt = null;
    laeuftZeile = null;
    pruefnummer = null;
    pruefnummerFehler = null;
    _pruefQrZeigen = false;
    _qrAbgleich = null;
    // Der angefangene Text bleibt im Feld (siehe unten), also auch, wozu er
    // gehoert — aber nur die Kennung. Ohne sie ginge der Rest einer Antwort
    // nach dem Entsperren ohne Zitat hinaus und eine halbe Bearbeitung als neue
    // Nachricht.
    final bezug = _bearbeitungsZiel ?? _antwortZiel;
    if (!st.gesperrt) {
      _bezugOffen = null;
    } else if (bezug != null) {
      _bezugOffen =
          (chat: bezug.chatId, id: bezug.id, bearbeitung: _bearbeitungsZiel != null);
    }
    _antwortZiel = null;
    _bearbeitungsZiel = null;
    suchCtl.clear();
    _belegPruefung.clear();
    _einstellungenStelle = 0;
    _einstStellen.clear();
    einstSuchCtl.clear();
    _einstZiel = _hilfeOffen = null;
    _hilfeSucht = false;
    hilfeSuchCtl.clear();
    stickPinCtl.clear();
    pwCtl.clear();
    pwCtl2.clear();
    // AUCH DIE ANDEREN EINGABEN mit Geheimem darin: eine eingetippte
    // Kontaktadresse, das Codewort der Fernloeschung und — vor allem — die
    // zwoelf Woerter auf dem Wiederherstellen-Bildschirm. Sie standen nach dem
    // Sperren weiter im Feld und im Speicher (Sicherheitsbewertung vom
    // 23.11.2026, SEC-M5). Der Nachrichtenentwurf (draftCtl) bleibt bewusst:
    // eine Sperre nach einer Minute Pause soll keinen halben Absatz kosten.
    // Die Entwuerfe der anderen Chats (_entwuerfe) stehen in der Datenbank und
    // kommen nach dem Entsperren von dort wieder.
    // Was ein Dart-String einmal enthielt, laesst sich nicht ueberschreiben —
    // hier geht es darum, dass keine Referenz mehr darauf zeigt.
    addCtl.clear();
    nameCtl.clear();
    reqErgebnis = null;
    _einladungsId = null;
    codeCtl.clear();
    phraseCtl.clear();
    _pmGeholt = false;
    _pmLauf++;
    Passwortmanager.dieser.brichAb(geloescht: geloescht);
    // DAS MIKROFON LAEUFT NICHT HINTER DER SPERRE WEITER.
    if (_aufnahmeSeit != null) unawaited(_verwirfAufnahme());
  }

  /// Reicht die uebersetzten Texte fuer Benachrichtigungen durch. Der Kern
  /// kennt die Sprache nicht und soll sie auch nicht kennen.
  void _setzeMeldetexte() {
    setzeMeldetexte(st, lang);
    GeraeteFach.aufschrift = (
      titel: t('n_sperre.dialogTitel'),
      biometrie: t('n_sperre.dialogBio'),
      geraetesperre: t('n_sperre.dialogGeraet'),
      abbrechen: t('cancel'),
    );
  }

  /// iPhone: ob BitDM weg war, und ob Face ID beim Zurueckkommen noch einmal von selbst
  /// fragen soll ([_Sperre._frageBioVonSelbst]).
  bool _warWeg = false, _bioFaellig = false;

  /// Seit wann BitDM gesperrt im Hintergrund liegt.
  DateTime? _sperreVerlassenUm;

  /// WER DAS HANDY WEGLEGT, laesst am Sperrbildschirm nichts Halbes stehen
  /// (Nachttest r4, 22.12.2026): ein fast fertiges Passwort, mit dem Auge sogar
  /// lesbar, oder elf der zwoelf Woerter. Das Passwort geht sofort. Die Woerter
  /// erst nach zwei Minuten: manche holen sie einzeln aus einer anderen App.
  ///
  /// MIT NEUEM BILD: Zaehler und Kaestchen unter dem Feld stehen in der Seite, nicht im Feld.
  /// Bis 25.12.2026 war danach nur das Feld leer, und alle elf Woerter standen lesbar darunter.
  void _vergissHalbeWoerter() {
    final um = _sperreVerlassenUm;
    _sperreVerlassenUm = null;
    if (um == null || !st.gesperrt || phraseCtl.text.isEmpty) return;
    if (Home.jetzt().difference(um) < const Duration(minutes: 2)) return;
    setState(() {
      phraseCtl.clear();
      restoreFehler = null;
    });
  }

  /// Schliesst das Fenster, in dem gerade die zwoelf Woerter stehen (identitaet.dart).
  /// Null, solange keines offen ist.
  VoidCallback? _woerterZu;

  @override
  void didChangeAppLifecycleState(AppLifecycleState zustand) {
    // Im Dock oder in der Menueleiste: was Flutter dabei meldet, gilt nicht.
    if (_fensterWeg &&
        (zustand == AppLifecycleState.resumed ||
            zustand == AppLifecycleState.inactive)) {
      return;
    }
    // AM MAC HEISST `hidden` VON FLUTTER NUR, dass gerade nichts davon zu sehen
    // ist, etwa hinter einem anderen Fenster. Weggelegt ist BitDM dort erst, wenn
    // es FensterKanal.swift sagt ([Fenster.horche]). Bis 25.12.2026 lief die
    // Sperrfrist schon beim Verdecken an, und beim Aufdecken hielt sie niemand an.
    if (_amMac && !_fensterWeg && zustand == AppLifecycleState.hidden) {
      st.fensterFokus(false);
      return;
    }
    // WICHTIG: `inactive` zaehlt NICHT als weggelegt.
    //
    // Android meldet `inactive`, sobald irgendetwas ueber der App liegt — der
    // Fingerabdruck-Dialog, die Freigabe fuer einen USB-Stick, ein
    // Anrufhinweis. Bei einer Sperrfrist von null wuerde die App sich dann
    // ausgerechnet waehrend der eigenen Anmeldung zusperren, und kein Faktor
    // liesse sich je einrichten.
    //
    // Wirklich weg ist sie erst bei `paused` (Startbildschirm, App-Uebersicht,
    // andere App) und `hidden`.
    switch (zustand) {
      case AppLifecycleState.resumed:
        // ZUERST der Fokus: kommt das Fenster aus dem Verkleinern zurueck,
        // ist die App da noch "weg", und [AppState.fensterFokus] laesst den
        // Rest dann [AppState.vordergrund] — samt einer faelligen Sperre.
        st.fensterFokus(true);
        st.vordergrund(true);
        _vergissHalbeWoerter();
        // NUR, WENN BitDM WIRKLICH WEG WAR: auch nach der Frage nach dem Gesicht selbst kommt
        // `resumed`, und nach "Abbrechen" kaeme sie sonst gleich wieder.
        if (_warWeg) _bioFaellig = st.gesperrt;
        _warWeg = false;
        _frageBioVonSelbst();
        // Falls die Meldung "neu" des Kanals verloren ging (Dart war noch
        // nicht so weit): beim Zurueckkommen noch einmal nachsehen.
        unawaited(_teilen.pruefe());
        unawaited(_leseHinweise());
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        _warWeg = true;
        // EINE LAUFENDE AUFNAHME HAELT AN. Sonst nahm das Mikrofon weiter auf,
        // waehrend die App laengst verdeckt war. Bis 22.12.2026 wurde sie
        // dabei still verworfen; jetzt wartet sie als Karte.
        if (_aufnahmeSeit != null) unawaited(_haltAufnahmeAn());
        // VOR dem Weglegen: das kann sperren, und danach ist die Ablage zu.
        // Und Android beendet die App oft gerade dann.
        _sichereEntwurf();
        // DIE ZWOELF WOERTER GEHEN BEIM WEGLEGEN IMMER ZU, auch wenn BitDM nicht
        // sperrt. Sonst stuenden sie beim Zurueckkommen ohne neue Anmeldung da.
        _woerterZu?.call();
        if (st.gesperrt) {
          pwCtl.clear();
          _sperreVerlassenUm ??= Home.jetzt();
        }
        st.vordergrund(false);
        // DAS FENSTER GEHT, BitDM BLEIBT (buehne.dart). Was noch offen ist,
        // erst ordentlich schliessen: ein Einmal-Bild gilt dann als gesehen,
        // die lesbare Kopie eines grossen Bildes ist weg, und der
        // Bildschirmschutz der zwoelf Woerter bleibt nicht fuer immer an.
        // Wird die Oberflaeche nur weggeworfen, laeuft nichts davon mehr.
        if (zustand == AppLifecycleState.detached && _nurAufAndroid) {
          _raeumeOberflaecheAuf();
        }
      case AppLifecycleState.inactive:
        // AM PC (Windows, Linux, Mac) heisst `inactive`: das Fenster ist offen,
        // hat aber den Fokus verloren. Sperren wie oben: nein. Melden: ja —
        // wer im Browser schreibt, sieht die neue Nachricht nicht.
        if (FensterFokus.hier) {
          unawaited(_fensterFokus.frage());
        } else if (Benachrichtigungen.wegFuer(web: kIsWeb, plattform: defaultTargetPlatform)
                .amPc ||
            // Im Browser am Rechner genauso: ein BitDM hinter einem anderen
            // Fenster gilt dem Browser oft noch als sichtbar.
            (imBrowser && _amRechner)) {
          st.fensterFokus(false);
        }
    }
  }

  /// Linux: das Fenster hat den Fokus bekommen oder verloren
  /// (core/fenster_fokus.dart).
  ///
  /// VERLOREN HEISST NUR MELDEN, nie weggelegt: sonst sperrte die App bei
  /// jedem Wechsel in den Browser. BEKOMMEN heisst auch wieder da, denn unter
  /// Openbox kommt nach dem Verkleinern kein `resumed`. Nicht aber, solange das
  /// Fenster verkleinert ist: eine verspaetete Antwort hielte sonst die
  /// Sperrfrist an.
  void _beiFensterFokus(bool fokus) {
    if (!mounted) return;
    st.fensterFokus(fokus);
    final zustand = WidgetsBinding.instance.lifecycleState;
    if (fokus &&
        (zustand == AppLifecycleState.inactive ||
            zustand == AppLifecycleState.resumed)) {
      st.vordergrund(true);
    }
  }

  /// Ob es hier Touch ID oder Face ID gibt. Auch ohne eingetragenen Finger ja: dann sagt die
  /// Zeile, was fehlt.
  Future<void> _frageTouchId() async {
    try {
      final s = await st.geraetestand(UnlockFactorKind.biometric);
      final da = s.ok || s.grund != 'n_sperre.geraet.gehtNicht';
      if (!mounted || da == _touchIdHier && s.sorte == _bioSorte) return;
      setState(() {
        _touchIdHier = da;
        _bioSorte = s.sorte;
      });
      // Der Name steht auch im Dialog des Systems.
      if (_aufIphone) _setzeMeldetexte();
    } on LockUnavailableException {
      // Kein Schluesselspeicher angebunden: dann bleibt das App-Passwort.
    }
  }

  void _glasGeaendert() => _nimmGlasStand();

  void _materialGeaendert() => _nimmMaterialStand();

  void _teilenGeaendert() {
    if (mounted) setState(() {});
  }

  void _wechselTakt() {
    if (!mounted) return;
    // Die Schrift wechselt in der Mitte, wenn der Schleier am dichtesten ist.
    if (_wechsel.value >= 0.5 && !identical(anzeigeThema.value, _thema)) {
      anzeigeThema.value = _thema;
    }
    setState(() {});
  }

  /// AM MAC HEISST ES TOUCH ID, und ein Gesicht erkennt dort niemand.
  static const _amMacAnders = {
    'bio': 'n_apple.bio', 'bioSub': 'n_apple.bioSub', 'unlockBio': 'n_apple.bioAuf',
    'n_sperre.dialogBio': 'n_apple.bioGrund', 'n_sperre.bioUngueltig': 'n_apple.bioUngueltig',
    'n_sperre.bioAnderer': 'n_apple.bioAnderer', 'n_sperre.bioWoerter': 'n_apple.bioWoerter',
    'n_sperre.bioFertig': 'n_apple.bioFertig', 'n_sperre.neuNachFinger': 'n_apple.bioNeuNach',
    'n_sperre.neuBio': 'n_apple.bioNeu', 'n_sperre.nurBio': 'n_apple.bioNur',
    'panicPwNoPw': 'n_apple.panikOhnePw',
  };

  /// Dasselbe auf dem iPhone, dort mit dem Namen seines Sensors.
  static const _amIphoneAnders = {
    'bio': 'n_apple.bioHand', 'bioSub': 'n_apple.bioHandSub', 'unlockBio': 'n_apple.bioHandAuf',
    'n_sperre.dialogBio': 'n_apple.bioHandGrund', 'n_sperre.bioUngueltig': 'n_apple.bioHandUngueltig',
    'n_sperre.bioAnderer': 'n_apple.bioHandAnderer', 'n_sperre.bioWoerter': 'n_apple.bioHandWoerter',
    'n_sperre.bioFertig': 'n_apple.bioHandFertig', 'n_sperre.neuNachFinger': 'n_apple.bioHandNeuNach',
    'n_sperre.neuBio': 'n_apple.bioHandNeu', 'n_sperre.nurBio': 'n_apple.bioHandNur',
    'panicPwNoPw': 'n_apple.panikOhnePwHand', 'pwUnlockHint': 'n_apple.pwHinweisHand',
    'n_sicher.torBeimStart': 'n_apple.torBeimStart', 'n_rest.torKartePc': 'n_apple.torKarte',
    'n_rest.torKartePcSub': 'n_apple.torKarteSub', 'n_leitung.ratTor': 'n_apple.ratTor',
  };

  /// Am Rechner und im Browser "Geraet" statt "Telefon" — siehe
  /// [geraetErsetzungen] in data.dart.
  /// Ein paar Worte stehen schon in Versalien in den Texten; "Liquid Glass" schreibt
  /// sie gewoehnlich.
  static const _inVersalien = {
    'blockieren.tun', 'blockieren.hinzufuegenTun', 'groupAdmin', 'trustPart', 'listTag', 'removeDo',
  };

  String t(String k) {
    var s = textFuer(lang,
        _amMac ? _amMacAnders[k] ?? k : _aufIphone ? _amIphoneAnders[k] ?? k : k);
    if (_aufIphone) {
      s = s.replaceAll('{bio}', _bioSorte == BiometrieSorte.finger ? 'Touch ID' : 'Face ID');
    }
    return (_apple != null || _m3 != null || _retro != null) && _inVersalien.contains(k) ? gross(s.toLowerCase()) : s;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _fensterFokus.schluss();
    Glas.instanz.stand.removeListener(_glasGeaendert);
    MaterialFarben.instanz.stand.removeListener(_materialGeaendert);
    for (final g in _m3Gerollt.values) {
      g.dispose();
    }
    _aufnahmeTakt?.cancel();
    _wanderTakt?.cancel();
    _wechsel.dispose();
    // OHNE `if (_imFenster)` und VOR `_tastenFokus.dispose()`: die Weiche haengt
    // an `defaultTargetPlatform`, und im Test setzt der Fenster-Fall sie zurueck,
    // BEVOR flutter_test den Baum abbaut — mit der Bedingung waere der Horcher
    // hier haengengeblieben und haette auf einen abgeraeumten State gezeigt.
    //
    // AUF ANDROID LAEUFT DIESE ZEILE ALSO INS LEERE, und das ist Absicht:
    // angemeldet wird der Horcher nur unter `if (_imFenster)` (initState,
    // home.dart). `removeListener` auf einen nicht angemeldeten Horcher
    // ist ein Nichts — `ChangeNotifier.removeListener` laeuft die Liste ab und
    // tut nichts, wenn er nicht drinsteht, ohne assert und ohne Wurf
    // (change_notifier.dart:339-363; `FocusManager` mischt ChangeNotifier ein
    // und ueberschreibt die Methode nicht, focus_manager.dart:1636. Nachgesehen
    // am 30.07.2026). Steht hier ohne Weiche, damit nicht bei jedem Gegenlesen
    // dieselbe Frage neu aufkommt.
    FocusManager.instance.removeListener(_fokusNachfassen);
    FocusManager.instance.removeLateKeyEventHandler(_spaeteTaste);
    st.removeListener(_aktualisiere);
    _einladungen.removeListener(_einladungAngekommen);
    _einladungsKanal?.schliesse();
    if (st.frageOhneBereinigung == _frageMetadaten) st.frageOhneBereinigung = null;
    if (st.updateHindernisOben == _updateHindernisHier) st.updateHindernisOben = null;
    _teilen.removeListener(_teilenGeaendert);
    _teilen.dispose();
    _fernAnzeigeTakt?.cancel();
    _leisteTakt?.cancel();
    _entwurfTakt?.cancel();
    draftCtl.dispose();
    suchCtl.dispose();
    einstSuchCtl.dispose();
    hilfeSuchCtl.dispose();
    _hilfeSuchFokus.dispose();
    addCtl.dispose();
    nameCtl.dispose();
    codeCtl.dispose();
    stickPinCtl.dispose();
    pwCtl.dispose();
    pwCtl2.dispose();
    phraseCtl.dispose();
    _phraseFokus.dispose();
    _addFokus.dispose();
    _pwFokus.dispose();
    _pwFokus2.dispose();
    _suchFokus.dispose();
    _entwurfFokus.dispose();
    _nachUntenStand.dispose();
    _pfeilZeit?.cancel();
    _pfeilRollt.dispose();
    _handLauf.dispose();
    _tastenFokus.dispose();
    super.dispose();
  }

  // ---- build ----
  @override
  Widget build(BuildContext context) {
    dezimalzeichen = lang == 'de' ? ',' : '.';
    // Bei gesperrter App KEINE Leiste. Sie tat zwar nichts, aber sie sah
    // bedienbar aus — und eine Oberflaeche, die auf Tippen nicht reagiert,
    // laesst den Nutzer an der App zweifeln statt an seinem Finger.
    //
    // Auch "noch nicht bereit" gehoert dazu: waehrend boot() laeuft, steht
    // hinter der Leiste noch nichts.
    final showNav = st.bereit && !st.gesperrt && reiter.contains(screen);

    // WER UNTEN EINE EIGENE LEISTE HAT, bringt seinen Abstand selbst mit —
    // die Reiterleiste und die Schreibzeile im Chat tun das, weil ihr
    // Hintergrund bis unter die Systemleiste durchlaufen soll. Alle anderen
    // Bildschirme bekommen ihn hier.
    //
    // OHNE DAS lag jeder unten angeschlagene Knopf IN den Systemtasten. Am
    // 26.07.2026 auf einem S10 gesehen und im Emulator nachgestellt: bei
    // 1080x2280 mit drei Tasten ragte "I WROTE THEM DOWN" 68 Pixel in die
    // Leiste. Ein Tipp darauf loeste HOME aus statt des Knopfes — die
    // Testautomatik ist genau daran aus der App geflogen, bevor ein Mensch es
    // gemeldet hat.
    //
    // Auf dem Emulator mit Wischgesten fiel es nicht auf: dort ist die Leiste
    // 72 statt 126 Pixel hoch, und der Knopf ragte nur 6 Pixel hinein.
    final eigeneLeiste = showNav || screen == 'chat';

    // ZURUECKWISCHEN GEHT ZURUECK, NICHT RAUS.
    //
    // Diese App wechselt den Bildschirm ueber eine Variable (`screen`), nicht
    // ueber den Navigator. Fuer Android heisst das: der Stapel ist leer, egal
    // wie tief man in der App steht — und die Zurueck-Geste beendet sie. Aus
    // einer Unterhaltung herauszuwischen schloss BitDM.
    //
    // `canPop: false` faengt die Geste ab, solange es hier drin noch etwas zu
    // schliessen gibt; erst auf der Chatliste (und im Onboarding) darf sie
    // durch. Die Ziele sind dieselben wie bei den ‹-Knoepfen — zwei Wege,
    // eine Ordnung.
    // Fuer den Zaehler: eine Nachricht in die gerade offene Unterhaltung gilt
    // sofort als gelesen (AppState.offeneUnterhaltung).
    st.offeneUnterhaltung = screen == 'chat' ? chat : null;

    // DIE ZWOELF WOERTER NACH DEM ANLEGEN UND BEIM EINGEBEN, auch am
    // Sperrbildschirm und wenn der Schluesselspeicher zu ist: Screenshot-
    // Schutz, solange sie dastehen — gleich, was in den Einstellungen steht
    // (die gelten fuer die Unterhaltungen). Am Bildschirmwechsel gemessen und
    // nicht an jedem Weg dorthin: 'phrase' wird an mehreren Stellen direkt
    // gesetzt.
    final phraseSichtbar = (st.bereit || st.schluesselspeicherZu) &&
        (st.gesperrt
            ? _sperrHilfe
            : screen == 'phrase' || screen == 'restore');
    if (phraseSichtbar != _phraseGeschuetzt) {
      _phraseGeschuetzt = phraseSichtbar;
      unawaited(st.geheimnisSichtbar(phraseSichtbar));
    }

    // Wartet ein Einladungslink? Dann nach diesem Bild nachsehen, ob er jetzt
    // aufgehen darf. Am Bauen und nicht an jedem Weg: Entsperren, Einrichten
    // und Wiederherstellen enden an vielen Stellen, gebaut wird nach jeder.
    _planeEinladung();
    _planeSprung();
    _planeWoerterFrage();
    _missNavigation();

    // AUCH "MATERIAL" REICHT UNTER UHR UND KNOPFLEISTE DURCH: dafuer ist derselbe Umbau des
    // Fensters da (EigenerGlasStand). Auf Mac und iPhone gehoert er dem Glas.
    if (_glasHier || _glasEigen) {
      Glas.instanz.setze(an: _apple != null || _m3 != null && !_glasHier);
    }
    if (_glasEigen) _glasNachfuehren();
    _meldeLeiste();

    // "LIQUID GLASS" AUF DEM IPHONE reicht unter Uhr und Balken durch und rechnet selbst mit
    // der Tastatur (home/apple_hand.dart).
    // "MATERIAL" TUT DAS UEBERALL (home/m3_rahmen.dart).
    final hand = _apple != null && appleHand || _m3 != null;
    final thema = Theme.of(context);
    final Widget geruest = Theme(
      // NUR FUER DIE MELDUNGEN AM UNTEREN RAND: sie werden im Scaffold gebaut
      // und finden ihren Platz ueber das Thema darueber ([_meldungsRand]).
      data: thema.copyWith(
          snackBarTheme: thema.snackBarTheme.copyWith(insetPadding: _meldungsRand)),
      child: Scaffold(
      // In "Retro" stehen Fenster auf einem Schreibtisch.
      backgroundColor: _retro?.tisch ?? p.bg,
      resizeToAvoidBottomInset: !hand,
      body: _escapeAusFeld(SafeArea(
        top: !hand,
        left: !hand,
        right: !hand,
        bottom: false,
        child: Stack(
          children: [
            if (_m3 != null)
              Positioned.fill(child: _m3Geruest())
            else if (_retro != null)
              Positioned.fill(child: _retroGeruest())
            else if (_apple != null)
              Positioned.fill(child: hand ? _handGeruest() : _appleGeruest())
            else if (_amSchreibtisch)
              SafeArea(top: false, child: mitFernBanner(schreibtischGeruest()))
            else
              _aufTelefonbreite(Column(
                children: [
                  // TAB GEHT ERST DURCH DIE SEITE, dann durch die Leiste: was unter dem Rand
                  // noch kommt, liegt sonst auf gleicher Hoehe mit ihr.
                  Expanded(
                    child: FocusTraversalGroup(
                      child: SafeArea(
                        top: false,
                        bottom: !eigeneLeiste,
                        child: mitFernBanner(buildScreen()),
                      ),
                    ),
                  ),
                  if (showNav)
                    KeyedSubtree(
                        key: _navSchluessel, child: FocusTraversalGroup(child: buildNav())),
                ],
              )),
            // Sie liegen nicht im Navigator und melden sich deshalb selbst
            // beim Doppeltippschutz (doppeltipp.dart).
            if (enroll != null)
              GeradeGeoeffnet(key: const ValueKey('auf-enroll'), child: enrollModal()),
            if (sheet && screen == 'chat')
              GeradeGeoeffnet(key: const ValueKey('auf-sheet'), child: encSheet()),
            if (_panikOffen)
              GeradeGeoeffnet(key: const ValueKey('auf-panik'), child: panicModal()),
            if (_teilenSichtbar)
              GeradeGeoeffnet(key: const ValueKey('auf-teilen'), child: teilenAuswahl()),
          ],
        ),
      )),
      // Der Sprungknopf war ein Entwicklerwerkzeug aus der Entwurfsphase: er
      // liess zwischen allen Bildschirmen springen, unabhaengig davon, ob der
      // Weg dorthin sinnvoll war. In einer ausgelieferten App ist er zweierlei
      // Fehler — er liegt ueber dem Inhalt, und er umgeht den Ablauf.
      //
      // kDebugMode wird beim Bauen einer Release-Fassung zu einer Konstanten
      // false, der ganze Zweig faellt also aus dem Programm heraus. Beim
      // Entwickeln bleibt er — ausser mit BITDM_SPRUNGKNOPF=false: im
      // iPhone-Simulator gibt es nur Debug-Bauten, und dort lag er ueber
      // "Senden" (tools/apple_lauf.sh).
      floatingActionButton:
          (!kDebugMode ||
                  !const bool.fromEnvironment('BITDM_SPRUNGKNOPF', defaultValue: true) ||
                  // In "Material" laege er auf "Senden" und auf dem Reiter "Einstellungen".
                  _m3 != null || _retro != null ||
                  sheet || panic || enroll != null)
              ? null
              : FloatingActionButton.small(
                  backgroundColor: p.surf,
                  foregroundColor: p.accLight,
                  shape: const CircleBorder(),
                  onPressed: showDevJump,
                  child: const Text('≡', style: TextStyle(fontSize: 20, height: 1)),
                ),
      ),
    );

    // KEIN EINBRENNSCHUTZ IM FENSTER. Er ist fuer ein OLED-Telefon gebaut
    // (Begruendung ab Zeile 132) — an einem Schreibtischschirm gibt es den
    // Grund nicht, dafuer eine neue Nebenwirkung: alle 40 Sekunden wandert
    // jedes Ziel unter dem Mauszeiger um bis zu 2 px weg, und die neuen
    // Ueberfahr-Zustaende flackern dabei. Im Fenster faellt damit auch der
    // 40-Sekunden-Rebuild des ganzen Baums weg.
    return PopScope(
      // Der Schluessel ist fuer den Test da, und das ist kein Selbstzweck:
      // ueber den Typ ist dieses Widget nicht sicher zu finden (der
      // Typparameter wird abgeleitet, und das Geruest der App bringt eigene
      // PopScopes mit). Ohne ihn wuerde der Test irgendeines pruefen.
      key: const Key('zurueckWaechter'),
      canPop: _zurueckZiel() == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _gehZurueck();
      },
      child: _mitTasten(AnnotatedRegion<SystemUiOverlayStyle>(
        // Die Symbole der Statusleiste passend zum Thema — sonst stehen sie
        // auf einem dunklen Thema schwarz auf fast schwarz.
        // Und die Leiste mit den drei Knoepfen unten in unserer Farbe: Android
        // 15 legte dort sonst einen hellgrauen Schleier ueber das dunkle Thema.
        value: (_schriftThema.dunkel ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
            .copyWith(
                // Bis Android 14 legte Flutter hier von sich aus ein Viertel
                // Schwarz hinter die Uhr: im hellen Thema ein grauer Balken.
                statusBarColor: Colors.transparent,
                // Eigenes Glas reicht unter der Knopfleiste durch.
                systemNavigationBarColor: hand && (eigenesGlas || _m3 != null) ? Colors.transparent : p.navbg,
                systemNavigationBarDividerColor: Colors.transparent,
                systemNavigationBarIconBrightness:
                    _schriftThema.dunkel ? Brightness.light : Brightness.dark,
                systemNavigationBarContrastEnforced: false),
        // Der Stack bleibt, auch mit einem Kind: hier lag bis 24.10.2026 der
        // Chiffreschleier eines Themenwechsels (siehe [wechsleThema]), und
        // eine andere Baumform liesse Eingabefelder und Bildlauf ihren Stand
        // verlieren, sobald wieder etwas darueber liegt.
        child: Stack(fit: StackFit.expand, children: [
          // DIE FARBE DAHINTER: verschoben blieb am Rand sonst ein schwarzer
          // Strich stehen, im hellen Thema gut zu sehen (Nachttest r10).
          // Glas bis an den Rand wandert nicht mit: dort stuende sonst ein Strich.
          _imFenster
              ? geruest
              : ColoredBox(color: _retro?.tisch ?? p.bg, child: Einbrennschutz(an: !hand, child: geruest)),
          ?_randwisch(),
        ]),
      )),
    );
  }

  /// Im Browser mit Tab aus der Seite hinaus: ob rueckwaerts. Null: nicht draussen.
  bool? _mitTabDraussen;

  /// Faengt den Fokus wieder ein, wenn er seinen Knoten VERLIERT.
  ///
  /// [_sorgeFuerFokus] setzt ihn einmal je Bildschirm. Danach kann er ohne
  /// Bildschirmwechsel heimatlos werden, und es bleiben zwei Wege dorthin
  /// (der dritte, "der Teilbaum wird neu aufgebaut", ist mit der immer gleichen
  /// Baumform in [_mitTasten] weg — festgenagelt in fenster_abfolge_test.dart,
  /// "DIE BAUMFORM BLEIBT, WENN DER HAUPTKNOPF WEGFAELLT"):
  ///
  ///   * ein Bedienelement verschwindet — sein FocusNode wird abgeraeumt;
  ///   * sein `onTap` wird null, dann setzt [_Bedienbar] den
  ///     [FocusableActionDetector] auf `enabled: false`, und dessen FocusNode
  ///     gibt den Fokus ab, sobald `canRequestFocus` faellt
  ///     (focus_manager.dart:541-551, `unfocus` mit
  ///     `UnfocusDisposition.previouslyFocusedChild`; gibt es kein solches
  ///     Kind, landet der Fokus beim Scope).
  ///
  /// Danach liegt der Fokus beim FocusScope der Route, also UEBER [_mitTasten],
  /// und Escape kommt dort nicht mehr an — bis zum naechsten
  /// Bildschirmwechsel. Dieselbe Ursache wie beim Tastenfang selbst, nur
  /// spaeter.
  ///
  /// UEBER DEN FOCUSMANAGER UND NICHT UEBER JEDEN AUFBAU. Der Fokuswechsel ist
  /// ein Ereignis, das es schon gibt; eine Pruefung im build waere dieselbe
  /// Frage bei jeder Regung des AppState UND sie kaeme zu frueh: aufgegeben
  /// wird der Fokus erst, wenn der Teilbaum abgebaut ist, also nach dem build,
  /// das ihn abbaut.
  ///
  /// NUR IN DER EIGENEN ROUTE. Ein Dialog bringt seinen eigenen FocusScope mit
  /// ([_frageGeheimnis], der Entwicklersprung); dessen Fokus gehoert ihm, und
  /// ihn zurueckzuholen machte den Dialog unbedienbar. Verglichen wird deshalb
  /// mit genau dem Scope, in dem der Tastenfang haengt — haengt der gar nicht
  /// im Baum, ist er null, und dann ist hier nichts zu tun.
  /// UND ES BLEIBT BEI EINEM RUECKRUF JE FOKUSVERLUST — gemessen, nicht
  /// geschlossen. Diese Methode laeuft NICHT im build, sondern in einem
  /// Microtask (`FocusManager._markNeedsUpdate` →
  /// `scheduleMicrotask(applyFocusChangesIfNeeded)`, focus_manager.dart:1931;
  /// das `notifyListeners` darin nur bei echter Aenderung, Zeile 1999-2001).
  /// [_sorgeFuerFokus] haengt seine Arbeit aber an einen
  /// `addPostFrameCallback` — zwischen Microtask und Frame liegt also Platz fuer
  /// weitere Fokuswechsel. Am 30.07.2026 mit einem Zaehler im Rueckruf gezaehlt,
  /// im Fenster-Zweig auf 'restore':
  ///
  ///   * ein einzelner Fokusverlust (`unfocus()`, wie im ESCAPE-Fall):
  ///     1 Rueckruf.
  ///   * drei Fokusverluste OHNE Frame dazwischen (nur `tester.idle()`, damit
  ///     die Microtasks laufen): 0 Rueckrufe vor dem Frame, 3 danach — also
  ///     drei, die alle im SELBEN Frame laufen.
  ///   * dieselben drei Verluste MIT einem Frame dazwischen: 3, einer je Frame.
  ///
  /// Immer genau einer je Verlust, nie mehr. Der Grund steckt in der Reihenfolge
  /// hier: die Marke wird geloest und von [_sorgeFuerFokus] noch im SELBEN
  /// synchronen Aufruf wieder gesetzt, ein build kann dazwischen keinen zweiten
  /// Rueckruf anhaengen. Und laufen doch mehrere im selben Frame, tun sie
  /// dasselbe: `screen` kann sich innerhalb eines Frames nicht aendern, also
  /// greifen alle nach demselben Knoten, und `requestFocus` auf den schon
  /// vorgemerkten ist ein Nichts. Deshalb steht hier keine zweite Marke.
  void _fokusNachfassen() {
    final eigener = _tastenFokus.enclosingScope;
    if (eigener == null) return;
    final jetzt = FocusManager.instance.primaryFocus;
    if (jetzt != eigener) {
      if (_mitTabDraussen case final rueckwaerts? when eigener.hasFocus) {
        _mitTabDraussen = null;
        final ordnung = FocusTraversalGroup.maybeOf(_tastenFokus.context!);
        (rueckwaerts
                ? ordnung?.findLastFocus(eigener, ignoreCurrentFocus: true)
                : ordnung?.findFirstFocus(eigener, ignoreCurrentFocus: true))
            ?.requestFocus();
      }
      return;
    }
    // IM BROWSER MIT TAB UEBER DAS ENDE HINAUS gehoert der Fokus ihm: er geht in seine
    // eigene Leiste und kommt am anderen Ende wieder herein. Bis 25.12.2026 stand er hier
    // gleich wieder im Schreibfeld, und auch wer aus der Leiste zurueckkam, landete dort:
    // Flutter merkt sich, wo man zuletzt war. Vorwaerts kam man mit Tab nie weiter
    // (Funktionstest, B-022).
    final tasten = HardwareKeyboard.instance;
    if (imBrowser && tasten.isLogicalKeyPressed(LogicalKeyboardKey.tab)) {
      _mitTabDraussen = tasten.isShiftPressed;
      return;
    }
    // Die Marke loesen, sonst haelt [_sorgeFuerFokus] den Bildschirm fuer schon
    // versorgt. Eine Endlosschleife wird das nicht: der naechste Aufruf kommt
    // erst beim naechsten FOKUSWECHSEL, und nach dem gelungenen Griff ist
    // `primaryFocus` nicht mehr der Scope.
    _zuletztFokussiert = null;
    _sorgeFuerFokus();
  }

  /// Escape, das niemand sonst genommen hat.
  ///
  /// GANZE SEITEN (Wallet, Bild im Vollbild, Kontaktseite) liegen neben Home im
  /// Navigator und nicht darunter: dort erreicht die Taste [_mitTasten] nie, und
  /// Flutter schliesst mit Escape nur Dialoge und Blaetter. Man sass vor dem
  /// Bild und kam nur mit der Maus wieder heraus. Hier landet jede Taste, die im
  /// Fokusbaum keiner behandelt hat — eine Stelle fuer alle Seiten.
  ///
  /// IN HOME.DART UND NICHT IM TEIL: ein Horcher muss sich mit derselben
  /// Methode wieder abmelden lassen (siehe [_einladungAngekommen]).
  KeyEventResult _spaeteTaste(KeyEvent e) {
    if (e is! KeyDownEvent || e.logicalKey != LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    _escape();
    return KeyEventResult.handled;
  }

  /// Fragt, ob ein Bild oder Video hinausgehen soll, obwohl seine Metadaten
  /// (Ort, Kamera, Zeit) nicht entfernt werden konnten.
  Future<bool> _frageMetadaten(String grund) async {
    if (!mounted) return false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Rueckfrage(
        key: const ValueKey('meta-frage'),
        title: Text(t('metaAskTitle')),
        content: Text(
            switch (grund) {
              'metaZuGross' => t('metaTooBig'),
              'metaUnbekannt' => t('metaKept'),
              _ => t('metaFailed'),
            },
            style: mono(size: 12, color: p.muted, height: 1.5)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('cancel'))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t('sendAnyway'))),
        ],
      ),
    );
    return ok == true;
  }
}
