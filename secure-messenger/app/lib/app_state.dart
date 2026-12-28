// app_state.dart — die Bruecke zwischen Oberflaeche und Kern.
//
// Die Oberflaeche hielt ihre Daten bisher in lokalen Variablen mit
// Beispieltexten. Diese Datei ersetzt sie durch das, was wirklich in der
// verschluesselten Datenbank steht — ohne dass an einer einzigen
// Gestaltungsentscheidung etwas geaendert werden muesste.
//
// Sie ist bewusst duenn. Sie haelt keinen eigenen Zustand, den der Kern nicht
// auch haette; sie merkt sich nur, was gerade angezeigt wird, und meldet
// Aenderungen. Alles, was mit Krypto, Netz oder Speichern zu tun hat, liegt im
// Kern und wird dort geprueft.

import 'dart:async';
import 'dart:convert' show jsonDecode, jsonEncode, utf8;
import 'dart:io';
import 'dart:math';
import 'dart:ui' show AppExitType;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MissingPluginException, ServicesBinding;
import 'package:sqlite3/common.dart' show SqliteException;
import 'app_state_verlauf.dart';

import 'core/anhang/anhang_empfang.dart';
import 'core/anhang/anhang_versand.dart';
import 'core/anhang/auto_holen.dart';
import 'core/anhang/lager_client.dart';
import 'core/anhang/metadaten.dart';
import 'core/anhang/offener_versand.dart';
import 'core/anhang/sende_reste.dart';
import 'core/app_lock.dart';
import 'core/benachrichtigungen.dart';
import 'core/browser/browser_zugang.dart';
import 'core/browser/dateisystem.dart' show BrowserDateienNochDa, BrowserVoll;
import 'core/browser/im_browser.dart';
import 'core/chat_export.dart';
import 'core/dateien.dart';
import 'core/empfang.dart';
import 'core/empfangswecker.dart';
import 'core/fenster.dart';
import 'core/fern_codewort.dart';
import 'core/fido/client_pin.dart';
import 'core/fido/ctap.dart';
import 'core/fido/stick_zugang.dart';
import 'core/geraetespeicher.dart' show NichtFestgeschrieben;
import 'core/gruppen_meldung.dart';
import 'core/kontakt_meldung.dart';
import 'core/lock/fach_ablage.dart';
import 'core/lock/geraete_fach.dart';
import 'core/lock/hardware_key_factor.dart';
import 'core/lock/key_vault.dart';
import 'core/lock/keystore_factor.dart';
import 'core/lock/unlock_factor.dart';
import 'core/lock/vault_store.dart';
import 'core/melde_ziele.dart';
import 'core/net/relay_client.dart' show RelayAbsage, RelayException;
import 'core/push.dart';
import 'core/store/speicherlage.dart';
import 'core/web_push.dart';
import 'core/messenger_core.dart';
import 'core/nah/funk.dart';
import 'core/real_messenger_core.dart';
import 'core/update/update_ablauf.dart';
import 'core/m4a_dauer.dart';
import 'core/sprach_spieler.dart';
import 'core/sprache.dart';
import 'core/weiterleitung.dart';
export 'core/weiterleitung.dart' show Weiterleitsperre;
import 'core/net/eigener_server.dart';
import 'core/net/netzweg.dart';
import 'core/net/server_pruefung.dart';
import 'core/verbindungstest.dart';
import 'core/crypto/address.dart';
import 'core/crypto/bip39.dart';
import 'core/wallet/adresse.dart';
import 'core/wallet/esplora.dart';
import 'core/wallet/sendefehler.dart';
import 'core/wallet/transaktion.dart';
import 'core/wallet/vermerk.dart';
import 'core/wallet/wallet.dart';
import 'core/wallet/wallet_ablage.dart';
import 'core/wallet/wallet_tresor.dart';
import 'core/wallet/woerter.dart';
import 'core/zwischenordner.dart';
import 'data.dart' show shortId;
import 'fassung.dart';

part 'app_state_anzeige.dart';
part 'app_state_empfang.dart';
part 'app_state_gruppen.dart';
part 'app_state_update.dart';
part 'app_state_wallet.dart';

/// Was "Kontakt hinzufuegen" wirklich bewirkt hat.
///
/// Bis 15.10.2026 gab es nur ja/nein, und "ja" hiess auf dem Bildschirm
/// immer "Anfrage gesendet" — auch wenn nichts gesendet wurde.
enum Hinzugefuegt {
  /// Die Adresse taugt nicht.
  ungueltig,

  /// Die Anfrage ist unterwegs.
  angefragt,

  /// Mit "nur in der Naehe" geht eine Kontaktanfrage nicht hinaus; sie
  /// wartet, bis der Schalter aus ist.
  wartet,

  /// Gerade keine Verbindung: sie geht beim naechsten Verbinden hinaus.
  wartetAufNetz,

  /// Der Browser speichert nichts mehr ([AppState.speicherKlemmt]), und dann geht
  /// auch nichts hinaus. Sie geht, sobald wieder Platz ist.
  wartetAufPlatz,

  /// Die Gegenseite hatte schon angefragt — jetzt seid ihr Kontakte.
  angenommen,

  /// Schon ein bestaetigter Kontakt. Gesendet wurde nichts.
  schonKontakt,
}

/// Wie ein [AppState.anhangSenden] ausging.
///
/// Gebraucht, seit mehrere Fotos nacheinander hinausgehen
/// ([AppState.bilderSenden]): nach einem Fehler oder Abbruch soll kein
/// weiteres folgen, nach einem Nein bei der Metadaten-Rueckfrage nur dieses
/// eine wegbleiben.
enum AnhangAusgang {
  /// Ist im Verlauf und unterwegs.
  gesendet,

  /// Der Nutzer wollte nicht (Rueckfrage zu verbliebenen Metadaten: Nein).
  /// Kein Fehler.
  abgelehnt,

  /// Mit dem Knopf auf der Karte abgebrochen. Kein Fehler.
  abgebrochen,

  /// Ging nicht; der Grund steht in [AppState.letzterFehler].
  fehler,
}

/// Eine Datei aus einem Stapel, die nicht hinausging. [grund] ist der
/// Schluessel aus [AppState.letzterFehler].
class NichtGesendet {
  const NichtGesendet(this.name, this.grund);
  final String name;
  final String grund;
}

class AppState extends ChangeNotifier with VerlaufLaden {
  AppState(this.core,
      {this.tresor,
      this.stickZugang,
      this.ablagen,
      this.dateien = const SystemDateiWahl(),
      Speicherlage? speicherlage})
      // Der Parameter soll nicht `_speicherlage` heissen.
      // ignore: prefer_initializing_formals
      : _speicherlage = speicherlage;

  /// Woher eine Datei kommt und wohin eine geht.
  ///
  /// Hereinreichbar, damit der Anhang-Weg OHNE Menschen pruefbar ist: der
  /// Auswahldialog gehoert Android, nicht BitDM. Siehe core/dateien.dart.
  final DateiWahl dateien;

  /// Woher der gesicherte Bereich des Geraets kommt, je Faktorart.
  ///
  /// Hereinreichbar, weil diese Faktoren sonst die EINZIGEN waeren, die
  /// ungeprueft bleiben — und auf sie faellt am Ende alles zurueck.
  ///
  /// GETRENNT JE ART, und das ist nicht Ordnungsliebe: die beiden Ablagen
  /// muessen verschiedene Namensraeume haben, sonst teilen sie sich den
  /// Schluessel im gesicherten Bereich. Siehe keystore_factor.dart.
  final SchluesselAblage Function(UnlockFactorKind)? ablagen;

  final _ablagenSpeicher = <UnlockFactorKind, SchluesselAblage>{};

  /// Erst beim Gebrauch gebaut: schon das Anlegen verlangt eine
  /// Bildschirmsperre, und beim Start gibt es die vielleicht noch nicht.
  SchluesselAblage ablageFuer(UnlockFactorKind art) {
    final vorhanden = _ablagenSpeicher[art];
    if (vorhanden != null) return vorhanden;
    final bauer = ablagen;
    if (bauer == null) {
      throw const LockUnavailableException(
          'Der Schluesselspeicher wurde nicht angebunden');
    }
    return _ablagenSpeicher[art] = bauer(art);
  }

  /// Was das Geraet ueber diese Anmeldeart sagt — BEVOR etwas passiert.
  ///
  /// Ohne diese Frage tippt der Nutzer und wartet dann auf einen Dialog, der
  /// nie kommt. Mit ihr steht vorher da, was fehlt: kein Fingerabdruck
  /// hinterlegt, keine Bildschirmsperre eingerichtet, keine Hardware.
  Future<GeraeteStand> geraetestand(UnlockFactorKind art) async {
    final ablage = ablageFuer(art);
    if (ablage is GeraeteFach) return ablage.verfuegbar();
    return const GeraeteStand(true, null);
  }

  KeystoreFactor _keystoreFaktor(UnlockFactorKind art) => KeystoreFactor(
        ablage: ablageFuer(art),
        kind: art,
        label: art == UnlockFactorKind.deviceCredential
            ? 'Geraetesperre'
            : 'Fingerabdruck',
      );

  /// Null in Tests — dort gibt es keinen Schluesselspeicher des Geraets.
  final VaultSecretStore? tresor;

  /// Wie ein Sicherheitsschluessel erreicht wird — per NFC oder per Kabel.
  ///
  /// Hereingereicht statt fest verdrahtet, damit der Zustand ohne Geraet
  /// pruefbar bleibt: die Plattformaufrufe fuer NFC und USB laufen in
  /// `flutter test` nicht.
  final Future<CtapTransport> Function(StickWeg)? stickZugang;

  @override
  final MessengerCore core;

  /// Wie viele Geraete auf dieser Identitaet sitzen — null, solange es
  /// niemand gefragt hat.
  ///
  /// UEBER EINE TYPPRUEFUNG UND NICHT UEBER DEN VERTRAG. `MessengerCore` ist
  /// ausdruecklich eingefroren und wird nur einvernehmlich geaendert; die
  /// Attrappe kennt gar keinen Relay und koennte diese Zahl nie kennen. Ein
  /// null von ihr ist die richtige Antwort, kein fehlendes Stueck.
  int? get geraeteZahl {
    final c = core;
    return c is RealMessengerCore ? c.geraeteZahl : null;
  }

  /// Ob der Relay dieses Geraet endgueltig abgewiesen hat (§6) — dieselbe
  /// Typpruefung und dieselbe Begruendung wie bei [geraeteZahl].
  bool get abgewiesen {
    final c = core;
    return c is RealMessengerCore && c.abgewiesen;
  }

  /// Ob der Server zu dieser ID (noch) nichts hat. Nur bei einer eigenen
  /// offenen Anfrage von Belang (home/kontaktweg.dart).
  bool serverKenntNicht(String id) => _echt?.relayKenntNicht(id) ?? false;

  /// Was der Relay zuletzt als Grund genannt hat, wenn er dieses Geraet nicht
  /// hereinliess — null bei einem gewoehnlichen Netzfehler.
  RelayAbsage? get relayAbsage {
    final c = core;
    return c is RealMessengerCore ? c.relayAbsage : null;
  }

  /// Woran "Nicht angekommen" gemessen wird ([RealMessengerCore.relayStand]).
  DateTime get relayStand => _echt?.relayStand ?? DateTime.now();

  /// Wann die App es von selbst wieder versucht; null, wenn gleich oder gar
  /// nicht. Nur fuer die Anzeige.
  DateTime? get naechsterVersuch => _naechsterVersuch;
  DateTime? _naechsterVersuch;

  /// "Noch einmal versuchen" auf dem Hinweis dazu.
  Future<void> verbindeJetzt() => _versucheVerbindung();

  /// "Neu verbinden": auch dann, wenn die Leitung zu stehen scheint.
  Future<void> neuVerbinden() async {
    _fehlversuche = 0;
    _echt?.leitungAufgeben();
    await _versucheVerbindung();
  }

  /// Seit wann keine Verbindung steht, waehrend jemand hinsieht; null, solange
  /// sie steht. Nur fuer die Anzeige (home/leitung.dart).
  DateTime? ohneNetzSeit;

  /// Seit wann die Leitung wirklich weg ist. Anders als [ohneNetzSeit] faengt
  /// es beim Zurueckkommen in die App nicht neu an.
  DateTime? _getrenntSeit;

  /// Ob die eigene Anfrage an [k] noch hier liegt: gestellt, seit keine
  /// Verbindung steht, auch vor einem Neustart. Beim Verbinden geht sie hinaus.
  bool anfrageWartetAufNetz(Contact k) =>
      k.state == ContactState.outgoingPending &&
      ((_getrenntSeit?.isBefore(k.addedAt) ?? false) ||
          verbindung != ConnectionState.online &&
              (_echt?.anfrageUngesendet(k.id) ?? false));

  /// Dasselbe fuer einen vollen Speicher: gestellt, aber noch nie hinausgegangen.
  bool anfrageWartetAufPlatz(Contact k) =>
      speicherKlemmt &&
      k.state == ContactState.outgoingPending &&
      (_echt?.anfrageUngesendet(k.id) ?? false);

  /// Wann zuletzt etwas vom Server kam.
  DateTime? get zuletztGehoert => _echt?.zuletztGehoert;

  // ═══════════════════════════════ Geraeteliste (docs/GERAETEABMELDUNG.md)
  //
  // Dieselbe Typpruefung wie bei [geraeteZahl]: die Geraeteverwaltung gibt es
  // nur im echten Kern, die Attrappe kennt keinen Relay.

  RealMessengerCore? get _echt {
    final c = core;
    return c is RealMessengerCore ? c : null;
  }

  /// Ob dieses Geraet noch etwas dauerhaft ablegt. Hereinreichbar fuer Tests;
  /// sonst fragt es den Kern (core/store/speicherlage.dart).
  Speicherlage get speicherlage =>
      _speicherlage ?? _echt?.speicherlage ?? const Speicherlage();
  final Speicherlage? _speicherlage;

  /// Der Browser speichert nichts mehr, meist weil der Platz voll ist. Dann
  /// geht nichts hinaus, und die Oberflaeche sagt es (home/listenkarten.dart,
  /// home/unterhaltung.dart).
  bool get speicherKlemmt => speicherlage.klemmt;

  /// Kleine Vermerke der Oberflaeche in der verschluesselten Datenbank. Die
  /// Attrappe des Kerns hat keine.
  String? liesVermerk(String name) => _echt?.vermerk(name);
  void setzeVermerk(String name, String? wert) => _echt?.setzeVermerk(name, wert);

  /// Mit wem in [chatId] sich gerade nichts lesen laesst, oder null. In einer
  /// Gruppe das erste Mitglied. Siehe core/sitzung_gestoert.dart.
  String? gestoertIn(String chatId) {
    final kern = _echt;
    if (kern == null) return null;
    return (gruppeZu(chatId)?.mitglieder ?? [chatId])
        .where((a) => kern.stoerungBei(a) != null)
        .firstOrNull;
  }

  /// Ob "Verschluesselung erneuern" gerade laeuft.
  bool erneuertGerade = false;

  /// Rueckgabe: ob es ging.
  Future<bool> erneuereVerschluesselung(String adresse) async {
    if (erneuertGerade) return false;
    erneuertGerade = true;
    notifyListeners();
    try {
      await _echt?.erneuereVerschluesselung(adresse);
      return true;
    } catch (e) {
      _merkeTechnisch(e);
      return false;
    } finally {
      erneuertGerade = false;
      notifyListeners();
    }
  }

  void _nimmSpeicherlage(bool klemmt) {
    if (!klemmt && letzterFehler == 'speicherVoll') {
      letzterFehler = null;
      _fehlerChat = null;
    }
    notifyListeners();
  }

  /// Wo dieses Geraet in der Liste seiner Identitaet steht.
  ListenStand get geraeteStand => _echt?.geraeteStand ?? ListenStand.unbekannt;

  /// Ob die eigene Adresse eine Geraeteliste hat. Ohne (alter Relay) laesst
  /// sich kein Geraet abmelden — das muss die Oberflaeche sagen.
  bool get hatGeraeteliste => _echt?.hatGeraeteliste ?? false;

  List<GeraetAnzeige> get eigeneGeraete => _echt?.eigeneGeraete ?? const [];

  /// Die Epoche der eigenen Liste, die der Relay nicht ausliefert — oder null
  /// (docs/GERAETEABMELDUNG.md §12.4).
  int? get relayVerschweigtListe => _echt?.relayVerschweigtListe;

  /// Siehe [RealMessengerCore.listeBeimServerAelter].
  bool get listeBeimServerAelter => _echt?.listeBeimServerAelter ?? false;

  /// Gibt es von der Gegenstelle dieses Chats zwei Fassungen derselben
  /// Epoche (§12.3 Regel 5)? Der Kern meldet das als
  /// [ContactEventType.deviceListConflict], das laedt neu.
  bool geraetelisteWiderspruch(String chatId) =>
      !Gruppe.istGruppenId(chatId) &&
      (_echt?.geraetelisteWiderspruch(chatId) ?? false);

  /// Der Code, den dieses Geraet gerade fuer ein neues zeigt — oder null.
  String? get beitrittscode => _echt?.beitrittscode;

  /// Die Kennung des Geraets, das zuletzt ueber einen Code hinzukam.
  int? get zuletztHinzugefuegt => _echt?.zuletztHinzugefuegt;

  /// Bis wann der gezeigte Code gilt.
  DateTime? get beitrittscodeBis => _echt?.beitrittscodeBis;

  /// Wie oft auf ihn eine Anfrage mit einem falschen Code kam.
  int get falscheCodes => _echt?.falscheCodes ?? 0;

  /// Ein Geraet mit meinen zwoelf Woertern hat sich gemeldet, ohne dass hier
  /// ein Code offen ist (core/eigene_geraete.dart).
  bool get neuesGeraetDa => _echt?.neuesGeraetDa ?? false;
  String? get neuesGeraetName => _echt?.neuesGeraetName;
  void vergissNeuesGeraet() => _echt?.vergissNeuesGeraet();

  Future<void> benenneGeraet(int id, String? name) async {
    await _echt?.benenneGeraet(id, name);
    notifyListeners();
  }

  /// Ob dieses Geraet abgemeldet wurde — fuer den Hinweis auf dem
  /// Startbildschirm. Nach einem Neustart steht er ohne den Namen des anderen
  /// Geraets da ([RealMessengerCore.warAbgemeldet]).
  bool abgemeldetHinweis = false;

  /// Wann und von welchem Geraet dieses abgemeldet wurde.
  ({DateTime zeit, String? von})? abmeldung;

  Future<void> meldeGeraetAb(int id) async {
    await _echt?.meldeGeraetAb(id);
    notifyListeners();
  }

  Future<void> meldeAlleAnderenAb() async {
    await _echt?.meldeAlleAnderenAb();
    notifyListeners();
  }

  Future<void> meldeDiesesGeraetAb() async {
    await _echt?.meldeDiesesGeraetAb();
  }

  Future<String?> starteHinzufuegen() async {
    final c = _echt;
    if (c == null) return null;
    final code = await c.starteHinzufuegen();
    notifyListeners();
    return code;
  }

  void beendeHinzufuegen() {
    _echt?.beendeHinzufuegen();
    notifyListeners();
  }

  /// Bittet mit dem Code eines anderen Geraets um Aufnahme. false: kein Code.
  Future<bool> trittBei(String code) async {
    final c = _echt;
    if (c == null) return false;
    try {
      await c.trittBei(code);
    } on FormatException {
      return false;
    }
    notifyListeners();
    return true;
  }

  /// Siehe [Geraeteverwaltung.beitrittscodeIstZu].
  bool get beitrittscodeIstZu => _echt?.beitrittscodeIstZu ?? false;

  void brichBeitrittAb() {
    _echt?.brichBeitrittAb();
    notifyListeners();
  }

  /// "Alle anderen Geraete abmelden" auf einem Geraet ausserhalb der Liste.
  Future<void> setzeZurueck() async {
    await _echt?.setzeZurueck();
    notifyListeners();
  }

  /// Der Kern meldet: dieses Geraet ist abgemeldet, die Woerter sind weg.
  /// Danach sieht die App aus wie vor dem Anlegen einer Identitaet — mit
  /// einem Hinweis, warum. Die Datenbank bleibt (der Kern loescht sie nicht).
  ///
  /// DIE WALLET BLEIBT AUCH. Bis 22.12.2026 war sie danach geloescht, und weder
  /// das abmeldende noch das abgemeldete Geraet sagte etwas davon: ein altes
  /// Handy abmelden konnte Geld kosten (Nachttest r1). Sie liegt verschlossen
  /// da wie der Verlauf; ihr Schluessel haengt an den zwoelf Woertern.
  Future<void> _nachAbmeldung() async {
    _wiederverbindung?.cancel();
    _wiederverbindung = null;
    _fehlversuche = 0;
    // Wie bei [allesLoeschen]: der Push-Dienst soll es auch nicht mehr kennen.
    unawaited(webPush?.meldeAb());
    abmeldung = _echt?.abmeldung;
    abgemeldetHinweis = true;
    _vergissZustand();
    await _vergissIdentitaet(walletBleibt: await _walletIstVerschlossen());
    await _raeumeRestNach();
  }

  @visibleForTesting
  Future<void> nachAbmeldung() => _nachAbmeldung();

  /// Ob die Ablage der Wallet nur mit den zwoelf Woertern der Identitaet
  /// aufgeht. Eine Klartext-Ablage von 2.1.0 darf auf einem abgemeldeten
  /// Geraet nicht liegen bleiben. Laesst sie sich gerade nicht lesen, bleibt
  /// sie: es geht um Geld.
  Future<bool> _walletIstVerschlossen() async {
    try {
      final roh = await walletAblage.lies().timeout(const Duration(milliseconds: 300));
      return roh == null || WalletTresor.istVerschlossen(roh);
    } on Object {
      return true;
    }
  }

  /// Ob hier noch eine Wallet liegt, waehrend es keine Identitaet gibt — fuer
  /// die Rueckfrage, bevor die alten Daten geloescht werden.
  Future<bool> alteWalletDa() async {
    if (!walletMoeglich) return false;
    try {
      return await walletAblage.lies().timeout(const Duration(milliseconds: 300)) != null;
    } on Object {
      return false;
    }
  }

  /// Nach "loeschen und weitermachen": die Wallet der alten Identitaet geht
  /// mit den neuen Woertern nie wieder auf.
  Future<void> _verwirfAlteWallet() async {
    try {
      await walletAblage.loesche().timeout(const Duration(milliseconds: 300));
    } on Object {
      // Die Wallet-Seite bietet das Loeschen dann noch einmal an.
    }
  }

  /// Ob [boot] durch ist. Vorher zeigt die App nichts an.
  bool bereit = false;

  bool hatIdentitaet = false;
  String meineAdresse = '';
  ConnectionState verbindung = ConnectionState.disconnected;

  List<Contact> kontakte = const [];

  /// Verlaeufe, nur fuer die Unterhaltungen, die schon geoeffnet wurden.
  /// Alles auf einmal zu laden waere bei vielen Kontakten Arbeit fuer nichts.
  @override
  final Map<String, List<Message>> verlaeufe = {};

  /// Die zwoelf Woerter — NUR direkt nach dem Anlegen einer Identitaet und
  /// solange der Nutzer sie noch nicht bestaetigt hat. Danach werden sie hier
  /// vergessen; wer sie spaeter sehen will, holt sie ueber
  /// [phraseAusEinstellungen] neu aus dem Schluesselspeicher.
  List<String>? frischePhrase;

  /// Was zuletzt schiefging, in einer Form, die man anzeigen kann.
  String? letzterFehler;

  /// Ob die App gerade auf eine Anmeldung wartet.
  ///
  /// Nicht dasselbe wie "noch nicht geladen": hier gibt es eine Identitaet,
  /// der gesicherte Bereich des Geraets ruecke sie nur noch nicht heraus.
  @override
  bool gesperrt = false;

  /// Ob der Schluesselspeicher des Systems beim letzten [boot] nicht zu lesen
  /// war — unter Linux ein gesperrter oder gar nicht laufender Schluesselbund.
  ///
  /// Dann ist UNBEKANNT, ob es eine Identitaet gibt. [bereit] bleibt deshalb
  /// false: kein Onboarding (dort liesse sich eine zweite Identitaet anlegen),
  /// keine Chatliste, nichts, was am fertigen Start haengt. Die Oberflaeche
  /// zeigt nur die Meldung und "Erneut versuchen", also noch einmal [boot].
  /// Geloescht oder neu angelegt wird in diesem Zustand nichts.
  ///
  /// Bis 17.10.2026 flog die Ausnahme unbehandelt aus [boot], und unter Linux
  /// ohne entsperrten Schluesselbund blieb das Fenster leer, ohne ein Wort.
  bool schluesselspeicherZu = false;

  /// Wie oft [boot] in diesem Lauf schon daran scheiterte. Ab dem zweiten Mal
  /// bietet die Oberflaeche einen Ausweg an ([schluesselspeicherAusweg]).
  int _speicherFehlversuche = 0;

  /// Ob es Zeit fuer einen Ausweg ist: zweimal nicht lesbar, und auf einem
  /// Geraet, wo Zuruecksetzen etwas aendert.
  ///
  /// SEIT DER SPEICHER NICHTS MEHR VON SELBST LOESCHT (secret_store.dart), kann
  /// der Fehler dauerhaft sein — der Schluessel im gesicherten Bereich ist
  /// dann weg, und "Erneut versuchen" hilft nie. Ohne Ausweg waere das eine
  /// Sackgasse, mit einem voreiligen waere die Identitaet weg, die ein
  /// Neustart zurueckgebracht haette. Unter Linux und auf Apple-Geraeten
  /// NICHT: dort heisst der Fehler "Schluesselbund gesperrt", und den oeffnet
  /// der Nutzer selbst.
  bool get schluesselspeicherAusweg =>
      schluesselspeicherZu &&
      _speicherFehlversuche >= 2 &&
      !kIsWeb &&
      defaultTargetPlatform != TargetPlatform.linux &&
      defaultTargetPlatform != TargetPlatform.macOS &&
      defaultTargetPlatform != TargetPlatform.iOS;

  /// Ob hier noch verschluesselte Daten einer frueheren Identitaet liegen —
  /// fuer den Hinweis auf dem Startbildschirm. Gemerkt und nicht bei jedem
  /// Zeichnen von der Platte gefragt.
  bool alteDaten = false;

  /// NIE WAEHREND DES LOESCHENS UND NIE DANACH: die Dateien gehen erst nach dem ersten Warten, und
  /// unter Windows haelt sie manchmal noch jemand fest. Die Startseite sagte solange, dass hier
  /// etwas liegt. Nach dem Loeschen gilt: hier war nie jemand. Den Rest holt der naechste Start.
  void _pruefeAlteDaten() => alteDaten = !_loescht && (_echt?.alteDatenDa ?? false);

  /// Ob beim letzten [boot] schon ein ANDERES BitDM auf diesem Rechner lief
  /// (core/store/instanz_sperre.dart).
  ///
  /// Wie bei [schluesselspeicherZu] bleibt [bereit] dann false: dieses Fenster
  /// fasst nichts an, zeigt nur, was los ist, und bietet "Erneut versuchen".
  bool schonOffen = false;

  /// Ob [boot] gerade laeuft — der Knopf "Erneut versuchen" ruht solange.
  bool get startetGerade => _bootLauf != null;
  Future<void>? _bootLauf;

  /// Die eingerichteten Faktoren, so wie sie in der Fachdatei stehen.
  ///
  /// Leer heisst: keine Sperre. Die App oeffnet dann ohne Rueckfrage, und die
  /// Entropie liegt im Schluesselspeicher des Geraets.
  List<KeySlot> faktoren = const [];

  final _abos = <StreamSubscription<Object?>>[];
  final _zufall = Random();

  /// Liest die Faktoren und oeffnet die Identitaet, wenn es eine gibt.
  ///
  /// Darf noch einmal gerufen werden, solange [bereit] false ist ("Erneut
  /// versuchen"). Ein Aufruf, waehrend schon einer laeuft, wartet auf
  /// denselben Lauf — ein Doppelklick oeffnet die Datenbank nicht zweimal.
  Future<void> boot() => _bootLauf ??= _boot();

  /// Ob [raeumeSendeResteAuf] in diesem Lauf schon dran war.
  bool _resteGeraeumt = false;

  Future<void> _boot() async {
    if (!_resteGeraeumt) {
      _resteGeraeumt = true;
      unawaited(raeumeSendeResteAuf());
    }
    // Ein neues Fenster (oberflaeche/buehne.dart) weiss noch von nichts.
    _gemeldeteVorschau = null;
    try {
      await _ladeFaktoren();
      // NOCH EINMAL, UND SIE IST GESPERRT: die Oberflaeche wurde neu
      // aufgebaut, waehrend BitDM weiterlief (oberflaeche/buehne.dart). Die
      // Sperre geht womoeglich gerade erst zu; der Kern saehe sich dann noch
      // offen, und der Sperrbildschirm verschwaende vor einer Datenbank, die
      // zugeht.
      if (bereit && gesperrt) return;
      try {
        hatIdentitaet = await core.initialize();
        gesperrt = false;
      } on LockedException {
        // Es GIBT eine Identitaet, sie liegt nur in einem Fach, das noch
        // niemand geoeffnet hat. Das ist kein Fehler, sondern der Zweck.
        schluesselspeicherZu = false;
        schonOffen = false;
        hatIdentitaet = true;
        gesperrt = true;
        bereit = true;
        return;
      } on VaultFormatException {
        // DIE FACHDATEI IST UNLESBAR, und im Schluesselspeicher liegt nichts:
        // es gab eine Sperre, also eine Identitaet (sonst oeffnet
        // VaultSecretStore.read ohne sie). Bis 22.12.2026 zeigte die App hier
        // den ersten Start, und "Identitaet anlegen" haette die Datenbank
        // geloescht.
        // Der Sperrbildschirm hat ohne Faktor noch zwei Wege: die zwoelf
        // Woerter und das Zuruecksetzen.
        schluesselspeicherZu = false;
        hatIdentitaet = true;
        gesperrt = true;
        bereit = true;
        return;
      } on SchluesselspeicherException {
        // Der Speicher ist zu, nicht leer — siehe [schluesselspeicherZu].
        schluesselspeicherZu = true;
        _speicherFehlversuche++;
        schonOffen = false;
        return;
      } on SchonOffenException {
        schonOffen = true;
        return;
      }
      schluesselspeicherZu = false;
      _speicherFehlversuche = 0;
      schonOffen = false;
      if (!hatIdentitaet && (_echt?.loeschenNachgeholt ?? false)) {
        // Der Kern hat ein "Alles loeschen" zu Ende gebracht. Was die
        // Oberflaeche dazu ablegt, geht jetzt auch.
        await _ladeFaktoren();
        if (!_echt!.loeschtGanzUndStill) await _loescheWalletAblage();
        await _vergissAnzeige();
        unawaited(push?.melde_ab());
        alteDaten = false;
      } else {
        _pruefeAlteDaten();
      }
      // Nach einem Neustart sagt es nur noch der Vermerk (B-007).
      if (!hatIdentitaet && (_echt?.warAbgemeldet ?? false)) abgemeldetHinweis = true;
      if (hatIdentitaet) await _nachIdentitaet();
      // Vielleicht ging die Seite beim Loeschen zu, bevor das durch war.
      if (!hatIdentitaet) unawaited(webPush?.meldeAb());
      bereit = true;
      // Nur, wo es niemand merkt. Sonst beim naechsten Start oder vor der
      // naechsten Identitaet.
      if (!hatIdentitaet && (_echt?.eintragGehtStill ?? false)) {
        unawaited(_raeumeRestNach());
      }
    } finally {
      unawaited(_erneuerePush());
      _bootLauf = null;
      notifyListeners();
    }
  }

  Future<void> _ladeFaktoren() async {
    try {
      final v = await tresor?.faecher();
      faktoren = v?.slots ?? const [];
      // Ohne Fachdatei gilt die Werkseinstellung: alle 15 Minuten. Wer sie
      // ausschaltet, schreibt eine Datei mit 0 — die bleibt dann auch 0.
      empfangsTakt = EmpfangsTakt.vonMinuten(
          v?.empfangsTaktMinuten ?? KeyVault.empfangsTaktAbWerk);
      _nieSperren = (v?.sperrfristSekunden ?? 0) < 0;
      sperrfrist = _nieSperren ? Duration.zero : (v?.sperrfrist ?? Duration.zero);
    } catch (e) {
      // Eine unlesbare Fachdatei darf die App nicht am Starten hindern — sonst
      // kaeme man nicht einmal mehr an den Knopf, mit dem sich alles loeschen
      // laesst.
      letzterFehler = '$e';
      faktoren = const [];
    }
  }

  /// Die Faktoren OHNE das Panik-Fach — das, was die Einstellungen zeigen.
  ///
  /// Solange die App gesperrt ist, ist [AppPreferences.panikFach] nicht
  /// lesbar (es liegt in der Datenbank), und das Panik-Fach zaehlt als
  /// gewoehnliches Passwort. Genau das soll es: der Sperrbildschirm bietet
  /// dann ein Passwortfeld an, und wer es mit dem Panik-Passwort fuellt,
  /// loescht.
  List<KeySlot> get sichtbareFaktoren =>
      faktoren.where((s) => s.id != einstellungen.panikFach).toList();

  bool get hatPanikPasswort =>
      einstellungen.panikFach != null &&
      faktoren.any((s) => s.id == einstellungen.panikFach);

  /// Ob der SPERRBILDSCHIRM ein Passwortfeld anbietet: sobald es irgendein
  /// Passwort-Fach gibt — auch das Panik-Fach.
  ///
  /// NICHT [hatFaktor], denn der sieht nur [sichtbareFaktoren]. Nach einem
  /// Kaltstart ist das egal (die Einstellungen sind noch zu, das Panik-Fach
  /// zaehlt als Passwort). Nach `sperreWieder` stehen die Einstellungen aber
  /// noch im Speicher: wer nur Fingerabdruck plus Panik-Wort hatte, sah bis
  /// 26.09.2026 dann KEIN Passwortfeld und konnte das Panik-Wort nirgends
  /// eingeben. So zeigt der Sperrbildschirm in beiden Faellen dasselbe — und
  /// verraet nicht, ob hinter dem Feld ein echtes Passwort oder das
  /// Panik-Wort steht.
  bool get sperreBietetPasswort =>
      faktoren.any((s) => s.kind == UnlockFactorKind.passphrase);

  /// Ob es ueberhaupt einen Faktor dieser Art gibt.
  bool hatFaktor(UnlockFactorKind art) =>
      sichtbareFaktoren.any((s) => s.kind == art);

  // ═══════════════════════════════════════════════════════════════ Entsperren

  /// Entsperrt mit dem Fingerabdruck oder dem Gesicht.
  ///
  /// Die App fragt nichts davon selbst ab und bekommt es nie zu sehen. Sie
  /// versucht nur, den Fachschluessel zu lesen; die Abfrage zeigt das System.
  Future<bool> entsperreMitBiometrie() =>
      _entsperreMit(_keystoreFaktor(UnlockFactorKind.biometric));

  /// Entsperrt mit der Sperre des Geraets — PIN, Muster oder Passwort.
  Future<bool> entsperreMitGeraetePin() =>
      _entsperreMit(_keystoreFaktor(UnlockFactorKind.deviceCredential));

  /// Entsperrt mit dem App-Passwort.
  ///
  /// [geraeteGebunden] ist hier false: dieses Fach haengt an nichts als dem
  /// Passwort. Wer die Fachdatei kopiert, kann in Ruhe auf eigener Hardware
  /// probieren — deshalb verlangt der Faktor beim Anlegen ein starkes
  /// Passwort und rechnet mit Argon2id.
  Future<bool> entsperreMitPasswort(String passwort) => _entsperreMit(
      PassphraseFactor(passwort, geraeteGebunden: false, label: 'Passwort'));

  /// Entsperrt mit einem Sicherheitsschluessel.
  ///
  /// [pin] ist die PIN DES STICKS. Null, solange sie nicht bekannt ist — der
  /// Faktor meldet dann [StickPinNoetigException], und die Oberflaeche fragt
  /// nach.
  Future<bool> entsperreMitStick({String? pin, StickWeg weg = StickWeg.usb}) =>
      _entsperreMit(HardwareKeyFactor(oeffne: _wegZum(weg), pin: pin));

  /// Der Weg zum Stick, oder ein klarer Fehler statt eines Absturzes.
  StickOeffner _wegZum(StickWeg weg) {
    final zugang = stickZugang;
    if (zugang == null) {
      throw const LockUnavailableException('kein Weg zum Stick');
    }
    return () => zugang(weg);
  }

  /// Oeffnet mit den ZWOELF WOERTERN — der Weg, wenn das Passwort vergessen,
  /// der Stick verloren oder der Fingerabdruck-Schluessel ungueltig ist.
  ///
  /// WARUM DAS GEHT: hinter jedem Faktor liegt dieselbe Entropie, aus der die
  /// zwoelf Woerter bestehen, und aus ihr folgt der Datenbankschluessel
  /// (KeyDerivation.databaseKey). Aus den richtigen Woertern entsteht also
  /// genau der Schluessel der vorhandenen Datenbank — die Nachrichten sind
  /// wieder da, und beim Relay aendert sich nichts.
  ///
  /// Wirft [InvalidRecoveryPhraseException], wenn die zwoelf zusammen keine
  /// gueltige Phrase sind, und [UnlockFailedException], wenn sie zu einer
  /// ANDEREN Identitaet gehoeren. In beiden Faellen ist nichts veraendert.
  ///
  /// Die alten Faktoren bleiben, bis eine neue Sperre eingerichtet ist
  /// ([ersetzePasswort], [ersetzeBiometrie]); der Beleg dafuer liegt danach
  /// bereit wie nach einer frischen Anmeldung.
  Future<bool> entsperreMitWoertern(List<String> woerter) async {
    final t = tresor;
    if (t == null) throw const LockUnavailableException('nicht verfuegbar');
    final entropie = _entropieAus(woerter);
    final beleg = await t.oeffneMitEntropie(entropie,
        oeffnetDatenbank: (e) async =>
            await _echt?.oeffnetDatenbank(e) ?? false);
    try {
      final ok = await _nachDemOeffnen();
      _nachweis = ok ? beleg : null;
      return ok;
    } catch (_) {
      // Die Woerter gehoeren hierher, aber die Datenbank geht trotzdem nicht
      // auf (beschaedigt). Dann bleibt die App zu, wie sie war.
      if (gesperrt) t.sperre();
      rethrow;
    }
  }

  /// Weist sich mit den zwoelf Woertern aus — wie [bestaetigeMitPasswort],
  /// nur ohne einen Faktor. false: andere Woerter.
  Future<bool> bestaetigeMitWoertern(List<String> woerter) async {
    final t = tresor;
    if (t == null) throw const LockUnavailableException('nicht verfuegbar');
    try {
      _nachweis = await t.weiseMitEntropieNach(_entropieAus(woerter));
      return true;
    } on UnlockFailedException {
      return false;
    }
  }

  static Uint8List _entropieAus(List<String> woerter) {
    if (woerter.length != kRecoveryPhraseWords) {
      throw const InvalidRecoveryPhraseException();
    }
    try {
      return Bip39.mnemonicToEntropy(woerter);
    } on MnemonicException {
      throw const InvalidRecoveryPhraseException();
    }
  }

  /// Ob gerade mit den zwoelf Woertern geoeffnet ist. Dann kann der Nutzer
  /// seine Faktoren vielleicht gar nicht mehr vorlegen, und die Oberflaeche
  /// nimmt auch die Woerter als frische Anmeldung.
  bool get mitWoerternOffen => tresor?.mitWoerternGeoeffnet ?? false;

  /// Vergisst den Beleg der letzten Anmeldung — wenn der Nutzer das, wofuer
  /// er da war, auf spaeter verschiebt.
  void verwirfNachweis() => _nachweis = null;

  /// Anmeldearten, deren Schluessel im gesicherten Bereich ungueltig wurde
  /// ([FachschluesselUngueltig]) — in dieser Sitzung bemerkt. Die Oberflaeche
  /// bietet dann an, sie neu einzurichten.
  final Set<UnlockFactorKind> ungueltigeFaktoren = {};

  Future<bool> _entsperreMit(UnlockFactor faktor) async {
    final t = tresor;
    if (t == null) throw const LockUnavailableException('nicht verfuegbar');
    _amFaktor = true;
    try {
      await t.entsperreMit(faktor);
      // NOCH EINMAL LESEN. Zu gibt der Tresor "nie sperren" als "sofort" aus
      // und zeigt den Platzhalter wie ein Passwort; erst offen kennt er beide.
      // Bis 22.12.2026 blieb es nach einem Neustart bei "sofort" — die App
      // sperrte beim ersten Weglegen, und der Empfang endete, obwohl "nie"
      // eingestellt war. Und mit dem Platzhalter in der Liste scheiterte
      // [ersetzePasswort] an einem Fach, das es gar nicht mehr gab. VOR
      // [_faktorFertig]: das rechnet schon mit der Frist.
      await _ladeFaktoren();
    } on FachschluesselUngueltig {
      ungueltigeFaktoren.add(faktor.kind);
      rethrow;
    } on PanikAusgeloestException {
      // KEIN DIALOG, KEINE MELDUNG. Wer unter Zwang das Panik-Passwort
      // eingibt, soll danach eine App sehen, die aussieht wie frisch
      // installiert — und nicht eine, die "Alles geloescht" ruft.
      _amFaktor = false;
      await _loescheStill();
      gesperrt = false;
      notifyListeners();
      return false;
    } finally {
      _amFaktor = false;
      _faktorFertig();
    }
    return _nachDemOeffnen();
  }

  // ══════════════════════════════════════════════ Frisch bestaetigen

  /// Ob eine folgenreiche Aenderung eine FRISCHE Anmeldung verlangt.
  ///
  /// Nur mit Faktor: ohne Sperre gibt es nichts, womit man sich ausweisen
  /// koennte, und die Oberflaeche fragt dann hoechstens nach.
  bool get brauchtFrischeAnmeldung => sichtbareFaktoren.isNotEmpty;

  /// Ob ein Faktor dieser Art gerade als Ausweis taugt.
  ///
  /// Nicht jeder vorhandene: ein Faktor, der seit dem letzten Entsperren
  /// dazukam, zaehlt erst nach dem naechsten
  /// ([VaultSecretStore.taugtAlsNachweis]). Die Oberflaeche bietet ihn
  /// deshalb gar nicht erst an, statt ihn mit "Entsperren fehlgeschlagen"
  /// abzulehnen.
  bool kannNachweisen(UnlockFactorKind art) {
    final t = tresor;
    return sichtbareFaktoren.any((s) =>
        s.kind == art && (t == null || t.taugtAlsNachweis(s.id)));
  }

  /// Weist sich mit dem Fingerabdruck aus — ohne neu zu entsperren.
  Future<bool> bestaetigeMitBiometrie() =>
      _bestaetigeMit(_keystoreFaktor(UnlockFactorKind.biometric));

  Future<bool> bestaetigeMitGeraetePin() =>
      _bestaetigeMit(_keystoreFaktor(UnlockFactorKind.deviceCredential));

  Future<bool> bestaetigeMitPasswort(String passwort) => _bestaetigeMit(
      PassphraseFactor(passwort, geraeteGebunden: false, label: 'Passwort'));

  Future<bool> bestaetigeMitStick({String? pin, StickWeg weg = StickWeg.usb}) =>
      _bestaetigeMit(HardwareKeyFactor(oeffne: _wegZum(weg), pin: pin));

  /// Legt einen Faktor erneut vor, NUR als Beweis ([VaultSecretStore.weiseNach]):
  /// Kern, Datenbank und Tresor bleiben, wie sie sind. Ein offener Bildschirm
  /// allein ist kein Ausweis — wer das entsperrte Telefon in der Hand hat,
  /// soll damit nicht die Sperre, die Fernloeschung oder die zwoelf Woerter
  /// erreichen.
  ///
  /// Der Beleg wird fuer [entferneFaktor] aufgehoben: den LETZTEN Faktor
  /// nimmt der Tresor nur mit frischem Nachweis heraus.
  ///
  /// Das Panik-Passwort wirkt hier genauso wie am Sperrbildschirm.
  Future<bool> _bestaetigeMit(UnlockFactor faktor) async {
    final t = tresor;
    if (t == null) throw const LockUnavailableException('nicht verfuegbar');
    _amFaktor = true;
    try {
      _nachweis = await t.weiseNach(faktor);
      return true;
    } on FachschluesselUngueltig {
      ungueltigeFaktoren.add(faktor.kind);
      rethrow;
    } on PanikAusgeloestException {
      _amFaktor = false;
      await _loescheStill();
      notifyListeners();
      return false;
    } on EntsperrenAbgebrochen {
      rethrow;
    } on UnlockFailedException {
      return false;
    } finally {
      _amFaktor = false;
      _faktorFertig();
    }
  }

  /// Der Beleg der letzten frischen Anmeldung — einmal verwendbar, nur kurz
  /// gueltig (das prueft der Tresor selbst).
  FrischerNachweis? _nachweis;

  /// Mindestlaenge des Panik-Worts (nach Abzug von Leerzeichen am Rand).
  static const int panikMinLaenge = 4;

  /// Richtet das PANIK-WORT (oder den Panik-Satz) ein oder ersetzt es.
  ///
  /// KEINE NORMALISIERUNG, an keiner Stelle: das Wort geht Zeichen fuer
  /// Zeichen in das Fach, und am Sperrbildschirm geht die Eingabe genauso
  /// unveraendert hinein (derselbe Weg wie beim echten Passwort,
  /// [entsperreMitPasswort]). Ein Satz mit Leerzeichen innen ist deshalb
  /// kein Sonderfall. Leerzeichen am RAND werden abgelehnt statt still
  /// entfernt ([PanikWortUngueltigException]) — sonst passte das Wort am
  /// Sperrbildschirm nicht mehr, sobald man es dort ohne sie tippt, und
  /// gerade im Ernstfall merkte man das zu spaet.
  ///
  /// Wirft [PanikGleichException], wenn es ein echtes Passwort oeffnet — dann
  /// haette dasselbe Wort zwei Bedeutungen, und welche gilt, hinge an der
  /// Reihenfolge der Faecher.
  ///
  /// KEINE STAERKEPROBE wie beim echten Passwort: dieses Fach schuetzt
  /// nichts, es loest nur das Loeschen aus, und ein Wort, das man unter
  /// Druck sicher tippt, ist hier wichtiger als Entropie. Das Fach selbst
  /// ist trotzdem gebaut wie jedes Passwort-Fach (Argon2id, gleiche Werte).
  ///
  /// VERLANGT EINEN FRISCHEN NACHWEIS (seit 18.10.2026, die Oberflaeche holt
  /// ihn ueber `frischBestaetigt`). Sonst [NachweisNoetigException] — und
  /// zwar VOR der Probe gegen die echten Faecher: ohne Nachweis soll auch
  /// nicht zu erfahren sein, ob ein Wort das echte Passwort ist.
  Future<void> setzePanikPasswort(String passwort) async {
    final t = tresor;
    if (t == null) throw const LockUnavailableException('nicht verfuegbar');
    // Ohne Sperre lehnt der Tresor ohnehin ab (kein Panik-Fach ohne echten
    // Faktor) — dann mit seinem eigenen Grund.
    if (brauchtFrischeAnmeldung && !t.nachweisGilt(_nachweis)) {
      throw const NachweisNoetigException();
    }
    if (passwort.trim().length < panikMinLaenge) {
      throw const PanikWortUngueltigException(PanikWortFehler.zuKurz);
    }
    if (passwort != passwort.trim()) {
      throw const PanikWortUngueltigException(PanikWortFehler.randLeer);
    }
    final faktor = PassphraseFactor(passwort,
        geraeteGebunden: false, label: 'Passwort', ohneStaerkeProbe: true);
    // DIE PROBE: oeffnet dieses Wort schon ein echtes Fach? Nur gegen die
    // echten — das alte Panik-Fach loeste sonst hier schon das Loeschen aus.
    for (final s in sichtbareFaktoren
        .where((s) => s.kind == UnlockFactorKind.passphrase)) {
      try {
        await faktor.unlock(s);
        throw const PanikGleichException();
      } on UnlockFailedException {
        // Gut so: es oeffnet dieses Fach nicht.
      }
    }
    final alt = einstellungen.panikFach;
    final slot = await t.fuegePanikHinzu(faktor, nachweis: _nachweis);
    _nachweis = null;
    if (alt != null && faktoren.any((s) => s.id == alt)) {
      await t.entferne(alt);
    }
    await setzeEinstellungen(einstellungen.copyWith(panikFach: slot.id));
    await _ladeFaktoren();
    notifyListeners();
  }

  Future<void> entfernePanikPasswort() async {
    final t = tresor;
    final alt = einstellungen.panikFach;
    if (t == null || alt == null) return;
    if (faktoren.any((s) => s.id == alt)) await t.entferne(alt);
    await setzeEinstellungen(einstellungen.copyWith(loeschePanikFach: true));
    await _ladeFaktoren();
    notifyListeners();
  }

  /// Zweiter Anlauf, ohne einen Faktor zu wechseln.
  Future<bool> entsperren() async {
    if (tresor != null && !(tresor!.istOffen)) {
      // Ohne offenen Tresor gaebe es nichts zu holen. Welcher Faktor es sein
      // soll, entscheidet die Oberflaeche.
      return false;
    }
    return _nachDemOeffnen();
  }

  Future<bool> _nachDemOeffnen() async {
    // ERST JETZT GILT, WAS IN DER FACHDATEI STEHT. Bei zugem Tresor heisst
    // "nie sperren" dort "sofort" ([VaultSecretStore.faecher]), und ein
    // Platzhalter sieht aus wie ein zweites Passwort. Bis 22.12.2026 las hier
    // niemand neu: nach jedem Neustart galt nach dem Entsperren "sofort", und
    // damit war auch der Empfang im Hintergrund still aus.
    await _ladeFaktoren();
    final warGesperrt = gesperrt;
    try {
      hatIdentitaet = await core.initialize();
      gesperrt = false;
      if (_imVordergrund) {
        _weggelegtUm = null;
      } else {
        // WEGGELEGT, WAEHREND DIE ANMELDUNG NOCH LIEF: die Frist beginnt mit dem
        // Oeffnen. Bis 25.12.2026 galt BitDM hier als nie weggelegt und blieb
        // offen, bis es jemand von Hand sperrte.
        //
        // Android gibt das Ergebnis mancher Anmeldung heraus, BEVOR die App
        // wieder vorn ist. Dafuer derselbe Nachlauf wie bei der Dateiwahl.
        final jetzt = DateTime.now();
        _weggelegtUm = jetzt;
        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
          _systemDialogZurueck = jetzt;
        }
        _planeHintergrundSperre();
        // Bei "sofort" ist es damit schon wieder zu.
        if (gesperrt) return true;
      }
      if (hatIdentitaet) {
        await _nachIdentitaet(entsperrt: warGesperrt);
        // DIE OFFENE UNTERHALTUNG GANZ. `_ladeVorschauen` holt je Chat nur die
        // letzte Nachricht — nach Sperren und Entsperren stand im offenen Chat
        // sonst genau eine.
        final offen = offeneUnterhaltung;
        if (offen != null) {
          try {
            await unterhaltungOeffnen(offen);
          } on MessengerException {
            // Die Unterhaltung gibt es nicht mehr — dann bleibt sie leer.
          }
        }
        await _holeEinmalNach();
      }
      notifyListeners();
      if (_imVordergrund) unawaited(_pruefeAnstoss());
      return true;
    } on LockedException {
      gesperrt = true;
      notifyListeners();
      return false;
    }
  }

  // ══════════════════════════════════════════════════════════ Faktoren pflegen

  /// Nimmt den Fingerabdruck als Faktor auf.
  ///
  /// Wirft [LockUnavailableException], wenn das Telefon gar keine
  /// Bildschirmsperre hat — dann gibt es nichts, woran sich etwas binden
  /// liesse.
  Future<void> fuegeBiometrieHinzu() =>
      _fuegeHinzu(_keystoreFaktor(UnlockFactorKind.biometric));

  /// Nimmt die Sperre des Geraets als Faktor auf.
  Future<void> fuegeGeraetePinHinzu() =>
      _fuegeHinzu(_keystoreFaktor(UnlockFactorKind.deviceCredential));

  /// Nimmt ein App-Passwort als Faktor auf.
  ///
  /// Wirft [WeakPassphraseException], wenn das Passwort zu wenig hergibt. Das
  /// ist keine Schikane: dieses Fach haengt an nichts als dem Passwort, und
  /// wer die Fachdatei kopiert, probiert auf eigener Hardware, so lange er
  /// will. Argon2id verteuert jeden Versuch, aber gegen eine vierstellige PIN
  /// reicht das nicht.
  Future<void> fuegePasswortHinzu(String passwort) => _fuegeHinzu(
      PassphraseFactor(passwort, geraeteGebunden: false, label: 'Passwort'));

  /// Richtet ein NEUES App-Passwort ein und nimmt das alte heraus.
  Future<void> ersetzePasswort(String passwort) => _fuegeHinzu(
      PassphraseFactor(passwort, geraeteGebunden: false, label: 'Passwort'),
      ersetzeAlte: true);

  /// Richtet den Fingerabdruck neu ein — etwa, nachdem ein neuer Finger am
  /// Telefon den alten Schluessel ungueltig gemacht hat.
  Future<void> ersetzeBiometrie() => _fuegeHinzu(
      _keystoreFaktor(UnlockFactorKind.biometric),
      ersetzeAlte: true);

  /// Dasselbe fuer die Geraetesperre — nachdem sie am Geraet einmal
  /// ausgeschaltet war.
  Future<void> ersetzeGeraetePin() => _fuegeHinzu(
      _keystoreFaktor(UnlockFactorKind.deviceCredential),
      ersetzeAlte: true);

  /// Nimmt einen Sicherheitsschluessel als Faktor auf.
  ///
  /// Verlangt ZWEI Beruehrungen: einmal, um den Zugang anzulegen, einmal, um
  /// das Geheimnis dazu zu holen. Das ist kein Fehler — anders geht es nicht.
  Future<void> fuegeStickHinzu(
      {String? pin, String? name, StickWeg weg = StickWeg.usb}) async {
    await _fuegeHinzu(HardwareKeyFactor(
      oeffne: _wegZum(weg),
      pin: pin,
      label: (name == null || name.trim().isEmpty)
          ? 'Sicherheitsschluessel'
          : name.trim(),
    ));
  }

  /// Gibt es schon einen Faktor, verlangt der Tresor einen frischen Nachweis
  /// (die Oberflaeche holt ihn vorher ueber `frischBestaetigt`). Sonst
  /// [NachweisNoetigException].
  ///
  /// Der Beleg bleibt bei einem Fehlschlag stehen — ein zu schwaches
  /// Passwort soll nicht schon wieder den Fingerabdruck kosten. Ob er noch
  /// gilt (einmal, zwei Minuten, bis zum Sperren), entscheidet der Tresor.
  ///
  /// [ersetzeAlte]: die bisherigen Faktoren derselben Art gehen danach weg —
  /// das vergessene Passwort, der ungueltige Fingerabdruck. ERST das neue Fach,
  /// DANN die alten: dazwischen ist die App nie ohne Sperre. Das Panik-Wort
  /// bleibt, es ist kein Faktor dieser Liste ([sichtbareFaktoren]).
  Future<void> _fuegeHinzu(UnlockFactor faktor,
      {bool ersetzeAlte = false}) async {
    final t = tresor;
    if (t == null) throw const LockUnavailableException('nicht verfuegbar');
    final ersterFaktor = faktoren.isEmpty && sperrfristAlsZahl == 0;
    final alte = ersetzeAlte
        ? sichtbareFaktoren.where((s) => s.kind == faktor.kind).toList()
        : const <KeySlot>[];
    _amFaktor = true;
    try {
      if (faktor is PassphraseFactor) await _pruefeGegenPanik(t, faktor);
      await t.fuegeHinzu(faktor, nachweis: _nachweis);
      _nachweis = null;
      ungueltigeFaktoren.remove(faktor.kind);
      if (ersterFaktor && verbindungImHintergrund) {
        await t.setzeSperrfrist(sperrfristVorgabeAmRechner);
      }
      for (final s in alte) {
        await t.entferne(s.id, faktor: faktor, ersetzt: true);
      }
    } finally {
      _amFaktor = false;
      // Auch nach einem Fehlschlag neu einlesen: beim Stick kann der Zugang
      // schon angelegt sein, wenn erst das Holen des Geheimnisses scheitert.
      await _ladeFaktoren();
      // DANACH: beim ersten Faktor gibt es erst jetzt etwas zu sperren.
      _faktorFertig();
      notifyListeners();
    }
  }

  /// Die Gegenprobe zu [setzePanikPasswort]: das neue App-Passwort darf nicht
  /// das Panik-Wort sein. Sonst haette dasselbe Wort zwei Bedeutungen, und
  /// beim naechsten Entsperren gewaenne das Loeschen. Wirft
  /// [PanikGleichException].
  ///
  /// OHNE FRISCHEN NACHWEIS SAGT SIE NICHTS — der Tresor lehnt gleich danach
  /// selbst ab. Sonst liesse sich hier durchprobieren, welches Wort loescht.
  Future<void> _pruefeGegenPanik(
      VaultSecretStore t, PassphraseFactor faktor) async {
    if (!hatPanikPasswort || !t.nachweisGilt(_nachweis)) return;
    final fach = faktoren.firstWhere((s) => s.id == einstellungen.panikFach);
    try {
      await faktor.unlock(fach);
    } on UnlockFailedException {
      return; // Gut so: ein anderes Wort.
    }
    throw const PanikGleichException();
  }

  /// Entfernt einen Faktor.
  ///
  /// Beim LETZTEN ist die App danach wieder ungesperrt, und die Entropie liegt
  /// wieder im Schluesselspeicher. Das ist Absicht: eine App, die sich nach
  /// dem Entfernen des letzten Faktors gar nicht mehr oeffnen liesse, waere
  /// eine Falle.
  /// Entfernt einen Kontakt samt Verlauf.
  ///
  /// ES GAB DAFUER KEINEN WEG IN DER OBERFLAECHE. `removeContact` steht seit
  /// jeher im Kern, gerufen hat es niemand — wer eine falsche Adresse
  /// eintippte, wurde sie nie wieder los. Bei 56 Zeichen ist das kein
  /// Randfall.
  Future<void> entferneKontakt(String id) async {
    await core.removeContact(id);
    kontakte.removeWhere((k) => k.id == id);
    vergissVerlauf(id);
    entwuerfe.remove(id);
    geplante.remove(id);
    _verwirfVersandeVon(id);
    _vergissUngelesen(id);
    await _ladeVertrauteNeu();
    notifyListeners();
  }

  Future<void> entferneFaktor(String slotId) async {
    final t = tresor;
    if (t == null) throw const LockUnavailableException('nicht verfuegbar');
    // DER LETZTE ECHTE FAKTOR NIMMT DAS PANIK-FACH MIT. Bliebe es allein
    // stehen, waere die App gesperrt, und der einzige Schluessel, der noch
    // passt, loescht alles.
    final echte = sichtbareFaktoren;
    if (hatPanikPasswort && echte.length == 1 && echte.single.id == slotId) {
      await entfernePanikPasswort();
    }
    final slot = faktoren.where((s) => s.id == slotId).firstOrNull;
    // Beim Schluesselspeicher-Fach muss der Fachschluessel im gesicherten
    // Bereich mit weg. Beim Stick und beim Passwort gibt es nichts
    // aufzuraeumen: der Stick behaelt seinen Zugang, und das Passwort steht
    // nirgends.
    final art = slot?.kind;
    final nachweis = _nachweis;
    _nachweis = null;
    await t.entferne(
      slotId,
      faktor: (art == UnlockFactorKind.biometric ||
              art == UnlockFactorKind.deviceCredential)
          ? _keystoreFaktor(art!)
          : null,
      // Die Oberflaeche verlangt vorher `frischBestaetigt` — dessen Beleg.
      nachweis: nachweis,
    );
    await _ladeFaktoren();
    notifyListeners();
  }

  /// Wie viele Fehlversuche der Stick noch zulaesst.
  ///
  /// Zum Anzeigen, BEVOR jemand die PIN raet: nach acht Fehlversuchen sperrt
  /// sich der Stick endgueltig, und alle Zugaenge darauf sind verloren.
  Future<int?> stickVersuche({StickWeg weg = StickWeg.usb}) async {
    if (stickZugang == null) return null;
    final transport = await _wegZum(weg)();
    await transport.verbinde();
    try {
      return await ClientPin(Ctap2(transport)).verbleibendeVersuche();
    } finally {
      try {
        await transport.trenne();
      } catch (_) {}
    }
  }

  /// Traegt den Anstoss-Endpunkt erneut ein, sobald die Verbindung steht.
  ///
  /// NOETIG, WEIL DER RELAY IHN VERLIEREN KANN: bei einem Serverumzug oder
  /// einem Zuruecksetzen der Datenbank stuende dort nichts mehr, und die App
  /// wuerde nie wieder angestossen — ohne dass irgendwo ein Fehler erschiene.
  void _traegePushEndpunktEin() {
    unawaited(_erneuereWebPush());
    final e = pushEndpunkt;
    if (e == null || !empfangsTakt.angestossen || !_pushPasst(e)) return;
    unawaited(core.setPushEndpoint(e));
  }

  /// Auf dem Startbildschirm gewaehlt: schon die ERSTE Verbindung geht ueber
  /// Tor.
  ///
  /// Den Schalter gab es bis 2.2.0 nur in den Einstellungen, also erst, wenn
  /// die Identitaet angelegt und die App verbunden war — da hatte der Relay
  /// die IP-Adresse schon gesehen (Nachttest vom 22.12.2026).
  bool torBeimStart = false;

  void waehleTorBeimStart(bool an) {
    torBeimStart = an;
    notifyListeners();
  }

  /// VOR [MessengerCore.connect], und ABGEWARTET: laesst sich die Wahl nicht
  /// speichern, wirft das hier, und es wird gar nicht erst verbunden.
  Future<void> _stelleTorVorDemVerbinden() async {
    if (!torBeimStart) return;
    if (!einstellungen.tor) {
      final neu = einstellungen.copyWith(tor: true);
      final echt = _echt;
      if (echt == null) {
        await core.setPreferences(neu);
      } else {
        await echt.setPreferences(neu, verbinden: false);
      }
      einstellungen = neu;
    }
    torBeimStart = false;
  }

  // ─────────────────────────────────────────────────── Eigener Server
  //
  // Was dahinter geschieht, steht in core/serverwechsel.dart. Hier nur, was
  // die Oberflaeche davon braucht, und Push.

  /// Im Einstieg gewaehlt: schon die ERSTE Anmeldung geht dorthin, und der
  /// mitgelieferte Server erfaehrt nichts von dieser ID. Nur im Speicher.
  EigenerServer? serverBeimStart;

  /// Der gewaehlte Server, oder null fuer den mitgelieferten.
  EigenerServer? get eigenerServer =>
      hatIdentitaet ? _echt?.eigenerServer : serverBeimStart;

  /// Der Weg ueber Tor, wenn eingeschaltet, auch schon im Einstieg.
  SocksZiel? get _torZiel =>
      einstellungen.tor || !hatIdentitaet && torBeimStart
          ? SocksZiel('127.0.0.1', einstellungen.torPort)
          : null;

  /// Sieht nach, ob dort ein BitDM-Server steht. Wirft nie, meldet nichts an.
  Future<ServerErgebnis> pruefeServerAdresse(EigenerServer s) =>
      pruefeServer(s, socks: _torZiel);

  /// Wie er heisst: der gewaehlte, sonst der mitgelieferte.
  String get serverName => eigenerServer?.name ?? mitgelieferterServer;
  String get mitgelieferterServer => _echt?.mitgelieferterServer ?? 'bitdm.net';

  /// Ob [s] nur ein anderer Name fuer den mitgelieferten Server ist.
  bool istMitgeliefert(EigenerServer s) =>
      _echt?.istMitgeliefert(s) ?? false;

  /// Empfangene Dateien, die nach dem Umstellen nicht mehr zu laden sind.
  int get nochNichtGeladen => hatIdentitaet ? _echt?.nochNichtGeladen ?? 0 : 0;

  /// Stellt um, null heisst zurueck. NUR AUF EINEN DRUCK IN DER APP: kein Link,
  /// kein QR-Code und keine Nachricht fuehrt hierher.
  Future<void> stelleServerUm(EigenerServer? neu) async {
    if (!hatIdentitaet) {
      serverBeimStart = neu != null && istMitgeliefert(neu) ? null : neu;
      notifyListeners();
      return;
    }
    _wiederverbindung?.cancel();
    _wiederverbindung = null;
    _fehlversuche = 0;
    await _echt?.wechsleServer(neu);
    // EINE NEUE PUSH-ADRESSE: an der alten erkennten die beiden Server
    // einander dasselbe Handy. Ob der neue sie annimmt, sagt [_pushPasst].
    if (empfangsTakt.angestossen) {
      try {
        await _startePush();
      } on PushException {
        pushGestoert = true;
      }
    }
    notifyListeners();
  }

  /// Ob der Server diese Push-Adresse annimmt.
  bool _pushPasst(String endpunkt) =>
      eigenerServer?.nimmtPush(endpunkt) ?? PushAnbindung.eigenerServer(endpunkt);

  /// VOR [MessengerCore.connect], und abgewartet, wie
  /// [_stelleTorVorDemVerbinden]: laesst es sich nicht speichern, wird gar
  /// nicht erst verbunden, schon gar nicht mit dem falschen.
  Future<void> _stelleServerVorDemVerbinden() async {
    final s = serverBeimStart;
    if (s == null) return;
    await _echt?.wechsleServer(s, verbinden: false);
    serverBeimStart = null;
  }

  Future<void> _nachIdentitaet({bool entsperrt = false}) async {
    unawaited(ladeWallet());
    meineAdresse = core.myId;
    await _ladeEinstellungen();
    await _stelleTorVorDemVerbinden();
    await _stelleServerVorDemVerbinden();
    await _sicherungZaehltAb();
    await raeumeAbgelaufeneWeg();
    kontakte = await core.getContacts();
    // AUCH DIE GRUPPEN UND JE EINE VORSCHAU. Bis 25.09.2026 lud der Start nur
    // die Kontakte: nach jedem Neustart fehlten alle Gruppen in der Liste,
    // bis zufaellig ein Kontaktereignis sie nachlud, und jede Zeile sagte
    // "Neuer Kontakt" statt der letzten Nachricht (Emulatorlauf).
    gruppen = await core.getGruppen();
    ausgetretene = await core.getAusgetretene();
    _nimmGruppenExtra(await _holeGruppenExtra());
    await _ladeVorschauen();
    await _ladeUngelesen();
    await _ladeVerteiler();
    await _ladeEntwuerfe();
    await _ladeFernloeschung(entsperrt: entsperrt);
    await _ladeBlockierte();
    _hoereZu();
    // Was der Relay schon vor diesem Abo gesagt hat (etwa vor dem Sperren).
    final fassung = core.neuesteFassung;
    if (fassung != null) _nimmNeuesteFassung(fassung);
    _planeVerfall();
    // EINE (FAST) UEBERFAELLIGE FERNLOESCHUNG verbindet nicht mehr. Sie laeuft in
    // ihre Nachfrist (siehe [_planeFernloeschung]); erst wenn jemand sie
    // abbricht, geht die App wieder ins Netz.
    if (_fernNachfrist) {
      _verbindeNachAbbruch = true;
      return;
    }
    // Nicht abwarten: der Kern wirft bei Netzproblemen nicht, er meldet den
    // Zustand. Die Oberflaeche soll sofort da sein, auch im Funkloch.
    unawaited(core.connect());
  }

  // ═══════════════════════════════════════════════════════ Wiederverbinden
  //
  // SOLANGE DIE APP SICHTBAR IST, wartet ein Mensch auf seine Nachricht — da
  // lohnt jeder Versuch. Im Hintergrund nur dort, wo die Verbindung ohnehin
  // stehen bleiben soll ([_leitungBleibt]), und mit viel groesserem Abstand
  // ([maxAbstandHintergrund]); sonst sieht der Wecker nach. Bis 22.12.2026
  // geschah im Hintergrund gar nichts: bei "Staendig" genuegte ein Wechsel
  // vom WLAN ins Mobilfunknetz, und es kam nichts mehr an.
  //
  // Ohne das hier faellt die App beim ersten Funkloch stumm und kommt nie
  // zurueck: RelayClient meldet den Abbruch und ueberlaesst die Entscheidung
  // ausdruecklich dieser Schicht.

  Timer? _wiederverbindung;
  int _fehlversuche = 0;
  bool _imVordergrund = true;

  /// AM PC: ob das Fenster den Fokus hat.
  ///
  /// Am Rechner liegt ein Fenster oft offen HINTER anderen. Flutter meldet
  /// das als `inactive`, und fuer die Sperre zaehlt das bewusst nicht als
  /// weggelegt (home.dart, didChangeAppLifecycleState). Fuers Melden aber
  /// schon: wer gerade im Browser schreibt, sieht die neue Nachricht nicht —
  /// bis Dezember 2026 kam dann trotzdem keine Meldung, solange das Fenster
  /// nicht ganz verkleinert war. Auf dem Telefon bleibt das immer true.
  bool _fensterImFokus = true;

  /// Ob das Fenster den Fokus hat — fuer Tests und die Oberflaeche.
  bool get fensterImFokus => _fensterImFokus;

  /// Ob gerade jemand hinsieht: die App ist vorne UND ihr Fenster hat den
  /// Fokus. Nur dann ist eine neue Nachricht "gesehen".
  bool get _siehtHin => _imVordergrund && _fensterImFokus;

  @visibleForTesting
  bool get weggelegt => !_imVordergrund;

  /// Wie viele Nachrichten seit dem letzten Hinsehen gekommen sind.
  int _ungelesen = 0;

  /// Die Texte kommen von aussen: der Kern kennt die Sprache des Nutzers
  /// nicht, und Uebersetzungen gehoeren nicht in eine Datei, die auch ohne
  /// Oberflaeche laufen soll.
  String einNeuText = 'Neue Nachricht';
  String Function(int) mehrereNeuText = (n) => '$n neue Nachrichten';

  /// Groesster Abstand zwischen zwei Versuchen.
  ///
  /// 30 Sekunden und nicht mehr: wer die App offen hat, soll nicht minutenlang
  /// auf eine Verbindung warten, die laengst wieder da waere.
  static const Duration maxAbstand = Duration(seconds: 30);

  /// Dasselbe, wenn die App auf dem Handy verdeckt ist und die Verbindung
  /// trotzdem stehen soll. Dort zahlt jeder Versuch der Akku.
  static const Duration maxAbstandHintergrund = Duration(minutes: 5);

  /// Wird von der Oberflaeche am PC gemeldet, wenn das Fenster den Fokus
  /// verliert oder zurueckbekommt (siehe [_fensterImFokus]).
  ///
  /// NUR FUERS MELDEN UND LESEN. Keine Sperrfrist, kein Hintergrundempfang,
  /// keine Verbindung: ein Fenster ohne Fokus ist nicht weggelegt, und wer
  /// kurz in den Browser wechselt, soll nicht vor dem Sperrbildschirm stehen.
  void fensterFokus(bool fokus) {
    if (_fensterImFokus == fokus) return;
    _fensterImFokus = fokus;
    if (!fokus) return;
    // Zurueck im Fenster: wie beim Zurueckkommen in die App ([vordergrund]).
    // Meldung weg, Zaehler auf null — sonst zaehlte er beim naechsten
    // Wegklicken von der alten Zahl weiter.
    _ungelesen = 0;
    unawaited(Benachrichtigungen.instanz.raeumeAuf());
    // Verdeckt oder gesperrt: dann ist das Sache von [vordergrund] und dem
    // Entsperren, und den Kern fasst hier nichts an.
    if (!_imVordergrund || gesperrt) return;
    // Was waehrenddessen in die offene Unterhaltung kam, ist jetzt gesehen.
    final offen = offeneUnterhaltung;
    if (offen != null && ungelesen.remove(offen) != null) {
      unawaited(core.markRead(offen));
      notifyListeners();
    }
  }

  /// Wird von der Oberflaeche gemeldet, wenn die App in den Vorder- oder
  /// Hintergrund geht.
  void vordergrund(bool sichtbar) {
    if (_imVordergrund == sichtbar) return;
    _imVordergrund = sichtbar;
    _echt?.leitungBeobachten = sichtbar || verbindungImHintergrund;
    if (sichtbar) {
      // Was im Hintergrund war, zaehlt nicht: dort ist die Leitung mit Absicht
      // zu, und gleich steht sie wieder.
      if (ohneNetzSeit != null) ohneNetzSeit = DateTime.now();
      // Ab hier entscheidet [_sollWiederSperren] — mit derselben Rechnung.
      _hintergrundSperre?.cancel();
      _hintergrundSperre = null;
      unawaited(_beendeHintergrundempfang());
      // Zurueck aus der App, die einen Anhang geoeffnet hat: deren
      // Klartextkopie hat ausgedient ([anhangOeffnen]).
      unawaited(_gibExterneFrei());
      // DIE MELDUNGEN ZUERST, auch wenn gleich gesperrt wird: sonst blieb die
      // Benachrichtigung nach dem Zurueckkommen stehen, und der Zaehler zaehlte
      // beim naechsten Weglegen von der alten Zahl weiter.
      _ungelesen = 0;
      unawaited(Benachrichtigungen.instanz.raeumeAuf());
      _fernBeimZurueckkommen();
      if (_sollWiederSperren()) {
        unawaited(sperreWieder());
        return;
      }
      // Schon im Hintergrund zugesperrt (oder gerade dabei): nichts, was
      // jetzt folgt, darf den Kern noch anfassen.
      if (gesperrt) return;
      // VOR DEM ERSTEN BILD: im Hintergrund lief kein Wecker. Das Aufraeumen
      // unten geht durch die Datenbank, und so lange stand Abgelaufenes noch
      // einmal da (Testlauf vom 22.12.2026).
      if (vergissAbgelaufene()) notifyListeners();
      // Was im Hintergrund in die offene Unterhaltung kam, ist jetzt gesehen.
      final offen = offeneUnterhaltung;
      zurueckUm = offen == null ? null : DateTime.now();
      if (offen != null && ungelesen.remove(offen) != null) {
        // Die Linie steht schon, vor der ersten davon.
        zurueckUm = null;
        unawaited(core.markRead(offen));
        // Bescheid sagen: sonst blieb die alte Zahl an der Chatzeile und im
        // Namen des Browser-Tabs stehen, bis zufaellig etwas anderes kam.
        notifyListeners();
      }
      unawaited(_pruefeAnstoss());
      unawaited(raeumeAbgelaufeneWeg());
      unawaited(holeVonSelbst());
      _fehlversuche = 0;
      if (verbindung != ConnectionState.online && !_fernNachfrist) {
        unawaited(_versucheVerbindung());
      } else {
        // "VERBUNDEN" GLAUBT MAN ERST NACH EINER ANTWORT: die Leitung kann im
        // Hintergrund still gestorben sein. Bis 22.12.2026 half dann nur ein
        // Neustart der App.
        unawaited(_echt?.leitungPruefen());
      }
    } else {
      _weggelegtUm = DateTime.now();
      // ZUERST: bei "sofort" ist danach nichts mehr offen, und der
      // Hintergrundempfang unten startet gar nicht erst.
      _planeHintergrundSperre();
      _verfallTakt?.cancel();
      _verfallTakt = null;
      // AM RECHNER UND IM BROWSER BLEIBT DIE LEITUNG. Dort gibt es weder
      // Akku-Noete noch einen Vordergrunddienst; ein verstecktes Fenster, das
      // die Verbindung kappt und nur alle 15 Minuten nachsieht, kam einfach
      // zu spaet an.
      if (verbindungImHintergrund) return;
      _wiederverbindung?.cancel();
      _wiederverbindung = null;
      if (trenntBeimWeglegen) {
        unawaited(_trenneImTakt());
        return;
      }
      unawaited(_starteHintergrundempfang());
    }
  }

  /// Ob die Verbindung stehen bleibt, wenn die App verdeckt ist — am Rechner
  /// und im Browser. Android trennt und uebergibt an den Hintergrundempfang,
  /// das iPhone trennt nur: iOS haelt eine verdeckte App nach Sekunden an.
  bool verbindungImHintergrund = false;

  /// Ob die Verbindung beim Weglegen sofort zugeht: auf dem iPhone. Dort gibt
  /// es keinen Empfang im Hintergrund, dem man sie uebergeben koennte.
  bool trenntBeimWeglegen = false;

  // ═══════════════════════════════════════════════════ Empfang im Hintergrund

  /// Der Vordergrunddienst. Null in Tests.
  EmpfangsDienst? empfangsDienst;

  /// Wie oft im Hintergrund nachgesehen wird.
  ///
  /// Steht in der Fachdatei neben der Sperrfrist und NICHT in den
  /// Einstellungen: die liegen in der verschluesselten Datenbank, und die ist
  /// beim Sperren zu.
  EmpfangsTakt empfangsTakt = EmpfangsTakt.aus;

  /// Texte fuer die dauerhafte Benachrichtigung. Der Kern kennt keine Sprache.
  String empfangTitelText = 'BitDM';
  String empfangLaeuftText = 'Empfangsbereit';

  Timer? _empfangsTimer;

  // Der Rest zum Empfang bei geschlossener App steht in
  // app_state_empfang.dart: der Wecker, der Blick nach Nachrichten, der Plan
  // fuer Android und was geschieht, wenn Android den Dienst beendet. Hier nur
  // die Felder — eine Extension kann keine haben.

  /// Die Android-Seite dazu. Null in Tests, am Rechner und im Browser.
  Empfangswecker? empfangswecker;

  /// Warum der staendige Empfang gerade NICHT laeuft: 'zeitAbgelaufen' oder
  /// 'nichtErlaubt', oder null. Solange es steht, sieht BitDM wie im
  /// 15-Minuten-Takt nach, und die Einstellungen sagen es.
  String? empfangsHindernis;

  /// Ob der Anstoss (Push) gerade nicht geht: kein Verteiler mehr da, oder er
  /// nimmt BitDM nicht an. Dann sieht BitDM selbst alle 15 Minuten nach.
  bool pushGestoert = false;

  /// Der Verteiler nutzt einen fremden Server; von dort kommt kein Anstoss.
  bool pushFremd = false;

  /// [setzeEmpfangsTakt] meldet BitDM gerade beim Verteiler an. Die Stufe steht
  /// erst danach auf "Anstoss", eine Absage kann aber schon vorher kommen.
  bool _pushMeldetAn = false;

  /// So lange darf der Verteiler auf die Anmeldung schweigen. Danach gilt der
  /// Anstoss als gestoert, bis doch noch ein Endpunkt kommt. Kuerzer nur im Test.
  Duration pushGeduld = const Duration(seconds: 20);
  Timer? _pushFrist;

  /// Alle weiteren Texte fuer Meldungen, in der Sprache des Nutzers.
  Meldetexte get meldetexte => _meldetexte;
  Meldetexte _meldetexte = const Meldetexte();
  set meldetexte(Meldetexte neu) {
    _meldetexte = neu;
    unawaited(_merkeWebPushMeldung());
  }

  /// Wohin das Antippen einer Meldung fuehrt (core/melde_ziele.dart).
  final MeldeZiele meldeZiele = MeldeZiele();

  /// Eine angetippte Meldung wartet darauf, dass die Oberflaeche sie oeffnet
  /// — bei gesperrter App erst nach dem Entsperren.
  Sprungziel? sprungziel;

  /// Woher die Nachrichten kommen, die in der stehenden Meldung zusammen-
  /// gezaehlt sind: aus EINER Unterhaltung fuehrt das Antippen dorthin.
  final _gemeldeteChats = <String>{};

  /// Wie lange ein Blick die Verbindung offen haelt, damit der Relay seine
  /// Warteschlange leeren kann, wie oft er es versucht und mit welcher Pause;
  /// und wie lange er auf eine Verbindung wartet, die schon im Aufbau ist.
  /// Zusammen unter BitdmMaschine.BLICK_HOECHSTENS_MS. Veraenderlich nur fuer
  /// Tests.
  Duration blickOffen = const Duration(seconds: 20);
  Duration blickPause = const Duration(seconds: 4);
  Duration blickGeduld = const Duration(seconds: 20);
  static const int blickVersuche = 3;

  /// Woher die Zeit der naechsten geplanten Nachricht kommt. Nur der echte
  /// Kern kennt sie; in Tests hereinreichbar, wie [verfallsQuelle].
  @visibleForTesting
  DateTime? Function()? geplantQuelle;

  Future<void>? _blickLauf;
  DateTime? _letzterBlick;
  EmpfangsPlan? _gemeldeterPlan;
  Future<void> _planLauf = Future<void>.value();
  Merkzettel? _merkzettel;

  /// Ob [einstellungen] die gespeicherten sind und nicht die ab Werk. Nach
  /// einem Start, der am Sperrbildschirm endet, sind sie es nicht.
  bool _einstellungenBekannt = false;

  /// Ob der Hintergrundempfang gerade ueberhaupt etwas ausrichten KANN.
  ///
  /// Bei eingeschalteter Sperre und abgelaufener Frist ist die Entropie weg —
  /// und ohne sie gibt es keinen Identitaetsschluessel, ohne den der Relay
  /// nicht einmal die Frage beantwortet, ob etwas anliegt.
  bool get empfangMoeglich =>
      empfangsTakt.an && hatIdentitaet && !gesperrt && !_sperrtGleich;

  /// Ob die App beim naechsten Weglegen sofort zusperrt.
  bool get _sperrtGleich =>
      faktoren.isNotEmpty && !_nieSperren && sperrfrist == Duration.zero;

  /// Ob der Hintergrundempfang mit der Sperrfrist endet (1 oder 5 Minuten).
  /// Die Frist wird dafuer NICHT verlaengert — siehe "Sperren im
  /// Hintergrund". Die Einstellungen sagen das dazu.
  bool get empfangEndetMitFrist =>
      empfangMoeglich && faktoren.isNotEmpty && !_nieSperren;

  /// Die Anbindung an den Verteiler auf dem Telefon.
  ///
  /// Ersetzbar, weil der Verteiler eine ANDERE App auf demselben Telefon ist —
  /// nachbauen laesst er sich nicht, und ohne Ersatz bliebe der Fall
  /// "Verteiler weigert sich" ungeprueft. Genau der ist der haeufigste.
  PushAnbindung? push;

  /// Der zuletzt vom Verteiler genannte Endpunkt.
  String? pushEndpunkt;

  /// Endpunkte frueherer Identitaeten, die hier nie wieder gelten ([_vergissPush]).
  /// Nur der Streuwert, zum Vergleichen genuegt er.
  final _pushVorbei = <int>{};

  /// DIE ADRESSE FUER DEN ANSTOSS GEHOERT ZU EINER IDENTITAET und geht mit ihr, samt der
  /// Einstellung. Die naechste faengt an wie ab Werk.
  ///
  /// WARTET AUF NICHTS. Antwortet niemand, gilt die alte Adresse trotzdem nicht mehr:
  /// [nimmPushEndpunkt] weist sie ab, und [_startePush] meldet BitDM immer neu an.
  void _vergissPush() {
    final alt = pushEndpunkt;
    final war = empfangsTakt.angestossen || alt != null;
    if (alt != null) _pushVorbei.add(alt.hashCode);
    _pushFrist?.cancel();
    pushEndpunkt = null;
    pushFremd = pushGestoert = false;
    empfangsTakt = EmpfangsTakt.vonMinuten(KeyVault.empfangsTaktAbWerk);
    if (war) unawaited(push?.melde_ab());
  }

  /// [verteiler]: welche Push-App, wenn es mehrere gibt.
  Future<void> setzeEmpfangsTakt(EmpfangsTakt takt, {String? verteiler}) async {
    final vorher = empfangsTakt;

    // ERST DAS, WAS FEHLSCHLAGEN KANN. Waere die Einstellung schon
    // gespeichert, wenn sich der Verteiler weigert, stuende in der App
    // "Anstoss" — und es liefe nichts. Ein Zustand, den der Nutzer nicht von
    // einem echten unterscheiden kann und der erst auffaellt, wenn tagelang
    // keine Nachricht kommt.
    final t = tresor;
    try {
      if (takt.angestossen && !vorher.angestossen) {
        _pushMeldetAn = true;
        await _startePush(verteiler: verteiler);
      }
      if (t != null) await t.setzeEmpfangsTakt(takt.minuten);
      empfangsTakt = takt;
    } finally {
      _pushMeldetAn = false;
    }
    if (!takt.an) await _beendeHintergrundempfang();

    // Beim Wegwechseln erst danach abmelden: waere es davor, und das
    // Speichern schluege fehl, waere der Verteiler weg und die Einstellung
    // stuende weiter auf Anstoss.
    if (vorher.angestossen && !takt.angestossen) {
      await _beendePush();
    }
    notifyListeners();
  }

  // ─────────────────────────── Meldungen bei geschlossener Web-App

  /// Der Weg ueber den Push-Dienst des Browsers (core/web_push.dart). Null
  /// ausserhalb des Browsers.
  WebPush? webPush;

  /// Der Schluessel des Relays dafuer. Null: der Betreiber bietet es nicht an,
  /// dann gibt es auch keinen Schalter.
  String? webPushSchluessel;

  bool get webPushAngeboten =>
      webPush != null && webPushSchluessel != null && webPush!.lage != WebPushLage.gehtNicht;

  /// Ob gerade wirklich etwas kaeme: eingeschaltet, vom Browser erlaubt und mit
  /// App-Passwort. Ohne eines davon steht der Schalter auf aus.
  bool get webPushAn =>
      einstellungen.webPush && (webPush?.erlaubt ?? false) && faktoren.isNotEmpty;

  /// Schaltet um. Wirft [WebPushException], wenn der Browser nicht will — die
  /// Einstellung bleibt dann, wie sie war.
  Future<void> setzeWebPush(bool an) async {
    final w = webPush;
    final k = webPushSchluessel;
    if (w == null || k == null) return;
    if (an) {
      final adresse = await w.melde(k);
      await _merkeWebPushMeldung(immer: true);
      await core.setPushEndpoint(adresse);
      await setzeEinstellungen(einstellungen.copyWith(webPush: true));
    } else {
      await setzeEinstellungen(einstellungen.copyWith(webPush: false));
      // ERST beim Relay loeschen, DANN beim Browser — wie bei [_beendePush].
      await core.setPushEndpoint(null);
      await w.meldeAb();
    }
  }

  /// Nach jeder Anmeldung: bietet der Relay es an, und gilt die Anmeldung beim
  /// Browser noch? Safari verliert sie manchmal von selbst.
  Future<void> _erneuereWebPush() async {
    if (webPush == null) return;
    if (_echt case final echt?) await webPushNachAnmeldung(echt.webPushSchluessel);
  }

  /// [k]: der Schluessel, den der Relay gerade genannt hat.
  @visibleForTesting
  Future<void> webPushNachAnmeldung(String? k) async {
    final w = webPush;
    if (w == null) return;
    if (k != webPushSchluessel) {
      webPushSchluessel = k;
      notifyListeners();
    }
    unawaited(w.raeumeAuf());
    if (k == null) return;
    // BEI JEDER VERBINDUNG, nicht nur beim Umschalten: wer ohne Netz abschaltet
    // oder die Erlaubnis im Browser entzieht, liesse die Adresse sonst dort.
    if (!webPushAn) {
      unawaited(w.meldeAb());
      return core.setPushEndpoint(null);
    }
    final adresse = await w.aktuell(k);
    if (adresse == null) return;
    await _merkeWebPushMeldung(immer: true);
    await core.setPushEndpoint(adresse);
  }

  /// Hinterlegt fuer den Service Worker, was er schreibt und wann er schweigt.
  /// BitDM ist dann zu und kann es ihm nicht mehr sagen. Bei jeder Aenderung
  /// von Sprache oder Ruhezeit; [immer] auch ohne.
  Future<void> _merkeWebPushMeldung({bool immer = false}) async {
    final w = webPush;
    if (w == null || !(immer || webPushAn)) {
      _webPushGemerkt = null;
      return;
    }
    final e = einstellungen;
    final neu = (
      text: meldetexte.webPush,
      von: e.ruheAn ? e.ruheVon : -1,
      bis: e.ruheAn ? e.ruheBis : -1,
    );
    if (!immer && neu == _webPushGemerkt) return;
    _webPushGemerkt = neu;
    await w.setzeMeldung(neu.text, ruheVon: neu.von, ruheBis: neu.bis);
  }

  ({String text, int von, int bis})? _webPushGemerkt;

  /// Meldet BitDM beim Verteiler an. Der Endpunkt kommt spaeter ueber den
  /// Rueckruf, nicht von hier.
  Future<void> _startePush({String? verteiler}) async {
    final p = push;
    if (p == null) throw const PushException(PushHindernis.keinVerteiler);
    pushEndpunkt = null;
    pushFremd = pushGestoert = false;
    await p.meldeNeu(verteilerName: verteiler);
    _wartAufPushApp();
  }

  Future<void> _beendePush() async {
    _pushFrist?.cancel();
    pushEndpunkt = null;
    pushFremd = pushGestoert = false;
    // ERST beim Relay loeschen, DANN beim Verteiler abmelden. Andersherum
    // bliebe ein Endpunkt eingetragen, an den niemand mehr horcht — der Relay
    // klopfte dann ins Leere und wuesste es nicht.
    try {
      await core.setPushEndpoint(null);
    } catch (_) {
      // Nicht verbunden. Der Endpunkt bleibt eingetragen, bis die App das
      // naechste Mal online ist; angestossen wird dann ins Leere, was nichts
      // kaputtmacht.
    }
    await push?.melde_ab();
  }

  /// Der Verteiler nennt einen Endpunkt — beim Einrichten und immer dann, wenn
  /// er ihn von sich aus wechselt.
  ///
  /// DASS ER WECHSELN KANN, ist der Grund, warum das ein Rueckruf ist: ntfy
  /// vergibt nach einer Neuinstallation ein neues Thema. Wer den alten
  /// Endpunkt beim Relay stehen laesst, wird nie wieder angestossen und merkt
  /// es nicht.
  Future<void> nimmPushEndpunkt(String endpunkt) async {
    // DIE VON FRUEHER, weil sie unterwegs war oder das Abmelden nie ankam. Dann lieber
    // kein Anstoss: BitDM sieht solange selbst oefter nach.
    if (_pushVorbei.contains(endpunkt.hashCode)) {
      pushGestoert = true;
      notifyListeners();
      return;
    }
    if (!_pushPasst(endpunkt)) {
      // Ein fremder Server wuerde vom Relay ohnehin abgelehnt. Hier faellt es
      // frueher auf, und die Meldung kann sagen, WARUM.
      // Als Schluessel, nicht als Satz: die Oberflaeche uebersetzt ihn, und
      // der Endpunkt selbst gehoert in keine Bildschirmaufnahme.
      // Beim eigenen Server ist das kein Fehler: er bietet kein Push an, und
      // das stand schon beim Pruefen da.
      if (eigenerServer == null) letzterFehler = 'pushFremd';
      // Auch in den Einstellungen, und BitDM sieht solange selbst oefter nach.
      pushFremd = pushGestoert = true;
      notifyListeners();
      return;
    }
    _pushFrist?.cancel();
    pushEndpunkt = endpunkt;
    pushFremd = pushGestoert = false;
    if (letzterFehler == 'pushFremd') letzterFehler = null;
    // Gesperrt oder noch nicht offen: dann traegt ihn [_traegePushEndpunktEin]
    // ein, sobald die Verbindung steht.
    if (bereit && hatIdentitaet && !gesperrt) await core.setPushEndpoint(endpunkt);
    notifyListeners();
  }

  Future<void> _starteHintergrundempfang() async {
    // Auch hier beenden: MainActivity.onPause startet den Dienst schon VOR
    // Dart, nach dem letzten Plan. Gilt der nicht mehr, muss er wieder weg.
    if (!empfangMoeglich) return _beendeHintergrundempfang();

    // BEIM ANSTOSSEN LAEUFT NICHTS. Das ist der ganze Vorteil: kein Dienst,
    // keine dauerhafte Benachrichtigung, kein Akkuverbrauch. Der Verteiler auf
    // dem Telefon haelt die Verbindung, und die weckt BitDM, wenn etwas
    // anliegt.
    //
    // ABER DIE VERBINDUNG MUSS WEG: solange sie steht, haelt der Relay dieses
    // Geraet fuer erreichbar und stoesst NICHT an — und eine Verbindung, die
    // Android im Schlaf kappt, ohne dass es jemand merkt, sieht fuer ihn noch
    // eine Weile offen aus. Ein Blick zum Abschied schickt hinaus, was gerade
    // unterwegs ist, und trennt dann.
    if (empfangsTakt.angestossen) {
      unawaited(blick());
      return;
    }

    final dienst = empfangsDienst;
    if (dienst == null) return;

    await dienst.starte(titel: empfangTitelText, text: empfangsText);
    // Inzwischen kann die App zurueck, gesperrt oder umgestellt sein.
    if (_imVordergrund) return _beendeHintergrundempfang();
    if (!empfangMoeglich) return _beendeHintergrundempfang();
    if (dienst.laeuft && empfangsHindernis != null) {
      // ES GEHT WIEDER. Eben ging noch der alte Text hinaus ("Sieht alle 15
      // Minuten nach"): vorher war nicht zu wissen, ob Android den Dienst
      // zulaesst. Also noch einmal — bei laufendem Dienst erneuert das nur den
      // Text —, und der Plan erfaehrt es auch.
      empfangsHindernis = null;
      notifyListeners();
      return _starteHintergrundempfang();
    } else if (!dienst.laeuft) {
      // Android laesst den Dienst gerade nicht zu.
      empfangBeendet('nichtErlaubt');
    }

    // Der Zeitgeber laeuft NEBEN dem Wecker von Android ([empfangswecker]) und
    // tut nur etwas, wenn der ausbleibt — manche Hersteller halten Wecker
    // fremder Apps zurueck.
    _empfangsTimer?.cancel();
    _empfangsTimer = Timer.periodic(_blickAbstand, (_) async {
      if (!empfangMoeglich) {
        await _beendeHintergrundempfang();
        return;
      }
      final zuletzt = _letzterBlick;
      if (zuletzt != null &&
          DateTime.now().difference(zuletzt) < _blickAbstand ~/ 2) {
        return;
      }
      await blick();
    });

    if (_leitungBleibt) {
      // Die bestehende Verbindung bleibt einfach offen, und reisst sie ab,
      // wird nachverbunden ([_leitungGewollt]) — dieselbe Logik wie im
      // Vordergrund, statt einer zweiten daneben.
      if (verbindung != ConnectionState.online) {
        unawaited(core.connect());
      }
      return;
    }

    // Im Takt: verbinden, abholen, wieder trennen. Eine offene Verbindung
    // kostet dauerhaft Funk; ein kurzer Griff alle 15 Minuten deutlich
    // weniger. Laeuft gerade ein Blick, trennt der selbst.
    if (_blickLauf == null) await _trenneImTakt();
  }

  /// Trennt, weil BitDM verdeckt ist und nur im Takt nachsieht.
  ///
  /// NICHT UNTER EINEM ANHANG WEG: fuer jedes Stueck einer grossen Datei holt
  /// der Versand eine Erlaubnis ueber genau diese Leitung. Bis 22.12.2026 brach
  /// ein Video deshalb ab, sobald man BitDM weglegte. Ist der letzte draussen,
  /// trennt [_naechsterVersand].
  Future<void> _trenneImTakt() async {
    if (_imVordergrund || verbindungImHintergrund || !versandFrei) return;
    await core.disconnect();
  }

  Future<void> _beendeHintergrundempfang() async {
    _empfangsTimer?.cancel();
    _empfangsTimer = null;
    // OHNE NACHZUSEHEN, OB ER LAEUFT: nach einem Neustart des Handys oder
    // einem Update startet Android ihn selbst (Empfangswecker.kt), und Dart
    // weiss davon nichts. Wer die App in dem Moment oeffnete, behielt die
    // dauerhafte Meldung — auch, wenn er den Empfang ausschaltete.
    await empfangsDienst?.stoppe();
  }

  // ═══════════════════════════════════════════════════════ Von selbst zusperren

  /// Wann die App zuletzt weggelegt wurde. Null heisst: sie war nicht weg.
  DateTime? _weggelegtUm;

  /// Wie lange die App zu bleiben darf, ohne wieder zu verriegeln.
  ///
  /// STANDARD IST SOFORT. Wer eine Sperre einrichtet, will gefragt werden —
  /// und nicht manchmal. Laenger geht auch, aber das muss man wollen und
  /// einstellen; siehe [setzeSperrfrist].
  ///
  /// AM RECHNER UND IM BROWSER STEHT SIE ANFANGS AUF FUENF MINUTEN
  /// ([sperrfristVorgabeAmRechner]). Ein Telefon legt man weg; ein Fenster
  /// verkleinert man alle paar Minuten, und genau dabei soll BitDM weiter
  /// empfangen. Mit "sofort" als Vorgabe endete der Empfang beim ersten
  /// Verkleinern, ohne dass es jemand sagte (Befund vom 22.12.2026).
  ///
  /// WARUM NICHT GESPERRT WEITEREMPFANGEN: der Relay verlangt fuer jede
  /// Verbindung eine Unterschrift mit dem Identitaetsschluessel, und der ist
  /// nach dem Sperren absichtlich nicht mehr im Speicher. Ein Empfang trotz
  /// Sperre hiesse, den Schluessel offen liegen zu lassen — dann waere die
  /// Sperre nur noch ein Vorhang.
  ///
  /// Die Zahl steht in der Fachdatei, nicht in den Einstellungen: die liegen
  /// in der verschluesselten Datenbank, und die ist beim Sperren zu — die
  /// Frist waere dann genau in dem Moment nicht lesbar, in dem sie gebraucht
  /// wird.
  Duration sperrfrist = Duration.zero;

  /// Womit die Frist am Rechner und im Browser anfaengt. Gesetzt wird sie nur
  /// beim ERSTEN Faktor; wer schon eine Sperre hat, behaelt, was er hat.
  static const int sperrfristVorgabeAmRechner = 300;

  /// Die Auswahl, die die Oberflaeche anbietet. -1 heisst: gar nicht sperren.
  static const List<int> sperrfristAuswahl = [0, 60, 300, -1];

  /// Ob gerade ein Faktor bedient wird.
  ///
  /// WICHTIG BEI "SOFORT": das Freigeben eines USB-Sticks zeigt Android als
  /// eigenen Dialog, und die App geht dabei in den Hintergrund. Wuerde sie
  /// dann zusperren, liesse sich ein Stick nie einrichten — man kaeme immer
  /// nur bis zur Freigabe.
  bool _amFaktor = false;

  Future<void> setzeSperrfrist(int sekunden) async {
    final t = tresor;
    if (t == null) throw const LockUnavailableException('nicht verfuegbar');
    await t.setzeSperrfrist(sekunden < 0 ? -1 : sekunden);
    sperrfrist = sekunden < 0 ? Duration.zero : Duration(seconds: sekunden);
    _nieSperren = sekunden < 0;
    notifyListeners();
  }

  bool _nieSperren = false;

  /// Die Frist als Zahl, wie die Oberflaeche sie anzeigt. -1 heisst nie.
  int get sperrfristAlsZahl => _nieSperren ? -1 : sperrfrist.inSeconds;

  bool _sollWiederSperren() {
    if (faktoren.isEmpty) return false; // ohne Faktor gibt es nichts zu sperren
    if (gesperrt || _nieSperren || _amFaktor) return false;
    final weg = _weggelegtUm;
    if (weg == null) return false;
    final fort = DateTime.now().difference(weg);
    // DIE EIGENE DATEIWAHL ZAEHLT NICHT ALS WEGLEGEN — aber nur kurz. Siehe
    // [imSystemDialog]. Wer laenger als [systemDialogHoechstens] im Waehler
    // bleibt (oder ihn offen liegen laesst), kommt trotzdem an die Sperre.
    final zurueck = _systemDialogZurueck;
    final imDialog = _systemDialoge > 0 ||
        (zurueck != null && DateTime.now().difference(zurueck) < _systemDialogNachlauf);
    if (imDialog && fort < systemDialogHoechstens) return false;
    return fort >= sperrfrist;
  }

  // ─────────────────────────────────────────────── Sperren im Hintergrund
  //
  // BIS 18.10.2026 GING DIE APP ERST BEIM ZURUECKKOMMEN ZU. [_sollWiederSperren]
  // lief nur in `vordergrund(true)`: bei "sofort" blieben Entropie, Datenbank
  // und Schluessel offen, solange die App im Hintergrund lag — Stunden, wenn
  // sie so lange dort lag. Zu sehen war davon nichts (beim Zurueckkommen
  // sperrte sie ja), aber wer den Prozess lesen kann, las in dieser Zeit alles.
  // Das widersprach dem, was die App verspricht: "Wie lange die App im
  // Hintergrund offen bleiben darf" (lockDelaySub) und "sperrt BitDM, sobald
  // du es weglegst" (bgConflict).
  //
  // Jetzt sperrt sie im Hintergrund selbst: bei "sofort" beim Weglegen, sonst
  // per Wecker, sobald die Frist um ist. Beim Zurueckkommen wird der Wecker
  // abgestellt, und es gilt wie bisher [_sollWiederSperren].
  //
  // DER HINTERGRUNDEMPFANG VERLAENGERT DIE FRIST NICHT. Entschieden am
  // 18.10.2026: bei einer Minute oder fuenf Minuten empfaengt die App nur in
  // dieser Zeit; danach ist sie zu und holt erst nach dem Entsperren nach.
  // Wer dauerhaft im Hintergrund empfangen will, stellt "nie" ein — und
  // entscheidet damit selbst, dass die Schluessel dafuer offen bleiben. Die
  // Frist still zu verlaengern, weil gerade ein Takt laeuft, hiesse: die
  // Einstellung sagt fuenf Minuten, und offen ist es die ganze Nacht.
  //
  // DIE AUSNAHMEN BLEIBEN, aber mit Obergrenze: waehrend ein Faktor bedient
  // wird ([_amFaktor], etwa die USB-Freigabe) oder die eigene Dateiwahl offen
  // ist ([imSystemDialog]), sperrt der Wecker hoechstens
  // [systemDialogHoechstens] nach dem Weglegen — auch beim Faktor, der beim
  // Zurueckkommen keine Obergrenze hat (dort bedient man ja die App).

  /// Der Wecker fuer das Sperren im Hintergrund. Null im Vordergrund.
  Timer? _hintergrundSperre;

  /// Wie lange nach dem Ende einer Dateiwahl sie noch als offen gilt — siehe
  /// [_systemDialogZurueck].
  static const Duration _systemDialogNachlauf = Duration(seconds: 3);

  /// Sperrt jetzt, oder stellt den Wecker auf den Zeitpunkt, zu dem die Frist
  /// um ist. Tut nichts im Vordergrund, ohne Faktor, gesperrt oder bei "nie".
  ///
  /// Der Wecker ruft diese Methode selbst wieder auf, statt blind zu sperren:
  /// endet die Ausnahme vorher, gilt ab dann die gewoehnliche Frist; dauert
  /// sie an, die Obergrenze.
  void _planeHintergrundSperre() {
    _hintergrundSperre?.cancel();
    _hintergrundSperre = null;
    if (_imVordergrund || _entsorgt) return;
    final weg = _weggelegtUm;
    if (weg == null || faktoren.isEmpty || gesperrt || _nieSperren) return;
    final jetzt = DateTime.now();
    var faellig = weg.add(sperrfrist);
    final aufschub = _aufschubBis(weg, jetzt);
    if (aufschub != null && aufschub.isAfter(faellig)) faellig = aufschub;
    final rest = faellig.difference(jetzt);
    if (rest <= Duration.zero) {
      // Der Anfang von [sperreWieder] laeuft ohne Warten: der Tresor ist zu,
      // bevor diese Methode zurueckkehrt.
      unawaited(sperreWieder());
      return;
    }
    _hintergrundSperre = Timer(rest, _planeHintergrundSperre);
  }

  /// Bis wann die eigene Bedienung das Sperren im Hintergrund aufschiebt,
  /// oder null. Nie ueber [systemDialogHoechstens] nach dem Weglegen hinaus.
  DateTime? _aufschubBis(DateTime weg, DateTime jetzt) {
    final grenze = weg.add(systemDialogHoechstens);
    if (_amFaktor || _systemDialoge > 0) return grenze;
    final zurueck = _systemDialogZurueck;
    if (zurueck == null) return null;
    final nachlauf = zurueck.add(_systemDialogNachlauf);
    if (!nachlauf.isAfter(jetzt)) return null;
    return nachlauf.isBefore(grenze) ? nachlauf : grenze;
  }

  /// Ein Faktor ist fertig bedient. Liegt die App dabei im Hintergrund, gilt
  /// ab jetzt wieder die gewoehnliche Frist — dieselbe Rechnung, die beim
  /// Zurueckkommen [_sollWiederSperren] anstellt (dort zaehlt [_amFaktor]
  /// auch nur, solange er laeuft).
  void _faktorFertig() => _planeHintergrundSperre();

  /// Wie viele vom Nutzer selbst geoeffnete Systemdialoge gerade offen sind.
  int _systemDialoge = 0;

  /// Wann der letzte davon zurueckkam. Android liefert das Ergebnis der
  /// Dateiwahl (onActivityResult) VOR dem Wiederauftauchen der App
  /// (onResume) — der Dialog ist fuer Dart also schon "zu", wenn die Frage
  /// nach der Sperre kommt. Drei Sekunden Nachlauf decken das ab.
  DateTime? _systemDialogZurueck;

  /// Wie lange ein Systemdialog die Sperre hoechstens aufschiebt.
  /// Veraenderlich nur fuer Tests (die Uhr laesst sich dort nicht vorstellen).
  Duration systemDialogHoechstens = const Duration(minutes: 2);

  /// Fuehrt [aktion] aus, waehrend der die App nicht als weggelegt gilt —
  /// fuer die Dateiwahl und "Speichern unter".
  ///
  /// SEIT 26.09.2026. Die Dateiwahl gehoert Android und legt sich VOR die
  /// App; bei Sperrfrist "sofort" sperrte sie deshalb, waehrend man eine
  /// Datei aussuchte. Das Ergebnis kam trotzdem an — und der Versand lief in
  /// die geschlossene Datenbank: nach dem Entsperren stand nur ein Fehler da
  /// (gemeldet von Henrik). Genauso behandelt wie [_amFaktor] beim Stick,
  /// aber mit Obergrenze: dort bedient man die App, hier nicht.
  Future<T> imSystemDialog<T>(Future<T> Function() aktion) async {
    _systemDialoge++;
    try {
      return await aktion();
    } finally {
      _systemDialoge--;
      _systemDialogZurueck = DateTime.now();
      // Kam das Ergebnis, waehrend die App noch verdeckt ist (so liefert es
      // Android), gilt ab jetzt nur noch der Nachlauf.
      _planeHintergrundSperre();
    }
  }

  /// Wartet, bis die App entsperrt ist. true, sobald offen; false, wenn die
  /// Identitaet weg ist oder [hoechstens] verstrich.
  ///
  /// Fuer das, was ein Systemdialog zurueckbringt, waehrend doch gesperrt
  /// wurde (ueber [systemDialogHoechstens] hinaus): die gewaehlte Datei geht
  /// nach dem Entsperren hinaus, statt an der geschlossenen Datenbank zu
  /// scheitern.
  Future<bool> wartBisOffen({Duration hoechstens = const Duration(minutes: 10)}) async {
    if (!gesperrt) return hatIdentitaet;
    final fertig = Completer<bool>();
    void horch() {
      if (fertig.isCompleted) return;
      if (!hatIdentitaet) {
        fertig.complete(false);
      } else if (!gesperrt) {
        fertig.complete(true);
      }
    }
    addListener(horch);
    try {
      return await fertig.future.timeout(hoechstens, onTimeout: () => false);
    } finally {
      removeListener(horch);
    }
  }

  /// Verriegelt wieder: Datenbank zu, Schluessel aus dem Speicher.
  ///
  /// Nicht bloss ein Bildschirm davor. Ein Vorhang liesse die Datenbank offen
  /// und die Schluessel im Arbeitsspeicher — wer den Prozess lesen kann, kaeme
  /// daran vorbei.
  Future<void> sperreWieder() async {
    if (faktoren.isEmpty) return;
    // ZUERST, was ueber BitDM liegt: auf dem iPhone blieb eine geoeffnete Datei sonst vor dem
    // Sperrbildschirm stehen, lesbar und zum Weitergeben (25.12.2026).
    unawaited(dateien.schliesse());
    _weggelegtUm = null;
    _hintergrundSperre?.cancel();
    _hintergrundSperre = null;
    _wiederverbindung?.cancel();
    _wiederverbindung = null;
    for (final a in _abos) {
      unawaited(a.cancel());
    }
    _abos.clear();

    tresor?.sperre();
    dateien.vergissKlartext();
    // Die Wallet-Schluessel liegen nicht im Tresor, aber auch sie gehoeren
    // nicht in den Speicher einer gesperrten App (vgl. SEC-M5).
    _vergissWallet();
    // GESPERRT AB HIER, nicht erst nach dem Schliessen der Datenbank. Seit
    // die App auch im Hintergrund sperrt, kann sie zurueckkommen, waehrend
    // `core.lock()` noch laeuft — und `vordergrund(true)` raeumte dann
    // abgelaufene Nachrichten auf und verband neu, gegen einen Kern, der
    // gerade zugeht. Alles dort fragt `gesperrt`.
    gesperrt = true;
    _update?.geaendert();
    // Im Hintergrund gesperrt: ein Dienst mit "Empfangsbereit" waere jetzt
    // eine Behauptung ohne etwas dahinter (siehe [empfangMoeglich]). Im
    // Vordergrund laeuft keiner — `vordergrund(true)` hat ihn schon beendet.
    if (!_imVordergrund) unawaited(_beendeHintergrundempfang());
    // VOR DEM KERN, damit der Klartext weg und der Sperrbildschirm da ist,
    // gleich wie lange der braucht. UND DANACH NOCH EINMAL: ein laufendes
    // Nachladen kann dazwischen noch etwas eingetragen haben.
    _vergissKlartext();
    notifyListeners();
    await core.lock();
    // Inzwischen wieder entsperrt: dann gehoert das hier zur neuen Sitzung.
    if (!gesperrt) return;
    _vergissKlartext();
    notifyListeners();
  }

  /// Alles, was die Oberflaeche beim Sperren vergisst.
  void _vergissKlartext() {
    // Auch das, was die Oberflaeche schon geholt hat, muss weg. Die Verlaeufe
    // stehen hier IM KLARTEXT — sie kamen ja entschluesselt aus der Datenbank.
    // Die Datenbank zu schliessen und den Text daneben liegen zu lassen waere
    // halbe Arbeit.
    verlaeufe.clear();
    reaktionen.clear();
    stimmen.clear();
    suchTreffer = const [];
    kontakte = const [];
    gruppen = const [];
    meineAdresse = '';
    frischePhrase = null;
    // UND ALLES ANDERE, WAS AUS DER DATENBANK KAM: markierte Nachrichten
    // (Klartext), Anhaenge samt Pfaden und Namen, der Suchtext, die
    // Verteilerlisten, wer gerade tippt. Die Fernloeschung selbst laeuft
    // weiter — ihr Wecker haengt nicht an der Anzeige (siehe
    // [_planeFernloeschung]); nur ihr Stand wird hier vergessen.
    _vergissAngezeigtes();
    fernloeschung = const Fernloeschung();
    fernloeschungBekannt = false;
  }

  /// Vergisst alles, was die Oberflaeche aus der Datenbank geholt hat — beim
  /// Sperren und beim Loeschen.
  void _vergissAngezeigtes() {
    vergissVerlaufStand();
    sterne = const [];
    // Je Chat die neueste Nachricht im Klartext.
    vorschauen = {};
    anhaenge.clear();
    // Wer wann dazukam und ging — aus der Datenbank wie die Verlaeufe.
    gruppenHinweise.clear();
    gruppenExtra.leere();
    // Entschluesselte Vorschaubilder — Klartext wie die Verlaeufe. Die
    // Klartextdateien raeumt der Kern beim Sperren selbst weg.
    _vergissVorschau();
    _extern.clear();
    fortschritt.clear();
    _fehlerChat = null;
    nichtGesendet = const [];
    // Aufnahmen, die noch nicht hinaus sind, liegen unverschluesselt da.
    // Gesperrt heisst: es liegt kein Klartext mehr da (siehe
    // [offeneVersande]). Und vorgelesen wird dann auch nichts mehr.
    _verwirfAlleVersande();
    _sprachDauer.clear();
    unawaited(spieler.halt());
    suchText = '';
    suchTreffer = const [];
    verteiler = const [];
    entwuerfe.clear();
    geplante.clear();
    blockierte = const [];
    ausgetretene = const {};
    _tipptBis.clear();
    ungelesen = {};
    frischeNachrichten.clear();
    _fruehStatus.clear();
    _verfallTakt?.cancel();
    _verfallTakt = null;
    _nachweis = null;
  }

  /// Ob gerade jemand eine Verbindung will: im Vordergrund immer, verdeckt nur
  /// dort, wo sie stehen bleibt ([verbindungImHintergrund]). Nie waehrend der
  /// Nachfrist einer Fernloeschung und nie gesperrt.
  bool get _leitungGewollt =>
      (_imVordergrund || verbindungImHintergrund || _leitungBleibt) &&
      !gesperrt &&
      !_loescht &&
      !_fernNachfrist;

  Future<void> _versucheVerbindung() async {
    _wiederverbindung?.cancel();
    _wiederverbindung = null;
    _naechsterVersuch = null;
    if (!hatIdentitaet || !_leitungGewollt) return;
    await core.connect();
  }

  /// NUR IM BROWSER: er meldet, dass das Netz weg ([da] false) oder wieder da
  /// ist (Ereignisse offline/online, main.dart).
  ///
  /// Die Leitung selbst merkt es erst, wenn der naechste Rahmen nicht
  /// durchkommt — bis dahin stand oben minutenlang "Verbunden" (Nachttest vom
  /// 22.12.2026, 110 Sekunden). Auf dem Weg zurueck wartete der Zeitgeber bis
  /// zu 45 Sekunden.
  void netzGemeldet(bool da) {
    if (!hatIdentitaet || gesperrt) return;
    if (!da) {
      // Trennen, nicht nur anzeigen. Das plant auch den naechsten Versuch:
      // meldet der Browser es faelschlich, geht es damit von selbst weiter.
      unawaited(core.disconnect());
      return;
    }
    _fehlversuche = 0;
    if (verbindung != ConnectionState.online && !einstellungen.nurNahbereich) {
      unawaited(_versucheVerbindung());
    }
  }

  /// Wie oft BitDM nach "gesperrt" und "zu viele Geraete" noch nachsieht.
  static const Duration absageAbstand = Duration(minutes: 15);

  void _planeWiederverbindung() {
    if (!_leitungGewollt || _wiederverbindung != null) return;
    // Kein Wiederverbinden gegen den Willen des Nutzers. Ohne diese Zeile
    // versuchte der Zeitgeber im Hintergrund weiter, sich zu verbinden — der
    // Kern lehnte jedes Mal ab, aber es waere ein Wecker, der alle paar
    // Sekunden gegen eine verschlossene Tuer laeuft.
    if (einstellungen.nurNahbereich) return;

    // UND NICHT GEGEN EIN ENDGUELTIGES NEIN. Der Relay antwortet einem Geraet
    // ueber der Obergrenze mit 507 und nicht mit 429, gerade weil das keine
    // Bremse ist, die nachgibt (Spezifikation §6). Weiterzuklopfen aendert
    // daran nichts — es kostet nur Akku und laesst den Nutzer glauben, sein
    // Netz sei schuld. Der naechste ausdrueckliche Versuch (Vordergrund,
    // Einstellungen) fragt ohnehin neu.
    //
    // ABER HIN UND WIEDER NACHSEHEN: vielleicht sprach da ein Ersatz-Relay mit
    // einem aelteren Stand, oder der Betreiber hat die Sperre laengst
    // aufgehoben. Am Rechner laeuft BitDM tagelang, ohne dass jemand von Hand
    // fragt. Nicht, wo die Geraeteliste nein sagt: darauf wartet
    // geraeteverwaltung.dart selbst.
    if (abgewiesen) {
      if (_echt?.relayAbsage == null) return;
      _wiederverbindung = Timer(
          absageAbstand + Duration(seconds: _zufall.nextInt(300)), () {
        _wiederverbindung = null;
        unawaited(_versucheVerbindung());
      });
      return;
    }

    // Verdoppeln mit Zufallsanteil. Der Zufall ist nicht Zierrat: ohne ihn
    // kaemen nach einem Ausfall des Relays alle Clients gleichzeitig zurueck
    // und legten ihn erneut lahm.
    final grenze = _imVordergrund || verbindungImHintergrund
        ? maxAbstand
        : maxAbstandHintergrund;
    final stufe = _fehlversuche.clamp(0, 9);
    final basis = Duration(seconds: 1 << stufe);
    final gedeckelt = basis > grenze ? grenze : basis;
    final streuung = Duration(
        milliseconds: _zufall.nextInt(gedeckelt.inMilliseconds ~/ 2 + 1));
    _fehlversuche++;

    // NICHT FRUEHER, ALS DER RELAY BITTET (Retry-After). Wer nach "zu viele
    // Anfragen" jede Sekunde wiederkommt, haelt die Bremse selbst zu.
    final bitte = _echt?.relayWarten;
    final abstand =
        (bitte != null && bitte > gedeckelt ? bitte : gedeckelt) + streuung;
    if (bitte != null) _naechsterVersuch = DateTime.now().add(abstand);

    _wiederverbindung = Timer(abstand, () {
      _wiederverbindung = null;
      unawaited(_versucheVerbindung());
    });
  }

  void _hoereZu() {
    if (_abos.isNotEmpty) return;
    // Nach dem Entsperren verbindet sie sich erst: was davor war, zaehlt nicht.
    ohneNetzSeit = null;
    _echt?.leitungBeobachten = _imVordergrund || verbindungImHintergrund;
    _abos
      ..add(core.connectionStateChanges.listen((s) {
        verbindung = s;
        _getrenntSeit =
            s == ConnectionState.online ? null : _getrenntSeit ?? DateTime.now();
        // "Nur in der Naehe" ist kein Funkloch: danach faengt die Uhr neu an.
        ohneNetzSeit = s == ConnectionState.online || einstellungen.nurNahbereich
            ? null
            : ohneNetzSeit ?? DateTime.now();
        if (s == ConnectionState.online) {
          _fehlversuche = 0;
          _wiederverbindung?.cancel();
          _wiederverbindung = null;
          _traegePushEndpunktEin();
          unawaited(holeVonSelbst());
        } else if (s == ConnectionState.disconnected ||
            s == ConnectionState.error) {
          // LEITUNGEN, DIE GLEICH WIEDER STILL STERBEN, zaehlen als
          // Fehlversuche. Sonst faenge die Pause nach jeder Anmeldung wieder
          // bei einer Sekunde an (core/leitung.dart).
          _fehlversuche = max(_fehlversuche, _echt?.stillGestorben ?? 0);
          _planeWiederverbindung();
        }
        notifyListeners();
      }))
      ..add(core.incomingMessages.listen((m) {
        haengeAn(m);
        _merkeVorschau(m);
        _sucheAuffrischen();
        unawaited(holeFehlendenBezug(m));
        if (m.kind == MessageKind.anhang && m.chatId == offeneUnterhaltung) {
          unawaited(holeVonSelbst());
        }
        // Fuer den Entschluesselungs-Effekt: diese Nachricht hat noch niemand
        // gesehen. Gedeckelt, damit ein langer Offline-Nachschub die Menge
        // nicht endlos wachsen laesst.
        if (!m.isMine) {
          if (frischeNachrichten.length > 200) frischeNachrichten.clear();
          frischeNachrichten.add(m.id);
          // WER GERADE HINSIEHT, HAT SIE GELESEN. Bis 25.09.2026 galt nur das
          // Oeffnen als Lesen: eine Nachricht, die in die offene Unterhaltung
          // kam, blieb "ungelesen" und bekam keine Lesebestaetigung.
          // AM PC GEHOERT DER FOKUS DAZU: ein Fenster hinter dem Browser
          // sieht niemand an, und dieselbe Nachricht meldet sich unten auch.
          // Gelesen ist sie, sobald das Fenster zurueck ist ([fensterFokus]).
          if (m.chatId == offeneUnterhaltung && _siehtHin) {
            neuImOffenenChat = (id: m.id, um: DateTime.now());
            merkeNachzuegler(m);
            unawaited(core.markRead(m.chatId));
          } else {
            merkeErsteNeue(m);
            ungelesen[m.chatId] = (ungelesen[m.chatId] ?? 0) + 1;
          }
        }
        // Nur melden, wenn niemand hinsieht. Eine Benachrichtigung fuer eine
        // Nachricht, die gerade auf dem Bildschirm erscheint, waere Laerm.
        //
        // UND NIE FUER EINE EIGENE. Seit dem Spiegel (§5) traegt dieser Strom
        // auch das, was man selbst auf dem ANDEREN Geraet geschrieben hat —
        // `_nimmSpiegel` legt es mit `isMine: true` ab und wirft es hier ein.
        // Ohne diese Bedingung meldete das Tablet "eine neue Nachricht" fuer
        // jeden Satz, den man gerade auf dem Handy getippt hat.
        // UND NICHT FUER STUMMGESCHALTETE. Die Nachricht kommt trotzdem an
        // und steht im Verlauf; nur das Telefon meldet sich nicht.
        // UND NICHT IN DER RUHEZEIT — ausser fuer angeheftete Unterhaltungen:
        // die hat der Nutzer selbst als die wichtigen ausgewaehlt.
        final ruhe = einstellungen.inRuhezeit(DateTime.now()) && !_istAngeheftet(m.chatId);
        // EINE ERWAEHNUNG KOMMT DURCH — durch Stumm und Ruhezeit. Wer in
        // einer lauten Gruppe gezielt angesprochen wird, soll es merken.
        final erwaehnt = erwaehntMich(m);
        // "Niemand sieht hin" heisst am PC auch: das Fenster hat den Fokus
        // nicht ([_siehtHin]).
        if (!_siehtHin && !m.isMine && (erwaehnt || (!_istStumm(m.chatId) && !ruhe))) {
          _ungelesen++;
          if (_ungelesen == 1) _gemeldeteChats.clear();
          _gemeldeteChats.add(m.chatId);
          unawaited(Benachrichtigungen.instanz.zeigeNeueNachricht(
              anzahl: _ungelesen,
              text: _ungelesen == 1 ? einNeuText : mehrereNeuText(_ungelesen),
              marke: meldeZiele
                  .merke(_gemeldeteChats.length == 1 ? m.chatId : null)));
        }
        unawaited(_ladeKontakteNeu());
        // Sie kann eine kuerzere Frist haben als alles, was schon da war.
        _planeVerfall();
      }))
      ..add(core.contactEvents.listen((_) => unawaited(_ladeKontakteNeu())))
      // Bearbeitet, widerrufen, Reaktion gesetzt: die ganze Unterhaltung neu
      // lesen statt einzelne Felder nachzuziehen. Eine Unterhaltung sind ein
      // paar Dutzend Zeilen; drei Sonderwege fuer drei Arten Aenderung waeren
      // drei Stellen, an denen die Anzeige vom Speicher abweichen kann.
      ..add(core.verlaufGeaendert.listen((chat) => unawaited(_ladeNeu(chat))))
      // Und die Zeile der Chatliste: auch in einer nie geoeffneten
      // Unterhaltung kann die neueste Nachricht bearbeitet oder geloescht
      // worden sein.
      ..add(core.verlaufGeaendert.listen((_) => unawaited(_ladeVorschauen())))
      // Und was denselben Text anderswo zeigt: "Markiert" und die Suche. Beide
      // laden sonst nur beim Oeffnen (Funktionstest vom 25.12.2026, B-020).
      ..add(core.verlaufGeaendert.listen((_) {
        if (sterne.isNotEmpty) unawaited(ladeSterne());
        _sucheAuffrischen();
      }))
      ..add(core.tippen.listen(_nimmTippen))
      ..add(core.gruppenGeaendert.listen((_) => unawaited(_ladeGruppenNeu())))
      // Jede Aenderung einer Gruppe kann eine graue Zeile bringen: wer
      // dazukam, wer ging. Wer gerade hinsieht, soll sie sofort sehen.
      ..add(core.gruppenGeaendert.listen((id) => unawaited(_ladeGruppenHinweise(id))))
      ..add(core.fernloeschungAusgeloest.listen((f) {
        fernloeschung = f;
        _planeFernloeschung();
      }))
      ..add(core.neuesteFassungGemeldet.listen(_nimmNeuesteFassung))
      // Geplantes ist hinaus oder neu dazugekommen: Android stellt den Wecker
      // um ([_meldePlan], in notifyListeners).
      ..add((_echt?.geplantGeaendert ?? const Stream<void>.empty())
          .listen((_) => notifyListeners()))
      // Die Geraeteliste: Stand, Liste, laufender Beitritt. Eine Abmeldung
      // raeumt die Oberflaeche ab wie "alles loeschen", nur ohne die
      // Datenbank anzufassen.
      ..add((_echt?.geraeteGeaendert ?? const Stream<ListenStand>.empty())
          .listen((s) {
        if (s == ListenStand.abgemeldet && hatIdentitaet) {
          unawaited(_nachAbmeldung());
        } else {
          notifyListeners();
        }
      }))
      ..add(speicherlage.klemmen.listen(_nimmSpeicherlage))
      // Der Relay kennt eine angefragte ID nicht, oder jetzt doch.
      ..add((_echt?.leitungGeaendert ?? const Stream<void>.empty())
          .listen((_) => notifyListeners()))
      // Ein anderes eigenes Geraet: Kontakte, Sperren, Lesestand, Namen.
      ..add((_echt?.eigeneGeaendert ?? const Stream<void>.empty())
          .listen((_) => unawaited(_nachEigenemGeraet())))
      ..add(core.messageStatusUpdates.listen(_uebernehmeStatus))
      ..add(core.anhangAenderungen.listen((a) {
        anhaenge.putIfAbsent(a.chatId, () => {})[a.messageId] = a;
        // Ist er da, ist der Fortschritt erledigt und soll weg — sonst
        // stuende unter der fertigen Datei noch ein Balken.
        if (a.zustand != AnhangZustand.laedt) fortschritt.remove(a.messageId);
        notifyListeners();
        if (a.zustand == AnhangZustand.angekuendigt && a.chatId == offeneUnterhaltung) {
          unawaited(holeVonSelbst());
        }
      }))
      ..add(core.anhangFortschritt.listen((f) {
        fortschritt[f.messageId] = f;
        // DIE KARTE DES LAUFENDEN VERSANDS. Sie kennt die Kennung des Kerns
        // nicht — die Nachricht entsteht erst, wenn alles oben ist — und las
        // bis 22.11.2026 unter ihrer eigenen Kennung, unter der nie etwas
        // stand: der Balken blieb leer, bei fuenf Gigabyte eine Viertelstunde
        // lang (QA-Bericht vom 18.11.2026, T2-5GB). Ein Fortschritt in
        // derselben Unterhaltung fuer eine Kennung, die dort noch kein Anhang
        // ist, ist dieser Versand.
        final karte = schwebendeKennung;
        if (karte != null &&
            f.chatId == schwebenderChat &&
            !(anhaenge[f.chatId]?.containsKey(f.messageId) ?? false)) {
          fortschritt[karte] = f;
          _schwebenderKern = f.messageId;
        }
        // OHNE DROSSEL waere das mehrmals je Sekunde ein kompletter Neubau
        // des Bildschirms — bei einer 3-GB-Datei minutenlang. Gezeichnet wird
        // hoechstens alle 100 ms; die Zahl selbst ist immer die aktuelle.
        final jetzt = DateTime.now();
        if (_letzterBalken == null ||
            jetzt.difference(_letzterBalken!).inMilliseconds >= 100 ||
            f.fertigeBytes >= f.gesamtBytes) {
          _letzterBalken = jetzt;
          notifyListeners();
        }
      }));
  }

  DateTime? _letzterBalken;

  void _uebernehmeStatus(MessageStatusUpdate u) {
    // EINE GEPLANTE NACHRICHT GEHT JETZT HINAUS: erst damit zaehlt sie fuer
    // die Chatliste (MessengerCore.vorschauen).
    if (u.status == MessageStatus.sent &&
        vorschauen[u.chatId]?.nachricht?.id != u.messageId) {
      unawaited(_ladeVorschauen());
    }
    // Ab jetzt laeuft ihre Frist, auch in einem Chat, der nicht geladen ist.
    if (u.status == MessageStatus.sent) _planeVerfall();
    final liste = verlaeufe[u.chatId];
    final i = liste?.indexWhere((m) => m.id == u.messageId) ?? -1;
    if (i < 0) {
      // DER STATUS KANN VOR DER NACHRICHT DA SEIN. Bei den Notizen setzt der
      // Kern "sent" noch innerhalb von `sendMessage`, also bevor [senden] die
      // Nachricht in den Verlauf haengt — ohne diesen Merkzettel verpuffte
      // das Ereignis, und die Notiz stand bis zum Neuoeffnen auf ◷
      // (gefunden am 25.09.2026 im Emulatorlauf).
      _fruehStatus[u.messageId] = u.status;
      if (_fruehStatus.length > 64) _fruehStatus.remove(_fruehStatus.keys.first);
      return;
    }
    final vorher = liste![i];
    // Eine neue Liste: daran merkt [holeVerlauf], dass sich etwas aenderte,
    // waehrend es las. Sonst legte es den alten Haken wieder darueber.
    verlaeufe[u.chatId] = [...liste]..[i] = vorher.mitStatus(u.status);
    notifyListeners();
    // EINE GEPLANTE RUECKT DABEI ANS ENDE (ChatRepository.setzeStatus).
    if (vorher.geplantFuer != null && vorher.wartetAufVersand && u.status.istDraussen) {
      unawaited(_ladeNeu(u.chatId));
    }
  }

  /// Ungelesene fremde Nachrichten je Unterhaltung (nur die mit welchen).
  @override
  Map<String, int> ungelesen = {};

  int ungelesenIn(String chatId) => ungelesen[chatId] ?? 0;

  /// Alle ungelesenen Nachrichten zusammen, ohne die stummgeschalteten
  /// Unterhaltungen — fuer den Namen des Browser-Tabs. Wer etwas
  /// stummschaltet, will auch davon nichts sehen.
  int get ungelesenGesamt => ungelesen.entries
      .where((e) => !_istStumm(e.key))
      .fold(0, (summe, e) => summe + e.value);

  /// Welche Unterhaltung die Oberflaeche gerade zeigt, oder null. Die
  /// Oberflaeche setzt das beim Zeichnen.
  @override
  String? get offeneUnterhaltung => _offeneUnterhaltung;
  String? _offeneUnterhaltung;

  /// Die letzte fremde Nachricht, die kam, waehrend man ihren Chat ansah: die
  /// Oberflaeche sagt sie einmal an (home/vorlesen.dart).
  ({String id, DateTime um})? neuImOffenenChat;
  set offeneUnterhaltung(String? id) {
    if (id == _offeneUnterhaltung) return;
    _offeneUnterhaltung = id;
    neuImOffenenChat = null;
    // NACH dem Zeichnen: gesetzt wird das mitten darin.
    if (id != null) scheduleMicrotask(() => unawaited(holeVonSelbst()));
  }

  Future<Set<String>> zugestelltAn(String gruppe, String messageId) =>
      core.zugestelltAn(gruppe, messageId);

  // ═══════════════════════════════════════════ Fernloeschung (k von n)

  Fernloeschung fernloeschung = const Fernloeschung();
  Timer? _fernTakt;

  /// Ob [fernloeschung] seit dem Oeffnen schon aus der Datenbank gelesen ist.
  /// Bis dahin sagt "keine faellig" nichts: beim Start meldet sich der Zustand
  /// ein paar Mal, bevor sie an der Reihe ist.
  bool fernloeschungBekannt = false;

  Future<void> _ladeFernloeschung({bool entsperrt = false}) async {
    try {
      fernloeschung = await core.getFernloeschung();
      fernCodewortGesetzt = await core.hatFernCodewort();
      if (!fernloeschung.an && fernloeschung.faellig != null) {
        // ABGESCHALTET, ABER NOCH FAELLIG. Bis 2.2.0 liess das Abschalten den
        // Countdown stehen (Nachttest vom 22.12.2026). Wer mittendrin
        // aktualisiert, haette sonst doch noch alles verloren. Abschalten geht
        // nur mit frischer Anmeldung — dieser Stand ist also gewollt.
        await core.setzeFernloeschung(
            fernloeschung.copyWith(anfragen: const {}, ohneFaellig: true));
        fernloeschung = await core.getFernloeschung();
        unawaited(Benachrichtigungen.instanz.nimmWarnungWeg());
      }
      // WEITER WEG ALS DER GANZE COUNTDOWN heisst: die Uhr wurde
      // zurueckgestellt. Dann beginnt er hoechstens von vorn, und das steht
      // auch in der Datenbank: sonst finge er bei jedem Start wieder an.
      final spaetestens = DateTime.now().toUtc().add(Fernloeschung.verzug);
      if (fernloeschung.faellig?.isAfter(spaetestens) ?? false) {
        await core.setzeFernloeschung(fernloeschung.copyWith(faellig: spaetestens));
        fernloeschung = await core.getFernloeschung();
      }
    } on MessengerException {
      return;
    } finally {
      fernloeschungBekannt = true;
    }
    _planeFernloeschung(entsperrt: entsperrt);
  }

  /// Der Kern nimmt einen entfernten Kontakt auch aus der Liste der
  /// Vertrauten. HIER NUR NACHLESEN, nichts neu planen: ein laufender
  /// Countdown laeuft weiter. Bis 22.12.2026 stand hier bis zum Neustart die
  /// alte Liste, und wer sie speicherte, trug den Entfernten wieder ein.
  Future<void> _ladeVertrauteNeu() async {
    try {
      fernloeschung = await core.getFernloeschung();
    } on MessengerException {
      // Gerade gesperrt: nach dem Entsperren wird ohnehin neu gelesen.
    }
  }

  /// Ob ein Fernloesch-Codewort gesetzt ist. Das Wort selbst kennt niemand
  /// mehr — gespeichert ist nur ein gesalzener Hash (fern_codewort.dart).
  bool fernCodewortGesetzt = false;

  /// Setzt, aendert oder entfernt ([wort] null) das Fernloesch-Codewort.
  ///
  /// VERLANGT DEN BELEG EINER FRISCHEN ANMELDUNG, sobald es eine Sperre gibt
  /// (die Oberflaeche holt ihn ueber `frischBestaetigt`, also
  /// bestaetigeMit...). Sonst wirft es [NachweisNoetigException]. Wer das
  /// entsperrte Telefon kurz in der Hand hat, soll das Wort weder abschalten
  /// noch durch eines ersetzen koennen, das seine Vertrauten nicht kennen.
  ///
  /// Wirft [ArgumentError], wenn das Wort zu kurz ist — VOR dem Beleg, der
  /// dann nicht verbraucht ist.
  Future<void> setzeFernCodewort(String? wort) async {
    if (wort != null && !FernCodewort.taugt(wort)) {
      throw ArgumentError('Codewort zu kurz oder zu lang');
    }
    if (brauchtFrischeAnmeldung) {
      final t = tresor;
      final beleg = _nachweis;
      _nachweis = null;
      if (t == null) throw const NachweisNoetigException();
      t.loeseNachweisEin(beleg);
    }
    await core.setzeFernCodewort(wort);
    fernCodewortGesetzt = wort != null;
    notifyListeners();
  }

  /// Speichert die Einstellung.
  ///
  /// ABSCHALTEN, ANDERE VERTRAUTE ODER EINE ANDERE SCHWELLE BRECHEN EINEN
  /// LAUFENDEN COUNTDOWN AB, wie "Abbrechen". Bis 2.2.0 lief er weiter: wer
  /// die Fernloeschung ausschaltete, dem wurde nach zehn Minuten trotzdem
  /// alles geloescht (Nachttest vom 22.12.2026). Die Entscheidung faellt HIER
  /// und nicht im Dialog, damit sie kein Aufrufer vergessen kann.
  ///
  /// Die Oberflaeche verlangt dafuer dieselbe frische Anmeldung wie fuers
  /// Abbrechen (notfall.dart).
  Future<void> setzeFernloeschung(Fernloeschung f) async {
    final vorher = fernloeschung;
    final umgestellt = !f.an ||
        f.schwelle != vorher.schwelle ||
        !setEquals(f.vertraute.toSet(), vorher.vertraute.toSet());
    final neu = umgestellt
        ? f.copyWith(anfragen: const {}, ohneFaellig: true)
        : f;
    // Der Wecker zuerst: laeuft er waehrend des Speicherns ab, waere alles weg.
    if (neu.faellig == null) {
      _fernTakt?.cancel();
      _fernLetzteFrist = false;
    }
    await core.setzeFernloeschung(neu);
    fernloeschung = await core.getFernloeschung();
    if (fernloeschung.faellig == null) _beendeCountdown();
    notifyListeners();
  }

  void _beendeCountdown() {
    if (fernFrist != null) {
      unawaited(Benachrichtigungen.instanz.nimmWarnungWeg());
    }
    fernFrist = null;
    _fernLetzteFrist = false;
    _fernNachfrist = false;
    if (_verbindeNachAbbruch) {
      _verbindeNachAbbruch = false;
      unawaited(core.connect());
    }
  }

  /// Bricht einen laufenden Countdown ab und vergisst die Anfragen.
  ///
  /// Die Oberflaeche verlangt vorher eine frische Anmeldung (main.dart,
  /// `frischBestaetigt`) — sonst koennte jeder mit dem entsperrten Telefon
  /// die Loeschung aufhalten, die gerade wegen ihm laeuft.
  Future<void> brichFernloeschungAb() => setzeFernloeschung(
      fernloeschung.copyWith(anfragen: const {}, ohneFaellig: true));

  /// false: wartet noch auf eine Verbindung.
  Future<bool> sendeLoeschanfrage(String contactId) => core.sendeLoeschanfrage(contactId);

  /// Stellt den Wecker auf die Faelligkeit, nach dem Start und nach jedem
  /// Entsperren.
  ///
  /// NIE KUERZER ALS [fernNachfrist]. War sie schon vorbei oder ist sie gleich
  /// da, bekommt der Nutzer nach dem Oeffnen die volle letzte Frist mit dem
  /// Balken — und die App geht solange nicht ins Netz (siehe
  /// [_nachIdentitaet]). Bis 25.12.2026 galt das nur nach dem Ablauf: wer zehn
  /// Sekunden davor oeffnete, sah den Balken nicht einmal.
  ///
  /// AUFSCHIEBEN LAESST SICH DAMIT NICHTS, OHNE ZU ENTSPERREN: am
  /// Sperrbildschirm liest hier niemand, und wer entsperren kann, kann auch
  /// abbrechen. Fuers blosse Zurueckkommen, auch in einem neuen Fenster
  /// (oberflaeche/buehne.dart), siehe [_fernBeimZurueckkommen].
  void _planeFernloeschung({bool entsperrt = false}) {
    final f = fernloeschung.faellig;
    if (f != null && !entsperrt && (_fernTakt?.isActive ?? false)) {
      _fernBeimZurueckkommen();
      return;
    }
    _fernTakt?.cancel();
    _fernLetzteFrist = false;
    if (f == null) {
      fernFrist = null;
      _fernNachfrist = false;
      return;
    }
    final jetzt = DateTime.now().toUtc();
    final rest = f.difference(jetzt);
    _fernNachfrist = rest < fernNachfrist;
    _fernVerlaengert = _fernNachfrist;
    fernFrist = _fernNachfrist ? jetzt.add(fernNachfrist) : f;
    unawaited(Benachrichtigungen.instanz.zeigeWarnung(text: fernWarnText));
    // IN ZWEI STUFEN, damit [_fernBeimZurueckkommen] ohne Blick auf die Uhr
    // weiss, ob die letzte Frist schon laeuft. Die laesst sich verstellen.
    if (_fernNachfrist) {
      _beginneLetzteFrist();
    } else {
      _fernTakt = Timer(rest - fernNachfrist, _beginneLetzteFrist);
    }
    notifyListeners();
  }

  void _beginneLetzteFrist() {
    _fernTakt?.cancel();
    _fernLetzteFrist = true;
    final lief = stoppuhr()..start();
    _fernTakt = Timer(fernNachfrist, () {
      // VIEL ZU SPAET heisst: das iPhone hatte BitDM angehalten. Der Wecker
      // klingelt dann beim Aufwachen, manchmal noch vor der Meldung, dass BitDM
      // wieder vorn ist, und bis 25.12.2026 war in dem Augenblick alles weg.
      if (!_fernVerlaengert && lief.elapsed > fernNachfrist + _fernToleranz) {
        _fernBeimZurueckkommen();
      } else {
        unawaited(_loescheStill());
      }
    });
  }

  /// So ungenau darf ein Wecker sein, ohne dass BitDM angehalten war.
  static const Duration _fernToleranz = Duration(seconds: 3);

  /// Misst, wie lange der letzte Wecker wirklich lief. Nur fuer Tests ersetzbar.
  @visibleForTesting
  static Stopwatch Function() stoppuhr = Stopwatch.new;

  /// BitDM lief noch und kommt wieder nach vorn, waehrend die letzte Frist
  /// laeuft: auch dann volle [fernNachfrist], am Sperrbildschirm wie offen.
  ///
  /// AUCH, WENN DER WECKER SIE NOCH GAR NICHT BEGONNEN HAT: schlief das Geraet,
  /// schlief er mit, und der Balken zeigte eine Zeit, die laengst vorbei war.
  ///
  /// EINMAL JE COUNTDOWN. Hier hat sich niemand ausgewiesen; ohne die Grenze
  /// hielte staendiges Weglegen und Zurueckholen die Loeschung auf.
  void _fernBeimZurueckkommen() {
    if (_fernVerlaengert) return;
    final verschlafen =
        fernFrist?.isBefore(DateTime.now().toUtc().add(fernNachfrist)) ?? false;
    if (!_fernLetzteFrist && !verschlafen) return;
    _fernVerlaengert = true;
    fernFrist = DateTime.now().toUtc().add(fernNachfrist);
    _beginneLetzteFrist();
    notifyListeners();
  }

  /// So lange bleibt nach dem Oeffnen mindestens, um eine Fernloeschung zu
  /// stoppen.
  static const Duration fernNachfrist = Duration(seconds: 60);

  /// Ob die letzten [fernNachfrist] laufen.
  bool _fernLetzteFrist = false;

  /// Ob dieser Countdown schon verlaengert wurde.
  bool _fernVerlaengert = false;

  /// Wann wirklich geloescht wird — die Faelligkeit oder das Ende der
  /// Nachfrist. Null, solange nichts laeuft. Fuer den Balken.
  DateTime? fernFrist;

  /// Ob beim Oeffnen nur noch die Nachfrist blieb.
  bool _fernNachfrist = false;

  /// Ob nach einem Abbruch noch verbunden werden muss (die Nachfrist hat das
  /// Verbinden beim Start ausgelassen).
  bool _verbindeNachAbbruch = false;

  /// Text der Warnung — von der Oberflaeche uebersetzt gesetzt. NEUTRAL: die
  /// Benachrichtigung sieht auch, wer das Telefon gerade nicht haben sollte.
  String fernWarnText = 'BitDM needs your attention.';

  // ═══════════════════════════════════════════════════════ Update-Hinweis
  //
  // DIE AUSKUNFT KOMMT NUR VOM RELAY, mit dem die App ohnehin verbunden ist
  // (Feld `neueste` in `auth_result`, siehe RelayNeuesteFassung). Keine
  // weitere Anfrage, kein Blick auf eine Webseite — sonst erfuehre ein
  // Dritter, wer wann BitDM oeffnet. Der Hinweis haelt nichts auf: eine
  // Karte ueber der Chatliste, "Spaeter" nimmt sie fuer diese Fassung weg.

  /// Die neueste veroeffentlichte Fassung laut Relay, oder null.
  String? neuesteFassung;

  /// Die Fassung, auf die die Karte hinweist — oder null, wenn es keine
  /// neuere gibt oder der Nutzer fuer genau diese "Spaeter" gesagt hat.
  String? get updateHinweis {
    final f = neuesteFassung;
    if (f == null || !hatIdentitaet) return null;
    if (!istNeuereFassung(f, eigen: eigeneFassung)) return null;
    if (einstellungen.fassungSpaeter == f) return null;
    return f;
  }

  /// Die eigene Fassung — austauschbar nur fuer Tests.
  @visibleForTesting
  String eigeneFassung = appFassung;

  /// Ob eine neue Fassung EINMAL als Benachrichtigung kommt. Nur auf
  /// Android: dort gibt es den Kanal (Benachrichtigungen), anderswo bleibt
  /// es bei der Karte.
  @visibleForTesting
  bool updateBenachrichtigen =
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Text der Benachrichtigung — von der Oberflaeche uebersetzt gesetzt.
  String Function(String) updateMeldeText = (v) => 'BitDM $v is available.';

  void _nimmNeuesteFassung(String? f) {
    neuesteFassung = f;
    unawaited(_update?.angesagt(f));
    final h = updateHinweis;
    if (h != null && einstellungen.fassungGemeldet != h) {
      if (updateBenachrichtigen) {
        unawaited(
            Benachrichtigungen.instanz.zeigeUpdate(text: updateMeldeText(h)));
      }
      // Gemerkt auch ohne Benachrichtigung — "einmal" heisst je Fassung.
      unawaited(_merkeEinstellung((e) => e.copyWith(fassungGemeldet: h)));
    }
    notifyListeners();
  }

  /// "Spaeter": die Karte verschwindet fuer genau diese Fassung, auch nach
  /// einem Neustart.
  Future<void> updateSpaeter() async {
    final f = updateHinweis;
    if (f == null) return;
    await _merkeEinstellung((e) => e.copyWith(fassungSpaeter: f));
    notifyListeners();
  }

  /// DER UPDATER (core/update/update_ablauf.dart), oder null: im Browser, auf
  /// dem iPhone, mit eigenem Relay und in Tests. Dann bleibt es beim Hinweis.
  /// Was AppState damit zu tun hat, steht in app_state_update.dart.
  UpdateAblauf? get update => _update;
  UpdateAblauf? _update;
  set update(UpdateAblauf? u) {
    _update = u;
    if (u == null) return;
    u
      ..darfInsNetz = (() => _updateDarfInsNetz)
      ..darfVonSelbst = (() => _fuerUpdate.updateVonSelbst && !_fuerUpdate.tor)
      ..weg = (() => (_fuerUpdate.tor, _fuerUpdate.torPort))
      ..addListener(notifyListeners);
  }

  /// Dieser Start ist der erste nach einem Update (Startargument
  /// `--nach-update`). Steht einmal da, bis jemand es wegtippt.
  bool ebenAktualisiert = false;

  /// Woran die Oberflaeche gerade arbeitet, wovon AppState nichts weiss: eine
  /// Aufnahme, eine Bearbeitung. Gesetzt von Home.
  UpdateHindernis? Function()? updateHindernisOben;

  /// Ob gerade eine Sicherung entsteht ([sichere]).
  bool _sichert = false;

  /// Der letzte Entwurf, der in die Datenbank ging. Vor dem Beenden wird
  /// darauf gewartet, sonst laeuft das nebenher.
  Future<void> _entwurfLauf = Future<void>.value();

  /// Schreibt eine Einstellung, ohne an einer gesperrten Datenbank zu
  /// scheitern — ein Hinweis darf nie einen Fehler ausloesen.
  Future<void> _merkeEinstellung(
      AppPreferences Function(AppPreferences) aendere) async {
    try {
      await setzeEinstellungen(aendere(einstellungen));
    } on MessengerException {
      // Gesperrt oder geloescht, waehrend der Hinweis kam: dann eben nicht.
    }
  }

  /// Angefangene Nachrichten je Unterhaltung, auch nach einem Neustart
  /// ([MessengerCore.getEntwuerfe]). Klartext: geht beim Sperren mit weg und
  /// kommt danach aus der Datenbank wieder.
  final Map<String, Entwurf> entwuerfe = {};

  Future<void> _ladeEntwuerfe() async {
    try {
      final da = await core.getEntwuerfe();
      if (!gesperrt) entwuerfe.addAll(da);
    } on MessengerException {
      return;
    }
  }

  /// Merkt sich, was in [chatId] angefangen ist; null oder leer heisst nichts.
  /// Geschrieben wird nur eine Aenderung.
  void merkeEntwurf(String chatId, Entwurf? e) {
    // Hinter der Sperre bleibt kein Klartext liegen ([entwuerfe]).
    if (gesperrt) return;
    final neu = e == null || (e.text.trim().isEmpty && e.antwortAuf == null) ? null : e;
    if (entwuerfe[chatId] == neu) return;
    neu == null ? entwuerfe.remove(chatId) : entwuerfe[chatId] = neu;
    if (!hatIdentitaet) return;
    // Ein Entwurf ist kein Grund fuer eine Fehlermeldung: der Text steht ja
    // noch im Feld.
    final davor = _entwurfLauf;
    final lauf =
        core.speichereEntwurf(chatId, neu).catchError((Object e) => _merkeTechnisch(e));
    _entwurfLauf = davor.then((_) => lauf);
  }

  /// Verteilerlisten (siehe [Verteiler]).
  List<Verteiler> verteiler = const [];

  Future<void> _ladeVerteiler() async {
    try {
      verteiler = await core.getVerteiler();
    } on MessengerException {
      return;
    }
  }

  Future<void> legeVerteilerAn(String name, List<String> mitglieder) async {
    final v = Verteiler(
        id: 'v-${DateTime.now().microsecondsSinceEpoch}',
        name: name.trim(),
        mitglieder: mitglieder.take(Verteiler.maxMitglieder).toList());
    verteiler = [...verteiler, v];
    await core.speichereVerteiler(verteiler);
    notifyListeners();
  }

  /// Neuer Name oder andere Leute fuer die Liste [id].
  Future<void> aendereVerteiler(String id, String name, List<String> mitglieder) async {
    verteiler = [
      for (final v in verteiler)
        v.id != id
            ? v
            : Verteiler(
                id: id,
                name: name.trim(),
                mitglieder: mitglieder.take(Verteiler.maxMitglieder).toList()),
    ];
    await core.speichereVerteiler(verteiler);
    notifyListeners();
  }

  Future<void> loescheVerteiler(String id) async {
    verteiler = verteiler.where((v) => v.id != id).toList();
    await core.speichereVerteiler(verteiler);
    notifyListeners();
  }

  /// Schickt [text] an jedes Mitglied einzeln. Rueckgabe: an wie viele es
  /// ging und bei wie vielen es scheiterte.
  ///
  /// NACHEINANDER, nicht gleichzeitig: jede Nachricht geht durch die Sitzung
  /// ihres Empfaengers, und fuenfzig parallele Versuche beim Wiederverbinden
  /// waeren fuenfzig Last auf einmal.
  ///
  /// JE MITGLIED GEFANGEN. Vorher brach der erste Fehler die Schleife ab: die
  /// Haelfte der Liste bekam die Nachricht, der Rest nicht, und die Meldung
  /// sagte nichts davon.
  ///
  /// `gescheitert` und `keinKontakt` nennen WEN es traf: "an 3 von 5" half
  /// niemandem (Testlauf t08, Fund 10). Wer kein Kontakt mehr ist, wurde
  /// vorher sogar stillschweigend uebersprungen. [nur]: noch einmal allein an
  /// die, bei denen es scheiterte — sonst bekaeme der Rest sie doppelt.
  Future<
      ({
        int gesendet,
        int fehlgeschlagen,
        List<String> gescheitert,
        List<String> keinKontakt
      })> sendeAnVerteiler(String id, String text, {Set<String>? nur}) async {
    final v = verteiler.where((x) => x.id == id).firstOrNull;
    final gescheitert = <String>[], keinKontakt = <String>[];
    var gesendet = 0;
    var fehlgeschlagen = 0;
    for (final m in v == null || text.trim().isEmpty ? const <String>[] : v.mitglieder) {
      if (nur != null && !nur.contains(m)) continue;
      if (!schreibbareKontakte.any((k) => k.id == m)) {
        keinKontakt.add(m);
        continue;
      }
      final fehlerVorher = letzterFehler;
      try {
        letzterFehler = null;
        // [senden] faengt selbst und merkt sich den Grund. "Zu lang" bleibt
        // stehen: das gilt fuer alle auf der Liste.
        if (await senden(m, text)) {
          gesendet++;
          letzterFehler = fehlerVorher;
        } else {
          fehlgeschlagen++;
          gescheitert.add(m);
          if (letzterFehler != 'zuLang') letzterFehler = fehlerVorher;
        }
      } catch (e) {
        fehlgeschlagen++;
        gescheitert.add(m);
        _merkeTechnisch(e);
        letzterFehler = fehlerVorher;
      }
    }
    return (
      gesendet: gesendet,
      fehlgeschlagen: fehlgeschlagen,
      gescheitert: gescheitert,
      keinKontakt: keinKontakt,
    );
  }

  /// Etwas kam von einem anderen eigenen Geraet (core/eigene_geraete.dart).
  Future<void> _nachEigenemGeraet() async {
    await _ladeBlockierte();
    await _ladeKontakteNeu();
    final vorher = ungelesen.isNotEmpty;
    await _ladeUngelesen();
    if (gesperrt) return;
    // DORT GELESEN, HIER ERLEDIGT: ist nichts mehr ungelesen, soll auch kein
    // Hinweis auf neue Nachrichten mehr stehen. Ebenso, wenn nur noch Altes
    // ungelesen ist, das die Meldung gar nicht meint.
    final erledigt = _gemeldeteChats.isNotEmpty &&
        !_gemeldeteChats.any(ungelesen.containsKey);
    if ((vorher && ungelesen.isEmpty) || erledigt) {
      _ungelesen = 0;
      _gemeldeteChats.clear();
      unawaited(Benachrichtigungen.instanz.raeumeAuf());
    }
  }

  Future<void> _ladeUngelesen() async {
    try {
      ungelesen = await core.ungelesenJeChat();
    } on MessengerException {
      return;
    }
    notifyListeners();
  }

  /// Eingetroffene Nachrichten, deren Blase noch nicht erschienen ist — sie
  /// entschluesseln sich beim ersten Erscheinen sichtbar (siehe Oberflaeche).
  final Set<String> frischeNachrichten = {};

  /// Status, die eintrafen, bevor ihre Nachricht im Verlauf stand.
  final Map<String, MessageStatus> _fruehStatus = {};

  /// Haengt eine EIGENE, gerade verschickte Nachricht an — mit dem Status,
  /// der ihr womoeglich schon vorausgelaufen ist.
  ///
  /// Eine neue Liste statt `.add`: die Liste kann vom Kern stammen und
  /// unveraenderlich sein (siehe [senden]).
  void _haengeEigeneAn(String chatId, Message m) {
    final frueh = _fruehStatus.remove(m.id);
    final mit = frueh == null || frueh.index <= m.status.index
        ? m
        : m.mitStatus(frueh);
    verlaeufe[chatId] = [...?verlaeufe[chatId], mit];
    _merkeVorschau(mit);
    neuAb.remove(chatId);
    zurueckUm = null;
    _planeVerfall();
    // WER SCHREIBT, HAT ANGEFANGEN, und fragt nicht mehr nach der Sicherung.
    // Eine Karte, die nur Wegtippen kennt, stuende sonst ewig da.
    sicherungAngebotWeg();
  }

  /// Zaehlt die Laeufe von [_ladeKontakteNeu].
  int _kontakteLauf = 0;

  /// EIN AELTERER LAUF UEBERSCHREIBT KEINEN NEUEREN. Ein Kontaktereignis
  /// laedt die Liste neu, und "Anfrage senden" auch. Wird der aeltere Lauf
  /// zuletzt fertig, stuende seine Liste von vorher da — ohne den eben
  /// angefragten Kontakt, bis zum naechsten Ereignis (einladungslink_test,
  /// "OFFENE APP", seit dem Zusammenfuehren im Dezember 2026). Deshalb
  /// gilt nur, was der juengste Lauf geholt hat.
  ///
  /// WER UEBERHOLT WURDE, WARTET AUF DEN JUENGSTEN: sonst kehrte "Gruppe
  /// anlegen" zurueck, bevor die neue Gruppe in der Liste steht.
  Future<void> _ladeKontakteNeu() => _kontakteLaden = _ladeKontakteJetzt();

  Future<void>? _kontakteLaden;

  Future<void> _ladeKontakteJetzt() async {
    final lauf = ++_kontakteLauf;
    final k = await core.getContacts();
    final g = await core.getGruppen();
    final x = await _holeGruppenExtra();
    final v = await _holeVorschauen();
    // Auch nicht nach dem Sperren: die Liste ist dann geleert worden, und
    // hier kaeme sie im Klartext zurueck.
    if (lauf != _kontakteLauf) return _kontakteLaden;
    if (gesperrt) return;
    final vorher = kontakte;
    final gruppenVorher = gruppen;
    kontakte = k;
    gruppen = g;
    _nimmGruppenExtra(x);
    if (v != null) vorschauen = v;
    _meldeKontakte(vorher);
    _meldeGruppen(gruppenVorher);
    notifyListeners();
  }

  // ═══════════════════════════════════════════════════════════════ Gruppen

  List<Gruppe> gruppen = const [];

  /// Wartende und Namen (app_state_gruppen.dart).
  final GruppenExtra gruppenExtra = GruppenExtra();

  Gruppe? gruppeZu(String id) => gruppen.where((g) => g.id == id).firstOrNull;

  /// Die grauen Zeilen im Gruppenverlauf (lib/core/gruppen_hinweise.dart) —
  /// nur fuer Gruppen, deren Verlauf hier geladen ist, wie [verlaeufe].
  final Map<String, List<GruppenHinweis>> gruppenHinweise = {};

  List<GruppenHinweis> hinweiseZu(String id) => gruppenHinweise[id] ?? const [];

  /// Liest die Zeilen einer Gruppe neu — aber nur, wenn ihr Verlauf schon
  /// geladen ist (siehe [_ladeNeu]).
  Future<void> _ladeGruppenHinweise(String id) async {
    if (!Gruppe.istGruppenId(id) || !verlaeufe.containsKey(id)) return;
    try {
      gruppenHinweise[id] = await core.getGruppenHinweise(id);
    } on MessengerException {
      // Gesperrt oder weg: dann gibt es auch nichts anzuzeigen.
      return;
    }
    notifyListeners();
  }

  /// Wer aus welcher Gruppe selbst ausgetreten ist (MessengerCore
  /// .getAusgetretene) — fuer die Liste "Ausgetreten" im Gruppenblatt.
  /// Nachgeladen mit den Gruppen, vergessen beim Sperren.
  Map<String, List<String>> ausgetretene = const {};

  List<String> ausgetreteneIn(String gruppeId) =>
      ausgetretene[gruppeId] ?? const [];

  Future<void> _ladeGruppenNeu() async {
    ausgetretene = await core.getAusgetretene();
    // Mit den Kontakten zusammen, damit ein aelterer Lauf die Gruppen nicht
    // ueberschreibt. Auch die Vorschau: eine eben angelegte Gruppe steht oben.
    await _ladeKontakteNeu();
  }

  Future<String> legeGruppeAn(String name, List<String> mitglieder) async {
    final g = await core.legeGruppeAn(name, mitglieder);
    await _ladeGruppenNeu();
    return g.id;
  }

  /// DIE OBERGRENZE WIRD GESAGT. Der Kern weist ein Mitglied ueber
  /// [Gruppe.maxMitglieder] mit einem ArgumentError ab; bis 22.11.2026 fiel
  /// der an [_versuche] vorbei ins Leere, und der Dialog war einfach zu
  /// (QA-Bericht vom 18.11.2026: "21st group member is rejected silently").
  Future<void> fuegeZuGruppeHinzu(String id, List<String> neue) async {
    // Ein neuer Versuch: die Meldung vom letzten gilt nicht mehr.
    if (letzterFehler == 'gruppeVoll') vergissFehler();
    final g = gruppeZu(id);
    if (g != null &&
        g.mitglieder.length + neue.where((n) => !g.mitglieder.contains(n)).length >
            Gruppe.maxMitglieder) {
      letzterFehler = 'gruppeVoll';
      notifyListeners();
      return;
    }
    try {
      await _versuche(() => core.fuegeZuGruppeHinzu(id, neue));
    } on ArgumentError {
      letzterFehler = 'gruppeVoll';
      notifyListeners();
    }
  }
  Future<void> entferneAusGruppe(String id, String mitglied) =>
      _versuche(() => core.entferneAusGruppe(id, mitglied));
  Future<void> benenneGruppe(String id, String name) =>
      _versuche(() => core.benenneGruppe(id, name));
  Future<void> verlasseGruppe(String id) =>
      _versuche(() => core.verlasseGruppe(id));

  // ═══════════════════════════════════════════════════════════════ Identitaet

  /// Legt eine Identitaet an und haelt die zwoelf Woerter zum Anzeigen bereit.
  ///
  /// Wirft [AlteDatenException], wenn hier noch verschluesselte Nachrichten
  /// liegen; erst mit [alteDatenVerwerfen] werden sie geloescht.
  ///
  /// [ungesichert]: gleich mitspeichern, dass die Woerter noch nirgends stehen
  /// ([AppPreferences.woerterPruefen]). SO FRUEH WIE MOEGLICH und nicht erst
  /// bei "Spaeter": wer die App auf den Woertern schloss, landete beim
  /// naechsten Start in der Chatliste und hoerte nie wieder etwas von seinen
  /// Woertern (Testlauf vom 22.12.2026). Weg geht der Merker mit
  /// [merkeWoerterGesichert].
  Future<void> identitaetAnlegen(
      {bool alteDatenVerwerfen = false, bool ungesichert = false}) async {
    final echt = _echt;
    frischePhrase = echt == null
        ? await core.createIdentity()
        : await echt.createIdentity(alteDatenVerwerfen: alteDatenVerwerfen);
    if (alteDatenVerwerfen) await _verwirfAlteWallet();
    _identitaetDa();
    await _merkeVorab((e) {
      final neu = _wieNeu(e);
      return ungesichert ? neu.copyWith(woerterPruefen: true, schutzAnbieten: true) : neu;
    });
    await _nachIdentitaet();
    notifyListeners();
  }

  /// Ab hier gibt es eine Identitaet — auch dann, wenn der Start am
  /// Schluesselspeicher haengenblieb und erst die zwoelf Woerter ihn
  /// aufgemacht haben. Ohne [bereit] bliebe die Meldung davor stehen.
  void _identitaetDa() {
    hatIdentitaet = true;
    abgemeldetHinweis = false;
    alteDaten = false;
    schluesselspeicherZu = false;
    _speicherFehlversuche = 0;
    bereit = true;
  }

  /// Mit welchem Thema BitDM anfaengt, wenn es hier noch nie eingerichtet war.
  ///
  /// NUR FUER NEUE. Wer schon eins hat, behaelt es, auch das alte Grundthema: das steht in seiner
  /// Datenbank ([AppPreferences.thema]) und wird hier nie gefragt. Der Browser am Handy ist kein
  /// Android-Programm und behaelt seins.
  static String get neuesThema =>
      neuesThemaImTest ??
      (!kIsWeb && defaultTargetPlatform == TargetPlatform.android ? 'materialAuto' : 'nocturne');

  /// Die meisten Tests suchen nach Beschriftungen des alten Grundthemas
  /// (test/flutter_test_config.dart).
  @visibleForTesting
  static String? neuesThemaImTest;

  /// Die Einstellungen einer neuen Installation: ihr Thema, und kein Angebot, es zu wechseln.
  static AppPreferences _wieNeu(AppPreferences e) => e.copyWith(
      // Nur, wo noch keins steht.
      thema: e.thema == const AppPreferences().thema ? neuesThema : null,
      materialAngeboten: true);

  /// Schreibt etwas in die Einstellungen einer eben entstandenen Identitaet,
  /// BEVOR [_nachIdentitaet] sie laedt. Scheitert nie laut: ein Merker darf
  /// Anlegen und Wiederherstellen nicht aufhalten.
  Future<void> _merkeVorab(
      AppPreferences Function(AppPreferences) aendere) async {
    try {
      await core.setPreferences(aendere(await core.getPreferences()));
    } on Object {
      // Dann eben ohne.
    }
  }

  /// Wirft [AlteDatenException], wenn hier Nachrichten liegen, die mit
  /// [woerter] nicht aufgehen; erst mit [alteDatenVerwerfen] werden sie
  /// geloescht.
  Future<bool> identitaetWiederherstellen(List<String> woerter,
      {bool alteDatenVerwerfen = false}) async {
    if (!core.isValidRecoveryPhrase(woerter)) {
      letzterFehler = 'phraseUngueltig';
      notifyListeners();
      return false;
    }
    // Vorher gemerkt: nach dem Zurueckholen gibt es keine "alten" Daten mehr.
    final lagNochHier = alteDaten && !alteDatenVerwerfen;
    try {
      final echt = _echt;
      if (echt == null) {
        await core.restoreIdentity(woerter);
      } else {
        await echt.restoreIdentity(woerter,
            speicherVerwerfen: schluesselspeicherZu,
            alteDatenVerwerfen: alteDatenVerwerfen);
      }
      if (alteDatenVerwerfen) await _verwirfAlteWallet();
      _identitaetDa();
      // DAS EINSPIELEN GLEICH ANBIETEN (Karte ueber der Chatliste): die
      // Woerter bringen die Identitaet zurueck, Kontakte und Verlauf nur eine
      // Sicherung. Nicht, wenn alles noch hier lag und eben wieder aufging.
      //
      // UND KEINE FRAGE NACH DEN WOERTERN: wer sie gerade eingetippt hat, hat
      // sie bewiesen. Im Browser liegt der Merker aus der verlorenen Sitzung
      // noch in der alten Datenbank (Nachttest vom 22.12.2026).
      await _merkeVorab(
          (e) => (lagNochHier ? e : _wieNeu(e)).copyWith(
              sicherungAngebot: !lagNochHier,
              woerterPruefen: false,
              schutzAnbieten: true));
      // Eine alte Meldung vom Fehlversuch davor gehoert nicht mehr hierher.
      if (letzterFehler == 'phraseUngueltig') letzterFehler = null;
      await _nachIdentitaet();
      notifyListeners();
      return true;
    } on InvalidRecoveryPhraseException {
      // NUR DIESER FEHLER LIEGT AN DEN WOERTERN. Bis 21.12.2026 stand hier
      // jeder MessengerException — ein Schluesselspeicher, der nicht
      // schreibt, hiess dann "die Woerter ergeben nichts". Alles andere
      // meldet der Bildschirm (wiederherstellung.dart).
      letzterFehler = 'phraseUngueltig';
      notifyListeners();
      return false;
    }
  }

  /// Der Schritt mit den zwoelf Woertern ist vorbei; sie stehen nur noch im
  /// Schluesselspeicher.
  void vergissFrischePhrase() {
    frischePhrase = null;
    notifyListeners();
  }

  /// Die zwoelf Woerter liegen im Passwortmanager, stehen auf Papier oder sind
  /// geprueft ([AppPreferences.woerterPruefen]). [ja] false: "Spaeter".
  void merkeWoerterGesichert(bool ja) =>
      _merkeGleich((e) => e.copyWith(woerterPruefen: !ja));

  /// Die eine Frage nach dem ersten Austausch ist gestellt.
  void merkeWoerterGefragt() => _merkeGleich((e) => e.copyWith(woerterGefragt: true));

  /// Die ruhige Karte "App-Passwort" kommt nicht wieder.
  void schutzAngebotWeg() {
    if (einstellungen.schutzAnbieten) {
      _merkeGleich((e) => e.copyWith(schutzAnbieten: false));
    }
  }

  /// SOFORT IN DER OBERFLAECHE, gespeichert wird gleich danach: eine Karte
  /// soll nicht stehen bleiben, bis die Datenbank fertig ist. Scheitert nie
  /// laut: ein Hinweis darf keinen Fehler ausloesen.
  void _merkeGleich(AppPreferences Function(AppPreferences) aendere) {
    einstellungen = aendere(einstellungen);
    unawaited(_merkeEinstellung((e) => e));
    notifyListeners();
  }

  Future<List<String>> phraseAusEinstellungen() => core.getRecoveryPhrase();

  // ═════════════════════════════════════════════════════════════════ Kontakte

  List<Contact> get aktiveKontakte =>
      kontakte.where((c) => c.state == ContactState.active).toList();

  /// Wem man schreiben kann. Wer auf einem ANDEREN eigenen Geraet blockiert
  /// wurde, steht hier noch in der Chatliste (der Verlauf bleibt), soll aber
  /// nichts mehr bekommen: kein Ziel fuer Weiterleiten, Teilen, Verteiler und
  /// neue Gruppen.
  List<Contact> get schreibbareKontakte =>
      aktiveKontakte.where((k) => !istBlockiert(k.id)).toList();

  List<Contact> get offeneAnfragen => kontakte
      .where((c) => c.state == ContactState.incomingPending)
      .toList();

  List<Contact> get eigeneAnfragen => kontakte
      .where((c) => c.state == ContactState.outgoingPending)
      .toList();

  bool adresseGueltig(String a) => core.isValidAddress(a);

  /// Fuegt hinzu und sagt, was daraus geworden ist — und mit welcher Kennung,
  /// damit die Oberflaeche einen angenommenen Kontakt gleich oeffnen kann.
  ///
  /// [name]: der Name, den man gleich mitgibt (freiwillig, nur auf diesem
  /// Geraet). Hat der Kontakt schon einen, bleibt der alte.
  Future<({Hinzugefuegt art, String? id})> kontaktHinzufuegen(String adresse,
      {String? name}) async {
    // DIE EIGENE ID lehnt der Kern ab wie einen Tippfehler, und dann stand da
    // "keine gueltige BitDM-ID". Sie ist gueltig, es ist nur die falsche: wer
    // sie aus der Zwischenablage einfuegt, soll das erfahren.
    if (meineAdresse.isNotEmpty &&
        BitdmAddress.normalize(adresse) == BitdmAddress.normalize(meineAdresse)) {
      letzterFehler = 'eigeneId';
      notifyListeners();
      return (art: Hinzugefuegt.ungueltig, id: null);
    }
    try {
      final k = await core.addContact(adresse);
      if (k.displayName == null && Spitzname.bereinigt(name) != null) {
        await core.setzeSpitzname(k.id, name);
      }
      vergissAdressFehler();
      // VOR dem Neuladen: danach steht der Kontakt schon im neuen Zustand da.
      final warAktiv =
          kontakte.any((c) => c.id == k.id && c.state == ContactState.active);
      // Der Kern hat eine Blockierung dieser Adresse dabei aufgehoben.
      await _ladeBlockierte();
      await _ladeKontakteNeu();
      final art = switch (k.state) {
        ContactState.active =>
          warAktiv ? Hinzugefuegt.schonKontakt : Hinzugefuegt.angenommen,
        // Auch eine schon frueher gestellte Anfrage: wann sie hinausgeht,
        // haengt am Schalter, nicht daran, wann sie gestellt wurde.
        _ => einstellungen.nurNahbereich
            ? Hinzugefuegt.wartet
            : speicherKlemmt
            ? Hinzugefuegt.wartetAufPlatz
            : verbindung == ConnectionState.online
                ? Hinzugefuegt.angefragt
                : Hinzugefuegt.wartetAufNetz,
      };
      return (art: art, id: k.id);
    } on InvalidAddressException {
      letzterFehler = 'adresseUngueltig';
      notifyListeners();
      return (art: Hinzugefuegt.ungueltig, id: null);
    } on Exception catch (e) {
      // Voller Datentraeger. Bis 25.12.2026 tat der Knopf dann einfach nichts.
      _merkeTechnisch(e);
      letzterFehler = 'anfrageGingNicht';
      notifyListeners();
      return (art: Hinzugefuegt.ungueltig, id: null);
    }
  }

  Future<void> anfrageAnnehmen(String id) async {
    await core.acceptRequest(id);
    await _ladeKontakteNeu();
  }

  /// Ob mit [id] schon ein Gespraech da ist, an dem ich selbst beteiligt war.
  /// Ablehnen loescht es mit; bei einer Anfrage von jemand Neuem gibt es
  /// hoechstens das, was er vorweg geschrieben hat.
  Future<bool> schonGeschriebenMit(String id) async =>
      (await core.getMessages(id, limit: 500)).any((m) => m.isMine);

  Future<void> anfrageAblehnen(String id) async {
    await core.declineRequest(id);
    vergissVerlauf(id);
    _vergissUngelesen(id);
    await _ladeKontakteNeu();
  }

  /// Nach dem Ablehnen oder Entfernen: die Nachrichten sind weg, also zaehlen
  /// sie nicht mehr. Sonst trug der leere Chat ihre Zahl, wenn man die Person
  /// spaeter selbst hinzufuegt.
  void _vergissUngelesen(String id) {
    if (ungelesen.remove(id) != null && ungelesen.isEmpty) {
      unawaited(Benachrichtigungen.instanz.raeumeAuf());
    }
  }

  // ═══════════════════════════════════════════════════════════════ Blockiert
  //
  // Paket "blockieren" (Dezember 2026, winget-Richtlinie 2.12). NICHT zu
  // verwechseln mit [gesperrt]: das ist die App-Sperre.

  /// Die auf diesem Geraet blockierten Adressen (Einstellungen → Blockiert).
  List<BlockierteAdresse> blockierte = const [];

  /// Ob [adresse] blockiert ist, gleich in welcher Schreibweise sie kommt
  /// (mit Strichen, Leerzeichen oder gross geschrieben, wie aus dem Feld
  /// "Kontakt hinzufuegen" oder einem Einladungslink).
  bool istBlockiert(String adresse) {
    final a = BitdmAddress.normalize(adresse);
    return blockierte.any((b) => BitdmAddress.normalize(b.adresse) == a);
  }

  Future<void> _ladeBlockierte() async {
    try {
      blockierte = await core.getBlockierte();
    } on MessengerException {
      blockierte = const [];
    }
  }

  /// Blockiert [id] auf diesem Geraet.
  ///
  /// Der Kontakt verschwindet samt Verlauf, und was von der Adresse kommt,
  /// verwirft der Kern still. Fuer eine offene Anfrage ist das "Ablehnen und
  /// blockieren" — anders als [anfrageAblehnen] geht dabei KEINE Absage
  /// hinaus.
  Future<void> blockiere(String id) async {
    await core.blockiere(id);
    await _ladeVertrauteNeu();
    vergissVerlauf(id);
    ungelesen.remove(id);
    _verwirfVersandeVon(id);
    await _ladeBlockierte();
    await _ladeKontakteNeu();
  }

  Future<void> hebeBlockierungAuf(String adresse) async {
    await core.hebeBlockierungAuf(adresse);
    await _ladeBlockierte();
    notifyListeners();
  }

  /// HAKEN FUER "MELDEN UND BLOCKIEREN" (Paket "melden", 20.12.2026).
  ///
  /// Das Meldeblatt (lib/oberflaeche/home/melden.dart) bietet den Schalter
  /// "Melden und blockieren" NUR an, wenn hier eine Funktion steht, und ruft
  /// sie mit der gemeldeten Adresse, bevor es die Meldung uebergibt.
  ///
  /// VERBUNDEN MIT [blockiere] (Paket "blockieren"): dieselbe Sperrliste wie
  /// "Blockieren" im Chat und "Ablehnen und blockieren" an der Anfrage. Ein
  /// Test kann eine eigene Funktion einsetzen, und null blendet den Schalter
  /// wieder aus.
  late Future<void> Function(String id)? meldenUndBlockieren = blockiere;

  /// NUR FUER TESTS: statt das Mailprogramm mit der Meldung zu oeffnen.
  /// Liefert, ob ein Programm den mailto-Link genommen hat — false fuehrt
  /// dazu, dass der Meldetext in die Zwischenablage geht. Null (immer ausser
  /// im Test): url_launcher (lib/oberflaeche/home/melden.dart).
  Future<bool> Function(Uri link)? mailAttrappe;

  // ══════════════════════════════════════════════════════════════ Nachrichten

  /// Der geladene Verlauf — oder, solange die Unterhaltung nie offen war, ihre
  /// neueste Nachricht aus der Chatliste.
  List<Message> verlaufVon(String id) =>
      verlaeufe[id] ?? [?vorschauen[id]?.nachricht];

  /// Die Zeilen der Chatliste: je Unterhaltung die neueste Nachricht und wann
  /// dort zuletzt etwas war (core/chat_vorschau.dart). Danach ist sortiert.
  ///
  /// NUR EINE je Unterhaltung, nicht der Verlauf: den holt erst das Oeffnen
  /// ([unterhaltungOeffnen]). Und KEIN `markRead` — eine Vorschau ist kein
  /// Lesen, und eine Lesebestaetigung beim App-Start waere gelogen.
  ///
  /// Kommt immer frisch aus dem Speicher; [_merkeVorschau] setzt nur vorweg,
  /// was gerade ankam, damit die Zeile nicht einen Augenblick nachhinkt.
  Map<String, ChatVorschau> vorschauen = {};

  /// Laeufe von [_ladeVorschauen] — wie [_kontakteLauf].
  int _vorschauLauf = 0;

  Future<void> _ladeVorschauen() async {
    final lauf = ++_vorschauLauf;
    final v = await _holeVorschauen();
    if (v == null || lauf != _vorschauLauf) return;
    vorschauen = v;
    notifyListeners();
  }

  /// Null, wenn gerade nichts zu lesen ist: gesperrt oder schon geloescht.
  /// Eine Liste ohne Vorschau ist kein Grund, den Start abzubrechen.
  Future<Map<String, ChatVorschau>?> _holeVorschauen() async {
    try {
      final v = await core.vorschauen();
      return gesperrt ? null : v;
    } on MessengerException {
      return null;
    }
  }

  void _merkeVorschau(Message m) {
    if (m.geplantFuer?.isAfter(DateTime.now()) ?? false) return;
    vorschauen[m.chatId] = ChatVorschau(nachricht: m, aktiv: DateTime.now().toUtc());
  }

  /// "Als gelesen markieren", ohne den Chat zu oeffnen. Dieselbe
  /// Lesebestaetigung wie beim Oeffnen — sie haengt an derselben Einstellung.
  Future<void> markiereGelesen(String id) async {
    ungelesen.remove(id);
    notifyListeners();
    await core.markRead(id);
  }

  /// "Als ungelesen markieren": die neueste fremde Nachricht zaehlt wieder.
  /// false, wenn dort noch niemand sonst geschrieben hat.
  Future<bool> markiereUngelesen(String id) async {
    final ging = await core.markiereUngelesen(id);
    await _ladeUngelesen();
    return ging;
  }

  /// Oeffnet [chatId] und springt dort zur Nachricht [nachrichtId], egal wie
  /// alt sie ist — aus Suche, Stern, Zitat und Angeheftetem. Gibt es sie nicht
  /// mehr, geht der Chat unten auf, und [letzterFehler] sagt es.
  Future<void> oeffneChatBeiNachricht(String chatId, String nachrichtId) async {
    sprung = null;
    _vergissNachrichtFehler();
    final gefunden = await ladeBisNachricht(chatId, nachrichtId);
    await _oeffne(chatId,
        menge: max(geladeneMenge(chatId), mengeBeimOeffnen(chatId)));
    if (gefunden) {
      springeZu(chatId, nachrichtId);
    } else {
      setzeFehler('nachrichtWeg');
    }
  }

  Future<void> unterhaltungOeffnen(String id) {
    sprung = null;
    _vergissNachrichtFehler();
    return _oeffne(id);
  }

  Future<void> _oeffne(String id, {int? menge}) async {
    _fehlerBeimWechsel(id);
    await holeVerlauf(id, menge: menge ?? mengeBeimOeffnen(id));
    final neues = merkeNeuAb(id);
    // In EINEM Zug fuer die ganze Unterhaltung. Je Nachricht zu fragen hiesse
    // bei fuenfzig Anhaengen fuenfzig Abfragen beim Zeichnen einer Liste.
    anhaenge[id] = await core.getAnhaenge(id);
    unawaited(holeVonSelbst());
    reaktionen[id] = await core.getReaktionen(id);
    stimmen[id] = await core.getStimmen(id);
    await _ladeGeplante(id);
    if (Gruppe.istGruppenId(id)) {
      gruppenHinweise[id] = await core.getGruppenHinweise(id);
    }
    ungelesen.remove(id);
    if (neues) springeZumNeuen(id);
    notifyListeners();
    unawaited(core.markRead(id));
  }

  // ═══════════════════════════ Antworten, Reaktionen, Bearbeiten, Loeschen

  /// chatId → messageId → wer → Zeichen.
  final Map<String, Map<String, Reaktionen>> reaktionen = {};

  Reaktionen reaktionenZu(String chatId, String messageId) =>
      reaktionen[chatId]?[messageId] ?? const {};

  /// Wie diese App eine Adresse in einer Erwaehnung schreibt: "@XLLW…S7JD"
  /// — dieselbe Kurzform, unter der jedes Mitglied ohnehin angezeigt wird.
  /// Keine Namen, kein neues Feld auf der Leitung: eine aeltere Fassung zeigt
  /// einfach den Text.
  static String erwaehnungVon(String adresse) => '@${shortId(adresseFormatiert(adresse))}';

  /// Ob [m] eine Gruppennachricht ist, die mich erwaehnt.
  bool erwaehntMich(Message m) =>
      meineAdresse.isNotEmpty &&
      Gruppe.istGruppenId(m.chatId) &&
      !m.isMine &&
      m.text.contains(erwaehnungVon(meineAdresse));

  bool _istAngeheftet(String chatId) =>
      kontakte.any((k) => k.id == chatId && k.angeheftet) ||
      gruppen.any((g) => g.id == chatId && g.angeheftet);

  bool _istStumm(String chatId) =>
      kontakte.any((k) => k.id == chatId && k.stumm) ||
      gruppen.any((g) => g.id == chatId && g.stumm);

  /// Liest eine Unterhaltung neu, aber nur, wenn sie schon geladen war —
  /// sonst holte jede Reaktion in einer nie geoeffneten Unterhaltung deren
  /// ganzen Verlauf in den Speicher.
  Future<void> _ladeNeu(String chat) async {
    if (!verlaeufe.containsKey(chat)) return;
    await holeVerlauf(chat);
    reaktionen[chat] = await core.getReaktionen(chat);
    stimmen[chat] = await core.getStimmen(chat);
    anhaenge[chat] = await core.getAnhaenge(chat);
    await _ladeGeplante(chat);
    notifyListeners();
  }

  /// Was in einer Unterhaltung noch auf seine Zeit wartet, das Naechste
  /// zuerst. Eigens gefragt und nicht aus dem Verlauf gesucht: der ist nur zum
  /// Teil geladen.
  final Map<String, List<Message>> geplante = {};

  Future<void> _ladeGeplante(String chat) async {
    final da = await core.getGeplante(chat);
    if (gesperrt) return;
    geplante[chat] = da;
  }

  /// Verschiebt eine geplante Nachricht; ohne [um] geht sie gleich hinaus.
  /// false: dafuer ist es zu spaet ([geplanteIstHinaus]).
  Future<bool> verschiebeGeplante(String chatId, String messageId, DateTime? um) =>
      core.verschiebeGeplante(chatId, messageId, um);

  /// Loescht eine geplante Nachricht, bevor sie hinausgeht. false: zu spaet,
  /// sie steht noch da.
  Future<bool> loescheGeplante(String chatId, String messageId) =>
      core.loescheGeplante(chatId, messageId);

  /// Warum das nicht mehr ging: true, sie ist gesendet; false, sie kann schon
  /// unterwegs sein; null, es gibt sie hier nicht mehr.
  Future<bool?> geplanteIstHinaus(String chatId, String messageId) async {
    try {
      final da = await core.getEinzelne(chatId, {messageId});
      return da.where((m) => m.id == messageId).firstOrNull?.status.istDraussen;
    } on MessengerException {
      return null;
    }
  }

  Future<bool> holeGeloeschteZurueck(String chatId, String messageId) =>
      core.holeGeloeschteZurueck(chatId, messageId);

  /// "Chat leeren" — nur auf diesem Geraet, und nicht zurueckzuholen.
  Future<void> leereChat(String chatId) async {
    // AUCH WAS NOCH NICHT HINAUS IST (seit 22.12.2026). Die Frage davor sagt
    // es zu, aber die Karten ueber der Schreibzeile blieben stehen, und eine
    // Datei, die gerade hochlud, ging nach dem Leeren noch hinaus.
    _versandGeleert[chatId] = (_versandGeleert[chatId] ?? 0) + 1;
    _gibVersandeHer(chatId);
    // Samt der Meldung dazu: am Rechner steht der Chat daneben offen, und sie
    // riet dort weiter, die Datei noch einmal zu senden.
    if (_fehlerChat == chatId) vergissAnhangFehler();
    await core.leereChat(chatId);
    vergissVerlauf(chatId);
    for (final ablage in [reaktionen, stimmen, anhaenge, gruppenHinweise, geplante]) {
      ablage.remove(chatId);
    }
    // Wie beim Lesen am anderen Geraet ([_nachEigenemGeraet]): ist nichts mehr
    // ungelesen, soll auch keine Benachrichtigung mehr darauf zeigen.
    if (ungelesen.remove(chatId) != null && ungelesen.isEmpty) {
      unawaited(Benachrichtigungen.instanz.raeumeAuf());
    }
    sterne = [for (final m in sterne) if (m.chatId != chatId) m];
    suchTreffer = [for (final m in suchTreffer) if (m.chatId != chatId) m];
    await _ladeVorschauen();
    // Ist er gerade offen, muss er leer dastehen und nicht ungeladen.
    if (offeneUnterhaltung == chatId) await _oeffne(chatId);
    notifyListeners();
  }

  /// Ob die Oberflaeche "Bearbeiten" anbieten darf — dieselben Regeln wie der
  /// Kern, damit kein Menuepunkt erscheint, der dann scheitert.
  static bool bearbeitbar(Message m) =>
      m.isMine &&
      m.kind == MessageKind.text &&
      !m.widerrufen &&
      DateTime.now().toUtc().difference(m.timestamp) <= kBearbeitungsFrist;

  /// Geplant, und ihre Zeit ist noch nicht da: sie liegt nur auf diesem Geraet.
  static bool nochGeplant(Message m) =>
      m.status == MessageStatus.sending &&
      (m.geplantFuer?.isAfter(DateTime.now()) ?? false);

  static bool widerrufbar(Message m) =>
      m.isMine &&
      !m.widerrufen &&
      // Noch bei niemandem angekommen: da gibt es nichts zurueckzunehmen.
      !nochGeplant(m) &&
      DateTime.now().toUtc().difference(m.timestamp) <= kWiderrufsFrist;

  Future<void> reagiere(String chatId, String messageId, String? zeichen) =>
      _versuche(() => core.reagiere(chatId, messageId, zeichen));

  /// Rueckgabe: ob der neue Text angenommen ist. Bei false steht der Grund in
  /// [letzterFehler], und die Schreibzeile behaelt den Text.
  Future<bool> bearbeite(String chatId, String messageId, String text) async {
    final sauber = text.trim();
    if (sauber.isEmpty) return false;
    // NICHTS GEAENDERT, NICHTS ZU TUN. Sonst stand auf beiden Seiten
    // "bearbeitet", und eine der erlaubten Bearbeitungen war verbraucht
    // (t06, 22.12.2026). True: die Schreibzeile verlaesst das Bearbeiten.
    if (verlaeufe[chatId]?.any((m) =>
            m.id == messageId && !m.widerrufen && m.text.trim() == sauber) ??
        false) {
      return true;
    }
    return _versuche(() => core.bearbeite(chatId, messageId, sauber));
  }

  Future<void> widerrufe(String chatId, String messageId) =>
      _versuche(() => core.widerrufe(chatId, messageId));

  /// "Erneut senden" an einer gescheiterten Nachricht.
  Future<void> erneutSenden(String chatId, String messageId) async {
    _vergissNachrichtFehler();
    var geht = true;
    await _versuche(() async => geht = await core.sendeErneut(chatId, messageId));
    if (geht) return;
    // SCHON UNTERWEGS, vom ersten von zwei schnellen Tipps: das ist kein
    // Fehler. "Schick es bitte neu" braechte sie doppelt zum Empfaenger.
    final m = verlaufVon(chatId).where((m) => m.id == messageId).firstOrNull;
    if (m == null || m.status == MessageStatus.failed) setzeFehler('nichtNochmal');
  }

  /// Eine Meldung zu EINER Nachricht gilt bis zum naechsten Versuch. Bliebe
  /// sie stehen, hielte man den gelungenen fuer gescheitert.
  void _vergissNachrichtFehler() {
    if (const {'nachrichtWeg', 'nichtNochmal'}.contains(letzterFehler)) {
      vergissFehler();
    }
  }

  /// chatId → umfrageId → wer → Auswahl.
  final Map<String, Map<String, Stimmen>> stimmen = {};

  Stimmen stimmenZu(String chatId, String umfrageId) =>
      stimmen[chatId]?[umfrageId] ?? const {};

  Future<void> sendeUmfrage(String chatId, Umfrage u, {String? antwortAuf}) async {
    final m = await core.sendeUmfrage(chatId, u, antwortAuf: antwortAuf);
    _haengeEigeneAn(chatId, m);
    notifyListeners();
  }

  Future<void> stimme(String chatId, String umfrageId, List<int> auswahl) =>
      _versuche(() => core.stimme(chatId, umfrageId, auswahl));

  Future<void> beendeUmfrage(String chatId, String umfrageId) =>
      _versuche(() => core.beendeUmfrage(chatId, umfrageId));

  /// Schickt eine Zahlungsanfrage (lib/core/zahlung/zahlungsanfrage.dart).
  Future<void> sendeZahlungsanfrage(String chatId, Zahlungsanfrage z) async {
    final m = await core.sendeZahlungsanfrage(chatId, z);
    _haengeEigeneAn(chatId, m);
    notifyListeners();
  }

  /// Ob aus der Anfrage [m] heraus bezahlt werden darf: nicht die eigene, und
  /// nicht von jemandem, dessen Kontaktanfrage noch offen ist. Wer einem
  /// Fremden auf eine erste Nachricht hin Geld schickt, faellt auf den
  /// haeufigsten Betrug herein; erst annehmen, dann bezahlen.
  bool zahlungMoeglich(String chatId, Message m) {
    if (m.isMine || m.kind != MessageKind.zahlung || m.widerrufen) return false;
    // IN EINER GRUPPE ZAEHLT DER ABSENDER, nicht die Gruppe: ein Mitglied,
    // das kein angenommener Kontakt ist, ist fuer diese Frage ein Fremder.
    final von = gruppeZu(chatId) != null ? m.senderId : chatId;
    final k = kontakte.where((c) => c.id == von).firstOrNull;
    return k?.state == ContactState.active;
  }

  // ══════════════════════════════════ Eingebaute Wallet (experimentell)
  //
  // lib/core/wallet/. Aus, bis jemand sie auf der Wallet-Seite anlegt. Im
  // Browser gar nicht (dart:io, und localStorage waere kein Ort fuer Geld).

  late WalletAblage walletAblage =
      GeraeteWalletAblage(nurWallet: () async => await tresor?.hatFaecher() ?? false);

  /// NUR FUER TESTS: ein Esplora ohne Netz.
  EsploraZugangFabrik? walletZugang;

  Wallet? wallet;
  WalletStand? walletStand;
  Object? walletFehler;
  bool walletLaedt = false;

  /// Welche Wallet gerade fragt, und bis wann.
  (Wallet, Future<void>)? _walletLauf;

  /// Eigene Zahlungen, siehe app_state_wallet.dart.
  List<WalletVermerk> walletVermerke = const [];
  Future<void> _vermerkKette = Future<void>.value();
  final Set<String> _schliesstGerade = {};
  bool walletSendet = false;

  /// Ob hier eine Wallet liegen KOENNTE, die sich gerade nicht lesen laesst.
  ///
  /// Dann bietet die Wallet-Seite kein "Neue Wallet anlegen" an: die neue
  /// ueberschriebe die alte, und ohne deren aufgeschriebene Woerter waere das
  /// Geld weg. Bis 2.2.0 sah ein Lesefehler genauso aus wie "keine Wallet".
  bool walletUnlesbar = false;

  bool get walletMoeglich => !kIsWeb;

  /// Zaehlt jedes Sperren und Loeschen. LADEN UND ANLEGEN DAUERN (Ablage,
  /// Schluesselableitung): was danach fertig wird, gehoert zu einer Sitzung,
  /// die es nicht mehr gibt, und kommt nicht mehr in den Speicher.
  int _walletEpoche = 0;

  void _vergissWallet() {
    _walletEpoche++;
    wallet = null;
    walletStand = null;
    walletVermerke = const [];
  }

  /// Laedt die Wallet aus dem Speicher (nach dem Start und dem Entsperren).
  ///
  /// SEIT 18.12.2026 VERSCHLOSSEN (core/wallet/wallet_tresor.dart): Die
  /// Ablage ist ein Umschlag, dessen Schluessel es nur bei entsperrter App
  /// gibt. Gesperrt bleibt die Wallet zu. Eine Klartext-Ablage von 2.1.0
  /// wird beim ersten Laden gelesen und gleich verschlossen zurueckgeschrieben.
  Future<void> ladeWallet() async {
    if (!walletMoeglich) return;
    final epoche = _walletEpoche;
    bool vorbei() => epoche != _walletEpoche;
    await _ladeVermerke();
    if (wallet != null || vorbei()) return;
    Uint8List? schluessel;
    try {
      final roh = await walletAblage.lies();
      if (vorbei()) return;
      if (roh == null) {
        // MELDEN: die Seite steht vielleicht schon da und sagt noch, die
        // Wallet lasse sich nicht oeffnen. Ohne das half auch "Nochmal
        // versuchen" nichts.
        if (walletUnlesbar) {
          walletUnlesbar = false;
          notifyListeners();
        }
        return;
      }
      schluessel = await core.walletAblageSchluessel();
      if (schluessel == null) return; // gesperrt: die Wallet bleibt zu
      final verschlossen = WalletTresor.istVerschlossen(roh);
      final klar = verschlossen ? await WalletTresor.oeffne(roh, schluessel) : roh;
      final d = WalletDaten.lies(klar);
      if (vorbei()) return;
      if (d == null) {
        // Da liegt etwas, das diese Fassung nicht versteht.
        walletUnlesbar = true;
        notifyListeners();
        return;
      }
      if (!verschlossen) {
        final zu = await WalletTresor.verschliesse(klar, schluessel);
        if (vorbei()) return;
        try {
          await walletAblage.schreibe(zu);
        } on Object {
          // Kein Platz. Die alte Ablage gilt weiter, und das naechste Laden
          // versucht es wieder; zu sehen ist die Wallet trotzdem.
        }
        if (vorbei()) return;
      }
      final w = await _baueWallet(d);
      if (vorbei()) return;
      wallet = w;
      walletUnlesbar = false;
      walletFehler = null;
      notifyListeners();
    } on Object catch (e) {
      if (vorbei()) return;
      walletFehler = e;
      walletUnlesbar = true;
      notifyListeners();
    } finally {
      schluessel?.fillRange(0, schluessel.length, 0);
    }
  }

  Future<Wallet> _baueWallet(WalletDaten d) => Wallet.aus(d,
      zugang: walletZugang?.call(d),
      torAn: () => einstellungen.tor,
      nahbereichAn: () => einstellungen.nurNahbereich);

  /// Warum die Wallet gerade keinen Server fragt, oder null. Fuer die
  /// Wallet-Seite: sie sagt es, solange es so ist, und nicht erst nach einem
  /// Versuch.
  WalletOhneNetz? get walletOhneNetz => einstellungen.nurNahbereich
      ? const NahbereichGesperrt()
      : (einstellungen.tor ? const TorGesperrt() : null);

  /// Legt eine neue Wallet an und liefert ihre Woerter — EINMAL zum
  /// Aufschreiben. Sie entstehen aus eigenem Zufall, nicht aus der Identitaet.
  Future<List<String>> legeWalletAn(BitcoinNetz netz, {String? esplora}) async {
    final woerter = Wallet.neueWoerter();
    await _setzeWallet(WalletDaten(
        woerter: woerter, netz: netz, esplora: esplora ?? netz.esploraVorgabe));
    return woerter;
  }

  /// Spielt eine Wallet aus [text] ein. Fehler als Schluessel fuer data.dart.
  Future<String?> spieleWalletEin(String text, BitcoinNetz netz, {String? esplora}) async {
    final woerter = walletWoerterAus(text);
    if (pruefeWalletWoerter(woerter) != null) return 'walletWoerterFalsch';
    // NICHT DIE WOERTER DER IDENTITAET. Verglichen wird nur hier, nichts
    // davon wird angezeigt oder gespeichert.
    try {
      final eigene = await core.getRecoveryPhrase();
      if (eigene.join(' ') == woerter.join(' ')) return 'walletIdentitaetsWoerter';
    } on Object {
      // Keine Identitaet: dann kann es auch keine Verwechslung geben.
    }
    await _setzeWallet(WalletDaten(
        woerter: woerter, netz: netz, esplora: esplora ?? netz.esploraVorgabe));
    return null;
  }

  Future<void> _setzeWallet(WalletDaten d) async {
    if (!esploraUrlTaugt(d.esplora)) throw ArgumentError.value(d.esplora, 'esplora');
    // Nie ueber eine Wallet schreiben, die nur gerade nicht zu lesen ist.
    if (walletUnlesbar) throw StateError('die vorhandene Wallet ist nicht lesbar');
    // NIE IM KLARTEXT. Ohne Schluessel (gesperrt) gibt es nichts zu
    // schreiben — die Wallet-Seite gibt es dann auch nicht.
    final epoche = _walletEpoche;
    final schluessel = await core.walletAblageSchluessel();
    if (schluessel == null) throw const NotInitializedException();
    try {
      final zu = await WalletTresor.verschliesse(d.alsJson(), schluessel);
      if (epoche != _walletEpoche) throw const NotInitializedException();
      await walletAblage.schreibe(zu);
    } finally {
      schluessel.fillRange(0, schluessel.length, 0);
    }
    final w = await _baueWallet(d);
    // Gespeichert ist sie; in den Speicher kommt sie nach dem Entsperren.
    if (epoche != _walletEpoche) return;
    wallet = w;
    walletStand = null;
    walletFehler = null;
    notifyListeners();
  }

  /// Anderer Esplora-Server, dasselbe Netz.
  Future<void> setzeWalletServer(String url) async {
    final w = wallet;
    if (w == null) return;
    await _setzeWallet(w.daten.mit(esplora: url.trim()));
  }

  /// Die Woerter der Wallet (fuer "Woerter zeigen", nach frischer Anmeldung).
  List<String>? get walletWoerter => wallet?.daten.woerter;

  Future<void> loescheWallet() async {
    _walletEpoche++;
    await walletAblage.loesche();
    wallet = null;
    walletStand = null;
    walletUnlesbar = false;
    walletFehler = null;
    notifyListeners();
  }

  /// Laeuft schon eine Abfrage, wartet der Aufrufer auf die. Bis 2.2.0 kam er
  /// sofort zurueck und stand ohne Stand da.
  Future<void> aktualisiereWallet({bool schnell = false}) {
    final w = wallet;
    if (w == null) return Future.value();
    final lauf = _walletLauf;
    if (lauf != null && identical(lauf.$1, w)) return lauf.$2;
    final f = _frageWallet(w, schnell);
    _walletLauf = (w, f);
    return f;
  }

  Future<void> _frageWallet(Wallet w, bool schnell) async {
    walletLaedt = true;
    walletFehler = null;
    notifyListeners();
    try {
      final s = await w.aktualisiere(schnell: schnell, gilt: () => identical(w, wallet));
      // Inzwischen gesperrt, geloescht oder ein anderer Server.
      if (!identical(w, wallet)) return;
      walletStand = s;
      await _pruefeOffene(w);
    } on WalletOhneNetz {
      // Kein Fehler: die Seite sagt es selbst, siehe [walletOhneNetz].
    } on Object catch (e) {
      if (identical(w, wallet)) walletFehler = e;
    } finally {
      if (identical(_walletLauf?.$1, w)) {
        _walletLauf = null;
        walletLaedt = false;
      }
      notifyListeners();
    }
  }

  /// Das Testnetz der Wallet als Code fuer Anfragen und Belege (null = Mainnet).
  String? get walletTestnetz {
    final n = wallet?.netz;
    return n == null || n.echtesGeld ? null : n.code;
  }

  /// Ob die eingebaute Wallet [z] bezahlen kann: Bitcoin, dasselbe Netz.
  bool walletKannZahlen(Zahlungsanfrage z) =>
      wallet != null && z.waehrung == Waehrung.bitcoin && z.testnetz == walletTestnetz;

  /// NUR FUER TESTS: statt die Wallet-App zu oeffnen. Liefert, ob eine App
  /// den Link genommen hat — false fuehrt zum Hinweis "keine Wallet". Null
  /// (immer ausser im Test): url_launcher (lib/oberflaeche/home/zahlung.dart).
  Future<bool> Function(Uri link)? walletAttrappe;

  Future<void> hefteAn(String chatId, String messageId, bool an) =>
      _versuche(() => core.hefteAn(chatId, messageId, an));

  /// "Noch einmal senden" an einer Nachricht, die nie ankam
  /// ([Message.nichtAngekommen]).
  ///
  /// EIN ANHANG GEHT NEU HINAUS, mit neuer Kennung: seine Stuecke hat das
  /// Lager nach denselben vierzehn Tagen geloescht. Die alte Blase
  /// verschwindet erst, wenn die neue da ist — sonst staende das Bild zweimal
  /// da, oder bei einem Fehler gar nicht mehr.
  Future<void> nochmalSenden(String chatId, Message m) async {
    if (m.kind != MessageKind.anhang) {
      await _versuche(() async => _echt?.sendeNochmal(chatId, m.id));
      return;
    }
    // DOPPELT GETIPPT: der zweite Lauf raeumte die entschluesselte Datei weg,
    // aus der der erste gerade liest — oder schickte sie noch einmal.
    if (!_nochmalUnterwegs.add(m.id)) return;
    try {
      await _anhangNochmal(chatId, m);
    } finally {
      _nochmalUnterwegs.remove(m.id);
    }
  }

  final _nochmalUnterwegs = <String>{};

  Future<void> _anhangNochmal(String chatId, Message m) async {
    final a = anhangZu(chatId, m.id);
    // Einmal-Ansichten und grosse Dateien behaelt die App nicht.
    // Und fehlt die Datei inzwischen, steht der Pfad noch da, der Stand aber
    // auf "weg".
    if (a == null || a.pfad == null || a.zustand == AnhangZustand.weg) {
      setzeFehler('relay.anhangFehlt');
      return;
    }
    final klar = await anhangAlsDatei(chatId, m.id);
    if (klar == null) {
      // Oder der Kern merkt es erst jetzt.
      if (anhangZu(chatId, m.id)?.zustand == AnhangZustand.weg) {
        setzeFehler('relay.anhangFehlt');
      }
      return;
    }
    final AnhangAusgang ausgang;
    try {
      ausgang = await anhangSenden(chatId, klar,
          name: a.name, groesse: a.groesse, weitergeleitet: m.weitergeleitet);
    } finally {
      await gibAnhangFrei(klar);
    }
    // AM ERGEBNIS UND NICHT AM VERLAUF: waehrend ein Upload laeuft, kann man
    // weiterschreiben. "Es gibt eine neue eigene Nachricht" stimmte dann auch,
    // wenn der Upload scheiterte — und die alte Datei waere fuer immer weg.
    if (ausgang == AnhangAusgang.gesendet) {
      await loescheFuerMich(chatId, m.id);
    }
  }
  Future<void> loescheFuerMich(String chatId, String messageId) =>
      _versuche(() => core.loescheFuerMich(chatId, messageId));

  /// Markierte Nachrichten ueber alle Unterhaltungen — fuer den Filter "★".
  List<Message> sterne = const [];

  Future<void> setzeStern(String chatId, String messageId, bool an) async {
    await _versuche(() => core.setzeStern(chatId, messageId, an));
    await ladeSterne();
  }

  Future<void> ladeSterne() async {
    final List<Message> neu;
    try {
      neu = await core.sterne();
    } on MessengerException {
      return; // inzwischen gesperrt oder geloescht
    }
    if (gesperrt) return;
    sterne = neu;
    notifyListeners();
  }

  /// Fuehrt eine Aenderung aus und zeigt ein Scheitern an, statt es zu
  /// verschlucken. Die Anzeige selbst zieht [_ladeNeu] nach, ausgeloest vom
  /// Kern — nicht diese Stelle.
  Future<bool> _versuche(Future<Object?> Function() tun) async {
    try {
      await tun();
      return true;
    } on BearbeitungNichtMoeglichException {
      letzterFehler = 'nichtMehrMoeglich';
      notifyListeners();
    } on MessageTooLargeException {
      letzterFehler = 'zuLang';
      notifyListeners();
    }
    return false;
  }

  // ═══════════════════════════════════════════════════ Ordnung und Suche

  // ═══════════════════════════════════════════════════════ Tipp-Anzeige

  /// Wer gerade tippt: Kontakt → wann die Meldung verfaellt.
  final Map<String, DateTime> _tipptBis = {};

  /// Eine Meldung "tippt" gilt so lange. Kommt keine neue, hat die Gegenstelle
  /// aufgehoert oder die Verbindung verloren — beides soll nicht als "tippt
  /// noch" stehen bleiben.
  static const Duration tippDauer = Duration(seconds: 8);

  bool tipptGerade(String chatId) {
    final bis = _tipptBis[chatId];
    return bis != null && DateTime.now().isBefore(bis);
  }

  void _nimmTippen(TippMeldung t) {
    if (t.tippt) {
      _tipptBis[t.chatId] = DateTime.now().add(tippDauer);
      // Nach Ablauf einmal neu zeichnen, damit die Anzeige verschwindet.
      Timer(tippDauer, notifyListeners);
    } else {
      _tipptBis.remove(t.chatId);
    }
    notifyListeners();
  }

  DateTime? _letzteTippMeldung;
  String? _tipptIn;

  /// Vom Eingabefeld bei jeder Aenderung gerufen. Gedrosselt: hoechstens eine
  /// Meldung alle [tippAbstand], und ein "aufgehoert", wenn das Feld leer wird.
  ///
  /// DIE DROSSEL IST KEIN KOMFORT. Jede Meldung rueckt den Ratchet weiter, und
  /// jede, die der Relay verwirft, hinterlaesst beim Empfaenger eine Luecke,
  /// die libsignal ueberspringen muss — das geht, aber nur begrenzt oft.
  static const Duration tippAbstand = Duration(seconds: 5);

  void eingabeGeaendert(String chatId, String text) {
    if (!einstellungen.tippAnzeige) return;
    final jetzt = DateTime.now();
    if (text.isEmpty) {
      if (_tipptIn == chatId) {
        _tipptIn = null;
        _letzteTippMeldung = null;
        unawaited(core.meldeTippen(chatId, false));
      }
      return;
    }
    if (_tipptIn == chatId &&
        _letzteTippMeldung != null &&
        jetzt.difference(_letzteTippMeldung!) < tippAbstand) {
      return;
    }
    _tipptIn = chatId;
    _letzteTippMeldung = jetzt;
    unawaited(core.meldeTippen(chatId, true));
  }

  /// Die Frist, die fuer das gilt, was man in [chatId] schreibt — dieselbe
  /// Rechnung wie im Kern (`_fristFuer`), fuer die Anzeige.
  Duration? fristFuer(String chatId) {
    final eigen = Gruppe.istGruppenId(chatId)
        ? gruppeZu(chatId)?.fristSekunden
        : kontakte.where((k) => k.id == chatId).firstOrNull?.fristSekunden;
    if (eigen == null) return istNotizen(chatId) ? null : einstellungen.messageLifetime;
    return eigen == 0 ? null : Duration(seconds: eigen);
  }

  /// Muss die Gegenstelle dieses Chats erst BitDM aktualisieren?
  ///
  /// Nur bei einem Kontakt; eine Gruppe und die Notizen haben keine eigene
  /// Gegenstelle. Der Kern setzt den Vermerk und meldet jeden Wechsel als
  /// [ContactEventType.needsUpdateChanged] — das laedt [kontakte] neu.
  bool brauchtNeuereApp(String chatId) =>
      kontakte.where((k) => k.id == chatId).firstOrNull?.brauchtNeuereApp ??
      false;

  Future<void> setzeChatFrist(String chatId, Duration? frist) async {
    await core.setzeChatFrist(chatId, frist);
    await _ladeKontakteNeu();
  }

  // ═════════════════════════════════════ Sicherung: Angebot und Erinnerung
  //
  // ZWEI KARTEN UEBER DER CHATLISTE, beide nur auf diesem Geraet und ohne
  // dass etwas hinausgeht. Bis Dezember 2026 lag die Sicherung allein in den
  // Einstellungen: wer mit den zwoelf Woertern wiederherstellte, fand das
  // Einspielen nicht, und wer nie sicherte, erfuhr erst beim verlorenen
  // Telefon, dass die Woerter allein den Verlauf nicht zurueckbringen
  // (Erstnutzer-Bewertung vom 20.12.2026).

  /// Nach dem Wiederherstellen mit den zwoelf Woertern: "Sicherung
  /// einspielen" anbieten — bis zum Einspielen, "Nicht jetzt" oder zur ersten
  /// eigenen Nachricht ([_haengeEigeneAn]), auch ueber einen Neustart hinweg
  /// ([AppPreferences.sicherungAngebot]). Die Einstellungen haben das
  /// Einspielen weiter.
  bool get sicherungAnbieten => einstellungen.sicherungAngebot;

  void sicherungAngebotWeg() {
    if (!sicherungAnbieten) return;
    // SOFORT WEG, gespeichert wird gleich danach: die Karte soll nicht stehen
    // bleiben, bis die Datenbank fertig ist.
    einstellungen = einstellungen.copyWith(sicherungAngebot: false);
    unawaited(_merkeEinstellung((e) => e));
    notifyListeners();
  }

  /// Ob die Erinnerung "seit einer Woche keine Sicherung" jetzt dran ist.
  ///
  /// NUR, WENN ES ETWAS ZU SICHERN GIBT: ein Kontakt (nicht die Notizen) oder
  /// eine Gruppe. Eine leere App an eine Sicherung zu erinnern, hiesse, um
  /// eine Datei ohne Inhalt zu bitten. Und nicht neben dem Angebot nach dem
  /// Wiederherstellen — dort geht es ums Einspielen, nicht ums Erstellen.
  bool get sicherungErinnerungFaellig {
    if (!hatIdentitaet || gesperrt || sicherungAnbieten) return false;
    final etwas = gruppen.isNotEmpty ||
        aktiveKontakte.any((k) => !istNotizen(k.id));
    return etwas && einstellungen.sicherungFaellig(DateTime.now().toUtc());
  }

  /// "Nicht jetzt" an der Erinnerung: bis zur naechsten Sicherung kommt sie
  /// nicht wieder (AppPreferences.sicherungErinnert).
  Future<void> sicherungErinnerungWeg() async {
    await _merkeEinstellung(
        (e) => e.copyWith(sicherungErinnert: DateTime.now().toUtc()));
    notifyListeners();
  }

  /// Eine Sicherung ist gespeichert: die Woche beginnt von vorn.
  Future<void> sicherungGemacht() async {
    await _merkeEinstellung(
        (e) => e.copyWith(sicherungSeit: DateTime.now().toUtc()));
    notifyListeners();
  }

  /// Beginnt die Woche, wenn sie noch nie begonnen hat — beim ersten Oeffnen
  /// mit dieser Fassung, nach dem Anlegen oder Wiederherstellen.
  Future<void> _sicherungZaehltAb() async {
    if (einstellungen.sicherungSeit != null) return;
    await _merkeEinstellung(
        (e) => e.copyWith(sicherungSeit: DateTime.now().toUtc()));
  }

  /// Welche Dateien in der letzten Sicherung fehlen, weil sie voll war.
  List<AnhangEintrag> get sicherungOhne => _echt?.sicherungOhne ?? const [];

  /// Erstellt die Sicherung und laesst den Nutzer einen Ort waehlen.
  /// Rueckgabe: wo sie liegt, oder null, wenn abgebrochen. Und ob sie dort
  /// nachweislich ganz ist (DateiWahl.speichereSicherung).
  Future<({String wo, bool geprueft})?> sichere({bool mitDateien = false}) async {
    final heute = DateTime.now();
    final name = 'bitdm-sicherung-'
        '${heute.year}-${heute.month.toString().padLeft(2, '0')}-'
        '${heute.day.toString().padLeft(2, '0')}.bitdm';
    // IM BROWSER ALS DOWNLOAD. Es gibt dort weder ein Zwischenverzeichnis
    // (path_provider hat keine Web-Umsetzung) noch den Speichern-Kanal. Und
    // gerade dort zaehlt die Sicherung: ohne App-Passwort ist die Identitaet
    // nach dem Neuladen weg, und der Verlauf kommt nur mit den zwoelf
    // Woertern UND einer Datenbank oder Sicherung zurueck.
    if (kIsWeb) {
      await browserDownload(await core.erstelleSicherung(mitDateien: mitDateien), name);
      await sicherungGemacht();
      return (wo: name, geprueft: true);
    }
    final tmp = await zwischenordner();
    final datei = File('${tmp.path}${pfadTrenner}$name');
    _sichert = true;
    try {
      // IM try: ist das Geraet voll, bliebe sonst eine halbe Kopie liegen und
      // machte es noch voller.
      await _schreibeSicherung(datei, mitDateien: mitDateien);
      final wo =
          await imSystemDialog(() => dateien.speichereSicherung(datei.path, name));
      if (wo != null) await sicherungGemacht();
      return wo;
    } finally {
      _sichert = false;
      // Die Kopie im Zwischenspeicher ist verschluesselt, aber sie hat dort
      // nichts verloren, sobald sie ihren Ort hat.
      try {
        await datei.delete();
      } catch (_) {}
    }
  }

  /// STUECK FUER STUECK auf die Platte: mit Dateien darin sind es bis zu
  /// 140 MB, und ein Handy hat die nicht mehrfach im Speicher uebrig.
  Future<void> _schreibeSicherung(File datei, {required bool mitDateien}) async {
    final echt = _echt;
    if (echt == null) {
      await datei.writeAsBytes(await core.erstelleSicherung(mitDateien: mitDateien),
          flush: true);
      return;
    }
    final z = await datei.open(mode: FileMode.writeOnly);
    try {
      await for (final s in echt.sicherungsStrom(mitDateien: mitDateien)) {
        await z.writeFrom(s);
      }
      await z.flush();
    } finally {
      await z.close();
    }
  }

  /// Der Name eines Chats fuer den Export: Gruppenname, Spitzname oder Kurz-ID.
  String exportTitel(String chatId) {
    final g = gruppeZu(chatId);
    if (g != null) return g.name;
    return exportAbsenderName(chatId);
  }

  /// Wer eine Nachricht geschrieben hat, fuer den Export: Spitzname, sonst die
  /// Kurz-ID (wie in der Gruppen-Blase).
  ///
  /// Der Name kommt aus [spitznameVon] — derselben Stelle wie in der
  /// Oberflaeche, damit Datei und App denselben Namen zeigen.
  String exportAbsenderName(String adresse) {
    final n = spitznameVon(adresse)?.trim();
    if (n != null && n.isNotEmpty) return n;
    return shortId(adresseFormatiert(adresse));
  }

  /// Schreibt den Chat [chatId] als Text- oder HTML-Datei und laesst den
  /// Nutzer den Ort waehlen (derselbe Weg wie die Sicherung).
  /// Rueckgabe: wo sie liegt, oder null, wenn abgebrochen.
  ///
  /// DIE DATEI IST NICHT VERSCHLUESSELT — die Oberflaeche sagt das vorher.
  /// Der Verlauf wird frisch aus dem Kern gelesen und nicht in [verlaeufe]
  /// abgelegt. Einmal-Ansichten kommen nicht hinein (siehe ChatExport).
  Future<String?> exportiereChat(String chatId,
      {required ChatExportTexte texte,
      required String sprache,
      bool html = false}) async {
    final alle = await core.getMessages(chatId, limit: 0x7fffffff);
    final karte = await core.getAnhaenge(chatId);
    final jetzt = DateTime.now();
    final nachrichten = ChatExport.auswahl(alle, karte, jetzt: jetzt);
    String absender(Message m) =>
        m.isMine ? texte.ich : exportAbsenderName(m.senderId);
    final inhalt = html
        ? ChatExport.alsHtml(
            nachrichten: nachrichten,
            absender: absender,
            texte: texte,
            exportiertAm: jetzt,
            sprache: sprache)
        : ChatExport.alsText(
            nachrichten: nachrichten,
            absender: absender,
            texte: texte,
            exportiertAm: jetzt);
    final name = ChatExport.dateiname(exportTitel(chatId), jetzt, html: html);
    final daten = Uint8List.fromList(utf8.encode(inhalt));
    // Im Browser als Download, wie die Sicherung.
    if (kIsWeb) {
      await browserDownload(daten, name);
      return name;
    }
    final tmp = await zwischenordner();
    final datei = File('${tmp.path}${pfadTrenner}$name');
    try {
      await datei.writeAsBytes(daten, flush: true);
      return await imSystemDialog(() => dateien.speichere(datei.path, name));
    } finally {
      // Die Kopie im Zwischenspeicher ist KLARTEXT und hat dort nichts verloren.
      try {
        await datei.delete();
      } catch (_) {}
    }
  }

  /// Ob gerade eine Sicherung eingespielt wird. Bei vielen Dateien dauert das;
  /// die Oberflaeche sagt es und sperrt solange ihre Knoepfe.
  bool sicherungLaeuftEin = false;

  /// Laesst eine Sicherung waehlen und spielt sie ein. Rueckgabe: wie viele
  /// Nachrichten dazukamen, oder null, wenn abgebrochen oder schon eine laeuft.
  Future<int?> spieleSicherungEin() async {
    if (sicherungLaeuftEin) return null;
    // Im Browser ueber ein <input type=file>; der Kanal bitdm/dateien fehlt
    // dort (browser_zugang_web.dart).
    if (kIsWeb) {
      final daten = await browserDateiLesen();
      if (daten == null) return null;
      return _spieleEin(() => core.spieleSicherungEin(daten));
    }
    final gewaehlt = await imSystemDialog(dateien.waehlen);
    if (gewaehlt == null) return null;
    try {
      if (!await wartBisOffen()) return null;
      final datei = gewaehlt.datei;
      final echt = _echt;
      return await _spieleEin(() async => echt == null
          ? core.spieleSicherungEin(await datei.readAsBytes())
          : echt.spieleSicherungAus(datei.openRead, await datei.length()));
    } finally {
      await dateien.gibFrei(gewaehlt.zettel);
    }
  }

  Future<int?> _spieleEin(Future<int> Function() lauf) async {
    // Zwei Dateiwahlen koennen zugleich offen gewesen sein.
    if (sicherungLaeuftEin) return null;
    sicherungLaeuftEin = true;
    notifyListeners();
    try {
      final n = await lauf();
      // Die Sicherung bringt auch Einstellungen, Listen und Blockierungen mit.
      // VOR allem, was selbst eine Einstellung schreibt: das ueberschriebe sie
      // mit dem Stand von vorher.
      einstellungen = await core.getPreferences();
      await _wendeSchutzAn();
      await _ladeVerteiler();
      await _ladeBlockierte();
      sterne = await core.sterne();
      sicherungAngebotWeg();
      await _ladeKontakteNeu();
      // Eingespieltes zaehlt nicht als ungelesen (chat_repository.dart).
      ungelesen = await core.ungelesenJeChat();
      for (final id in verlaeufe.keys.toList()) {
        await _ladeNeu(id);
      }
      return n;
    } on SicherungPasstNichtException {
      letzterFehler = 'sicherungPasstNicht';
      return null;
    } finally {
      sicherungLaeuftEin = false;
      notifyListeners();
    }
  }

  /// Oeffnet die Notizen (legt sie beim ersten Mal an) und gibt ihre
  /// Kennung zurueck.
  Future<String> notizenOeffnen() async {
    final id = await core.oeffneNotizen();
    await _ladeKontakteNeu();
    return id;
  }

  bool istNotizen(String id) => id == meineAdresse;

  /// Ob dieses Geraet Sprachnachrichten aufnehmen kann: Android, iPhone, Mac.
  bool spracheMoeglich = false;

  Future<void> pruefeSprache() async {
    spracheMoeglich = await Sprache.verfuegbar();
    notifyListeners();
  }

  /// Schickt eine fertige Aufnahme als Anhang.
  ///
  /// IST SIE DRAUSSEN, GEHT DIE AUFNAHME WEG. Sie liegt unverschluesselt im
  /// Speicher der App; der Kern legt sich fuer den eigenen Verlauf eine eigene
  /// Kopie an (bei einer Einmal-Ansicht gerade nicht) und liest die Quelle
  /// nur, solange `sendeAnhang` laeuft — spaetere Wiederholungen schicken nur
  /// die Anleitung, nicht die Datei (real_messenger_core.dart, `sendeAnhang`).
  ///
  /// GING SIE NICHT HINAUS, BLEIBT SIE (seit 22.12.2026). Bis dahin loeschte
  /// diese Stelle sie auch dann: drei Minuten gesprochen, kurz kein Netz, und
  /// alles war weg — die Meldung dazu hiess "versuch es noch einmal". Siehe
  /// [offeneVersande].
  Future<void> sendeSprachnachricht(String chatId, Aufnahme a, {bool einmal = false}) async {
    await versende(OffenerVersand.aufnahme(chatId, a, einmal: einmal));
  }

  /// Eine Einmal-Ansicht wurde angesehen — die Datei geht, die Blase bleibt.
  ///
  /// AUCH WENN INZWISCHEN GESPERRT WURDE. Dann ist der Kern zu; die Datei
  /// selbst ([pfad]) geht trotzdem sofort, und der Eintrag wird nach dem
  /// naechsten Entsperren nachgeholt ([_holeEinmalNach]).
  Future<void> verbraucheEinmal(String chatId, String messageId, {String? pfad}) async {
    try {
      if (gesperrt) throw StateError('gesperrt');
      await core.verbraucheEinmal(chatId, messageId);
      anhaenge[chatId] = await core.getAnhaenge(chatId);
      notifyListeners();
    } catch (_) {
      _einmalNachholen.add((chatId, messageId));
      if (pfad != null) {
        try {
          await File(pfad).delete();
        } catch (_) {}
      }
    }
  }

  /// Einmal-Ansichten, die angesehen wurden, waehrend der Kern zu war.
  final Set<(String, String)> _einmalNachholen = {};

  Future<void> _holeEinmalNach() async {
    for (final (chat, id) in _einmalNachholen.toList()) {
      try {
        await core.verbraucheEinmal(chat, id);
        _einmalNachholen.remove((chat, id));
        if (anhaenge.containsKey(chat)) anhaenge[chat] = await core.getAnhaenge(chat);
      } catch (_) {
        // Beim naechsten Entsperren wieder.
      }
    }
  }

  Future<void> setzeOrdnung(String chatId,
      {bool? angeheftet, bool? archiviert, bool? stumm}) async {
    await core.setzeOrdnung(chatId,
        angeheftet: angeheftet, archiviert: archiviert, stumm: stumm);
    await _ladeKontakteNeu();
  }

  /// Der Spitzname, den der Mensch [adresse] gegeben hat, oder null.
  ///
  /// Nur auf diesem Geraet (siehe core/spitzname.dart). Nie in Text, der
  /// hinausgeht — Erwaehnungen bleiben bei der Kurz-ID ([erwaehnungVon]).
  ///
  /// AUCH FUER GRUPPENMITGLIEDER, DIE KEIN KONTAKT SIND (seit 22.12.2026):
  /// ihr Name liegt in einer eigenen Liste ([GruppenExtra.namen]).
  String? spitznameVon(String adresse) =>
      kontakte.where((k) => k.id == adresse).firstOrNull?.displayName ??
      gruppenExtra.namen[adresse];

  /// Setzt den Spitznamen, oder nimmt ihn weg ([name] null oder leer).
  ///
  /// Steht fuer die Adresse schon ein Mitgliedsname da, geht der mit: sonst
  /// kaeme nach "Name loeschen" der alte wieder zum Vorschein.
  Future<void> setzeSpitzname(String adresse, String? name) async {
    // Ohne Kontakt nur fuer jemanden aus einer Gruppe. Gibt es keine, war es
    // ein Kontakt, der inzwischen weg ist — dann sagt es der Kern wie bisher.
    final ausGruppe =
        !kontakte.any((k) => k.id == adresse) && gruppen.isNotEmpty;
    if (!ausGruppe) await core.setzeSpitzname(adresse, name);
    if (ausGruppe || gruppenExtra.namen.containsKey(adresse)) {
      await core.setzeMitgliedsName(adresse, name);
    }
    await _ladeKontakteNeu();
  }

  /// Was die letzte Suche gefunden hat. Leer, solange nicht gesucht wird.
  List<Message> suchTreffer = const [];
  String suchText = '';

  Future<void> suche(String text) async {
    suchText = text;
    final treffer =
        text.trim().isEmpty ? const <Message>[] : await core.suche(text);
    // Eine langsamere, aeltere Suche darf die Treffer einer neueren nicht
    // ueberschreiben, wenn jemand schnell weitertippt. Bis Dezember 2026
    // stand die Zuweisung VOR dieser Zeile, und genau das geschah.
    if (suchText != text) return;
    suchTreffer = treffer;
    notifyListeners();
  }

  Timer? _sucheNach;

  /// Es kam etwas, waehrend gesucht wird: noch einmal nachsehen. Bis 22.12.2026
  /// blieb "Nichts gefunden" stehen, obwohl der Treffer laengst da war.
  ///
  /// GEBUENDELT: beim Nachholen kommen hundert Nachrichten auf einmal, und jede
  /// Suche geht durch die Datenbank.
  void _sucheAuffrischen() {
    if (suchText.trim().isEmpty || (_sucheNach?.isActive ?? false)) return;
    _sucheNach = Timer(const Duration(milliseconds: 300), () {
      if (suchText.trim().isNotEmpty && !gesperrt) unawaited(suche(suchText));
    });
  }

  // ══════════════════════════════════════════════════════════════════ Anhaenge

  /// chatId → messageId → Eintrag.
  final Map<String, Map<String, AnhangEintrag>> anhaenge = {};

  /// Was gerade laeuft, nach Nachrichtenkennung. Leer, sobald es fertig ist.
  final Map<String, AnhangFortschritt> fortschritt = {};

  AnhangEintrag? anhangZu(String chatId, String messageId) =>
      anhaenge[chatId]?[messageId];

  // ─────────────────────────────────────── Anhaenge lesen (seit 25.09.2026)
  //
  // Die Dateien unter anhaenge/ sind verschluesselt (core/anhang/
  // ruhe_datei.dart). [AnhangEintrag.pfad] taugt deshalb nicht mehr zum
  // Anzeigen — alles, was den Inhalt braucht, geht ueber die Methoden hier:
  //   * Vorschaubilder und Vollbild bis [vorschauGrenze]: im Speicher,
  //     ohne Datei ([anhangVorschau], [anhangBytes]);
  //   * alles andere: eine kurzlebige Klartextdatei ([anhangAlsDatei]), die
  //     der Aufrufer mit [gibAnhangFrei] zurueckgibt.

  /// Bis zu dieser Groesse werden Bilder im Speicher entschluesselt.
  static const int vorschauGrenze = 20 * 1024 * 1024;

  /// Dasselbe fuer eine Einmal-Ansicht. HOEHER, weil sie nur so verbraucht
  /// werden kann, bevor sie zu sehen ist — und weil sie genau einmal und
  /// allein im Speicher liegt.
  static const int einmalGrenze = 64 * 1024 * 1024;

  /// Wie viel entschluesselte Vorschau hoechstens im Speicher bleibt.
  static const int _vorschauSpeicher = 64 * 1024 * 1024;

  /// Die Vorschaubilder, aelteste zuerst (Dart-Maps behalten die
  /// Einfuegereihenfolge — das ist die LRU-Liste). Es liegt die ZUKUNFT
  /// darin und nicht die Bytes: ein FutureBuilder, der beim naechsten Aufbau
  /// dieselbe Zukunft bekommt, faengt nicht von vorne an und flackert nicht.
  final Map<String, Future<Uint8List?>> _vorschau = {};
  final Map<String, int> _vorschauBytes = {};
  static final Future<Uint8List?> _keineVorschau = Future.value(null);

  /// Klartextdateien, die an eine andere App gingen ("Oeffnen"), nach
  /// Unterhaltung und Nachricht.
  ///
  /// JE ANHANG EINE. Bis 22.12.2026 legte jeder Druck auf "Oeffnen" eine
  /// weitere entschluesselte Kopie daneben; am Rechner, wo BitDM dabei im
  /// Vordergrund bleibt, sammelten sie sich bis zum Sperren an.
  final Map<(String, String), File> _extern = {};

  /// Das Bild eines geholten Anhangs, entschluesselt im Speicher — oder null
  /// (zu gross, unlesbar, gesperrt). Fuer die Vorschau in der Blase.
  ///
  /// Gibt fuer denselben Anhang dieselbe Zukunft zurueck, solange sie im
  /// Speicher liegt. Beim Sperren und Loeschen ist alles weg.
  Future<Uint8List?> anhangVorschau(String chatId, AnhangEintrag a) {
    if (a.pfad == null || a.einmal || a.groesse > vorschauGrenze) {
      return _keineVorschau;
    }
    final schluessel = '$chatId|${a.senderId}|${a.messageId}|${a.pfad}';
    final da = _vorschau.remove(schluessel);
    if (da != null) {
      _vorschau[schluessel] = da; // wieder ans Ende: zuletzt benutzt
      return da;
    }
    final neu = _ladeVorschau(schluessel, chatId, a.messageId);
    _vorschau[schluessel] = neu;
    return neu;
  }

  Future<Uint8List?> _ladeVorschau(String schluessel, String chatId, String messageId) async {
    try {
      final b = await core.anhangInhalt(chatId, messageId, grenze: vorschauGrenze);
      // Inzwischen gesperrt (Liste geleert) oder verdraengt: nicht merken.
      if (_vorschau.containsKey(schluessel)) {
        _vorschauBytes[schluessel] = b.length;
        _kuerzeVorschau(schluessel);
      }
      return b;
    } catch (_) {
      // Bleibt als "keine Vorschau" gemerkt — sonst versuchte es jeder
      // Neuaufbau der Liste noch einmal.
      return null;
    }
  }

  void _kuerzeVorschau(String behalte) {
    var summe = _vorschauBytes.values.fold<int>(0, (a, b) => a + b);
    for (final k in _vorschau.keys.toList()) {
      if (summe <= _vorschauSpeicher) break;
      if (k == behalte) continue;
      _vorschau.remove(k);
      summe -= _vorschauBytes.remove(k) ?? 0;
    }
  }

  void _vergissVorschau() {
    _vorschau.clear();
    _vorschauBytes.clear();
  }

  /// Der Inhalt eines Anhangs im Speicher, OHNE ihn zu merken — fuer die
  /// Einmal-Ansicht, deren Bytes nach dem Ansehen nirgends bleiben sollen.
  Future<Uint8List?> anhangBytes(String chatId, String messageId,
      {int grenze = vorschauGrenze}) async {
    try {
      return await core.anhangInhalt(chatId, messageId, grenze: grenze);
    } catch (_) {
      return null;
    }
  }

  /// Der Klartext eines Anhangs als kurzlebige Datei, oder null (dann steht
  /// der Grund in [letzterFehler]). Zurueckgeben mit [gibAnhangFrei].
  Future<File?> anhangAlsDatei(String chatId, String messageId) async {
    try {
      return await core.entschluesselterAnhang(chatId, messageId);
    } catch (e) {
      await _meldeUnlesbar(e, chatId);
      return null;
    }
  }

  /// Sagt, warum sich ein geholter Anhang nicht entschluesseln liess.
  Future<void> _meldeUnlesbar(Object e, String chatId) async {
    switch (e) {
      case AnhangFehltException():
        // Der Kern hat den Zustand schon berichtigt — neu laden, damit die
        // Blase "holen" bzw. "nicht mehr da" zeigt statt eines toten "Oeffnen".
        _setzeAnhangFehler('anhangFehlt', chatId);
        anhaenge[chatId] = await core.getAnhaenge(chatId);
      case AnhangSpeicherKlemmt():
        _setzeAnhangFehler('anhangKlemmt', chatId);
      default:
        _setzeAnhangFehler('anhangUnlesbar', chatId);
        _merkeTechnisch(e);
    }
    notifyListeners();
  }

  /// Loescht eine Klartextdatei aus [anhangAlsDatei]. Wirft nie.
  Future<void> gibAnhangFrei(File datei) async {
    try {
      await core.gibAnhangFrei(datei);
    } catch (_) {
      // Spaetestens beim Sperren oder naechsten Start weg.
    }
  }

  /// Reicht einen Anhang an die App des Systems weiter, die ihn oeffnen kann.
  ///
  /// Rueckgabe: ob eine App ihn nahm; null, wenn er sich nicht entschluesseln
  /// liess.
  ///
  /// DIE KLARTEXTKOPIE BLEIBT DANN LIEGEN — die andere App liest sie ueber
  /// den FileProvider, womoeglich erst nach einer Weile, und wann sie fertig
  /// ist, sagt sie nicht. Weg ist sie, sobald BitDM wieder in den
  /// Vordergrund kommt ([vordergrund]: wer zurueck ist, hat fertig
  /// angesehen), spaetestens beim Sperren oder beim naechsten Start.
  Future<bool?> anhangOeffnen(AnhangEintrag a) =>
      _anExterne(a, (pfad) => dateien.oeffne(pfad, name: a.name));

  Future<bool?> _anExterne(
      AnhangEintrag a, Future<bool> Function(String pfad) reiche) async {
    vergissAnhangFehler();
    final schluessel = (a.chatId, a.messageId);
    final schonDa = _extern[schluessel];
    final klar = schonDa != null && await schonDa.exists()
        ? schonDa
        : await anhangAlsDatei(a.chatId, a.messageId);
    if (klar == null) return null;
    final ging = await reiche(klar.path);
    if (ging && !dateien.eigeneKopie) {
      _extern[schluessel] = klar;
    } else {
      _extern.remove(schluessel);
      await gibAnhangFrei(klar);
    }
    return ging;
  }

  /// Legt eine entschluesselte Kopie dort ab, wo der Nutzer es waehlt.
  /// Rueckgabe: wo sie liegt; null, wenn abgebrochen wurde oder es nicht ging
  /// (dann steht der Grund in [letzterFehler]).
  ///
  /// DIE KOPIE IST NICHT MEHR VERSCHLUESSELT — die Oberflaeche sagt das
  /// vorher. Nie bei einer Einmal-Ansicht.
  Future<String?> anhangSpeichern(AnhangEintrag a) async {
    if (a.einmal) return null;
    vergissAnhangFehler();
    if (dateien.nimmtStuecke) {
      try {
        return await imSystemDialog(() => dateien.speichereStuecke(
            core.anhangStuecke(a.chatId, a.messageId), a.name));
      } catch (e) {
        await _meldeUnlesbar(e, a.chatId);
        return null;
      }
    }
    final klar = await anhangAlsDatei(a.chatId, a.messageId);
    if (klar == null) return null;
    try {
      return await imSystemDialog(() => dateien.speichereAnhang(klar.path, a.name));
    } catch (e) {
      _setzeAnhangFehler(_keinPlatz(e) ? 'anhangKeinPlatz' : 'speichernFehler', a.chatId);
      _merkeTechnisch(e);
      notifyListeners();
      return null;
    } finally {
      await gibAnhangFrei(klar);
    }
  }

  /// Reicht eine entschluesselte Kopie ueber das Teilen-Menue des Systems
  /// weiter. Sie bleibt so lange liegen wie bei [anhangOeffnen]. Null, wenn
  /// es nicht ging und der Grund in [letzterFehler] steht.
  Future<bool?> anhangTeilen(AnhangEintrag a) async {
    if (a.einmal) return false;
    if (!dateien.nimmtStuecke) {
      return _anExterne(a, (pfad) => dateien.teile(pfad, name: a.name));
    }
    vergissAnhangFehler();
    try {
      return await dateien.teileStuecke((a.chatId, a.messageId),
          () => core.anhangStuecke(a.chatId, a.messageId), a.name);
    } on NochmalTippen {
      _setzeAnhangFehler('teilenNochmal', a.chatId);
      notifyListeners();
    } catch (e) {
      await _meldeUnlesbar(e, a.chatId);
    }
    return null;
  }

  /// Wie lang eine geholte Sprachnachricht ist, oder null (nicht zu lesen).
  /// Dieselbe Zukunft fuer dieselbe Nachricht, wie bei [anhangVorschau].
  Future<Duration?> sprachDauer(AnhangEintrag a) =>
      _sprachDauer[(a.chatId, a.messageId)] ??=
          anhangBytes(a.chatId, a.messageId, grenze: autoHolGrenze)
              .then((b) => b == null ? null : m4aDauer(b));

  final Map<(String, String), Future<Duration?>> _sprachDauer = {};

  /// Der eine Spieler fuer Sprachnachrichten.
  final SprachSpieler spieler = SprachSpieler();

  Future<void> _gibExterneFrei() async {
    final alle = _extern.values.toList();
    _extern.clear();
    for (final f in alle) {
      await gibAnhangFrei(f);
    }
  }

  /// Schickt eine Datei.
  ///
  /// Laeuft bei drei Gigabyte minutenlang. Der Verlauf bekommt die Nachricht
  /// erst, wenn alles oben ist — bis dahin traegt [fortschritt] den Stand
  /// unter [schwebendeKennung].
  ///
  /// Rueckgabe: wie es ausging ([AnhangAusgang]). Wer es nicht braucht,
  /// uebergeht sie — die Meldung fuer den Nutzer steht ohnehin in
  /// [letzterFehler].
  Future<AnhangAusgang> anhangSenden(String chatId, File datei,
      {String? name,
      int? groesse,
      bool einmal = false,
      bool weitergeleitet = false}) async {
    // DIE GROESSE ZUERST, vor jeder Rueckfrage und vor der Karte. Sonst
    // fragte die App bei einem zu grossen Video erst, ob es ohne Bereinigung
    // hinaus soll, und sagte danach "zu gross". Und VOR der Pruefung, ob
    // schon etwas hinausgeht: zwischen ihr und dem Belegen darf nichts
    // warten, sonst kommen zwei zugleich durch.
    int? vorab;
    try {
      vorab = groesse ?? await datei.length();
    } catch (_) {
      vorab = null;
    }
    if (schwebendeKennung != null) {
      // EINER NACH DEM ANDEREN. Zwei gleichzeitige Uploads teilen sich die
      // Leitung, verdoppeln den Speicherbedarf und machen den Fortschritt
      // unlesbar. Der Nutzer merkt davon nur, dass der Knopf wartet.
      _setzeAnhangFehler('anhangLaeuft', chatId);
      notifyListeners();
      return AnhangAusgang.fehler;
    }
    // EIN NEUER VERSUCH, EIN NEUER STAND: die Meldung vom letzten Mal blieb
    // sonst stehen, auch wenn es jetzt klappt (Testlauf vom 22.12.2026).
    vergissAnhangFehler();
    // Hochgeladen waere sie, aber die Nachricht dazu ginge nicht hinaus.
    if (speicherKlemmt) {
      _setzeAnhangFehler('speicherVoll', chatId);
      notifyListeners();
      return AnhangAusgang.fehler;
    }
    if (vorab != null && vorab > anhangHoechstGroesse) {
      _setzeAnhangFehler(
          'anhangZuGross:$vorab:$anhangHoechstGroesse', chatId);
      notifyListeners();
      return AnhangAusgang.fehler;
    }
    // LEER IST NICHT ZU GROSS. Eine Datei mit 0 Byte lehnte erst der Versand
    // ab, mit derselben Ausnahme wie eine riesige — und dazusteht, sie sei zu
    // gross, wenn sie gar nichts enthaelt, versteht niemand.
    if (vorab == 0) {
      _setzeAnhangFehler('anhangLeer', chatId);
      notifyListeners();
      return AnhangAusgang.fehler;
    }
    schwebendeKennung = '${DateTime.now().microsecondsSinceEpoch}';
    schwebenderName = name ?? datei.uri.pathSegments.last;
    schwebenderChat = chatId;
    _anhangAbgebrochen = false;
    notifyListeners();
    File? bereinigt;
    try {
      // METADATEN RAUS, bevor irgendetwas das Geraet verlaesst: GPS, Kamera,
      // Aufnahmezeit, Kommentare (siehe core/anhang/metadaten.dart). Der
      // Kern bekommt die bereinigte Kopie und einen neutralen Namen.
      //
      // Eine Sprachnachricht behaelt ihren Namen: an ihm erkennt der
      // Empfaenger, dass er einen Abspielknopf zeigen soll (sprache.dart).
      final sprache = name != null && sprachName.hasMatch(name);
      final pruefung = await _ohneMetadaten(datei);
      if (pruefung.datei != null) {
        bereinigt = pruefung.datei;
        datei = pruefung.datei!;
        groesse = await datei.length();
      }
      if (pruefung.name != null && !sprache) {
        // IMMER UNTER NEUTRALEM NAMEN, sobald es ein Bild oder Video ist —
        // auch wenn nichts zu entfernen war. "PXL_20260925_123456.jpg"
        // verraet Telefon und Sekunde der Aufnahme ohne ein einziges Byte
        // EXIF.
        name = pruefung.name;
        schwebenderName = name;
      }
      // NICHT STILL WEITER, WENN DIE METADATEN BLEIBEN. Vorher ging eine
      // Datei, die sich nicht bereinigen liess, einfach so hinaus — mit Ort
      // und Kamera. Jetzt entscheidet der Nutzer, und ohne Rueckfrage (etwa
      // ohne Oberflaeche) geht sie gar nicht.
      final warnung = pruefung.warnung;
      if (warnung != null && !sprache) {
        final frage = frageOhneBereinigung;
        final trotzdem = frage != null && await frage(warnung);
        if (!trotzdem) {
          if (frage == null) {
            _setzeAnhangFehler('metaNichtEntfernt', chatId);
            return AnhangAusgang.fehler;
          }
          return AnhangAusgang.abgelehnt;
        }
      }
      if (_anhangAbgebrochen) return AnhangAusgang.abgebrochen;
      final m = await core.sendeAnhang(chatId, datei,
          name: name,
          groesse: groesse,
          einmal: einmal,
          weitergeleitet: weitergeleitet);
      // EINE NEUE LISTE, KEIN `.add`: dieselbe Falle wie in [senden] — die
      // Liste kommt vom Kern, und ob sie wachsen darf, entscheidet er. Der
      // Entwurfskern gibt eine unveraenderliche zurueck; das `.add` warf dort,
      // und der Anhang stand als "Fehler" da, obwohl er verschickt war
      // (gefunden am 25.09.2026 beim Test der Sprachnachrichten).
      _haengeEigeneAn(chatId, m);
      anhaenge[chatId] = await core.getAnhaenge(chatId);
      return AnhangAusgang.gesendet;
    } on AnhangAbgebrochen {
      // Gewollt. Nichts zu melden.
      return AnhangAusgang.abgebrochen;
    } on AnhangZuGross catch (e) {
      _setzeAnhangFehler('anhangZuGross:${e.groesse}:${e.grenze}', chatId);
      return AnhangAusgang.fehler;
    } on AnhangLeer {
      _setzeAnhangFehler('anhangLeer', chatId);
      return AnhangAusgang.fehler;
    } on LagerVoll {
      _setzeAnhangFehler('lagerVoll', chatId);
      return AnhangAusgang.fehler;
    } catch (e) {
      // DIE DATEI SELBST, nicht das Netz: verschoben, geloescht, ohne
      // Leserecht, oder sie aendert sich gerade. "Pruef die Verbindung"
      // schickte den Nutzer an die falsche Stelle.
      //
      // KEIN StateError HIER: den wirft dart:io, wenn die Leitung zum Relay
      // gerade zu ist. Er galt als "Datei nicht lesbar", und damit war die
      // Datei weg statt aufgehoben ([_nurDieseDatei]).
      final datei = e is FileSystemException || e is AnhangGeaendert;
      _setzeAnhangFehler(
          _keinPlatz(e)
              ? 'anhangKeinPlatz'
              : datei
                  ? 'anhangDatei'
                  : _anhangFehler(e),
          chatId);
      _merkeTechnisch(e);
      return AnhangAusgang.fehler;
    } finally {
      // Die bereinigte Kopie hat ihren Zweck erfuellt — der Kern hat sie
      // gelesen und verschluesselt.
      if (bereinigt != null) {
        try {
          await bereinigt.delete();
        } catch (_) {}
      }
      fortschritt.remove(schwebendeKennung);
      final kern = _schwebenderKern;
      if (kern != null) fortschritt.remove(kern);
      _schwebenderKern = null;
      schwebendeKennung = null;
      schwebenderName = null;
      schwebenderChat = null;
      notifyListeners();
      _naechsterVersand();
    }
  }

  // ─────────────────────────────────── Was noch nicht hinaus ist

  /// Anhaenge, die noch nicht hinaus sind: der Versand scheiterte, wurde
  /// abgebrochen, wartet auf einen anderen — oder BitDM verschwand mitten in
  /// einer Aufnahme. Je Eintrag eine Karte ueber der Schreibzeile.
  ///
  /// NUR SOLANGE ENTSPERRT, siehe offener_versand.dart.
  List<OffenerVersand> offeneVersande = const [];

  /// Ein Versand ueber [versende] oder [amStueck] ist unterwegs (auch
  /// zwischen zwei Fotos).
  bool _versandLaeuft = false;

  /// Ob gerade nichts hinausgeht, auch nicht zwischen zwei Fotos.
  bool get versandFrei =>
      !_versandLaeuft && schwebendeKennung == null && stapel == null;

  /// Fuer mehrere Anhaenge hintereinander, die nicht ueber [versende] gehen
  /// (Geteiltes, home/teilen.dart). Was sich inzwischen anstellt, wartet bis
  /// zum Ende: sonst ginge es zwischen zwei Bildern los, und das naechste
  /// bekaeme "Es geht schon eine Datei hinaus". Laeuft schon etwas,
  /// geschieht nichts.
  Future<void> amStueck(Future<void> Function() tu) async {
    if (!versandFrei) return;
    _versandLaeuft = true;
    try {
      await tu();
    } finally {
      _versandLaeuft = false;
      notifyListeners();
      _naechsterVersand();
    }
  }

  /// Schickt [v] los, oder stellt es an, wenn gerade etwas anderes
  /// hinausgeht. Was nicht hinausgeht, bleibt in [offeneVersande].
  ///
  /// ANSTELLEN STATT ABLEHNEN (seit 22.12.2026): bis dahin war in jeder
  /// Unterhaltung das Plus gesperrt, solange irgendwo etwas hochlud, und eine
  /// Aufnahme in dieser Zeit ging verloren.
  ///
  /// Rueckgabe: `offen`, wenn (noch) etwas aussteht; die Unterschrift haengt
  /// dann an der Karte.
  Future<({int gesendet, bool unterschriftGesendet, bool offen})> versende(
      OffenerVersand v) async {
    offeneVersande = [
      for (final o in offeneVersande)
        if (!identical(o, v)) o
    ];
    if (!versandFrei) {
      v.wartet = true;
      await hebeAuf(v);
      return (gesendet: 0, unterschriftGesendet: false, offen: true);
    }
    v.wartet = false;
    _versandLaeuft = true;
    final geleert = _versandGeleert[v.chatId];
    var r = (gesendet: 0, unterschriftGesendet: false);
    var rest = v.dateien;
    try {
      if (v.dateien.length == 1 && v.unterschrift.trim().isEmpty) {
        final b = v.dateien.single;
        final aus = await anhangSenden(v.chatId, b.datei,
            name: v.istAufnahme ? sprachDateiname(DateTime.now()) : b.name,
            groesse: b.groesse < 0 ? null : b.groesse,
            einmal: v.einmal,
            weitergeleitet: v.weitergeleitet);
        if (aus == AnhangAusgang.gesendet) {
          r = (gesendet: 1, unterschriftGesendet: false);
          rest = const [];
        } else if (aus == AnhangAusgang.abgelehnt) {
          rest = const [];
        } else if (aus == AnhangAusgang.fehler) {
          // Eine Datei, die an sich nicht taugt, taugt auch beim zweiten Mal
          // nicht. EINE AUFNAHME ABER BLEIBT IMMER, solange es sie gibt: sie
          // laesst sich nicht noch einmal auswaehlen.
          final taugt = v.istAufnahme
              ? letzterFehler != 'anhangLeer' && await b.datei.exists()
              : !_nurDieseDatei(letzterFehler ?? '');
          if (!taugt) rest = const [];
        }
      } else {
        r = await bilderSenden(v.chatId, v.dateien, unterschrift: v.unterschrift);
        rest = _stapelRest;
      }
    } finally {
      _versandLaeuft = false;
    }
    // Der Chat wurde geleert, waehrend es lief ([leereChat]).
    if (_versandGeleert[v.chatId] != geleert) rest = const [];
    if (rest.isEmpty) {
      await v.gibFrei();
      notifyListeners();
    } else {
      await hebeAuf(v.mit(rest,
          unterschrift: r.unterschriftGesendet ? '' : v.unterschrift));
    }
    _naechsterVersand();
    return (
      gesendet: r.gesendet,
      unterschriftGesendet: r.unterschriftGesendet,
      offen: rest.isNotEmpty,
    );
  }

  /// Legt [v] zu [offeneVersande] — oder gibt es her, wenn inzwischen
  /// gesperrt ist oder es die Unterhaltung nicht mehr gibt.
  Future<void> hebeAuf(OffenerVersand v) async {
    final chatWeg = _entfernteChats.contains(v.chatId) &&
        !kontakte.any((k) => k.id == v.chatId);
    if (gesperrt || !hatIdentitaet || _entsorgt || chatWeg) {
      await v.gibFrei();
      return;
    }
    offeneVersande = [...offeneVersande, v];
    notifyListeners();
  }

  /// "Verwerfen" auf der Karte.
  Future<void> verwirfVersand(OffenerVersand v) async {
    offeneVersande = [
      for (final o in offeneVersande)
        if (!identical(o, v)) o
    ];
    vergissAnhangFehler();
    notifyListeners();
    await v.gibFrei();
  }

  /// Unterhaltungen, die seit dem Start entfernt oder blockiert wurden. Kommt
  /// der Kontakt wieder, zaehlt [kontakte] (siehe [hebeAuf]).
  final _entfernteChats = <String>{};

  /// Den Kontakt gibt es nicht mehr: was noch an ihn hinausgehen sollte, geht
  /// auch. Die Karte faende niemand mehr, und eine Aufnahme laege
  /// unverschluesselt da. Was gerade hochlaedt, bricht ab; [hebeAuf] gibt es
  /// dann her.
  void _verwirfVersandeVon(String chatId) {
    kontakte = [
      for (final k in kontakte)
        if (k.id != chatId) k
    ];
    _entfernteChats.add(chatId);
    _gibVersandeHer(chatId);
  }

  /// Wie oft ein Chat geleert wurde: aendert sich das waehrend eines Versands,
  /// kommt sein Rest nicht zurueck auf die Karte ([versende]).
  final _versandGeleert = <String, int>{};

  /// Was an [chatId] noch hinausgehen sollte, geht weg; was gerade hochlaedt,
  /// bricht ab.
  void _gibVersandeHer(String chatId) {
    final weg = [
      for (final v in offeneVersande)
        if (v.chatId == chatId) v
    ];
    offeneVersande = [
      for (final v in offeneVersande)
        if (v.chatId != chatId) v
    ];
    for (final v in weg) {
      unawaited(v.gibFrei());
    }
    if (schwebenderChat == chatId) unawaited(brichAnhangAb());
  }

  void _verwirfAlleVersande() {
    final alle = offeneVersande;
    offeneVersande = const [];
    for (final v in alle) {
      unawaited(v.gibFrei());
    }
  }

  /// Der naechste, der nur auf einen anderen gewartet hat.
  void _naechsterVersand() {
    if (!versandFrei || gesperrt || _entsorgt) return;
    for (final v in offeneVersande) {
      if (v.wartet) {
        unawaited(_ausDerReihe(v));
        return;
      }
    }
    // Der letzte ist draussen, und BitDM liegt noch weg ([_trenneImTakt]).
    if (!_leitungBleibt && _blickLauf == null) unawaited(_trenneImTakt());
  }

  /// EIN ERFOLG DAHINTER LOESCHT DEN FEHLER DAVOR NICHT. Ein neuer Versuch
  /// raeumt die alte Meldung weg ([anhangSenden]) — hier hat ihn aber niemand
  /// angestossen: der naechste geht im selben Augenblick los, in dem der
  /// vorige scheitert, und die Meldung waere nie zu sehen gewesen.
  Future<void> _ausDerReihe(OffenerVersand v) async {
    final fehler = letzterFehler;
    final wo = _fehlerChat;
    final namen = nichtGesendet;
    await versende(v);
    if (_entsorgt || letzterFehler != null || !istAnhangFehler(fehler)) return;
    letzterFehler = fehler;
    _fehlerChat = wo;
    _fehlerGesehen = wo == null || offeneUnterhaltung == wo;
    nichtGesendet = namen;
    notifyListeners();
  }

  /// Die Kennung, unter der der Kern den laufenden Versand meldet — sobald
  /// der erste Fortschritt da ist. Siehe den Strom in [_hoereZu].
  String? _schwebenderKern;

  /// Der Nutzer hat die Karte weggetippt, solange noch vorbereitet wurde.
  bool _anhangAbgebrochen = false;

  /// Bricht den laufenden Anhangversand ab (Knopf auf der Karte).
  ///
  /// Waehrend der Vorbereitung (Metadaten, Rueckfrage) geht er gar nicht erst
  /// los; waehrend des Hochladens geht kein weiteres Byte hinaus. Nichts
  /// kommt in den Verlauf, und es gibt keine Fehlermeldung.
  Future<void> brichAnhangAb() async {
    if (schwebendeKennung == null || _anhangAbgebrochen) return;
    _anhangAbgebrochen = true;
    // GLEICH ZEIGEN, dass der Druck angekommen ist — bis die Leitung zu ist,
    // vergeht ein Augenblick.
    notifyListeners();
    await core.brichAnhangVersandAb();
  }

  /// Der Knopf ist gedrueckt, der Versand noch nicht ganz zu Ende.
  bool get wirdAbgebrochen => schwebendeKennung != null && _anhangAbgebrochen;

  /// Bricht das Holen eines Anhangs ab (Knopf neben dem Balken). Danach steht
  /// wieder "Datei holen" da.
  Future<void> brichHolenAb(String chatId, String messageId) =>
      core.brichAnhangHolenAb(chatId, messageId);

  // ─────────────────────────────────── Fehlermeldungen zu Anhaengen
  //
  // [letzterFehler] ist EIN Feld fuer die ganze App. Bei Anhaengen reicht das
  // nicht: ein Versand laeuft minutenlang weiter, waehrend man woanders liest,
  // und seine Meldung stand dann ueber dem falschen Chat — bis in die eigenen
  // Notizen — und ging nicht wieder weg (Testlauf vom 22.12.2026).

  static const _anhangFehlerSchluessel = {
    'anhangNetz', 'anhangFehler', 'anhangKaputt', 'anhangWeb', 'anhangLaeuft',
    'anhangKeineApp', 'anhangUnlesbar', 'anhangFehlt', 'anhangLeer',
    'anhangDatei', 'anhangKeinPlatz', 'anhangKlemmt', 'anhangTeils', 'lagerVoll', 'tagesmenge',
    'nurNahbereich', 'metaNichtEntfernt', 'mikrofonNein', 'mikrofonDauerhaft',
    'aufnahmeFehler', 'sprachFehler', 'speichernFehler', 'teilenFehler', //
    'teilenNochmal', 'speicherVoll', 'relay.lagerFehlt', 'relay.anhangFehlt',
    'n_server.dateiAnderswo',
  };

  static bool istAnhangFehler(String? f) =>
      f != null &&
      (_anhangFehlerSchluessel.contains(f) || f.startsWith('anhangZuGross:'));

  /// Zu welcher Unterhaltung [letzterFehler] gehoert, wenn er von einem Anhang
  /// kommt. Null: zu der, die gerade offen ist.
  String? _fehlerChat;

  /// Ob die Meldung schon zu lesen war. Entstand sie, waehrend der Nutzer
  /// woanders war, soll sie beim Oeffnen der Unterhaltung noch dastehen.
  bool _fehlerGesehen = false;

  void _setzeAnhangFehler(String schluessel, String chatId) {
    letzterFehler = schluessel;
    _fehlerChat = chatId;
    _fehlerGesehen = offeneUnterhaltung == chatId;
  }

  /// Ob die Meldung in [chatId] stehen soll. Nur Anhangfehler haengen an einer
  /// Unterhaltung; alles andere steht, wo man gerade ist.
  bool fehlerGehoertZu(String chatId) =>
      !istAnhangFehler(letzterFehler) ||
      _fehlerChat == null ||
      _fehlerChat == chatId;

  /// Nimmt eine Meldung zu einem Anhang weg — bei einem neuen Versuch, einem
  /// Erfolg oder beim Verlassen der Unterhaltung. Andere Meldungen bleiben.
  void vergissAnhangFehler() {
    if (!istAnhangFehler(letzterFehler)) return;
    letzterFehler = null;
    _fehlerChat = null;
    nichtGesendet = const [];
    notifyListeners();
  }

  /// Gelten fuer einen Versuch in der Unterhaltung, in der man gerade war.
  static const _nurHierFehler = {
    'gruppeVoll', 'zuLang', 'nichtGesendet', 'nichtMehrMoeglich',
    'geplantVorbei', //
  };

  /// Beim Oeffnen von [chatId]: eine Meldung, die schon zu lesen war, geht.
  /// Eine, die zu einer anderen Unterhaltung gehoert und dort noch niemand
  /// sah, wartet weiter.
  void _fehlerBeimWechsel(String chatId) {
    // "Hoechstens 20 Mitglieder" stand sonst auch im naechsten Chat ueber der
    // Schreibzeile, bis zum Neustart (25.12.2026).
    if (_nurHierFehler.contains(letzterFehler)) {
      vergissFehler();
      return;
    }
    if (!istAnhangFehler(letzterFehler)) return;
    if (_fehlerGesehen || _fehlerChat == null) {
      vergissAnhangFehler();
    } else if (_fehlerChat == chatId) {
      _fehlerGesehen = true;
    }
  }

  /// Hoechstens so viele Fotos auf einmal ("Fotos auswaehlen").
  ///
  /// Sie gehen nacheinander hinaus, jedes mit eigener Karte; dreissig sind
  /// mehr, als jemand in einem Rutsch durchsehen will, und die Auswahl haelt
  /// bis zum Senden je Foto eine Dateikennung (oder eine Kopie) offen.
  static const int hoechstBilder = 30;

  /// Die Obergrenze je Datei, wie das Lager sie annimmt. Fuer die Anzeige
  /// VOR dem Senden — geprueft wird in [anhangSenden].
  ///
  /// IM BROWSER WENIGER: verschluesselt wird dort in Stuecken von 32 MB, und
  /// Safari beendet einen Tab, der zu viel Speicher haelt, ohne ein Wort.
  static const int anhangHoechstGroesse =
      kIsWeb ? 100 * 1024 * 1024 : AnhangVersand.hoechstGroesse;

  /// Was der Browser hoechstens holt. Mehr als beim Senden: es liegt danach
  /// verschluesselt in IndexedDB, und nur zum Speichern kommt es noch einmal
  /// ganz in den Arbeitsspeicher.
  static const int browserHoltHoechstens = 200 * 1024 * 1024;

  /// Ob eine Datei dieser Groesse durchs Lager passt.
  static bool passtInsLager(int groesse) =>
      groesse <= anhangHoechstGroesse;

  /// Waehrend [bilderSenden]: das wievielte Foto gerade hinausgeht, von wie
  /// vielen. Null, wenn nur eine Datei geht. Fuer die Karte "Wird geschickt".
  ({int nr, int zahl})? stapel;

  /// Schickt mehrere Fotos nacheinander und danach die Bildunterschrift.
  ///
  /// JEDES FOTO GEHT DURCH [anhangSenden] — also durch dieselbe Bereinigung
  /// (Ort, Kamera, Aufnahmezeit raus, neutraler Name), dieselbe Rueckfrage,
  /// wenn das nicht geht, und dieselbe Groessenpruefung wie jede andere Datei.
  /// Einen zweiten Weg hinaus gibt es nicht; daran haengt das Versprechen
  /// "Dein Foto verraet nicht, wo du warst".
  ///
  /// EIN KAPUTTES FOTO HAELT DIE ANDEREN NICHT AUF (seit 22.12.2026). Liegt es
  /// an der Datei — leer, zu gross, nicht lesbar —, gehen die uebrigen weiter,
  /// und das eine steht danach mit Namen da ([nichtGesendet]). Vorher blieb
  /// beim ersten solchen Foto alles Folgende liegen, und nichts sagte das.
  ///
  /// NACH EINEM ABBRUCH ODER EINEM FEHLER, DER ALLE TRIFFT (Leitung, Lager
  /// voll, Tagesmenge), geht keins mehr hinaus — sonst stuende bei
  /// abgerissener Leitung dieselbe Meldung dreissigmal da. Was dann noch
  /// aussteht, zaehlt die Meldung mit. Ein Nein bei der Metadaten-Rueckfrage
  /// laesst nur dieses eine Foto weg.
  ///
  /// DIE UNTERSCHRIFT ist eine gewoehnliche Nachricht direkt nach den Fotos:
  /// so kommt sie auch bei einer aelteren App-Fassung an, und die Anleitung
  /// eines Anhangs bleibt, wie sie ist. Sie geht nur, wenn mindestens ein
  /// Foto durch ist und nicht abgebrochen wurde — allein ergaebe sie keinen
  /// Sinn. Ob sie ging, steht in der Rueckgabe; die Oberflaeche legt sie
  /// sonst zurueck in die Schreibzeile, statt sie zu verlieren.
  Future<({int gesendet, bool unterschriftGesendet})> bilderSenden(
      String chatId, List<BildZumSenden> bilder,
      {String unterschrift = ''}) async {
    var gesendet = 0;
    var weiter = true;
    final weg = <NichtGesendet>[];
    stapelGroesse = bilder.length;
    _stapelRest = const [];
    try {
      for (var i = 0; i < bilder.length && weiter; i++) {
        stapel = bilder.length > 1 ? (nr: i + 1, zahl: bilder.length) : null;
        final b = bilder[i];
        switch (await anhangSenden(chatId, b.datei, name: b.name, groesse: b.groesse)) {
          case AnhangAusgang.gesendet:
            gesendet++;
          case AnhangAusgang.abgelehnt:
            break;
          case AnhangAusgang.abgebrochen:
            weiter = false;
            _stapelRest = bilder.sublist(i);
          case AnhangAusgang.fehler:
            final grund = letzterFehler ?? 'anhangFehler';
            if (bilder.length > 1 && _nurDieseDatei(grund)) {
              weg.add(NichtGesendet(b.name, grund));
            } else {
              weiter = false;
              // Dieses und alle dahinter stehen noch aus, aus demselben Grund.
              if (!_nurDieseDatei(grund)) _stapelRest = bilder.sublist(i);
              for (final r in bilder.skip(i)) {
                weg.add(NichtGesendet(r.name, grund));
              }
            }
        }
      }
    } finally {
      stapel = null;
      if (weg.isNotEmpty && bilder.length > 1) {
        // Traf der Fehler alle, bleibt SEINE Meldung stehen; sonst wird es
        // eine eigene, die die Fotos beim Namen nennt.
        if (!istAnhangFehler(letzterFehler) || _nurDieseDatei(letzterFehler!)) {
          _setzeAnhangFehler('anhangTeils', chatId);
        }
        nichtGesendet = weg;
      }
      notifyListeners();
      _naechsterVersand();
    }
    final text = unterschrift.trim();
    if (!weiter || gesendet == 0 || text.isEmpty) {
      return (gesendet: gesendet, unterschriftGesendet: false);
    }
    final vorher = verlaufVon(chatId).length;
    try {
      await senden(chatId, text);
    } catch (e) {
      _merkeTechnisch(e);
      return (gesendet: gesendet, unterschriftGesendet: false);
    }
    return (
      gesendet: gesendet,
      unterschriftGesendet: verlaufVon(chatId).length > vorher,
    );
  }

  /// Welche Dateien des letzten Stapels nicht hinausgingen, und warum.
  /// Gehoert zur Meldung 'anhangTeils'.
  List<NichtGesendet> nichtGesendet = const [];

  /// Aus wie vielen Dateien der letzte Stapel bestand.
  int stapelGroesse = 0;

  /// Was vom letzten Stapel noch hinausgehen kann (Abbruch, Leitung weg).
  List<BildZumSenden> _stapelRest = const [];

  /// Ob ein Fehler nur an dieser einen Datei liegt — die naechste kann gehen.
  static bool _nurDieseDatei(String grund) =>
      grund == 'anhangLeer' ||
      grund == 'anhangDatei' ||
      grund.startsWith('anhangZuGross:');

  /// Fragt, ob eine Datei trotz verbliebener Metadaten hinausgehen soll.
  /// [grund] ist 'metaZuGross' oder 'metaFehler'. Von der Oberflaeche gesetzt;
  /// ohne sie geht eine solche Datei nicht hinaus.
  Future<bool> Function(String grund)? frageOhneBereinigung;

  /// Groesste Datei, die als Bild bereinigt wird — sie liegt dafuer einmal
  /// ganz im Speicher.
  static const int bildGrenze = 40 * 1024 * 1024;

  /// Groesstes Video: dort wird an Ort und Stelle ueberschrieben (`vorOrt`),
  /// es liegt also auch nur EINE Kopie im Speicher, nicht zwei.
  static const int videoGrenze = 300 * 1024 * 1024;

  /// Prueft [datei] auf Metadaten.
  ///
  /// Rueckgabe:
  ///   * `datei` — eine bereinigte Kopie, oder null, wenn es keine braucht;
  ///   * `name`  — ein neutraler Name, sobald es ein Bild oder Video ist;
  ///   * `warnung` — 'metaZuGross' oder 'metaFehler', wenn es ein Bild oder
  ///     Video ist, dessen Metadaten NICHT entfernt werden konnten.
  ///
  /// Ueber [bereinige] und nicht mehr ueber `ohneMetadaten`: das gab null
  /// zurueck, sowohl wenn nichts zu tun war als auch wenn sich die Datei
  /// nicht zerlegen liess — und im zweiten Fall ging sie still MIT Ort und
  /// Kamera hinaus.
  Future<({File? datei, String? name, String? warnung})> _ohneMetadaten(File datei) async {
    const nichts = (datei: null, name: null, warnung: null);
    Uint8List kopf;
    int laenge;
    try {
      laenge = await datei.length();
      final zugriff = await datei.open();
      try {
        kopf = await zugriff.read(256);
      } finally {
        await zugriff.close();
      }
    } catch (_) {
      // Nicht einmal der Anfang ist lesbar — dann scheitert gleich der
      // Versand selbst mit einer eigenen Meldung.
      return nichts;
    }
    if (!istBereinigbar(kopf)) {
      // NICHT STILL: eine Art, deren Metadaten hier nicht entfernt werden.
      // Der Name bleibt (bei einem Dokument will man ihn meist), aber der
      // Nutzer erfaehrt vorher, dass Autor, Zeiten und Name mitgehen.
      return traegtUnentfernteMetadaten(kopf)
          ? (datei: null, name: null, warnung: 'metaUnbekannt')
          : nichts;
    }
    final zufall = Random.secure().nextInt(0x10000);
    final neutral = neutralerBildname(kopf, zufall);
    final video = istVideo(kopf);
    if (laenge > (video ? videoGrenze : bildGrenze)) {
      return (datei: null, name: neutral, warnung: 'metaZuGross');
    }
    try {
      final bytes = await datei.readAsBytes();
      switch (bereinige(bytes, vorOrt: true)) {
        case Bereinigt(bytes: final sauber):
          final name = neutralerBildname(sauber, zufall);
          final ordner = await zwischenordner();
          final ziel = File('${ordner.path}${pfadTrenner}'
              '$bereinigteKopie${DateTime.now().microsecondsSinceEpoch}-$name');
          try {
            await ziel.writeAsBytes(sauber, flush: true);
          } catch (_) {
            // Geraet voll: das Stueck, das noch hineinpasste, bliebe liegen.
            try {
              await ziel.delete();
            } catch (_) {}
            rethrow;
          }
          return (datei: ziel, name: name, warnung: null);
        case NichtsZuTun():
          // Schon sauber: das Original geht, aber unter neutralem Namen.
          return (datei: null, name: neutral, warnung: null);
        case Unlesbar():
          // Bekanntes Format, nicht sicher zerlegbar: die Metadaten koennen
          // noch drin sein. Das entscheidet der Nutzer, nicht diese Stelle.
          return (datei: null, name: neutral, warnung: 'metaFehler');
        case NichtUnterstuetzt():
          // Der Kopf sah nach Bild oder Video aus, die ganze Datei nicht.
          return nichts;
      }
    } catch (_) {
      // Lesen oder Schreiben der Kopie scheiterte — bereinigt ist dann nichts.
      return (datei: null, name: neutral, warnung: 'metaFehler');
    }
  }

  /// Holt einen angekuendigten Anhang.
  Future<void> anhangHolen(String chatId, String messageId) async {
    vergissAnhangFehler();
    // Ab jetzt entscheidet der Nutzer: bricht er ab, holt [holeVonSelbst] es
    // nicht hinter seinem Ruecken noch einmal.
    _vonSelbstVersucht.add((chatId, messageId));
    try {
      await core.holeAnhang(chatId, messageId);
    } on LagerLeer {
      // Kein Fehler zum Anzeigen: der Zustand steht jetzt auf "weg", und die
      // Blase sagt es selbst. Eine zweite Meldung darueber waere Laerm.
    } on AnhangAbgebrochen {
      // Gewollt. Der Knopf "Datei holen" steht wieder da.
    } catch (e) {
      _setzeAnhangFehler(
          _keinPlatz(e) ? 'anhangKeinPlatz' : _anhangFehler(e), chatId);
      _merkeTechnisch(e);
    } finally {
      try {
        anhaenge[chatId] = await core.getAnhaenge(chatId);
      } catch (_) {
        // Inzwischen gesperrt oder der Chat geloescht — dann gibt es hier
        // nichts mehr nachzuladen.
      }
      notifyListeners();
    }
  }

  // ─────────────────────────────────── Fotos von selbst holen

  /// Holt Fotos und Sprachnachrichten der offenen Unterhaltung von selbst,
  /// soweit die Einstellung es erlaubt. Die Regeln stehen in
  /// core/anhang/auto_holen.dart.
  ///
  /// EINS NACH DEM ANDEREN, und jedes nur einmal je Lauf: wer abbricht oder
  /// kein Netz hat, soll nicht gegen die App anklicken muessen. STILL: ein
  /// Fehler steht an der Blase ("Nochmal versuchen"), nicht als Meldung —
  /// der Nutzer hat ja nichts getan.
  Future<void> holeVonSelbst() async {
    if (_holtVonSelbst) return;
    _holtVonSelbst = true;
    try {
      while (true) {
        final a = _naechsterVonSelbst();
        if (a == null) return;
        if (einstellungen.bilderHolen != 'immer' && !await dateien.ohneDatenlimit()) return;
        // Waehrend der Frage kann gesperrt oder gewechselt worden sein.
        if (_naechsterVonSelbst()?.messageId != a.messageId) continue;
        _vonSelbstVersucht.add((a.chatId, a.messageId));
        try {
          await core.holeAnhang(a.chatId, a.messageId);
        } catch (_) {
          // siehe oben
        }
        if (_entsorgt || gesperrt) return;
        try {
          anhaenge[a.chatId] = await core.getAnhaenge(a.chatId);
        } catch (_) {}
        notifyListeners();
      }
    } finally {
      _holtVonSelbst = false;
    }
  }

  bool _holtVonSelbst = false;
  final Set<(String, String)> _vonSelbstVersucht = {};

  AnhangEintrag? _naechsterVonSelbst() {
    final chat = offeneUnterhaltung;
    if (chat == null || gesperrt || _entsorgt || !_imVordergrund) return null;
    if (verbindung != ConnectionState.online) return null;
    final karte = anhaenge[chat];
    if (karte == null) return null;
    // VOM NEUESTEN AUFWAERTS, und nur, was man ungefaehr sieht: eine Jahre
    // alte Unterhaltung holt nicht ihr ganzes Archiv nach.
    for (final m in verlaufVon(chat).reversed.take(40)) {
      final a = karte[m.id];
      if (a == null || _vonSelbstVersucht.contains((chat, m.id))) continue;
      if (autoHolbar(a,
          wahl: BilderHolen.aus(einstellungen.bilderHolen),
          absenderBestaetigt: a.senderId == meineAdresse ||
              aktiveKontakte.any((k) => k.id == a.senderId),
          tor: einstellungen.tor,
          nurNahbereich: einstellungen.nurNahbereich)) {
        return a;
      }
    }
    return null;
  }

  /// Ob das Geraet voll ist (ENOSPC unter Android und Linux, unter Windows
  /// ERROR_HANDLE_DISK_FULL und ERROR_DISK_FULL).
  ///
  /// IM BROWSER NIE BIS ZU `Platform`: das wirft dort. Hier wird im `catch`
  /// gefragt, und ein Wurf an dieser Stelle verschluckte bis 25.12.2026 die
  /// Meldung samt der gewaehlten Datei.
  static bool _keinPlatz(Object e) {
    if (e is BrowserVoll) return true;
    // GANZ VOLL SCHEITERT ZUERST DIE DATENBANK: kein Platz fuer die Seite
    // (SQLITE_FULL) oder fuer ihre Nebendatei (SQLITE_IOERR_SHMSIZE).
    if (e is SqliteException) {
      return e.resultCode == 13 || e.extendedResultCode == 4874;
    }
    if (imBrowser || e is! FileSystemException) return false;
    return (Platform.isWindows ? const {39, 112} : const {28, 122})
        .contains(e.osError?.errorCode);
  }

  /// Wie [_keinPlatz], und auch, wenn der Schluesselspeicher von Android nicht
  /// auf die Platte kam (core/geraetespeicher.dart).
  static bool istKeinPlatz(Object e) =>
      _keinPlatz(e) ||
      e is NichtFestgeschrieben ||
      e is StorageException && e.cause is NichtFestgeschrieben;

  /// Waehrend eines Versands: die Ersatzkennung, unter der der Fortschritt
  /// laeuft, bevor es die Nachricht gibt.
  ///
  /// Die Nachricht entsteht erst, wenn ALLES oben ist — bei drei Gigabyte also
  /// nach Minuten. Ohne diese drei Felder saehe der Nutzer waehrenddessen eine
  /// unveraenderte Unterhaltung und wuesste nicht, ob ueberhaupt etwas
  /// passiert.
  String? schwebendeKennung;
  String? schwebenderName;
  String? schwebenderChat;

  /// Der laufende Verbindungstest: was bisher geprueft wurde.
  ///
  /// Waechst waehrend des Laufs, damit der Nutzer sieht, dass etwas passiert —
  /// bei einer Zeitgrenze von zwoelf Sekunden je Schritt waere ein Bildschirm,
  /// der eine halbe Minute nichts tut, nicht von einem haengengebliebenen zu
  /// unterscheiden.
  final List<Schritt> testSchritte = [];
  bool testLaeuft = false;

  Future<void> verbindungPruefen() async {
    if (testLaeuft) return;
    testLaeuft = true;
    testSchritte.clear();
    notifyListeners();

    final k = core;
    if (k is! RealMessengerCore) {
      testLaeuft = false;
      notifyListeners();
      return;
    }
    try {
      await _verbindeVorDemTest();
      await Verbindungstest(k.testUmgebung,
              absage: verbindung == ConnectionState.online ? null : relayAbsage,
              listeAelter: listeBeimServerAelter)
          .lauf(beiSchritt: (s) {
        testSchritte.add(s);
        notifyListeners();
      });
    } finally {
      testLaeuft = false;
      notifyListeners();
    }
  }

  /// WER PRUEFT, WILL WISSEN, OB ES JETZT GEHT. Wartet die App gerade eine
  /// halbe Minute bis zum naechsten Versuch, stuende sonst "nicht erreichbar"
  /// da, obwohl das Netz laengst wieder da ist.
  Future<void> _verbindeVorDemTest() async {
    // Der Server hat um Geduld gebeten: dann nicht extra anklopfen.
    if (verbindung == ConnectionState.online ||
        einstellungen.nurNahbereich ||
        _naechsterVersuch != null) {
      return;
    }
    try {
      await verbindeJetzt().timeout(const Duration(seconds: 15));
      // Verbindet schon jemand anders, kehrte das eben sofort zurueck.
      if (core.connectionState == ConnectionState.connecting) {
        await core.connectionStateChanges
            .firstWhere((s) => s != ConnectionState.connecting)
            .timeout(const Duration(seconds: 15));
      }
    } catch (_) {
      // Dann sagt es der Test.
    }
  }

  /// Was zuletzt technisch schiefging — unuebersetzt, zum Weitergeben.
  ///
  /// WARUM DAS GEBRAUCHT WIRD: die uebersetzten Meldungen fassen sehr
  /// verschiedene Ursachen zu einem Satz zusammen. "That did not go through"
  /// steht sowohl fuer einen Verbindungsabbruch als auch fuer einen Fehler
  /// beim Lesen der Datei. Der Nutzer soll den einen Satz sehen; wer den
  /// Fehler beheben will, braucht den Rest. Er steht im Verbindungstest.
  ///
  /// NUR DIE ART UND DIE MELDUNG, keine Kennungen, keine Adressen, keine
  /// Dateinamen: der Bildschirm wird abfotografiert und weitergeschickt.
  String? letzteTechnischeMeldung;

  void _merkeTechnisch(Object e) {
    final art = e.runtimeType.toString();
    var text = e.toString();
    // DER PORT IN DARTS MELDUNG IST DER EIGENE, nicht das Ziel: "Connection
    // refused ... 127.0.0.1, port = 40654" hiess am 27.09.2026 "Orbot laeuft
    // nicht" (Tor an, Proxy 127.0.0.1:9050) — und war so nicht zu erkennen.
    final tor = Netzweg.proxy;
    if (e is SocketException && tor != null && (e.address?.isLoopback ?? false)) {
      text = 'Tor-Proxy ${tor.host}:${tor.port} antwortet nicht (laeuft Orbot?): ${e.osError?.message ?? e.message}';
    }
    // Die ganze Meldung nennt auch die Werte, also Kennungen und Adressen.
    if (e is SqliteException) text = '${e.extendedResultCode}, ${e.message}';
    if (text.startsWith('$art: ')) text = text.substring(art.length + 2);
    if (text.length > 160) text = '${text.substring(0, 160)}…';
    letzteTechnischeMeldung = '$art: $text';
  }

  /// Bringt einen Fehler in eine Form, die die Oberflaeche uebersetzen kann.
  ///
  /// Die Meldung der Ausnahme selbst NICHT durchreichen: sie ist auf Englisch,
  /// technisch, und im Fall des Lagers traegt sie eine Kennung — also etwas,
  /// das in keiner Bildschirmaufnahme stehen soll.
  static String _anhangFehler(Object e) {
    if (e is NurNahbereichException) return 'nurNahbereich';
    // Im Browser: der Anhang-Weg braucht Dateien (dart:io), und die werfen
    // dort UnsupportedError. Kein Netzfehler — "pruef die Verbindung" waere
    // die falsche Auskunft.
    if (e is UnsupportedError) return 'anhangWeb';
    final t = e.toString();
    if (t.contains('Tagesmenge')) return 'tagesmenge';
    // Ein eigener Relay ohne Zwischenlager: "pruef die Verbindung" schickte
    // auf eine Suche, die nichts findet.
    if (t.contains('Zwischenlager nicht eingerichtet')) {
      return 'relay.lagerFehlt';
    }
    if (e is AnhangKaputt) return 'anhangKaputt';
    if (e is AnhangAmAnderenServer) return 'n_server.dateiAnderswo';
    if (e is LagerException || e is RelayException) return 'anhangNetz';
    // Die Leitung selbst: Funkloch, WLAN gewechselt, keine Verbindung.
    if (e is SocketException || e is HttpException || e is TlsException) {
      return 'anhangNetz';
    }
    return 'anhangFehler';
  }

  /// Schickt eine Textnachricht. Rueckgabe: ob sie angenommen ist, also in der
  /// Ablage liegt — hinaus geht sie von dort, auch spaeter. Bei false steht
  /// der Grund in [letzterFehler].
  ///
  /// WER EIN EINGABEFELD LEERT, WARTET AUF DIE ANTWORT. Bis 22.12.2026 leerte
  /// die Schreibzeile sich vorher; war der Text zu lang oder die Ablage nicht
  /// beschreibbar (App zweimal offen, Datentraeger voll), war er weg, zum Teil
  /// ohne ein Wort.
  Future<bool> senden(String id, String text,
      {String? antwortAuf, DateTime? um, bool geheim = false}) async {
    final sauber = text.trim();
    if (sauber.isEmpty) return false;
    // NICHT ERST ANNEHMEN: hinaus geht sie nicht, und nach dem Neuladen waere
    // sie weg. So bleibt der Text in der Schreibzeile.
    if (speicherKlemmt) {
      setzeFehler('speicherVoll');
      return false;
    }
    try {
      final m =
          await core.sendMessage(id, sauber, antwortAuf: antwortAuf, um: um, geheim: geheim);
      // NICHT `.add(...)` AUF DIE LISTE DES KERNS.
      //
      // Was in `verlaeufe` liegt, kommt aus `core.history(...)` — und ob das
      // eine wachsende Liste ist, entscheidet der Kern, nicht diese Stelle.
      // Gibt er eine unveraendlerliche zurueck (was ein Kern durchaus tun
      // darf, und die Attrappe tut es), scheitert das Anhaengen mit einem
      // Fehler, der weder gefangen noch angezeigt wird: die Nachricht ist
      // gesendet, aber der Verlauf zeigt sie nicht.
      //
      // Eine neue Liste zu bauen kostet bei Chatlaengen nichts und macht die
      // Annahme ueberfluessig.
      _haengeEigeneAn(id, m);
      if (m.geplantFuer != null) await _ladeGeplante(id);
      notifyListeners();
      return true;
    } on MessageTooLargeException {
      letzterFehler = 'zuLang';
      notifyListeners();
      return false;
    } catch (e) {
      _merkeTechnisch(e);
      letzterFehler = 'nichtGesendet';
      notifyListeners();
      return false;
    }
  }

  // ═══════════════════════════════════════════════════════════ Weiterleiten

  /// Ob [m] aus [chatId] weitergeleitet werden darf — null heisst ja.
  ///
  /// Die Regel steht in core/weiterleitung.dart. Hier kommt dazu, was nur
  /// diese Schicht weiss: der Anhang-Eintrag.
  Weiterleitsperre? weiterleitsperreFuer(String chatId, Message gemerkt) {
    final m = jetzt(gemerkt);
    final a = m.kind == MessageKind.anhang ? anhangZu(chatId, m.id) : null;
    return weiterleitsperre(m, a);
  }

  /// Wohin weitergeleitet werden kann: die Notizen, jeder angenommene
  /// Kontakt und jede Gruppe, in der man noch ist — ohne [ohne], die
  /// Unterhaltung, aus der die Nachricht kommt.
  List<String> weiterleitZiele(String ohne) => [
        for (final k in schreibbareKontakte)
          if (k.id != ohne && istNotizen(k.id)) k.id,
        for (final k in schreibbareKontakte)
          if (k.id != ohne && !istNotizen(k.id)) k.id,
        for (final g in gruppen)
          if (g.id != ohne && g.aktiv) g.id,
      ];

  /// Leitet [m] aus [vonChat] nach [zielChat] weiter. Rueckgabe: ob sie
  /// hinausging. Eine Nachricht im Ausgang zaehlt als hinaus; eine Datei, die
  /// nicht durchging, wartet auf ihrer Karte ([offeneVersande]).
  ///
  /// ALS NEUE NACHRICHT VON MIR: neue Kennung, neue Zeit, die Frist der
  /// Ziel-Unterhaltung, kein Antwortbezug — und der Vermerk "weitergeleitet".
  /// Wer sie urspruenglich schrieb, geht NICHT mit; die Gegenstelle sieht nur
  /// den Vermerk (Payload.weitergeleitet).
  ///
  /// DIE SPERRE WIRD HIER NOCH EINMAL GEFRAGT, nicht nur im Menue: eine
  /// Blase kann veraltet sein, und eine Einmal-Ansicht darf auch dann nicht
  /// hinaus.
  Future<bool> leiteWeiter(String vonChat, Message m, String zielChat) async {
    if (weiterleitsperreFuer(vonChat, m) != null) return false;
    if (!weiterleitZiele(vonChat).contains(zielChat)) return false;
    if (speicherKlemmt) {
      setzeFehler('speicherVoll');
      return false;
    }
    if (m.kind == MessageKind.anhang) {
      return _leiteAnhangWeiter(vonChat, m, zielChat);
    }
    final text = m.text.trim();
    if (text.isEmpty) return false;
    try {
      final neu =
          await core.sendMessage(zielChat, text, weitergeleitet: true);
      _haengeEigeneAn(zielChat, neu);
      notifyListeners();
      return true;
    } on MessageTooLargeException {
      letzterFehler = 'zuLang';
      notifyListeners();
      return false;
    }
  }

  /// Ein Anhang geht NEU hinaus: entschluesselt in eine kurzlebige Datei und
  /// ueber [anhangSenden] neu verschluesselt und hochgeladen — mit derselben
  /// Bereinigung der Metadaten wie jede andere Datei. Die Anleitung des
  /// Originals reist nicht weiter; sie traegt dessen Schluessel und dessen
  /// Ablauf im Lager.
  ///
  /// WIE JEDER ANDERE VERSAND, mit einer Karte im Zielchat. Bis 25.12.2026 war
  /// eine Datei, die ohne Netz nicht hinausging, einfach weg, und die Meldung
  /// stand dort, wo gerade niemand hinsah (Funktionstest, B-002).
  Future<bool> _leiteAnhangWeiter(
      String vonChat, Message m, String zielChat) async {
    final a = anhangZu(vonChat, m.id);
    if (a == null) return false;
    final klar = await anhangAlsDatei(vonChat, m.id);
    if (klar == null) return false;
    final r = await versende(OffenerVersand(
        zielChat, [(datei: klar, name: a.name, groesse: a.groesse)],
        weitergeleitet: true, freigabe: () => gibAnhangFrei(klar)));
    return r.gesendet > 0;
  }

  /// Ob an [chatId] eine weitergeleitete Datei noch aussteht.
  bool weitergeleitetesWartet(String chatId) =>
      offeneVersande.any((v) => v.weitergeleitet && v.chatId == chatId);

  /// Setzt eine Meldung, die die Oberflaeche uebersetzen kann.
  ///
  /// Nimmt einen SCHLUESSEL und keinen fertigen Satz: die Sprache waehlt die
  /// Oberflaeche, und ein hier zusammengebauter deutscher Text stuende auch
  /// in der englischen Fassung.
  void setzeFehler(String schluessel) {
    letzterFehler = schluessel;
    _fehlerChat = null;
    notifyListeners();
  }

  /// Vergisst die letzte Fehlermeldung.
  ///
  /// Damit eine Meldung verschwindet, sobald der Nutzer etwas dagegen tut —
  /// eine, die stehen bleibt, waehrend man sie schon behoben hat, verwirrt
  /// mehr als sie hilft.
  void vergissFehler() {
    if (letzterFehler == null) return;
    letzterFehler = null;
    notifyListeners();
  }

  /// Ob die letzte Meldung zum Feld "Kontakt hinzufuegen" gehoert.
  bool get adressFehler =>
      const {'adresseUngueltig', 'eigeneId', 'anfrageGingNicht'}.contains(letzterFehler);

  /// Nimmt nur eine Meldung zu diesem Feld weg, keine andere.
  void vergissAdressFehler() {
    if (adressFehler) vergissFehler();
  }

  /// Setzt eine Fehlermeldung, die nicht aus einem Kernaufruf kommt — etwa
  /// "Dateien gehen im Browser nicht", bevor ueberhaupt etwas versucht wird.
  void meldeFehler(String schluessel) {
    letzterFehler = schluessel;
    _fehlerChat = null;
    notifyListeners();
  }

  Future<SafetyNumber> pruefnummer(String id) => core.getSafetyNumber(id);

  /// Ob der Nutzer die Pruefnummer dieses Kontakts als verglichen markiert
  /// hat. Nur auf diesem Geraet; die Gegenseite erfaehrt davon nichts.
  bool istGeprueft(String kontaktId) =>
      kontakte.any((k) => k.id == kontaktId && k.verified);

  /// Markiert einen Kontakt als geprueft oder nimmt das zurueck.
  ///
  /// `setVerified` stand seit jeher im Kern; gerufen hat es bis Dezember 2026
  /// niemand (Erstnutzer-Bewertung vom 20.12.2026). Wie bei der Anwesenheit
  /// wird die Liste danach neu geholt statt der eine Eintrag ersetzt — ueber
  /// [_ladeKontakteNeu], sonst nimmt ein noch laufendes Laden den Haken
  /// wieder weg.
  Future<void> setzeGeprueft(String kontaktId, bool geprueft) async {
    await core.setVerified(kontaktId, geprueft);
    await _ladeKontakteNeu();
  }

  // ══════════════════════════════════════════════════════════ Einstellungen

  AppPreferences einstellungen = const AppPreferences();

  /// Was [setzeEinstellungen] gerade setzt, solange der Kern noch daran arbeitet.
  AppPreferences? _wirdGesetzt;

  /// Fuer den Updater gilt eine Wahl ab dem Tipp, nicht erst, wenn der Kern damit fertig ist.
  AppPreferences get _fuerUpdate => _wirdGesetzt ?? einstellungen;

  Future<void> _ladeEinstellungen() async {
    einstellungen = await core.getPreferences();
    _einstellungenBekannt = true;
    // Die Sperre wird beim Start in MainActivity.onCreate gesetzt, bevor
    // ueberhaupt gezeichnet wird. Hier wird sie nur an die gespeicherte
    // Einstellung angeglichen — moeglicherweise also geloest.
    await _wendeSchutzAn();
  }

  Future<void> setzeEinstellungen(AppPreferences neu) async {
    // DER UPDATER VOR DEM WARTEN: der Kern kommt erst zurueck, wenn die neue Verbindung steht,
    // und so lange liefe ein Laden auf dem alten Weg weiter, am Tor vorbei.
    _wirdGesetzt = neu;
    _update?.geaendert();
    try {
      await core.setPreferences(neu);
      einstellungen = neu;
    } finally {
      if (identical(_wirdGesetzt, neu)) _wirdGesetzt = null;
      _update?.geaendert();
    }
    unawaited(_merkeWebPushMeldung());
    await _wendeSchutzAn();
  }

  // ══════════════════════════════════════════════════ Screenshot-Schutz

  /// Ob der Schutz WIRKLICH greift — also ob die Plattform "gesetzt" gemeldet
  /// hat. Am Rechner ohne Gegenseite bleibt das false, und der Hinweis
  /// "Screenshot-Schutz aktiv" erscheint dort nicht mehr, nur weil der
  /// Schalter an ist.
  bool screenshotSchutzAktiv = false;

  /// Wie viele geheime Ansichten gerade offen sind (Woerter, Teile,
  /// Einmal-Bild). Solange es eine gibt, gilt der Schutz — gleich, was in den
  /// Einstellungen steht.
  int _geheimOffen = 0;

  /// Meldet eine geheime Ansicht an ([sichtbar] true) oder ab.
  ///
  /// GEZAEHLT, nicht geschaltet: ein Einmal-Bild, das waehrend der offenen
  /// Woerter geschlossen wird, darf den Schutz nicht fuer die Woerter
  /// mitloesen.
  Future<void> geheimnisSichtbar(bool sichtbar) async {
    _geheimOffen = max(0, _geheimOffen + (sichtbar ? 1 : -1));
    await _wendeSchutzAn();
  }

  Future<void> _wendeSchutzAn() async {
    final soll = einstellungen.blockScreenshots || _geheimOffen > 0;
    final ok = await Fenster.screenshotSperre(soll);
    screenshotSchutzAktiv = soll && ok;
    notifyListeners();
  }

  // ══════════════════════════════════════════════════════════ In der Naehe

  /// Null in Tests und ueberall dort, wo es kein Bluetooth gibt.
  ///
  /// Nachtraeglich gesetzt statt im Konstruktor verlangt: `flutter test` hat
  /// keine Plattformkanaele, und ein Pflichtfeld haette jeden Zustandstest an
  /// Bluetooth gebunden.
  Nahfunk? funk;

  /// Was das Geraet ueber Bluetooth sagt. Null, solange nicht gefragt wurde.
  ///
  /// Wird bei jedem Oeffnen der Einstellungen neu geholt: Bluetooth laesst
  /// sich ausserhalb der App umschalten, und eine gemerkte Antwort waere
  /// spaetestens beim zweiten Hinsehen falsch.
  Funkzustand? funkzustand;

  /// Ob Android die Rechteabfrage dauerhaft dichtgemacht hat.
  ///
  /// Getrennt vom Zustand, weil es sich nur durch eine ABFRAGE herausfinden
  /// laesst — `checkSelfPermission` sagt bloss "fehlt", nicht "fehlt und wird
  /// nie wieder gefragt". Die Oberflaeche muss den Unterschied kennen, sonst
  /// bietet sie einen Knopf an, bei dem sichtbar nichts passiert.
  bool rechteEndgueltigWeg = false;

  Future<void> pruefeFunk() async {
    final f = funk;
    if (f == null) return;
    try {
      funkzustand = await f.zustand();
    } on FunkFehler {
      funkzustand = null;
    }
    notifyListeners();
  }

  /// Fragt die Bluetooth-Rechte ab und aktualisiert den Zustand.
  ///
  /// Gibt zurueck, ob es jetzt geht — der Aufrufer schaltet nur dann den
  /// Schalter um. Einen Schalter umzulegen, dessen Voraussetzung fehlt, waere
  /// eine Einstellung ohne Wirkung.
  Future<bool> erlaubeFunk() async {
    final f = funk;
    if (f == null) return false;
    try {
      final lage = await f.fordereRechte();
      rechteEndgueltigWeg = lage == Rechtelage.dauerhaftAbgelehnt;
      await pruefeFunk();
      return lage == Rechtelage.erteilt;
    } on FunkFehler {
      return false;
    }
  }

  /// Ob dieser Kontakt einen sieht — und man ihn.
  Future<void> setzeAnwesenheit(String kontaktId, bool zeigen) async {
    await core.setContactPresence(kontaktId, zeigen);
    // Die Liste selbst neu holen statt den einen Eintrag zu ersetzen: sonst
    // stehen hier zwei Wahrheiten, und beim naechsten Nachladen gewinnt die
    // aus der Datenbank ohnehin.
    await _ladeKontakteNeu();
  }

  Future<void> oeffneSystemeinstellungen() async {
    try {
      await funk?.oeffneEinstellungen();
    } on FunkFehler {
      // Kein Grund, irgendetwas anzuhalten: es gibt Geraete ohne diesen
      // Bildschirm, und der Nutzer findet ihn dann von Hand.
    }
  }

  /// Nimmt Abgelaufenes aus allem, was schon geladen ist — ohne Datenbank und
  /// damit noch vor dem naechsten Bild. Rueckgabe: ob etwas weg ist.
  bool vergissAbgelaufene() {
    final jetzt = DateTime.now().toUtc();
    bool um(Message m) => m.abgelaufen(jetzt);
    var weg = vergissAbgelaufeneVerlaeufe(um);
    if (sterne.any(um)) {
      sterne = [for (final m in sterne) if (!um(m)) m];
      weg = true;
    }
    if (suchTreffer.any(um)) {
      suchTreffer = [for (final m in suchTreffer) if (!um(m)) m];
      weg = true;
    }
    for (final e in vorschauen.entries.toList()) {
      final m = e.value.nachricht;
      if (m == null || !um(m)) continue;
      // Was davor stand, weiss nur die Datenbank; [raeumeAbgelaufeneWeg] holt
      // es gleich nach.
      vorschauen[e.key] = ChatVorschau(aktiv: e.value.aktiv);
      weg = true;
    }
    return weg;
  }

  /// Raeumt Abgelaufenes weg und meldet, ob sich etwas geaendert hat.
  ///
  /// Wird beim Start und bei jedem Zurueckkommen in den Vordergrund gerufen —
  /// sonst saehe der Nutzer nach dem Aufwachen noch Nachrichten, die laengst
  /// haetten verschwinden sollen.
  Future<void> raeumeAbgelaufeneWeg() async {
    if (!hatIdentitaet || gesperrt) return;
    final int weg;
    try {
      weg = await core.purgeExpiredMessages();
    } on MessengerException {
      return;
    }
    _planeVerfall();
    if (weg == 0) return;
    // Betroffene Verlaeufe neu laden statt zu raten, welche es traf.
    for (final id in verlaeufe.keys.toList()) {
      await holeVerlauf(id);
    }
    // Auch die Zeilen der Chatliste: dort stand die Nachricht sonst weiter.
    await _ladeVorschauen();
    // UND ALLES, WAS DIE VERSCHWUNDENEN NOCH ZEIGEN KOENNTE: der Zaehler, die
    // Sterne (Klartext!) und die Suchtreffer. Vorher standen verschwundene
    // Nachrichten in der Suche und unter ★ weiter da.
    await _ladeUngelesen();
    if (sterne.isNotEmpty) sterne = await core.sterne();
    if (suchText.trim().isNotEmpty) {
      suchTreffer = await core.suche(suchText);
    }
    notifyListeners();
  }

  // ═══════════════════════════════════════ Verschwinden im Vordergrund

  Timer? _verfallTakt;

  /// Wann er klingelt, solange er laeuft.
  DateTime _verfallUm = DateTime.utc(0);

  /// Woher die naechste Faelligkeit kommt. Nur der echte Kern kennt sie
  /// (`naechsterVerfall` steht nicht im eingefrorenen Vertrag); in Tests
  /// hereinreichbar.
  @visibleForTesting
  DateTime? Function()? verfallsQuelle;

  DateTime? get _naechsterVerfall {
    final quelle = verfallsQuelle;
    if (quelle != null) return quelle();
    final c = core;
    return c is RealMessengerCore ? c.naechsterVerfall : null;
  }

  /// Stellt einen Wecker auf die naechste Nachricht, die verschwinden soll.
  ///
  /// BIS HIERHER RAEUMTE NUR DER START UND DAS ZURUECKKOMMEN AUF. Wer die App
  /// offen liess, sah eine Nachricht mit "1 Stunde" auch nach drei Stunden
  /// noch — bis er die App einmal weglegte.
  ///
  /// EIN WECKER, DER FRUEHER KLINGELT, BLEIBT STEHEN: zu frueh schadet nicht,
  /// er stellt sich danach neu. Jedes Mal von vorn gestellt, schoebe ihn eine
  /// lebhafte Unterhaltung immer wieder um eine Sekunde hinaus.
  void _planeVerfall() {
    DateTime? naechster;
    if (hatIdentitaet && !gesperrt && _imVordergrund) {
      try {
        naechster = _naechsterVerfall;
      } catch (_) {
        // Wie keiner.
      }
    }
    if (naechster == null) {
      _verfallTakt?.cancel();
      _verfallTakt = null;
      return;
    }
    final jetzt = DateTime.now().toUtc();
    var rest = naechster.toUtc().difference(jetzt);
    // Eine Sekunde Luft: der Kern loescht erst, was WIRKLICH vorbei ist.
    if (rest < Duration.zero) rest = Duration.zero;
    rest += const Duration(seconds: 1);
    final um = jetzt.add(rest);
    // UEBERFAELLIG heisst: der Rechner hat geschlafen, und der Zeitgeber
    // schlief mit. Er klingelte sonst erst nach der ganzen alten Wartezeit.
    final verschlafen = _verfallUm.isBefore(jetzt.subtract(const Duration(seconds: 2)));
    if (_verfallTakt != null && !um.isBefore(_verfallUm) && !verschlafen) return;
    _verfallTakt?.cancel();
    _verfallUm = um;
    _verfallTakt = Timer(rest, () {
      _verfallTakt = null;
      unawaited(raeumeAbgelaufeneWeg());
    });
  }

  // ══════════════════════════════════════════════════════════════════ Loeschen

  /// Loescht alles. Unwiderruflich, ausser man hat die zwoelf Woerter.
  ///
  /// Bis zum 25.07.2026 hat der Knopf in der Oberflaeche nur Anzeigewerte
  /// zurueckgesetzt. Solange die App ein Entwurf war, fiel das nicht auf;
  /// sobald echte Nachrichten dahinterliegen, ist ein Knopf, der "alles
  /// geloescht" sagt und es nicht tut, schlimmer als gar keiner.
  /// Die wiederhergestellten Woerter gehoeren zu einer Adresse, die der Relay
  /// nicht kennt — vielleicht ein Tippfehler (SEC-H2). Siehe
  /// RealMessengerCore.wiederhergestelltUnbekannt.
  bool get wiederhergestelltUnbekannt => _echt?.wiederhergestelltUnbekannt ?? false;

  /// "Die Woerter stimmen": der Hinweis verschwindet.
  void wiederhergestelltStimmt() {
    _echt?.vergissWiederhergestelltUnbekannt();
    notifyListeners();
  }

  /// Der Hinweis "Zum Home-Bildschirm" (Safari): ob er dran ist, dass er
  /// geschlossen wurde, und beim Loeschen beides vergessen. Umzustellen fuer Tests.
  bool Function() homeHinweisNoetig = browserHomeHinweisNoetig;
  void Function() homeHinweisMerken = browserHomeHinweisMerken;
  void Function() homeHinweisVergessen =
      kIsWeb ? browserHomeHinweisVergessen : () {};

  /// "Alles loeschen" (siehe oben).
  ///
  /// [abmelden]: dem Relay vorher Bescheid geben, dass dieses Geraet geht
  /// ([RealMessengerCore.verabschiedeVomRelay], ohne darauf zu warten). Nur wo
  /// der Nutzer in Ruhe loescht — Panik-Passwort und Fernloeschung nicht.
  ///
  /// [still]: nur [_loescheStill]. Der Schluesselspeicher fragt dann nicht nach.
  Future<void> allesLoeschen({bool abmelden = false, bool still = false}) async {
    // Wie in [sperreWieder], und nicht erst danach: was BitDM gerade zeigen laesst, steht
    // sonst da, solange der Kern raeumt, und bliebe es, wenn er dabei scheitert.
    unawaited(dateien.schliesse());
    _wiederverbindung?.cancel();
    _wiederverbindung = null;
    if (abmelden) _echt?.verabschiedeVomRelay();
    _fehlversuche = 0;
    unawaited(Benachrichtigungen.instanz.nimmWarnungWeg());
    // ZUERST, vor allem, worauf gewartet wird: blieb der Vermerk "geschlossen"
    // stehen, fehlte auf der Startseite nach dem Panik-Wort ein Hinweis, den
    // eine frische Installation zeigt.
    homeHinweisVergessen();

    // Der Kern meldet dabei "getrennt", und das plante sonst einen neuen
    // Versuch: dauerte das Aufraeumen laenger als dessen Wartezeit, ging er
    // an einen Kern ohne Identitaet.
    _loescht = true;
    // Auch der Push-Dienst des Browsers soll dieses Geraet nicht mehr kennen.
    // Die Adresse beim Relay faellt damit von selbst (push_bote.py, 410).
    unawaited(webPush?.meldeAb());
    dateienNochDa = false;
    dateien.vergissKlartext();
    Object? fehler;
    StackTrace? spur;
    try {
      // DER KERN SCHLIESST BIS ZU SEINEM ERSTEN WARTEN Datenbank und Schluessel,
      // und gleich darauf vergisst die App, was sie zeigt. Erst dann wird auf
      // etwas gewartet: der Schluesselbund am Mac kann nach dem Passwort fragen
      // oder nein sagen, und solange stuenden sonst Chats und Wallet da.
      final echt = _echt;
      final lauf = echt != null ? echt.wipeEverything(still: still) : core.wipeEverything();
      final kern = lauf.then<void>((_) {}, onError: (Object e, StackTrace s) {
        if (e is BrowserDateienNochDa) {
          dateienNochDa = true;
        } else {
          fehler = e;
          spur = s;
        }
      });
      _vergissZustand();
      await kern;
      // NOCH EINMAL, wie in [sperreWieder]: ein laufendes Nachladen kann
      // dazwischen etwas eingetragen haben.
      // Unter Linux liegt die Wallet im selben Eintrag wie die Identitaet und
      // ist schon mit ihr dran; sie noch einmal zu loeschen ginge ueber das
      // Paket, und das fragt nach.
      await _vergissIdentitaet(
          walletBleibt: (echt?.loeschtGanzUndStill ?? false) &&
              walletAblage is GeraeteWalletAblage);
      // Im Browser raeumt niemand nebenher nach: dort ist es ein Rest wie die Dateien.
      if (imBrowser && (tresor?.restGeblieben ?? false)) dateienNochDa = true;
    } finally {
      _loescht = false;
    }
    // Der Knopf sagt es gleich, und BitDM holt es von selbst nach, wo das
    // niemanden stoert.
    if (_echt?.eintragGehtStill ?? false) unawaited(_raeumeRestNach());
    if (fehler != null) Error.throwWithStackTrace(fehler!, spur!);
  }

  /// Panik-Wort und Fernloeschung: [allesLoeschen], OHNE EIN WORT, wenn etwas
  /// nicht ging. BitDM sieht dann schon aus wie frisch installiert, und dabei
  /// bleibt es. Hat der Schluesselspeicher das Loeschen verweigert, versucht
  /// BitDM es von selbst noch ein paar Mal, danach beim naechsten Start.
  Future<void> _loescheStill() async {
    try {
      await allesLoeschen(still: true);
    } on Object {
      // Siehe oben.
    }
    unawaited(_raeumeRestNach());
  }

  /// Ob beim Loeschen eine Datei liegen blieb. BitDM versucht es beim naechsten
  /// Start wieder; gesagt wird es nur dem, der in Ruhe selbst loescht.
  bool get restBlieb =>
      (tresor?.restGeblieben ?? false) || (_echt?.dateienBlieben ?? false);

  /// Ob nach dem Loeschen nur noch der Eintrag im Schluesselbund steht, weil der
  /// gesperrt ist. Nur unter Linux; fuer die Rueckfrage nach dem Knopf.
  bool get nurSchluesselbundOffen =>
      (_echt?.loeschtGanzUndStill ?? false) && (_echt?.nurEintragBlieb ?? false);

  /// Wann [_raeumeRestNach] es wieder versucht. Selten: am Mac fragt jeder
  /// Versuch womoeglich nach dem Passwort. Unter Linux fragt keiner, dort geht
  /// es im letzten Abstand weiter, bis der Schluesselbund offen ist.
  @visibleForTesting
  List<Duration> loeschPausen = const [
    Duration(seconds: 3),
    Duration(seconds: 30),
    Duration(minutes: 5),
  ];

  /// Ob der Speicher das Loeschen der Wallet verweigert hat.
  bool _walletBlieb = false;

  Timer? _restTakt;

  Future<void> _raeumeRestNach([int versuch = 0]) async {
    // Eine neue Identitaet raeumt vorher selbst auf (RealMessengerCore).
    bool vorbei() => _entsorgt || hatIdentitaet;
    if (vorbei()) return;
    final offen = _echt?.eintragBlieb ?? false;
    final immerWieder = _echt?.eintragGehtStill ?? false;
    if (!offen && !_walletBlieb) return;
    if (versuch >= loeschPausen.length && !immerWieder) return;
    _restTakt?.cancel();
    _restTakt = Timer(loeschPausen[min(versuch, loeschPausen.length - 1)], () async {
      if (vorbei()) return;
      await _echt?.loescheEintragNochmal();
      if (_walletBlieb && !vorbei()) await _loescheWalletAblage();
      await _raeumeRestNach(versuch + 1);
    });
  }

  /// Kurz warten (ein beendeter Prozess liesse den Eintrag sonst stehen), aber
  /// nie lange: im Widget-Test antwortet der Kanal gar nicht, und am Mac fragt
  /// er vielleicht erst nach dem Passwort. Das Loeschen selbst laeuft weiter.
  Future<void> _loescheWalletAblage() => walletAblage
      .loesche()
      .then<void>((_) => _walletBlieb = false,
          // Ohne Schluesselspeicher (Tests) liegt auch nichts darin.
          onError: (Object e) => _walletBlieb = e is! MissingPluginException)
      .timeout(const Duration(milliseconds: 300), onTimeout: () {});

  /// Der letzte Lauf von [allesLoeschen] bekam im Browser nicht alles weg: Dateien,
  /// Datenbank oder Fachdatei. Den Rest loescht der naechste Start. Gesagt wird es
  /// nur, wo der Nutzer in Ruhe loescht (notfall.dart, `_loescheInRuhe`): nach dem
  /// Panik-Passwort darf nichts auffallen.
  bool dateienNochDa = false;

  /// Ob [allesLoeschen] gerade laeuft.
  bool _loescht = false;

  /// Der Ausweg, wenn der Schluesselspeicher dauerhaft nicht aufgeht UND die
  /// zwoelf Woerter fehlen ([schluesselspeicherAusweg]): alles loeschen und
  /// von vorn anfangen. Die Oberflaeche fragt vorher.
  Future<void> verwirfUnlesbares() async {
    await allesLoeschen();
    schluesselspeicherZu = false;
    _speicherFehlversuche = 0;
    bereit = true;
    notifyListeners();
  }

  /// Was nach dem Ende der Identitaet auf diesem Geraet geschieht — nach
  /// "alles loeschen" und nach einer Abmeldung (docs/GERAETEABMELDUNG.md).
  /// [walletBleibt]: nach einer Abmeldung, siehe [_nachAbmeldung], und wo der
  /// Kern sie schon mitnimmt, siehe [allesLoeschen].
  Future<void> _vergissIdentitaet({bool walletBleibt = false}) async {
    unawaited(dateien.schliesse()); // Wie in [sperreWieder].
    // ZUERST ALLES, WAS IM SPEICHER STEHT, ohne auf irgendetwas zu warten.
    _vergissZustand();
    // DIE FACHDATEI AUCH HIER, nicht nur im Kern. Der echte Kern loescht sie
    // ueber seinen Schluesselspeicher mit — aber "alles loeschen" ist genau
    // die Stelle, an der ein vergessener Rest am teuersten ist: eine Fachdatei
    // nach dem Panik-Passwort verriete, dass hier eine gesperrte Identitaet
    // war. NICHT DOPPELT, wo der Kern denselben Tresor hat: am Mac fragte der
    // Schluesselbund sonst zweimal nach dem Passwort.
    final t = tresor;
    if (t != null && !identical(_echt?.secretStore, t)) await t.delete();
    // DIE WALLET GEHT MIT. Ohne aufgeschriebene Wallet-Woerter ist ihr Geld
    // danach weg; das sagt die Wallet-Seite beim Anlegen.
    if (!walletBleibt) await _loescheWalletAblage();
    _pruefeAlteDaten();
    await _vergissAnzeige();
    await _wendeSchutzAn();
    notifyListeners();
  }

  /// Vergisst alles, was die Oberflaeche von der Identitaet noch weiss, und sagt
  /// es ihr. WARTET AUF NICHTS: danach steht nichts mehr davon im Speicher, egal
  /// ob Schluesselspeicher, Funk oder Netz noch antworten.
  void _vergissZustand() {
    _vergissPush();
    faktoren = const [];
    ungueltigeFaktoren.clear();
    _vergissWallet();
    walletUnlesbar = false;

    hatIdentitaet = false;
    _pruefeAlteDaten();
    // Nach dem Loeschen gibt es nichts mehr, das gesperrt sein koennte — auch
    // wenn die Fernloeschung waehrend der Sperre ablief.
    gesperrt = false;
    // LIEF DIE FERNLOESCHUNG IM HINTERGRUND AB, blieb die dauerhafte Meldung
    // "Empfangsbereit" stehen, bis jemand BitDM oeffnete: sie behauptete etwas,
    // das nicht mehr stimmte, und verriet, dass hier eben noch eine Identitaet
    // war (Nachpruefung vom 22.12.2026).
    unawaited(_beendeHintergrundempfang());
    meineAdresse = '';
    kontakte = const [];
    gruppen = const [];
    verlaeufe.clear();
    reaktionen.clear();
    stimmen.clear();
    frischePhrase = null;
    letzterFehler = null;
    letzteTechnischeMeldung = null;
    // DIE FRIST GEHOERTE ZUM ALTEN TRESOR. Blieb sie stehen, bekam der naechste
    // seine Vorgabe nicht ([_fuegeHinzu]) und sperrte bei jedem Tabwechsel
    // (Funktionstest vom 25.12.2026, B-008).
    sperrfrist = Duration.zero;
    _nieSperren = false;
    verbindung = ConnectionState.disconnected;
    // ALLES, WAS DIE OBERFLAECHE NOCH IM KLARTEXT HIELT. Vorher blieben
    // Sterne, Suchtreffer, Verteilerlisten und die Einstellungen der alten
    // Identitaet stehen — nach dem Panik-Passwort sah die "frisch
    // installierte" App dann die Themenwahl und die Sterne von vorher.
    _vergissAngezeigtes();
    _fernTakt?.cancel();
    _fernTakt = null;
    _fernLetzteFrist = false;
    fernloeschung = const Fernloeschung();
    fernloeschungBekannt = false;
    fernFrist = null;
    _fernNachfrist = false;
    _verbindeNachAbbruch = false;
    _einmalNachholen.clear();
    _entfernteChats.clear();
    _versandGeleert.clear();
    offeneUnterhaltung = null;
    schwebendeKennung = null;
    schwebenderName = null;
    schwebenderChat = null;
    stapel = null;
    _ungelesen = 0;
    _weggelegtUm = null;
    _tipptIn = null;
    _letzteTippMeldung = null;
    unawaited(Benachrichtigungen.instanz.raeumeAuf(auchFremde: true));
    // Wohin die Meldungen fuehrten, gehoerte der alten Identitaet.
    meldeZiele.vergiss();
    _gemeldeteChats.clear();
    sprungziel = null;
    empfangsHindernis = null;
    _einstellungenBekannt = false;
    einstellungen = const AppPreferences();
    serverBeimStart = null;
    torBeimStart = false;
    neuesteFassung = null;
    ebenAktualisiert = false;
    // Samt dem geladenen Paket: wer hier nachsieht, soll nichts finden.
    unawaited(_update?.vergiss());
    unawaited(Fenster.sprache(null));
    // SOFORT MELDEN, ohne vorher auf das System zu warten: ein Bild dazwischen
    // zeichnete sonst den alten Bildschirm ohne Daten und stuerzte ab. Und der
    // Zettel ist da schon vergessen, sonst holte sich die Oberflaeche die alte
    // Sprache noch einmal von dort und bliebe dabei.
    _anzeigeMerker = null;
    notifyListeners();
  }

  /// NUR IM BROWSER: macht alles zu, bevor dieser Tab an einen anderen abgibt
  /// (core/browser/tab_waechter.dart). Danach ist dieser Zustand nicht mehr zu
  /// gebrauchen, die Seite laedt sich neu.
  ///
  /// Nicht [sperreWieder]: das tut ohne App-Passwort gar nichts. Und nicht
  /// [dispose]: das wartet nicht, bis Verbindung und Datenbank wirklich zu
  /// sind — genau darauf kommt es hier an.
  Future<void> gibAb() async {
    _entsorgt = true;
    _haltTakteAn();
    tresor?.sperre();
    _vergissWallet();
    // Der Kern wartet beim Sperren nicht auf das Netz, hier zaehlt es: der
    // andere Tab soll keine zweite Leitung neben dieser haben.
    try {
      await core.disconnect().timeout(const Duration(seconds: 4));
    } on Object {
      // Dann ohne: die Seite laedt gleich neu.
    }
    await core.lock();
  }

  /// Ob [dispose] schon lief. Ein Kernereignis, das danach noch ankommt
  /// (ein Nachladen, das vor dem Abbau begann), soll ins Leere laufen und
  /// nicht mit "used after being disposed" werfen.
  bool _entsorgt = false;

  @override
  void notifyListeners() {
    if (_entsorgt) return;
    super.notifyListeners();
    // NACH den Horchern: die Oberflaeche stellt dort die Sprache um.
    _meldePlan();
    _meldeVorschau();
    _merkeAnzeige();
  }

  /// Was man sieht, solange BitDM zu ist — siehe app_state_anzeige.dart.
  ///
  /// Wo das Aussehen des Sperrbildschirms liegt. Null in Tests.
  FachAblage? anzeigeAblage;
  AnzeigeMerker? _anzeigeMerker;
  Future<void> _anzeigeLauf = Future<void>.value();
  bool? _gemeldeteVorschau;

  @override
  void dispose() {
    _entsorgt = true;
    _haltTakteAn();
    _verwirfAlleVersande();
    _update?.dispose();
    spieler.dispose();
    unawaited(core.dispose());
    super.dispose();
  }

  /// Alle Wecker aus und keine Ereignisse vom Kern mehr.
  void _haltTakteAn() {
    _wiederverbindung?.cancel();
    _wiederverbindung = null;
    _hintergrundSperre?.cancel();
    _verfallTakt?.cancel();
    _empfangsTimer?.cancel();
    _pushFrist?.cancel();
    _fernTakt?.cancel();
    _restTakt?.cancel();
    _sucheNach?.cancel();
    for (final a in _abos) {
      unawaited(a.cancel());
    }
    _abos.clear();
  }
}

/// Formatiert eine 56-stellige Adresse in Vierergruppen — dieselbe
/// Darstellung, die der Entwurf schon benutzt hat.
/// Ein Beispiel im GENAU SELBEN Format, in dem die App Adressen zeigt und
/// kopiert.
///
/// Es stand hier als fester Text "B3XK-7QMD-2FTV-…" — mit Strichen, waehrend
/// die Zwischenablage die rohe Adresse ohne Striche lieferte. Wer kopierte und
/// einfuegte, sah etwas anderes als das Beispiel und hielt die eingefuegte
/// Adresse fuer falsch. Jetzt kommt es durch dieselbe Funktion wie alles
/// andere und kann nicht mehr auseinanderlaufen.
final String beispielAdresse =
    '${adresseFormatiert('b3xk7qmd2ftv9sln4hrw6jyc8pzb5nkq7wdm3xrv')}…';

String adresseFormatiert(String a) {
  final sb = StringBuffer();
  for (var i = 0; i < a.length; i += 4) {
    if (i > 0) sb.write('-');
    sb.write(a.substring(i, i + 4 > a.length ? a.length : i + 4).toUpperCase());
  }
  return sb.toString();
}
