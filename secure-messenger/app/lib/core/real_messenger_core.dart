// real_messenger_core.dart — der echte Kern hinter dem eingefrorenen Vertrag.
//
// Bisher lief die Oberflaeche gegen FakeMessengerCore. Diese Datei setzt
// dieselbe Schnittstelle mit echter Krypto, echter Datenbank und echtem Relay
// um. Die Oberflaeche merkt vom Wechsel nichts ausser dass es funktioniert.
//
// WAS HIER ZUSAMMENKOMMT
//   secret_store.dart   16 Bytes Entropie -> Seed -> alle Schluessel
//   encrypted_database  verschluesselte Datei mit Sitzungen und Nachrichten
//   signal_store        die vier Speicher, die libsignal verlangt
//   relay_client        Anmeldung, WebSocket, Umschlaege
//   payload.dart        was INNERHALB der Verschluesselung steht
//
// GRUNDREGEL DES VERTRAGS: Netzwerkprobleme werden NICHT geworfen. Sie
// erscheinen als Zustandswechsel auf connectionStateChanges und als
// MessageStatus.failed. Geworfen wird nur bei Bedienfehlern und schlechten
// Eingaben. Wer das umdreht, zwingt jede Stelle der Oberflaeche in einen
// try/catch, den sie nicht sinnvoll behandeln kann.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/dart.dart';
import 'package:libsignal/libsignal.dart';
import 'package:meta/meta.dart';
import 'package:sqlite3/common.dart' show CommonDatabase, SqliteException;

import 'browser/dateisystem.dart';
import 'browser/lager_zugang.dart';
import 'anhang/anhang_empfang.dart';
import 'anhang/anhang_versand.dart';
import 'anhang/lager_client.dart';
import 'anhang/rezept.dart';
import 'anhang/ruhe_datei.dart';
import 'crypto/address.dart';
import 'crypto/bip39.dart';
import 'crypto/key_derivation.dart';
import 'crypto/signal_errors.dart';
import 'crypto/sitzungsdatensatz.dart';
import 'crypto/signal_identity.dart';
import 'crypto/signal_laden.dart';
import 'fern_codewort.dart';
import 'lock/fach_ablage.dart' show restVermerk;
import 'messenger_core.dart';
import 'nah/funk.dart';
import 'nah/leuchtfeuer.dart';
import 'nah/nahbereich.dart';
import 'nah/rucksack.dart' show Reisegrenzen;
import 'nah/wegwahl.dart';
import 'nah/weiterreichen.dart';
import 'net/envelope.dart';
import 'net/netzweg.dart';
import 'net/payload.dart';
import 'net/prekey_bundle_bridge.dart';
import 'net/relay_protocol.dart';
import 'net/relay_client.dart';
import 'secret_store.dart';
import 'store/chat_repository.dart';
import 'store/encrypted_database.dart';
import 'store/gruppen_ablage.dart';
import 'store/instanz_sperre.dart';
import 'store/signal_store.dart';
import 'store/rucksack_ablage.dart';
import 'store/sicherung.dart';
import 'store/sicherung_dazu.dart';
import 'zwischenordner.dart' show pfadTrenner;
import 'store/signal_store_repository.dart';
import 'store/speicherlage.dart';
import 'store/sqlite_zugang.dart';
import 'verbindungstest.dart';
import 'net/eigener_server.dart';
import 'net/geraeteliste.dart';
import 'pruefziffern.dart';

export 'net/geraeteliste.dart' show ListenStand, GeraetAnzeige;

part 'eigene_geraete.dart';
part 'geraeteverwaltung.dart';
part 'gruppen_kern.dart';
part 'leitung.dart';
part 'nachreichen.dart';
part 'serverwechsel.dart';
part 'sitzung_gestoert.dart';

/// Was ein Vermerk vom letzten Loeschen bedeutet ([RealMessengerCore._vermerkGilt]).
enum _Vermerk { nichts, nurEintrag, alles }

class RealMessengerCore implements MessengerCore {
  RealMessengerCore({
    required this.secretStore,
    required this.databasePath,
    required Uri relayUri,
    Uri? relayUriTor,
    Uri? lagerUri,
    RelayClient Function(Uri, SignalIdentity)? relayFactory,
    Nahbereich Function()? nahFactory,
    this.speicherlage = const Speicherlage(),
  }) : _mitgeliefert = relayUri,
       _mitgeliefertTor = relayUriTor,
       _mitgeliefertLager = lagerUri ?? lagerZu(relayUri),
       // Der Analyzer schlaegt `this._relayFactory` vor. Das hiesse, der
       // benannte Parameter hiesse `_relayFactory`, und jeder Aufrufer
       // muesste einen Unterstrich schreiben — bei einem Parameter, den
       // ausschliesslich Tests setzen, waere das eine Aenderung an fremden
       // Dateien fuer nichts.
       // ignore: prefer_initializing_formals
       _relayFactory = relayFactory,
       _nahFactory = nahFactory ?? (() => Nahbereich(funk: Nahfunk()));

  final SecretStore secretStore;
  final String databasePath;

  /// Ob das Geschriebene noch dauerhaft wird. Nur im Browser je anders als
  /// "ja"; hereingereicht wird es nur von Tests.
  final Speicherlage speicherlage;

  /// Der Browser legt nichts mehr dauerhaft ab, meist weil der Platz voll ist.
  /// Dann geht nichts hinaus, und nichts gilt als empfangen: nach dem Neuladen
  /// waere beides nicht geschehen (Funktionstest vom 25.12.2026, B-001).
  bool get speicherKlemmt => speicherlage.klemmt;

  StreamSubscription<bool>? _lageAbo;

  /// Mit wem Nachrichten gerade nicht zu lesen sind (sitzung_gestoert.dart).
  final _gestoert = <String, Stoerung>{};
  late DateTime _umschlaegeSeit;

  /// Wann die Sitzung mit wem erneuert wurde, bis von dort wieder etwas aufging.
  final _erneuertAm = <String, DateTime>{};

  /// Es geht wieder: bestaetigen, was wartete, und nachschicken, was liegt.
  void _nimmSpeicherlage(bool klemmt) {
    if (klemmt) return;
    _relay?.bestaetigeOffene();
    _stosseNachversandAn();
    // UND WAS KEINE NACHRICHT IST: eine Anfrage ging sonst erst mit dem naechsten
    // Verbinden hinaus (Funktionstest vom 25.12.2026, B-017). Nur die, die noch nie
    // draussen waren; an die anderen erinnert schon [_wiederholeKontaktanfragen].
    if (_relayOffen) _chats?.ungesendeteAnfragen().forEach(_frageAn);
  }

  /// Der Relay, den diese App mitbringt (main.dart, `relayBasis`).
  final Uri _mitgeliefert;
  final Uri? _mitgeliefertTor;
  final Uri _mitgeliefertLager;

  /// Der Relay, den jemand in den Einstellungen gewaehlt hat, oder null fuer
  /// den mitgelieferten (serverwechsel.dart). Liegt in der verschluesselten
  /// Datenbank, gilt also nur, solange sie offen ist.
  EigenerServer? _eigener;

  /// Waehrend umgestellt wird, verbindet sich niemand dazwischen.
  var _wechseltServer = false;

  /// Der Relay, der gerade gilt.
  Uri get relayUri => _eigener?.relay ?? _mitgeliefert;

  /// Derselbe Relay als Onion-Dienst — benutzt, wenn "Tor" an ist. Dann
  /// verlaesst die Verbindung das Tor-Netz gar nicht erst, und es gibt keinen
  /// Ausgangsknoten, der sie sieht. Fuer Anmeldevermerk und Zwischenlager
  /// gilt weiter [relayUri]: es ist derselbe Server unter zweiter Adresse,
  /// kein neuer — sonst meldete sich die App dort neu an und verwarf dabei
  /// alle Einmal-Prekeys (siehe relay_wechsel_test.dart).
  ///
  /// NUR FUER DEN MITGELIEFERTEN: einen eigenen erreicht BitDM ueber einen
  /// Tor-Ausgang, oder es steht gleich seine .onion-Adresse da.
  Uri? get relayUriTor => _eigener == null ? _mitgeliefertTor : null;

  /// Im Browser gibt es weder SOCKS noch .onion-Aufloesung: dort bleibt die
  /// Einstellung "Tor" wirkungslos, statt die Verbindung auf eine Adresse zu
  /// legen, die der Browser nie erreicht (und die CSP ohnehin sperrt).
  static const bool _imBrowser = bool.fromEnvironment('dart.library.js_interop');
  bool get _torAn => _prefs.tor && !_imBrowser;

  Uri get _relayWeg => (_torAn && relayUriTor != null) ? relayUriTor! : relayUri;

  /// Wo die grossen Anhaenge liegen.
  ///
  /// Wird aus [relayUri] abgeleitet, wenn nichts dasteht — aber NIE aus dem,
  /// was der Relay in seiner Antwort mitschickt. Sonst koennte ein
  /// uebernommener Relay die Uploads auf einen fremden Rechner umlenken.
  Uri get lagerUri {
    final e = _eigener;
    return e == null ? _mitgeliefertLager : lagerZu(e.relay);
  }

  /// Woher der Relay-Client kommt — null heisst "der echte".
  ///
  /// FRUEHER STAND HIER EIN STANDARDWERT IM INITIALISIERER, und der ging
  /// nicht mehr: der echte Client bekommt seine Geraetekennung beim Bauen
  /// mit, und die steht erst fest, wenn die Datenbank offen ist. Im
  /// Initialisierer gibt es weder `this` noch die Kennung. Deshalb wird der
  /// Standardfall erst in [_neuerRelay] gebaut — eine hereingereichte Fabrik
  /// (die Tests) merkt davon nichts und bekommt weiter genau ihre zwei
  /// Argumente.
  final RelayClient Function(Uri, SignalIdentity)? _relayFactory;

  /// Woher der Nahbereich kommt — hereingereicht wie [_relayFactory].
  ///
  /// ZWEI GRUENDE, und der erste ist der wichtigere: ohne diesen Haken laesst
  /// sich der ganze Anschluss nur mit zwei Telefonen pruefen. Mit ihm reicht
  /// ein Nahbereich ueber einer Funk-Attrappe, und die Wegwahl, der Eingang und
  /// das Zeichen an der Nachricht sind am Schreibtisch zu messen.
  ///
  /// Der zweite: eine Fabrik statt eines fertigen Objekts, damit fuer jemanden,
  /// der Bluetooth nie einschaltet, auch nichts Bluetooth-Foermiges entsteht.
  final Nahbereich Function() _nahFactory;

  /// Wie viele One-Time-Prekeys vorgehalten werden.
  ///
  /// Jeder erlaubt genau einen Sitzungsaufbau mit der zusaetzlichen
  /// Absicherung. Sind sie alle, funktioniert X3DH weiter, nur etwas
  /// schwaecher — deshalb ist ein leerer Vorrat kein Notfall, aber es soll
  /// nicht dauernd vorkommen.
  static const int preKeyVorrat = 100;
  static const int preKeyUntergrenze = 20;

  /// Kyber-Einmalschluessel (PQXDH, seit 2.0.0).
  ///
  /// Kleiner als der EC-Vorrat: ein Kyber-Record wiegt auf dem Geraet rund
  /// 4,8 KB, beim Relay 1,6 KB je Schluessel (EC: 33 Byte). Ist der Vorrat
  /// leer, gibt der Relay den Last-Resort-Schluessel aus — die Sitzung hat
  /// dann trotzdem PQXDH, nur ohne Einmal-Kyber; gegen ein erneutes
  /// Einspielen schuetzt dann die Tripel-Liste (signal_store.dart).
  static const int kyberVorrat = 40;
  static const int kyberUntergrenze = 5;

  /// Wie viele Einmalschluessel hoechstens lokal liegen bleiben.
  ///
  /// SEIT 2.0.0 WIRD NUR NOCH NEUES HOCHGELADEN ([_meldeAn]): ein
  /// Einmalschluessel, den der Relay schon einmal hatte, geht nie wieder hin —
  /// er koennte dort schon ausgegeben sein, und dann bauten zwei Gegenstellen
  /// ihre Sitzung auf demselben. Lokal muss er aber bleiben, solange eine
  /// Erstnachricht dagegen unterwegs sein kann. Ohne Grenze wuchse der Bestand
  /// mit jedem Nachschub; die aeltesten gehen zuerst (kleinste Nummer).
  static const int preKeyHoechstzahl = 400;
  static const int kyberHoechstzahl = 100;

  /// So viele nimmt der Relay je Anmeldung (relay_server.py,
  /// OTK_MAX_JE_BUENDEL und KYBER_OTK_MAX_JE_BUENDEL). Mehr lehnt er ganz ab
  /// (422), und das bei jedem Versuch wieder. Lokal liegen mehr
  /// ([preKeyHoechstzahl]), also gehen nur die neuesten hin.
  static const int preKeyJeAnmeldung = 200;
  static const int kyberJeAnmeldung = 50;

  /// Wie oft der signierte EC-Prekey und der Last-Resort-Kyber-Prekey
  /// erneuert werden.
  ///
  /// Bis 1.9.x wurde der signierte Prekey NIE erneuert (Audit 16.10.2026,
  /// LS-4): eine Erstnachricht ohne Einmalschluessel blieb damit fuer immer
  /// angreifbar, sobald das Geraet spaeter in falsche Haende geraet. Signal
  /// erneuert in derselben Groessenordnung.
  static const Duration schluesselErneuerung = Duration(days: 7);

  /// Wie lange ein ersetzter Schluessel noch liegen bleibt.
  ///
  /// Eine Erstnachricht kann gegen den alten Schluessel unterwegs sein — der
  /// Relay haelt Umschlaege bis zu 14 Tage. 30 Tage nach der Ersetzung sind
  /// also reichlich. Erst danach wird er geloescht, und erst damit ist die
  /// Vorwaertssicherheit fuer die Erstnachrichten dagegen hergestellt.
  static const Duration schluesselAufbewahrung = Duration(days: 30);

  /// Wie lange die Geraeteliste eines Kontakts ohne Nachfrage gilt.
  ///
  /// GESETZT, NICHT GEMESSEN — Spezifikation §12.2 sagt das ausdruecklich, und
  /// deshalb steht der Wert als Konstante hier und nicht als 6 mitten im Code.
  ///
  /// Zu kurz kostet Anfragen: ein `?nur_geraete=1` je Kontakt und Fenster sind
  /// 4 am Tag, bei 50 Kontakten 200 gegen den IP-Eimer des Relays (120 Stoss,
  /// 2/s Nachschub) — `py -c "print(200/2/60)"` -> 1.67 Minuten Nachschub, also
  /// unkritisch. Zu lang laesst ein neu aufgesetztes Geraet der Gegenstelle
  /// lange stumm: es bekommt nichts, bis es selbst einmal schreibt.
  static const Duration geraeteFenster = Duration(hours: 6);

  /// Wie lange nach einem GESCHEITERTEN Auffrischen gewartet wird.
  ///
  /// Der Ausgleich zwischen zwei Fehlern: ohne Vermerk kostete jede einzelne
  /// Nutzlast zwei /prekey-Abrufe gegen denselben IP-Eimer, mit vollem Vermerk
  /// bliebe ein neu gemeldetes Geraet sechs Stunden unbeliefert.
  static const Duration geraeteWiederholung = Duration(minutes: 5);

  /// Wie viele Geraete einer Adresse der Client hoechstens beliefert.
  ///
  /// DIESELBE ZAHL WIE `GERAETE_MAX` IM RELAY (relay_server.py, Vorgabe 5,
  /// Spezifikation §6) — und sie muss AUCH HIER stehen. Eine Grenze
  /// durchzusetzen ist Sache dessen, der ihr nicht traut: ein feindlicher
  /// Relay liefert auf `/prekey` beliebig viele Geraetezeilen, und der Client
  /// baut zu jeder eine Sitzung und verschluesselt jede Nachricht dagegen.
  ///
  /// Aufsteigend nach `device_id` geschnitten, weil der Relay so ausliefert
  /// (§3.3) und weil Geraet 1 dadurch nie herausfaellt.
  ///
  /// Setzt der Betreiber seinen Relay hoeher, sehen aeltere Clients die
  /// zusaetzlichen Geraete nicht — das ist die richtige Richtung des
  /// Irrtums: zu wenige Kopien sind ein sichtbarer Ausfall, zu viele ein
  /// stiller Ressourcenschaden.
  static const int geraeteMax = 5;

  /// Die groesste Geraetekennung, die libsignal annimmt.
  ///
  /// `ProtocolAddress` der offiziellen libsignal (0.105) wirft bei allem
  /// ausserhalb von 1..127 ("Invalid device ID ... (must be 1-127)"). Bis 1.9.x
  /// vergab BitDM fuer Zweitgeraete Zufallszahlen bis 2^31 — mit der
  /// offiziellen Bibliothek koennte so ein Geraet weder senden noch empfangen
  /// (Befund vom 16.10.2026). Bestehende Zweitgeraete ziehen beim ersten
  /// Verbinden mit 2.0.0 auf eine neue Kennung um ([_ermittleGeraetId]).
  static const int geraeteKennungMax = 127;

  /// Der Fehlergrund des Relays, wenn ein Zielgeraet nicht (mehr) existiert.
  ///
  /// Als Konstante, weil daran eine Entscheidung haengt (Sitzung wegwerfen)
  /// und ein Tippfehler sie stillschweigend abschaltete.
  static const String zielgeraetUnbekannt = 'Zielgeraet unbekannt';

  /// Der Fehlergrund des Relays, wenn es die ganze Adresse nicht (mehr) gibt.
  static const String zieladresseUnbekannt = 'Zieladresse unbekannt';

  /// Der Fehlergrund des Relays, wenn er einen Absender bremst
  /// (relay_server.py `msg_limit_ok`, `live_limit_ok`).
  ///
  /// Daran haengt der Wecker [_relayHatGebremst]. Als Konstante aus demselben
  /// Grund wie [zielgeraetUnbekannt].
  static const String relayBremst = 'zu viele Nachrichten';

  /// Wie lange nach einer Bremse des Relays gewartet wird, bis der
  /// Nachversand von selbst wieder anlaeuft — beim ersten Mal.
  ///
  /// GESETZT, NICHT GEMESSEN, aber an der Bremse ausgerichtet: der Eimer je
  /// Absender fuellt sich mit 6 Rahmen je Sekunde nach (relay_server.py
  /// `MSG_REFILL_PER_SEC`). Drei Sekunden sind 18 Rahmen — eine
  /// Gruppennachricht an 18 Mitglieder.
  static const Duration bremsPauseAnfang = Duration(seconds: 3);

  /// Laenger wird nicht gewartet, auch wenn der Relay weiter bremst.
  static const Duration bremsPauseHoechstens = Duration(minutes: 1);

  /// Der Fehlergrund des Relays, wenn fuer ein Zielgeraet (oder fuer diesen
  /// Absender dort) kein Platz mehr ist (relay_server.py `platz_frei`).
  ///
  /// Seit 22.12.2026 weist der Relay dann die NEUE Nachricht ab; vorher
  /// loeschte er still die aelteste wartende. Der Text ist alt und bleibt:
  /// Apps bis 2.2.0 lassen die Nachricht darauf liegen.
  static const String relayPlatzVoll = 'Warteschlange voll';

  /// Wie lange ein volles Zielgeraet nach der ersten Absage in Ruhe gelassen
  /// wird. Danach verdoppelt es sich bis [platzPauseHoechstens].
  ///
  /// VIEL LAENGER ALS BEI DER BREMSE, aus zwei Gruenden. Der Platz wird erst
  /// frei, wenn das Geraet seine Post abholt, und das sind Stunden, nicht
  /// Sekunden. Und jede abgewiesene Nachricht hat schon einen Kettenschluessel
  /// der Sitzung verbraucht: die Gegenstelle ueberspringt hoechstens rund 2000,
  /// danach waere die Sitzung kaputt.
  static const Duration platzPauseAnfang = Duration(minutes: 1);
  static const Duration platzPauseHoechstens = Duration(minutes: 30);

  /// Wie lange einzelnen Geraeten etwas nachgeschickt wird ([Nachzuegler]) —
  /// so lange, wie der Relay eine wartende Nachricht aufhebt.
  static const Duration nachzueglerFrist = Duration(days: 14);

  /// So lange laesst sich eine hochgeladene Datei noch hinterherschicken. Das
  /// Lager loescht nach vierzehn Tagen; einer davon ist zum Abholen.
  static const Duration anhangHaeltBis = Duration(days: 13);

  EncryptedDatabase? _db;

  /// NUR FUER TESTS: die offene Datenbank.
  ///
  /// Damit ein Test einen Zustand herstellen kann, den es im Betrieb nur bei
  /// einer Installation aus einer aelteren Fassung gibt — etwa einen
  /// fehlenden Anmelde-Vermerk.
  @visibleForTesting
  EncryptedDatabase get datenbankFuerTest => _db!;

  /// Die Ablage, um einen Zustand herzustellen, den der Kern selbst noch
  /// nicht erzeugt — etwa eine Nachricht mit `ueberNaehe`, solange die
  /// Wegwahl noch nicht am Nachrichtenweg haengt.
  @visibleForTesting
  ChatRepository get ablageFuerTest => _chats!;

  /// Der Signal-Speicher im Arbeitsspeicher — dort laege eine eingeschleuste
  /// Sitzung, BEVOR sie festgeschrieben wird. Ein Test, der nur die Datei
  /// ansieht, saehe sie erst nach dem naechsten Festschreiben.
  @visibleForTesting
  BitdmSignalStore get signalStoreFuerTest => _store!;

  SignalStoreRepository? _signalRepo;
  ChatRepository? _chats;
  BitdmSignalStore? _store;
  RelayClient? _relay;
  StreamSubscription<RelayEvent>? _relayAbo;

  Nahbereich? _nah;
  StreamSubscription<NahUmschlag>? _nahAbo;
  StreamSubscription<NahSonderpost>? _nahPostAbo;
  StreamSubscription<String>? _nahDaAbo;

  /// Traegt Pakete fuer andere. Nur da, solange "Fuer andere weiterreichen" an
  /// und die Ablage offen ist.
  Weiterreichen? _weiter;
  DatenbankRucksack? _rucksack;
  StreamSubscription<Reisepost>? _reiseAbo;
  StreamSubscription<String>? _reiseZugestelltAbo;

  /// Das X25519-Geheimnis je Kontakt, einmal gerechnet.
  ///
  /// Es haengt an zwei Identitaeten, und die aendern sich nicht. Es bei jedem
  /// Aufsetzen neu zu rechnen hiesse, bei vierzig Kontakten vierzig
  /// Kurvenmultiplikationen zu machen, nur weil jemand einen Kontakt
  /// hinzugefuegt hat.
  final _nahGeheimnisse = <String, Uint8List>{};

  /// Die Warteschlange fuer das Auf- und Abbauen des Nahbereichs.
  ///
  /// Zwei Aenderungen kurz hintereinander — Kontakt hinzufuegen, gleich darauf
  /// Anwesenheit umschalten — wuerden sonst ineinanderlaufen: `starte` haelt
  /// zuerst an und baut dann ueber mehrere Wartepunkte auf, und der zweite
  /// Durchlauf raeumte dem ersten die Abonnements unter den Fuessen weg.
  Future<void> _nahLauf = Future<void>.value();

  /// Die Kontaktliste, mit der der Funk gerade laeuft.
  ///
  /// Der Vergleichspunkt in [_setzeNaheAuf]. Er steht HIER und nicht bei den
  /// Aufrufern, weil sonst jeder von ihnen selbst wissen muesste, ob seine
  /// Aenderung den Nahbereich ueberhaupt angeht — und der Empfangsweg weiss es
  /// nicht: dort steht erst nach dem Schreiben fest, ob ein Kontakt
  /// dazugekommen ist.
  ///
  /// null heisst "der Funk laeuft nicht", nicht "keine Kontakte". Der
  /// Unterschied entscheidet, ob nach dem Aufschliessen wieder angefangen
  /// wird; deshalb geht jedes Anhalten ueber [_haltNahe].
  String? _nahStand;

  /// Der Nachversand laeuft nacheinander, nie zweimal gleichzeitig.
  ///
  /// Tauchen zwei Kontakte im selben Augenblick auf, laesen zwei Laeufe
  /// dieselbe Liste — beide sehen dieselbe Nachricht auf "sending" stehen, und
  /// beide schicken sie. Dieselbe Kette wie bei [_nahLauf]: der zweite Lauf
  /// faengt an, wenn der erste durch ist, und findet dann nur noch, was
  /// wirklich liegengeblieben ist.
  Future<void> _nachversandLauf = Future<void>.value();

  /// Was gerade hinausgeht: eigene Nachrichten (`n:`) und Eintraege des
  /// Ausgangs (`a:`). Siehe [_einAnlaufZurZeit].
  final _imVersand = <String>{};

  /// Was der Nachversand uebersprungen hat, weil es gerade hinausging.
  final _uebersprungen = <String>{};

  /// EIN LIBSIGNAL-VORGANG ZUR ZEIT. Siehe [_signalExklusiv].
  Future<void> _signalLauf = Future<void>.value();

  /// Die Kennung DIESES Geraets an dieser Adresse. Null = noch nicht ermittelt.
  ///
  /// Sie haengt am [databasePath] und ist damit je Installation eine eigene —
  /// genau wie `registration_id`. NICHT aus dem Seed abgeleitet: abgeleitet
  /// waeren beide Geraete gleich, und das ist genau der Fehler, den das ganze
  /// Vorhaben behandelt.
  int? _geraetId;

  /// Wie viele Geraete diese Adresse beim Relay hat — null, solange niemand
  /// gefragt hat.
  ///
  /// Fuer den Identitaetsbildschirm. Es gibt KEINEN Widerruf: wer die zwoelf
  /// Woerter hat, bekommt von jedem Absender eine eigene Kopie jeder
  /// Nachricht, und abmelden laesst sich ein Geraet nicht (Spezifikation §6).
  /// Diese Zahl ist die einzige Stelle, an der ein unsichtbarer Mitleser
  /// sichtbar wird — deshalb ist ihre Anzeige verpflichtend und nicht Kuer.
  int? _geraeteZahl;

  int? get geraeteZahl => _geraeteZahl;

  /// Der Relay hat DIESES Geraet endgueltig abgewiesen — die Adresse hat schon
  /// [geraeteMax] Geraete (HTTP 507, Spezifikation §6), oder sie ist gesperrt
  /// (seit 22.12.2026; welches von beiden, sagt [relayAbsage]).
  ///
  /// KEIN NETZFEHLER, UND DESHALB EINE EIGENE ZAHL. Der Relay hat 507 statt
  /// 429 gerade deswegen gewaehlt: "das ist keine Bremse, die nachgibt". Ohne
  /// diese Angabe sieht die App wie ein Funkloch aus — dauerhaft "keine
  /// Verbindung" — und der Wiederverbindungszeitgeber laeuft bis in alle
  /// Ewigkeit gegen eine Antwort, die sich nie aendert.
  bool _abgewiesen = false;

  /// Ob `_ermittleGeraetId` in DIESEM Verbindungsversuch schon gefragt hat und
  /// der Relay Geraete kennt. Nur, damit die Geraeteliste nicht dieselbe
  /// Frage noch einmal stellt (jede kostet eine Marke der Herkunftsbremse).
  bool _relayKenntGeraete = false;

  bool get abgewiesen => _abgewiesen;

  /// Warum der letzte Verbindungsversuch scheiterte, wenn der Relay es GESAGT
  /// hat — null bei einem gewoehnlichen Netzfehler und solange alles laeuft.
  ///
  /// BLEIBT STEHEN, WAEHREND NEU VERSUCHT WIRD: sonst verschwaende der Hinweis
  /// in der Chatliste bei jedem Versuch fuer eine Sekunde.
  RelayAbsage? _absage;
  RelayAbsage? get relayAbsage => _absage;

  /// Wie lange es sich lohnt zu warten, bevor wieder geklopft wird — die Zahl
  /// des Relays, sonst eine passende. Null: der gewoehnliche Abstand.
  Duration? _absageWarten;
  Duration? get relayWarten => _absageWarten;

  /// Laenger wird nicht gewartet, auch wenn der Relay mehr verlangt: die Sperre
  /// gegen zu viele neue Konten rechnet in Tagen, aber ein Handy wechselt das
  /// Netz, und dann ginge es sofort.
  static const Duration relayWartenHoechstens = Duration(hours: 1);

  /// WER SCHON EINMAL ANGEMELDET WAR, wartet bei "voll" und "zu viele neue
  /// Adressen" nur so lange. Beides trifft nur Unbekannte, also spricht hier
  /// ein Ersatz-Relay, der dieses Geraet nicht kennt, und der eigentliche kann
  /// gleich zurueck sein.
  static const Duration relayWartenBekannt = Duration(minutes: 5);

  void _merkeAbsage(Object? fehler) {
    final a = fehler is RelayException ? fehler.absage : null;
    _absage = a;
    // ZWEI SIND ENDGUELTIG, bis jemand etwas tut: volle Geraeteliste und
    // Sperre. Dagegen klopft der Wecker nicht an.
    _abgewiesen = a == RelayAbsage.geraeteVoll || a == RelayAbsage.gesperrt;
    var w = fehler is RelayException ? fehler.warten : null;
    w ??= switch (a) {
      RelayAbsage.gebremst => const Duration(seconds: 10),
      RelayAbsage.neueKonten || RelayAbsage.relayVoll => relayWartenHoechstens,
      _ => null,
    };
    final hoechstens = switch (a) {
      RelayAbsage.neueKonten || RelayAbsage.relayVoll
          when _db?.meta('relay_zuletzt_online') != null =>
        relayWartenBekannt,
      _ => relayWartenHoechstens,
    };
    _absageWarten = a == null
        ? null
        : w != null && w > hoechstens
            ? hoechstens
            : w;
  }

  // ═══════════════════════════ Geraeteliste (geraeteverwaltung.dart)
  //
  // Der Zustand der Geraeteabmeldung (docs/GERAETEABMELDUNG.md). Die Logik
  // steht in der Erweiterung `Geraeteverwaltung`; hier nur, was sie sich
  // merken muss.

  /// Der Geraeteschluessel dieser Installation (meta `geraeteschluessel`).
  PrivateKey? _geraeteSchluessel;

  /// Schluessel fuer die verschluesselte Info je Geraet (aus den Woertern).
  Uint8List? _infoSchluessel;

  /// Die gepruefte Geraeteliste je Adresse, null = keine. Spiegel von meta
  /// `geraeteliste:<adresse>`.
  final _listen = <String, Geraeteliste?>{};

  /// Wann dieses Geraet zuletzt von sich aus eine neue Fassung unterschrieb,
  /// um eine verlorene zu ersetzen (§13).
  DateTime? _listeErneuert;

  /// Wann die bekannte Liste einer Gegenstelle zuletzt als Beleg beim Relay
  /// eingereicht wurde, und wann wegen einer Erstnachricht mit fremdem
  /// Schluessel nachgesehen (§13).
  final _belegGereicht = <String, DateTime>{};
  final _fremdGefragt = <String, DateTime>{};

  /// Wann die Liste einer Gegenstelle zuletzt nachgeladen wurde, weil Post
  /// von einem unbekannten Geraet kam.
  final _listeGefragt = <String, DateTime>{};

  /// Was Stempel je Adresse angekuendigt haben (docs/GERAETEABMELDUNG.md
  /// §12.3 Regel 2), null = nichts Offenes. Spiegel von meta
  /// `geraeteliste_ank:<adresse>`.
  final _ankuendigungen = <String, Ankuendigung?>{};

  /// Laufende Nachfragen nach der Liste einer Adresse — eine je Adresse.
  final _listenAbrufe = <String, Future<void>>{};

  /// Wann die Liste einer Adresse wieder nachgeladen werden darf, weil ein
  /// Stempel mehr kennt (§12.3). Getrennt von [_listeGefragt], siehe
  /// `_holeListeNach`.
  final _stempelGefragt = <String, DateTime>{};

  /// Wann die eigene Liste zuletzt an eine Adresse nachgeschickt wurde
  /// (Heilen, §12.3 Regel 4).
  final _listeNachgeschickt = <String, DateTime>{};

  /// "adresse:geraet" -> bis wann es uebersprungen wird, weil der Relay es
  /// nicht kannte, obwohl es in der signierten Liste steht (§12.5 c).
  final _relayKenntNicht = <String, DateTime>{};

  /// Die Epoche der eigenen Liste, die der Relay zuletzt NICHT auslieferte
  /// (§12.4) — null, wenn er liefert, was wir kennen.
  int? _relayVerschweigt;

  /// Ob der Server Daten verloren hat und dieses Geraet deshalb nicht
  /// weiterkommt (docs/GERAETEABMELDUNG.md §13): er fuehrt eine aeltere
  /// Geraeteliste ohne es, oder er hat einen Beleg fuer eine neuere ohne es.
  /// Welches Geraet bleibt, entscheidet der Nutzer ([setzeZurueck]).
  bool get listeBeimServerAelter => _listeBeimServerAelter;
  bool _listeBeimServerAelter = false;

  /// Bis zu welcher eigenen Epoche schon mit dem Relay verglichen wurde.
  int? _verglichenBis;

  /// Ab wann ein FEHLENDER Geraetenachweis abgewiesen wird — am Buendel
  /// (§12.5 a) und an der Erstnachricht (§12.5 b). Ein FALSCHER wird immer
  /// abgewiesen, und ein fehlender auch hier schon von jedem Geraet, das
  /// frueher einen brachte (`_nachweisVon`). Fassungen vor 2.0.1 signieren
  /// nichts; Pflicht fuer alle, sobald sie keiner mehr benutzt. Fuer Tests
  /// umschaltbar.
  @visibleForTesting
  static bool geraeteNachweisPflicht = false;

  var _geraeteStand = ListenStand.unbekannt;
  final _geraeteCtl = StreamController<ListenStand>.broadcast();
  Uint8List? _hinzufuegeCode;
  DateTime? _hinzufuegeBis;
  Timer? _hinzufuegeTakt;
  int? _zuletztHinzugefuegt;
  bool _pruefeLaeuft = false;
  Timer? _beitrittsTimer;
  DateTime? _beitrittBis;
  ({DateTime zeit, String? von})? _abmeldung;

  /// Ob dieses Geraet abgemeldet wurde und die alten Daten noch daliegen. Gilt
  /// auch nach einem Neustart, dann aber ohne [abmeldung]: die Woerter sind weg,
  /// und von welchem Geraet es kam, soll nicht unverschluesselt herumliegen.
  bool get warAbgemeldet => _warAbgemeldet;
  bool _warAbgemeldet = false;

  /// Was die eigenen Geraete einander noch zu sagen haben
  /// (eigene_geraete.dart).
  final _abgleich = _Abgleichstand();

  /// Lebt die Leitung, und wen kennt der Relay nicht (leitung.dart).
  final _leitung = _Leitungsstand();

  var _conn = ConnectionState.disconnected;

  AppPreferences _prefs = const AppPreferences();
  var _hatIdentitaet = false;

  final _connCtl = StreamController<ConnectionState>.broadcast();
  final _incoming = StreamController<Message>.broadcast();
  final _status = StreamController<MessageStatusUpdate>.broadcast();
  final _contacts = StreamController<ContactEvent>.broadcast();
  final _anhangStand = StreamController<AnhangFortschritt>.broadcast();
  final _anhangWechsel = StreamController<AnhangEintrag>.broadcast();
  final _verlaufWechsel = StreamController<String>.broadcast();
  final _tippen = StreamController<TippMeldung>.broadcast();
  final _gruppenWechsel = StreamController<String>.broadcast();
  final _zufall = Random.secure();

  /// Wie lange eine Quittung wartet, bevor sie hinausgeht.
  ///
  /// ZUFAELLIG VERZOEGERT. Eine Zustellquittung, die im selben Augenblick
  /// zurueckgeht, in dem die Nachricht ankam, verbindet fuer den Relay
  /// Absender und Empfaenger ueber die Zeit — selbst dann, wenn er den
  /// Absender gar nicht kennt (Martiny u. a., "Improving Signal's Sealed
  /// Sender", NDSS 2021: genau so liessen sich Gespraechspartner zuordnen).
  /// 0,3 bis 2,5 Sekunden verwischen das, ohne dass ein Mensch auf seinen
  /// Haken wartet. Fuer Tests austauschbar.
  late Duration Function() quittungsVerzug =
      () => Duration(milliseconds: 300 + _zufall.nextInt(2200));

  LagerClient? _lagerClient;

  // ═════════════════════════════════════════ Anhaenge verschluesselt ablegen

  /// Der Ablageschluessel der Anhangdateien (KeyDerivation.attachmentInfo).
  ///
  /// NUR SOLANGE ENTSPERRT. Gesetzt in [_oeffne], mit Nullen ueberschrieben
  /// und vergessen in [lock], [wipeEverything] und [dispose] — wie der
  /// Datenbankschluessel, der mit der geschlossenen Datenbank faellt. Ohne
  /// ihn sind die Dateien unter anhaenge/ Rauschen.
  Uint8List? _ruheSchluessel;

  /// Zaehlt jedes Sperren mit. Eine Arbeit, die vor dem Sperren begann und
  /// danach endet (Entschluesseln einer grossen Datei), erkennt daran, dass
  /// ihr Ergebnis nicht mehr herausgegeben werden darf.
  int _ruheLauf = 0;

  /// Die ausgegebenen Klartextdateien: Pfad der Kopie → Pfad der Quelle.
  ///
  /// Die Quelle steht dabei, damit eine geloeschte oder verfallene Nachricht
  /// auch ihre Klartextkopien mitnimmt ([_loescheDateien]).
  final Map<String, String> _klarDateien = {};

  Future<RuheUmstellung> _umstellung =
      Future.value(const RuheUmstellung(umgestellt: 0, offen: 0));

  /// Die laufende oder letzte Umstellung alter Klartextdateien — fuer Tests.
  @visibleForTesting
  Future<RuheUmstellung> get anhangUmstellung => _umstellung;

  Directory get _anhangOrdner =>
      Directory('${File(databasePath).parent.path}/anhaenge');

  /// Wo entschluesselte Anhaenge kurz liegen.
  ///
  /// UNTER anhaenge/ UND NICHT im Zwischenverzeichnis des Systems, aus zwei
  /// Gruenden:
  ///   * ANDROID: "mit einer anderen App oeffnen" geht ueber den
  ///     FileProvider, und der gibt ausschliesslich files/anhaenge/ frei
  ///     (res/xml/dateipfade.xml). Aus dem cache-Ordner koennte keine andere
  ///     App lesen.
  ///   * RECHNER: das Zwischenverzeichnis ist dort das des ganzen Benutzers
  ///     (%TEMP%). Der Ordner der App (getApplicationSupportDirectory) ist
  ///     wenigstens nicht der Sammelplatz fuer alles.
  /// Die Umstellung alter Dateien ([RuheDatei.stelleAltbestandUm]) sieht nur
  /// Dateien direkt in anhaenge/ an und laesst diesen Unterordner aus.
  ///
  /// UNTER LINUX IM ARBEITSSPEICHER, wenn es geht: siehe [klarOrdnerFuer].
  /// Laesst sich der Ordner dort nicht anlegen (fremdes oder kaputtes
  /// `XDG_RUNTIME_DIR`), bleibt es beim alten Ort — Oeffnen darf daran nicht
  /// scheitern. Einmal gewaehlt, bleibt die Wahl fuer diesen Kern.
  Directory get _klarOrdner {
    final schon = _klarOrdnerWahl;
    if (schon != null) return schon;
    final linux = !_imBrowser && Platform.isLinux;
    var d = klarOrdnerFuer(databasePath,
        linux: linux, umgebung: linux ? Platform.environment : const {});
    if (d.path != _alterKlarOrdner.path) {
      try {
        d.createSync(recursive: true);
      } on FileSystemException {
        d = _alterKlarOrdner;
      }
    }
    return _klarOrdnerWahl = d;
  }

  Directory? _klarOrdnerWahl;

  /// Wo die Kopien bis 23.11.2026 auch unter Linux lagen — und weiter auf
  /// Android und Windows liegen.
  Directory get _alterKlarOrdner => Directory('${_anhangOrdner.path}/.klar');

  /// Der Ordner fuer entschluesselte Kopien zu [databasePath].
  ///
  /// LINUX: `$XDG_RUNTIME_DIR` (meist `/run/user/UID`) ist ein tmpfs, gehoert
  /// nur dem Benutzer (0700) und verschwindet beim Abmelden und Neustart.
  /// Bis 23.11.2026 lag die Kopie unter ~/.local/share/.../anhaenge/.klar auf
  /// der Platte, und weil es unter Linux keinen Haken fuers Schliessen des
  /// Fensters gibt, blieb sie dort bis zum naechsten Start der App
  /// (Sicherheitsbewertung vom 23.11.2026, SEC-M2). Je Datenbank ein eigener
  /// Unterordner, damit zwei Installationen (oder Tests) einander nicht
  /// aufraeumen. Fehlt die Variable oder der Ordner, bleibt es beim alten Ort.
  @visibleForTesting
  static Directory klarOrdnerFuer(String databasePath,
      {required bool linux, required Map<String, String> umgebung}) {
    final laufzeit = umgebung['XDG_RUNTIME_DIR'] ?? '';
    if (linux && laufzeit.isNotEmpty && Directory(laufzeit).existsSync()) {
      // FNV-1a ueber den Pfad: nur ein stabiler, kurzer Name, kein Geheimnis.
      var h = 0xcbf29ce4;
      for (final b in utf8.encode(File(databasePath).absolute.path)) {
        h = ((h ^ b) * 0x01000193) & 0xffffffff;
      }
      return Directory(
          '$laufzeit/bitdm-klar-${h.toRadixString(16).padLeft(8, '0')}');
    }
    return Directory('${File(databasePath).parent.path}/anhaenge/.klar');
  }

  /// Eine Kopie des Ablageschluessels fuer genau eine Arbeit. Wirft, wenn
  /// gesperrt.
  Uint8List _ruheKopie() {
    final k = _ruheSchluessel;
    if (k == null) throw const NotInitializedException();
    return Uint8List.fromList(k);
  }

  @override
  Future<Uint8List?> walletAblageSchluessel() async {
    final k = _ruheSchluessel;
    if (k == null) return null;
    final kopie = Uint8List.fromList(k);
    try {
      return await KeyDerivation.walletKeyFrom(kopie);
    } finally {
      kopie.fillRange(0, kopie.length, 0);
    }
  }

  @override
  Future<String?> walletVermerke() async =>
      (_db ?? (throw const NotInitializedException())).meta('wallet_zahlungen');

  @override
  Future<void> setzeWalletVermerke(String json) async =>
      (_db ?? (throw const NotInitializedException())).transaction((raw) => raw.execute(
          'INSERT INTO meta (key, value) VALUES (?,?) '
          'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
          ['wallet_zahlungen', json]));

  /// Was sich die Oberflaeche merken will, unter [name]. Null loescht es.
  String? vermerk(String name) => _db?.meta('vermerk:$name');
  void setzeVermerk(String name, String? wert) => _schreibeMeta('vermerk:$name', wert);

  /// Vergisst den Ablageschluessel — mit Nullen ueberschrieben, nicht nur
  /// losgelassen. Laufende Arbeiten haben ihre eigene Kopie ([_ruheKopie]).
  void _vergissRuheSchluessel() {
    final k = _ruheSchluessel;
    if (k != null) k.fillRange(0, k.length, 0);
    _ruheSchluessel = null;
    _ruheLauf++;
  }

  /// Loescht alle entschluesselten Kopien — die ausgegebenen und alles, was
  /// von einem frueheren Lauf (Absturz, abgeschossene App) liegenblieb.
  ///
  /// DATEI FUER DATEI und jeder Fehler still: am Rechner laesst sich eine
  /// Datei, die eine andere App gerade offen hat, nicht loeschen. Sie bleibt
  /// dann bis zum naechsten Aufraeumen liegen; der Rest geht trotzdem.
  ///
  /// SYNCHRON, und das ist Absicht: [initialize] ruft das VOR der Pruefung
  /// auf eine offene Datenbank auf, und ein Wartepunkt dazwischen liesse
  /// zwei gleichzeitige Aufrufe beide die Datenbank oeffnen. Der Ordner
  /// enthaelt ohnehin nur die wenigen gerade herausgegebenen Dateien.
  void _raeumeKlartextAuf() {
    _klarDateien.clear();
    // AUCH DER ALTE ORT: Kopien einer Fassung vor dem 23.11.2026 liegen unter
    // Linux noch unter anhaenge/.klar, und dorthin schaute sonst niemand mehr.
    for (final ordner in {_klarOrdner.path, _alterKlarOrdner.path}) {
      try {
        final d = Directory(ordner);
        if (!d.existsSync()) continue;
        for (final e in d.listSync(followLinks: false)) {
          try {
            e.deleteSync(recursive: true);
          } on FileSystemException {
            // naechstes Mal
          }
        }
      } on FileSystemException {
        // naechstes Mal
      } on UnsupportedError {
        // kein Dateisystem
      }
    }
  }

  /// Stellt alte Klartextdateien auf das Ablageformat um — bei jedem
  /// Entsperren, im Hintergrund, abbrechbar durch Sperren.
  ///
  /// JEDES MAL UND NICHT NUR EINMAL: ist alles umgestellt, liest ein Lauf nur
  /// die ersten elf Byte jeder Datei, und das kostet nichts. Ein Vermerk
  /// "schon erledigt" haette dagegen eine Datei, die spaeter doch noch im
  /// Klartext auftaucht (etwa zurueckkopiert), fuer immer uebersehen.
  Future<RuheUmstellung> _stelleAltbestandUm() async {
    const nichts = RuheUmstellung(umgestellt: 0, offen: 0);
    if (_imBrowser) {
      // Dort gibt es keinen Altbestand, aber womoeglich Dateien, die beim
      // letzten Mal nicht mehr weggingen.
      BrowserDateisystem.aktiv?.raeumeVerwaiste(_chats!.anhangPfade());
      return nichts;
    }
    final Uint8List wurzel;
    try {
      wurzel = _ruheKopie();
    } on NotInitializedException {
      return nichts;
    }
    final lauf = _ruheLauf;
    try {
      return await RuheDatei.stelleAltbestandUm(_anhangOrdner, wurzel,
          abbrechen: () => lauf != _ruheLauf, behalten: _chats!.anhangPfade());
    } catch (_) {
      // Beim naechsten Entsperren wieder. Ein Fehler hier darf das Oeffnen
      // der App nicht aufhalten.
      return nichts;
    } finally {
      wurzel.fillRange(0, wurzel.length, 0);
    }
  }

  /// Legt [inhalt] verschluesselt unter [ziel] ab — ueber eine Nebendatei
  /// ".teil", wie der Empfang ([AnhangEmpfang.hole]).
  ///
  /// DIE NEBENDATEI SCHUETZT VOR DER UMSTELLUNG, die beim Entsperren im
  /// Hintergrund laeuft: eine gerade angelegte, noch leere Datei traegt noch
  /// keine Magie und saehe fuer sie aus wie alter Klartext. Eine ".teil" aus
  /// diesem Lauf fasst sie dagegen nicht an.
  Future<void> _legeAb(File ziel, Stream<List<int>> inhalt, {Uint8List? wurzel}) async {
    final teil = File('${ziel.path}.teil');
    await RuheDatei.verschluessle(inhalt, teil, wurzel ?? _ruheKopie());
    await teil.rename(ziel.path);
  }

  /// Liest einen Anhang vollstaendig — entschluesselt, wenn er im
  /// Ablageformat liegt, sonst so, wie er ist (alte Klartextdatei vor der
  /// Umstellung, oder die Quelldatei eines grossen eigenen Anhangs).
  Future<Uint8List> _liesAnhang(File f, {int? grenze}) async {
    if (await RuheDatei.istVerschluesselt(f)) {
      return RuheDatei.entschluessleInSpeicher(f, _ruheKopie(), grenze: grenze);
    }
    if (grenze != null && await f.length() > grenze) throw RuheDateiZuGross(grenze);
    return f.readAsBytes();
  }

  // ══════════════════════════════════════════════════════════════ Identitaet

  @override
  bool get isInitialized => _store != null;

  @override
  bool get hasIdentity => _hatIdentitaet;

  @override
  String get myId {
    final s = _store;
    if (s == null) throw const NotInitializedException();
    return s.identity.address;
  }

  @override
  Future<bool> initialize() async {
    if (_store != null) return true;
    // ALLERERSTER SCHRITT: laeuft schon ein BitDM auf dieser Datenbank, darf
    // hier nichts mehr folgen — auch nicht das Aufraeumen gleich darunter, das
    // dem anderen Fenster seine gerade geoeffneten Dateien wegnaehme.
    _nimmInstanzSperre();
    // RESTE VOM LETZTEN LAUF: ist die App abgestuerzt oder abgeschossen
    // worden, waehrend eine entschluesselte Kopie herausgegeben war, liegt
    // sie noch da. VOR dem Lesen der Entropie — bei gesperrter App wirft das
    // Lesen, und aufgeraeumt werden soll trotzdem.
    _raeumeKlartextAuf();
    await _holeLoeschenNach();
    // STEHT DER ALTE EINTRAG NOCH, ist hier trotzdem niemand. Nicht lesen: das
    // holte die geloeschte Identitaet zurueck, und ein gesperrter
    // Schluesselbund fragte dabei nach dem Passwort.
    final entropie = _eintragBlieb ? null : await secretStore.read();
    _hatIdentitaet = entropie != null;
    if (entropie == null) {
      try {
        // MIT FRIST: antwortet IndexedDB gar nicht, bliebe die Seite sonst leer.
        await _sieheNachAltenDaten().timeout(const Duration(seconds: 10));
        _warAbgemeldet = await istAlsAbgemeldetVermerkt(databasePath);
      } catch (_) {
        // IndexedDB fehlt (privater Tab) oder klemmt. Die Startseite steht
        // trotzdem; vor dem Anlegen und Wiederherstellen wird noch einmal
        // nachgesehen, und dort zaehlt ein Fehler.
      }
      // Fuer das, was als Naechstes kommt: anlegen oder wiederherstellen.
      if (_imBrowser) {
        unawaited(sqliteVorladen());
        unawaited(signalVorladen());
      }
      return false;
    }
    await _oeffne(entropie);
    return true;
  }

  /// Ob hier eine verschluesselte Datenbank liegt, ohne dass es dazu gerade
  /// eine Identitaet gibt: nach einer Abmeldung, oder wenn der
  /// Schluesselspeicher den Schluessel verloren hat oder nicht herausgibt.
  ///
  /// IM BROWSER IST DAS DER NORMALFALL nach jedem Neuladen ohne App-Passwort
  /// (`verwaisteDatenbankMoeglich`). Bis 22.12.2026 zaehlte es deshalb nicht,
  /// und genau das kostete Leute ihre Identitaet: am naechsten Tag stand die
  /// Startseite da wie beim ersten Mal, und "Identitaet erstellen" loeschte die
  /// Datenbank ohne ein Wort. Dort laesst sich nicht nebenbei nachsehen; was
  /// gilt, hat [_sieheNachAltenDaten] gemerkt.
  bool get alteDatenDa {
    if (_store != null || _hatIdentitaet) return false;
    if (_imBrowser || indexedDbFuerTests != null) return _alteDatenImBrowser;
    try {
      final f = File(databasePath);
      return f.existsSync() && f.lengthSync() > 0;
    } on FileSystemException {
      return false;
    }
  }

  bool _alteDatenImBrowser = false;

  /// Nur fuer Tests: antwortet statt IndexedDB auf die Frage, ob eine alte
  /// Datenbank daliegt. Gesetzt fragt der Kern so nach wie im Browser.
  @visibleForTesting
  Future<bool> Function()? indexedDbFuerTests;

  /// Sieht im Browser nach, ob eine alte Datenbank daliegt ([alteDatenDa]).
  /// Auf dem Geraet nichts zu tun: dort fragt der Getter die Datei.
  ///
  /// WIRFT, WENN SICH NICHT NACHSEHEN LAESST. "Weiss nicht" ist kein "nichts
  /// da": wer danach anlegt, loeschte sonst doch wieder ohne Rueckfrage.
  Future<void> _sieheNachAltenDaten() async {
    final test = indexedDbFuerTests;
    if (test == null && !_imBrowser) return;
    _alteDatenImBrowser =
        await (test != null ? test() : datenbankVorhanden(databasePath));
  }

  /// Ob die alte Datenbank mit [entropie] aufgeht. Veraendert nichts, wenn
  /// nicht.
  Future<bool> _passtZuAltenDaten(Uint8List entropie) async {
    final keys = await KeyDerivation.fromMnemonic(Bip39.entropyToMnemonic(entropie));
    await sqliteVorbereiten();
    try {
      EncryptedDatabase.open(databasePath, keys.databaseKey).close();
      return true;
    } on DatabaseUnlockException {
      return false;
    }
  }

  /// Loescht die alte Datenbank und die Anhaenge dazu — beides ist ohne die
  /// alten Woerter nur noch Rauschen. NUR NACH BESTAETIGUNG
  /// ([AlteDatenException]).
  ///
  /// GELOESCHT UND NICHT BEISEITEGELEGT: eine umbenannte Datei faende nie
  /// jemand wieder, und "Alles loeschen" muesste sie kennen, damit nach dem
  /// Panik-Passwort nichts mehr hier liegt.
  Future<void> _verwirfAlteDaten() async {
    await loescheDatenbank(databasePath);
    _alteDatenImBrowser = false;
    final basis = File(databasePath).parent;
    for (final name in const ['anhaenge', 'sprache']) {
      try {
        final ordner = Directory('${basis.path}/$name');
        if (ordner.existsSync()) ordner.deleteSync(recursive: true);
      } on FileSystemException {
        // Unlesbare Reste halten das Anlegen nicht auf.
      }
    }
  }

  /// Ob dieser Kern die Sperre schon haelt (store/instanz_sperre.dart).
  bool _haeltInstanzSperre = false;

  /// Haelt die Datenbank fuer diesen Prozess fest, oder wirft
  /// [SchonOffenException]. Einmal genommen bleibt sie bis [dispose] — auch
  /// ueber [lock] hinweg: eine gesperrte App hat die Datenbank zwar zu, ist
  /// aber immer noch das eine BitDM, das laeuft.
  void _nimmInstanzSperre() {
    if (_haeltInstanzSperre) return;
    if (!InstanzSperre.nimm(databasePath)) throw const SchonOffenException();
    _haeltInstanzSperre = true;
  }

  /// Wirft [AlteDatenException], wenn hier noch verschluesselte Daten liegen
  /// ([alteDatenDa]). Mit [alteDatenVerwerfen] — der Nutzer hat zugestimmt —
  /// werden sie geloescht.
  @override
  Future<List<String>> createIdentity({bool alteDatenVerwerfen = false}) async {
    // GANZ OBEN: die Pruefung auf alte Daten oeffnet die Datenbank.
    _nimmInstanzSperre();
    await _wartAufLoeschen();
    if (_store != null || !_eintragBlieb && await secretStore.read() != null) {
      throw StateError('es gibt bereits eine Identitaet');
    }
    // NIE STILL. Bis 2.2.0 loeschte dieser Weg eine vorhandene Datenbank ohne
    // ein Wort. Hatte der Schluesselspeicher nur einen schlechten Moment (oder
    // das Paket den Eintrag geloescht, siehe secret_store.dart), waren damit
    // auch die Nachrichten weg, die mit den zwoelf Woertern noch aufgegangen
    // waeren.
    await _sieheNachAltenDaten();
    if (alteDatenDa) {
      if (!alteDatenVerwerfen) throw const AlteDatenException();
      await _verwirfAlteDaten();
    }
    _abmeldung = null;
    _merkeAbsage(null);
    final woerter = Bip39.generate();
    final entropie = Bip39.mnemonicToEntropy(woerter);
    // NUR IM BROWSER (verwaisteDatenbankMoeglich): dort kann eine
    // verschluesselte Datenbank liegen, deren Identitaet den letzten
    // Neustart nicht ueberlebt hat. Frische Entropie oeffnet sie mit
    // Sicherheit nicht — ohne dieses Loeschen endete "Identitaet erstellen"
    // in einer DatabaseUnlockException. Wer die alte zurueckwill, nimmt den
    // anderen Weg, die zwoelf Woerter; gefragt ist das oben schon.
    if (verwaisteDatenbankMoeglich) await loescheDatenbank(databasePath);
    await _legeEintragAn(entropie);
    _hatIdentitaet = true;
    // [datenbankFrisch]: hier lag eben noch keine (oder sie wurde gerade mit
    // Zustimmung geloescht). Was jetzt entsteht, gehoert zu Woertern, die
    // noch niemand gesehen hat.
    await _oeffneNeue(entropie, datenbankFrisch: true);
    return woerter;
  }

  /// Oeffnet eine Identitaet, deren Entropie eben erst geschrieben wurde —
  /// oder nimmt sie wieder zurueck.
  ///
  /// [datenbankFrisch]: vorher lag hier keine. Scheitert das Oeffnen, geht
  /// die angefangene Datei wieder mit — sonst faende der naechste Versuch
  /// "alte Nachrichten", die es nie gab.
  Future<void> _oeffneNeue(Uint8List entropie,
      {bool datenbankFrisch = false}) async {
    try {
      await _oeffne(entropie);
    } catch (_) {
      final weg = await _nimmZurueck();
      if (datenbankFrisch) await loescheDatenbank(databasePath);
      // Bei vollem Geraet hat erst die angefangene Datenbank den Platz
      // freigegeben, den das Loeschen im Schluesselspeicher braucht.
      if (!weg) await _nimmZurueck();
      rethrow;
    }
    _warAbgemeldet = false;
    try {
      await merkeAbgemeldet(databasePath, false);
    } catch (_) {
      // Dann steht der Satz nach einem spaeteren Verlust noch einmal da.
    }
  }

  /// Vergisst eine Identitaet, die eben erst geschrieben wurde und sich dann
  /// nicht oeffnen liess.
  ///
  /// OHNE DAS WAERE JEDER ZWEITE VERSUCH VERGEBENS: die Entropie laege schon
  /// im Schluesselspeicher, und [createIdentity] wie [restoreIdentity] wiesen
  /// danach alles mit "es gibt bereits eine Identitaet" ab. Verloren geht
  /// nichts — beide schreiben nur, wenn vorher keine da war, und die zwoelf
  /// Woerter einer neuen hat noch niemand gesehen.
  ///
  /// WIRFT NIE: gemeldet gehoert der Fehler, der hierher fuehrte. Rueckgabe: ob
  /// sie weg ist.
  Future<bool> _nimmZurueck() async {
    try {
      await lock();
      await secretStore.delete();
      _hatIdentitaet = false;
      return true;
    } catch (_) {
      // Die Entropie liess sich nicht loeschen. Dann oeffnet der naechste
      // Start diese Identitaet.
      return false;
    }
  }

  /// Wirft [AlteDatenException], wenn hier noch verschluesselte Daten liegen,
  /// die mit [words] NICHT aufgehen. Mit [alteDatenVerwerfen] — der Nutzer hat
  /// zugestimmt — werden sie geloescht. Gehen sie auf, bleiben sie immer.
  ///
  /// [speicherVerwerfen]: der Schluesselspeicher liess sich nicht lesen, und
  /// der Nutzer will mit seinen Woertern trotzdem hinein. Der unlesbare
  /// Eintrag wird ersetzt — aber erst, wenn feststeht, dass die Woerter zu
  /// den Daten hier passen. Sonst kostete ein Tippfehler die Identitaet, die
  /// nach einem Neustart des Geraets vielleicht wieder aufginge.
  @override
  Future<String> restoreIdentity(List<String> words,
      {bool speicherVerwerfen = false, bool alteDatenVerwerfen = false}) async {
    _nimmInstanzSperre();
    await _wartAufLoeschen();
    if (_store != null) throw StateError('es gibt bereits eine Identitaet');
    var unlesbar = false;
    try {
      if (!_eintragBlieb && await secretStore.read() != null) {
        throw StateError('es gibt bereits eine Identitaet');
      }
    } on SchluesselspeicherException {
      if (!speicherVerwerfen) rethrow;
      unlesbar = true;
    }
    if (!Bip39.validate(words)) throw const InvalidRecoveryPhraseException();
    final entropie = Bip39.mnemonicToEntropy(words);
    await _sieheNachAltenDaten();
    final passtNicht = alteDatenDa && !await _passtZuAltenDaten(entropie);
    if (passtNicht && !alteDatenVerwerfen) throw const AlteDatenException();
    if (!passtNicht) _raeumeVermerk();
    // ERST DER SPEICHER, DANN DIE DATEN: laesst er sich nicht einmal
    // zuruecksetzen, ist noch alles da.
    if (unlesbar) await secretStore.delete();
    if (passtNicht) await _verwirfAlteDaten();
    _abmeldung = null;
    _merkeAbsage(null);
    await _legeEintragAn(entropie);
    _hatIdentitaet = true;
    await _oeffneNeue(entropie);
    // FUERS ERSTE VERBINDEN VORGEMERKT: kennt der Relay zu diesen Woertern
    // gar kein Geraet, ist das oft ein Tippfehler — siehe
    // [wiederhergestelltUnbekannt]. In der Datei, damit es auch gilt, wenn
    // die App vor dem ersten Verbinden zugeht.
    _db?.transaction((raw) => raw.execute(
        'INSERT INTO meta (key, value) VALUES (?,?) '
        'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
        ['wiederherstellung_offen', '1']));
    return myId;
  }

  /// Die eben wiederhergestellten Woerter gehoeren zu einer Adresse, unter der
  /// der Relay KEIN Geraet kennt.
  ///
  /// DIE 12 WOERTER HABEN NUR VIER BIT PRUEFSUMME (BIP39): etwa jede
  /// sechzehnte Verwechslung eines Wortes mit einem anderen aus der Liste geht
  /// durch und ergibt still eine ganz andere Identitaet — ohne Kontakte,
  /// ohne Verlauf, und wer schreibt, erreicht die echte (Sicherheitsbewertung
  /// vom 23.11.2026, SEC-H2). Eine staerkere Pruefsumme passte nicht mehr zu
  /// den Woertern, die es schon gibt. Was sich ohne Bruch sagen laesst: eine
  /// Identitaet, die jemand benutzt hat, hat beim Relay ein Geraet. Fehlt es
  /// (404 auf die Geraeteliste), sagt die Oberflaeche das — mit dem Hinweis,
  /// dass es auch stimmen kann (lange unbenutzt, anderer Relay).
  bool get wiederhergestelltUnbekannt =>
      _db?.meta('wiederherstellung_unbekannt') == '1';

  /// Der Nutzer hat den Hinweis gelesen und die Woerter fuer richtig befunden.
  void vergissWiederhergestelltUnbekannt() => _db?.transaction((raw) => raw.execute(
      "DELETE FROM meta WHERE key IN "
      "('wiederherstellung_unbekannt', 'wiederherstellung_offen')"));

  @override
  bool isValidRecoveryPhrase(List<String> words) => Bip39.validate(words);

  @override
  Future<List<String>> getRecoveryPhrase() async {
    final entropie = await secretStore.read();
    if (entropie == null) throw const NotInitializedException();
    return Bip39.entropyToMnemonic(entropie);
  }

  @override
  bool isValidAddress(String address) => BitdmAddress.isValid(address);

  /// Ob die Datenbank auf DIESEM Geraet zu [entropie] gehoert — die Probe vor
  /// dem Oeffnen mit den zwoelf Woertern (VaultSecretStore.oeffneMitEntropie).
  /// Oeffnet und schliesst nur, aendert nichts.
  Future<bool> oeffnetDatenbank(Uint8List entropie) async {
    final keys = await KeyDerivation.fromMnemonic(Bip39.entropyToMnemonic(entropie));
    await sqliteVorbereiten();
    return EncryptedDatabase.schluesselPasst(databasePath, keys.databaseKey);
  }

  /// Datenbank oeffnen, Speicher aufbauen, Prekeys sicherstellen.
  Future<void> _oeffne(Uint8List entropie) async {
    final keys = await KeyDerivation.fromMnemonic(Bip39.entropyToMnemonic(entropie));
    // Im Browser laedt das das WASM-Modul; auf der VM ist der Rumpf leer
    // (sqlite_zugang_native.dart:21), Android sieht davon also nichts. Es muss
    // hier stehen und nicht in EncryptedDatabase.open, weil open() synchron ist.
    await sqliteVorbereiten();
    // DIE NATIVE SIGNAL-BIBLIOTHEK LADEN, bevor irgendein Schluessel
    // angefasst wird (offizielle libsignal seit 2.0.0, ueber Rust). Einmal je
    // Isolate genuegt; ein zweiter Aufruf tut nichts. Im Browser laedt das
    // das WASM-Modul aus web/pkg/ (crypto/signal_laden_web.dart).
    //
    // UND BEVOR DIE DATENBANK AUFGEHT: scheitert es dort am Netz, bliebe sie
    // offen liegen, und jeder weitere Versuch endete bis zum Neuladen in
    // "bereits offen" (gemessen am 22.12.2026).
    await signalLaden();
    final db = EncryptedDatabase.open(databasePath, keys.databaseKey);
    _ruheSchluessel = Uint8List.fromList(keys.attachmentKey);
    _infoSchluessel = Uint8List.fromList(keys.deviceInfoKey);
    _vergissListenZustand();
    _geraeteSchluessel = null;
    // Wer zuletzt in der Liste stand, ist bis zum naechsten Verbinden
    // Mitglied; ob es noch stimmt, sagt die Liste beim Relay.
    _geraeteStand = db.meta('geraeteliste_mitglied') != null
        ? ListenStand.mitglied
        : ListenStand.unbekannt;
    final signalRepo = SignalStoreRepository(db);
    // Sitzungen aus der Zeit der Dart-Nachbildung (bis 1.9.x) gibt es hier
    // nicht mehr: Schema-Stufe 15 hat sie beim Oeffnen verworfen
    // (encrypted_database.dart `_schemaV15`). Damit entfaellt auch die
    // Bereinigung ihrer Archiv-Doppelkopien.
    final store = signalRepo.openStore(keys);

    _db = db;
    _signalRepo = signalRepo;
    _store = store;
    _chats = ChatRepository(db, signalRepo);
    _lageAbo ??= speicherlage.klemmen.listen(_nimmSpeicherlage);
    _ladeStoerungen(db, signalRepo);
    final zuletzt = int.tryParse(db.meta('relay_zuletzt_online') ?? '');
    abgeholtBis = zuletzt == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(zuletzt, isUtc: true);
    _pruefeEigeneFunkstille();

    // DIE GERAETEKENNUNG, SOWEIT SIE SCHON FESTSTEHT.
    //
    // Bei einer BESTEHENDEN Installation steht sie noch nicht in `meta`, wohl
    // aber `relay_angemeldet_bei` — und dann ist sie 1, ohne den Relay zu
    // fragen (Spezifikation §1/§8). Das ist die Bedingung dafuer, dass beim
    // Update keine einzige Unterhaltung verlorengeht: alle bestehenden
    // Sitzungen sind mit "adresse:1" geschluesselt, alle Gegenstellen bleiben
    // Geraet 1, es aendert sich an keiner Sitzung etwas.
    //
    // Bei einer FRISCHEN Installation bleibt sie null und wird beim ersten
    // Verbinden ermittelt ([_ermittleGeraetId]) — dort und nicht hier, weil
    // dafuer der Relay gefragt werden muss.
    //
    // ERST VERGESSEN, WAS VORHER GALT. Nach "Alles loeschen" lebt der Kern
    // weiter, und bis 25.12.2026 blieb die alte Kennung stehen: der Relay wurde
    // fuer die naechste Identitaet nie gefragt. Der Hinweis auf vertippte Woerter
    // fehlte (Funktionstest, B-005), und mit den eigenen Woertern hiess dieses
    // Geraet wie das, das die Person schon hatte.
    _geraetId = null;
    _geraetUmzug = false;
    final gemerkt = int.tryParse(db.meta('device_id') ?? '');
    if (gemerkt != null && gemerkt >= 1 && gemerkt <= geraeteKennungMax) {
      _geraetId = gemerkt;
    } else if (gemerkt != null) {
      // EIN ZWEITGERAET AUS 1.9.x MIT KENNUNG UEBER 127. Die offizielle
      // libsignal nimmt sie nicht; beim naechsten Verbinden wird neu ermittelt
      // und angemeldet. Die alte Zeile beim Relay verfaellt mit der Zeit
      // (relay_server.py raeumt lange nicht gesehene Geraete ab); neue Apps
      // ueberspringen sie ohnehin ([_bauSitzungen]).
      _geraetId = null;
      _geraetUmzug = true;
    } else if (db.meta('relay_angemeldet_bei') != null) {
      _setzeGeraetId(1);
    }

    _prefs = _chats!.ladeEinstellungen();
    _eigener = EigenerServer.ausText(db.meta(_serverMerker));
    _setzeNetzweg();
    _planeGeplante();
    // Was waehrend der App-Pause abgelaufen ist, verschwindet beim Start —
    // nicht erst, wenn jemand die Unterhaltung oeffnet und es noch sieht.
    // SAMT DEN DATEIEN. Bis 22.12.2026 fielen hier nur die Zeilen weg: ein Foto,
    // dessen Zeit ablief, waehrend die App zu war, blieb fuer immer im Speicher.
    final abgelaufen = _chats!.loescheAbgelaufene().dateien;
    // EIN DOWNLOAD, DER BEIM LETZTEN MAL MITTENDRIN ABBRACH (App weggewischt,
    // gesperrt, abgestuerzt), steht sonst fuer immer auf "laedt": die
    // Oberflaeche zeichnet dann einen Fortschritt statt des Holen-Knopfs, und
    // der Anhang ist nie wieder zu bekommen. Hier kann noch nichts laden —
    // jeder Download braucht die Datenbank, die gerade erst aufgeht. Die
    // Methode gab es seit Juli, nur rief sie niemand auf (Pruefung vom
    // 14.10.2026, B2).
    _chats!.raeumeHaengendeAnhaengeAuf();
    // Und was "Rueckgaengig" beim letzten Mal noch aufhielt, als die App zuging.
    unawaited(_loescheVorgemerkte([...abgelaufen, ..._chats!.nochZuLoeschen()]));

    // OHNE DIE SPERRE: den Speicher gibt es erst seit eben, und noch benutzt
    // ihn niemand sonst. Das Oeffnen wartet so auf keinen alten Vorgang.
    await _fuelleVorratAufOhneRiegel(frisch: false);

    // ALTE KLARTEXTANHAENGE VERSCHLUESSELN (Installationen von vor dem
    // 25.09.2026). Im Hintergrund: bei Gigabytes an Anhaengen dauert das, und
    // das Entsperren soll nicht darauf warten. Bis dahin gibt
    // [entschluesselterAnhang] eine noch nicht umgestellte Datei so heraus,
    // wie sie ist.
    _umstellung = _stelleAltbestandUm();

    // STAND DER SCHALTER SCHON AUF AN, faengt der Funk hier an — nicht erst,
    // wenn jemand die Einstellungen oeffnet und ihn noch einmal umlegt. Eine
    // Ausfallsicherung, die man nach jedem Start von Hand scharf machen muss,
    // ist keine.
    await _richteNaheEin();
  }

  /// Legt fehlende Prekeys an, erneuert faellige und raeumt alte ab.
  ///
  /// Gibt zurueck, ob sich etwas geaendert hat — dann muss das Buendel beim
  /// Relay neu angemeldet werden ([_buendelStand]).
  ///
  /// [frisch]: einen neuen Satz Einmalschluessel erzeugen, egal wie viele
  /// lokal liegen — so auf `prekeys_low`. Der lokale Bestand sagt nichts
  /// darueber, wie viele der Relay noch hat: er zaehlt auch die, die der Relay
  /// schon ausgegeben hat und deren Erstnachricht noch nicht kam.
  ///
  /// IN DER SPERRE ([_signalExklusiv]): ein Schnappschuss, der daneben
  /// zurueckgesetzt wird, naehme die neuen Schluessel wieder aus dem
  /// Arbeitsspeicher. Deshalb NIE aus einem gesperrten Abschnitt rufen.
  Future<bool> _fuelleVorratAuf({bool frisch = false}) =>
      _signalExklusiv(() => _fuelleVorratAufOhneRiegel(frisch: frisch));

  Future<bool> _fuelleVorratAufOhneRiegel({required bool frisch}) async {
    // Waehrend des Wartens gesperrt oder geschlossen: nichts mehr zu fuellen.
    final store = _store;
    if (store == null) return false;
    final jetzt = DateTime.now().toUtc();
    final jetztMs = BigInt.from(jetzt.millisecondsSinceEpoch);
    final paar = store.identity.keyPair;
    var veraendert = false;

    bool faellig(BigInt erzeugt) =>
        jetztMs - erzeugt >= BigInt.from(schluesselErneuerung.inMilliseconds);
    bool abgelaufen(BigInt erzeugt) =>
        jetztMs - erzeugt >=
        BigInt.from(
            (schluesselErneuerung + schluesselAufbewahrung).inMilliseconds);

    // ── Signierter EC-Prekey: erneuern, alte nach der Aufbewahrung loeschen.
    final spkIds = store.state.signedPreKeys.keys.toList()..sort();
    final spkNeuester =
        spkIds.isEmpty ? null : await store.loadSignedPreKey(spkIds.last);
    if (spkNeuester == null || faellig(spkNeuester.timestamp())) {
      final id = _naechsteId('spk_id_hoch', spkIds);
      final privat = PrivateKey.generate();
      final oeffentlich = privat.getPublicKey();
      await store.storeSignedPreKey(
        id,
        SignedPreKeyRecord(
          id: id,
          timestamp: jetztMs,
          publicKey: oeffentlich,
          privateKey: privat,
          signature: paar.sign(message: oeffentlich.serialize()),
        ),
      );
      veraendert = true;
    }
    final spkAktuell = _aktuellerSpkId(store);
    for (final id in spkIds) {
      if (id == spkAktuell) continue;
      final r = await store.loadSignedPreKey(id);
      if (r != null && abgelaufen(r.timestamp())) {
        await store.removeSignedPreKey(id);
        veraendert = true;
      }
    }

    // ── Last-Resort-Kyber-Prekey: dieselbe Regel.
    final kyberIds = store.state.kyberPreKeys.keys.toList();
    final krId = store.letzteRettungId;
    final krNeuester = krId == null ? null : await store.loadKyberPreKey(krId);
    if (krNeuester == null || faellig(krNeuester.timestamp())) {
      final id = _naechsteId('kyber_id_hoch', kyberIds);
      await store.storeLastResortKyberPreKey(id, _neuerKyber(id, jetztMs));
      kyberIds.add(id);
      veraendert = true;
    }
    final krAktuell = store.letzteRettungId;
    for (final e in store.state.kyberPreKeys.entries.toList()) {
      if (!e.value.letzteRettung || e.key == krAktuell) continue;
      final r = await store.loadKyberPreKey(e.key);
      if (r != null && abgelaufen(r.timestamp())) {
        await store.removeKyberPreKey(e.key);
        veraendert = true;
      }
    }

    // ── EC-Einmalschluessel.
    if (frisch || store.preKeyCount < preKeyUntergrenze) {
      // Bei den Nummern dort weitermachen, wo sie aufgehoert haben — ueber
      // eine Hochwassermarke, nicht ueber die groesste VORHANDENE Nummer.
      // Wuerde eine verbrauchte Nummer neu vergeben, bekaeme eine Gegenstelle
      // mit einem alten Bundle einen Schluessel, der inzwischen einem anderen
      // gehoert.
      var id = _naechsteId('prekey_id_hoch', store.state.preKeys.keys);
      for (var i = 0; i < preKeyVorrat; i++, id++) {
        final privat = PrivateKey.generate();
        await store.storePreKey(
          id,
          PreKeyRecord(
              id: id, publicKey: privat.getPublicKey(), privateKey: privat),
        );
      }
      _merkeHochwasser('prekey_id_hoch', id - 1);
      veraendert = true;
    }

    // ── Kyber-Einmalschluessel.
    if (frisch || store.kyberEinmalCount < kyberUntergrenze) {
      var id = _naechsteId('kyber_id_hoch', kyberIds);
      for (var i = 0; i < kyberVorrat; i++, id++) {
        await store.storeKyberPreKey(id, _neuerKyber(id, jetztMs));
      }
      veraendert = true;
    }

    // ── Altbestand begrenzen, die aeltesten zuerst (siehe preKeyHoechstzahl).
    final ecIds = store.state.preKeys.keys.toList()..sort();
    for (final id in ecIds.take(max(0, ecIds.length - preKeyHoechstzahl))) {
      await store.removePreKey(id);
      veraendert = true;
    }
    final kyEinmal = _kyberEinmalIds(store);
    for (final id in kyEinmal.take(max(0, kyEinmal.length - kyberHoechstzahl))) {
      await store.removeKyberPreKey(id);
      veraendert = true;
    }

    if (veraendert) {
      _merkeHochwasser('spk_id_hoch', _aktuellerSpkId(store) ?? 0);
      _merkeHochwasser(
          'kyber_id_hoch', store.state.kyberPreKeys.keys.fold<int>(0, max));
      _signalRepo!.commit(store);
    }
    return veraendert;
  }

  /// Ein frischer, mit der Identitaet signierter Kyber-Prekey.
  KyberPreKeyRecord _neuerKyber(int id, BigInt zeit) {
    final kp = KyberKeyPair.generate();
    return KyberPreKeyRecord.create(
      id: id,
      timestamp: zeit,
      keyPair: kp,
      // Signiert werden die vollen 1569 Bytes MIT Typ-Byte — so prueft
      // libsignal beim Sitzungsaufbau, und so prueft der Relay bei der
      // Anmeldung.
      signature:
          _store!.identity.keyPair.sign(message: kp.getPublicKey().serialize()),
    );
  }

  /// Die naechste freie Nummer: ueber der Hochwassermarke UND ueber allem,
  /// was noch da ist. Beides, weil die Marke nach einem Absturz zwischen
  /// Speicher-Commit und Marke hinterherhinken kann.
  int _naechsteId(String marke, Iterable<int> vorhanden) {
    final hoch = int.tryParse(_db?.meta(marke) ?? '') ?? 0;
    return max(hoch, vorhanden.fold<int>(0, max)) + 1;
  }

  void _merkeHochwasser(String marke, int wert) {
    final db = _db;
    if (db == null) return;
    final alt = int.tryParse(db.meta(marke) ?? '') ?? 0;
    if (wert <= alt) return;
    db.transaction((raw) => raw.execute(
        'INSERT INTO meta (key, value) VALUES (?, ?) '
        'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
        [marke, '$wert']));
  }

  /// Der aktuelle (neueste) signierte EC-Prekey.
  static int? _aktuellerSpkId(BitdmSignalStore store) {
    final ids = store.state.signedPreKeys.keys;
    return ids.isEmpty ? null : ids.reduce(max);
  }

  /// Was beim Relay angemeldet sein muss — als ein Vermerk.
  ///
  /// Bis 1.9.x stand in `relay_prekey_count` nur die Zahl der Einmalschluessel.
  /// Seit es Erneuerung und Kyber gibt, muss die App sich auch dann neu
  /// anmelden, wenn ein signierter Schluessel gewechselt hat — sonst gibt der
  /// Relay einen Schluessel aus, der hier nach der Aufbewahrung geloescht
  /// wird, und jede Erstnachricht dagegen geht still verloren.
  ///
  /// Seit dem Nachschub nur noch neuer Schluessel ([_meldeAn]) zaehlt NICHT
  /// mehr der Bestand, sondern die hoechste Nummer: ein Verbrauch aendert am
  /// Relay nichts, was eine Neuanmeldung richten koennte (dafuer meldet er
  /// `prekeys_low`); neue Schluessel und erneuerte signierte dagegen schon.
  static String _buendelStand(BitdmSignalStore store) =>
      'v3/${_aktuellerSpkId(store)}/${store.letzteRettungId}/'
      '${store.state.preKeys.keys.fold<int>(0, max)}/'
      '${_kyberEinmalIds(store).fold<int>(0, max)}';

  /// Die Kyber-EINMAL-Schluessel, aufsteigend.
  static List<int> _kyberEinmalIds(BitdmSignalStore store) => [
        for (final e in store.state.kyberPreKeys.entries)
          if (!e.value.letzteRettung) e.key,
      ]..sort();

  // ══════════════════════════════════════════════════════════════ Verbindung

  @override
  ConnectionState get connectionState => _conn;

  @override
  Stream<ConnectionState> get connectionStateChanges => _connCtl.stream;

  void _setzeVerbindung(ConnectionState s) {
    if (_conn == s) return;
    if (_conn == ConnectionState.online) _holtNichtMehrAb();
    if (s == ConnectionState.online) _holtAb();
    _conn = s;
    _stelleLeitungswache();
    if (!_connCtl.isClosed) _connCtl.add(s);
  }

  /// WORAN "NICHT ANGEKOMMEN" GEMESSEN WIRD ([Message.nichtAngekommen]): bis
  /// zu diesem Zeitpunkt hat dieses Geraet alles, was beim Relay fuer es lag,
  /// also auch jede Quittung.
  ///
  /// NICHT EINFACH DIE UHR. Wer drei Tage ohne Netz war, saehe sonst an einer
  /// laengst zugestellten Nachricht "Nicht angekommen", bis ihre Quittung
  /// geholt ist — ohne Netz also dauerhaft.
  DateTime get relayStand {
    final bis = abgeholtBis;
    if (bis == null) return DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    final jetzt = DateTime.now().toUtc();
    // LAG DER VERMERK LAENGER ZURUECK ALS ZWEI TAKTE, hat der Rechner
    // geschlafen: die Verbindung gilt hier noch als offen, ist es aber nicht.
    return _abgeholt && jetzt.difference(bis) < abholTakt * 2 ? jetzt : bis;
  }

  /// Sichtbar NUR FUER TESTS, die sonst zwei Wochen warten muessten.
  @visibleForTesting
  DateTime? abgeholtBis;
  bool _abgeholt = false;
  Timer? _abholWecker;

  /// So lange nach dem Verbinden gilt der Rueckstand als abgeholt. Kurz, weil
  /// ein Telefon oft nur fuer ein paar Sekunden nachsieht.
  @visibleForTesting
  Duration abholFrist = const Duration(seconds: 5);
  static const Duration abholTakt = Duration(hours: 1);

  void _holtAb() {
    try {
      _pruefeEigeneFunkstille();
      // WARTET NICHTS AUF EINE QUITTUNG, gibt es auch nichts abzuwarten — und
      // keinen Wecker, der stuendlich umsonst laeuft.
      if (abgeholtBis == null ||
          (_chats?.chatsMitRelayZeit().isEmpty ?? true)) {
        _merkeAbgeholt(DateTime.now().toUtc());
      } else {
        _stelleAbholWecker();
      }
    } catch (_) {
      // Streikt die Ablage, bleibt es bei "gesendet". An diesem Hinweis darf
      // keine Verbindung scheitern.
    }
  }

  /// Eine eigene Nachricht liegt jetzt beim Relay. Ist es die erste, laeuft
  /// ab hier der Wecker; bis hierher konnte keine Quittung fehlen.
  void _wartetAufQuittung() {
    if (_abholWecker != null || _conn != ConnectionState.online) return;
    _merkeAbgeholt(DateTime.now().toUtc());
    _stelleAbholWecker();
  }

  void _stelleAbholWecker() {
    _abholWecker = Timer(abholFrist, () {
      _abgeholt = true;
      _merkeAbgeholt(DateTime.now().toUtc());
      _abholWecker =
          Timer.periodic(abholTakt, (_) => _merkeAbgeholt(relayStand));
      // Wer die Unterhaltung schon offen hat, soll es jetzt sehen.
      try {
        _chats
            ?.chatsMitRelayZeit(
                vor: abgeholtBis!.subtract(Message.relayHebtAuf))
            .forEach(_verlaufWechsel.add);
      } catch (_) {
        // Dann eben beim naechsten Oeffnen.
      }
    });
  }

  void _holtNichtMehrAb() {
    _abholWecker?.cancel();
    _abholWecker = null;
    _merkeAbgeholt(relayStand);
    _abgeholt = false;
  }

  void _merkeAbgeholt(DateTime bis) {
    abgeholtBis = bis;
    try {
      _setzeMeta('relay_zuletzt_online', '${bis.millisecondsSinceEpoch}');
    } catch (_) {
      // Ein Vermerk weniger; daran darf keine Verbindung scheitern.
    }
  }

  /// WER SELBST ZWEI WOCHEN WEG WAR, WEISS ES NICHT. Auch eine Quittung hebt
  /// der Relay nur vierzehn Tage auf: in einer so langen Pause kann sie dort
  /// verfallen sein, obwohl die Nachricht laengst ankam. Dann bleibt es bei
  /// "gesendet", statt "nicht angekommen" zu behaupten
  /// ([Message.nichtAngekommen]).
  ///
  /// BEIM OEFFNEN UND BEI JEDEM VERBINDEN: ein Rechner, der drei Wochen
  /// schlaeft, macht die App nie zu.
  void _pruefeEigeneFunkstille() {
    final bis = abgeholtBis;
    final chats = _chats;
    if (bis == null || chats == null) return;
    if (DateTime.now().toUtc().difference(bis) < const Duration(days: 14)) return;
    final betroffen = chats.chatsMitRelayZeit();
    chats.vergissRelayZeiten();
    betroffen.forEach(_verlaufWechsel.add);
  }

  @override
  Future<void> connect() async {
    final store = _store;
    if (store == null) throw const NotInitializedException();

    // NUR IN DER NAEHE: hier ist Schluss, und zwar VOR dem ersten Byte.
    //
    // Nicht "verbinden und dann nichts senden" — dann staende die Adresse
    // schon in der Verbindungsliste des Relays, und beim Anmelden waere eine
    // Signatur ueber die Leitung gegangen. Der Schalter verspricht, dass
    // NICHTS an einen Server geht; das laesst sich nur einhalten, indem man
    // gar nicht erst anfaengt.
    //
    // Die Verbindung bleibt auf "getrennt" und nicht auf "Fehler": es ist
    // kein Fehler, sondern eine Entscheidung des Nutzers.
    if (_prefs.nurNahbereich) {
      _merkeAbsage(null);
      await _raeumeVerbindungAb();
      _setzeVerbindung(ConnectionState.disconnected);
      return;
    }

    if (_wechseltServer ||
        _conn == ConnectionState.online ||
        _conn == ConnectionState.connecting) {
      return;
    }

    _setzeVerbindung(ConnectionState.connecting);
    _relayKenntGeraete = false;
    // JEDER AUSDRUECKLICHE VERSUCH BEKOMMT EIN FRISCHES URTEIL. Wer die App in
    // den Vordergrund holt, nachdem er ein anderes Geraet aufgegeben hat, soll
    // nicht an einem alten 507 haengenbleiben.
    _abgewiesen = false;
    final relay = _neuerRelay(store.identity);
    _relay = relay;

    // DER LAUFZETTEL, und warum es ihn braucht.
    //
    // Zwischen hier und dem Ende dieser Methode liegen drei Wartepunkte: die
    // Anmeldung, das Oeffnen der WebSocket, das Nonce. Waehrend die App dort
    // wartet, kann alles Moegliche passieren — der Nutzer legt "nur in der
    // Naehe" um, disconnect() laeuft durch, _relay wird null und der Zustand
    // steht auf "getrennt".
    //
    // Der Ablauf hier weiss davon nichts. Er kommt aus dem Wartepunkt zurueck
    // und macht weiter: oeffnet die Verbindung, signiert das Nonce, setzt den
    // Zustand auf "online". Genau das, was der Schalter ausschliesst — die
    // Pruefung darauf liegt oben und ist laengst vorbei. Zurueck bleibt eine
    // angemeldete Verbindung, die niemand mehr kennt und die niemand mehr
    // schliessen kann.
    //
    // Deshalb nach JEDEM Wartepunkt: bin ich noch der, der verbinden soll?
    // Ein einziger Vergleich reicht: JEDES Abraeumen und jeder neue Versuch
    // setzt _relay um — auf null oder auf ein anderes Objekt. Ein zweiter
    // Zaehler stand hier zuerst daneben; ein Mutationstest zeigte, dass ihn
    // wegzunehmen keinen einzigen Test rot macht. Was nichts kann, kommt weg.
    //
    // `identical` und nicht `==`: es geht um dieses eine Objekt.
    bool ueberholt() => !identical(_relay, relay);

    try {
      // ERST DIE EIGENE KENNUNG, DANN ALLES ANDERE. Sie geht in den
      // Besitznachweis der Anmeldung ein und in die Signatur der WebSocket —
      // beides passiert gleich, und beides waere mit der falschen Kennung
      // nicht bloss falsch, sondern abgewiesen.
      await _ermittleGeraetId(relay);
      if (ueberholt()) return _gibAuf(relay);
      if (geraetId != 1) relay.geraeteKennung = geraetId;

      // DIE GERAETELISTE VOR DER ANMELDUNG (geraeteverwaltung.dart). Steht
      // dieses Geraet nicht darin, meldet es sich gar nicht erst an — der
      // Relay liesse es ohnehin nicht herein, und ein abgemeldetes Geraet
      // soll nicht klopfen.
      if (!await _pruefeEigeneListe(relay)) {
        if (ueberholt()) return _gibAuf(relay);
        _absage = null;
        _absageWarten = null;
        await _raeumeVerbindungAb();
        if (_geraeteStand != ListenStand.abgemeldet) {
          _setzeVerbindung(ConnectionState.error);
        }
        return;
      }
      if (ueberholt()) return _gibAuf(relay);

      await _meldeAnWennNoetig(relay);
      if (ueberholt()) return _gibAuf(relay);

      _relayAbo = relay.events.listen(_verarbeiteRelayEreignis);
      await relay.connect();
      if (ueberholt()) return _gibAuf(relay);

      _merkeAbsage(null);
      _listeBeimServerAelter = false;
      _setzeVerbindung(ConnectionState.online);
      _planeGeraeusch();
      // DIE EIGENEN GERAETE NACH JEDEM VERBINDEN, nicht nach dem
      // Sechs-Stunden-Fenster wie bei Kontakten (Spezifikation §4). Das ist
      // Henriks Kernszenario: das zweite Telefon soll sehen, was das erste
      // schreibt — und zwar ab dem naechsten App-Start und nicht erst in
      // sechs Stunden. Der Aufruf kostet keinen Einmalschluessel.
      //
      // UND DER NACHVERSAND ERST DANACH. `_stosseNachversandAn` haengt sich an
      // ein bereits erfuelltes Future, sein `.then` ist also eine Mikrotask und
      // laeuft VOR jedem Netzereignis — vor dem ersten HTTPS-Umlauf hier
      // drueber. Was aus der Funkstille auf `sending` liegt, ginge dann hinaus,
      // waehrend `_bekannteGeraete(store, myId)` noch leer ist: kein Spiegel,
      // und weil die Nachricht danach auf `sent` steht, holt ihn auch nie
      // jemand nach. Genau die Nachrichten, die beim Koppeln warteten, fehlten
      // auf dem Zweitgeraet dauerhaft.
      unawaited(_frischeEigeneGeraeteAuf().whenComplete(_stosseNachversandAn));
      // Wollte in der Zwischenzeit ein neues Geraet herein? Den Hinweis des
      // Relays bekommt nur, wer gerade verbunden ist.
      unawaited(_pruefeBeitritte());
      _wiederholeKontaktanfragen();
      unawaited(_frageFehlendeNach());
      _erinnereWartende();
    } catch (fehler) {
      // Vertragsregel: Netzwerkprobleme werden nicht geworfen.
      //
      // Aber nur den EIGENEN Versuch abraeumen: wer inzwischen ueberholt
      // wurde, wuerde sonst den Zustand eines fremden, laufenden Versuchs auf
      // "Fehler" setzen.
      if (ueberholt()) return _gibAuf(relay);
      // VERGESSEN VOM RELAY: der Vermerk "angemeldet" stimmt nicht mehr. Weg
      // damit — der naechste Versuch (Wiederverbindung) meldet sich dann in
      // [_meldeAnWennNoetig] neu an. Nicht hier sofort: die Verbindung ist
      // schon abgebaut, und ein zweiter Anlauf mitten im Abraeumen stiesse
      // mit dem Wiederverbindungszeitgeber zusammen.
      if (fehler is RelayUnbekannt) _vergissAnmeldung();
      // 4410: NICHT neu anmelden, sondern die signierte Liste ansehen. Ob
      // dieses Geraet wirklich abgemeldet ist, entscheidet nur sie.
      if (fehler is RelayAbgemeldetFehler) unawaited(_frischeEigeneListeAuf());
      // VOR dem Zustandswechsel: an ihm haengt der Wiederverbindungszeitgeber
      // (app_state `_planeWiederverbindung`), und der liest [abgewiesen] und
      // [relayWarten].
      _merkeAbsage(fehler);
      _listeBeimServerAelter = _relayVerschweigt != null &&
          fehler is RelayException &&
          fehler.geraetPasstNicht;
      await _raeumeVerbindungAb();
      _setzeVerbindung(ConnectionState.error);
    }
  }

  /// Der Relay-Client fuer diese Verbindung.
  ///
  /// Die hereingereichte Fabrik hat Vorrang und bekommt genau ihre zwei
  /// Argumente; nur der echte Client bekommt die Geraetekennung mit — und
  /// auch nur, wenn es nicht die 1 ist (siehe RelayClient `geraeteKennung`).
  RelayClient _neuerRelay(SignalIdentity identitaet) =>
      _relayFactory?.call(_relayWeg, identitaet) ??
      RelayClient(
        baseUri: _relayWeg,
        identity: identitaet,
        geraeteKennung: geraetId == 1 ? null : geraetId,
        erstFest: speicherlage.bisAllesFest,
      );

  /// Ein ueberholter Verbindungsversuch raeumt SICH auf und sonst nichts.
  ///
  /// Ohne den Verweis auf genau dieses Objekt wuerde er die inzwischen
  /// aufgebaute Verbindung eines spaeteren Versuchs mit wegwerfen. Und ohne
  /// jede Zustandsaenderung, weil der Zustand nicht mehr ihm gehoert.
  ///
  /// EHRLICH DAZU: das `dispose` hier ist heute ein zweites Netz und deckt
  /// keinen erreichbaren Fall ab. Jeder Weg, der einen Versuch ueberholt,
  /// laeuft ueber _raeumeVerbindungAb, und das entsorgt den alten Relay schon.
  /// Ein Mutationstest zeigt das: nimmt man diese Zeile weg, wird kein Test
  /// rot. Sie bleibt trotzdem — wer spaeter einen Weg baut, der _relay
  /// umsetzt, OHNE abzuraeumen, laesst sonst eine angemeldete Verbindung
  /// stehen, und das faellt erst im Betrieb auf. Ein Netz, das man begruenden
  /// kann, ist kein toter Code.
  Future<void> _gibAuf(RelayClient relay) async {
    try {
      await relay.dispose();
    } catch (_) {
      // Ein Versuch, den ohnehin niemand mehr braucht.
    }
  }

  Future<void> _meldeAnWennNoetig(RelayClient relay) async {
    final store = _store!;
    final db = _db!;
    // Neu anmelden, wenn wir es noch nie getan haben oder der Vorrat beim
    // Server nicht mehr zu unserem passt. Die Anmeldung ersetzt beim Relay
    // ALLE One-Time-Prekeys durch die uebergebenen — sie ist damit zugleich
    // das Nachfuellen.
    final gemeldet = db.meta('relay_prekey_count');

    // WO wir angemeldet sind, nicht nur DASS.
    //
    // Ohne die zweite Zeile galt der Vermerk fuer JEDEN Server. Am 26.07.2026
    // im Emulator beobachtet: nach einem Wechsel der Relay-Adresse hielt sich
    // die App fuer angemeldet, kam beim neuen Server als Unbekannte an, und
    // der schloss die Verbindung sofort wieder — ohne Fehler, ohne Meldung,
    // ohne dass irgendetwas darauf hinwies.
    //
    // FEHLT DER EINTRAG, ist es dieser Relay. Das ist keine Vermutung: bis
    // dahin kannte die App nur einen einzigen. Andernfalls meldete sich mit
    // dem naechsten Update jede bestehende Installation noch einmal an — und
    // jede Gegenstelle mit einem schon geholten Buendel liefe ins Leere.
    final wo = db.meta('relay_angemeldet_bei');
    if (gemeldet == _buendelStand(store) &&
        (wo == null || wo == relayUri.toString())) {
      return;
    }
    await _meldeAn(relay);
  }

  /// Welches Geraet dieser Adresse wir sind. Ohne Ermittlung: 1.
  ///
  /// Der Rueckfall auf 1 ist kein Notbehelf, sondern die Regel aus §3 der
  /// Spezifikation: eine fehlende Kennung IST Geraet 1. Wer nie verbindet
  /// ("nur in der Naehe"), fragt den Relay nie und ist damit dauerhaft
  /// Geraet 1 — richtig so, denn ohne Relay gibt es auch kein zweites.
  int get geraetId => _geraetId ?? 1;

  /// Dieses Geraet als libsignal-Adresse.
  ///
  /// Die offizielle libsignal will die eigene Adresse bei jedem Ver- und
  /// Entschluesseln; die Dart-Nachbildung kannte sie nicht.
  ProtocolAddress get _eigeneAdresse =>
      ProtocolAddress(name: myId, deviceId: geraetId);

  /// Ver- und Entschluesseln ueber den einen Speicher, der alle fuenf
  /// Rollen spielt (signal_store.dart).
  SessionCipher _chiffre(BitdmSignalStore store) => SessionCipher(
        localAddress: _eigeneAdresse,
        sessionStore: store,
        identityKeyStore: store,
        preKeyStore: store,
        signedPreKeyStore: store,
        kyberPreKeyStore: store,
      );

  /// Sitzungsaufbau aus einem Prekey-Buendel (PQXDH).
  SessionBuilder _sitzungsBauer(BitdmSignalStore store) => SessionBuilder(
        localAddress: _eigeneAdresse,
        sessionStore: store,
        identityKeyStore: store,
      );

  void _setzeGeraetId(int n) {
    _geraetId = n;
    // WER KEINE 1 IST, FUNKT NICHT MEHR. Der Funk kann schon laufen — er wird
    // in `_oeffne` scharf gemacht, lange bevor der Relay nach der Kennung
    // gefragt ist. Siehe [_darfFunken].
    if (n != 1) unawaited(_richteNaheEin());
    _db!.transaction(
      (raw) => raw.execute(
        'INSERT INTO meta (key, value) VALUES (?,?) '
        'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
        ['device_id', '$n'],
      ),
    );
  }

  /// Ermittelt die eigene Geraetekennung — genau einmal je Installation.
  ///
  /// ═══════════ WARUM DAS ERSTE GERAET IMMER 1 IST UND NICHT AUCH ZUFALL
  ///
  /// Ein Client, der die Erweiterung nicht kennt, schickt kein Zielgeraet; der
  /// Relay setzt dann 1 ein. Waere die einzige Kennung einer frischen
  /// Installation eine Zufallszahl, koennten alte Clients diese Adresse NIE
  /// erreichen ("Zielgeraet unbekannt"). Mit dieser Regel ist das erste Geraet
  /// jeder Adresse immer 1, und die Rueckwaertsverträglichkeit haelt dauerhaft
  /// und nicht nur bis zur ersten Neuinstallation.
  ///
  /// Kennt der Relay die Frage nicht (null), wird es ebenfalls 1: dann gibt es
  /// dort ohnehin nur eine Zeile je Adresse.
  ///
  /// ═══════════ EIN TRANSPORTFEHLER IST KEINE ANTWORT UND WIRD NICHT GEBRANNT
  ///
  /// [_setzeGeraetId] schreibt in `meta`, und `:582` fragt danach nie wieder.
  /// Wer aus einer Zeitueberschreitung, einem 429 oder einem 502 die 1 macht,
  /// hat sie FUER IMMER gemacht — auf einem Zweitgeraet heissen dann beide
  /// Geraete 1, sie ueberschreiben sich beim Relay die Zeile, loeschen sich
  /// die Einmalschluessel und rasten bei jeder Gegenstelle dieselbe Sitzung
  /// weiter. Genau der stille, dauerhafte Verlust aus §10.
  ///
  /// Spezifikation §1 laesst die 1 nur bei LEERER Liste oder 404 zu. Alles
  /// andere fliegt weiter: `connect()` faengt es, endet in
  /// ConnectionState.error, und beim naechsten Versuch wird erneut gefragt.
  /// Vertagen ist heilbar, Brennen nicht.
  Future<void> _ermittleGeraetId(RelayClient relay) async {
    if (_geraetId != null) return;
    // Ein Umzug (Kennung ueber 127, siehe [_oeffne]) ist nie Geraet 1: das
    // Hauptgeraet hatte schon immer die 1.
    final umzug = _geraetUmzug;
    List<int>? liste;
    try {
      liste = await relay.geraeteliste(myId);
      // Die Geraeteliste (geraeteverwaltung.dart) braucht diese Antwort
      // gleich noch einmal — so fragt sie nicht ein zweites Mal.
      _relayKenntGeraete = liste != null;
    } on RelayException catch (e) {
      // 404 heisst "diese Adresse hat noch kein Geraet" — der Normalfall bei
      // einer Erstanlage. Nur das gilt als Antwort.
      if (e.statusCode != 404) rethrow;
      liste = null;
      _relayKenntGeraete = true;
      // NACH EINER WIEDERHERSTELLUNG ist "kein Geraet" verdaechtig: siehe
      // [wiederhergestelltUnbekannt].
      if (_db?.meta('wiederherstellung_offen') == '1') {
        _db?.transaction((raw) => raw.execute(
            'INSERT INTO meta (key, value) VALUES (?,?) '
            'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
            ['wiederherstellung_unbekannt', '1']));
      }
    }
    // Die Frage ist beantwortet — so oder so.
    _db?.transaction((raw) =>
        raw.execute("DELETE FROM meta WHERE key = 'wiederherstellung_offen'"));
    _merkeGeraeteZahl(liste);
    _setzeGeraetId(liste == null || (liste.isEmpty && !umzug)
        ? 1
        : _neueGeraetId(liste));
    if (umzug) {
      _geraetUmzug = false;
      // Unter der neuen Kennung gibt es noch keine Anmeldung.
      _vergissAnmeldung();
    }
  }

  /// Ein Zweitgeraet aus 1.9.x, dessen Kennung ueber 127 lag, zieht beim
  /// naechsten Verbinden um.
  bool _geraetUmzug = false;

  /// Eine freie Zufallskennung aus 2 .. [geraeteKennungMax].
  ///
  /// [belegt]: die Kennungen, die der Relay fuer diese Adresse schon fuehrt —
  /// die werden nicht noch einmal vergeben. Bei hoechstens [geraeteMax]
  /// Geraeten sind immer ueber 120 frei.
  ///
  /// (Bis 1.9.x: aus 2 .. 2^31−1, siehe [geraeteKennungMax].)
  ///
  /// `Random.secure()` und nicht der gewoehnliche Zufall: die Kennung landet
  /// oeffentlich beim Relay, und eine vorhersagbare liesse einen Fremden
  /// gezielt die Zeile eines Geraets belegen, das sich gerade erst anmeldet.
  ///
  /// Kollisionen sind nur INNERHALB einer Adresse moeglich. Bei fuenf Geraeten
  /// sind vier Kennungen zufaellig, Geburtstagsschranke
  /// `py -c "d=5;print((d-1)*(d-2)/2/2**31)"` -> 2.79e-09, also eins in rund
  /// 358 Millionen.
  int _neueGeraetId([List<int>? belegt]) {
    final frei = [
      for (var i = 2; i <= geraeteKennungMax; i++)
        if (!(belegt ?? const <int>[]).contains(i)) i,
    ];
    return frei[_zufall.nextInt(frei.length)];
  }

  void _merkeGeraeteZahl(List<int>? liste) {
    if (liste != null) _geraeteZahl = liste.length;
  }

  /// Loescht den Vermerk, beim Relay angemeldet zu sein (siehe
  /// [RelayUnbekannt]).
  void _vergissAnmeldung() {
    _db?.transaction((raw) => raw.execute(
        "DELETE FROM meta WHERE key IN ('relay_prekey_count', "
        "'relay_angemeldet_bei', 'prekey_gemeldet_bis', 'kyber_gemeldet_bis')"));
  }

  Future<void> _meldeAn(RelayClient relay) async {
    final store = _store!;
    final db = _db!;
    // NUR SCHLUESSEL HOCHLADEN, DIE DER RELAY NOCH NIE HATTE.
    //
    // Die Anmeldung ERSETZT den Vorrat beim Relay. Bis 2.0.0 gingen dabei alle
    // lokalen Einmalschluessel hin — auch solche, die der Relay schon an eine
    // Gegenstelle ausgegeben hatte, deren Erstnachricht nur noch nicht da
    // war. Der Relay gab sie dann ein zweites Mal aus, und die Erstnachricht
    // des Zweiten scheiterte am verbrauchten Schluessel (dieselbe Klasse wie
    // Audit PR-4). Jetzt merkt sich die App, bis zu welcher Nummer sie
    // gemeldet hat. Den VOLLEN Bestand bekommt nur ein Relay, der uns nicht
    // kennt (erste Anmeldung, anderer Relay, `RelayUnbekannt`) — dort gab es
    // nichts auszugeben.
    final ecBis = int.tryParse(db.meta('prekey_gemeldet_bis') ?? '');
    final kyBis = int.tryParse(db.meta('kyber_gemeldet_bis') ?? '');
    final voll = ecBis == null || kyBis == null;
    // Die aelteren bleiben nur hier liegen: gegen sie kann noch eine
    // Erstnachricht unterwegs sein.
    List<int> neueste(int hoechstens, Iterable<int> ids) {
      final alle = ids.toList()..sort();
      return alle.sublist(max(0, alle.length - hoechstens));
    }

    List<int> neueEc() => neueste(preKeyJeAnmeldung,
        store.state.preKeys.keys.where((id) => voll || id > ecBis));
    List<int> neueKy() => neueste(kyberJeAnmeldung,
        _kyberEinmalIds(store).where((id) => voll || id > kyBis));
    // Keine neuen Einmalschluessel, aber eine Anmeldung (etwa nach einer
    // Erneuerung des signierten Prekeys): sie leerte den Vorrat beim Relay.
    // Also zuerst einen frischen Satz anlegen.
    if (!voll && neueEc().isEmpty && neueKy().isEmpty) {
      await _fuelleVorratAuf(frisch: true);
      // WAEHREND DES WARTENS GESPERRT: nichts mehr melden. Der Satz waere
      // leer und ersetzte den Vorrat beim Relay.
      if (!identical(_store, store)) throw const NotInitializedException();
    }
    final spk = (await store.loadSignedPreKey(_aktuellerSpkId(store)!))!;
    final lastResort = (await store.loadKyberPreKey(store.letzteRettungId!))!;
    final otk = <PreKeyRecord>[
      for (final id in neueEc()) (await store.loadPreKey(id))!,
    ];
    final kyberOtk = <KyberPreKeyRecord>[
      for (final id in neueKy()) (await store.loadKyberPreKey(id))!,
    ];
    await relay.register(
      PreKeyBundleBridge.toRelay(
        identity: store.identity,
        signedPreKey: spk,
        lastResortKyber: lastResort,
        oneTimePreKeys: otk,
        oneTimeKyberPreKeys: kyberOtk,
        // GERAET 1 SCHICKT NICHTS MIT. Damit sind die signierten Bytes Zeichen
        // fuer Zeichen die von vor der Umstellung — siehe RelayClient
        // `geraeteKennung`.
        deviceId: geraetId == 1 ? null : geraetId,
      ),
    );
    _db!.transaction((raw) {
      void setze(String k, String v) => raw.execute(
          'INSERT INTO meta (key, value) VALUES (?,?) '
          'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
          [k, v]);
      setze('relay_prekey_count', _buendelStand(store));
      setze('relay_angemeldet_bei', relayUri.toString());
      setze('prekey_gemeldet_bis',
          '${store.state.preKeys.keys.fold<int>(ecBis ?? 0, max)}');
      setze('kyber_gemeldet_bis',
          '${_kyberEinmalIds(store).fold<int>(kyBis ?? 0, max)}');
    });
  }

  /// Wartet, bis der Relay steht — hoechstens [dauer].
  ///
  /// Baut die Verbindung selbst auf, wenn keine da ist. Wirft erst, wenn es
  /// wirklich nicht geht; dann ist es ein echter Netzfehler und kein
  /// Wettlauf.
  Future<RelayClient> _wartAufVerbindung(
      {Duration dauer = const Duration(seconds: 15)}) async {
    final r = _relay;
    if (r != null && r.isConnected) return r;

    // NICHT NUR WARTEN, SONDERN AUCH ANSTOSSEN: wer aus der Dateiauswahl
    // zurueckkommt, hat vielleicht schon einen Wiederaufbau laufen — dann
    // kehrt connect() sofort zurueck, weil es den Zustand kennt.
    unawaited(connect());

    final ende = DateTime.now().add(dauer);
    while (DateTime.now().isBefore(ende)) {
      final jetzt = _relay;
      if (jetzt != null && jetzt.isConnected) return jetzt;
      if (_conn == ConnectionState.error) break;
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    throw const RelayException('nicht verbunden');
  }

  /// Was der Verbindungstest braucht, um die Kette nachzugehen.
  ///
  /// Der Kern gibt seine Innereien NICHT heraus — er reicht eine kleine
  /// Ansicht darauf. So kann der Test denselben Relay und dasselbe Lager
  /// benutzen wie der Betrieb, ohne dass irgendwo eine zweite Wahrheit
  /// darueber entsteht, welcher Server gerade gilt.
  TestUmgebung get testUmgebung => _KernUmgebung(this);

  /// NUR FUER WERKZEUGE: der offene Relay.
  ///
  /// Damit tool/dicke_datei.dart den Anhang-Versand mit denselben Teilen
  /// fahren kann wie der Betrieb, statt sie nachzubauen und dabei
  /// moeglicherweise am Fehler vorbei.
  @visibleForTesting
  RelayClient get relayFuerTest {
    final r = _relay;
    if (r == null) throw const RelayException('nicht verbunden');
    return r;
  }

  /// NUR FUER WERKZEUGE: eine Marke ueber die offene Verbindung holen.
  ///
  /// Damit tool/lager_durchstich.dart genau den Weg gehen kann, den die App
  /// geht — ohne den ganzen Anhang-Versand nachzubauen und dabei
  /// moeglicherweise am Fehler vorbei.
  @visibleForTesting
  Future<BlobMarke> markeFuerTest(String kennung, int groesse) {
    final r = _relay;
    if (r == null) throw const RelayException('nicht verbunden');
    return r.holeMarke(kennung, groesse);
  }

  @override
  Future<void> disconnect() async {
    _geraeuschTakt?.cancel();
    await _raeumeVerbindungAb();
    // EINE TOTE LEITUNG ZU SCHLIESSEN DAUERT SEKUNDEN. Steht inzwischen die
    // naechste, gehoert der Zustand ihr.
    if (_relay != null) return;
    _setzeVerbindung(ConnectionState.disconnected);
  }

  Future<void> _raeumeVerbindungAb() async {
    _abgleich.halte();
    // ERST AUSHAENGEN, DANN WARTEN: ab hier kommt nichts mehr herein, auch
    // wenn das Schliessen dauert.
    final abo = _relayAbo;
    _relayAbo = null;
    final r = _relay;
    _relay = null;
    await abo?.cancel();
    await r?.dispose();
  }

  /// Haengt die Leitung sofort aus und schliesst sie nebenher — fuer Sperren
  /// und Loeschen. Beide duerfen nie auf das Netz warten.
  void _trenneNebenher() =>
      unawaited(_raeumeVerbindungAb().then<void>((_) {}, onError: (Object _) {}));

  void _verarbeiteRelayEreignis(RelayEvent e) {
    switch (e) {
      case RelayMessage():
        unawaited(_verarbeiteEingang(e));
      case RelayPreKeysLow():
        unawaited(_fuelleNachUndMelde());
      case RelayDisconnected(
          :final closeCode,
          :final stillTot,
          :final hatGeantwortet
        ):
        // VOR dem Zustandswechsel, wie bei [_merkeAbsage].
        _leitung.stillTot = !stillTot
            ? 0
            : hatGeantwortet
                ? 1
                : _leitung.stillTot + 1;
        // MITTEN IN DER VERBINDUNG GESPERRT: das ist kein Abriss, nach dem es
        // gleich weitergeht.
        if (closeCode == 4423) {
          _merkeAbsage(const RelayException('gesperrt', code: 'gesperrt'));
          _setzeVerbindung(ConnectionState.error);
          break;
        }
        _setzeVerbindung(ConnectionState.disconnected);
      case RelayProtocolError():
        // Nicht toedlich. Die Verbindung steht weiter.
        break;
      case RelayNeuesteFassung(:final fassung):
        _neuesteFassung = fassung;
        if (!_fassungCtl.isClosed) _fassungCtl.add(fassung);
      case RelayKeineFassung():
        _neuesteFassung = null;
        if (!_fassungCtl.isClosed) _fassungCtl.add(null);
      // Die Geraeteliste: der Relay gibt nur Hinweise, die Liste selbst
      // wird geholt und geprueft (geraeteverwaltung.dart).
      case RelayAbgemeldet():
      case RelayGeraetelisteNeu():
        unawaited(_frischeEigeneListeAuf());
      case RelayBeitritt():
        unawaited(_pruefeBeitritte());
    }
  }

  String? _neuesteFassung;
  final _fassungCtl = StreamController<String?>.broadcast();

  @override
  String? get neuesteFassung => _neuesteFassung;

  @override
  Stream<String?> get neuesteFassungGemeldet => _fassungCtl.stream;

  Future<void> _fuelleNachUndMelde() async {
    final relay = _relay;
    if (relay == null) return;
    // FRISCH, nicht "falls lokal zu wenige": der Relay hat gesagt, dass SEIN
    // Vorrat knapp ist, und der lokale Bestand weiss davon nichts (siehe
    // [_fuelleVorratAuf] `frisch`). Bis zum Gesamtlauf vom 16.10.2026 hiess es
    // hier "falls lokal zu wenige" — der Relay meldete unter 20 Kyber-Schluesseln
    // knapp, die App fuellte erst unter 5 nach, und meldete sich bei jedem
    // Verbinden ergebnislos neu an, bis die Anmeldebremse griff.
    await _fuelleVorratAuf(frisch: true);
    try {
      await _meldeAn(relay);
    } catch (_) {
      // Beim naechsten Verbinden erneut. Kein Grund, die Sitzung abzubrechen.
    }
  }

  // ═══════════════════════════════════════════════════════════════ Nahbereich

  /// Baut den Nahbereich neu auf — oder haelt ihn an.
  ///
  /// Aufzurufen, wann immer sich etwas aendert, wovon er abhaengt: der
  /// Schalter, die Kontaktliste, die Anwesenheit eines Kontakts. Er wird dabei
  /// wirklich neu aufgesetzt und nicht nachgebessert; das kostet, wer gerade
  /// in Reichweite ist, und das ist der Preis dafuer, dass es genau EINEN Weg
  /// gibt, auf dem dieser Zustand entsteht.
  ///
  /// Weil das Aufsetzen teuer ist, darf der Aufruf billig sein: [_setzeNaheAuf]
  /// sieht nach, ob sich an der Kontaktliste ueberhaupt etwas geaendert hat.
  /// Erst dadurch laesst sich diese Zeile auch dorthin stellen, wo man nicht
  /// vorher weiss, ob sie noetig ist — auf den Empfangsweg.
  Future<void> _richteNaheEin() =>
      _nahLauf = _nahLauf.then((_) => _setzeNaheAuf());

  /// Haelt den Funk an und vergisst, wofuer er lief.
  ///
  /// Beides gehoert zusammen: bliebe der Stand stehen, hielte der Kern nach
  /// einem Aufschliessen die Kontaktliste fuer schon eingerichtet und liesse
  /// den Funk aus.
  Future<void> _haltNahe() async {
    _nahStand = null;
    // VOR DEM WARTEN: danach koennte schon wieder aufgeschlossen sein, und das
    // hier legte den neuen weg.
    _legeWeiterWeg();
    await _nah?.halt();
  }

  /// Was nur im Arbeitsspeicher ueber Kontakte steht: der Nahbereich mit
  /// allen Schluesseln, die Geheimnisse, aus denen sie kommen, das
  /// Weiterreichen und die Merker zu Zustellung und Buendeln. Fuer Sperren,
  /// Loeschen und Abmelden; ohne Warten.
  void _vergissKontaktwissen() {
    _vergessenZahl++;
    _nah?.vergiss();
    _legeWeiterWeg();
    _nahGeheimnisse.clear();
    _buendelZuletzt.clear();
    _ebenZugestellt.clear();
  }

  /// Ob dieses Geraet ueberhaupt funken darf.
  ///
  /// NUR GERAET 1, UND ZWAR AUF BEIDEN SEITEN DES FUNKS. Der Umschlag des
  /// Nahbereichs fuehrt heute nur [Fassung][Art][Chiffretext] (envelope.dart)
  /// — es gibt kein Feld fuer das Absendergeraet. Deshalb schreibt
  /// [_verarbeiteNaheEingang] jedem Funkeingang fest "Geraet 1" auf, und
  /// [_schickeBuendelUeberFunk] antwortet mit einer Karte ohne `device_id`,
  /// die die Gegenseite ebenfalls als Geraet 1 ablegt.
  ///
  /// Funkte ein Zweitgeraet mit, landete SEIN Schluesselmaterial bei der
  /// Gegenstelle unter "adresse:1" — und weil [_bauSitzungen] eine bestehende
  /// Sitzung nie ersetzt, blieb es dort fuer immer. Alles, was die Gegenstelle
  /// danach an Geraet 1 schickt, ist fuer Geraet 1 unlesbar; der Ratchet wird
  /// beim Fehlschlag trotzdem festgeschrieben. Stiller, dauerhafter Verlust,
  /// derselbe wie in §10.
  ///
  /// Fuer jeden Nutzer mit EINEM Geraet aendert das nichts: dessen Kennung ist
  /// 1 (§1), und wer nie verbindet ("nur in der Naehe") bleibt es dauerhaft.
  /// ponytail: Funk nur fuer Geraet 1. Geraetefaehig zu werden heisst, den
  /// Umschlag um ein Absenderfeld zu erweitern — Protokollaenderung.
  bool get _darfFunken => geraetId == 1;

  Future<void> _setzeNaheAuf() async {
    final store = _store;
    if (store == null || !_prefs.naheAn || !_darfFunken) {
      // Auch beim Sperren und beim Loeschen: ohne Schluessel kaeme keine
      // eingehende Nachricht mehr durch, und weiterzufunken hiesse, die eigene
      // Anwesenheit fuer nichts in die Gegend zu rufen.
      await _haltNahe();
      return;
    }

    final kontakte = _nahKontakte();
    // NUR WAS WIRKLICH EINGEHT, nicht "irgendetwas an einem Kontakt ist
    // anders": der Nahbereich sieht die Adressen und die daraus abgeleiteten
    // Geheimnisse. Ein geaenderter Anzeigename oder ein gesetztes Haekchen
    // "geprueft" aendern am Funk nichts — darauf neu aufzusetzen kostete
    // jeden, der gerade in Reichweite ist.
    //
    // SORTIERT, UND NICHT IN DER REIHENFOLGE DER ABLAGE: `alleKontakte` ordnet
    // nach dem Zeitpunkt des Hinzufuegens, und zwei Kontakte aus derselben
    // Millisekunde koennen zwischen zwei Abfragen die Plaetze tauschen. Das
    // waere ein Neuaufbau ohne jede Aenderung — verglichen wird, WER dabei
    // ist, nicht in welcher Reihenfolge.
    final stand = (kontakte.map((k) => k.adresse).toList()..sort()).join('\n');
    // Das Weiterreichen erkennt mehr Leute als der Nahbereich, siehe
    // [_reiseKontakte]. Aendert sich nur bei ihm etwas, genuegt das hier.
    final reiseStand = !_prefs.weiterreichen
        ? null
        : (_reiseAdressen().toList()..sort()).join('\n');
    if (_nahStand == stand && _reiseStand == reiseStand) return;

    final nah = _nah ??= _nahFactory();
    // EINMAL abonnieren und nicht bei jedem Aufsetzen: der Strom des
    // Nahbereichs ueberlebt sein `halt`, ein zweites Abonnement machte aus
    // jeder ankommenden Nachricht zwei.
    _nahAbo ??= nah.eingang.listen((u) => unawaited(_verarbeiteNaheEingang(u)));
    // DAS SCHLUESSELBUENDEL UEBER FUNK.
    //
    // Ohne das hier bleibt die ERSTE Nachricht an einen neuen Kontakt mit
    // "nur in der Naehe" fuer immer liegen: eine Sitzung braucht das Buendel
    // der Gegenseite, und das holte die App bisher ausschliesslich vom Relay.
    // Ein Messenger, der ohne Internet arbeiten soll, kam damit ohne Internet
    // nie ins Gespraech.
    _nahPostAbo ??=
        nah.sonderpost.listen((p) => unawaited(_verarbeiteSonderpost(p)));
    // DAS GEGENSTUECK ZU connect(): dort stoesst die stehende Verbindung den
    // Nachversand an, hier tut es ein Kontakt, der wieder in Reichweite kommt.
    // Ohne diese Zeile gibt es mit "nur in der Naehe" ueberhaupt keinen
    // Nachversand — es gibt dort ja kein Verbinden.
    _nahDaAbo ??= nah.neuInReichweite.listen((_) => _stosseNachversandAn());

    try {
      // SCHON HIER WIRD GEWARTET, und der Funk weiss noch von nichts. Faellt
      // die Sperre jetzt, funkte er gleich mit den Geheimnissen von eben.
      final zahl = _vergessenZahl;
      final weiter = await _holeWeiter(store);
      if (zahl != _vergessenZahl) return;
      await nah.starte(
        kontakte: kontakte,
        eigenerOeffentlicher: store.identity.rawPublicKey,
        weiter: weiter,
      );

      // NACH DEM WARTEPUNKT NOCH EINMAL PRUEFEN — sonst funkt ein gesperrtes
      // Telefon weiter.
      //
      // `starte` dauert: Leuchtfeuer rechnen, werben, suchen, Postfach
      // oeffnen. Waehrenddessen kann der Nutzer sperren. `lock()` ruft
      // `_haltNahe()` DIREKT und nicht ueber `_nahLauf` — es soll ja gerade
      // nicht hinter einem laufenden Aufbau warten. Beides zusammen heisst:
      // das Anhalten passiert MITTEN im Aufbauen, und der Aufbau schaltet
      // danach alles wieder ein.
      //
      // Gemessen am 27.07.2026 von einem Widerlegungsagenten: nach `lock()`
      // stand `suchtGerade` weiter auf true. Ein gesperrtes Geraet, das seine
      // Anwesenheit weiter in die Gegend ruft — genau das, was der Naheteil
      // sonst ueberall vermeidet.
      //
      // Kein Laufzettel noetig: die Bedingung, die hier gilt, ist dieselbe
      // wie oben. Wer sie danach nicht mehr erfuellt, hat umgelegt.
      if (_store == null || !_prefs.naheAn) {
        await _haltNahe();
        return;
      }
      // NUR EIN NICHTLEERER STAND GILT ALS EINGERICHTET.
      //
      // Bei leerer Kontaktliste kehrt `nah.starte` um, ohne etwas zu senden.
      // Wer das trotzdem vermerkte, sperrte sich selbst aus: der Vergleich
      // `_nahStand == stand` oben griffe beim naechsten Anlass nicht mehr,
      // und der Funk bliebe fuer immer aus — genau der Zustand, in dem ein
      // Telefon am 27.07. stundenlang stumm war, obwohl der Schalter an war.
      //
      // AUSSER, WIR TRAGEN FUER ANDERE: dann laeuft er auch ohne Kontakte.
      _nahStand = stand.isEmpty && weiter == null ? null : stand;
      _reiseStand = reiseStand;
      if (weiter != null) _stosseNachversandAn();
    } catch (_) {
      // Dieselbe Vertragsregel wie beim Relay: kein Bluetooth ist ein Zustand,
      // keine Ausnahme. Die Naehe ist die Ausfallsicherung — faellt sie aus,
      // bleibt der Hauptweg, und die App laeuft weiter.
      //
      // UND KEIN STAND: ein misslungener Aufbau darf nicht als eingerichtet
      // gelten, sonst versuchte es der naechste Anlass gar nicht mehr.
      _nahStand = null;
    }
  }

  // ═══════════════════════════════════════════════════════════ Weiterreichen
  //
  // Du → Fremder → Freund (docs/WEITERREICHEN.md). Der Kern tut drei Dinge:
  //
  //   HINAUS   Was weder ueber den Relay noch direkt ging, bekommt zusaetzlich
  //            eine Reise ueber fremde Handys ([_gibAufReise]). Es bleibt dabei
  //            "wird gesendet": kommt das Netz zurueck, geht es ganz normal
  //            hinaus, und der Empfaenger verwirft die zweite Kopie.
  //   HEREIN   Was ueber Fremde kommt, laeuft durch denselben Eingang wie alles
  //            andere ([_nimmUmschlag]). Erst danach entsteht die Quittung.
  //   ZURUECK  Die Quittung beweist, dass der Kern des Empfaengers die Nachricht
  //            abgelegt hat, und zaehlt wie eine Zustellquittung.

  String? _reiseStand;

  /// Zaehlt jedes [_vergissKontaktwissen].
  int _vergessenZahl = 0;

  /// Nicht `const`, damit ein Test nicht eine Minute auf eine Quittung wartet.
  @visibleForTesting
  Reisegrenzen reisegrenzen = const Reisegrenzen();

  @visibleForTesting
  Weiterreichen? get weiterFuerTest => _weiter;

  /// Baut das Weiterreichen auf oder gibt null, wenn der Schalter aus ist.
  Future<Weiterreichen?> _holeWeiter(BitdmSignalStore store) async {
    final db = _db;
    if (!_prefs.weiterreichen || db == null) {
      _legeWeiterWeg();
      return null;
    }
    var w = _weiter;
    if (w == null) {
      w = _weiter = Weiterreichen(
          ablage: _holeRucksack()!,
          grenzen: reisegrenzen,
          nochNoetig: _reiseNochNoetig,
          fuerAndere: true);
      _reiseAbo = w.eingang.listen((p) => unawaited(_verarbeiteReisepost(p)));
      _reiseZugestelltAbo = w.zugestellt.listen(_reiseAmZiel);
    }
    await w.starte(
      kontakte: _reiseKontakte(),
      eigenerOeffentlicher: store.identity.rawPublicKey,
    );
    return w;
  }

  /// Die Tabellen dazu. Auch da, wenn der Funk gerade aus ist: was in der Zeit
  /// ueber den Relay kommt, muss vermerkt werden ([_warSchonDa]).
  DatenbankRucksack? _holeRucksack() {
    final db = _db;
    if (!_prefs.weiterreichen || db == null) return _rucksack = null;
    final da = _rucksack;
    return da != null && identical(da.db, db)
        ? da
        : _rucksack = DatenbankRucksack(db);
  }

  static bool _kannReisen(PayloadKind art) =>
      art == PayloadKind.text || art == PayloadKind.umfrage;

  /// Eine Nachricht, die schon einmal hier war und NICHT MEHR im Verlauf steht:
  /// geloescht, verfallen, zurueckgenommen, oder ein Codewort, das nie darin
  /// stand. Ihre zweite Kopie legt nichts mehr ab und loest nichts mehr aus.
  bool _warSchonDa(String von, Payload p) =>
      _kannReisen(p.kind) &&
      p.text.isNotEmpty &&
      _chats!.nachricht(von, von, p.messageId) == null &&
      (_holeRucksack()?.warSchonDa(von, p.messageId) ?? false);

  /// Legt das Weiterreichen weg, OHNE WARTEN: es vergisst dabei alles, was im
  /// Arbeitsspeicher steht. Die Pakete liegen weiter in der Datenbank.
  void _legeWeiterWeg() {
    final w = _weiter;
    _weiter = null;
    _reiseStand = null;
    _rucksack = null;
    w?.vergiss();
    unawaited(_reiseAbo?.cancel());
    _reiseAbo = null;
    unawaited(_reiseZugestelltAbo?.cancel());
    _reiseZugestelltAbo = null;
    unawaited(w?.dispose());
  }

  /// Wessen Pakete wir erkennen: jeder Kontakt, den wir angenommen und nicht
  /// blockiert haben.
  ///
  /// AUCH WER UNSERE ANWESENHEIT NICHT SIEHT (`zeigtAnwesenheit` aus), anders
  /// als in [_nahKontakte]. Dort ginge es um ein Leuchtfeuer, das ihm sagt, dass
  /// wir da sind. Ein Paket ueber Fremde sagt ihm nichts darueber, wo wir sind.
  Iterable<String> _reiseAdressen() => [
        for (final k in _chats!.alleKontakte())
          if (k.state != ContactState.incomingPending &&
              k.id != myId &&
              !_chats!.istBlockiert(k.id))
            k.id,
      ];

  List<NahKontakt> _reiseKontakte() => [
        for (final id in _reiseAdressen())
          if (_nahGeheimnis(id) case final geheimnis?)
            NahKontakt(
              adresse: id,
              identitaet: BitdmAddress.decode(id),
              geheimnis: geheimnis,
            ),
      ];

  static String _reiseKennung(String an, String nachricht) => '$an $nachricht';

  /// Eine Nachricht reist, solange sie nicht zugestellt, nicht geloescht, nicht
  /// zurueckgenommen und ihr Empfaenger nicht blockiert ist. "Gesendet" genuegt nicht: beim Relay liegt
  /// sie dann, aber ein Freund ohne Netz bekommt sie dort nicht.
  bool _reiseNochNoetig(String kennung) {
    final chats = _chats;
    final i = kennung.indexOf(' ');
    if (chats == null || i < 0) return true;
    final an = kennung.substring(0, i);
    final m = chats.nachricht(an, myId, kennung.substring(i + 1));
    return m != null &&
        !m.widerrufen &&
        m.status.index < MessageStatus.delivered.index &&
        !chats.istBlockiert(an);
  }

  /// Ob diese Nachricht ueberhaupt ueber Fremde darf.
  ///
  /// NUR EIGENE TEXTE UND UMFRAGEN IM ZWEIERCHAT. Quittungen braucht es nicht,
  /// die Reise hat ihre eigene. Eine Kontaktanfrage erkennt der andere nicht:
  /// er hat uns noch nicht als Kontakt. Teile der zwoelf Woerter reisen nicht
  /// auf fremden Handys, auch nicht verschluesselt.
  bool _darfReisen(String an, String? nachricht, PayloadKind art) =>
      _weiter != null &&
      nachricht != null &&
      an != myId &&
      !_istGruppe(an) &&
      _kannReisen(art) &&
      !(_chats?.geheimeNachrichten().contains(nachricht) ?? true);

  void _gibAufReise(
      String an, Uint8List umschlag, String? nachricht, PayloadKind art) {
    if (!_darfReisen(an, nachricht, art)) return;
    // Passt sie nicht in ein Paket oder ist der Rucksack voll, bleibt es beim
    // Warten. Das ist derselbe Zustand wie ohne Weiterreichen.
    unawaited(_weiter!
        .sende(an, umschlag, _reiseKennung(an, nachricht!))
        .then<void>((_) {}, onError: (Object _) {}));
  }

  Future<void> _verarbeiteReisepost(Reisepost post) async {
    final w = _weiter;
    final store = _store;
    if (w == null || store == null) return;
    final bool gelesen;
    try {
      gelesen = await _nimmUmschlag(
        von: post.von,
        vonGeraet: 1,
        umschlag: post.umschlag,
        // Kein Zeichen "Direkt": sie ging ueber fremde Handys.
        ueberNaehe: false,
        nachweisFuer: null,
      );
    } catch (_) {
      // DIE ABLAGE HAT NICHT GESCHRIEBEN, aber der Schluessel dieser Nachricht
      // ist verbraucht. Kaeme sie wieder, hiesse es "doppelt", und das galte als
      // "liegt schon hier". Deshalb: nie quittieren. Der Absender hat sie noch
      // und schickt sie auf dem gewohnten Weg.
      if (identical(_weiter, w)) {
        try {
          w.nichtLesbar(post);
        } catch (_) {
          // Auch das ging nicht auf die Platte. Im Speicher gilt es trotzdem.
        }
      }
      return;
    }
    // GESPERRT ODER AUSGESCHALTET, WAEHREND WIR LASEN: dann ist nicht sicher,
    // ob etwas auf der Platte steht. Sie kommt nach dem Aufschliessen wieder.
    if (!identical(_weiter, w) || !identical(_store, store)) return;
    gelesen ? w.verarbeitet(post) : w.nichtLesbar(post);
  }

  /// Die Quittung fuer eine eigene Nachricht ist da: sie kam ueber Fremde an.
  void _reiseAmZiel(String kennung) {
    final chats = _chats, store = _store;
    final i = kennung.indexOf(' ');
    if (chats == null || store == null || i < 0) return;
    final an = kennung.substring(0, i), id = kennung.substring(i + 1);
    final m = chats.nachricht(an, myId, id);
    if (m == null) return;
    // OHNE DAS ZEICHEN "Direkt": sie ging ueber fremde Handys, und vielleicht
    // liegt sie auch beim Relay.
    chats.setzeStatus(an, myId, id, MessageStatus.sent);
    _quittiere(an, [id], MessageStatus.delivered);
    // SEINE ANDEREN GERAETE HABEN NICHTS BEKOMMEN: auf Reisen geht nur der
    // Umschlag fuer Geraet 1. Und "zugestellt" fasst der Nachversand nicht mehr
    // an, also einzeln vormerken.
    final rest = {..._bekannteGeraete(store, an), ..._nochOhneSitzung(store, an)}
      ..remove(1);
    if (m.status == MessageStatus.sending && rest.isNotEmpty) {
      chats.merkeNachzuegler(Nachzuegler(
          chat: an,
          id: id,
          an: an,
          geraete: rest,
          seit: DateTime.now().toUtc()));
      _stosseNachversandAn();
    }
    // DIE EIGENEN ANDEREN GERAETE bekommen ihre Kopie sonst mit dem Versand.
    // Der hat hier nie stattgefunden.
    if (m.status == MessageStatus.sending && _hatEigeneGeraete(store)) {
      unawaited(_spiegleAnEigeneGeraete(
              store, an, nachversand(m, _fristFuer(an)), nachricht: id)
          .catchError((Object _) {}));
    }
  }

  /// Wie viele Kontakte zuletzt am Funk teilgenommen haben.
  ///
  /// Aus `_nahStand` gelesen und nicht neu gezaehlt: gefragt ist, womit der
  /// Funk WIRKLICH laeuft, nicht was die Datenbank gerade hergibt. Weichen
  /// die beiden voneinander ab, ist genau das der Fehler, den der
  /// Verbindungstest zeigen soll.
  int get _nahKontakteZahl {
    final st = _nahStand;
    if (st == null || st.isEmpty) return 0;
    return st.split('\n').length;
  }

  /// Die Kontakte, die am Nahbereich teilnehmen.
  ///
  /// WER `zeigtAnwesenheit` AUSGESCHALTET HAT, IST GAR NICHT DABEI — weder
  /// wird fuer ihn ein Leuchtfeuer ausgesendet noch eines von ihm erwartet.
  /// Nur das eine von beiden hiesse: ihn nicht mehr finden, ihm aber weiter
  /// zeigen, wo man ist.
  ///
  /// `incomingPending` IST NIE DABEI, und das ist eine Sicherheitsgrenze.
  ///
  /// Vorher nahm diese Liste JEDEN Kontakt. Ein Eingang von einem Unbekannten
  /// legt aber einen Kontakt `incomingPending` mit `zeigtAnwesenheit = true`
  /// an. Eine einzige Nachricht genuegte damit, und das Geraet sendete ein
  /// Leuchtfeuer, das der Absender aus seinem eigenen Schluessel und der
  /// oeffentlichen Adresse des Empfaengers selbst ausrechnen kann —
  /// Anwesenheitserkennung fuer jeden, der die Adresse kennt, ohne dass die
  /// Anfrage je angenommen wurde. Bei einer ignorierten Anfrage (Werbe- oder
  /// Belaestigungspost) blieb das dauerhaft so.
  ///
  /// Das widersprach der Zusage in der App („nur wer dich als Kontakt hat,
  /// erkennt, dass du es bist“, data.dart) und dem Entwurf in
  /// docs/NAHBEREICH.md („Fremde sind unsichtbar — von Bauart“). Jetzt gilt
  /// beides wortwoertlich: wer hereinschreibt, bekommt keine Anwesenheit, bis
  /// der Nutzer die Anfrage annimmt. [acceptRequest] setzt den Nahbereich
  /// dafuer neu auf.
  ///
  /// `outgoingPending` IST DABEI, und zwar bewusst: Diese Adresse hat der
  /// Nutzer selbst eingetippt oder abgescannt, die Einwilligung liegt also
  /// vor. Fuer einen Angreifer ist der Zustand nicht erreichbar — er kann
  /// nicht bewirken, dass jemand IHN hinzufuegt. Ihn auszuschliessen wuerde
  /// dagegen den Modus „nur in der Naehe“ treffen, in dem genau dieser
  /// Kontakt erkannt werden muss, bevor irgendetwas laufen kann
  /// (test/nah/nahweg_test.dart, Gruppe „Nur in der Naehe“).
  List<NahKontakt> _nahKontakte() => [
        for (final k in _chats!.alleKontakte())
          // Die Notizen sind kein Gegenueber, nach dem man suchen koennte.
          if (k.state != ContactState.incomingPending &&
              k.zeigtAnwesenheit &&
              k.id != myId &&
              // Auf einem anderen eigenen Geraet blockiert: der Chat steht
              // hier noch, ein Leuchtfeuer bekommt die Person nicht mehr.
              !_chats!.istBlockiert(k.id))
            if (_nahGeheimnis(k.id) case final geheimnis?)
              NahKontakt(
                adresse: k.id,
                identitaet: BitdmAddress.decode(k.id),
                geheimnis: geheimnis,
              ),
      ];

  /// Das gemeinsame Geheimnis mit einem Kontakt, aus seiner ADRESSE.
  ///
  /// Kein Server dafuer: die Adresse IST der oeffentliche Identitaetsschluessel
  /// (siehe address.dart), und X25519 braucht sonst nur den eigenen privaten.
  /// Ein Nahbereich, der erst beim Relay nachfragen muesste, waere kein
  /// Nahbereich.
  ///
  /// Gerechnet wird ueber libsignal und nicht ueber das cryptography-Paket, weil
  /// der eigene private Schluessel in libsignals Form vorliegt. Dass beide Wege
  /// dieselben 32 Byte liefern, ist gemessen — test/nah/schluesselbruecke_test.
  ///
  /// NULL, WENN DIE ADRESSE KEINEN BRAUCHBAREN SCHLUESSEL TRAEGT. Die
  /// offizielle libsignal (seit 2.0.0) lehnt Schluessel niedriger Ordnung ab,
  /// statt ein Null-Geheimnis zu liefern — das ist richtig so, darf aber nicht
  /// die ganze Liste der Nahkontakte umwerfen. Ein solcher Kontakt nimmt
  /// einfach nicht am Nahbereich teil.
  Uint8List? _nahGeheimnis(String adresse) {
    final bekannt = _nahGeheimnisse[adresse];
    if (bekannt != null) return bekannt;
    try {
      // DAS TYPBYTE IST PFLICHT: `BitdmAddress.decode` liefert 32 nackte
      // Bytes, libsignal will 33 mit vorangestelltem 0x05 — das macht
      // publicKeyOfAddress. Ohne es die bekannte 33-gegen-32-Falle aus
      // signal_identity.dart.
      final eigen =
          PrivateKey.deserialize(bytes: _store!.identity.keyPair.privateKey);
      final g = Uint8List.fromList(eigen.agree(
          publicKey: SignalIdentityBridge.publicKeyOfAddress(adresse)));
      _nahGeheimnisse[adresse] = g;
      return g;
    } catch (_) {
      return null;
    }
  }

  /// NUR FUER TESTS: wartet, bis das Auf- und Abbauen durch ist.
  ///
  /// Die Kontaktwege stossen es an, ohne darauf zu warten — die Oberflaeche
  /// soll nicht auf dem Funk stehen. Ein Test, der danach nachsieht, braucht
  /// trotzdem einen Punkt, an dem er weiss, dass es fertig ist.
  @visibleForTesting
  Future<void> get nahRuhtFuerTest => _nahLauf;

  /// NUR FUER TESTS: wartet, bis der laufende Nachversand durch ist.
  @visibleForTesting
  Future<void> get nachversandRuhtFuerTest => _nachversandLauf;

  /// NUR FUER TESTS: der Nahbereich, so wie der Kern ihn benutzt.
  @visibleForTesting
  Nahbereich? get nahFuerTest => _nah;

  // ═════════════════════════════════════════════════════════════════ Eingang

  /// Ein Umschlag vom Relay.
  ///
  /// [RelayMessage.q] ist die Kennung der Zeile in der Warteschlange — nur der
  /// Relay hat eine, und nur bei ihm wird am Ende bestaetigt.
  Future<void> _verarbeiteEingang(RelayMessage roh) {
    // NUR DIE NORMALFORM. `from` kommt vom Relay; eine Adresse in anderer
    // Schreibweise ("ABC.." statt "abc..") ist fuer SignalProtocolAddress, die
    // Kontaktliste und jede Abfrage eine ANDERE Adresse — daraus wuerde ein
    // zweiter Kontakt mit eigener Sitzung derselben Person. Ein ehrlicher
    // Relay schickt so etwas nie. Verworfen UND bestaetigt: verarbeiten laesst
    // sich der Umschlag auch beim naechsten Mal nicht, und ihn bei jedem
    // Verbinden wieder zu bekommen hilft niemandem.
    if (roh.from != BitdmAddress.normalize(roh.from) ||
        !BitdmAddress.isValid(roh.from)) {
      _bestaetigeEmpfang(roh.q);
      return Future<void>.value();
    }
    return _nimmUmschlag(
      von: roh.from,
      vonGeraet: roh.vonGeraet,
      umschlag: roh.ciphertext,
      ueberNaehe: false,
      nachweisFuer: roh.q,
      am: roh.at,
    );
  }

  /// Je Gegenstelle (Adresse UND Geraet) eine Kette: Umschlaege derselben
  /// Sitzung werden nacheinander entschluesselt, nie gleichzeitig.
  ///
  /// WARUM: `decrypt` ist asynchron und liest und schreibt den Sitzungszustand.
  /// Zwei Umschlaege derselben Gegenstelle, die sich ueberlappen (der Relay
  /// liefert nach dem Verbinden einen ganzen Stapel), rasten denselben
  /// Ratchet von zwei Staenden aus weiter — der zweite ueberschreibt den
  /// Fortschritt des ersten, und die naechste Nachricht passt zu keinem der
  /// beiden.
  final _eingangsKetten = <String, Future<void>>{};

  /// UEBER ALLE ABSENDER HINWEG GILT DIE REIHENFOLGE DES RELAYS. Der Verlauf
  /// ordnet nach dem Ablegen, und mit Ketten nur je Absender wurde aus
  /// "Anna 1, Anna 2, Bob 1" in einer Gruppe "Anna 1, Bob 1, Anna 2": Antworten
  /// standen vor der Frage (Browserpruefung vom 22.12.2026, wer offline war).
  /// Jeder Umschlag wartet deshalb auf das Tor des vorigen, gleich von wem.
  ///
  /// NUR NICHT AUFS NETZ. Muss einer erst eine Geraeteliste holen
  /// ([_darfNachNachfrage]), gehen sein Tor und die seiner Nachfolger
  /// auf — sonst hielte eine langsame Antwort alle anderen Chats auf.
  Completer<void>? _letztesTor;
  final _tore = <String, List<Completer<void>>>{};
  final _amNetz = <String>{};

  /// [_darfEmpfangen], ohne dass die anderen Absender darauf warten.
  Future<bool> _darfNachNachfrage(String von, int vonGeraet) =>
      _amNetzFuer(von, vonGeraet, () => _darfEmpfangen(von, vonGeraet));

  Future<bool> _amNetzFuer(
      String von, int vonGeraet, Future<bool> Function() frage) async {
    final schluessel = '$von:$vonGeraet';
    _amNetz.add(schluessel);
    for (final tor in _tore[schluessel] ?? const <Completer<void>>[]) {
      if (!tor.isCompleted) tor.complete();
    }
    try {
      return await frage();
    } finally {
      _amNetz.remove(schluessel);
    }
  }

  /// Ein Umschlag ueber die Naehe.
  ///
  /// DERSELBE WEG WIE OBEN, und das ist der ganze Punkt: die Entschluesselung,
  /// der Umgang mit einem unbekannten Absender, das Ablegen im Verlauf und die
  /// Behandlung eines Fehlschlags stehen genau einmal da. Ein zweites Mal
  /// geschrieben waeren es zwei Fassungen, von denen die eine irgendwann
  /// nachzieht und die andere nicht.
  ///
  /// Was NICHT gleich ist: es gibt keine Zeile beim Relay, also auch nichts zu
  /// bestaetigen. Deshalb `nachweisFuer: null` — nicht als Sonderfall im
  /// Verarbeiten, sondern als das, was es ist: ein fehlender Nachweis.
  /// Beantwortet eine Buendel-Anfrage und verwertet eine Buendel-Antwort.
  ///
  /// NUR VON ERKANNTEN KONTAKTEN. Die Zuordnung kommt aus der Marke und damit
  /// aus demselben X25519-Geheimnis wie die Erkennung — wer nicht in der
  /// Kontaktliste steht, taucht hier gar nicht erst auf. Ohne das koennte
  /// jeder in Reichweite Buendel einsammeln und den Vorrat leeren.
  ///
  /// UND BEWIESEN: hier kommt nur an, was sich mit dem Schluessel dieses
  /// Kontakts oeffnen liess und nicht schon einmal da war (nahbereich.dart,
  /// rahmen.dart).
  Future<void> _verarbeiteSonderpost(NahSonderpost post) async {
    final store = _store;
    if (store == null) return;
    try {
      switch (post.typ) {
        case Nahtyp.buendelAnfrage:
          await _schickeBuendelUeberFunk(post.von);
        case Nahtyp.buendelAntwort:
          await _nimmBuendelUeberFunk(post.von, post.nutzlast);
        default:
          // Ein Typ aus einer neueren Fassung. Nichts tun ist richtig:
          // abstuerzen waere schlimmer, und raten gibt es hier nicht.
          break;
      }
    } catch (e) {
      // NUR IN DER ENTWICKLUNG. In einer Release-Fassung stand hier die
      // Adresse der Gegenstelle im Android-Log — lesbar fuer jeden mit adb
      // und fuer Fehlerberichte, die das Log mitnehmen.
      assert(() {
        // ignore: avoid_print
        print('BitDM-Nah: Sonderpost von ' + post.von +
            ' (Typ ' + post.typ.toString() + ') gescheitert: ' + e.toString());
        return true;
      }());
    }
  }

  /// Wann zuletzt ein Buendel an wen ging. Gegen das Leerfragen des Vorrats.
  final Map<String, DateTime> _buendelZuletzt = {};

  /// Wie oft dieselbe Gegenstelle ein Buendel bekommen darf.
  ///
  /// SEIT 2.0.0 KOSTET EINE ANFRAGE KEINEN EINMALSCHLUESSEL MEHR: ueber Funk
  /// gehen nur der signierte EC- und der Last-Resort-Kyber-Prekey hinaus
  /// (Audit PR-4). Bis 1.9.x war es einer je Anfrage, und ohne Grenze haette
  /// jedes Geraet in Reichweite den Vorrat leeren koennen.
  ///
  /// DIE GRENZE BLEIBT TROTZDEM. Jede Antwort ist ein Funkpaket von rund
  /// 2,5 KB (der Kyber-Schluessel allein hat 1569 Byte), und jede wird mit
  /// einem eigenen Sonderrahmen ueber BLE geschickt. Ohne Grenze koennte ein
  /// erkannter Kontakt in Reichweite dieses Telefon dauernd senden lassen —
  /// Akku und Funkzeit, die echten Nachrichten fehlen.
  ///
  /// Eine Minute ist reichlich fuer den echten Fall (man fragt einmal und baut
  /// die Sitzung auf) und eng genug, dass Leerfragen nichts bringt.
  /// KEIN `const`, DAMIT DER TEST IHN VERKUERZEN KANN. Eine Grenze, die sich
  /// nur mit echtem Warten pruefen laesst, wird nicht geprueft — und eine
  /// Sicherung ohne Test ist eine Vermutung.
  Duration buendelAbstand = const Duration(minutes: 1);

  /// Baut das eigene Buendel und schickt es ueber die Naehe.
  Future<void> _schickeBuendelUeberFunk(String an) async {
    final store = _store!;
    final nah = _nah;
    // DIE ZWEITE HAELFTE VON [_darfFunken], und sie muss hier noch einmal
    // stehen: die Karte unten hat kein `device_id`-Feld, die Gegenseite legt
    // sie also unter "adresse:1" ab. Antwortete ein Zweitgeraet, vergiftete
    // sein Schluesselmaterial dort dauerhaft die Sitzung zu Geraet 1.
    if (nah == null || !_darfFunken) return;

    // MIT SITZUNG GIBT ES NICHTS ZU BEANTWORTEN.
    //
    // Ein Kontakt, mit dem schon eine Sitzung steht, braucht kein Buendel: er
    // schreibt einfach. Eine Anfrage ist dann ein Nachzuegler aus der Zeit vor
    // einem Neustart (die Nonce-Liste in nahbereich.dart lebt nur im Speicher)
    // und braucht keine Antwort.
    //
    // DER PREIS: wer seine Sitzung verloren hat (neu eingerichtet aus den
    // zwoelf Woertern), bekommt ueber Funk kein Buendel mehr von uns, solange
    // wir die alte noch haben. Er erreicht uns dann ueber den Relay, und
    // seine Erstnachricht ersetzt die alte Sitzung.
    if (await store.containsSession(ProtocolAddress(name: an, deviceId: 1))) {
      return;
    }

    final zuletzt = _buendelZuletzt[an];
    final jetzt = DateTime.now().toUtc();
    if (zuletzt != null && jetzt.difference(zuletzt) < buendelAbstand) {
      // STILL ABLEHNEN, nicht mit einer Fehlermeldung antworten: wer hier
      // fragt, ist ein erkannter Kontakt, und eine Antwort waere entweder
      // nutzlos oder eine Einladung, es weiter zu versuchen.
      return;
    }
    _buendelZuletzt[an] = jetzt;

    final spk = (await store.loadSignedPreKey(_aktuellerSpkId(store)!))!;
    final lastResort = (await store.loadKyberPreKey(store.letzteRettungId!))!;
    // KEINE EINMALSCHLUESSEL UEBER FUNK (seit 2.0.0, Audit PR-4).
    //
    // Bis 1.9.x ging hier ein EC-Einmalschluessel hinaus und wurde lokal
    // verbraucht — beim Relay lag er aber weiter und wurde dort noch einmal
    // ausgegeben. Die Erstnachricht des zweiten Empfaengers ging dann still
    // verloren. Jetzt gehen nur der signierte EC-Prekey und der
    // Last-Resort-Kyber-Prekey hinaus; beides darf mehrfach benutzt werden.
    // Gegen ein erneutes Einspielen einer Erstnachricht schuetzt die
    // Tripel-Liste des Kyber-Speichers (signal_store.dart).
    final b = PreKeyBundleBridge.toRelay(
      identity: store.identity,
      signedPreKey: spk,
      lastResortKyber: lastResort,
      oneTimePreKeys: const [],
    );
    // Die Form von RelayBundleResponse, nicht die von RelayPreKeyBundle: die
    // Gegenseite liest es mit `RelayBundleResponse.fromJson`.
    //
    // OHNE `user_id` UND OHNE `identity_key`. Beides weiss die Gegenseite
    // schon: sie hat uns als Kontakt, sonst haette sie uns gar nicht erkannt.
    // Der Rahmen ist versiegelt, aber was nicht noetig ist, reist nicht mit.
    final karte = <String, Object?>{
      'registration_id': b.registrationId,
      'signed_prekey_id': b.signedPreKeyId,
      'signed_prekey': b.signedPreKey,
      'signed_prekey_sig': b.signedPreKeySignature,
      'one_time_prekey': null,
      'kyber_prekey_id': b.kyberPreKeyId,
      'kyber_prekey': b.kyberPreKey,
      'kyber_prekey_sig': b.kyberPreKeySignature,
      // Der Nachweis wie bei der Anmeldung am Relay (§12.5 a).
      if (_geraeteStand == ListenStand.mitglied &&
          _eigenerSchluesselOderNull() != null)
        'spk_geraete_sig': base64.encode(_geraeteSchluessel!.sign(
            message: spkNachricht(
                myId, geraetId, b.signedPreKeyId, b.signedPreKey))),
    };
    await nah.schickeSonder(an, Nahtyp.buendelAntwort,
        Uint8List.fromList(utf8.encode(jsonEncode(karte))));
  }

  /// Baut aus einem ueber Funk gekommenen Buendel eine Sitzung.
  ///
  /// IMMER GERAET 1, und das bleibt so. Der Nahbereich schluesselt
  /// ausschliesslich ueber die Kontaktliste (siehe [_nahKontakte]); dort steht
  /// eine ADRESSE, kein Geraet, und das eigene Zweitgeraet ist dort gar kein
  /// Kontakt. Dazu kommt: in Reichweite liegen selten beide Geraete der
  /// Gegenstelle.
  /// ponytail: Nahbereich kennt nur Geraet 1. Ausbau erst, wenn jemand
  /// wirklich zwei Geraete nebeneinander betreibt.
  Future<void> _nimmBuendelUeberFunk(String von, Uint8List roh) async {
    final store = _store!;
    final ziel = ProtocolAddress(name: von, deviceId: 1);
    if (await store.containsSession(ziel)) return;

    final j = (jsonDecode(utf8.decode(roh)) as Map).cast<String, Object?>();
    // ADRESSE UND IDENTITAETSSCHLUESSEL KOMMEN AUS DER KONTAKTLISTE, nicht
    // aus dem Buendel. Der Rahmen beweist, WER geschickt hat (er liess sich
    // nur mit dem Schluessel dieses Kontakts oeffnen), und die Adresse IST
    // der Identitaetsschluessel. Ein Buendel mit fremden Schluesseln scheitert
    // danach an der Signaturpruefung in libsignal: der signierte Prekey muss
    // zu genau dieser Identitaet gehoeren.
    //
    // Stehen die Felder trotzdem im Buendel, werden sie ueberschrieben statt
    // geglaubt.
    final antwort = RelayBundleResponse.fromJson({
      ...j,
      'user_id': von,
      'identity_key': base64.encode(BitdmAddress.decode(von)),
    });
    // UND ZUM GERAET DER LISTE, wenn es einen Nachweis traegt (§12.5 a).
    if (!_funkBuendelPasst(von, antwort)) throw FremdesGeraet(von, 1);
    // EINE ALTE APP ANTWORTET OHNE KYBER — derselbe Vermerk wie beim Relay
    // ([_bauSitzungen]). Ohne ihn stuende die Nachricht im Modus "nur in der
    // Naehe" stumm auf "wird gesendet", obwohl die Gegenstelle daneben steht.
    final PreKeyBundle buendel;
    try {
      buendel = PreKeyBundleBridge.fromRelay(antwort);
    } on GegenstelleOhneKyberException {
      _merkeAppFassung(von, veraltet: true);
      rethrow;
    }
    await _signalExklusiv(() async {
      final vorher = store.schnappschuss();
      try {
        await _sitzungsBauer(store).processPreKeyBundle(ziel, buendel);
      } catch (_) {
        store.stelleWiederHer(vorher);
        rethrow;
      }
    });
    _merkeAppFassung(von, veraltet: false);
    // Und sofort nachholen, was darauf gewartet hat.
    _stosseNachversandAn();
  }

  /// Ueber die Naehe kommt immer Geraet 1 — siehe [_schickeBuendelUeberFunk]:
  /// der Funk schluesselt ueber die Kontaktliste, und dort steht eine Adresse,
  /// kein Geraet.
  Future<void> _verarbeiteNaheEingang(NahUmschlag u) => _nimmUmschlag(
    von: u.von,
    vonGeraet: 1,
    umschlag: u.umschlag,
    ueberNaehe: true,
    nachweisFuer: null,
  );

  /// Rueckgabe: ob die Gegenseite sagen darf "angekommen" — die Nachricht steht
  /// im Verlauf oder stand schon da. Der Relay braucht das nicht (er bekommt
  /// seinen Nachweis eigens), das Weiterreichen schon.
  Future<bool> _nimmUmschlag({
    required String von,
    required int vonGeraet,
    required Uint8List umschlag,
    required bool ueberNaehe,
    required int? nachweisFuer,
    DateTime? am,
  }) {
    final schluessel = '$von:$vonGeraet';
    final kette = _eingangsKetten[schluessel] ?? Future<void>.value();
    final davor = _letztesTor;
    final vorher = davor == null || davor.isCompleted
        ? kette
        : kette.then((_) => davor.future);
    final tor = _letztesTor = Completer<void>();
    if (_amNetz.contains(schluessel)) tor.complete();
    final tore = _tore[schluessel] ??= [];
    tore.add(tor);
    // Die Kette selbst kennt keine Fehler — sonst liefe nach einem einzigen
    // Wurf nichts mehr von dieser Gegenstelle. Der Aufrufer bekommt [lauf]
    // und damit den Fehler wie bisher. NICHT `lauf.catchError(...)` als
    // Kettenglied: das haengte einen Zuhoerer an [lauf], und ein Fehler der
    // Ablage galte als behandelt, statt wie bisher aufzufallen
    // (empfangsnachweis_test).
    final fertig = Completer<void>();
    final lauf = vorher
        .then((_) => _nimmUmschlagJetzt(
              von: von,
              vonGeraet: vonGeraet,
              umschlag: umschlag,
              ueberNaehe: ueberNaehe,
              nachweisFuer: nachweisFuer,
              am: am ?? DateTime.now().toUtc(),
            ))
        .whenComplete(() {
      fertig.complete();
      if (!tor.isCompleted) tor.complete();
      tore.remove(tor);
      if (identical(_letztesTor, tor)) _letztesTor = null;
      if (identical(_eingangsKetten[schluessel], fertig.future)) {
        _eingangsKetten.remove(schluessel);
        _tore.remove(schluessel);
      }
    });
    _eingangsKetten[schluessel] = fertig.future;
    return lauf;
  }

  /// Was nach dem Entschluesseln schiefgehen kann, ohne dass es an der
  /// Ablage liegt: ein Inhalt, der nicht so aussieht, wie er soll.
  static bool _istFormatfehler(Object e) =>
      e is PayloadFormatException ||
      e is RezeptFormatException ||
      e is FormatException ||
      e is TypeError ||
      e is ArgumentError ||
      e is StateError;

  Future<bool> _nimmUmschlagJetzt({
    required String von,
    required int vonGeraet,
    required Uint8List umschlag,
    required bool ueberNaehe,
    required int? nachweisFuer,
    required DateTime am,
  }) async {
    final store = _store;
    if (store == null) return false;
    try {
      return await _oeffneUmschlag(
          von: von,
          vonGeraet: vonGeraet,
          umschlag: umschlag,
          ueberNaehe: ueberNaehe,
          nachweisFuer: nachweisFuer,
          am: am);
    } catch (e) {
      // NICHT GESPEICHERT, also auch nicht entschluesselt: der Relay bringt
      // denselben Umschlag noch einmal, und dann muss er sich oeffnen lassen.
      if (e is SqliteException || e is StaleStateException) {
        await _vergissUngespeichertes(store);
      }
      rethrow;
    }
  }

  Future<bool> _oeffneUmschlag({
    required String von,
    required int vonGeraet,
    required Uint8List umschlag,
    required bool ueberNaehe,
    required int? nachweisFuer,
    required DateTime am,
    bool nachgesehen = false,
  }) async {
    final store = _store;
    final chats = _chats;
    // Ein Umschlag, der eintrifft, waehrend gerade gesperrt oder geloescht
    // wird. Ohne diese Zeile waere es ein Absturz aus einem `!` heraus, in
    // einem unawaited-Ablauf, den niemand faengt.
    if (store == null || chats == null) return false;
    _platzWohlFrei(von, vonGeraet);
    if (!ueberNaehe) _istDochHier(von);

    // BLOCKIERT (Paket "blockieren", Dezember 2026): STILL VERWERFEN, und zwar
    // VOR allem anderen — vor der Geraeteliste (die fragte sonst beim Relay
    // nach) und vor dem Entschluesseln. Nichts wird gespeichert, keine
    // Anfrage angelegt, nichts gemeldet, und es geht keine Quittung an den
    // Absender. Bestaetigt wird nur dem EIGENEN Relay, damit er die Zeile
    // loescht und sie nicht bei jedem Verbinden wiederkommt; der Absender
    // erfaehrt davon nichts (sein `ack` hatte er schon beim Absenden).
    //
    // AUSSER IN EINER GEMEINSAMEN GRUPPE: dann wird entschluesselt, und unten
    // bleibt nur, was die Gruppe zusammenhaelt ([_haeltGruppeZusammen]).
    final blockiert = von != myId && chats.istBlockiert(von);
    if (blockiert && !_teiltGruppeMit(von)) {
      _bestaetigeEmpfang(nachweisFuer);
      return false;
    }

    // STUFE 2: Post von einem Geraet, das nicht in der signierten Liste des
    // Absenders steht, wird nicht einmal entschluesselt — auch nicht, wenn
    // es die eigene Adresse ist (ein abgemeldetes Zweitgeraet, ein vom Relay
    // erfundenes). Quittiert, damit sie nicht bei jedem Verbinden wiederkommt.
    final darf = _darfEmpfangenSofort(von, vonGeraet) ??
        await _darfNachNachfrage(von, vonGeraet);
    if (!darf) {
      _bestaetigeEmpfang(nachweisFuer);
      return false;
    }
    if (_store == null) return false;

    final abdruck = GestoerteSitzung._abdruck(umschlag);
    final Payload payload;
    var neueSitzung = false;
    final neuesGeraet = !store.geraeteVon(von).contains(vonGeraet);
    try {
      final huelle = Envelope.fromBytes(umschlag);
      // Der Basisschluessel einer Erstnachricht — gegen ihn prueft
      // [_sitzungsNachweisGilt] den Nachweis des Absendergeraets.
      Uint8List? basis;
      // VOR LIBSIGNAL: passt der Schluessel einer Erstnachricht zum Absender?
      //
      // Die Anbindung prueft das nicht (signal_errors.dart `FremdeIdentitaet`).
      // Ohne diese Zeile ginge der Fall ueber unser `saveIdentity`, das wirft —
      // aus einem Rueckruf heraus, also als Panic im Rust-Faden. Auf dem
      // Telefon kommt die als Ausnahme zurueck; im Browser kehrt laut Paket
      // ein asynchroner Aufruf nach einer Panic NIE zurueck, und die
      // Eingangskette dieses Absenders stuende still. Ausserdem machte
      // libsignal aus einem gekippten Bit `untrustedIdentity`, und daraus
      // wuerde eine Kontaktanfrage — vom Relay erzeugt, fuer einen bekannten
      // Kontakt.
      if (huelle.startetSitzung) {
        final erst = PreKeySignalMessage.deserialize(data: huelle.ciphertext);
        final absender = SignalIdentityBridge.addressOf(
            PublicKey.deserialize(bytes: erst.identityKey()));
        if (absender != BitdmAddress.normalize(von)) {
          throw FremdeIdentitaet(von);
        }
        basis = erst.baseKey();
      }
      // DIE SITZUNG DES GERAETEPAARS, nicht "die Sitzung mit dieser Adresse".
      // Gegen die falsche zu probieren waere kein Fehlversuch, den man
      // wiederholen koennte: `_behandleEingangsfehler` schreibt den
      // Ratchet-Fortschritt auch beim Fehlschlag fest, und danach ist genau
      // diese Nachricht dauerhaft unentschluesselbar.
      final klar = await _signalExklusiv(() async {
        final wiederholungenVorher = store.kyberWiederholungen;
        final vorher = huelle.startetSitzung ? store.schnappschuss() : null;
        final klar = await huelle.decrypt(
          _chiffre(store),
          ProtocolAddress(name: von, deviceId: vonGeraet),
        );
        // ERNEUT EINGESPIELTE ERSTNACHRICHT gegen den Last-Resort-Kyber-Prekey
        // (signal_store.dart, Abschnitt KyberPreKeyStore). libsignal hat den
        // Klartext schon erzeugt, bevor der Speicher die Wiederholung bemerken
        // kann; deshalb hier verwerfen, wie ein Duplikat.
        if (store.kyberWiederholungen != wiederholungenVorher) {
          // Was libsignal dabei angelegt hat, darf nicht festgeschrieben werden
          // — siehe BitdmSignalStore.schnappschuss.
          if (vorher != null) store.stelleWiederHer(vorher);
          throw const ErneutEingespielt();
        }
        // DER SITZUNGSNACHWEIS (docs/GERAETEABMELDUNG.md §12.5 b). Die
        // Kennung des Absendergeraets setzt der Relay (`from_device`); eine
        // Erstnachricht des abgemeldeten Tablets unter der Kennung des
        // Laptops ersetzte sonst die echte Sitzung, und jede Antwort "an den
        // Laptop" laese das Tablet. IN DER SPERRE und vor jedem
        // Festschreiben: nur so laesst sich die neue Sitzung spurlos
        // zuruecknehmen.
        if (vorher != null && !_sitzungsNachweisGilt(von, vonGeraet, basis!, klar)) {
          store.stelleWiederHer(vorher);
          throw FremdesGeraet(von, vonGeraet);
        }
        return klar;
      });
      // GESPERRT, GELOESCHT ODER GESCHLOSSEN, WAEHREND LIBSIGNAL RECHNETE.
      // Dann gehoert dieser Ablauf zu einem Speicher, den es nicht mehr gibt:
      // nichts festschreiben, nichts bestaetigen. Der Relay behaelt die
      // Zeile und liefert sie beim naechsten Verbinden wieder, und weil der
      // Sitzungsfortschritt nie auf die Platte kam, entschluesselt sie dann
      // noch. Ohne diese Zeile las der Ablauf danach `myId` und warf
      // "call initialize() first" aus einem Stream-Listener (Gesamtlauf vom
      // 17.10.2026, test/net/schliessen_beim_empfang_test.dart).
      if (!identical(_store, store)) return false;
      store.merkeUmschlag(abdruck);
      payload = Payload.fromBytes(klar);
      neueSitzung = huelle.startetSitzung;
    } catch (fehler) {
      // Dasselbe fuer den Fehlerweg: `_behandleEingangsfehler` schreibt fest.
      if (!identical(_store, store)) return false;
      // VIELLEICHT KENNEN WIR NUR SEINE NEUE LISTE NICHT: einmal nachsehen und
      // noch einmal pruefen. Die Sitzung ist zurueckgenommen, der Umschlag
      // laesst sich also wieder oeffnen.
      if (fehler is FremdesGeraet &&
          !nachgesehen &&
          await _listeWurdeNeuer(von, vonGeraet)) {
        return _oeffneUmschlag(
            von: von,
            vonGeraet: vonGeraet,
            umschlag: umschlag,
            ueberNaehe: ueberNaehe,
            nachweisFuer: nachweisFuer,
            am: am,
            nachgesehen: true);
      }
      if (!identical(_store, store)) return false;
      final kamSchon = _signalRepo!.kenntUmschlag(abdruck) ||
          _signalRepo!.kenntUmschlag('!$abdruck');
      // Mit "!": er kam an, ging aber nicht auf.
      store.merkeUmschlag('!$abdruck');
      _behandleEingangsfehler(fehler, von);
      if (!kamSchon) _pruefeStoerung(fehler, von, am);
      // AUCH HIER bestaetigen. _behandleEingangsfehler schreibt den
      // Sitzungsfortschritt fest; ab da laesst sich dieser Umschlag nie
      // wieder entschluesseln, und ihn 14 Tage lang bei jedem Verbinden
      // erneut zu schicken hilft niemandem. Wirft das Schreiben selbst,
      // kommt diese Zeile nicht dran — dann bleibt die Zeile beim Relay
      // liegen, und das ist richtig so.
      _bestaetigeEmpfang(nachweisFuer);
      // Doppelt heisst: sie war schon da — aber nur, wenn DIESER Umschlag schon
      // einmal aufging. Verbrauchte Zaehler hat auch eine neue Nachricht von
      // einem Geraet auf altem Stand (sitzung_gestoert.dart), und die hat hier
      // niemand gelesen. Von vor dem Update gibt es keinen Abdruck.
      return classify(fehler) == SignalFailure.duplicate &&
          (_signalRepo!.kenntUmschlag(abdruck) || am.isBefore(_umschlaegeSeit));
    }

    // BLOCKIERT, ABER IN EINER GEMEINSAMEN GRUPPE (siehe oben): alles ausser
    // dem, was die Gruppe zusammenhaelt, still verwerfen. Den
    // Sitzungsfortschritt festschreiben wie bei jeder Steuernachricht — sonst
    // liesse sich die naechste Gruppennachricht dieses Mitglieds nicht mehr
    // entschluesseln. Dasselbe gilt fuer das, was jemand waehrend einer
    // inzwischen aufgehobenen Sperre schrieb und diesem Geraet nachreicht.
    if ((blockiert || (von != myId && _fielInSperre(von, payload))) &&
        !_haeltGruppeZusammen(payload)) {
      chats.speichereNurSitzung(store);
      _bestaetigeEmpfang(nachweisFuer);
      return false;
    }

    // ═══════════════════════════ DIE LISTENSTEMPEL (docs/GERAETEABMELDUNG.md §12.3)
    //
    // Kuendigt der Stempel eine neuere Fassung der Liste des Absenders an,
    // merkt der Kern sich das und laedt nach. Ist unsere Liste veraltet und
    // kennt dieses Geraet die angekuendigte Fassung nicht, wird die Nutzlast
    // verworfen: ein abgemeldetes Geraet, das der Relay weiter ausliefert,
    // spricht sonst weiter als Besitzer. Der Sitzungsfortschritt bleibt, der
    // Relay bekommt seinen Nachweis — derselbe Umschlag kaeme sonst wieder.
    if (!_nimmStempel(von, vonGeraet, payload, neueSitzung: neueSitzung)) {
      chats.speichereNurSitzung(store);
      _bestaetigeEmpfang(nachweisFuer);
      return false;
    }
    // Eine eigene Fassung, die DIESES Geraet abmeldet (Art 20). Erst ganz am
    // Ende ausgefuehrt: die Abmeldung schliesst die Datenbank.
    Geraeteliste? abgemeldetDurch;

    // ═══════════════════════════ VOM EIGENEN ZWEITGERAET ODER VON JEMANDEM?
    //
    // `von == myId` GENUEGT, UND ES IST GERECHNET STATT BEHAUPTET. Diese Bytes
    // sind nur entschluesselbar, wenn sie ueber eine Sitzung mit unserem
    // EIGENEN Identitaetsschluessel liefen. Eine Erstnachricht wird oben vor
    // libsignal gegen die Absenderadresse geprueft (`FremdeIdentitaet`), und
    // jedes Buendel in `PreKeyBundleBridge.fromRelay` — `isTrustedIdentity`
    // ruft die offizielle Anbindung nie auf.
    // Ein Fremder kann `from` beliebig behaupten — entschluesselbar macht er
    // es damit nicht. Die Behauptung IN der Nutzlast wird nie gefragt.
    //
    // ALLES ANDERE VON DER EIGENEN ADRESSE WIRD VERWORFEN, und das ist die
    // erste der drei Stolperfallen: eine Kontaktanfrage von einem selbst darf
    // niemals in der Anfragenliste auftauchen. Ohne diesen Zweig liefe sie
    // durch `_legeEingangAb` und legte einen Kontakt "ich" an.
    // GRUPPENPOST ZUERST, auch von der eigenen Adresse: das eigene Zweitgeraet
    // bekommt eigene Gruppennachrichten und Gruppenstaende auf demselben Weg
    // wie alle anderen Mitglieder. Wer schreiben darf, entscheidet die
    // Mitgliederliste in [_nimmGruppe], nicht diese Weiche.
    // JEDER FORMATFEHLER BEIM VERTEILEN ENDET HIER, nicht beim Aufrufer.
    //
    // Bis 25.09.2026 konnte eine innere Nutzlast (Gruppe, Spiegel, Anleitung)
    // mit einem TypeError aus diesem Block fliegen. Dann fehlten beide Zeilen
    // darunter: der Sitzungsfortschritt blieb ungespeichert und der Relay
    // bekam keinen Nachweis — derselbe Umschlag kam bei jedem Verbinden
    // wieder, und jedes Mal scheiterte er gleich. Ein Fehler der Ablage
    // (SQLite) faellt NICHT darunter und fliegt weiter; dann bleibt die Zeile
    // beim Relay, wie es sein soll.
    try {
      if (payload.kind == PayloadKind.gruppe) {
        _nimmGruppe(von, payload, ueberNaehe, store);
      } else if (payload.kind == PayloadKind.gruppenStand) {
        _nimmGruppenStand(von, payload, store);
      } else if (payload.kind == PayloadKind.gruppenAustritt) {
        _nimmAustritt(von, payload, store);
      } else if (payload.kind == PayloadKind.geraeteliste) {
        // Vor dem Zweig fuer die eigene Adresse: auch die eigenen Geraete
        // schicken sich ihre Liste (§12.3 Regel 1).
        abgemeldetDurch = _nimmListeEndeZuEnde(von, payload);
      } else if (payload.kind == PayloadKind.abgleich) {
        // NUR ZWISCHEN EIGENEN GERAETEN; von jeder anderen Adresse still
        // verworfen.
        if (von == myId) _nimmAbgleich(payload, vonGeraet, store);
      } else if (von == myId) {
        _nimmSpiegel(payload);
      } else if (_istSchonAbgelehnt(von, payload, store)) {
        // Auf einem anderen eigenen Geraet abgelehnt: hier entsteht die Karte
        // gar nicht erst.
      } else if (_warSchonDa(von, payload)) {
        // Die zweite Kopie einer Nachricht, die ueber fremde Handys kam oder
        // kommt. QUITTIERT WIRD TROTZDEM, wie bei jeder Wiederholung.
        if (_istFernCodewort(von, payload)) {
          unawaited(_sendeQuittung(von, payload.messageId,
              text: Payload.quittungTilgen));
        } else {
          _quittiereEingang(von, payload.messageId);
        }
      } else {
        switch (payload.kind) {
          case PayloadKind.text:
            // DAS FERNLOESCH-CODEWORT: von einem aktiven Vertrauten zaehlt es
            // wie eine Loeschanfrage und kommt NICHT in den Verlauf (siehe
            // [_istFernCodewort]). Von jedem anderen ist es eine Nachricht.
            if (_istFernCodewort(von, payload)) {
              _nimmLoeschanfrage(von, payload);
              // Quittiert wie jede Nachricht: der Absender sieht zwei Haken.
              // MIT DER BITTE UMS SCHWAERZEN: bis 23.11.2026 stand das
              // Codewort danach im Klartext im Verlauf des Vertrauten — wer
              // dessen Telefon in die Hand bekam, las es dort
              // (Sicherheitsbewertung vom 23.11.2026, SEC-M8).
              unawaited(_sendeQuittung(von, payload.messageId,
                  text: Payload.quittungTilgen));
            } else {
              _legeEingangAb(von, payload, ueberNaehe);
            }
          case PayloadKind.contactRequest:
            _nimmAnfrage(von, payload, ueberNaehe);
          case PayloadKind.anhang:
            _legeAnhangAb(von, payload, ueberNaehe);
          case PayloadKind.contactAccept:
            _bestaetigeKontakt(von);
            _schickeGruppenAn(von);
          case PayloadKind.contactDecline:
            _lehnteAb(von);
          case PayloadKind.deliveryReceipt:
            if (payload.gruppe != null) {
              _quittiereGruppe(von, payload.gruppe!, payload.refs);
            } else {
              _quittiere(von, payload.refs, MessageStatus.delivered,
                  tilgen: payload.text == Payload.quittungTilgen);
            }
          case PayloadKind.readReceipt:
            _quittiere(von, payload.refs, MessageStatus.read);
          // Der Chat IST der Absender, und der Autor auch: eine Gegenstelle
          // kann nur in der Unterhaltung mit sich selbst reagieren, und nur
          // ihre eigenen Saetze aendern oder zuruecknehmen.
          case PayloadKind.reaktion:
            _nimmReaktion(von, von, payload, store);
          case PayloadKind.bearbeitung:
            _nimmBearbeitung(von, von, payload, store);
          case PayloadKind.widerruf:
            _nimmWiderruf(von, von, payload, store);
          case PayloadKind.tippt:
            _nimmTippen(von, payload);
          case PayloadKind.anheften:
            _nimmAnheften(von, payload, store);
          case PayloadKind.umfrage:
            // Erst pruefen, dann ablegen: eine Umfrage, die keine ist, kaeme
            // sonst als Blase ohne Inhalt in den Verlauf.
            if (Umfrage.lies(payload.text) != null) {
              _legeEingangAb(von, payload, ueberNaehe, art: MessageKind.umfrage);
            }
          case PayloadKind.stimme:
            _nimmStimme(von, von, payload, store);
          case PayloadKind.gruppe:
          case PayloadKind.gruppenStand:
          case PayloadKind.gruppenAustritt:
            // Schon oben verteilt; hier nur, damit die Aufzaehlung vollstaendig
            // bleibt und eine kuenftige Art den Uebersetzer stolpern laesst.
            break;
          case PayloadKind.loeschanfrage:
            _nimmLoeschanfrage(von, payload);
          case PayloadKind.geraeteliste:
          case PayloadKind.abgleich:
            // Schon oben genommen.
            break;
          case PayloadKind.spiegel:
            // Ein Spiegel von einer FREMDEN Adresse ergibt keinen Sinn: er
            // gehoert in einen Chat, ueber den der Absender nichts zu sagen
            // hat. Still verwerfen, wie jede Art, mit der hier nichts anzufangen
            // ist.
            break;
        }
        // AUCH EIN WIDERRUF, dessen Nachricht noch unterwegs ist: kommt sie mit
        // einem Fremden nach, bleibt sie draussen.
        if (_kannReisen(payload.kind) && payload.text.isNotEmpty) {
          _holeRucksack()?.merkeGesehen(von, payload.messageId);
        } else if (payload.kind == PayloadKind.widerruf) {
          _holeRucksack()?.merkeGesehen(von, payload.refs.single);
        }
      }
    } catch (e) {
      if (!_istFormatfehler(e)) rethrow;
    }

    // Steuernachrichten legen nichts in den Verlauf, veraendern aber trotzdem
    // den Ratchet. Ohne diese Zeile bliebe der Fortschritt im Arbeitsspeicher.
    chats.speichereNurSitzung(store);

    // EINE ERSTNACHRICHT HAT GERADE EINE SITZUNG GEBAUT, und zwar mit Kyber:
    // ohne PQXDH haette libsignal sie nicht entschluesselt. Wer so schreibt,
    // hat aktualisiert. Der Vermerk [Contact.brauchtNeuereApp] faellt, und
    // was an ihn wartet, geht jetzt los statt erst beim naechsten Verbinden —
    // ueber die neue Sitzung, ohne neues Buendel ([_bekannteGeraete]).
    if (neueSitzung && _merkeAppFassung(von, veraltet: false)) {
      _stosseNachversandAn();
    }
    // EIN EIGENES GERAET HAT SICH GERADE GEMELDET: was fuer es aufgehoben
    // wurde ([_wartendeEigene]), geht jetzt los.
    if (neueSitzung && von == myId) {
      _planeNachfassen();
      _stosseNachversandAn();
    }
    if (neueSitzung && neuesGeraet) _reicheGeraetenNach(von, {vonGeraet});
    _oeffnetWieder(von, payload, neueSitzung: neueSitzung);

    // HIER KANN EIN KONTAKT ENTSTANDEN ODER VERSCHWUNDEN SEIN, und das geht
    // den Nahbereich an: die erste Nachricht von jemand Unbekanntem legt ihn
    // an, eine Absage nimmt ihn weg.
    //
    // Ohne diese Zeile kannte der Nahbereich ausgerechnet den zuletzt
    // hinzugekommenen Kontakt nicht — den, neben dem man am ehesten steht. Bob
    // fuegt Anna hinzu und findet sie; Annas App legt Bob auf dem Empfangsweg
    // an, sendet kein Leuchtfeuer fuer ihn und erkennt seines nicht. Weil das
    // Verfahren in beide Richtungen laeuft, findet dann auch Bob sie nicht
    // mehr. Die ganze Schicht tat fuer dieses Paar stillschweigend nichts.
    //
    // EINE STELLE UND NICHT VIER: jeder Zweig oben, der einen Kontakt
    // anfassen kann, kommt hier vorbei — auch ein kuenftiger. Dass daraus
    // nicht bei jeder eingehenden Nachricht ein Neuaufbau wird, entscheidet
    // _setzeNaheAuf: es vergleicht die Kontaktliste mit der, mit der der Funk
    // laeuft. Ein Neuaufbau je Nachricht hielte den Funk staendig an und
    // wieder an, und wer in Reichweite ist, waere nach jeder Nachricht wieder
    // unbekannt.
    unawaited(_richteNaheEin());

    _bestaetigeEmpfang(nachweisFuer);
    if (abgemeldetDurch != null) await _wirdAbgemeldet(abgemeldetDurch);
    return true;
  }

  /// Sagt dem Relay, dass dieser Umschlag dauerhaft liegt.
  ///
  /// ERST NACH DEM SCHREIBEN. Der Relay loescht daraufhin seine Zeile; ein
  /// Nachweis davor haette den Verlust nur von der Leitung in die App
  /// verschoben. Der dauerhafte Punkt ist chat_repository —
  /// speichereEmpfangen / speichereEmpfangenMitKontakt /
  /// speichereNurSitzung sind synchrones sqlite3 in einer Transaktion, nach
  /// deren Rueckkehr steht die Zeile auf der Platte.
  ///
  /// Ueber das AKTUELLE _relay und nicht ueber das, das die Nachricht
  /// gebracht hat: sollte inzwischen neu verbunden worden sein, gehoert die
  /// Verbindung derselben Adresse, und der Relay loescht ohnehin nur Zeilen
  /// mit passendem Empfaenger. Nach einem Identitaetswechsel verpufft der
  /// Nachweis wirkungslos.
  void _bestaetigeEmpfang(int? q) {
    // Ohne Kennung gibt es nichts zu bestaetigen: live zugestellt, ueber die
    // Naehe gekommen, oder ein Relay, der den Nachweis nicht kennt.
    if (q == null) return;
    _relay?.bestaetigeEmpfang(q);
  }

  void _behandleEingangsfehler(Object fehler, String von) {
    final art = classify(fehler);
    // Der Ratchet kann trotz Fehlschlag weitergerueckt sein — was da ist, wird
    // festgeschrieben.
    _chats!.speichereNurSitzung(_store!);

    // Von einer blockierten Adresse auch keine Rueckfrage an den Nutzer —
    // hier kommt sie nur noch an, wenn sie in einer gemeinsamen Gruppe ist.
    if (art.needsUserAttention && !_chats!.istBlockiert(von)) {
      _contacts.add(ContactEvent(
          type: ContactEventType.incomingRequest,
          contactId: von,
          at: DateTime.now().toUtc()));
    }
    // OHNE SITZUNG, ABER IN EINER GEMEINSAMEN GRUPPE: das war vielleicht eine
    // Gruppennachricht. Nicht still verlieren, sondern nachfordern.
    if (art == SignalFailure.noSession) {
      _fordereGruppenpostNach(von);
    } else if (art == SignalFailure.unreadable &&
        fehler is LibSignalException) {
      _fordereNachKreuzung(von);
    }
    // Alles Uebrige wird verworfen. Ob dahinter mehr steckt als eine
    // Wiederholung, sieht sich danach [_pruefeStoerung] an.
  }

  void _legeEingangAb(String von, Payload p, bool ueberNaehe,
      {MessageKind art = MessageKind.text}) {
    final chats = _chats!;
    final store = _store!;

    // Eine Nachricht von jemandem, den es lokal nicht gibt, macht daraus eine
    // eingehende Anfrage. Der Nutzer soll sehen koennen, WAS jemand geschrieben
    // hat, bevor er ueber den Kontakt entscheidet — eine Anfrage ohne jeden
    // Anhaltspunkt waere schlechter zu beurteilen.
    final bekannt = chats.kontakt(von);
    final neuerKontakt = bekannt == null
        ? Contact(
            id: von,
            addedAt: DateTime.now().toUtc(),
            state: ContactState.incomingPending)
        : null;

    // Eine reine Kontaktanfrage traegt keinen Text. Sie darf NICHTS in den
    // Verlauf legen — sonst begaenne jede Unterhaltung mit einer leeren Blase.
    if (p.text.isEmpty) {
      if (neuerKontakt != null) {
        chats.speichereKontaktUndSitzung(neuerKontakt, store);
        _meldeAnfrage(von);
      } else {
        chats.speichereNurSitzung(store);
      }
      return;
    }

    // EINE KENNUNG, DIE IN DIESEM CHAT SCHON EINEM ANDEREN GEHOERT (meist:
    // mir), wird nicht angenommen — siehe ChatRepository.kennungFremdBelegt.
    // Verworfen wie jede unbrauchbare Nachricht; der Nachweis an den Relay
    // geht trotzdem hinaus (_nimmUmschlag), sonst kaeme sie ewig wieder.
    if (chats.kennungFremdBelegt(von, p.messageId, von)) {
      chats.speichereNurSitzung(store);
      return;
    }

    // EINE ZAHLUNGSANFRAGE (oder ein Beleg) reist als Text mit `z`/`zb`
    // daneben. Hier wird sie zur Karte; Payload.fromBytes hat schon geprueft.
    final zahlung = _zahlungsInhalt(p);
    // Die Lebensdauer kommt vom ABSENDER: er hat entschieden, wie lange seine
    // Nachricht leben soll, und das gilt auf beiden Geraeten. Eine eigene
    // Einstellung hier draufzurechnen wuerde seine Entscheidung stillschweigend
    // uebergehen.
    final ttl = p.ttlSeconds == null ? null : Duration(seconds: p.ttlSeconds!);
    final nachricht = Message(
      id: p.messageId,
      chatId: von,
      senderId: von,
      text: zahlung?.$2 ?? p.text,
      kind: zahlung?.$1 ?? art,
      isMine: false,
      timestamp: p.sentAt,
      status: MessageStatus.delivered,
      ueberNaehe: ueberNaehe,
      antwortAuf: p.antwortAuf,
      weitergeleitet: p.weitergeleitet,
      verfaelltAm: _verfallAb(ttl),
    );

    final neu = neuerKontakt == null
        ? chats.speichereEmpfangen(nachricht, store, lebensdauer: ttl)
        : chats.speichereEmpfangenMitKontakt(nachricht, neuerKontakt, store,
            lebensdauer: ttl);

    if (neuerKontakt != null && neu) _meldeAnfrage(von);

    // Doppelt zugestellte Nachrichten nicht noch einmal melden.
    if (neu) _incoming.add(nachricht);
    // ABER NOCH EINMAL QUITTIEREN. Eine Wiederholung heisst: beim Absender
    // steht sie noch nicht auf "zugestellt" — die erste Quittung ist
    // verloren gegangen. Ohne das schickte er sie bei jedem Verbinden
    // erneut, und der Haken kaeme nie.
    _quittiereEingang(von, p.messageId);
  }

  /// Quittiert eine eben abgelegte Nachricht — AUSSER BEI EINER OFFENEN
  /// ANFRAGE.
  ///
  /// Wer einen Fremden noch nicht angenommen hat, gibt ihm damit auch kein
  /// Lebenszeichen (G2, Fund 11): die Quittung sagte bisher jedem, der die
  /// Adresse kennt, dass sie benutzt wird und wann das Geraet am Netz ist.
  /// Blockieren und Ablehnen versprechen genau das Gegenteil. Mit der Annahme
  /// holt [_nimmAn] sie nach; bis dahin steht beim Absender ein Haken, und
  /// das stimmt ja auch.
  void _quittiereEingang(String von, String messageId) {
    if (_chats?.kontakt(von)?.state == ContactState.incomingPending) return;
    unawaited(_sendeQuittung(von, messageId));
  }

  /// Die Quittungen, die [_quittiereEingang] bei einer offenen Anfrage
  /// zurueckgehalten hat.
  ///
  /// GEBUENDELT: eine Quittung darf mehrere Kennungen nennen, das lesen alle
  /// Fassungen. In Stuecken, weil ein Fremder beliebig viel geschrieben haben
  /// kann und die Nutzlast eine Grenze hat.
  Future<void> _holeQuittungenNach(String von) async {
    final alle = _chats?.fremdeKennungen(von) ?? const <String>[];
    if (alle.isEmpty) return;
    await Future<void>.delayed(quittungsVerzug());
    const jeStueck = 50;
    for (var i = 0; i < alle.length; i += jeStueck) {
      await _stelleQuittungZu(
          von,
          Payload.control(PayloadKind.deliveryReceipt, _neueId(),
              DateTime.now().toUtc(),
              refs: alle.sublist(i, min(i + jeStueck, alle.length))));
    }
  }

  /// Ein angekuendigter Anhang.
  ///
  /// GEHOLT WIRD HIER NICHTS. Die Datei kann drei Gigabyte gross sein; sie
  /// ungefragt zu holen, waere ein Griff in fremdes Datenvolumen — und bei
  /// jemandem, der noch gar kein Kontakt ist, waere es schlimmer als das. In
  /// den Verlauf kommt der Name, die Groesse und die Anleitung; das Holen
  /// stoesst die Oberflaeche an ([holeAnhang]).
  void _legeAnhangAb(String von, Payload p, bool ueberNaehe) {
    final chats = _chats!;
    final store = _store!;

    final Rezept rezept;
    try {
      rezept = Rezept.ausText(p.text);
    } on RezeptFormatException {
      // Eine unlesbare Anleitung ist kein Grund abzustuerzen und auch keiner,
      // dem Nutzer etwas anzuzeigen: er kann nichts damit anfangen. Der
      // Ratchet-Fortschritt muss trotzdem festgeschrieben werden.
      chats.speichereNurSitzung(store);
      return;
    }

    // Dieselbe Regel wie in [_legeEingangAb].
    if (chats.kennungFremdBelegt(von, p.messageId, von)) {
      chats.speichereNurSitzung(store);
      return;
    }

    final bekannt = chats.kontakt(von);
    final neuerKontakt = bekannt == null
        ? Contact(
            id: von,
            addedAt: DateTime.now().toUtc(),
            state: ContactState.incomingPending)
        : null;

    // DER NAME KOMMT VON DRAUSSEN und wird gesaeubert, BEVOR er gespeichert
    // wird — nicht erst beim Anlegen der Datei. Sonst stuende er ungeprueft in
    // der Datenbank und jede kuenftige Stelle, die ihn benutzt, muesste selbst
    // daran denken.
    final name = AnhangEmpfang.sichererName(rezept.name);

    final ttl = p.ttlSeconds == null ? null : Duration(seconds: p.ttlSeconds!);
    final nachricht = Message(
      id: p.messageId,
      chatId: von,
      senderId: von,
      text: name,
      kind: MessageKind.anhang,
      isMine: false,
      timestamp: p.sentAt,
      status: MessageStatus.delivered,
      // Die ANKUENDIGUNG kam ueber die Naehe; die Datei selbst kommt trotzdem
      // aus dem Zwischenlager. Das Zeichen sagt, wie die Nachricht gegangen
      // ist, und das ist hier die Ankuendigung.
      ueberNaehe: ueberNaehe,
      antwortAuf: p.antwortAuf,
      weitergeleitet: p.weitergeleitet,
      verfaelltAm: _verfallAb(ttl),
    );
    final eintrag = AnhangEintrag(
      messageId: p.messageId,
      chatId: von,
      senderId: von,
      name: name,
      groesse: rezept.gesamtGroesse,
      zustand: AnhangZustand.angekuendigt,
      einmal: rezept.einmal,
    );

    final neu = neuerKontakt == null
        ? chats.speichereEmpfangen(nachricht, store,
            lebensdauer: ttl, anhang: eintrag, rezept: p.text)
        : chats.speichereEmpfangenMitKontakt(nachricht, neuerKontakt, store,
            lebensdauer: ttl, anhang: eintrag, rezept: p.text);

    if (neuerKontakt != null && neu) _meldeAnfrage(von);
    if (neu) {
      _incoming.add(nachricht);
      _anhangWechsel.add(eintrag);
    }
    // Auch bei einer Wiederholung — siehe [_legeEingangAb].
    _quittiereEingang(von, p.messageId);
  }

  /// Was ein anderes Geraet DERSELBEN Identitaet gerade verschickt hat.
  ///
  /// ═══════════════════════════════════ WARUM DAS NICHT UEBER `_legeEingangAb`
  /// GEHT
  ///
  /// `_legeEingangAb` legt hart `chatId: von, senderId: von, isMine: false`
  /// fest. Fuer einen Spiegel ist jedes dieser drei Felder falsch: der Chat
  /// ist die Gegenstelle (`c`), der Absender bin ich, und die Nachricht ist
  /// meine. Sie dort einzuflechten hiesse, drei Sonderfaelle in eine Funktion
  /// zu legen, die den Normalfall traegt.
  ///
  /// KEINE QUITTUNG UND KEINE ANFRAGE. Das ist die zweite und dritte
  /// Stolperfalle: eine Empfangsbestaetigung an mich selbst waere eine
  /// Nachricht, die das andere Geraet nicht zuordnen kann, und ein Kontakt
  /// "ich" waere in der Liste nicht mehr loszuwerden. Deshalb wird hier
  /// nichts zurueckgeschickt.
  ///
  /// ENTDOPPELT WIRD NICHT HIER, sondern vom eindeutigen Index auf
  /// messages(chat_id, sender_id, id) zusammen mit `INSERT OR IGNORE`. Noetig
  /// ist das, weil der Nachversand dieselbe Nutzlast erneut schickt und damit
  /// erneut spiegelt.
  /// Was in den Notizen zwischen eigenen Geraeten reist: neue Notizen und
  /// alles, was auf eine vorhandene zeigt. Nichts, was einen Kontakt anlegt.
  static const _notizArten = {
    PayloadKind.text,
    PayloadKind.anhang,
    PayloadKind.bearbeitung,
    PayloadKind.widerruf,
    PayloadKind.reaktion,
    PayloadKind.anheften,
  };

  void _nimmSpiegel(Payload aussen) {
    if (aussen.kind != PayloadKind.spiegel) return;
    final chats = _chats!;
    final store = _store!;

    // Ein Spiegel, dessen Ziel-Chat die eigene Adresse ist, ergaebe eine
    // Unterhaltung mit sich selbst. `Payload.fromBytes` hat die Adresse schon
    // auf Form und Pruefsumme geprueft; das hier ist die inhaltliche Absage.
    final chat = aussen.chatId;
    if (chat == null) return;

    final Payload p;
    try {
      p = aussen.innere;
    } on PayloadFormatException {
      // Eine aeltere oder fehlerhafte Fassung derselben App. Verwerfen ist
      // richtig — der Ratchet-Fortschritt wird vom Aufrufer festgeschrieben.
      return;
    }

    // DIE UNTERHALTUNG MIT SICH SELBST GIBT ES NUR ALS NOTIZEN: Text und
    // Anhang, sonst nichts. Eine gespiegelte Kontaktanfrage "an mich" legte
    // sonst einen Kontakt "ich" im Wartezustand an, den niemand annehmen kann.
    if (chat == myId && !_notizArten.contains(p.kind)) {
      return;
    }

    // KEIN LOESCHEN AUS EINEM SPIEGEL. Gegenstueck zu [_spiegelfaehig]: wir
    // schicken diese Art nicht mehr, und wir handeln auch nicht mehr auf sie.
    // Beides gehoert zusammen — ein Spiegel, der VOR dieser Aenderung entstand,
    // liegt beim Relay und laesst sich jederzeit wieder einwerfen.
    if (p.kind == PayloadKind.contactDecline) return;

    // WAS AUF EINE NACHRICHT ZEIGT, LEGT KEINEN KONTAKT AN. Eine Reaktion,
    // eine Bearbeitung oder ein Widerruf ohne vorhandene Nachricht tut hier
    // nichts — genau wie beim fremden Absender. Der Autor ist ICH: so greift
    // die Regel "nur der Absender bearbeitet" auch zwischen eigenen Geraeten.
    switch (p.kind) {
      case PayloadKind.reaktion:
        _nimmReaktion(chat, myId, p, store);
        return;
      case PayloadKind.bearbeitung:
        _nimmBearbeitung(chat, myId, p, store);
        return;
      case PayloadKind.widerruf:
        _nimmWiderruf(chat, myId, p, store);
        return;
      case PayloadKind.anheften:
        _nimmAnheften(chat, p, store);
        return;
      case PayloadKind.stimme:
        _nimmStimme(chat, myId, p, store);
        return;
      default:
        break;
    }

    final bekannt = chats.kontakt(chat);
    final zustand = p.kind == PayloadKind.contactRequest
        ? ContactState.outgoingPending
        : ContactState.active;
    // ANZEIGENAME UND "VERIFIZIERT" REISEN NICHT MIT (Spezifikation §9). Ein
    // bestehender Kontakt behaelt beides; ein neu entstandener hat es nicht.
    final kontakt = bekannt == null
        ? Contact(id: chat, addedAt: DateTime.now().toUtc(), state: zustand)
        : (bekannt.state == ContactState.active
              ? null
              : bekannt.copyWith(state: zustand));

    // Steuernachrichten legen nichts in den Verlauf.
    if (p.kind != PayloadKind.text &&
        p.kind != PayloadKind.anhang &&
        p.kind != PayloadKind.umfrage) {
      if (kontakt != null) {
        chats.speichereKontaktUndSitzung(kontakt, store);
        // UND SAGEN, DASS SICH ETWAS GEAENDERT HAT. Bis 22.12.2026 stand die
        // Karte einer Anfrage, die auf dem anderen Geraet laengst angenommen
        // war, hier weiter offen — bis zum naechsten Start.
        _contacts.add(ContactEvent(
            type: ContactEventType.requestAccepted,
            contactId: chat,
            at: DateTime.now().toUtc()));
      }
      return;
    }
    if (p.kind == PayloadKind.umfrage && Umfrage.lies(p.text) == null) return;

    final anhang = p.kind == PayloadKind.anhang;
    final Rezept? rezept;
    if (anhang) {
      try {
        rezept = Rezept.ausText(p.text);
      } on RezeptFormatException {
        return;
      }
    } else {
      rezept = null;
    }
    final zahlung = _zahlungsInhalt(p);
    final name = anhang
        ? AnhangEmpfang.sichererName(rezept!.name)
        : (zahlung?.$2 ?? p.text);

    // Dieselbe Regel wie beim fremden Absender: eine Kennung, die in diesem
    // Chat schon der Gegenstelle gehoert, bekommt keine zweite Nachricht.
    if (chats.kennungFremdBelegt(chat, p.messageId, myId)) return;

    final ttl = p.ttlSeconds == null ? null : Duration(seconds: p.ttlSeconds!);
    final nachricht = Message(
      id: p.messageId,
      chatId: chat,
      senderId: myId,
      text: name,
      kind: anhang
          ? MessageKind.anhang
          : (p.kind == PayloadKind.umfrage
              ? MessageKind.umfrage
              : (zahlung?.$1 ?? MessageKind.text)),
      isMine: true,
      timestamp: p.sentAt,
      // SENT UND NICHT SENDING. `unversandt()` holt alles, was auf `sending`
      // steht, und schickte es erneut — dieses Geraet wuerde eine Nachricht
      // wiederholen, die es selbst nie verfasst hat. Weiter als "gesendet"
      // kommt der Spiegel nicht: Quittungen werden bewusst nicht gespiegelt,
      // die Haken bleiben deshalb je Geraet.
      status: MessageStatus.sent,
      antwortAuf: p.antwortAuf,
      weitergeleitet: p.weitergeleitet,
      verfaelltAm: _verfallAb(ttl),
    );
    // `zustand` und `pfad` sind ORTSGEBUNDEN: die Datei liegt auf dem anderen
    // Geraet. Hier entsteht nur der Eintrag, und der bleibt "angekuendigt".
    final eintrag = anhang
        ? AnhangEintrag(
            messageId: p.messageId,
            chatId: chat,
            senderId: myId,
            name: name,
            groesse: rezept!.gesamtGroesse,
            zustand: AnhangZustand.angekuendigt,
            // DAS KENNZEICHEN REIST MIT (seit 25.09.2026). Ohne es war die
            // eigene Einmal-Ansicht auf dem Zweitgeraet ein gewoehnlicher
            // Anhang — beliebig oft zu oeffnen und in jeder Sicherung.
            einmal: rezept.einmal,
          )
        : null;

    final neu = kontakt == null
        ? chats.speichereEmpfangen(
            nachricht,
            store,
            lebensdauer: ttl,
            anhang: eintrag,
            rezept: eintrag == null ? null : p.text,
          )
        : chats.speichereEmpfangenMitKontakt(
            nachricht,
            kontakt,
            store,
            lebensdauer: ttl,
            anhang: eintrag,
            rezept: eintrag == null ? null : p.text,
          );

    if (neu) {
      _incoming.add(nachricht);
      if (eintrag != null) _anhangWechsel.add(eintrag);
    }
  }

  /// Wie alt eine Tipp-Meldung hoechstens sein darf. Der Relay puffert sie
  /// nicht, aber ein alter Relay oder ein Weg ueber die Naehe koennte sie
  /// doch verspaetet abliefern — und dann waere sie falsch.
  static const Duration tippFrische = Duration(seconds: 30);

  void _nimmTippen(String von, Payload p) {
    if (!_prefs.tippAnzeige) return;
    if (_chats?.kontakt(von)?.state != ContactState.active) return;
    if (DateTime.now().toUtc().difference(p.sentAt) > tippFrische) return;
    _tippen.add(TippMeldung(von, p.text == '1'));
  }

  void _nimmStimme(
      String chat, String von, Payload p, BitdmSignalStore store) {
    final auswahl = p.auswahl;
    if (auswahl == null) return;
    final gezaehlt = _chats!.setzeStimme(
        chat, p.refs.single, von, auswahl, p.sentAt,
        store: store);
    final beendet = p.umfrageEnde &&
        _chats!.beendeUmfrage(chat, p.refs.single, von, p.sentAt);
    if (gezaehlt || beendet) _verlaufWechsel.add(chat);
  }

  void _nimmAnheften(String chat, Payload p, BitdmSignalStore store) {
    if (_chats!.hefteAn(chat, p.refs.single, p.text == '1', p.sentAt,
        store: store)) {
      _verlaufWechsel.add(chat);
    }
  }

  // ═══════════════════════════════════════════════════════ Gruppen: Eingang

  bool _istGruppe(String id) => Gruppe.istGruppenId(id);

  /// Eine Nachricht in einer Gruppe. Angenommen wird sie NUR von einem
  /// Mitglied laut der EIGENEN Liste — eine Behauptung des Absenders zaehlt
  /// nicht, und wer entfernt wurde, schreibt nicht mehr hinein.
  void _nimmGruppe(
      String von, Payload huelle, bool ueberNaehe, BitdmSignalStore store) {
    final gid = huelle.gruppe!;
    final g = _chats!.gruppe(gid);
    if (g == null) {
      // Hier geloescht: sie bleibt weg, bis mich jemand wirklich zurueckholt.
      if (_chats!.istGeloescht(gid)) return;
      // SIE UEBERHOLTE DEN STAND DES VERWALTERS (zwei Absender, beliebige
      // Reihenfolge). Merken, von wem: kommt die Gruppe, wird nachgefordert.
      // Ein Zweitgeraet, dessen Abgleich noch laeuft, hebt sie dazu auf —
      // doppelt kommt nichts an, die Kennung ist eindeutig.
      if (von != myId && !_chats!.istBlockiert(von)) {
        _chats!.merkeVerpasst(gid, von);
      }
      return _hebeGruppenpostAuf(von, huelle, ueberNaehe);
    }
    if (!g.aktiv || !g.mitglieder.contains(von)) return;
    _gruppeBestaetigt(gid, von);
    // EIN BLOCKIERTES MITGLIED SCHREIBT HIER NICHTS MEHR HINEIN: keine
    // Nachricht, keine Reaktion, keine Stimme, kein Anheften — und weil
    // [_legeGruppenNachrichtAb] gar nicht erst laeuft, auch keine Quittung an
    // ihn. Die anderen Mitglieder sehen seine Nachrichten weiter; das hier
    // gilt nur auf den eigenen Geraeten.
    if (_chats!.istBlockiert(von)) return;
    final Payload p;
    try {
      p = huelle.innere;
    } on PayloadFormatException {
      return;
    }
    switch (p.kind) {
      case PayloadKind.text:
      case PayloadKind.umfrage:
      case PayloadKind.anhang:
        _legeGruppenNachrichtAb(gid, von, p, ueberNaehe, store);
      // Dieselben Regeln wie im Einzelchat, mit der Gruppe als Chat und dem
      // Absender als Autor: niemand bearbeitet oder loescht fremde Saetze.
      case PayloadKind.reaktion:
        _nimmReaktion(gid, von, p, store);
      case PayloadKind.bearbeitung:
        _nimmBearbeitung(gid, von, p, store);
      case PayloadKind.widerruf:
        _nimmWiderruf(gid, von, p, store);
      case PayloadKind.stimme:
        _nimmStimme(gid, von, p, store);
      case PayloadKind.anheften:
        _nimmAnheften(gid, p, store);
      default:
        // Quittungen, Tippen, Kontaktanfragen und verschachtelte Huellen
        // haben in einer Gruppe nichts verloren.
        break;
    }
  }

  void _legeGruppenNachrichtAb(String gid, String von, Payload p,
      bool ueberNaehe, BitdmSignalStore store) {
    final chats = _chats!;
    var text = p.text;
    final MessageKind art;
    AnhangEintrag? eintrag;
    switch (p.kind) {
      case PayloadKind.text:
        if (text.isEmpty) return;
        final zahlung = _zahlungsInhalt(p);
        if (zahlung != null) text = zahlung.$2;
        art = zahlung?.$1 ?? MessageKind.text;
      case PayloadKind.umfrage:
        if (Umfrage.lies(text) == null) return;
        art = MessageKind.umfrage;
      case PayloadKind.anhang:
        final Rezept rezept;
        try {
          rezept = Rezept.ausText(text);
        } on RezeptFormatException {
          return;
        }
        art = MessageKind.anhang;
        text = AnhangEmpfang.sichererName(rezept.name);
        eintrag = AnhangEintrag(
          messageId: p.messageId,
          chatId: gid,
          senderId: von,
          name: text,
          groesse: rezept.gesamtGroesse,
          zustand: AnhangZustand.angekuendigt,
          einmal: rezept.einmal,
        );
      default:
        return;
    }
    final ttl = p.ttlSeconds == null ? null : Duration(seconds: p.ttlSeconds!);
    final nachricht = Message(
      id: p.messageId,
      chatId: gid,
      senderId: von,
      text: text,
      kind: art,
      isMine: von == myId,
      timestamp: p.sentAt,
      status: von == myId ? MessageStatus.sent : MessageStatus.delivered,
      ueberNaehe: ueberNaehe,
      antwortAuf: p.antwortAuf,
      weitergeleitet: p.weitergeleitet,
      verfaelltAm: _verfallAb(ttl),
    );
    // Dieselbe Regel wie im Einzelchat: eine Kennung, die in dieser Gruppe
    // schon ein ANDERES Mitglied benutzt, wird nicht angenommen.
    if (chats.kennungFremdBelegt(gid, p.messageId, von)) return;
    final neu = chats.speichereEmpfangen(nachricht, store,
        lebensdauer: ttl, anhang: eintrag, rezept: eintrag == null ? null : p.text);
    if (neu) {
      _incoming.add(nachricht);
      if (eintrag != null) _anhangWechsel.add(eintrag);
      // Von meinem anderen Geraet geschrieben: die Quittungen kommen auch
      // hierher, also gehoeren die Empfaenger auch hier dazu.
      if (von == myId) {
        chats.merkeEmpfaenger(gid, p.messageId,
            chats.gruppe(gid)?.mitglieder ?? const [], myId);
      }
    }
    // DER AUTOR ERFAEHRT, DASS SIE DA IST — direkt, nicht an die ganze
    // Gruppe. Vorher gab es in Gruppen gar keine Quittung, und jede
    // Nachricht stand fuer immer auf einem Haken. Auch bei einer
    // Wiederholung, siehe [_legeEingangAb].
    if (von != myId) unawaited(_sendeGruppenQuittung(von, gid, p.messageId));
  }

  /// Wie [_sendeQuittung], mit der Gruppe dabei.
  Future<void> _sendeGruppenQuittung(String an, String gid, String messageId) async {
    await Future<void>.delayed(quittungsVerzug());
    await _stelleQuittungZu(
        an,
        Payload(
            kind: PayloadKind.deliveryReceipt,
            messageId: _neueId(),
            sentAt: DateTime.now().toUtc(),
            refs: [messageId],
            gruppe: gid));
  }

  /// Eine Quittung, die ankommen SOLL: ueber den Ausgang.
  ///
  /// Bis 25.09.2026 ging sie "feuern und vergessen" hinaus — nach der
  /// zufaelligen Wartezeit einmal versucht, und war die Leitung gerade weg,
  /// war sie es auch. Der Absender sah nie zwei Haken und schickte die
  /// Nachricht bei jedem Verbinden erneut. Im Ausgang wartet sie jetzt wie
  /// eine Reaktion, bis ein Weg offen ist ([_sendeUnversandtes]).
  Future<void> _stelleQuittungZu(String an, Payload p) async {
    try {
      // Waehrend die Quittung ihre Zufallszeit abwartete, kann der Nutzer den
      // Absender blockiert haben. Dann geht sie nicht mehr hinaus.
      if (_chats?.istBlockiert(an) ?? false) return;
      await _sendeSteuerung(an, p);
    } catch (_) {
      // Gesperrt oder geloescht, waehrend die Quittung wartete.
    }
  }

  /// Eine Zustellquittung aus einer Gruppe: je Mitglied merken, und wenn alle
  /// da sind, zwei Haken — so wie bei Signal.
  ///
  /// OHNE KENNUNGEN IST ES EINE NACHFORDERUNG (gruppen_kern.dart).
  void _quittiereGruppe(String von, String gid, List<String> refs) {
    final chats = _chats!;
    final g = chats.gruppe(gid);
    if (g == null || !g.mitglieder.contains(von)) return;
    _gruppeBestaetigt(gid, von);
    if (refs.isEmpty) return _reicheNach(von, g);
    for (final ref in refs) {
      final haben = chats.merkeGruppenQuittung(gid, ref, von, myId);
      if (haben == null) continue;
      // ALLE, AN DIE SIE GING — nicht alle, die heute dabei sind. Wer
      // inzwischen draussen ist, haelt die zwei Haken nicht mehr auf.
      final gingAn = chats.empfaengerVon(gid, ref, myId);
      final alle = g.mitglieder
          .where((m) => m != myId && (gingAn?.contains(m) ?? true))
          .toSet();
      if (alle.difference(haben).isEmpty) {
        chats.setzeStatus(gid, myId, ref, MessageStatus.delivered);
        _meldeStatus(MessageStatusUpdate(
            messageId: ref, chatId: gid, status: MessageStatus.delivered, at: DateTime.now().toUtc()));
      }
    }
  }

  final _fernloeschung = StreamController<Fernloeschung>.broadcast();

  @override
  Stream<Fernloeschung> get fernloeschungAusgeloest => _fernloeschung.stream;

  @override
  Future<Fernloeschung> getFernloeschung() async {
    if (_chats == null) throw const NotInitializedException();
    return _chats!.fernloeschung();
  }

  @override
  Future<void> setzeFernloeschung(Fernloeschung f) async {
    if (_chats == null) throw const NotInitializedException();
    // Die Schwelle nie unter zwei — einer allein darf nie loeschen koennen.
    final k = f.schwelle < 2 ? 2 : f.schwelle;
    _chats!.speichereFernloeschung(f.copyWith(schwelle: k));
  }

  @override
  Future<bool> sendeLoeschanfrage(String contactId) async {
    _fordereChat(contactId);
    final seq = await _sendeSteuerung(
        contactId, Payload.control(PayloadKind.loeschanfrage, _neueId(), DateTime.now().toUtc()));
    // GERADE HIER MUSS DER SATZ STIMMEN. Bis 25.12.2026 hiess es auch ohne Netz
    // "Loeschanfrage gesendet", und die Bitte lag noch auf diesem Geraet.
    return seq == null ||
        (_ausgangDraussen[seq]?.isNotEmpty ?? false) ||
        !(_chats?.ausgang().any((a) => a.seq == seq) ?? false);
  }

  void _nimmLoeschanfrage(String von, Payload p) {
    final chats = _chats!;
    // NUR VON EINEM AKTIVEN KONTAKT. Die Liste der Vertrauten allein genuegt
    // nicht: ein Kontakt, der entfernt wurde oder gerade eine offene Anfrage
    // ist, darf nicht mitzaehlen — auch wenn er (aus einer Fassung vor dem
    // 25.09.2026) noch in der Liste stehen sollte.
    if (chats.kontakt(von)?.state != ContactState.active) return;
    final vorher = chats.fernloeschung();
    // DIE UHR DES ABSENDERS fuer das Fenster, nicht die Ankunft — siehe
    // Fernloeschung.nimmAnfrage.
    final nachher =
        vorher.nimmAnfrage(von, DateTime.now().toUtc(), gesendet: p.sentAt);
    if (identical(vorher, nachher)) return;
    chats.speichereFernloeschung(nachher);
    if (vorher.faellig == null && nachher.faellig != null) {
      _fernloeschung.add(nachher);
    }
  }

  @override
  Future<bool> hatFernCodewort() async {
    if (_chats == null) throw const NotInitializedException();
    return _chats!.fernCodewort() != null;
  }

  @override
  Future<void> setzeFernCodewort(String? wort) async {
    if (_chats == null) throw const NotInitializedException();
    // FernCodewort.aus wirft bei einem zu kurzen Wort — BEVOR etwas
    // geschrieben ist; das alte bleibt dann stehen.
    _chats!.speichereFernCodewort(wort == null ? null : FernCodewort.aus(wort));
  }

  /// Ob [p] das Fernloesch-Codewort ist, geschickt von einem, der loeschen
  /// lassen darf.
  ///
  /// DIESELBEN BEDINGUNGEN WIE FUER EINE LOESCHANFRAGE, plus dem Schutz, der
  /// eingeschaltet sein muss: ein aktiver Kontakt aus der Liste der
  /// Vertrauten. Ist der Schutz aus, gibt es nichts zu verbergen — dann ist
  /// es eine gewoehnliche Nachricht. Bei einem schon laufenden Countdown
  /// dagegen wird sie weiter verschluckt: wer das Telefon gerade hat, soll
  /// das Wort auch dann nicht zu sehen bekommen.
  ///
  /// Gerechnet wird nur fuer Vertraute — jede andere Nachricht kostet keinen
  /// Hash.
  bool _istFernCodewort(String von, Payload p) {
    final chats = _chats!;
    if (p.text.isEmpty || p.text.length > FernCodewort.maxLaenge * 4) {
      return false;
    }
    final f = chats.fernloeschung();
    if (!f.an || !f.vertraute.contains(von)) return false;
    if (chats.kontakt(von)?.state != ContactState.active) return false;
    return chats.fernCodewort()?.passt(p.text) ?? false;
  }

  @override
  Future<Set<String>> zugestelltAn(String gruppe, String messageId) async {
    if (_chats == null) throw const NotInitializedException();
    return _chats!.zugestelltAn(gruppe, messageId);
  }

  @override
  Future<Set<String>?> empfaengerVon(String gruppe, String messageId) async {
    if (_chats == null) throw const NotInitializedException();
    return _chats!.empfaengerVon(gruppe, messageId, myId);
  }

  @override
  Future<Map<String, Map<String, DateTime>>> getGruppenWartende() async {
    final chats = _chats;
    if (chats == null) throw const NotInitializedException();
    final alle = chats.wartende();
    if (alle.isEmpty) return const {};
    return {
      for (final g in chats.alleGruppen())
        if (g.aktiv && g.admin == myId && alle[g.id] != null)
          g.id: {
            for (final e in alle[g.id]!.entries)
              if (g.mitglieder.contains(e.key)) e.key: e.value.seit,
          },
    };
  }

  @override
  Future<Map<String, List<String>>> getAusgetretene() async {
    final chats = _chats;
    if (chats == null) throw const NotInitializedException();
    final gruppen = {for (final g in chats.alleGruppen()) g.id: g};
    final aus = <String, List<String>>{};
    for (final e in chats.ausgetretene().entries) {
      final g = gruppen[e.key];
      if (g == null) continue;
      // Wer wieder drin ist, gehoert nicht in die Liste — auch dann nicht,
      // wenn das Aufraeumen beim Wiederaufnehmen einmal ausblieb.
      final liste = [for (final a in e.value) if (!g.mitglieder.contains(a)) a];
      if (liste.isNotEmpty) aus[e.key] = liste;
    }
    return aus;
  }

  /// Fuehrt die oertliche Liste "Ausgetreten" einer Gruppe nach
  /// (ChatRepository.ausgetretene): [dazu] ist gerade selbst gegangen,
  /// [wiederDa] steht wieder unter den Mitgliedern und faellt heraus.
  ///
  /// NUR AUF DIESEM GERAET. Es geht nichts hinaus, und am Gruppenstand
  /// aendert sich nichts.
  ///
  /// WER ENTFERNT WURDE, KOMMT NICHT HINEIN. Die Liste heisst "Ausgetreten":
  /// wen der Admin selbst hinausgenommen hat, kennt er, und ein Knopf
  /// "Wieder aufnehmen" daneben waere eine Einladung zum Fehlgriff.
  void _fuehreAusgetreteneNach(String gid,
      {String? dazu, Iterable<String> wiederDa = const []}) {
    final chats = _chats;
    if (chats == null) return;
    final alle = chats.ausgetretene();
    final vorher = alle[gid] ?? const <String>[];
    if (dazu == null && !vorher.any(wiederDa.contains)) return;
    alle[gid] = [
      for (final a in vorher)
        if (a != dazu && !wiederDa.contains(a)) a,
      ?dazu,
    ];
    chats.speichereAusgetretene(alle);
  }

  /// Der Stand einer Gruppe, verkuendet vom Admin.
  ///
  /// EINE NEUE GRUPPE NUR VON EINEM KONTAKT. Sonst koennte jeder, der eine
  /// Adresse kennt, sie in beliebig viele Gruppen stecken — Werbung ohne
  /// Kontaktanfrage. Die eigene Adresse zaehlt als Kontakt: das Zweitgeraet
  /// uebernimmt Gruppen, die das erste angelegt hat.
  /// Wie weit eine Fassung auf einmal springen darf. Ein ehrlicher Admin
  /// zaehlt je Aenderung um eins; ein riesiger Sprung ist entweder ein Fehler
  /// oder der Versuch, die Zahl ans Ende zu treiben (Gruppe.maxVersion).
  static const int _groessterSprung = 1 << 16;

  void _nimmGruppenStand(String von, Payload p, BitdmSignalStore store) {
    final chats = _chats!;
    final stand =
        Gruppe.lies(p.gruppe!, p.text, adresseTaugt: BitdmAddress.isValid);
    if (stand == null || stand.admin != von) return;
    final alt = chats.gruppe(stand.id);
    if (alt == null) {
      if (!stand.mitglieder.contains(myId)) return;
      if (von != myId && chats.kontakt(von)?.state != ContactState.active) {
        return;
      }
      // Auch die Anfangsfassung hat eine Grenze, dieselbe wie jeder Sprung.
      if (stand.version > _groessterSprung) return;
      // Hier geloescht: nur ein Wiederaufnehmen bringt sie zurueck.
      if (!chats.holtZurueck(stand, myId)) return;
      chats.vergissGeloescht(stand.id);
      chats.speichereGruppe(stand, store: store);
      _merkeNeuBeiMir(stand);
      _bestaetigeStand(von, stand.id, p.messageId);
      // Wer schneller war als dieser Stand, schickt noch einmal.
      for (final wer in chats.nimmVerpasst(stand.id)) {
        if (stand.mitglieder.contains(wer)) _fordereNach(wer, stand.id);
      }
    } else {
      // WER SELBST GEGANGEN IST, BLEIBT DRAUSSEN (Gruppe.verlassen). Der
      // Admin kann den Austritt noch nicht verarbeitet haben; sein naechster
      // Stand fuehrt mich dann weiter als Mitglied und machte mich bis
      // 25.09.2026 wieder aktiv — mitsamt dem Zweitgeraet.
      //
      // ES SEI DENN, DER ADMIN HAT MICH DANACH WIEDER AUFGENOMMEN. Das sagt
      // die Aufnahmefassung (Gruppe.aufgenommen): ein veralteter Stand traegt
      // die von damals, und die ist nicht hoeher als die Fassung, bei der ich
      // ging — die steht hier in `alt.version`, denn solange ich draussen bin,
      // nimmt diese Stelle keinen Stand mehr an. Bis 22.11.2026 kam hier jeder
      // Stand zum Stehen: der Admin nahm mich wieder auf, sah keinen Fehler,
      // und alles an mich blieb fuer immer auf einem Haken (T1-GRP-003).
      final wiederAufgenommen = alt.verlassen &&
          stand.mitglieder.contains(myId) &&
          stand.aufgenommenIn(myId) > alt.version;
      if (alt.verlassen && !wiederAufgenommen) return;

      // NUR VOM ADMIN, DEN ICH KENNE. Austritt des alten Admins und erster
      // Stand seines Nachfolgers kommen aber von zwei Absendern und damit in
      // beliebiger Reihenfolge. Kommt der Stand zuerst, wartet er hier, bis
      // der Austritt vom Admin selbst da ist ([_nimmAustritt]) — ohne ihn
      // aendert er nichts.
      if (alt.admin != von) {
        if (von == Gruppe.nachfolger(alt.mitglieder, alt.admin) &&
            stand.version > alt.version &&
            stand.version - alt.version <= _groessterSprung) {
          chats.legeStandZurueck(stand, p);
        } else {
          _meldeZweitenVerwalter(alt, stand);
        }
        return;
      }
      // EINE WIEDERHOLUNG VOM VERWALTER: ihm fehlt meine Bestaetigung
      // ([_schickeGruppenAn], [_erinnereWartende]).
      if (alt.aktiv && stand.version == alt.version) {
        _bestaetigeStand(von, stand.id, p.messageId);
      }
      if (stand.version <= alt.version) return;
      if (stand.version - alt.version > _groessterSprung) return;
      final neu = alt.copyWith(
        name: stand.name,
        admin: stand.admin,
        mitglieder: stand.mitglieder,
        version: stand.version,
        aktiv: stand.mitglieder.contains(myId),
        verlassen: wiederAufgenommen ? false : null,
        aufgenommen: stand.aufgenommen,
      );
      chats.speichereGruppe(neu, store: store);
      if (neu.aktiv && !alt.aktiv) _bestaetigeStand(von, neu.id, p.messageId);
      // WER FEHLT, IST ENTFERNT WORDEN — mit einer Ausnahme: nach einem
      // Wiederaufnehmen ist offen, was waehrend meiner Abwesenheit geschah —
      // dort stuende "entfernt" geraten. Einen Austritt, der hinterher
      // eintrifft, stellt [_nimmAustritt] richtig.
      _merkeAenderung(alt, neu,
          fehlt: wiederAufgenommen
              ? GruppenHinweisArt.nichtMehrDabei
              : GruppenHinweisArt.entfernt);
    }
    // Wen der Admin wieder aufgenommen hat, der ist nicht mehr "ausgetreten"
    // — wichtig fuer den Fall, dass dieses Geraet spaeter selbst Admin wird.
    _fuehreAusgetreteneNach(stand.id, wiederDa: stand.mitglieder);
    _gruppenWechsel.add(stand.id);
    if (alt == null) _spieleGruppenpostNach(stand.id, store);
  }

  /// Jemand tritt aus. Das darf jeder nur fuer sich selbst — [von] ist
  /// gerechnet, nicht behauptet.
  void _nimmAustritt(String von, Payload p, BitdmSignalStore store) {
    final chats = _chats!;
    final g = chats.gruppe(p.gruppe!);
    if (g == null) return;
    if (!g.mitglieder.contains(von)) {
      // SCHON DRAUSSEN: der Stand des Admins kam vor dem Austritt und sah
      // aus wie ein Entfernen. Die Zeile wird richtiggestellt — er ist
      // selbst gegangen (GruppenHinweis.alsVerlassen).
      _stelleRichtigVerlassen(g.id, von, p.sentAt);
      return;
    }
    final rest = [...g.mitglieder]..remove(von);
    final neu = g.copyWith(
      mitglieder: rest,
      aufgenommen: Gruppe.nurFuer(g.aufgenommen, rest),
      // Ging der Admin, rueckt der Naechste nach — auf allen Geraeten
      // derselbe, siehe Gruppe.nachfolger.
      admin: von == g.admin ? Gruppe.nachfolger(g.mitglieder, von) : null,
      // Das eigene Zweitgeraet ist ausgetreten: dann dieses auch — und
      // dauerhaft (siehe Gruppe.verlassen).
      aktiv: von == myId ? false : g.aktiv,
      verlassen: von == myId ? true : null,
    );
    chats.speichereGruppe(neu, store: store);
    chats.vergissWartende(g.id, von);
    _merkeAenderung(g, neu, fehlt: GruppenHinweisArt.verlassen);
    // FUER DIE LISTE "AUSGETRETEN" im Gruppenblatt. Das eigene Zweitgeraet
    // gehoert nicht hinein: sich selbst nimmt man nicht wieder auf.
    if (von != myId) _fuehreAusgetreteneNach(g.id, dazu: von);

    // BIN ICH JETZT ADMIN, VERKUENDE ICH DEN NEUEN STAND — als Admin, bei dem
    // jemand gegangen ist, ebenso wie als Nachfolger. Sonst haengt jedes
    // Mitglied, das den Austritt (noch) nicht bekommen hat, an einer Liste,
    // die es nicht mehr gibt; und der erste eigene Stand des Nachfolgers
    // wuerde bei denen warten, die ihn noch nicht als Admin kennen (siehe
    // _nimmGruppenStand). Eine Fassung hoeher, damit er ueberall greift.
    if (von != myId && neu.aktiv && neu.admin == myId) {
      final verkuendet = neu.copyWith(version: neu.version + 1);
      chats.speichereGruppe(verkuendet);
      _verkuendeStand(verkuendet);
    }
    _gruppenWechsel.add(g.id);

    // DER STAND DES NACHFOLGERS WAR SCHNELLER: jetzt ist er Admin, und sein
    // Stand geht den gewoehnlichen Weg.
    if (von == g.admin) {
      final wartend = chats.nimmZurueckgelegten(g.id);
      if (wartend != null && wartend.von == neu.admin) {
        _nimmGruppenStand(wartend.von, wartend.stand, store);
      }
    }
  }

  /// Eine Reaktion von [von] in der Unterhaltung [chat].
  void _nimmReaktion(
      String chat, String von, Payload p, BitdmSignalStore store) {
    if (_chats!.setzeReaktion(chat, p.refs.single, von, p.text, p.sentAt,
        store: store)) {
      _verlaufWechsel.add(chat);
    }
  }

  /// Neuer Text von [autor] fuer seine eigene Nachricht in [chat]. Die Regeln
  /// (nur eigene, Frist, Anzahl, Reihenfolge) stehen in
  /// ChatRepository.bearbeite — in der Abfrage, nicht davor.
  void _nimmBearbeitung(
      String chat, String autor, Payload p, BitdmSignalStore store) {
    // Dieselbe Grenze wie beim Absenden. Eine laengere Bearbeitung koennte
    // nur ein veraenderter Client schicken; sie haette nie eine Nachricht
    // werden duerfen und wird auch keine.
    if (utf8.encode(p.text).length > kMaxTextBytes) return;
    if (_chats!.bearbeite(chat, autor, p.refs.single, p.text, p.sentAt,
        hoechstens: kMaxBearbeitungen,
        frist: kBearbeitungsFrist,
        store: store)) {
      _verlaufWechsel.add(chat);
    }
  }

  /// "Fuer alle loeschen" von [autor] fuer seine eigene Nachricht in [chat].
  void _nimmWiderruf(
      String chat, String autor, Payload p, BitdmSignalStore store) {
    final weg = _chats!.widerrufe(chat, autor, p.refs.single, p.sentAt,
        frist: kWiderrufsFrist, store: store);
    if (weg == null) return;
    // Die Datei muss mit weg — eine "geloeschte" Nachricht, deren Anhang
    // weiter im Speicher liegt, waere dieselbe gebrochene Zusage wie bei der
    // Verfallsfrist.
    unawaited(_loescheDateien(weg.dateien));
    _verlaufWechsel.add(chat);
  }

  void _meldeAnfrage(String von) => _contacts.add(
    ContactEvent(
      type: ContactEventType.incomingRequest,
      contactId: von,
      at: DateTime.now().toUtc()));

  Future<void> _sendeQuittung(String an, String messageId,
      {String text = ''}) async {
    await Future<void>.delayed(quittungsVerzug());
    // KEINE PRUEFUNG MEHR, ob gerade ein Weg offen ist: die Quittung wartet im
    // Ausgang, bis einer aufgeht — Relay ODER Naehe (dann auch fuer eine
    // Nachricht, die ueber Bluetooth hereinkam, derselbe Rueckweg).
    await _stelleQuittungZu(
        an,
        Payload.control(PayloadKind.deliveryReceipt, _neueId(),
            DateTime.now().toUtc(),
            refs: [messageId], text: text));
  }

  /// Eine Kontaktanfrage. Was sie heisst, haengt davon ab, wo der Absender
  /// bei uns steht.
  ///
  /// UNBEKANNT ODER SCHON MIT KARTE: der Nutzer entscheidet
  /// ([_legeEingangAb]); eine Wiederholung legt keine zweite Karte an.
  ///
  /// SELBST ANGEFRAGT: beide wollen dasselbe. Das ist der Normalfall beim
  /// Treffen — beide scannen den Code des anderen. Bis 15.10.2026 fiel die
  /// Anfrage hier als "bekannter Absender" durch: nur die Sitzung gespeichert,
  /// kein Zustandswechsel, keine Karte. Beide standen fuer immer auf
  /// "Anfrage gesendet", mit Internet genauso wie ohne. Jetzt gilt sie als
  /// Zusage, und wir sagen zurueck zu — die eigene Anfrage kann bei der
  /// Gegenseite ja verloren gegangen sein.
  ///
  /// SCHON AKTIV: die Gegenseite fragt nur, solange sie wartet (bei jedem
  /// Verbinden, [_wiederholeKontaktanfragen]). Kommt ihre Anfrage bei einem
  /// aktiven Kontakt an, fehlt ihr also unsere Zusage — wir schicken sie noch
  /// einmal. Das heilt auch jede Zusage, die vor dem Ausgang verloren ging.
  /// Der Nutzer hat hier nichts mehr zu entscheiden: er hat den Kontakt
  /// angenommen und nie entfernt.
  void _nimmAnfrage(String von, Payload p, bool ueberNaehe) {
    switch (_chats!.kontakt(von)?.state) {
      case null:
      case ContactState.incomingPending:
        _legeEingangAb(von, p, ueberNaehe);
      case ContactState.outgoingPending:
        _bestaetigeKontakt(von);
        unawaited(_antworte(von, PayloadKind.contactAccept)
            .whenComplete(() => _schickeGruppenAn(von)));
      case ContactState.active:
        // Er hat mich verloren und fragt neu an. Erst die Zusage, dann die
        // Gruppen: vorher bin ich fuer ihn noch kein Kontakt, und er
        // verwuerfe sie.
        unawaited(_antworte(von, PayloadKind.contactAccept)
            .whenComplete(() => _schickeGruppenAn(von)));
    }
  }

  /// Die Gegenstelle sagt zu: aus UNSERER Anfrage wird ein aktiver Kontakt.
  ///
  /// NUR AUS `outgoingPending`. Vorher stand hier „alles ausser active“, und
  /// damit war auch `incomingPending` dabei — der Zustand eines FREMDEN,
  /// dessen Anfrage noch auf dem Tisch liegt. Ein Fremder musste also nur
  /// erst eine Anfrage und gleich danach eine Zusage schicken, um sich selbst
  /// zum Kontakt zu machen: die Annehmen-/Ablehnen-Karte verschwand, er
  /// erschien als gewoehnlicher Chat, bekam Lesebestaetigungen und konnte das
  /// Opfer in beliebige Gruppen stecken (neue Gruppen nimmt der Kern von
  /// jedem aktiven Kontakt an).
  ///
  /// Der Uebergang `incomingPending → active` gehoert allein dem Nutzer und
  /// passiert ausschliesslich in [acceptRequest].
  ///
  /// Dass eine Zusage bei einem schon aktiven Kontakt nichts tut, macht sie
  /// wiederholbar — Voraussetzung dafuer, dass sie im Ausgang warten darf.
  void _bestaetigeKontakt(String von) {
    final chats = _chats!;
    final k = chats.kontakt(von);
    if (k == null || k.state != ContactState.outgoingPending) return;
    chats.speichereKontakt(k.copyWith(state: ContactState.active));
    _contacts.add(ContactEvent(
        type: ContactEventType.requestAccepted,
        contactId: von,
        at: DateTime.now().toUtc()));
  }

  /// Die Gegenstelle sagt ab: UNSERE Anfrage wird nicht mehr wiederholt.
  ///
  /// UND SONST PASSIERT NICHTS SICHTBARES (seit 22.12.2026). Bis dahin
  /// verschwand der Eintrag beim Anfragenden ohne ein Wort (T07) — man suchte
  /// ihn, hielt es fuer einen Fehler und fragte noch einmal an. Ein Satz
  /// "wurde abgelehnt" waere das andere Extrem: er stellt den bloss, der
  /// abgelehnt hat, und das Annehmen soll freiwillig bleiben. Signal und
  /// Threema sagen es deshalb auch nicht. Der Eintrag bleibt also stehen, mit
  /// dem Datum, seit dem er wartet, und laesst sich zurueckziehen
  /// (home/kontaktweg.dart) — fuer den Anfragenden sieht eine Absage aus wie
  /// eine Anfrage, die niemand beantwortet.
  ///
  /// WOZU DIE ABSAGE DANN NOCH REIST: ohne sie fragte die App bei jedem
  /// Verbinden wieder an, und drueben laege jedes Mal eine neue Karte. Apps
  /// bis 2.2.0 entfernen den Eintrag darauf weiter ganz.
  ///
  /// NUR AUS `outgoingPending`, und das bleibt so. Bis 2.2.0 raeumte die
  /// Absage mit [entferneKontakt] auf, und das loescht in einer Transaktion
  /// Nachrichten BEIDER Seiten, Anhaenge, Reaktionen, Stimmen, den Ausgang,
  /// den Kontakt samt lokalem Namen und
  /// „verifiziert“ — und seine Stimme bei der Fernloeschung. Ohne
  /// Zustandspruefung konnte das JEDER Kontakt jederzeit ausloesen, auch ein
  /// langst angenommener: eine einzige Steuernachricht, und der gesamte
  /// Verlauf auf dem Geraet des Gegenuebers war weg, ausdruecklich auch
  /// dessen eigene Nachrichten. Das umgeht die Regel „nur eigene
  /// Nachrichten, nur binnen 24 Stunden“ des Widerrufs und ist genau die
  /// Beweisvernichtung, die Betroffene am haertesten trifft.
  ///
  /// In jedem anderen Zustand wird die Absage still verworfen. Wer eine
  /// Unterhaltung beenden will, tut das bei sich; er kann es nicht beim
  /// anderen tun.
  void _lehnteAb(String von) {
    final chats = _chats!;
    final k = chats.kontakt(von);
    if (k == null || k.state != ContactState.outgoingPending) return;
    chats.lasseAnfrageRuhen(von);
    // FUER DEN KERN UND SEINE TESTS, nicht fuer den Bildschirm: die
    // Oberflaeche laedt darauf nur die Kontakte neu, und an denen hat sich
    // nichts geaendert.
    _contacts.add(ContactEvent(
        type: ContactEventType.requestDeclined,
        contactId: von,
        at: DateTime.now().toUtc()));
  }

  /// Zu- oder Absage auf eine Anfrage — UEBER DEN AUSGANG.
  ///
  /// Bis 15.10.2026 ging sie einmal hinaus oder nie: gescheitert (kein Netz,
  /// "nur in der Naehe" ohne Gegenseite in Reichweite), war sie weg. Die
  /// Gegenseite stand fuer immer auf "ausstehend", und ihre wiederholte
  /// Anfrage fiel bei uns als Wiederholung durch. Im Ausgang wartet sie jetzt
  /// wie eine Quittung, bis ein Weg offen ist — beim Verbinden ODER wenn die
  /// Gegenseite in Reichweite kommt ([_sendeUnversandtes]).
  ///
  /// NUR DIE LETZTE ANTWORT ZAEHLT. Wartet noch eine Absage und der Nutzer
  /// nimmt eine neue Anfrage derselben Adresse an, ginge sonst erst die
  /// Absage hinaus — die Gegenseite entfernte den Kontakt, und die Zusage
  /// danach traefe auf nichts mehr. Hoechstens eine Antwort je Adresse haelt
  /// den Ausgang ausserdem klein, egal wie oft jemand fragt.
  Future<void> _antworte(String an, PayloadKind art) async {
    final chats = _chats;
    if (chats == null) return;
    for (final a in chats.ausgang()) {
      if (a.chatId != an) continue;
      final PayloadKind alt;
      try {
        alt = Payload.fromBytes(a.nutzlast).kind;
      } on PayloadFormatException {
        continue;
      }
      if (alt == PayloadKind.contactAccept ||
          alt == PayloadKind.contactDecline) {
        chats.trageAusDemAusgang(a.seq);
      }
    }
    await _sendeSteuerung(
        an, Payload.control(art, _neueId(), DateTime.now().toUtc()));
  }

  /// Bis wohin (seq) eine Gegenstelle zuletzt gelesen hat, und wann das hier
  /// ankam — fuer [_quittiere]. Nur im Speicher: es zaehlen Sekunden.
  final _ebenGelesen = <String, ({int bis, DateTime am})>{};

  /// Wann eine eigene Nachricht hier zum ersten Mal als zugestellt galt,
  /// solange das juenger ist als [_tilgenNach] — fuer [_darfTilgen]. Nur im
  /// Speicher: nach einem Neustart gilt sie als laengst zugestellt.
  final _ebenZugestellt = <(String, String), DateTime>{};

  /// So lange nach der ersten Zustellung darf eine Quittung noch ums Schwaerzen
  /// bitten. Hat der Vertraute die Nachricht auf zwei Geraeten, kennt vielleicht
  /// nur das zweite das Codewort, und seine Quittung kommt etwas spaeter.
  static const Duration _tilgenNach = Duration(minutes: 10);

  /// Darf diese Quittung [alt] im eigenen Verlauf schwaerzen? Nur einen
  /// einzelnen Text, und nur bei der Zustellung: das Codewort wird quittiert,
  /// sobald es ankommt. KEINE FRIST AB DEM ABSENDEN — das Telefon, fuer das
  /// es gedacht ist, kann tagelang aus sein.
  bool _darfTilgen(String von, List<String> refs, Message? alt, DateTime jetzt) {
    if (refs.length != 1 || alt == null || alt.kind != MessageKind.text) {
      return false;
    }
    if (alt.status != MessageStatus.delivered &&
        alt.status != MessageStatus.read) {
      return true;
    }
    final seit = _ebenZugestellt[(von, alt.id)];
    return seit != null && jetzt.difference(seit) <= _tilgenNach;
  }

  /// [tilgen]: die Gegenstelle bittet, die quittierte Nachricht im eigenen
  /// Verlauf zu schwaerzen — sie war ihr Fernloesch-Codewort
  /// ([Payload.quittungTilgen]). Nur eigene Nachrichten an genau diese
  /// Gegenstelle, und nur in den Grenzen von [_darfTilgen].
  void _quittiere(String von, List<String> refs, MessageStatus status,
      {bool tilgen = false}) {
    final chats = _chats!;
    final jetzt = DateTime.now();
    _ebenZugestellt
        .removeWhere((_, seit) => jetzt.difference(seit) > _tilgenNach);
    for (final ref in refs) {
      final seq = chats.seqVon(von, ref, myId);
      if (seq == null) continue;
      // DER STAND VON VORHER, bevor die Quittung ihn hebt.
      final alt = chats.nachricht(von, myId, ref);
      final schwaerzen = tilgen && _darfTilgen(von, refs, alt, jetzt);
      if (alt?.status != MessageStatus.delivered &&
          alt?.status != MessageStatus.read) {
        _ebenZugestellt[(von, ref)] = jetzt;
      }
      // DIE GENANNTE IMMER, DIE FRUEHEREN NUR, WENN SIE ANKAMEN. Eine
      // Lesebestaetigung bis 2.2.0 nennt allein die neueste und meint "alles
      // bis hierher"; was davon hier noch auf einem Haken steht, hat drueben
      // niemand gelesen ([ChatRepository.markiereGelesenBis]).
      //
      // AUSSER, IHRE ZUSTELLQUITTUNG IST NUR UEBERHOLT WORDEN: beide warten
      // ihre eigene Zufallszeit ab ([quittungsVerzug], hoechstens 2,5 s). Kommt
      // sie gleich nach dem "gelesen bis hierher", lag die Nachricht drueben
      // schon da. Sonst bliebe sie bei einer Gegenstelle mit 2.2.0 auf
      // "zugestellt" stehen, waehrend die spaetere daneben gelesen ist.
      final gelesen = status == MessageStatus.read;
      final eben = _ebenGelesen[von];
      final ueberholt = eben != null &&
          seq < eben.bis &&
          jetzt.difference(eben.am) < const Duration(seconds: 10);
      if (gelesen && !ueberholt) _ebenGelesen[von] = (bis: seq, am: jetzt);
      chats.setzeStatus(
          von, myId, ref, ueberholt ? MessageStatus.read : status);
      final mit = gelesen
          ? chats.markiereGelesenBis(von, myId, seq)
          : const <String>[];
      // ZUGESTELLT: eine geheime Nachricht wird jetzt aus dem eigenen Verlauf
      // geschwaerzt. Vorher nicht — bis zur Quittung braucht der Nachversand
      // den Text (auch der Relay-Nachschub nach einer Funkzustellung).
      if (schwaerzen || chats.geheimeNachrichten().contains(ref)) {
        chats.schwaerze(von, myId, ref, _geschwaerzt);
        chats.setzeGeheim(ref, false);
        _verlaufWechsel.add(von);
      }
      for (final id in [...mit, ref]) {
        _meldeStatus(MessageStatusUpdate(
            messageId: id,
            chatId: von,
            // Den Stand aus der Ablage: er geht nur vorwaerts, und eine
            // Zustellquittung kann nach der Lesebestaetigung eintreffen.
            status: chats.nachricht(von, myId, id)?.status ?? status,
            at: DateTime.now().toUtc()));
      }
    }
  }

  /// Was nach dem Schwaerzen einer geheimen Nachricht im Verlauf steht.
  static const String _geschwaerzt = '••••••';

  // ════════════════════════════════════════════════════════════════ Kontakte

  @override
  Future<List<Contact>> getContacts() async {
    if (_chats == null) throw const NotInitializedException();
    return _chats!.alleKontakte();
  }

  /// Schickt Kontaktanfragen nach, die beim ersten Mal nicht rausgingen.
  ///
  /// WARUM ES DAS BRAUCHT — und das war ein echter Ausfall, gemessen am
  /// 29.07.2026 auf zwei Telefonen:
  ///
  /// Eine Kontaktanfrage ist eine verschluesselte Nutzlast wie jede andere.
  /// Sie braucht also eine Signal-Sitzung, und die braucht das Buendel der
  /// Gegenseite vom Relay. Ist davon irgendetwas gerade nicht da — kein Netz,
  /// Relay im Neustart, die Gegenseite noch nicht angemeldet —, scheitert sie.
  ///
  /// Und dann war sie WEG. `addContact` warf sie mit `unawaited` ab, der
  /// Fehler verschwand darin, und weil eine Steuernutzlast keine eigene
  /// Nachricht ist, kam sie in keine Warteschlange. Kein zweiter Versuch, kein
  /// Hinweis — auf beiden Geraeten stand fuer immer "Request sent, waiting for
  /// confirmation", waehrend die Gegenseite nie etwas erfahren hatte.
  ///
  /// Der Nachversand fuer Nachrichten gibt es laengst; hier ist sein
  /// Gegenstueck. Ausgeloest beim Verbinden, denn genau dann ist der Grund
  /// weggefallen, an dem es beim ersten Mal lag.
  ///
  /// NUR BEIM VERBINDEN, nicht wenn jemand in Reichweite kommt: mit "nur in
  /// der Naehe" geht eine Anfrage deshalb nie hinaus (nahweg_test "EIN NEUER
  /// KONTAKT ENTSTEHT NICHT UEBER FUNK", an dem die Anleitung haengt). Die
  /// ANTWORT darauf wartet dagegen im Ausgang und geht auch ueber Funk
  /// ([_antworte]).
  void _wiederholeKontaktanfragen() {
    final chats = _chats;
    if (chats == null) return;
    final ruhen = chats.ruhendeAnfragen();
    for (final k in chats.alleKontakte()) {
      if (k.state != ContactState.outgoingPending) continue;
      // Hier kam schon eine Absage ([_lehnteAb]): nicht noch einmal fragen.
      if (ruhen.contains(k.id)) continue;
      _frageAn(k.id);
    }
  }

  /// Ob die eigene Anfrage an [adresse] noch nie hinausging.
  bool anfrageUngesendet(String adresse) =>
      _chats?.ungesendeteAnfragen().contains(adresse) ?? false;

  void _frageAn(String adresse) => unawaited(_versucheZuSenden(
      adresse,
      Payload.control(
          PayloadKind.contactRequest, _neueId(), DateTime.now().toUtc())));

  @override
  Future<Contact> addContact(String address, {String? displayName}) async {
    if (_chats == null) throw const NotInitializedException();
    final adresse = BitdmAddress.normalize(address);
    if (!BitdmAddress.isValid(adresse)) {
      throw InvalidAddressException(address);
    }
    if (adresse == myId) {
      throw InvalidAddressException('$address (das ist die eigene Adresse)');
    }
    // WER EINE BLOCKIERTE ADRESSE SELBST HINZUFUEGT, HEBT DIE BLOCKIERUNG
    // AUF. Sonst ginge die Anfrage hinaus, und die Zusage darauf verwuerfe
    // dieses Geraet still — ein Kontakt, der fuer immer auf "wartet" stuende,
    // ohne dass irgendwo ein Grund zu sehen waere.
    //
    // DIE OBERFLAECHE FRAGT VORHER (home/blockieren.dart,
    // _darfBlockierteAnfragen): ein Einladungslink kann das Feld mit der ID
    // eines Blockierten vorfuellen, und still aufgehoben haette ein Druck auf
    // "Anfrage senden" die Sperre fuer ihn beendet.
    if (_chats!.istBlockiert(adresse)) {
      _gibFrei(adresse, DateTime.now());
      _sagEigenen({'a': 'sperre', 'i': adresse, 'an': 0},
          felder: ['s:$adresse']);
    }

    final vorhanden = _chats!.kontakt(adresse);
    // WER SCHON ANGEFRAGT HAT UND JETZT HINZUGEFUEGT WIRD, IST ANGENOMMEN.
    // Dieselbe Absicht wie beim gegenseitigen Hinzufuegen ([_nimmAnfrage]),
    // nur kam die Anfrage hier zuerst an. Bis 15.10.2026 gab `addContact`
    // den Kontakt einfach zurueck: nichts ging hinaus, und der Bildschirm
    // sagte trotzdem "Anfrage gesendet".
    if (vorhanden?.state == ContactState.incomingPending) {
      final aktiv =
          _nimmAn(vorhanden!, displayName: Spitzname.bereinigt(displayName));
      // Wie in [acceptRequest]: der Nahbereich nimmt nur aktive Kontakte.
      unawaited(_richteNaheEin());
      return aktiv;
    }
    // NOCH EINMAL GEDRUECKT, NOCH EINMAL GEFRAGT (T07): die Oberflaeche sagt
    // darauf "Anfrage gesendet", und bis 2.2.0 ging nichts hinaus. Drueben
    // bleibt es bei einer Karte. Nach einer Absage gilt das ebenso — von
    // selbst fragt die App nicht mehr, der Mensch darf.
    if (vorhanden?.state == ContactState.outgoingPending) {
      _chats!.weckeAnfrage(adresse);
      _frageAn(adresse);
      return vorhanden!;
    }
    if (vorhanden != null) return vorhanden;

    final kontakt = Contact(
      id: adresse,
      displayName: Spitzname.bereinigt(displayName),
      addedAt: DateTime.now().toUtc(),
      state: ContactState.outgoingPending,
    );
    _chats!.speichereKontakt(kontakt);
    _chats!.merkeAnfrageUngesendet(adresse, true);
    // Er soll sich sofort finden lassen und nicht erst nach einem Neustart.
    // NICHT abgewartet: das Anlegen eines Kontakts darf nicht am Funk haengen.
    unawaited(_richteNaheEin());

    _frageAn(adresse);
    // Die Anfrage selbst reist als Spiegel; der Name steht nicht darin.
    if (kontakt.displayName != null) _meldeAenderung(adresse, const ['n']);
    return kontakt;
  }

  @override
  Future<void> acceptRequest(String contactId) async {
    _nimmAn(_fordereKontakt(contactId));
    // DER NAHBEREICH MUSS HIER NEU AUFSETZEN, seit er nur noch aktive
    // Kontakte nimmt (siehe [_nahKontakte]). Vorher war ein Kontakt schon
    // als offene Anfrage dabei, und die Annahme aenderte am Funk nichts.
    // Jetzt kommt er genau mit dieser Zusage hinzu — ohne diese Zeile erst
    // beim naechsten anderen Anlass, etwa dem naechsten Eingang.
    await _richteNaheEin();
  }

  /// Nimmt [k] an: aktiv, und die Zusage geht in den Ausgang ([_antworte]).
  Contact _nimmAn(Contact k, {String? displayName}) {
    final aktiv = k.copyWith(
        state: ContactState.active, displayName: k.displayName ?? displayName);
    _chats!.speichereKontakt(aktiv);
    // Erst die Zusage, dann die Gruppen — wie in [_nimmAnfrage].
    unawaited(_antworte(k.id, PayloadKind.contactAccept)
        .whenComplete(() => _schickeGruppenAn(k.id)));
    // Was er vor der Annahme schrieb, bekommt jetzt seine zwei Haken.
    unawaited(_holeQuittungenNach(k.id));
    return aktiv;
  }

  @override
  Future<void> declineRequest(String contactId) async {
    _fordereKontakt(contactId);
    // ERST ENTFERNEN, DANN DIE ABSAGE IN DEN AUSGANG: `entferneKontakt` leert
    // den Ausgang dieser Adresse, andersherum naehme es die Absage gleich
    // mit. Die Sitzung bleibt stehen (anders als in removeContact) — ohne sie
    // liesse sich die Absage nicht verschluesseln.
    final weg = _chats!.entferneKontakt(contactId,
        behalte: Gruppenkern._bleibtImAusgang);
    unawaited(_antworte(contactId, PayloadKind.contactDecline));
    // DIE KARTE AUCH AUF DEN ANDEREN GERAETEN WEG. Bis 22.12.2026 blieb sie
    // dort stehen, und dieselbe Anfrage liess sich noch annehmen, nachdem die
    // Absage schon draussen war. Kein Spiegel der Absage ([_spiegelfaehig]):
    // aeltere Fassungen machten daraus einen aktiven Kontakt.
    _sagEigenen({'a': 'abgelehnt', 'i': contactId}, felder: ['a:$contactId']);
    // Was er vor der Entscheidung geschickt hat, kann ein Anhang sein.
    await _loescheDateien(weg.dateien);
    // DASSELBE AUFRAEUMEN WIE IN removeContact, und aus demselben Grund.
    //
    // Eine Absage ist eine Entfernung — nur eine, die man nie bestaetigt hat.
    // Ohne diese zwei Zeilen liefe das Leuchtfeuer fuer jemanden weiter, den
    // man gerade weggeschickt hat: er saehe weiterhin, wann man im selben
    // Raum ist. Von allen Kontakten ist das der, bei dem es am wenigsten
    // hingehoert.
    //
    // Gefunden am 27.07.2026 von einem Widerlegungsagenten, nachdem die fuenf
    // beauftragten Befunde schon behoben waren.
    _nahGeheimnisse.remove(contactId);
    await _richteNaheEin();
    _vielleichtGeplantesWeg();
  }

  @override
  Future<void> removeContact(String contactId) async {
    final war = _fordereKontakt(contactId);
    final weg = _chats!.entferneKontakt(contactId,
        behalte: Gruppenkern._bleibtImAusgang);
    // Die Anhaenge dieser Unterhaltung mit. Sonst laege der Verlauf zwar nicht
    // mehr da, die Dateien aber schon — bei einem entfernten Kontakt das
    // Gegenteil dessen, was jemand damit bezweckt.
    await _loescheDateien(weg.dateien);
    // Die Sitzung mit abraeumen: bliebe sie stehen, liessen sich Nachrichten
    // dieser Gegenstelle weiterhin entschluesseln.
    //
    // ZWEI AUSNAHMEN (22.12.2026), beide gegen stillen Verlust:
    //   * EINE GEMEINSAME GRUPPE. Ohne Sitzung verwarf dieses Geraet alles,
    //     was der Entfernte dort schreibt, still — bis man selbst einmal in
    //     die Gruppe schrieb. Dieselbe Abwaegung wie in [blockiere]. Schreibt
    //     er direkt, ist das wie bei jedem Fremden eine neue Anfrage.
    //   * EINE ZURUECKGEZOGENE EIGENE ANFRAGE. Nimmt die Gegenseite sie
    //     trotzdem noch an und schreibt, soll das als Anfrage ankommen und
    //     nicht im Nichts landen.
    if (war.state != ContactState.outgoingPending &&
        !_teiltGruppeMit(contactId)) {
      await _store!.deleteAllSessions(contactId);
      _signalRepo!.commit(_store!);
    }
    // Sein Geheimnis mit, sonst leuchtete der Kern fuer einen Kontakt weiter,
    // den es nicht mehr gibt — und ein entfernter Kontakt saehe, wo man ist.
    _nahGeheimnisse.remove(contactId);
    await _richteNaheEin();
    _vielleichtGeplantesWeg();
  }

  // ═════════════════════════════════════════════════════════════ Blockieren
  //
  // Paket "blockieren" (Dezember 2026, winget-Richtlinie 2.12). Bis dahin
  // loeschte "Ablehnen" nur den Kontakt, und dieselbe Adresse konnte sofort
  // wieder anfragen — eine Sperrliste gab es nicht. Verworfen wird in
  // [_nimmUmschlagJetzt]; hier wird nur die Liste gefuehrt.

  @override
  Future<void> blockiere(String adresse) async {
    final chats = _chats;
    if (chats == null) throw const NotInitializedException();
    final a = BitdmAddress.normalize(adresse);
    if (!BitdmAddress.isValid(a)) throw InvalidAddressException(adresse);
    if (a == myId) {
      throw InvalidAddressException('$adresse (das ist die eigene Adresse)');
    }
    final k = chats.kontakt(a);
    // ERST IN DIE LISTE, DANN DEN KONTAKT WEG. Andersherum laege zwischen den
    // beiden Schritten ein Augenblick, in dem eine Nachricht von ihm wieder
    // eine Anfrage anlegte — und nach einem Absturz dort waere er weg, aber
    // nicht blockiert.
    chats.blockiere(BlockierteAdresse(
        adresse: a,
        seit: DateTime.now().toUtc(),
        // Auch der Name eines Mitglieds, das kein Kontakt ist: unter
        // "Blockiert" staende sonst nur seine Kurz-ID.
        name: k?.displayName ?? chats.mitgliedsNamen()[a]));
    // GILT AUF ALLEN EIGENEN GERAETEN (seit 22.12.2026). Vorher schrieb die
    // gesperrte Person auf dem Tablet einfach weiter.
    _sagEigenen({'a': 'sperre', 'i': a, 'an': 1, 'n': ?k?.displayName},
        felder: ['s:$a']);
    if (k == null) return;
    // WIE removeContact, MIT ZWEI UNTERSCHIEDEN.
    //
    // KEINE ABSAGE, anders als declineRequest: die Gegenstelle soll es nicht
    // erfahren. `entferneKontakt` leert ausserdem den Ausgang dieser Adresse;
    // eine Quittung, die noch auf ihren Weg wartete, geht also auch nicht
    // mehr hinaus. Nur was einer gemeinsamen Gruppe gehoert, bleibt.
    //
    // DIE SITZUNG BLEIBT. Sie zu loeschen schuetzte hier nichts mehr — was
    // von dieser Adresse kommt, wird vor dem Entschluesseln verworfen
    // ([_nimmUmschlagJetzt]). Gebraucht wird sie
    // aber in einer gemeinsamen Gruppe: dort kommen Aenderungen am
    // Gruppenstand von ihr weiter an, und was man selbst in die Gruppe
    // schreibt, geht weiter auch an sie.
    final weg = chats.entferneKontakt(a,
        behalte: (b) => Gruppenkern._bleibtImAusgang(b, ohneQuittungen: true));
    await _loescheDateien(weg.dateien);
    // Kein Leuchtfeuer mehr fuer jemanden, den man gerade blockiert hat.
    _nahGeheimnisse.remove(a);
    await _richteNaheEin();
    _vielleichtGeplantesWeg();
  }

  @override
  Future<void> hebeBlockierungAuf(String adresse) async {
    final chats = _chats;
    if (chats == null) throw const NotInitializedException();
    final a = BitdmAddress.normalize(adresse);
    if (!chats.istBlockiert(a)) return;
    _gibFrei(a, DateTime.now());
    // MIT DEM KONTAKT, wenn er hier noch steht: das Geraet, auf dem blockiert
    // wurde, hat ihn geloescht.
    final k = chats.kontakt(a);
    _sagEigenen({
      'a': 'sperre',
      'i': a,
      'an': 0,
      if (k != null) 'k': _kontaktAlsJson(k),
    }, felder: ['s:$a']);
  }

  @override
  Future<List<BlockierteAdresse>> getBlockierte() async {
    final chats = _chats;
    if (chats == null) throw const NotInitializedException();
    return chats.blockierte();
  }

  /// Ob [adresse] mit uns in einer Gruppe ist, in der wir noch Mitglied sind.
  ///
  /// Dann darf ihr Umschlag nicht schon vor dem Entschluesseln weg: darin
  /// kann ein neuer Gruppenstand stecken, und ohne ihn liefe die Gruppe auf
  /// diesem Geraet auseinander (siehe [_haeltGruppeZusammen]).
  bool _teiltGruppeMit(String adresse) => _chats!
      .alleGruppen()
      .any((g) => g.aktiv && g.mitglieder.contains(adresse));

  /// Was von einer blockierten Adresse trotzdem angenommen wird: nur das, was
  /// eine gemeinsame Gruppe zusammenhaelt. Gruppennachrichten selbst
  /// ([PayloadKind.gruppe]) laufen weiter nach [_nimmGruppe] und werden dort
  /// verworfen — Reaktionen, Abstimmungen und Anheften mit.
  static bool _haeltGruppeZusammen(Payload p) => switch (p.kind) {
        PayloadKind.gruppe ||
        PayloadKind.gruppenStand ||
        PayloadKind.gruppenAustritt ||
        PayloadKind.geraeteliste =>
          true,
        // Die Quittung fuer EIGENE Gruppennachrichten: sie aendert nur, wann
        // dort zwei Haken stehen.
        PayloadKind.deliveryReceipt => p.gruppe != null,
        _ => false,
      };

  @override
  Stream<ContactEvent> get contactEvents => _contacts.stream;

  /// Meldet eine Statusaenderung — sofern der Kern noch offen ist.
  ///
  /// Ein Sendeversuch kann den Kern ueberdauern (Schliessen waehrend der
  /// Verschluesselung oder der Wegwahl). Dann ist der Strom zu, und `add`
  /// warf "Cannot add new events after calling close". Mit der offiziellen
  /// libsignal (Rust, ueber FFI) dauert das Verschluesseln laenger, und der
  /// Fall trat im Gesamtlauf vom 16.10.2026 sichtbar auf.
  void _meldeStatus(MessageStatusUpdate u) {
    if (_status.isClosed) return;
    _status.add(u);
  }

  /// Wie [_fordereKontakt], nimmt aber auch eine Gruppe. Fuer alle
  /// Nachrichten-Methoden, die in Einzel- und Gruppenchats gleich gehen.
  void _fordereChat(String id) {
    if (_istGruppe(id)) {
      if (_chats == null) throw const NotInitializedException();
      if (_chats!.gruppe(id) == null) throw UnknownContactException(id);
      return;
    }
    _fordereKontakt(id);
  }

  Contact _fordereKontakt(String id) {
    if (_chats == null) throw const NotInitializedException();
    final k = _chats!.kontakt(id);
    if (k == null) throw UnknownContactException(id);
    return k;
  }

  // ═════════════════════════════════════════════════════════════ Nachrichten

  @override
  Future<List<Message>> getMessages(String contactId,
      {int limit = 50, DateTime? before}) async {
    _fordereChat(contactId);
    int? beforeSeq;
    if (before != null) {
      final r = _db!.raw.select(
          'SELECT MIN(seq) s FROM messages WHERE chat_id=? AND sent_at >= ?',
          [contactId, before.toUtc().millisecondsSinceEpoch]);
      beforeSeq = r.isEmpty ? null : r.first['s'] as int?;
    }
    return _chats!.verlauf(contactId, limit: limit, beforeSeq: beforeSeq);
  }

  @override
  Future<Message> sendMessage(String contactId, String text,
      {String? antwortAuf,
      DateTime? um,
      bool geheim = false,
      bool weitergeleitet = false}) async {
    _fordereChat(contactId);
    final bytes = utf8.encode(text).length;
    if (bytes > kMaxTextBytes) {
      throw MessageTooLargeException(bytes, kMaxTextBytes);
    }
    final geplant = um != null && um.isAfter(DateTime.now());
    // EIN GEHEIMER TEXT LOESCHT SICH NIE VON SELBST. Das ist ein Teil der
    // zwoelf Woerter, und der Freund soll ihn genau dafuer aufheben. Bis
    // Dezember 2026 ging er mit der Frist des Chats hinaus: bei "24 Stunden"
    // war er am naechsten Tag beim Freund weg, ohne dass es jemand merkte.
    // HIER und nicht beim Empfaenger: die Frist setzt der Absender, und ohne
    // sie behaelt auch eine aeltere Fassung dort den Text.
    final frist = geheim ? null : _fristFuer(contactId);

    final nachricht = Message(
      id: _neueId(),
      chatId: contactId,
      senderId: myId,
      text: text,
      isMine: true,
      // Geplant heisst: verfasst "um" — sonst stuende sie bei der
      // Gegenstelle zwischen Nachrichten, die Stunden vor ihr kamen.
      timestamp: geplant ? um.toUtc() : DateTime.now().toUtc(),
      status: MessageStatus.sending,
      antwortAuf: antwortAuf,
      geplantFuer: geplant ? um.toUtc() : null,
      weitergeleitet: weitergeleitet,
      verfaelltAm: _verfallAb(frist),
      fristSekunden: frist?.inSeconds,
    );
    // ERST speichern, DANN senden. Stuerzt die App zwischen beidem ab, steht
    // die Nachricht als unversandt in der Datenbank und wird beim naechsten
    // Verbinden wiederholt. Umgekehrt waere sie beim Empfaenger und hier
    // verschwunden.
    _chats!.speichereEigene(nachricht, lebensdauer: frist);
    if (geheim) _chats!.setzeGeheim(nachricht.id, true);

    if (geplant) {
      _planeGeplante();
      return nachricht;
    }

    unawaited(_versucheZuSenden(
        contactId,
        Payload.text(nachricht.id, text, nachricht.timestamp,
            lebensdauer: frist,
            antwortAuf: antwortAuf,
            weitergeleitet: weitergeleitet),
        eigeneNachricht: nachricht.id));

    return nachricht;
  }

  @override
  Stream<String> get verlaufGeaendert => _verlaufWechsel.stream;

  Timer? _geplantWecker;

  /// Wann die naechste geplante Nachricht hinaus soll, auch wenn die Zeit
  /// schon vorbei ist. Gemerkt und nicht gefragt: AppState liest es bei jeder
  /// Aenderung, und die Abfrage geht ueber alle Nachrichten.
  DateTime? get geplantOffen => _geplantOffen;
  DateTime? _geplantOffen;

  /// [geplantOffen] hat sich geaendert.
  Stream<void> get geplantGeaendert => _geplantWechsel.stream;
  final _geplantWechsel = StreamController<void>.broadcast();

  /// Der Wecker nach einer Bremse des Relays. Siehe [_relayHatGebremst].
  Timer? _bremsWecker;
  Duration _bremsPause = bremsPauseAnfang;

  /// Wen eine Gruppennutzlast schon erreicht hat: "gruppe:nachricht" ->
  /// Mitglieder (und die eigene Adresse fuer den Spiegel), bei denen der
  /// Relay sie angenommen hat. Siehe [_sendeAnGruppe].
  ///
  /// NUR IM SPEICHER. Nach einem Neustart geht der Nachversand wieder an
  /// alle, die noch nicht quittiert haben — das ist das Verhalten von vor dem
  /// 22.11.2026, und die Empfaenger verwerfen Wiederholungen am eindeutigen
  /// Index. Die Liste spart Rahmen, sie entscheidet nichts.
  final _gruppeDraussen = <String, Set<String>>{};

  /// Wann welche Nachforderung zuletzt lief ([Gruppenkern._gruppeDran]).
  final _gruppeZuletzt = <String, DateTime>{};

  /// Wie oft dieselbe Nachforderung hoechstens laeuft. Fuer Tests austauschbar.
  Duration gruppenTakt = const Duration(minutes: 1);

  /// Der Relay hat gebremst: in [_bremsPause] von selbst nachschicken.
  ///
  /// BIS 22.11.2026 LIEF DER NACHVERSAND NUR BEIM VERBINDEN (und bei neuen
  /// Sitzungen, Funknachbarn, geplanten Nachrichten). Eine Nachricht, die an
  /// der Bremse liegenblieb, stand auf der Uhr, bis die App neu verband —
  /// in einer Gruppe mit 20 Mitgliedern schon ab etwa zehn schnellen
  /// Nachrichten, weil jede einen Rahmen je Mitgliedsgeraet kostet
  /// (QA-Bericht vom 18.11.2026). Jetzt laeuft er nach einer Pause wieder an;
  /// bremst der Relay weiter, verdoppelt sie sich bis [bremsPauseHoechstens].
  /// Ein Wecker zur Zeit: viele gebremste Rahmen stellen ihn einmal.
  void _relayHatGebremst() {
    if (_bremsWecker?.isActive ?? false) return;
    final pause = _bremsPause;
    final naechste = pause * 2;
    _bremsPause =
        naechste > bremsPauseHoechstens ? bremsPauseHoechstens : naechste;
    _bremsWecker = Timer(pause, _stosseNachversandAn);
  }

  /// Der Wecker nach einem Schreibfehler. Siehe [_schreibenScheiterte].
  Timer? _schreibWecker;
  late Duration _schreibPause = schreibPause;

  /// Die erste Pause, danach verdoppelt bis [bremsPauseHoechstens]. NUR FUER
  /// TESTS verkuerzbar.
  @visibleForTesting
  Duration schreibPause = const Duration(seconds: 5);

  /// Eine Nachricht ging nicht hinaus, weil hier nichts mehr zu speichern war:
  /// in einer Weile von selbst noch einmal.
  ///
  /// Dass wieder Platz ist, meldet nur der Browser ([Speicherlage]). Sonst merkt
  /// es niemand, und die Nachricht stand bis zum naechsten Verbinden auf der Uhr
  /// (Funktionstest vom 25.12.2026).
  void _schreibenScheiterte(Object e) {
    if (e is! SqliteException || (_schreibWecker?.isActive ?? false)) return;
    final pause = _schreibPause;
    final naechste = pause * 2;
    _schreibPause =
        naechste > bremsPauseHoechstens ? bremsPauseHoechstens : naechste;
    _schreibWecker = Timer(pause, () {
      _stosseNachversandAn();
      if (_relayOffen) _chats?.ungesendeteAnfragen().forEach(_frageAn);
    });
  }

  /// "adresse:geraet" -> bis wann dort nichts mehr versucht wird, weil der
  /// Relay fuer das Geraet keinen Platz hat ([relayPlatzVoll]), und wie lang
  /// diese Pause war. Ein Eintrag bleibt nach Ablauf stehen, damit die
  /// naechste Pause laenger wird; er faellt, sobald etwas durchgeht.
  final _platzVoll = <String, ({DateTime bis, Duration pause})>{};

  /// NUR FUER TESTS verkuerzbar; im Betrieb [platzPauseAnfang].
  @visibleForTesting
  Duration platzPause = platzPauseAnfang;
  Timer? _platzWecker;

  /// Was bei einem Eintrag im Ausgang schon welches Geraet hat (Nummer des
  /// Eintrags -> Geraete). NUR IM SPEICHER, aus demselben Grund wie
  /// [_gruppeDraussen]: die Empfaenger verwerfen Wiederholungen.
  final _ausgangDraussen = <int, Set<int>>{};

  bool get _relayOffen =>
      _conn == ConnectionState.online && !_prefs.nurNahbereich;

  bool _istPlatzVoll(String an, int geraet) {
    // Ohne Relay entscheidet die Naehe, und die kennt keinen Platz.
    if (!_relayOffen) return false;
    final v = _platzVoll['$an:$geraet'];
    return v != null && DateTime.now().isBefore(v.bis);
  }

  /// Der Relay hat fuer dieses Geraet keinen Platz: es bekommt eine Pause, und
  /// danach laeuft der Nachversand VON SELBST wieder an. Bis 22.12.2026 stand
  /// die Nachricht auf der Uhr, bis die App das naechste Mal neu verband.
  void _merkePlatzVoll(String an, int geraet) {
    final alt = _platzVoll['$an:$geraet']?.pause;
    var pause = alt == null ? platzPause : alt * 2;
    if (pause > platzPauseHoechstens) pause = platzPauseHoechstens;
    _platzVoll['$an:$geraet'] = (bis: DateTime.now().add(pause), pause: pause);
    _stellePlatzWecker();
  }

  /// EIN WECKER FUER ALLE, gestellt auf die frueheste Pause, die noch laeuft.
  void _stellePlatzWecker() {
    _platzWecker?.cancel();
    final jetzt = DateTime.now();
    DateTime? naechste;
    for (final v in _platzVoll.values) {
      if (v.bis.isAfter(jetzt) && (naechste == null || v.bis.isBefore(naechste))) {
        naechste = v.bis;
      }
    }
    if (naechste == null) return;
    _platzWecker = Timer(
        naechste.difference(jetzt) + const Duration(milliseconds: 50), () {
      _stosseNachversandAn();
      _stellePlatzWecker();
    });
  }

  /// Von diesem Geraet kam gerade etwas: es ist also da und holt seine Post
  /// ab. Dann nicht die halbe Stunde abwarten. Fuenf Sekunden Vorsprung, damit
  /// es seinen Rueckstand erst einmal abraeumen kann.
  void _platzWohlFrei(String von, int geraet) {
    if (_platzVoll.remove('$von:$geraet') == null) return;
    _platzWecker?.cancel();
    _platzWecker = Timer(const Duration(seconds: 5), () {
      _stosseNachversandAn();
      _stellePlatzWecker();
    });
  }

  void _vergissPlatz() {
    _platzWecker?.cancel();
    _platzVoll.clear();
    _ausgangDraussen.clear();
  }

  /// Schickt einzelnen Geraeten nach, was ihnen noch fehlt ([Nachzuegler]).
  ///
  /// NUR UEBER DEN RELAY. Ein einzelnes weiteres Geraet ist ueber die Naehe nie
  /// erreichbar, und jeder vergebliche Versuch kostete einen Kettenschluessel.
  Future<void> _sendeNachzueglern() async {
    final chats = _chats;
    final store = _store;
    if (chats == null || store == null) return;
    final orte = _liesAnhangOrte(_db!.raw);
    for (final n in chats.nachzuegler()) {
      if (!_relayOffen || !identical(_store, store)) return;
      // DER RELAY BREMST: der Rest wartet auf den Wecker. Es koennen Hunderte
      // sein, jeder weitere wuerde abgewiesen und kostete trotzdem einen
      // Kettenschluessel (siehe [platzPauseAnfang]).
      if (_bremsWecker?.isActive ?? false) return;
      if (DateTime.now().toUtc().difference(n.seit) > nachzueglerFrist) {
        chats.vergissNachzuegler(n);
        continue;
      }
      // NUR AN BEKANNTE GERAETE, und das zuerst: ohne diese Zeile holte
      // [_sendePayload] fuer eine Adresse ohne Sitzung ein Buendel, und das
      // kostet jedes Mal einen Einmalschluessel.
      final da = _bekannteGeraete(store, n.an).where(n.geraete.contains);
      if (da.isEmpty || da.every((g) => _istPlatzVoll(n.an, g))) continue;
      // Am anderen Server liegt die Datei, auf die sie zeigt.
      if (orte['${n.chat}/${n.id}'] case final wo?
          when wo != relayUri.toString()) {
        continue;
      }
      final p = _nutzlastFuer(chats, n);
      if (p == null) {
        chats.vergissNachzuegler(n);
        continue;
      }
      final stand = _Geraetestand(nur: n.geraete);
      try {
        await _sendePayload(n.an, p, spiegeln: false, stand: stand);
      } catch (_) {
        continue;
      }
      final fehlt = n.geraete.difference(stand.draussen);
      if (fehlt.isEmpty) {
        chats.vergissNachzuegler(n);
      } else if (fehlt.length != n.geraete.length) {
        chats.merkeNachzuegler(n.mitGeraeten(fehlt));
      }
    }
  }

  /// Die Nachricht hinter einem [Nachzuegler], neu verpackt — oder null, wenn
  /// es sie nicht mehr gibt (verfallen, geloescht, zurueckgenommen).
  Payload? _nutzlastFuer(ChatRepository chats, Nachzuegler n) {
    final m = chats.nachricht(n.chat, myId, n.id);
    if (m == null || m.widerrufen) return null;
    final Payload p;
    try {
      p = nachversand(m, _fristFuer(n.chat),
          rezept: m.kind == MessageKind.anhang
              ? chats.rezeptText(n.chat, myId, n.id)
              : null);
    } on StateError {
      return null;
    }
    if (_istGruppe(n.chat)) return Payload.inGruppe(n.chat, p);
    return n.an == myId ? Payload.spiegel(n.chat, p) : p;
  }

  /// Eine Kopie fuer die eigenen Geraete ist nicht (ganz) hinausgegangen.
  ///
  /// BIS 22.12.2026 WAR SIE DANN WEG: der Fehler wurde geschluckt, die
  /// Nachricht stand auf "gesendet", und niemand holte die Kopie je nach. Ein
  /// kurzer Abriss genau zwischen Nachricht und Kopie genuegte.
  ///
  /// AUCH FUER EIN GERAET OHNE SITZUNG ([_wartendeEigene]): eben gekoppelt,
  /// steht es schon in der Liste, und was man in diesem Augenblick schreibt,
  /// gehoert genauso auf seinen Bildschirm.
  void _spiegelFehlt(BitdmSignalStore store, _Geraetestand stand, Payload spiegel,
      {required String chat, String? nachricht}) {
    final chats = _chats;
    if (chats == null || !identical(_store, store)) return;
    final fehlt = {
      ..._bekannteGeraete(store, myId),
      ..._wartendeEigene(store),
    }.difference(stand.draussen);
    if (fehlt.isEmpty) return;
    if (nachricht != null) {
      chats.merkeNachzuegler(Nachzuegler(
          chat: chat,
          id: nachricht,
          an: myId,
          geraete: fehlt,
          seit: DateTime.now().toUtc()));
      // Eines, das waehrend des Sendens dazukam, wurde noch gar nicht versucht.
      final versucht = {...stand.voll, ...stand.liegt};
      if (_bekannteGeraete(store, myId)
          .any((g) => fehlt.contains(g) && !versucht.contains(g))) {
        _stosseNachversandAn();
      }
      return;
    }
    // Eine Steuernachricht (Reaktion, Bearbeitung …) steht in keinem Verlauf,
    // aus dem sie sich neu bauen liesse — die geht ganz in den Ausgang.
    final seq = chats.legeInAusgang(myId, spiegel.toBytes());
    if (stand.draussen.isNotEmpty) _ausgangDraussen[seq] = stand.draussen;
  }

  /// Stellt den Wecker auf die naechste geplante Nachricht.
  ///
  /// EIN WECKER FUER ALLE, gestellt auf die fruehste. Klingelt er, schickt
  /// der gewoehnliche Nachversand, was faellig ist, und der Wecker wird auf
  /// die naechste gestellt. Ist die App zu dieser Zeit zu, holt das naechste
  /// Verbinden sie nach — derselbe Weg wie fuer jede liegengebliebene
  /// Nachricht. Am Handy sorgt [geplantOffen] dafuer, dass Android zur
  /// geplanten Zeit weckt (Empfangswecker.kt).
  void _planeGeplante() {
    _geplantWecker?.cancel();
    _merkeGeplantOffen();
    final naechste = _chats?.naechsteGeplante();
    if (naechste == null) return;
    var warte = naechste.difference(DateTime.now().toUtc());
    if (warte.isNegative) warte = Duration.zero;
    _geplantWecker = Timer(warte + const Duration(milliseconds: 50), () {
      _stosseNachversandAn();
      _nachversandLauf.whenComplete(_planeGeplante);
    });
  }

  void _merkeGeplantOffen() {
    final offen = _chats?.offeneGeplante();
    if (offen == _geplantOffen) return;
    _geplantOffen = offen;
    if (!_geplantWechsel.isClosed) _geplantWechsel.add(null);
  }

  /// Nach allem, womit eigene Nachrichten verschwinden. Eine geplante kann
  /// darunter gewesen sein; ohne das hier weckte Android trotzdem zu ihrer
  /// Zeit, und mit Passwort stuende da "BitDM einmal oeffnen, damit eine
  /// Nachricht hinausgeht" — fuer eine, die es nicht mehr gibt.
  void _vielleichtGeplantesWeg() {
    if (_geplantOffen != null) _planeGeplante();
  }

  // ══════════════════════════════ Reaktionen, Bearbeiten, Loeschen, Suche

  @override
  Future<void> reagiere(
      String contactId, String messageId, String? zeichen) async {
    _fordereChat(contactId);
    _fordereMitglied(contactId);
    final z = zeichen ?? '';
    if (utf8.encode(z).length > Payload.reaktionMaxBytes ||
        z.contains(RegExp(r'[\s\x00-\x1F]'))) {
      throw ArgumentError.value(zeichen, 'zeichen', 'keine taugliche Reaktion');
    }
    final jetzt = DateTime.now().toUtc();
    if (!_chats!.setzeReaktion(contactId, messageId, myId, z, jetzt)) {
      throw const BearbeitungNichtMoeglichException('keine solche Nachricht');
    }
    _verlaufWechsel.add(contactId);
    unawaited(_sendeSteuerung(
        contactId, Payload.reaktion(_neueId(), messageId, z, jetzt)));
  }

  @override
  Future<Map<String, Reaktionen>> getReaktionen(String contactId) async {
    _fordereChat(contactId);
    return _chats!.reaktionen(contactId);
  }

  @override
  Future<Message> bearbeite(
      String contactId, String messageId, String neuerText) async {
    _fordereChat(contactId);
    _fordereMitglied(contactId);
    final bytes = utf8.encode(neuerText).length;
    if (bytes > kMaxTextBytes) {
      throw MessageTooLargeException(bytes, kMaxTextBytes);
    }
    if (neuerText.trim().isEmpty) {
      throw const BearbeitungNichtMoeglichException('leerer Text');
    }
    final jetzt = DateTime.now().toUtc();
    // GEPLANT UND NOCH NICHT DRAUSSEN: nur hier aendern. Hinaus geht sie dann
    // gleich mit dem neuen Text.
    if (_chats!.aendereGeplante(contactId, myId, messageId, neuerText, jetzt)) {
      _verlaufWechsel.add(contactId);
      return _chats!.nachricht(contactId, myId, messageId)!;
    }
    // DIESELBE ABFRAGE WIE BEIM EMPFAENGER. Was hier durchgeht, geht dort
    // durch — solange beide Uhren dieselbe sind, und das ist hier die eigene
    // auf beiden Seiten der Rechnung.
    final ging = _chats!.bearbeite(contactId, myId, messageId, neuerText, jetzt,
        hoechstens: kMaxBearbeitungen, frist: kBearbeitungsFrist);
    if (!ging) {
      throw const BearbeitungNichtMoeglichException('nicht bearbeitbar');
    }
    _verlaufWechsel.add(contactId);
    unawaited(_sendeSteuerung(contactId,
        Payload.bearbeitung(_neueId(), messageId, neuerText, jetzt)));
    return _chats!.nachricht(contactId, myId, messageId)!;
  }

  @override
  Future<void> widerrufe(String contactId, String messageId) async {
    _fordereChat(contactId);
    _fordereMitglied(contactId);
    final jetzt = DateTime.now().toUtc();
    final weg = _chats!.widerrufe(contactId, myId, messageId, jetzt,
        frist: kWiderrufsFrist);
    if (weg == null) {
      throw const BearbeitungNichtMoeglichException('nicht widerrufbar');
    }
    unawaited(_loescheDateien(weg.dateien));
    _verlaufWechsel.add(contactId);
    unawaited(_sendeSteuerung(
        contactId, Payload.widerruf(_neueId(), messageId, jetzt)));
    _vielleichtGeplantesWeg();
  }

  @override
  Future<Message> sendeUmfrage(String contactId, Umfrage umfrage,
      {String? antwortAuf}) async {
    _fordereChat(contactId);
    _fordereMitglied(contactId);
    final text = umfrage.alsText();
    if (Umfrage.lies(text) == null) {
      throw ArgumentError.value(umfrage.frage, 'umfrage', 'taugt nicht');
    }
    final bytes = utf8.encode(text).length;
    if (bytes > kMaxTextBytes) {
      throw MessageTooLargeException(bytes, kMaxTextBytes);
    }
    final nachricht = Message(
      id: _neueId(),
      chatId: contactId,
      senderId: myId,
      text: text,
      kind: MessageKind.umfrage,
      isMine: true,
      timestamp: DateTime.now().toUtc(),
      status: MessageStatus.sending,
      antwortAuf: antwortAuf,
    );
    final frist = _fristFuer(contactId);
    _chats!.speichereEigene(nachricht, lebensdauer: frist);
    unawaited(_versucheZuSenden(
        contactId,
        Payload.umfrage(nachricht.id, text, nachricht.timestamp,
            lebensdauer: frist, antwortAuf: antwortAuf),
        eigeneNachricht: nachricht.id));
    return _mitFrist(nachricht, frist);
  }

  /// Art und gespeicherter Text einer Zahlungsanfrage oder eines Belegs in
  /// [p] — oder null, wenn [p] keins von beiden traegt.
  static (MessageKind, String)? _zahlungsInhalt(Payload p) {
    final a = p.zahlungsanfrage;
    if (a != null) return (MessageKind.zahlung, a.alsJson());
    final b = p.zahlungsbeleg;
    if (b != null) return (MessageKind.zahlungsbeleg, b.alsJson());
    return null;
  }

  @override
  Future<Message> sendeZahlungsbeleg(String contactId, Zahlungsbeleg beleg,
      {String? antwortAuf}) async {
    _fordereChat(contactId);
    final text = beleg.alsJson();
    if (Zahlungsbeleg.lies(text) == null) {
      throw ArgumentError.value(beleg.txid, 'beleg', 'taugt nicht');
    }
    final nachricht = Message(
      id: _neueId(),
      chatId: contactId,
      senderId: myId,
      text: text,
      kind: MessageKind.zahlungsbeleg,
      isMine: true,
      timestamp: DateTime.now().toUtc(),
      status: MessageStatus.sending,
      antwortAuf: antwortAuf,
    );
    final frist = _fristFuer(contactId);
    _chats!.speichereEigene(nachricht, lebensdauer: frist);
    unawaited(_versucheZuSenden(
        contactId,
        Payload.beleg(nachricht.id, beleg, nachricht.timestamp,
            lebensdauer: frist, antwortAuf: antwortAuf),
        eigeneNachricht: nachricht.id));
    return _mitFrist(nachricht, frist);
  }

  @override
  Future<Message> sendeZahlungsanfrage(
      String contactId, Zahlungsanfrage anfrage,
      {String? antwortAuf}) async {
    _fordereChat(contactId);
    // Noch einmal durch die Pruefung, die auch der Empfaenger anlegt: was
    // hier hinausgeht, muss dort als Karte ankommen und nicht als Text.
    final text = anfrage.alsJson();
    if (Zahlungsanfrage.lies(text) == null) {
      throw ArgumentError.value(anfrage.ziel, 'anfrage', 'taugt nicht');
    }
    final bytes = utf8.encode(text).length;
    if (bytes > kMaxTextBytes) {
      throw MessageTooLargeException(bytes, kMaxTextBytes);
    }
    final nachricht = Message(
      id: _neueId(),
      chatId: contactId,
      senderId: myId,
      text: text,
      kind: MessageKind.zahlung,
      isMine: true,
      timestamp: DateTime.now().toUtc(),
      status: MessageStatus.sending,
      antwortAuf: antwortAuf,
    );
    final frist = _fristFuer(contactId);
    _chats!.speichereEigene(nachricht, lebensdauer: frist);
    unawaited(_versucheZuSenden(
        contactId,
        Payload.zahlung(nachricht.id, anfrage, nachricht.timestamp,
            lebensdauer: frist, antwortAuf: antwortAuf),
        eigeneNachricht: nachricht.id));
    return _mitFrist(nachricht, frist);
  }

  @override
  Future<void> stimme(
      String contactId, String umfrageId, List<int> auswahl) async {
    _fordereChat(contactId);
    _fordereMitglied(contactId);
    final jetzt = DateTime.now().toUtc();
    if (!_chats!.setzeStimme(contactId, umfrageId, myId, auswahl, jetzt)) {
      throw const BearbeitungNichtMoeglichException('keine taugliche Stimme');
    }
    _verlaufWechsel.add(contactId);
    unawaited(_sendeSteuerung(
        contactId, Payload.stimme(_neueId(), umfrageId, auswahl, jetzt)));
  }

  @override
  Future<void> beendeUmfrage(String contactId, String umfrageId) async {
    _fordereChat(contactId);
    final um =
        _chats!.umfrageEnde(contactId, umfrageId, DateTime.now().toUtc());
    final meine =
        _chats!.stimmen(contactId)[umfrageId]?[myId] ?? const <int>[];
    if (!_chats!.beendeUmfrage(contactId, umfrageId, myId, um)) {
      throw const BearbeitungNichtMoeglichException('keine offene eigene Umfrage');
    }
    _verlaufWechsel.add(contactId);
    unawaited(_sendeSteuerung(contactId,
        Payload.stimme(_neueId(), umfrageId, meine, um, ende: true)));
  }

  @override
  Future<Map<String, Stimmen>> getStimmen(String contactId) async {
    _fordereChat(contactId);
    return _chats!.stimmen(contactId);
  }

  @override
  Future<void> hefteAn(String contactId, String messageId, bool an) async {
    _fordereChat(contactId);
    _fordereMitglied(contactId);
    final jetzt = DateTime.now().toUtc();
    if (!_chats!.hefteAn(contactId, messageId, an, jetzt)) {
      throw const BearbeitungNichtMoeglichException('keine solche Nachricht');
    }
    _verlaufWechsel.add(contactId);
    unawaited(_sendeSteuerung(
        contactId, Payload.anheften(_neueId(), messageId, an, jetzt)));
  }

  @override
  Future<void> setzeStern(String contactId, String messageId, bool an) async {
    _fordereChat(contactId);
    if (!_chats!.setzeStern(contactId, messageId, an)) {
      throw const BearbeitungNichtMoeglichException('keine solche Nachricht');
    }
    // KEIN _sendeSteuerung: ein Stern ist eine Notiz fuer sich selbst.
    _verlaufWechsel.add(contactId);
  }

  @override
  Future<List<Verteiler>> getVerteiler() async {
    if (_chats == null) throw const NotInitializedException();
    return _chats!.verteiler();
  }

  @override
  Future<void> speichereVerteiler(List<Verteiler> liste) async {
    if (_chats == null) throw const NotInitializedException();
    _chats!.speichereVerteiler(liste);
  }

  @override
  Future<void> verbraucheEinmal(String contactId, String messageId) async {
    _fordereChat(contactId);
    final pfad = _chats!.verbraucheAnhang(contactId, messageId);
    if (pfad != null) await _loescheDateien([pfad]);
    _verlaufWechsel.add(contactId);
  }

  @override
  Future<Map<String, int>> ungelesenJeChat() async {
    if (_chats == null) throw const NotInitializedException();
    return _chats!.ungelesenJeChat();
  }

  @override
  Future<bool> markiereUngelesen(String contactId) async {
    _fordereChat(contactId);
    return _chats!.merkeUngelesen(contactId);
  }

  @override
  Future<Map<String, ChatVorschau>> vorschauen() async {
    if (_chats == null) throw const NotInitializedException();
    return _chats!.vorschauen();
  }

  @override
  Future<List<Message>> sterne() async {
    if (_chats == null) throw const NotInitializedException();
    return _chats!.sterne();
  }

  @override
  Future<List<Message>> getEinzelne(String contactId, Set<String> ids) async {
    _fordereChat(contactId);
    return _chats!.einzelne(contactId, ids);
  }

  @override
  Future<bool> sendeErneut(String contactId, String messageId) async {
    _fordereChat(contactId);
    final chats = _chats!;
    final m = chats.nachricht(contactId, myId, messageId);
    if (m == null || m.status != MessageStatus.failed || m.widerrufen) return false;
    try {
      // Nur nachsehen, ob es geht. Gebaut wird sie im Nachversand noch einmal.
      nachversand(m, _fristFuer(contactId),
          rezept: m.kind == MessageKind.anhang
              ? chats.rezeptText(contactId, myId, messageId)
              : null);
    } on StateError {
      return false;
    }
    // ZURUECK AUF "UNTERWEGS", MEHR NICHT. Damit steht sie wieder in der Liste
    // des Nachversands — und bleibt dort auch ueber einen Neustart, wenn
    // gerade keine Verbindung da ist.
    chats.setzeStatus(contactId, myId, messageId, MessageStatus.sending);
    if (m.geplantFuer != null) _vermerkeVersuch(contactId, messageId, true);
    _meldeStatus(MessageStatusUpdate(
        messageId: messageId,
        chatId: contactId,
        status: MessageStatus.sending,
        at: DateTime.now().toUtc()));
    _stosseNachversandAn();
    return true;
  }

  @override
  Future<void> loescheFuerMich(String contactId, String messageId) async {
    _fordereChat(contactId);
    final chats = _chats!;
    // BEIDE MOEGLICHEN ABSENDER. Die Kennung ist nur je Absender eindeutig;
    // welche von beiden gemeint ist, weiss die Oberflaeche, aber hier kommt
    // nur die Kennung an. Beide zu loeschen ist fuer ein oertliches Loeschen
    // harmlos — schlimmstenfalls faellt eine Nachricht weg, deren Kennung die
    // Gegenstelle absichtlich gleich gewaehlt hat.
    _vergissGeloeschte();
    _geloeschte = chats.nimmHeraus(contactId, messageId);
    _geloeschteTakt = Timer(rueckholFrist, _vergissGeloeschte);
    _verlaufWechsel.add(contactId);
    _vielleichtGeplantesWeg();
  }

  /// OHNE WARTEN ZWISCHEN NACHSEHEN UND LOESCHEN: der Nachversand nimmt nur,
  /// was faellig ist, und bis hierher zurueck kommt er nicht dran.
  @override
  Future<bool> loescheGeplante(String contactId, String messageId) async {
    _fordereChat(contactId);
    if (!_geplanteNochHier(contactId, messageId)) return false;
    await loescheFuerMich(contactId, messageId);
    return true;
  }

  /// Ob diese geplante Nachricht NACHWEISLICH noch nicht hinausging: ihre Zeit
  /// ist nicht da, oder sie ist da, und seither wurde nichts verschickt.
  ///
  /// Bis 25.12.2026 zaehlte nur die Zeit. Ohne Netz hiess es dann "schon
  /// gesendet", obwohl die Nachricht noch hier lag.
  bool _geplanteNochHier(String chat, String id) {
    final m = _chats!.nachricht(chat, myId, id);
    final um = m?.geplantFuer;
    if (m == null || um == null || m.widerrufen || m.status != MessageStatus.sending) {
      return false;
    }
    return um.isAfter(DateTime.now()) ||
        !(m.schonBeimRelay ||
            m.schonInDerNaehe ||
            _versuchteGeplante().contains(_reiseKennung(chat, id)));
  }

  /// Geplante, deren Versand begonnen hat und die danach noch hier liegen. Sie
  /// KOENNEN unterwegs sein: die Quittung ging verloren, in der Gruppe fehlt nur
  /// einer, oder BitDM wurde mittendrin beendet.
  ///
  /// AUF DER PLATTE, BEVOR ETWAS HINAUSGEHT ([_versucheZuSendenJetzt]), und nur
  /// dann wieder gestrichen, wenn sicher nichts hinausging.
  static const _geplantVersucht = 'geplant_versucht';

  Set<String> _versuchteGeplante() {
    try {
      final j = jsonDecode(_db?.meta(_geplantVersucht) ?? '[]');
      return {if (j is List) for (final e in j) if (e is String) e};
    } on FormatException {
      return {};
    }
  }

  /// Setzt oder streicht den Vermerk. Rueckgabe: ob sich etwas aenderte. Was
  /// nicht mehr wartet, faellt dabei heraus.
  bool _vermerkeVersuch(String chat, String id, bool versucht) {
    final k = _reiseKennung(chat, id);
    final alle = _versuchteGeplante();
    if (alle.contains(k) == versucht) return false;
    bool wartet(String e) {
      final i = e.indexOf(' ');
      return i > 0 &&
          _chats?.nachricht(e.substring(0, i), myId, e.substring(i + 1))?.status ==
              MessageStatus.sending;
    }

    _setzeMeta(
        _geplantVersucht,
        jsonEncode([
          for (final e in alle)
            if (e != k && wartet(e)) e,
          if (versucht) k,
        ]));
    return true;
  }

  /// Das zuletzt Geloeschte, solange "Rueckgaengig" noch geht. AUS DER ABLAGE
  /// IST ES DA SCHON HERAUS: stirbt die App jetzt, ist es geloescht, nicht
  /// wieder da. Nur die Dateien warten so lange; bleiben sie dabei liegen,
  /// raeumt der naechste Start sie weg ([ChatRepository.nochZuLoeschen]).
  Herausgenommen? _geloeschte;
  Timer? _geloeschteTakt;

  void _vergissGeloeschte() {
    _geloeschteTakt?.cancel();
    _geloeschteTakt = null;
    final weg = _geloeschte;
    _geloeschte = null;
    if (weg != null) unawaited(_loescheVorgemerkte(weg.dateien));
  }

  Future<void> _loescheVorgemerkte(List<String> dateien) async {
    if (dateien.isEmpty) return;
    final chats = _chats;
    await _loescheDateien(dateien);
    // Inzwischen gesperrt? Dann bleibt der Vermerk; der naechste Start findet
    // nichts mehr und streicht ihn.
    if (chats != null && identical(chats, _chats)) chats.sindGeloescht(dateien);
  }

  @override
  Future<bool> holeGeloeschteZurueck(String contactId, String messageId) async {
    _fordereChat(contactId);
    final g = _geloeschte;
    if (g == null || g.chatId != contactId || g.id != messageId) return false;
    _geloeschteTakt?.cancel();
    _geloeschteTakt = null;
    _geloeschte = null;
    _chats!.legeZurueck(g);
    _verlaufWechsel.add(contactId);
    // Auch der Wecker und der Nachversand: es kann eine geplante sein oder
    // eine, die noch hinaus soll.
    _planeGeplante();
    _stosseNachversandAn();
    return true;
  }

  @override
  Future<void> leereChat(String contactId) async {
    _fordereChat(contactId);
    _vergissGeloeschte();
    final weg = _chats!.leereChat(contactId);
    unawaited(_loescheDateien(weg.dateien));
    _planeGeplante();
    _verlaufWechsel.add(contactId);
  }

  @override
  Future<List<Message>> getGeplante(String contactId) async {
    _fordereChat(contactId);
    return _chats!.geplanteIn(contactId);
  }

  @override
  Future<bool> verschiebeGeplante(
      String contactId, String messageId, DateTime? um) async {
    _fordereChat(contactId);
    final jetzt = DateTime.now().toUtc();
    if (!_geplanteNochHier(contactId, messageId) ||
        !_chats!.verschiebeGeplante(contactId, myId, messageId, um ?? jetzt, jetzt,
            auchFaellige: true)) {
      return false;
    }
    _planeGeplante();
    if (um == null) _stosseNachversandAn();
    _verlaufWechsel.add(contactId);
    return true;
  }

  @override
  Future<Map<String, Entwurf>> getEntwuerfe() async {
    if (_chats == null) throw const NotInitializedException();
    return _chats!.entwuerfe();
  }

  @override
  Future<void> speichereEntwurf(String contactId, Entwurf? entwurf) async {
    if (_chats == null) throw const NotInitializedException();
    _chats!.speichereEntwurf(contactId, entwurf);
  }

  @override
  Future<List<Message>> suche(String text,
      {String? contactId, int limit = 100}) async {
    if (_chats == null) throw const NotInitializedException();
    return _chats!.suche(text, chatId: contactId, limit: limit);
  }

  @override
  Future<Uint8List> erstelleSicherung({bool mitDateien = false}) =>
      Sicherung.sammle(sicherungsStrom(mitDateien: mitDateien));

  /// Wie [erstelleSicherung], aber Stueck fuer Stueck, damit sie nicht ganz in
  /// den Speicher muss.
  Stream<List<int>> sicherungsStrom({bool mitDateien = false}) async* {
    final chats = _chats;
    final entropie = await secretStore.read();
    if (chats == null || entropie == null) {
      throw const NotInitializedException();
    }
    final inhalt = chats.sicherungsInhalt()..addAll(sicherungDazu(chats, _prefs));
    _sicherungOhne = const [];
    if (mitDateien) {
      // Sonst fehlten sie in der Sicherung, und niemand erfuehre es.
      if (BrowserDateisystem.aktiv?.klemmt ?? false) throw const AnhangSpeicherKlemmt();
    }
    yield* Sicherung.verpackeStrom(
        inhalt,
        mitDateien ? _dateienFuerSicherung(chats) : const Stream.empty(),
        await Sicherung.schluessel(entropie));
  }

  /// Was in die letzte Sicherung "mit Dateien" nicht mehr hineinpasste. Bis
  /// 25.12.2026 sagte es niemand: nach einem Umzug fehlte die groesste Datei,
  /// und nach 14 Tagen war sie auch im Zwischenlager weg.
  List<AnhangEintrag> get sicherungOhne => _sicherungOhne;
  List<AnhangEintrag> _sicherungOhne = const [];

  /// DIE DATEIEN SELBST — bis zur Grenze. Vorher standen nur die Anleitungen
  /// darin, und die gehen nach 14 Tagen ins Leere.
  Stream<SicherungsDatei> _dateienFuerSicherung(ChatRepository chats) async* {
    final wahl = chats.anhaengeFuerSicherung(Sicherung.dateienGrenze);
    final ohne = _sicherungOhne = [...wahl.ohne];
    for (final a in wahl.dabei) {
      final f = File(a.pfad!);
      if (!await f.exists()) continue;
      // EINE BESCHAEDIGTE KOPIE darf nicht die ganze Sicherung kosten. Ob sie
      // aufgeht, muss feststehen, bevor ihr erstes Stueck darin steht: deshalb
      // wird sie vorher einmal ganz gelesen. Hinterher wird sie genannt.
      if (!await _kopieIstHeil(a, f)) {
        ohne.add(a);
        continue;
      }
      yield (
        angaben: {
          'chat_id': a.chatId,
          'sender_id': a.senderId,
          'message_id': a.messageId,
          'name': a.name,
        },
        // Durch die Entschluesselung: die Sicherung hat ihren eigenen
        // Schluessel und ihr eigenes Format, und beim Einspielen wird die
        // Datei dort wieder verschluesselt abgelegt.
        inhalt: _klartextStuecke(f),
      );
    }
  }

  Future<bool> _kopieIstHeil(AnhangEintrag a, File f) async {
    try {
      // Wie in [_vorhandenerAnhang]: Empfangenes hat eine genaue Groesse.
      if (a.senderId != myId && await RuheDatei.klarGroesse(f) != a.groesse) return false;
      await for (final _ in _klartextStuecke(f)) {}
      return true;
    } on RuheDateiKaputt {
      return false;
    } on FileSystemException {
      return false;
    }
  }

  @override
  Future<int> spieleSicherungEin(Uint8List daten) => spieleSicherungAus(
      (von, bis) => Stream.fromIterable([
            for (var i = von; i < bis; i += 1 << 20)
              Uint8List.sublistView(daten, i, min(bis, i + (1 << 20))),
          ]),
      daten.length);

  /// Wie [spieleSicherungEin], aber Stueck fuer Stueck gelesen: [lies] gibt die
  /// Bytes [von] bis [bis] der Sicherung, [laenge] ist ihre Groesse.
  Future<int> spieleSicherungAus(
      Stream<List<int>> Function(int von, int bis) lies, int laenge) async {
    final ablage = _EingespielteDateien(_anhangOrdner);
    try {
      return await _spieleEin(lies, laenge, ablage);
    } finally {
      await ablage.raeume();
    }
  }

  Future<int> _spieleEin(Stream<List<int>> Function(int von, int bis) lies,
      int laenge, _EingespielteDateien ablage) async {
    final chats = _chats;
    final entropie = await secretStore.read();
    if (chats == null || entropie == null) {
      throw const NotInitializedException();
    }
    final inGebrauch = schonInGebrauch(chats);
    ablage.wurzel = _ruheKopie();
    final inhalt = await Sicherung.entpackeStrom(
        lies, laenge, await Sicherung.schluessel(entropie),
        datei: ablage.nimm);
    await ablage.beende();
    // Ein Freund, der dem neuen Geraet schon schrieb, steht hier nur als
    // Anfrage. Wie bei "Annehmen": aktiv, und er erfaehrt es.
    final neu = chats.spieleSicherungEin(inhalt, warSchonFreund: (a) {
      final k = chats.kontakt(a);
      if (k?.state == ContactState.incomingPending) _nimmAn(k!);
    });
    // Mitgesicherte Dateien zurueck in den Anhangordner — nur dort, wo der
    // Anhang hier noch nicht liegt.
    final dateien = inhalt['dateien'];
    if (dateien is List) {
      for (final (i, d) in dateien.indexed) {
        final teil = ablage.fertig(i);
        if (teil == null || d is! Map) continue;
        try {
          final chat = d['chat_id'] as String;
          final absender = d['sender_id'] as String;
          final id = d['message_id'] as String;
          final vorhanden = chats.anhang(chat, absender, id);
          if (vorhanden == null || vorhanden.zustand == AnhangZustand.da || vorhanden.einmal) {
            continue;
          }
          // Ein freier Name, nie eine vorhandene Datei — siehe holeAnhang.
          final ziel = _freieAnhangDatei(_anhangOrdner, d['name'] as String);
          RuheSchreiber.merkeAngelegt(ziel);
          await teil.rename(ziel.path);
          chats.setzeAnhangZustand(chat, absender, id, AnhangZustand.da, pfad: ziel.path);
        } catch (_) {
          // Eine unlesbare Datei ist kein Grund, den Rest nicht einzuspielen.
        }
      }
    }
    // Sterne, Verteilerlisten, Blockierungen, Einstellungen.
    spieleMarkenEin(chats, inhalt);
    for (final b in nochZuBlockieren(chats, inhalt)) {
      // ERST DER EINTRAG VON DAMALS, samt Tag und Namen: [blockiere] findet
      // ihn dann vor und raeumt nur noch eine offene Anfrage weg.
      try {
        if (b.adresse == myId || !BitdmAddress.isValid(b.adresse)) continue;
        chats.blockiere(b);
        await blockiere(b.adresse);
      } on MessengerException {
        // Einer weniger, der Rest gilt trotzdem.
      }
    }
    await setPreferences(
        einstellungenAusSicherung(_prefs, inhalt, inGebrauch: inGebrauch));
    // Neue Kontakte heissen neue Leuchtfeuer — derselbe Grund wie beim
    // Empfang (`_richteNaheEin` in _nimmUmschlag).
    unawaited(_richteNaheEin());
    return neu;
  }

  // ═════════════════════════════════════════════════════ Gruppen: Versand

  /// Schickt [p] eingepackt an jedes Mitglied und an die eigenen anderen
  /// Geraete.
  ///
  /// LIEGT, SOLANGE EINES LIEGT — und nur dann. `liegt` heisst "gerade kein
  /// Weg"; der Nachversand schickt dann an ALLE noch einmal, und wer sie
  /// schon hat, verwirft die Wiederholung am eindeutigen Index. Ein Mitglied,
  /// dessen Versand mit einem Fehler scheitert (Adresse beim Relay
  /// unbekannt), haelt die Nachricht NICHT fuer immer auf: sonst blockierte
  /// ein einziges geloeschtes Konto jede Nachricht der ganzen Gruppe.
  ///
  /// NUR "ADRESSE UNBEKANNT" (404 beim Buendel) GILT ALS ERLEDIGT. Bis
  /// 25.09.2026 zaehlte JEDER Fehler so — eine Bremse des Relays (429), ein
  /// Netzloch beim Buendelabruf, eine gerade abgebaute Verbindung. Die
  /// Nachricht stand dann auf "gesendet", und genau dieses Mitglied bekam sie
  /// nie. Alles ausser dem 404 heisst jetzt "liegt" und wird wiederholt.
  ///
  /// WIRFT [_KeinMitgliedMehr], wenn ich nicht mehr in der Gruppe bin. Bis
  /// 25.09.2026 kam hier `relay` zurueck, und eine liegengebliebene Nachricht
  /// wurde als "gesendet" gezeigt, obwohl sie niemand bekam.
  Future<Wegbescheid> _sendeAnGruppe(String gid, Payload p,
      {String? nachricht, _Spur? spur}) async {
    final g = _chats?.gruppe(gid);
    final store = _store;
    if (g == null || store == null) {
      return const Wegbescheid(Weg.liegt, 'keine solche Gruppe');
    }
    if (!g.aktiv) throw const _KeinMitgliedMehr();
    final huelle = Payload.inGruppe(gid, p);
    // NUR AN DIE, DIE SIE NOCH NICHT HABEN. Bis 22.11.2026 ging jeder
    // Nachversand wieder an ALLE Mitglieder, auch an die, bei denen der Relay
    // sie laengst angenommen hatte — und jeder dieser Rahmen kostete eine
    // Marke derselben Bremse, an der die Nachricht liegengeblieben war. Bei
    // einem Stoss in einer grossen Gruppe kam so ein Teil der Mitglieder nie
    // dran (QA-Bericht vom 18.11.2026). Wer quittiert hat, hat sie sicher;
    // wer beim Relay angenommen wurde, steht in [_gruppeDraussen].
    final schluessel = '$gid:${p.messageId}';
    final schon = _gruppeDraussen[schluessel] ??= <String>{};
    final quittiert = _chats?.zugestelltAn(gid, p.messageId) ?? const <String>{};
    // EINE NACHRICHT GEHT AN DIE, DIE BEIM SCHREIBEN DABEI WAREN. Wer
    // dazukommt, waehrend sie noch auf Netz wartet, bekommt sie nicht mehr —
    // er steht dann auch nicht unter "Zugestellt an".
    final gehtAn = nachricht == null
        ? null
        : _chats?.merkeEmpfaenger(gid, nachricht, g.mitglieder, myId);
    var liegt = false;
    // Wer nicht an diesem Server ist: geloescht, oder (noch) an einem anderen.
    final fehlen = <String>{};
    for (final m in g.mitglieder) {
      if (m == myId || schon.contains(m) || quittiert.contains(m)) continue;
      if (gehtAn != null && !gehtAn.contains(m)) continue;
      try {
        final stand = _Geraetestand();
        final b = await _sendePayload(m, huelle,
            spiegeln: false, nachricht: nachricht, chat: gid, stand: stand, spur: spur);
        // DER RELAY KENNT DIE ADRESSE NICHT MEHR: dasselbe wie das 404 unten, nur
        // mit bestehender Sitzung. Bis 25.12.2026 blieb hier jede Nachricht der
        // Gruppe auf der Uhr stehen, wenn ein Mitglied "Alles loeschen" gedrueckt
        // hatte.
        if (b.weg == Weg.liegt &&
            stand.draussen.isEmpty &&
            b.grund.contains(zieladresseUnbekannt)) {
          fehlen.add(m);
          continue;
        }
        if (b.weg == Weg.liegt) {
          liegt = true;
        } else {
          schon.add(m);
        }
      } on RelayException catch (e) {
        // Das geloeschte Konto: blockierte sonst jede Nachricht der Gruppe.
        if (e.statusCode != 404) {
          liegt = true;
        } else {
          (_warWoanders ? fehlen : schon).add(m);
        }
      } catch (e) {
        _schreibenScheiterte(e);
        liegt = true;
      }
    }
    if (!schon.contains(myId) && _hatEigeneGeraete(store)) {
      if (_relay?.isConnected ?? false) spur?.vielleichtHinaus = true;
      final stand = await _anEigene(store, huelle);
      // Was jetzt fehlt, holt der Nachversand einzeln nach. In dieser Schleife
      // nicht noch einmal: sie liefe nur, solange auch ein MITGLIED fehlt.
      _spiegelFehlt(store, stand, huelle, chat: gid, nachricht: nachricht);
      schon.add(myId);
    }
    if (liegt) return const Wegbescheid(Weg.liegt, 'ein Mitglied liegt');
    if (fehlen.isNotEmpty && nachricht != null) {
      // NACH EINEM WECHSEL IST OFT NOCH NIEMAND HIER. Dann wartet sie auf der
      // Uhr, statt "gesendet" zu heissen.
      if (_warWoanders && quittiert.isEmpty && !schon.any((m) => m != myId)) {
        return const Wegbescheid(Weg.liegt, 'noch niemand ist an diesem Server');
      }
      _merkeFuerSpaeter(gid, nachricht, fehlen);
    }
    _gruppeDraussen.remove(schluessel);
    final draussen = schon.any((m) => m != myId) || quittiert.isNotEmpty;
    return Wegbescheid(Weg.relay, draussen ? 'an alle' : 'an niemanden erreichbar');
  }

  /// Verkuendet den Stand an alle Mitglieder (und an [auchAn], etwa an
  /// gerade Entfernte, damit sie es erfahren) — ueber den Ausgang, also auch
  /// ohne Verbindung zuverlaessig.
  void _verkuendeStand(Gruppe g, {List<String> auchAn = const []}) {
    final jetzt = DateTime.now().toUtc();
    final an = {...g.mitglieder, ...auchAn}..remove(myId);
    for (final m in an) {
      unawaited(_sendeSteuerung(
          m, Payload.gruppenStand(_neueId(), g.id, g.standText(), jetzt)));
    }
    _sagEigenenInGruppe(
        g.id, Payload.gruppenStand(_neueId(), g.id, g.standText(), jetzt));
  }

  Gruppe _fordereGruppe(String id, {bool nurAdmin = false}) {
    final g = _chats?.gruppe(id);
    if (g == null) throw UnknownContactException(id);
    if (nurAdmin && g.admin != myId) {
      throw const BearbeitungNichtMoeglichException('nur der Admin');
    }
    if (!g.aktiv) {
      throw const BearbeitungNichtMoeglichException('nicht mehr Mitglied');
    }
    return g;
  }

  List<String> _pruefeNeue(List<String> neue, List<String> schon) {
    final aus = <String>[];
    for (final a in neue) {
      final k = _chats!.kontakt(a);
      if (a == myId || k == null || k.state != ContactState.active) {
        throw ArgumentError.value(a, 'mitglied', 'kein aktiver Kontakt');
      }
      if (!schon.contains(a) && !aus.contains(a)) aus.add(a);
    }
    return aus;
  }

  @override
  Stream<String> get gruppenGeaendert => _gruppenWechsel.stream;

  @override
  Future<List<Gruppe>> getGruppen() async {
    if (_chats == null) throw const NotInitializedException();
    return _chats!.alleGruppen();
  }

  // ═══════════════════════════════════════════ Gruppen: Hinweiszeilen

  @override
  Future<List<GruppenHinweis>> getGruppenHinweise(String gruppeId) async {
    final chats = _chats;
    if (chats == null) throw const NotInitializedException();
    if (!_istGruppe(gruppeId)) return const [];
    return GruppenHinweis.juengerAls(chats.gruppenHinweise(gruppeId),
        _fristFuer(gruppeId), DateTime.now().toUtc());
  }

  /// Merkt sich, was sich von [alt] zu [neu] geaendert hat, als graue Zeilen
  /// im Verlauf (gruppen_hinweise.dart). [fehlt]: was ueber die steht, die
  /// nicht mehr dabei sind (siehe GruppenHinweis.zwischen).
  ///
  /// NACH dem Speichern der Gruppe gerufen: bricht es dazwischen ab, fehlt
  /// hoechstens eine Zeile — doppelt steht keine da. Und ein Fehler hier
  /// haelt den Empfang nicht auf; die Gruppe selbst ist dann schon richtig.
  void _merkeAenderung(Gruppe alt, Gruppe neu,
      {GruppenHinweisArt fehlt = GruppenHinweisArt.entfernt}) {
    final chats = _chats;
    if (chats == null) return;
    try {
      final jetzt = DateTime.now().toUtc();
      final neue = GruppenHinweis.zwischen(alt, neu, jetzt,
          nach: chats.letzteKennung(neu.id), fehlt: fehlt);
      if (neue.isEmpty) return;
      chats.speichereGruppenHinweise(
          neu.id,
          GruppenHinweis.dazu(chats.gruppenHinweise(neu.id), neue,
              frist: _fristFuer(neu.id), jetzt: jetzt));
    } on Exception {
      // Eine fehlende graue Zeile ist kein Grund, eine Nachricht liegen zu
      // lassen.
    }
  }

  /// [stand] kommt von jemandem, der sich als Verwalter von [g] ausgibt, es
  /// hier aber nicht ist. Uebernommen wird er nicht; der Nutzer erfaehrt es
  /// durch EINE Zeile im Verlauf, denn wem die Gruppe gehoert, kann nur er
  /// klaeren.
  ///
  /// NICHT FUER JEDEN: nur ein aktiver Kontakt oder ein Mitglied, kein
  /// Blockierter — und nicht, wer hier als ausgetreten steht: ein Stand von vor
  /// seinem Austritt kann sich verspaeten.
  void _meldeZweitenVerwalter(Gruppe g, Gruppe stand) {
    final chats = _chats!;
    final wer = stand.admin;
    if (!g.aktiv || !stand.mitglieder.contains(myId) || wer == myId) return;
    if (chats.istBlockiert(wer) ||
        (chats.ausgetretene()[g.id]?.contains(wer) ?? false)) {
      return;
    }
    if (!g.mitglieder.contains(wer) &&
        chats.kontakt(wer)?.state != ContactState.active) {
      return;
    }
    final bisher = chats.gruppenHinweise(g.id);
    if (bisher.any(
        (h) => h.art == GruppenHinweisArt.zweiterVerwalter && h.wer == wer)) {
      return;
    }
    final jetzt = DateTime.now().toUtc();
    chats.speichereGruppenHinweise(
        g.id,
        GruppenHinweis.dazu(
            bisher,
            [
              GruppenHinweis(GruppenHinweisArt.zweiterVerwalter, jetzt,
                  wer: wer, nach: chats.letzteKennung(g.id)),
            ],
            frist: _fristFuer(g.id),
            jetzt: jetzt));
    _gruppenWechsel.add(g.id);
  }

  /// Siehe [_nimmAustritt] und GruppenHinweis.alsVerlassen.
  void _stelleRichtigVerlassen(String gid, String wer, DateTime gesendet) {
    final chats = _chats;
    if (chats == null) return;
    try {
      final richtig = GruppenHinweis.alsVerlassen(chats.gruppenHinweise(gid), wer,
          gesendet: gesendet);
      if (richtig == null) return;
      chats.speichereGruppenHinweise(gid, richtig);
    } on Exception {
      return;
    }
    _gruppenWechsel.add(gid);
  }

  @override
  Future<Gruppe> legeGruppeAn(String name, List<String> mitglieder) async {
    if (_chats == null) throw const NotInitializedException();
    final n = name.trim();
    if (n.isEmpty || n.length > Gruppe.maxName) {
      throw ArgumentError.value(name, 'name', 'leer oder zu lang');
    }
    final neue = _pruefeNeue(mitglieder, const []);
    if (neue.isEmpty || neue.length + 1 > Gruppe.maxMitglieder) {
      throw ArgumentError.value(
          mitglieder.length, 'mitglieder', '1 bis ${Gruppe.maxMitglieder - 1}');
    }
    final roh = Uint8List(16);
    for (var i = 0; i < roh.length; i++) {
      roh[i] = _zufall.nextInt(256);
    }
    final id = 'g-${base64Url.encode(roh).replaceAll('=', '')}';
    final g = Gruppe(id: id, name: n, admin: myId, mitglieder: [myId, ...neue]);
    _chats!.speichereGruppe(g);
    _chats!.merkeWartende(id, neue, DateTime.now().toUtc());
    _verkuendeStand(g);
    _gruppenWechsel.add(id);
    return g;
  }

  @override
  Future<void> fuegeZuGruppeHinzu(String gruppeId, List<String> neue) async {
    final g = _fordereGruppe(gruppeId, nurAdmin: true);
    final dazu = _pruefeNeue(neue, g.mitglieder);
    if (dazu.isEmpty) return;
    if (g.mitglieder.length + dazu.length > Gruppe.maxMitglieder) {
      throw ArgumentError.value(dazu.length, 'neue', 'zu viele Mitglieder');
    }
    // MIT DER AUFNAHMEFASSUNG (Gruppe.aufgenommen). Fuer jemanden, der
    // selbst ausgetreten war, ist sie der einzige Beleg, dass dieser Stand
    // ihn wirklich zurueckholt und nicht bloss veraltet ist.
    final fassung = g.version + 1;
    final neu = g.copyWith(
        mitglieder: [...g.mitglieder, ...dazu],
        version: fassung,
        aufgenommen: {...g.aufgenommen, for (final d in dazu) d: fassung});
    _chats!.speichereGruppe(neu);
    _merkeAenderung(g, neu);
    _chats!.merkeWartende(gruppeId, dazu, DateTime.now().toUtc());
    _fuehreAusgetreteneNach(gruppeId, wiederDa: dazu);
    _verkuendeStand(neu);
    _gruppenWechsel.add(gruppeId);
  }

  @override
  Future<void> entferneAusGruppe(String gruppeId, String mitglied) async {
    final g = _fordereGruppe(gruppeId, nurAdmin: true);
    if (mitglied == myId || !g.mitglieder.contains(mitglied)) return;
    final rest = [...g.mitglieder]..remove(mitglied);
    final neu = g.copyWith(
        mitglieder: rest,
        version: g.version + 1,
        aufgenommen: Gruppe.nurFuer(g.aufgenommen, rest));
    _chats!.speichereGruppe(neu);
    _chats!.vergissWartende(gruppeId, mitglied);
    _merkeAenderung(g, neu);
    // Der Entfernte bekommt den neuen Stand auch — sonst schriebe er weiter in
    // eine Gruppe, die ihn laengst verworfen hat, und wunderte sich.
    _verkuendeStand(neu, auchAn: [mitglied]);
    _gruppenWechsel.add(gruppeId);
  }

  @override
  Future<void> benenneGruppe(String gruppeId, String name) async {
    final g = _fordereGruppe(gruppeId, nurAdmin: true);
    final n = name.trim();
    if (n.isEmpty || n.length > Gruppe.maxName) {
      throw ArgumentError.value(name, 'name', 'leer oder zu lang');
    }
    final neu = g.copyWith(name: n, version: g.version + 1);
    _chats!.speichereGruppe(neu);
    _merkeAenderung(g, neu);
    _verkuendeStand(neu);
    _gruppenWechsel.add(gruppeId);
  }

  @override
  Future<void> verlasseGruppe(String gruppeId) async {
    final g = _fordereGruppe(gruppeId);
    final jetzt = DateTime.now().toUtc();
    for (final m in g.mitglieder) {
      if (m == myId) continue;
      unawaited(_sendeSteuerung(
          m, Payload.gruppenAustritt(_neueId(), gruppeId, jetzt)));
    }
    _sagEigenenInGruppe(
        gruppeId, Payload.gruppenAustritt(_neueId(), gruppeId, jetzt));
    final rest = [...g.mitglieder]..remove(myId);
    final neu = g.copyWith(
        aktiv: false,
        verlassen: true,
        admin: g.admin == myId ? Gruppe.nachfolger(g.mitglieder, myId) : null,
        mitglieder: rest,
        aufgenommen: Gruppe.nurFuer(g.aufgenommen, rest));
    _chats!.speichereGruppe(neu);
    _chats!.vergissWartende(gruppeId);
    _merkeAenderung(g, neu, fehlt: GruppenHinweisArt.verlassen);
    _gruppenWechsel.add(gruppeId);
  }

  @override
  Future<void> loescheGruppe(String gruppeId) async {
    final chats = _chats;
    if (chats == null) throw const NotInitializedException();
    final g = chats.gruppe(gruppeId);
    if (g == null) throw UnknownContactException(gruppeId);
    if (g.aktiv) {
      throw const BearbeitungNichtMoeglichException('erst austreten');
    }
    // DER AUSTRITT SELBST GEHT TROTZDEM NOCH HINAUS, falls er auf Netz
    // wartet: er liegt im Ausgang bei den Mitgliedern, nicht bei der Gruppe.
    final dateien = chats.loescheGruppe(gruppeId);
    _gruppenWechsel.add(gruppeId);
    await _loescheDateien(dateien);
  }

  @override
  Future<Map<String, String>> getMitgliedsNamen() async {
    if (_chats == null) throw const NotInitializedException();
    return _chats!.mitgliedsNamen();
  }

  @override
  Future<void> setzeMitgliedsName(String adresse, String? name) async {
    if (_chats == null) throw const NotInitializedException();
    _chats!.setzeMitgliedsName(adresse, name);
  }

  /// Die Frist, die fuer eine neue eigene Nachricht in [chat] gilt.
  ///
  /// EINE STELLE fuer Text, Anhang und Nachversand. Drei Stellen, die je
  /// selbst nachsehen, waeren drei Gelegenheiten, die Ausnahme zu vergessen
  /// — und eine vergessene Ausnahme hiesse hier: eine Nachricht, die bleibt,
  /// obwohl der Nutzer "loescht sich" eingestellt hat.
  Duration? _fristFuer(String chat) {
    final eigen = _istGruppe(chat)
        ? _chats?.gruppe(chat)?.fristSekunden
        : _chats?.kontakt(chat)?.fristSekunden;
    // DIE VORGABE GILT NICHT FUER DIE NOTIZEN. Sie heisst "so lange sollen
    // meine Chats halten"; einen Notizzettel, der sich deshalb nach einem Tag
    // selbst leert, hat niemand bestellt (Testlauf vom 22.12.2026). Wer es
    // dort will, stellt es dort ein.
    if (eigen == null) return chat == myId ? null : _prefs.messageLifetime;
    return eigen == 0 ? null : Duration(seconds: eigen);
  }

  /// [Message.verfaelltAm] fuer die Nachricht, die SOFORT in die Oberflaeche
  /// geht. Die Datenbank legt ihren Zeitpunkt beim Speichern selbst fest
  /// (ChatRepository._schreibeNachricht); auf die Millisekunde gleich muss das
  /// nicht sein — es zaehlt, DASS sie verfaellt, etwa fuer die Sperre beim
  /// Weiterleiten.
  static DateTime? _verfallAb(Duration? lebensdauer) =>
      lebensdauer == null ? null : DateTime.now().toUtc().add(lebensdauer);

  static Message _mitFrist(Message m, Duration? frist) => m.copyWith(
      verfaelltAm: _verfallAb(frist), fristSekunden: frist?.inSeconds);

  @override
  Stream<TippMeldung> get tippen => _tippen.stream;

  @override
  Future<void> meldeTippen(String contactId, bool tippt) async {
    final relay = _relay;
    final store = _store;
    if (!_prefs.tippAnzeige || _prefs.nurNahbereich) return;
    if (contactId == myId || _istGruppe(contactId)) return;
    if (relay == null || store == null || !relay.isConnected) return;
    if (!relay.kannFluechtig) return;
    if (_chats?.kontakt(contactId)?.state != ContactState.active) return;
    // NUR BESTEHENDE SITZUNGEN. Kein Buendelabruf und kein Auffrischen der
    // Geraeteliste: beides ginge an den Server, fuer eine Meldung, die in
    // drei Sekunden nichts mehr bedeutet.
    final ziele = _bekannteGeraete(store, contactId);
    if (ziele.isEmpty) return;
    final klar =
        Payload.tippt(_neueId(), tippt, DateTime.now().toUtc()).toBytes();
    try {
      for (final g in ziele) {
        final ct = await _signalExklusiv(() async {
          final ct = await _chiffre(store)
              .encrypt(ProtocolAddress(name: contactId, deviceId: g), klar);
          _signalRepo!.commit(store);
          return ct;
        });
        // ERST FESTSCHREIBEN, DANN SENDEN. Der Ratchet ist mit dem
        // Verschluesseln weitergerueckt. Ginge der Chiffretext hinaus und die
        // App stuerzte vor dem Festschreiben ab, verschluesselte die naechste
        // Nachricht mit demselben Nachrichtenschluessel noch einmal
        // (Vertrag der Anbindung, stores/session_store.dart). Bis 1.9.x stand
        // das Festschreiben erst nach dem Senden. Es steht mit in der Sperre
        // ([_signalExklusiv]), damit kein Schnappschuss dazwischenfaehrt.
        try {
          // Dieselbe Weiche wie in _RelayAusgang: Geraet 1 ohne `to_device`.
          await relay.sendeFluechtig(
              contactId, g == 1 ? null : g, Envelope.of(ct).toBytes());
        } catch (_) {
          // Verloren ist hier nichts, was jemand vermisst.
        }
      }
    } finally {
      // Der Ratchet ist weitergerueckt, auch fuer eine verworfene Meldung —
      // das muss auf die Platte, sonst verschluesselte die naechste
      // Nachricht mit einem schon benutzten Schluessel.
      _signalRepo!.commit(store);
    }
  }

  @override
  Future<String> oeffneNotizen() async {
    final chats = _chats;
    if (chats == null) throw const NotInitializedException();
    if (chats.kontakt(myId) == null) {
      chats.speichereKontakt(
          Contact(id: myId, addedAt: DateTime.now().toUtc()));
    }
    return myId;
  }

  /// Spiegelt eine Notiz an die eigenen anderen Geraete — NUR Text und
  /// Anhang. Kein Buendelabruf, aus demselben Grund wie in
  /// [_spiegleAnEigeneGeraete].
  Future<void> _spiegleNotiz(BitdmSignalStore store, Payload p,
      {String? nachricht}) async {
    if (!_notizArten.contains(p.kind)) return;
    if (!_hatEigeneGeraete(store)) return;
    final spiegel = Payload.spiegel(myId, p);
    final stand = await _anEigene(store, spiegel);
    _spiegelFehlt(store, stand, spiegel, chat: myId, nachricht: nachricht);
  }

  @override
  Future<void> setzeChatFrist(String contactId, Duration? frist) async {
    if (_istGruppe(contactId)) {
      final g = _chats?.gruppe(contactId);
      if (g == null) throw UnknownContactException(contactId);
      _chats!.speichereGruppe(g.copyWith(fristSekunden: frist?.inSeconds));
      _gruppenWechsel.add(contactId);
      _meldeAenderung(contactId, const ['f']);
      return;
    }
    final k = _fordereKontakt(contactId);
    _chats!.speichereKontakt(k.copyWith(fristSekunden: frist?.inSeconds));
    _meldeAenderung(contactId, const ['f']);
  }

  @override
  Future<void> setzeOrdnung(String contactId,
      {bool? angeheftet, bool? archiviert, bool? stumm}) async {
    // Stumm fehlt: das bleibt je Geraet.
    final ordnung = [
      if (angeheftet != null) 'p',
      if (archiviert != null) 'r',
    ];
    if (_istGruppe(contactId)) {
      final g = _chats?.gruppe(contactId);
      if (g == null) throw UnknownContactException(contactId);
      _chats!.speichereGruppe(g.copyWith(
          angeheftet: angeheftet, archiviert: archiviert, stumm: stumm));
      _gruppenWechsel.add(contactId);
      _meldeAenderung(contactId, ordnung);
      return;
    }
    final k = _fordereKontakt(contactId);
    _chats!.speichereKontakt(k.copyWith(
        angeheftet: angeheftet, archiviert: archiviert, stumm: stumm));
    _meldeAenderung(contactId, ordnung);
  }

  @override
  Future<void> setzeSpitzname(String contactId, String? name) async {
    // EINE GRUPPE HAT KEINEN SPITZNAMEN. Ihr Name gehoert allen Mitgliedern
    // und geht deshalb hinaus (benenneGruppe) — das Gegenteil von dem, was
    // hier versprochen wird.
    if (_istGruppe(contactId)) throw UnknownContactException(contactId);
    final k = _fordereKontakt(contactId);
    // NUR FUER MICH: die Ablage und meine anderen Geraete, sonst niemand —
    // nicht die Person selbst, kein Klartext am Relay, kein Ereignis an den
    // Nahbereich: der Funk sieht Adressen, keine Namen (siehe
    // _richteNaheEin, "Ein geaenderter Anzeigename ... aendert am Funk
    // nichts").
    _chats!.speichereKontakt(
        k.copyWith(displayName: Spitzname.bereinigt(name)));
    _meldeAenderung(contactId, const ['n']);
  }

  /// Schickt eine Steuernachricht, die nicht verloren gehen darf.
  ///
  /// ERST IN DEN AUSGANG, DANN SENDEN — dieselbe Reihenfolge wie bei einer
  /// Textnachricht. Stuerzt die App dazwischen ab, holt der Nachversand sie.
  /// Alle Arten sind wiederholbar (eine Reaktion ersetzt sich selbst, eine
  /// Bearbeitung mit demselben Zeitstempel wird nicht zweimal uebernommen,
  /// ein Widerruf trifft kein zweites Mal, eine Zu- oder Absage gilt nur fuer
  /// eine offene eigene Anfrage — siehe [_bestaetigeKontakt]), deshalb schadet
  /// es nicht, wenn sie bei einem mehrdeutigen Fehlschlag doppelt hinausgeht.
  /// Zurueck kommt ihre Nummer im Ausgang, oder null in den Notizen.
  Future<int?> _sendeSteuerung(String an, Payload p) async {
    final chats = _chats;
    if (chats == null) return null;
    // IN DEN NOTIZEN gibt es kein Gegenueber — aber die eigenen anderen
    // Geraete. Bis 25.09.2026 blieben Bearbeiten, Loeschen, Reaktion und
    // Anheften in den Notizen auf dem Geraet, auf dem sie passierten; jetzt
    // gehen sie als Spiegel mit, genau wie neue Notizen.
    if (an == myId) {
      final store = _store;
      if (store != null) await _spiegleNotiz(store, p);
      return null;
    }
    final seq = chats.legeInAusgang(an, p.toBytes());
    await _versucheAusgang(seq, an, p);
    return seq;
  }

  Future<void> _versucheAusgang(int seq, String an, Payload p,
          {DateTime? angelegt}) =>
      _einAnlaufZurZeit(
          'a:$seq', () => _versucheAusgangJetzt(seq, an, p, angelegt));

  Future<void> _versucheAusgangJetzt(
      int seq, String an, Payload p, DateTime? angelegt) async {
    void fertig() {
      _chats?.trageAusDemAusgang(seq);
      _ausgangDraussen.remove(seq);
    }

    // DIE KOPIE EINER STEUERNACHRICHT FUER DIE EIGENEN GERAETE
    // ([_spiegelFehlt]). Gibt es keines mehr, ist sie erledigt — und nicht
    // etwa ein Anlass, das eigene Buendel zu holen.
    final alt = angelegt != null &&
        DateTime.now().toUtc().difference(angelegt) > nachzueglerFrist;
    final store = _store;
    if (an == myId && (alt || (store != null && !_hatEigeneGeraete(store)))) {
      return fertig();
    }
    if (an == myId && !_relayOffen) return;
    // Alle anderen Geraete sind eben erst dazugekommen: warten, bis es eine
    // Sitzung gibt ([_planeNachfassen]).
    if (an == myId && store != null && _bekannteGeraete(store, myId).isEmpty) {
      return;
    }
    final stand = _Geraetestand(draussen: _ausgangDraussen[seq]);
    try {
      final bescheid = _istGruppe(an)
          ? await _sendeAnGruppe(an, p)
          : await _sendePayload(an, p, stand: stand);
      if (bescheid.weg == Weg.liegt) {
        // FEHLT NUR NOCH EIN VOLLES GERAET, und die Person hat es auf einem
        // anderen: eine Quittung ist damit erledigt, alles andere wartet
        // hoechstens so lange, wie der Relay es aufgehoben haette. Sonst
        // sammelte ein Tablet in der Schublade hier jede Quittung.
        if (stand.nurVolleFehlen &&
            (alt || p.kind == PayloadKind.deliveryReceipt)) {
          return fertig();
        }
        // Die eigenen Geraete warten darauf nicht mit.
        if (stand.nurVolleFehlen &&
            store != null &&
            !_ausgangDraussen.containsKey(seq)) {
          await _spiegleAnEigeneGeraete(store, an, p);
        }
        if (stand.draussen.isNotEmpty) _ausgangDraussen[seq] = stand.draussen;
        return;
      }
      // EINES DER EIGENEN GERAETE HAT NOCH KEINE SITZUNG: fuer dieses bleibt
      // es liegen, die anderen haben es.
      if (an == myId &&
          store != null &&
          _wartendeEigene(store).difference(stand.draussen).isNotEmpty) {
        _ausgangDraussen[seq] = stand.draussen;
        return;
      }
      fertig();
    } on _KeinMitgliedMehr {
      // Dorthin geht nie wieder etwas; liegenlassen hiesse, es bei jedem
      // Nachversand erneut anzufassen.
      fertig();
    } catch (e) {
      // Bleibt im Ausgang; der naechste Nachversand versucht es wieder.
      _schreibenScheiterte(e);
    }
  }

  @override
  Stream<Message> get incomingMessages => _incoming.stream;

  @override
  Stream<MessageStatusUpdate> get messageStatusUpdates => _status.stream;

  // ══════════════════════════════════════════════════════════════ Anhaenge

  @override
  Stream<AnhangFortschritt> get anhangFortschritt => _anhangStand.stream;

  @override
  Stream<AnhangEintrag> get anhangAenderungen => _anhangWechsel.stream;

  @override
  Future<Map<String, AnhangEintrag>> getAnhaenge(String contactId) async {
    _fordereChat(contactId);
    return {
      for (final MapEntry(key: id, value: a) in _chats!.anhaenge(contactId).entries)
        // GERADE GEHOLT WIRD NUR, WAS WIRKLICH LAEUFT. War beim Scheitern der
        // Datentraeger voll, steht in der Datenbank noch "laedt": der Balken
        // blieb bis zum Neustart stehen, und Abbrechen tat nichts.
        id: a.zustand == AnhangZustand.laedt && !_holAbbruch.containsKey((contactId, id))
            ? a.copyWith(zustand: AnhangZustand.gescheitert)
            : a,
    };
  }

  @override
  Future<Message> sendeAnhang(String contactId, File datei,
      {String? name,
      int? groesse,
      bool einmal = false,
      bool weitergeleitet = false}) async {
    _fordereChat(contactId);
    final abbruch = _versandAbbruch = Abbruch();

    // EIN ANHANG BRAUCHT DEN SERVER, und zwar zweimal: der Relay stellt die
    // Marke aus, das Lager nimmt die Stuecke. Beides faellt weg, wenn nur
    // ueber die Naehe gehen soll. Das ist kein Netzfehler, sondern eine Folge
    // der Einstellung — und die Oberflaeche muss etwas anderes dazu sagen als
    // "versuch es noch einmal".
    if (_prefs.nurNahbereich) {
      throw const NurNahbereichException();
    }

    // AUF DIE VERBINDUNG WARTEN, statt sofort abzubrechen.
    //
    // AM 26.07.2026 IM EMULATOR NACHGESTELLT: Anhaenge scheiterten mit
    // "RelayException — nicht verbunden", waehrend der Verbindungstest
    // unmittelbar daneben alles gruen meldete, den Weg ins Zwischenlager
    // eingeschlossen.
    //
    // Die Ursache ist die Dateiauswahl selbst. Sie gehoert Android und legt
    // sich VOR die App; BitDM zaehlt als weggelegt, trennt die Verbindung und
    // schaltet auf Hintergrundempfang. Kommt der Nutzer mit seiner Datei
    // zurueck, laeuft der Wiederaufbau noch — er dauert rund eine Sekunde,
    // ein Netzweg hin und zurueck. Der Versand griff genau in dieser Luecke
    // zu. Wer eine Datei auswaehlte, sorgte damit selbst dafuer, dass sie
    // nicht abgeschickt werden konnte.
    //
    // Deshalb wird hier gewartet und notfalls neu verbunden. Eine Nachricht
    // geht nicht verloren, nur weil die Leitung eine Sekunde lang stand.
    // Und das Warten selbst laesst sich abbrechen (22.12.2026).
    final relay = await abbruch.oder(_wartAufVerbindung());

    final id = _neueId();
    final angezeigt =
        AnhangEmpfang.sichererName(name ?? datei.uri.pathSegments.last);
    final wirklicheGroesse = groesse ?? await datei.length();

    // ERST in den Verlauf, DANN hochladen. Bei drei Gigabyte laeuft das
    // minutenlang; ohne Eintrag saehe der Nutzer waehrenddessen eine leere
    // Unterhaltung und wuesste nicht, ob ueberhaupt etwas passiert.
    //
    // Der Anhang steht dabei sofort auf "da" mit dem Pfad der QUELLDATEI: sie
    // liegt ja wirklich hier. Was noch laeuft, ist das Verschicken, und das
    // steht im Status der Nachricht — nicht zweimal an zwei Stellen.
    final nachricht = Message(
      id: id,
      chatId: contactId,
      senderId: myId,
      text: angezeigt,
      kind: MessageKind.anhang,
      isMine: true,
      timestamp: DateTime.now().toUtc(),
      status: MessageStatus.sending,
      weitergeleitet: weitergeleitet,
    );
    // EINE EIGENE KOPIE im Anhangordner — sonst zeigte "Oeffnen" beim eigenen
    // Anhang ins Leere: der Dateiwaehler reicht /proc/self/fd/<nr> herein,
    // und die Kennung ist nach dem Versand wieder zu (bis 25.09.2026 so).
    // Nur bis 50 MB, damit ein grosser Versand nicht den Platz verdoppelt,
    // und nie bei einer Einmal-Ansicht: die soll auch hier nicht liegen.
    String? eigenerPfad;
    if (!einmal && wirklicheGroesse <= eigeneKopieBis) {
      try {
        final ordner = _anhangOrdner;
        await ordner.create(recursive: true);
        final kopie = _freieAnhangDatei(ordner, angezeigt);
        // VERSCHLUESSELT KOPIERT, Stueck fuer Stueck — nie im Klartext.
        await _legeAb(kopie, datei.openRead());
        eigenerPfad = kopie.path;
      } catch (_) {
        eigenerPfad = null;
      }
    }
    final eintrag = AnhangEintrag(
      messageId: id,
      chatId: contactId,
      senderId: myId,
      name: angezeigt,
      groesse: wirklicheGroesse,
      zustand: AnhangZustand.da,
      pfad: eigenerPfad,
      einmal: einmal,
    );

    final versand = AnhangVersand(relay: relay, lager: _lager());
    final Rezept rezept;
    try {
      abbruch.pruefe();
      rezept = await versand.schicke(datei,
          name: angezeigt, groesse: wirklicheGroesse,
          abbruch: abbruch,
          fortschritt: (s) => _anhangStand.add(AnhangFortschritt(
                messageId: id,
                chatId: contactId,
                fertigeBytes: s.fertigeBytes,
                gesamtBytes: s.gesamtBytes,
              )));
    } catch (_) {
      // NICHTS IN DEN VERLAUF, wenn das Hochladen scheitert. Eine Nachricht
      // "Datei" ohne Datei dahinter waere beim Empfaenger nicht einzuloesen —
      // und hier eine, die aussieht, als waere sie unterwegs.
      //
      // UND DIE EIGENE KOPIE GEHT WIEDER: ohne Eintrag im Verlauf zeigt nichts
      // mehr auf sie, und jeder neue Versuch legte eine weitere daneben.
      if (eigenerPfad != null) unawaited(_loescheDateien([eigenerPfad]));
      rethrow;
    }

    final frist = _fristFuer(contactId);
    final anleitung = einmal ? rezept.alsEinmal() : rezept;
    _chats!.speichereEigene(nachricht,
        lebensdauer: frist,
        anhang: eintrag,
        rezept: anleitung.alsText());

    unawaited(_versucheZuSenden(
        contactId,
        Payload.anhang(id, anleitung.alsText(), nachricht.timestamp,
            lebensdauer: frist, weitergeleitet: weitergeleitet),
        eigeneNachricht: id));

    // Die Frist steht erst nach dem Hochladen fest — die Oberflaeche bekommt
    // sie trotzdem gleich mit, nicht erst beim naechsten Neuladen.
    return _mitFrist(nachricht, frist);
  }

  /// Siehe [brichAnhangVersandAb]. Neu bei jedem [sendeAnhang].
  Abbruch _versandAbbruch = Abbruch();

  /// Je laufendem [holeAnhang], nach Unterhaltung und Nachricht. Mehrere
  /// zugleich sind moeglich — jeder Knopf bricht nur seinen eigenen ab.
  final Map<(String, String), Abbruch> _holAbbruch = {};

  @override
  Future<void> brichAnhangVersandAb() async => _versandAbbruch.loeseAus();

  @override
  Future<void> brichAnhangHolenAb(String contactId, String messageId) async =>
      _holAbbruch[(contactId, messageId)]?.loeseAus();

  @override
  Future<AnhangEintrag> holeAnhang(String contactId, String messageId) async {
    _fordereChat(contactId);
    final chats = _chats!;
    // UEBER DIE NACHRICHTENKENNUNG, NICHT UEBER DEN ABSENDER.
    //
    // `anhaenge(chatId)` ist genau die Karte, aus der die Oberflaeche den Knopf
    // zeichnet — und sie fragt nicht nach dem Absender. Hier stand `anhang(
    // contactId, contactId, ...)`, also fest die Adresse der Gegenstelle als
    // Absender. Ein GESPIEGELTER Anhang traegt aber `sender_id = myId`
    // (`_nimmSpiegel`): auf dem Zweitgeraet fand der Nachschlag nichts, der
    // Knopf blieb trotzdem stehen und warf bei jedem Tippen — obwohl die
    // vollstaendige Anleitung in derselben Zeile liegt.
    final eintrag = chats.anhaenge(contactId)[messageId];
    if (eintrag == null) {
      throw StateError('kein Anhang zu $messageId');
    }
    if (eintrag.zustand == AnhangZustand.da) return eintrag;
    // EINE ANGESEHENE EINMAL-ANSICHT WIRD NICHT NOCH EINMAL GEHOLT. Bis
    // 25.09.2026 fragte die Abkuerzung darueber nur nach "da" — nach dem
    // Ansehen stand "verbraucht", und der naechste Aufruf holte dieselbe
    // Datei aus dem Lager neu. Die Anleitung ist inzwischen auch geloescht
    // (ChatRepository.verbraucheAnhang); das hier ist die klare Absage davor.
    if (eintrag.zustand == AnhangZustand.verbraucht) {
      throw StateError('Einmal-Ansicht $messageId ist schon angesehen');
    }

    // DERSELBE SCHALTER WIE BEIM VERSCHICKEN, und aus demselben Grund: die
    // Stuecke liegen im Zwischenlager, und das ist ein Server. Dass die
    // Ankuendigung ueber die Naehe hereinkam, aendert daran nichts — geholt
    // wird jetzt, und der Schalter gilt jetzt.
    //
    // ERST NACH DER ABKUERZUNG DARUEBER. Was schon auf dem Geraet liegt,
    // herauszugeben fasst nichts an; ein Schalter, der eine laengst geladene
    // Datei nicht mehr oeffnen liesse, verspraeche nichts, sondern naehme nur
    // etwas weg.
    if (_prefs.nurNahbereich) {
      throw const NurNahbereichException();
    }

    // VOM VORIGEN SERVER: hier gibt es die Datei nicht. Danach zu fragen hiesse
    // "gibt es nicht (mehr)", und dabei bliebe es auch nach dem Zurueckstellen.
    if (_anhangServer(contactId, messageId) case final wo?
        when wo != relayUri.toString()) {
      throw const AnhangAmAnderenServer();
    }

    // DERSELBE ABSENDER WIE OBEN — er steht am Eintrag, und alle spaeteren
    // Zustandsschreiben ([_setzeAnhang]) nehmen ihn ebenfalls von dort.
    final text = chats.rezeptText(contactId, eintrag.senderId, messageId);
    if (text == null) throw StateError('keine Anleitung zu $messageId');
    final rezept = Rezept.ausText(text);

    // ZWEIMAL ZUGLEICH GIBT ES NICHT. Das automatische Holen und ein Druck auf
    // den Knopf koennen sich ueberschneiden; der zweite wartete sonst auf
    // dieselben Bytes und liesse am Ende eine Datei uebrig, auf die nichts
    // zeigt.
    final laufend = (contactId, messageId);
    if (_holAbbruch.containsKey(laufend)) {
      throw StateError('Anhang $messageId wird schon geholt');
    }
    final abbruch = _holAbbruch[laufend] = Abbruch();

    // In den Anhangordner und NICHT in den allgemeinen Downloads-Ordner: was
    // hier liegt, gehoert zu einer Unterhaltung und verschwindet mit ihr.
    final ordner = _anhangOrdner;
    // BEIDE TEILE GESAEUBERT, obwohl payload.dart die Kennung schon prueft.
    // Der Name wurde beim Ablegen gesaeubert, die Kennung beim Empfang — aber
    // hier laufen sie zu einem PFAD zusammen, und ein Pfad ist die Stelle, an
    // der ein Fehler nicht wehtut, sondern ausbricht. Wer diese Zeile spaeter
    // mit einer Kennung aus einer anderen Quelle bedient, soll nicht darauf
    // angewiesen sein, dass zwei Dateien weiter oben jemand mitgedacht hat.
    //
    // UND SEIT 25.09.2026 NICHT MEHR AUS DER KENNUNG. "<kennung>_<name>" war
    // nur je Absender eindeutig: zwei Chats (oder zwei Mitglieder einer
    // Gruppe) mit derselben Kennung und demselben Namen landeten in DERSELBEN
    // Datei, und das Umbenennen am Ende ueberschrieb die des anderen. Jetzt
    // ein frischer Zufallsname, der nie eine vorhandene Datei trifft; der
    // angezeigte Name bleibt davon unberuehrt am Eintrag.
    try {
      // IM TRY: bei vollem Datentraeger wirft schon dieses Schreiben. Davor
      // blieb der Vermerk darueber stehen, und bis zum Neustart hiess jeder
      // weitere Versuch "wird schon geholt" (Funktionstest vom 25.12.2026).
      _setzeAnhang(eintrag, AnhangZustand.laedt);
      await ordner.create(recursive: true);
      final ziel = _freieAnhangDatei(ordner, eintrag.name);
      final fertig = await AnhangEmpfang(
        lager: _lager(),
        ersteGeduld: holGeduldFuerTest ?? const Duration(seconds: 1),
      ).hole(
        rezept,
        ziel,
        // VERSCHLUESSELT AUF DEN DATENTRAEGER, schon beim Empfang — es gibt
        // keinen Augenblick, in dem der Anhang im Klartext daliegt.
        ruheSchluessel: _ruheKopie(),
        // NICHT WEGWERFEN (seit 25.09.2026). Dieselbe Anleitung haben oft
        // mehrere: die eigenen Zweitgeraete des Absenders (Spiegel, siehe
        // [_spiegelfaehig]), meine eigenen weiteren Geraete, in einer Gruppe
        // jedes Mitglied. Wer zuerst holte, loeschte die Bloecke fuer alle
        // anderen — die sahen nur noch "weg". Das Lager raeumt nach Ablauf
        // der Marke selbst auf (blob_kehrmaschine.py); lesbar ist dort ohne
        // den Schluessel aus der Anleitung ohnehin nichts.
        danachWegwerfen: false,
        abbruch: abbruch,
        fortschritt: (s) => _anhangStand.add(AnhangFortschritt(
              messageId: messageId,
              chatId: contactId,
              fertigeBytes: s.fertigeBytes,
              gesamtBytes: s.gesamtBytes,
            )),
      );
      // INZWISCHEN GELOESCHT? Wer die Nachricht (oder den ganzen Chat)
      // wegwirft, waehrend ihr Anhang noch unterwegs ist, wirft auch ihn weg.
      // Ohne diese Zeile blieb die Datei im Ordner liegen, ohne dass
      // irgendetwas noch auf sie zeigte.
      if (_chats?.anhaenge(contactId)[messageId] == null) {
        try {
          await fertig.delete();
        } catch (_) {}
        throw const AnhangAbgebrochen();
      }
      final AnhangEintrag da;
      try {
        da = _setzeAnhang(eintrag, AnhangZustand.da, pfad: fertig.path);
      } catch (_) {
        // Kein Platz mehr fuer den Eintrag. Auf die Datei zeigt nichts, und
        // sie naehme den Platz weg, den die Datenbank braucht.
        try {
          await fertig.delete();
        } catch (_) {}
        rethrow;
      }
      // ERST JETZT geht eine beschaedigte Kopie weg ([_oderKaputt]): die neue
      // ist vollstaendig da und eingetragen.
      final alt = eintrag.pfad;
      if (alt != null && !_chats!.anhangPfade().contains(alt)) {
        await _loescheDateien([alt]);
      }
      return da;
    } on LagerLeer {
      // EIGENER ZUSTAND und nicht "gescheitert": nach vierzehn Tagen ist der
      // Block weg, und wer ihn schon geholt hat, hat ihn selbst weggeworfen.
      // "Noch einmal versuchen" waere hier eine Luege.
      _haltFest(eintrag, AnhangZustand.weg);
      rethrow;
    } on AnhangAbgebrochen {
      // ZURUECK AUF ANFANG und nicht "gescheitert": es ist nichts
      // schiefgegangen, und derselbe Knopf holt ihn wieder.
      _haltFest(eintrag, AnhangZustand.angekuendigt);
      rethrow;
    } catch (_) {
      _haltFest(eintrag, AnhangZustand.gescheitert);
      rethrow;
    } finally {
      _holAbbruch.remove(laufend);
    }
  }

  /// Ein Dateiname im Anhangordner, den es noch nicht gibt: Zufall vorneweg,
  /// der gesaeuberte Name dahinter (damit das Oeffnen die Endung kennt).
  ///
  /// Auch die Nebendatei ".teil" des Empfangs muss frei sein — ein
  /// gleichzeitiger zweiter Empfang schriebe sonst in dieselbe.
  File _freieAnhangDatei(Directory ordner, String name) {
    final sauber = AnhangEmpfang.sichererName(name);
    while (true) {
      final f = File('${ordner.path}/${_neueId()}_$sauber');
      if (!f.existsSync() && !File('${f.path}.teil').existsSync()) return f;
    }
  }

  AnhangEintrag _setzeAnhang(AnhangEintrag e, AnhangZustand z, {String? pfad}) {
    _chats!.setzeAnhangZustand(e.chatId, e.senderId, e.messageId, z, pfad: pfad);
    final neu = e.copyWith(zustand: z, pfad: pfad);
    _anhangWechsel.add(neu);
    return neu;
  }

  /// Wie [_setzeAnhang], wenn das Holen schon gescheitert ist. Wirft nicht:
  /// zaehlen soll, woran es lag, und nicht, dass sich auch das nicht mehr
  /// aufschreiben liess. Die Oberflaeche erfaehrt es trotzdem.
  void _haltFest(AnhangEintrag e, AnhangZustand z) {
    if (_chats == null) return;
    try {
      _setzeAnhang(e, z);
    } catch (_) {
      _anhangWechsel.add(e.copyWith(zustand: z));
    }
  }

  /// Die erste Pause nach einem Abriss beim Holen, kuerzer nur im Test: alle
  /// Versuche zusammen warten sonst eine Minute.
  @visibleForTesting
  Duration? holGeduldFuerTest;

  LagerClient _lager() => _lagerClient ??= neuesLager(lagerUri);

  /// Der geholte Anhang zu [messageId] und seine Datei. Wirft, wenn es ihn
  /// (so) nicht gibt.
  (AnhangEintrag, File) _geholterAnhang(String contactId, String messageId) {
    _fordereChat(contactId);
    // Ueber die Nachrichtenkennung, wie in [holeAnhang] — auch gespiegelte
    // und eigene Anhaenge.
    final e = _chats!.anhaenge(contactId)[messageId];
    final pfad = e?.pfad;
    if (e == null || pfad == null || e.zustand != AnhangZustand.da) {
      throw StateError('kein geholter Anhang zu $messageId');
    }
    return (e, File(pfad));
  }

  /// Wie [_geholterAnhang], und die Datei muss auch wirklich da sein.
  ///
  /// FEHLT SIE, wird der Zustand berichtigt, statt bei jedem Tippen dasselbe
  /// zu scheitern (Emulatorlauf 25.09.2026: ein eigener Anhang aus 1.7 zeigte
  /// "Oeffnen" und dann "liess sich nicht entschluesseln" — die Datei gab es
  /// nie dauerhaft). Empfangenes kann neu geholt werden, Eigenes nicht.
  Future<(AnhangEintrag, File)> _vorhandenerAnhang(String contactId, String messageId) async {
    final (eintrag, quelle) = _geholterAnhang(contactId, messageId);
    if (await quelle.exists()) {
      // NICHT AN DER ERKENNUNG DES FORMATS VORBEI: fehlt auch der Kopf, gaelte
      // der Rest als Klartextdatei von frueher und ginge ohne ein Wort an das
      // andere Programm. Bei Empfangenem steht die genaue Groesse in der
      // Anleitung, und mit einer anderen kam es nie an ([Rezept.ausText]).
      if (eintrag.senderId != myId &&
          await RuheDatei.klarGroesse(quelle) != eintrag.groesse) {
        _oderKaputt(eintrag, const RuheDateiKaputt('die Groesse stimmt nicht'),
            StackTrace.current);
      }
      return (eintrag, quelle);
    }
    if (BrowserDateisystem.aktiv?.klemmt ?? false) throw const AnhangSpeicherKlemmt();
    _setzeAnhang(eintrag, _neuHolbar(eintrag) ? AnhangZustand.angekuendigt : AnhangZustand.weg);
    throw const AnhangFehltException();
  }

  bool _neuHolbar(AnhangEintrag e) =>
      e.senderId != myId && _chats!.rezeptText(e.chatId, e.senderId, e.messageId) != null;

  /// Reicht einen Fehler beim Lesen von [e] weiter und macht den Anhang
  /// vorher wieder holbar, wenn seine Kopie beschaedigt ist, wie bei einer
  /// fehlenden Datei. Sonst blieb es fuer immer bei "liess sich nicht
  /// entschluesseln" (Funktionstest vom 25.12.2026).
  ///
  /// DIE KAPUTTE KOPIE BLEIBT LIEGEN, bis [holeAnhang] eine neue hat. EIGENES
  /// bleibt, wie es ist: es laesst sich nicht neu holen, und "weg" naehme ihm
  /// nur die Knoepfe.
  Never _oderKaputt(AnhangEintrag e, Object fehler, StackTrace spur) {
    if (fehler is RuheDateiKaputt && _chats != null && _neuHolbar(e)) {
      // Inzwischen neu geholt oder gerade dabei? Dann gilt das.
      final jetzt = _chats!.anhaenge(e.chatId)[e.messageId];
      if (jetzt?.zustand == AnhangZustand.da && jetzt?.pfad == e.pfad) {
        _setzeAnhang(e, AnhangZustand.angekuendigt);
      }
    }
    Error.throwWithStackTrace(fehler, spur);
  }

  @override
  Future<File> entschluesselterAnhang(String contactId, String messageId) async {
    final (eintrag, quelle) = await _vorhandenerAnhang(contactId, messageId);
    // NICHT IM ABLAGEFORMAT: eine alte Klartextdatei, die die Umstellung noch
    // nicht erreicht hat, oder die Quelldatei eines eigenen Anhangs ueber
    // 50 MB (davon gibt es keine eigene Kopie, siehe [sendeAnhang]). Beide
    // liegen schon im Klartext da; eine zweite Kopie davon waere nur eine
    // weitere Stelle, an der er liegt. [gibAnhangFrei] laesst sie in Ruhe.
    if (!await RuheDatei.istVerschluesselt(quelle)) {
      if (!await quelle.exists()) throw StateError('die Datei zu $messageId fehlt');
      return quelle;
    }
    final wurzel = _ruheKopie();
    final lauf = _ruheLauf;
    final ordner = _klarOrdner;
    await ordner.create(recursive: true);
    // Zufall vorneweg (niemand soll den Namen erraten, niemand zwei Kopien
    // verwechseln), der gesaeuberte Name dahinter — die App, die oeffnet,
    // erkennt die Art oft nur an der Endung.
    final ziel = File('${ordner.path}/${_neueId()}_${AnhangEmpfang.sichererName(eintrag.name)}');
    _klarDateien[ziel.path] = quelle.path;
    try {
      await RuheDatei.entschluessleDatei(quelle, ziel, wurzel);
    } catch (e, spur) {
      _klarDateien.remove(ziel.path);
      _oderKaputt(eintrag, e, spur);
    } finally {
      wurzel.fillRange(0, wurzel.length, 0);
    }
    // WAEHREND DES ENTSCHLUESSELNS GESPERRT: das Aufraeumen beim Sperren lief
    // schon, diese Datei kam danach. Sie darf nicht herausgehen.
    if (lauf != _ruheLauf) {
      _klarDateien.remove(ziel.path);
      try {
        await ziel.delete();
      } catch (_) {}
      throw const NotInitializedException();
    }
    return ziel;
  }

  @override
  Stream<Uint8List> anhangStuecke(String contactId, String messageId) async* {
    final (eintrag, quelle) = await _vorhandenerAnhang(contactId, messageId);
    try {
      // Nicht yield*: das reichte den Fehler am catch vorbei weiter.
      await for (final s in _klartextStuecke(quelle)) {
        yield s;
      }
    } catch (e, spur) {
      _oderKaputt(eintrag, e, spur);
    }
  }

  /// Der Klartext von [quelle]. Bricht ab, sobald BitDM gesperrt wird.
  Stream<Uint8List> _klartextStuecke(File quelle) async* {
    if (!await RuheDatei.istVerschluesselt(quelle)) {
      yield* quelle.openRead().map(Uint8List.fromList);
      return;
    }
    final wurzel = _ruheKopie();
    final lauf = _ruheLauf;
    try {
      await for (final s in RuheDatei.lies(quelle, wurzel)) {
        if (lauf != _ruheLauf) throw const NotInitializedException();
        yield s;
      }
    } finally {
      wurzel.fillRange(0, wurzel.length, 0);
    }
  }

  @override
  Future<Uint8List> anhangInhalt(String contactId, String messageId,
      {int grenze = 20 * 1024 * 1024}) async {
    final (eintrag, quelle) = await _vorhandenerAnhang(contactId, messageId);
    try {
      return await _liesAnhang(quelle, grenze: grenze);
    } catch (e, spur) {
      _oderKaputt(eintrag, e, spur);
    }
  }

  @override
  Future<void> gibAnhangFrei(File datei) async {
    // NUR, WAS VON HIER AUSGEGEBEN WURDE. Ein Pfad aus [entschluesselterAnhang]
    // kann auch die Quelldatei selbst sein (siehe dort) — die zu loeschen
    // hiesse, den Anhang zu loeschen.
    if (_klarDateien.remove(datei.path) == null) return;
    try {
      if (await datei.exists()) await datei.delete();
    } catch (_) {
      // Am Rechner: noch von einer anderen App geoeffnet. Das naechste
      // Aufraeumen ([_raeumeKlartextAuf]) nimmt sie mit.
    }
  }

  Timer? _geraeuschTakt;

  /// Der naechste Tarnrahmen — in einem zufaelligen Abstand mit einem Mittel
  /// von 45 Sekunden (Exponentialverteilung: ohne erkennbaren Takt), solange
  /// verbunden und eingeschaltet.
  void _planeGeraeusch() {
    _geraeuschTakt?.cancel();
    _geraeuschTakt = null;
    if (!_prefs.tarnverkehr || _conn != ConnectionState.online) return;
    final u = 1 - _zufall.nextDouble();
    final ms = (-log(u) * 45000).clamp(4000, 180000).round();
    _geraeuschTakt = Timer(Duration(milliseconds: ms), () {
      if (_conn != ConnectionState.online) return;
      _relay?.sendeGeraeusch();
      _planeGeraeusch();
    });
  }

  /// Stellt den Weg aller Verbindungen nach der Einstellung "Tor".
  void _setzeNetzweg() {
    Netzweg.proxy = _torAn ? SocksZiel('127.0.0.1', _prefs.torPort) : null;
    // DER ONION-DIENST ZEIGT DAS ZERTIFIKAT DES RELAYS (seit 25.09.2026):
    // derselbe Server unter zweiter Adresse (siehe [relayUriTor]). Geprueft
    // wird deshalb gegen relayUri.host — ein falscher SOCKS-Proxy auf
    // 127.0.0.1 bekommt kein gueltiges Zertifikat fuer relay.bitdm.net hin.
    final tor = relayUriTor;
    if (tor != null && tor.scheme == 'https' && tor.host != relayUri.host) {
      Netzweg.zertifikatsName[tor.host] = relayUri.host;
    }
    // Der Lager-Client haelt seinen HttpClient; er muss neu entstehen.
    _lagerClient = null;
  }

  /// Siehe [lagerZu].
  static Uri lagerAdresse(Uri relay) => lagerZu(relay);

  // ══════════════════════════════════════════════════════════ Einstellungen

  @override
  Future<AppPreferences> getPreferences() async {
    if (_chats == null) throw const NotInitializedException();
    return _prefs;
  }

  @override
  Future<void> setContactPresence(String contactId, bool zeigen) async {
    // `_fordereKontakt` wirft UnknownContactException und prueft zugleich, ob
    // ueberhaupt schon initialisiert wurde — derselbe Weg wie ueberall sonst
    // in dieser Datei.
    final kontakt = _fordereKontakt(contactId);
    if (kontakt.zeigtAnwesenheit == zeigen) return;
    _chats!.speichereKontakt(kontakt.copyWith(zeigtAnwesenheit: zeigen));

    // SOFORT WIRKSAM, nicht beim naechsten Start. Wer die Anwesenheit
    // abschaltet, will nicht mehr gesehen werden — und ein Leuchtfeuer, das
    // danach noch eine Viertelstunde weiterlaeuft, waere genau das, was er
    // gerade abgestellt hat.
    await _richteNaheEin();

    // KEIN ContactEvent. Der Strom traegt Anfragen, Zusagen, Absagen und
    // Entfernungen — Dinge, die von der GEGENSTELLE kommen. Eine eigene
    // Einstellung dort einzuwerfen hiesse, jeder Zuhoerer muesste kuenftig
    // unterscheiden, ob gerade jemand geantwortet hat oder ob man selbst
    // einen Schalter umgelegt hat. Die Oberflaeche weiss es ohnehin: sie hat
    // den Schalter umgelegt.
  }

  /// Mit [verbinden] false wird ein geaenderter Tor-Schalter nur gespeichert
  /// und der Weg gestellt — fuer den Augenblick VOR der ersten Verbindung
  /// (AppState.torBeimStart): die baut der Aufrufer gleich selbst auf, und
  /// hier auf sie zu warten hielte "Identitaet erstellen" an.
  @override
  Future<void> setPreferences(AppPreferences prefs, {bool verbinden = true}) async {
    if (_chats == null) throw const NotInitializedException();
    final vorher = _prefs.nurNahbereich;
    final vorherFunk = _prefs.naheAn;
    final vorherWeiter = _prefs.weiterreichen;
    final vorherTor = (_prefs.tor, _prefs.torPort);
    _prefs = prefs;
    _chats!.speichereEinstellungen(prefs);
    _planeGeraeusch();

    // TOR SOFORT: die offene Verbindung laeuft noch auf dem alten Weg. Neu
    // verbinden, damit ab jetzt nichts mehr an Tor vorbei geht.
    if ((prefs.tor, prefs.torPort) != vorherTor) {
      _setzeNetzweg();
      if (verbinden && !prefs.nurNahbereich) {
        await disconnect();
        await connect();
      }
    }

    // Nur beim WECHSEL. Ohne den Vergleich riefe jedes Speichern der
    // Einstellungen — auch das der Lesebestaetigungen — ein vollstaendiges
    // Neuaufsetzen hervor, und wer gerade in Reichweite ist, waere danach
    // wieder unbekannt.
    //
    // UND `await`, NICHT `unawaited`. Am 28.07.2026 habe ich das umgestellt,
    // weil eine Einstellung nicht an ihrer Folge haengen sollte — der Gedanke
    // stimmt, der Anlass war erfunden. Der Fehler, den es beheben sollte, gab
    // es nicht (`_setzeNaheAuf` faengt selbst ab), die Mutationsprobe zeigte
    // es, und der Umbau nahm dem Test "NIEMALS EIN SERVER" seine Wirkung: der
    // haelt den Kern genau hier fest, um zu messen, dass kein Buendel geholt
    // wird, WAEHREND ein Relay noch antworten wuerde.
    if (prefs.naheAn != vorherFunk ||
        (prefs.naheAn && prefs.weiterreichen != vorherWeiter)) {
      await _richteNaheEin();
    }
    // AUS HEISST LEER: was dieses Handy fuer andere trug, wird geloescht. Erst
    // nach dem Umbau darueber, solange er lief, schrieb noch jemand hinein.
    if (vorherWeiter && !prefs.weiterreichen) {
      _rucksack = null;
      if (_db case final db?) DatenbankRucksack.verwirf(db);
    }
    // Eine geaenderte Lebensdauer wirkt NUR auf Neues. Bestehende Nachrichten
    // behalten ihren Verfall — sonst wuerde Ausschalten Geglaubt-Geloeschtes
    // wieder auftauchen lassen und Einschalten stillschweigend Verlauf
    // vernichten.

    // SOFORT, NICHT BEIM NAECHSTEN START. Wer den Schalter umlegt, erwartet,
    // dass ab jetzt nichts mehr rausgeht — nicht ab dem naechsten Mal, wenn
    // er die App oeffnet. Eine offene Verbindung stehen zu lassen waere genau
    // die Sorte Halbwahrheit, gegen die dieser Schalter gebaut ist.
    if (prefs.nurNahbereich && !vorher) {
      await disconnect();
    } else if (!prefs.nurNahbereich && vorher) {
      await connect();
    }
  }

  @override
  Future<int> purgeExpiredMessages() async {
    if (_chats == null) return 0;
    final weg = _chats!.loescheAbgelaufene();
    await _loescheDateien(weg.dateien);
    return weg.nachrichten;
  }

  /// Loescht die lokalen Dateien verschwundener Anhaenge.
  ///
  /// OHNE DAS WAERE DIE VERFALLSFRIST EINE HALBWAHRHEIT: die Nachricht
  /// verschwaende aus der Unterhaltung, und die zwei Gigabyte laegen weiter im
  /// Speicher des Telefons. Wer glaubt, seine Nachrichten verschwinden,
  /// schreibt Dinge, die er sonst nicht schriebe.
  ///
  /// Fehler werden verschluckt: die Zeile in der Datenbank ist schon weg, und
  /// ein Datei-Fehler darf den Aufraeumlauf nicht anhalten.
  Future<void> _loescheDateien(List<String> pfade) async {
    // DIE KLARTEXTKOPIEN GEHEN MIT: eine verfallene oder geloeschte
    // Nachricht, deren entschluesselte Kopie bis zum naechsten Sperren
    // liegenbliebe, waere nicht verschwunden.
    final quellen = pfade.toSet();
    final kopien = [
      for (final e in _klarDateien.entries)
        if (quellen.contains(e.value)) e.key
    ];
    for (final k in kopien) {
      _klarDateien.remove(k);
    }
    for (final p in [...pfade, ...kopien]) {
      try {
        final f = File(p);
        if (await f.exists()) await f.delete();
      } catch (_) {
        // absichtlich still
      }
    }
  }

  /// Wann die naechste Nachricht verfaellt — fuer einen Wecker statt Pollen.
  DateTime? get naechsterVerfall => _chats?.naechsterVerfall();

  @override
  Future<void> markRead(String contactId) async {
    _fordereChat(contactId);
    // WAS NEU IST, WIRD BEIM NAMEN GENANNT, nicht nur die neueste (seit
    // 22.12.2026). Die Gegenseite hebt eine fruehere Nachricht nur noch dann
    // auf "gelesen", wenn sie zugestellt ist — und die Zustellquittung wartet
    // ihre eigene Zufallszeit ab, kann also NACH dieser hier ankommen. Apps
    // bis 2.2.0 lesen jede Kennung als "bis hierher", das passt auch.
    final genannt = _chats?.zuBestaetigen(contactId) ?? const <String>[];
    // ZUERST DIE EIGENE ZAHL, unabhaengig vom Schalter darunter: ob die
    // Gegenseite eine Lesebestaetigung bekommt, ist eine andere Frage als die,
    // ob hier noch ein Zaehler stehen soll.
    //
    // UND DIE DER ANDEREN GERAETE: bis 22.12.2026 zaehlten sie jede Nachricht
    // weiter als neu, die man hier laengst gelesen hatte. Davor gefragt, denn
    // danach ist nichts mehr ungelesen.
    _merkeGelesenFuerEigene(contactId);
    _chats?.merkeGelesen(contactId);

    // Der Schalter steuert jetzt wirklich etwas. Vorher wurde IMMER
    // quittiert, egal was in den Einstellungen stand.
    //
    // Aus heisst: die Gegenstelle sieht "zugestellt", aber nie "gelesen" —
    // und kann nicht unterscheiden, ob es abgeschaltet ist oder nur noch
    // niemand hingesehen hat. Genau darum geht es.
    if (!_prefs.readReceipts || contactId == myId || _istGruppe(contactId)) {
      return;
    }

    // Auch "gelesen" ist ein Lebenszeichen, siehe [_quittiereEingang].
    //
    // UND AN JEMANDEN, DEN MAN NEBENAN BLOCKIERT HAT, geht keines mehr: sein
    // Chat steht hier noch, und Oeffnen ist erlaubt.
    if (genannt.isEmpty ||
        _chats?.kontakt(contactId)?.state == ContactState.incomingPending ||
        (_chats?.istBlockiert(contactId) ?? false)) {
      return;
    }
    // Verzoegert wie die Zustellquittung — siehe [quittungsVerzug]. Beim
    // Lesen verraet der Zeitpunkt, wann jemand die App offen hat.
    unawaited(Future<void>.delayed(quittungsVerzug()).then((_) async {
      if (_chats == null) return;
      await _versucheZuSenden(
          contactId,
          Payload.control(PayloadKind.readReceipt, _neueId(), DateTime.now().toUtc(),
              refs: genannt));
    }));
  }

  /// Verschickt und meldet Fehler ueber den Status, nicht als Ausnahme.
  ///
  /// [vorlaeufig]: eine Nachricht, die schon ueber die Naehe hinausging und
  /// jetzt zur Sicherheit ueber den Relay nachgereicht wird (siehe
  /// `ChatRepository.unversandt`). Sie steht schon auf "gesendet"; scheitert
  /// der Nachtrag, faellt sie in der Anzeige NICHT auf "wird gesendet" zurueck.
  Future<void> _versucheZuSenden(String an, Payload p,
      {String? eigeneNachricht,
      bool schonBeimRelay = false,
      bool schonInDerNaehe = false,
      bool vorlaeufig = false}) {
    Future<void> versuch() => _versucheZuSendenJetzt(an, p,
        eigeneNachricht: eigeneNachricht,
        schonBeimRelay: schonBeimRelay,
        schonInDerNaehe: schonInDerNaehe,
        vorlaeufig: vorlaeufig);
    return eigeneNachricht == null
        ? versuch()
        : _einAnlaufZurZeit('n:$an:$eigeneNachricht', versuch);
  }

  /// EIN LIBSIGNAL-VORGANG ZUR ZEIT: Sitzungsaufbau, Entschluesseln und
  /// Verschluesseln laufen nacheinander, nie verschraenkt.
  ///
  /// libsignal liest einen Sitzungsdatensatz ueber den Speicher, rechnet in
  /// Rust und schreibt ihn zurueck. Laufen zwei Vorgaenge fuer dieselbe
  /// Adresse gleichzeitig, schreibt der langsamere ueber den schnelleren
  /// hinweg, und ein Sitzungsstand ist weg. Signal selbst reiht deshalb jeden
  /// Zugriff je Adresse ein. Mit der Dart-Nachbildung war das Fenster winzig;
  /// mit der Rust-Anbindung (seit 2.0.0) ist es breit genug. Gefunden am
  /// 17.10.2026: Fuegen sich zwei gleichzeitig hinzu, baut jeder eine Sitzung
  /// auf, waehrend die Anfrage des anderen hereinkommt — danach scheiterte
  /// jede Nachricht der einen Richtung mit "decryption failed"
  /// (real_core_test "GEGENSEITIG HINZUGEFUEGT").
  ///
  /// DIE SCHNAPPSCHUESSE GEHOEREN MIT HINEIN. [BitdmSignalStore.stelleWiederHer]
  /// setzt den GANZEN Speicher zurueck. Liefe dazwischen ein Verschluesseln,
  /// drehte ein gescheiterter Sitzungsaufbau dessen Ratchet zurueck, und die
  /// naechste Nachricht benutzte denselben Nachrichtenschluessel noch einmal.
  ///
  /// AUCH DAS NACHFUELLEN der Prekeys ([_fuelleVorratAuf]) und das Loeschen
  /// von Sitzungen nach einer neuen Geraeteliste laufen hier.
  ///
  /// Die Abschnitte enthalten keine Netzwege, nur Speicher und Rust: die
  /// Sperre haelt Millisekunden. Kein Abschnitt ruft einen anderen auf.
  Future<T> _signalExklusiv<T>(Future<T> Function() vorgang) {
    final ergebnis = _signalLauf.then((_) => vorgang());
    _signalLauf = ergebnis.then<void>((_) {}, onError: (Object _) {});
    return ergebnis;
  }

  /// Belegt die Sperre von aussen, damit ein Test die Reihenfolge bestimmt.
  @visibleForTesting
  Future<T> signalExklusivFuerTest<T>(Future<T> Function() vorgang) =>
      _signalExklusiv(vorgang);

  /// EIN SENDEVERSUCH JE NACHRICHT ZUR ZEIT.
  ///
  /// Der erste Versand laeuft unabgewartet (`sendMessage`), und bis zu seinem
  /// Ende steht die Nachricht auf "sending". Kam in diesem Fenster jemand in
  /// Reichweite oder stand die Verbindung wieder, las der Nachversand dieselbe
  /// Nachricht aus der Liste und schickte sie ein zweites Mal: zwei
  /// Verschluesselungen desselben Textes. Gegen sich selbst war der
  /// Nachversand schon geschuetzt ([_nachversandLauf]), gegen den ersten
  /// Versand nicht. Mit der offiziellen libsignal (seit 2.0.0) ist das Fenster
  /// breiter geworden; gefunden im Gesamtlauf vom 16.10.2026.
  ///
  /// Wer uebersprungen wird, geht nicht verloren: endet der laufende Versuch,
  /// stoesst er den Nachversand noch einmal an. Ging die Nachricht hinaus,
  /// findet der nichts mehr; blieb sie liegen, holt er sie.
  Future<void> _einAnlaufZurZeit(
      String schluessel, Future<void> Function() versuch) async {
    if (!_imVersand.add(schluessel)) {
      _uebersprungen.add(schluessel);
      return;
    }
    try {
      await versuch();
    } finally {
      _imVersand.remove(schluessel);
      if (_uebersprungen.remove(schluessel)) _stosseNachversandAn();
    }
  }

  Future<void> _versucheZuSendenJetzt(String an, Payload p,
      {String? eigeneNachricht,
      bool schonBeimRelay = false,
      bool schonInDerNaehe = false,
      bool vorlaeufig = false}) async {
    // NOTIZEN: es gibt keinen Empfaenger. "Gesendet" heisst hier "gespeichert",
    // und hinaus geht nur ein Spiegel an die eigenen anderen Geraete. Ohne
    // diesen Zweig schickte der Kern die Notiz roh an die eigenen Geraete —
    // die verwerfen alles von der eigenen Adresse, was kein Spiegel ist —, und
    // die Nachricht stuende fuer immer auf "sending".
    if (an == myId) {
      final store = _store;
      if (eigeneNachricht != null) {
        _chats?.setzeStatus(an, myId, eigeneNachricht, MessageStatus.sent);
        _meldeStatus(MessageStatusUpdate(
            messageId: eigeneNachricht,
            chatId: an,
            status: MessageStatus.sent,
            at: DateTime.now().toUtc()));
      }
      if (store != null) {
        await _spiegleNotiz(store, p, nachricht: eigeneNachricht);
      }
      return;
    }
    final spur = _Spur();
    var vermerkt = false;
    // Sicher nichts hinausgegangen: dann darf man sie weiter loeschen und
    // verschieben ([_geplanteNochHier]).
    void nichtsHinaus() {
      if (vermerkt && !spur.vielleichtHinaus) {
        _vermerkeVersuch(an, eigeneNachricht!, false);
      }
    }

    try {
      if (eigeneNachricht != null &&
          _chats?.nachricht(an, myId, eigeneNachricht)?.geplantFuer != null) {
        vermerkt = _vermerkeVersuch(an, eigeneNachricht, true);
      }
      final bescheid = _istGruppe(an)
          ? await _sendeAnGruppe(an, p, nachricht: eigeneNachricht, spur: spur)
          : await _sendePayload(an, p,
              schonBeimRelay: schonBeimRelay,
              schonInDerNaehe: schonInDerNaehe,
              nachricht: eigeneNachricht,
              spur: spur);
      if (bescheid.weg == Weg.liegt) {
        nichtsHinaus();
        // DER VERMERK GEHOERT AUF DIE PLATTE, BEVOR IRGENDETWAS ANDERES
        // PASSIERT. Er ist das Einzige, was Regel 2 ueber diesen Versuch
        // hinaus traegt: die Wegwahl lebt nur einen Versand lang, der naechste
        // Anlauf baut eine frische und waehlte ohne ihn wieder frei.
        //
        // Bei einer, die draussen ist, steht er weiter unten — dort zaehlt
        // nicht der Weg, sondern der Zeitpunkt.
        if (eigeneNachricht != null && bescheid.beimRelay && !schonBeimRelay) {
          _chats?.merkeBeimRelay(an, myId, eigeneNachricht);
          _wartetAufQuittung();
        }
        // Und dasselbe fuer den anderen Weg. Symmetrisch, weil beide Wege
        // mehrdeutig scheitern koennen — die Naehe genauso wie der Relay: das
        // letzte Haeppchen kann bestaetigt drueben liegen, waehrend hier die
        // Verbindung schon weg ist.
        if (eigeneNachricht != null && bescheid.inDerNaehe && !schonInDerNaehe) {
          _chats?.merkeInDerNaehe(an, myId, eigeneNachricht);
        }
        if (!vorlaeufig) _bleibtLiegen(an, eigeneNachricht);
        return;
      }
      if (p.kind == PayloadKind.contactRequest) {
        _chats?.merkeAnfrageUngesendet(an, false);
        _schreibPause = schreibPause;
      }
      if (eigeneNachricht != null) {
        // DAS ZEICHEN ENTSTEHT HIER und nirgends sonst: erst jetzt steht fest,
        // welchen Weg genau diese Nachricht genommen hat. Beim Anlegen war es
        // noch offen, und die Wegwahl kennt die Nachricht nicht.
        //
        // NUR UEBER DIE NAEHE heisst seit 25.09.2026 auch: VORLAEUFIG. Bis die
        // Quittung kommt, bleibt sie in der Liste des Nachversands und geht
        // zusaetzlich ueber den Relay, sobald er da ist — ein nachgemachtes
        // Leuchtfeuer soll sie nicht verschlucken koennen. Geht sie ueber den
        // Relay, faellt das Zeichen wieder (ueberNaehe: false), und sie ist
        // aus der Liste.
        _chats!.setzeStatus(an, myId, eigeneNachricht, MessageStatus.sent,
            ueberNaehe: bescheid.weg == Weg.naehe);
        _schreibPause = schreibPause;
        // AB JETZT LAEUFT DIE FRIST BEIM RELAY ([Message.nichtAngekommen]).
        if (bescheid.weg == Weg.relay) {
          _chats!.merkeBeimRelay(an, myId, eigeneNachricht);
          _wartetAufQuittung();
        }
        // DEN STAND AUS DER ABLAGE MELDEN, nicht blind "gesendet": die
        // Ablage geht nur vorwaerts, und bei einem Nachtrag kann die
        // Quittung laengst da sein.
        _meldeStatus(MessageStatusUpdate(
            messageId: eigeneNachricht,
            chatId: an,
            status: _chats?.nachricht(an, myId, eigeneNachricht)?.status ??
                MessageStatus.sent,
            at: DateTime.now().toUtc()));
      }
    } on _KeinMitgliedMehr {
      // Nicht mehr in der Gruppe: diese Nachricht bekommt niemand mehr. Das
      // ist kein Liegenbleiben, sondern ein Abbruch — "gescheitert", und der
      // Nachversand fasst sie nicht mehr an.
      if (eigeneNachricht != null) {
        _chats?.setzeStatus(an, myId, eigeneNachricht, MessageStatus.failed);
        _meldeStatus(MessageStatusUpdate(
            messageId: eigeneNachricht,
            chatId: an,
            status: MessageStatus.failed,
            at: DateTime.now().toUtc()));
      }
    } catch (e) {
      _schreibenScheiterte(e);
      try {
        nichtsHinaus();
      } on Object {
        // Dann bleibt der Vermerk, und es heisst "vielleicht unterwegs".
      }
      if (!vorlaeufig) _bleibtLiegen(an, eigeneNachricht);
    }
  }

  /// Schickt eine eigene Nachricht noch einmal, die nie ankam
  /// ([Message.nichtAngekommen]). Rueckgabe: ob sie jetzt wieder unterwegs ist.
  ///
  /// KEINE ANHAENGE: deren Stuecke hat das Lager nach denselben vierzehn Tagen
  /// geloescht, die Anleitung ginge ins Leere. Sie gehen neu hinaus (app_state
  /// `nochmalSenden`). In einer Gruppe bekommt sie nur, wer sie nicht schon
  /// quittiert hat ([_sendeAnGruppe]).
  Future<bool> sendeNochmal(String chat, String messageId) async {
    final chats = _chats;
    if (chats == null) return false;
    final m = chats.nachricht(chat, myId, messageId);
    if (m == null || m.kind == MessageKind.anhang) return false;
    if (!chats.setzeNochmal(chat, myId, messageId)) return false;
    if (m.geplantFuer != null) _vermerkeVersuch(chat, messageId, true);
    _bleibtLiegen(chat, messageId);
    _stosseNachversandAn();
    return true;
  }

  /// Nichts ging raus — die Nachricht bleibt liegen.
  ///
  /// BEWUSST NICHT auf failed setzen: `sending` ist der Zustand, den
  /// _sendeUnversandtes wieder aufgreift. Wer hier failed schriebe, muesste den
  /// Nutzer bitten, von Hand zu wiederholen — obwohl die App es beim naechsten
  /// Verbinden selbst kann. Das ist Regel 4 aus wegwahl.dart, und sie gilt
  /// gleich, ob die Wegwahl `liegt` gesagt hat oder unterwegs etwas geworfen
  /// hat.
  void _bleibtLiegen(String an, String? eigeneNachricht) {
    if (eigeneNachricht == null) return;
    _meldeStatus(MessageStatusUpdate(
        messageId: eigeneNachricht,
        chatId: an,
        status: MessageStatus.sending,
        at: DateTime.now().toUtc()));
  }

  /// Verschluesselt und gibt die Nachricht der Wegwahl.
  ///
  /// ═══════════════ WARUM DAS BUENDEL VOR DER WEGWAHL GEHOLT WIRD, UND MUSS
  ///
  /// Verschluesseln geht nur mit einer Sitzung, und die erste Sitzung mit
  /// jemandem entsteht aus seinem Prekey-Buendel. Das Buendel liegt beim
  /// Relay. Beides zusammen heisst: die Reihenfolge ist nicht frei waehlbar —
  /// erst Sitzung, dann Chiffretext, dann die Frage, worueber er hinausgeht.
  /// Der Weg kann also nicht entscheiden, ob ein Buendel geholt wird; das
  /// Buendel ist da schon geholt.
  ///
  /// DIE FALLE DABEI: mit "nur in der Naehe" ginge fuer die allererste
  /// Nachricht an einen neuen Kontakt trotzdem eine Anfrage an den Server —
  /// hinter dem Ruecken eines Schalters, der genau das ausschliesst.
  ///
  /// DIE LOESUNG IST DER ZWEIG UNTEN, und er fragt keinen Server: gibt es
  /// keine Sitzung und darf kein Server gefragt werden, geht eine
  /// Buendelanfrage UEBER FUNK hinaus (`Nahtyp.buendelAnfrage`), falls die
  /// Gegenseite in Reichweite ist, und die Nachricht bleibt liegen. Nicht
  /// "gescheitert" — kommt das Buendel zurueck ([_nimmBuendelUeberFunk]),
  /// geht sie beim naechsten Anlauf hinaus, sonst sobald der Schalter wieder
  /// aus ist. In Reichweite erkennt der Funk aber nur, wer einen schon als
  /// Kontakt hat; und die Kontaktanfrage selbst schickt nur connect() nach
  /// ([_wiederholeKontaktanfragen]).
  ///
  /// Wer schon einmal miteinander geschrieben hat, merkt davon nichts: die
  /// Sitzung steht, und ab da braucht kein Weg mehr einen Server.
  ///
  /// ═══════════════════════════ UND WARUM ES HIER EINE SCHLEIFE GEWORDEN IST
  ///
  /// Eine Signal-Sitzung ist eine Hashkette: jedes `encrypt` rueckt die
  /// Sendekette weiter, jedes `decrypt` wirft den benutzten Kettenschluessel
  /// weg. Zwei Geraete, die dieselbe Sitzung weiterrasten, senden zwei
  /// verschiedene Klartexte mit DEMSELBEN Zaehler — die Gegenstelle
  /// entschluesselt einen davon und kann den anderen nie wieder ableiten.
  /// Zusammenfuehren gibt es nicht; eine Hashkette hat genau eine gueltige
  /// Zukunft.
  ///
  /// Daraus folgt zwingend: eine Sitzung je GERAETEPAAR, und der Absender
  /// verschluesselt an JEDES Empfaengergeraet einzeln. Nicht als Vorsicht,
  /// sondern weil die Alternative stiller, dauerhafter Nachrichtenverlust ist.
  ///
  /// GENAU EINE STELLE, und das ist der Grund, warum sie hier steht und nicht
  /// in `sendMessage`: alle Versandwege laufen hier durch — Text, Anhang,
  /// Lesequittung, Empfangsquittung, Kontaktzusage und -absage. Deshalb liegt
  /// auch der Spiegel an die eigenen Geraete hier.
  Future<Wegbescheid> _sendePayload(
    String an,
    Payload p, {
    bool schonBeimRelay = false,
    bool schonInDerNaehe = false,
    bool spiegeln = true,
    // Was welches Geraet schon hat und was nicht. Wer es wissen muss, gibt
    // einen eigenen Zettel mit; sonst gilt er nur fuer diesen Versand.
    _Geraetestand? stand,
    // Die Kennung einer Nachricht aus dem eigenen Verlauf und ihre
    // Unterhaltung. Nur damit laesst sich einem einzelnen Geraet spaeter
    // etwas nachreichen ([Nachzuegler]).
    String? nachricht,
    String? chat,
    _Spur? spur,
  }) async {
    stand ??= _Geraetestand();
    final store = _store;
    if (store == null) throw const NotInitializedException();

    // GAR NICHT ERST VERSCHLUESSELN: hinaus ginge es ohnehin nicht
    // ([SpeicherVoll]), und jeder Versuch kostete einen Kettenschluessel.
    if (speicherKlemmt) {
      return const Wegbescheid(Weg.liegt, 'der eigene Speicher ist voll');
    }

    // DIE LISTE DES EMPFAENGERS IST VERALTET (docs/GERAETEABMELDUNG.md §12.3):
    // ein Stempel hat eine neuere Fassung angekuendigt. Erst nachsehen, ob
    // der Relay sie inzwischen hat — sonst ginge diese Nachricht nur an die
    // Geraete, die die Ankuendigung gestempelt haben, obwohl die Liste eine
    // Antwort entfernt laege. NICHT, wenn die Geraetepruefung unten ohnehin
    // faellig ist: die holt die Liste mit, und jeder Abruf kostet eine Marke
    // der Herkunftsbremse des Relays.
    final frischtAuf =
        an != myId && !_prefs.nurNahbereich && _geraeteFaellig(an);
    if (_listeVeraltet(an) &&
        (!frischtAuf || _bekannteGeraete(store, an).isEmpty)) {
      await _holeListeNach(an);
    }
    if (!identical(_store, store)) throw const NotInitializedException();

    var ziele = _bekannteGeraete(store, an);

    // NICHT AN DIESEM SERVER: gar nicht erst verschluesseln. Jeder Umschlag,
    // den er mit "Zieladresse unbekannt" abweist, kostet einen Schluessel der
    // Sitzung, und wer seinen Server wechselt, wartet auf manchen wochenlang.
    // Nachgefragt wird ohne Umschlag ([_frageFehlendeNach]).
    if (ziele.isNotEmpty && _fehltHier(an, p.kind)) return _nichtHier(an);

    if (ziele.isEmpty && _listeVeraltet(an)) {
      // Ohne Buendelabruf: der braechte nur Geraete, an die jetzt ohnehin
      // nichts geht, und kostete jedes Mal ihre Einmalschluessel.
      return const Wegbescheid(Weg.liegt,
          'die Geraeteliste dieser Adresse ist veraltet und noch nicht da');
    }

    if (ziele.isEmpty) {
      if (_prefs.nurNahbereich) {
        // ERST FRAGEN, DANN LIEGENLASSEN.
        //
        // Ohne Sitzung kann hier nichts verschluesselt werden, und das
        // Buendel dafuer kam bisher nur vom Relay — mit "nur in der Naehe"
        // also nie. Die Nachricht blieb fuer immer stehen, und der Nutzer sah
        // nur, dass nichts passiert.
        //
        // Jetzt geht eine Anfrage ueber den Funk hinaus. Sie kostet einen
        // leeren versiegelten Rahmen (36 Byte), und wenn die Gegenseite in
        // Reichweite ist, kommt das Buendel
        // zurueck; `_nimmBuendelUeberFunk` stoesst dann den Nachversand an
        // und dieselbe Nachricht geht beim naechsten Anlauf raus.
        //
        // NICHT WARTEN, sondern liegenlassen und wiederkommen: warten hiesse,
        // die Oberflaeche an eine Gegenstelle zu haengen, die vielleicht
        // gerade weggeht.
        final nahJetzt = _nah;
        if (nahJetzt != null && nahJetzt.inReichweite.contains(an)) {
          unawaited(nahJetzt
              .schickeSonder(an, Nahtyp.buendelAnfrage, Uint8List(0))
              .catchError((Object _) {}));
        }
        return const Wegbescheid(
            Weg.liegt,
            'nur in der Naehe, und mit diesem Kontakt gibt es noch keine '
            'Sitzung — das erste Buendel kaeme vom Server');
      }
      final relay = _relay;
      if (relay == null) throw const NotInitializedException();
      // DAS VOLLE BUENDEL BRINGT ALLE GERAETE AUF EINMAL, jedes mit eigenem
      // Einmalschluessel. Ein Abruf je Geraet waere derselbe Weg mehrmals.
      ziele = await _bauSitzungen(store, an, await _holeErstesBuendel(relay, an));
      _chats?.setzeGeraeteGeprueft(
        an,
        DateTime.now().toUtc().millisecondsSinceEpoch,
      );
      if (ziele.isEmpty) {
        // Die Adresse hat kein Geraet ausser unserem eigenen — bei der
        // eigenen Adresse der Normalfall, solange nur ein Telefon laeuft.
        return const Wegbescheid(
          Weg.liegt,
          'diese Adresse hat kein anderes Geraet',
        );
      }
    } else if (frischtAuf &&
        p.kind == PayloadKind.contactRequest &&
        await _anfrageBrauchtNeueSitzung(store, an, ziele)) {
      ziele = await _erneuereSitzungen(store, an, ziele);
    } else if (frischtAuf) {
      // AUFFRISCHEN, ABER NIE AUF KOSTEN DES VERSANDS: schlaegt es fehl, geht
      // die Nachricht an die bekannten Geraete hinaus. Die eigene Adresse ist
      // ausgenommen — die frischt `connect()` auf, nicht das Fenster.
      ziele = await _frischeGeraeteAuf(store, an, ziele);
      if (_fehltHier(an, p.kind)) return _nichtHier(an);
    }

    // EINMAL VERPACKT UND MEHRFACH VERSCHLUESSELT. `toBytes` fuellt auf 256er-
    // Bloecke auf und ist damit nicht umsonst; das Ergebnis ist fuer alle
    // Geraete dasselbe, nur die Verschluesselung unterscheidet sich.
    //
    // MIT DEN LISTENSTEMPELN DES AUGENBLICKS (§12.3): welche Fassung der
    // eigenen Liste gilt und welche der Liste des Empfaengers wir kennen.
    // Eine Ausnahme vom "einmal verpackt": eine Sitzung, fuer die libsignal
    // noch PreKey-Nachrichten schickt, bekommt den Sitzungsnachweis dazu
    // ([_klartextFuer], §12.5 b).
    final stempel = _stempelFuer(an);
    final gestempelt = p.gestempelt(
      listenEpoche: stempel.le,
      listenHash: stempel.lh,
      kenntEpoche: stempel.ke,
    );
    final klartext = gestempelt.toBytes();

    var ueberRelay = false;
    var ueberNaehe = false;
    // Hat AUCH NUR EIN Zielgeraet nichts bekommen? Siehe die Verdichtung unten.
    var einesLiegt = false;
    var beimRelay = schonBeimRelay;
    var inDerNaehe = schonInDerNaehe;
    final gruende = <String>[];

    try {
      for (final g in ziele) {
        if (stand.nur != null && !stand.nur!.contains(g)) continue;
        if (stand.draussen.contains(g)) {
          ueberRelay = true;
          continue;
        }
        // VOLL, UND DIE PAUSE LAEUFT NOCH: gar nicht erst verschluesseln.
        // Jeder abgewiesene Umschlag hat einen Kettenschluessel gekostet
        // ([platzPauseAnfang]).
        if (_istPlatzVoll(an, g)) {
          stand.voll.add(g);
          einesLiegt = true;
          gruende.add('$g $relayPlatzVoll');
          continue;
        }
        final ziel = ProtocolAddress(name: an, deviceId: g);
        final ct = await _signalExklusiv(() async {
          final ct = await _chiffre(store).encrypt(
              ziel, await _klartextFuer(store, ziel, gestempelt, klartext));
          _signalRepo!.commit(store);
          return ct;
        });
        // ERST FESTSCHREIBEN, DANN SENDEN. Der Ratchet ist mit dem
        // Verschluesseln weitergerueckt. Ginge der Chiffretext hinaus und die
        // App stuerzte vor dem Festschreiben ab, verschluesselte die naechste
        // Nachricht mit demselben Nachrichtenschluessel noch einmal
        // (Vertrag der Anbindung, stores/session_store.dart). Bis 1.9.x stand
        // das Festschreiben erst nach dem Senden. Es steht mit in der Sperre
        // ([_signalExklusiv]), damit kein Schnappschuss dazwischenfaehrt.
        final umschlag = Envelope.of(ct).toBytes();
        // Bis der Bescheid da ist, gilt "vielleicht hinaus". Wirft es hier,
        // bleibt es dabei.
        final schonHinaus = spur?.vielleichtHinaus ?? false;
        spur?.vielleichtHinaus = true;
        final bescheid =
            await Wegwahl(
              relay: _RelayAusgang(_relay, g,
                  ausdruecklich: _listeVon(an) != null),
              // DER NAHBEREICH BLEIBT GERAET 1 — und zwar auf beiden Seiten,
              // siehe [_darfFunken]. Der Funkumschlag traegt kein
              // Absendergeraet, jede Funkzustellung landet bei der Gegenstelle
              // unter "adresse:1".
              naehe: g == 1
                  ? (_nah ?? const _KeinAusgang())
                  : const _KeinAusgang(),
              nurNahbereich: _prefs.nurNahbereich,
            ).schicke(
              an,
              umschlag,
              schonBeimRelay: schonBeimRelay,
              // NUR FUER GERAET 1, weil nur es je ueber die Naehe erreichbar
              // war. Seit 25.09.2026 sperrt der Vermerk in der Wegwahl nichts
              // mehr (Regel 2 dort); er wird nur weitergetragen.
              schonInDerNaehe: g == 1 && schonInDerNaehe,
            );

        // BEIDE MERKZETTEL WERDEN VER-ODERT. Sie schuetzen vor doppeltem Versand
        // ueber den jeweils anderen Weg und muessen im Zweifel `true` sein: hat
        // auch nur EIN Geraet den Umschlag moeglicherweise ueber den Relay
        // bekommen, darf die Wiederholung nicht ueber die Naehe gehen.
        beimRelay = beimRelay || bescheid.beimRelay;
        inDerNaehe = inDerNaehe || bescheid.inDerNaehe;
        ueberRelay = ueberRelay || bescheid.weg == Weg.relay;
        ueberNaehe = ueberNaehe || bescheid.weg == Weg.naehe;
        einesLiegt = einesLiegt || bescheid.weg == Weg.liegt;
        gruende.add('$g ${bescheid.grund}');
        // DERSELBE UMSCHLAG, kein zweiter: er ist schon verschluesselt, und
        // liegen bliebe er ohnehin nur hier. Wie der Nahbereich nur fuer
        // Geraet 1 ([_darfFunken]).
        final reist = bescheid.weg == Weg.liegt && g == 1 && _darfReisen(an, nachricht, p.kind);
        if (reist) _gibAufReise(an, umschlag, nachricht, p.kind);
        spur?.vielleichtHinaus = schonHinaus ||
            reist ||
            bescheid.weg != Weg.liegt ||
            bescheid.beimRelay ||
            bescheid.inDerNaehe;
        if (bescheid.weg != Weg.liegt) {
          stand.draussen.add(g);
          _platzVoll.remove('$an:$g');
        } else if (bescheid.grund.contains(relayPlatzVoll)) {
          stand.voll.add(g);
          _merkePlatzVoll(an, g);
        } else {
          stand.liegt.add(g);
        }

        // DER RELAY KENNT DIESES GERAET NICHT MEHR.
        //
        // MIT SIGNIERTER LISTE ENTSCHEIDET SIE, NICHT DER RELAY
        // (docs/GERAETEABMELDUNG.md §12.5 c). Bis 2.0.0 fiel hier die Sitzung
        // — und der naechste Versand baute sie aus einem Buendel neu, das der
        // Relay waehlt: das des abgemeldeten Geraets unter dieser Kennung
        // (§12.1 a). Jetzt bleibt sie, das Geraet wird bis zur naechsten
        // Auffrischung uebersprungen, und die Liste wird nachgeladen. Fehlt
        // es dort, faellt die Sitzung ueber `_nimmListe`.
        //
        // OHNE LISTE wie bisher: dann ist der Relay die einzige Quelle, und
        // eine Sitzung stehen zu lassen hiesse, bei jeder weiteren Nachricht
        // erneut dagegen zu verschluesseln und erneut abgewiesen zu werden.
        if (bescheid.grund.contains(zielgeraetUnbekannt)) {
          final liste = _listeVon(an);
          if (liste != null && liste.kennungen.contains(g)) {
            _relayKenntNicht['$an:$g'] = DateTime.now().add(geraeteFenster);
            // HAT DIE PERSON SIE AUF EINEM ANDEREN GERAET, ist sie gesendet;
            // dieses bekommt sie nachgereicht wie eines ohne Platz.
            stand.liegt.remove(g);
            stand.voll.add(g);
            unawaited(_holeListeNach(an));
          } else {
            await store.deleteSession(ziel);
          }
          _chats?.setzeGeraeteGeprueft(an, 0);
        }
      }
    } finally {
      // EINMAL FESTSCHREIBEN, NACH DER SCHLEIFE. Fuenf Geraete bedeuten fuenf
      // fortgerueckte Sendeketten; sie einzeln zu schreiben waeren fuenf
      // Transaktionen fuer einen Vorgang, der als Ganzes gilt.
      //
      // UND IM `finally`, NICHT DAHINTER. Wirft die Verschluesselung fuer das
      // dritte Geraet, sind die ersten beiden Umschlaege schon draussen —
      // ihre Sendeketten sind weitergerueckt, und ohne dieses Festschreiben
      // faenge der naechste Anlauf mit veralteten Ketten an. Die Gegenstelle
      // saehe dann zwei Nachrichten mit demselben Zaehler und koennte die
      // zweite nie entschluesseln.
      _signalRepo!.commit(store);
    }

    // DIE BREMSE DES RELAYS: von selbst wiederkommen, nicht erst beim
    // naechsten Verbinden ([_relayHatGebremst]). Ging dagegen etwas durch,
    // faengt die Pause wieder klein an — der Eimer fuellt sich.
    if (gruende.any((g) => g.contains(relayBremst))) {
      _relayHatGebremst();
    } else if (ueberRelay) {
      _bremsPause = bremsPauseAnfang;
    }
    if (ueberRelay) {
      _merkeUnbekannt(an, false);
    } else if (gruende.any((g) => g.contains(zieladresseUnbekannt))) {
      _merkeUnbekannt(an, true);
      // Damit der naechste Lauf der App zuerst fragt und nicht verschluesselt.
      _chats?.setzeGeraeteGeprueft(an, 0);
    }

    // DRAUSSEN ERST, WENN JEDES ZIELGERAET ANGENOMMEN HAT.
    //
    // Hier stand "sobald EIN Geraet angenommen hat", begruendet mit "sonst
    // bliebe eine Nachricht stehen, nur weil das Tablet der Gegenstelle seit
    // Wochen aus ist". Das traegt nicht: ein abgeschaltetes Geraet erzeugt
    // beim Relay eine Warteschlangenzeile und ein `ack`, also KEIN `liegt`
    // (relay_server.py, Zustellung an einen nicht verbundenen Empfaenger).
    // `liegt` bedeutet immer einen echten Fehlschlag — Absage des Relays,
    // Abriss mitten im Fanout, abgelaufener Ack, kein Weg offen.
    //
    // Und ein Fehlschlag je Geraet war bisher unsichtbar: der Gesamtbescheid
    // wurde `relay`, `_versucheZuSenden` setzte MessageStatus.sent, und
    // `unversandt()` sieht nur `sending`. Das uebersprungene Geraet bekam die
    // Nachricht NIE, ohne Fehler und ohne Spur — genau der Verlust, gegen den
    // §10 den ganzen Entwurf begruendet.
    //
    // Der Preis ist eine Wiederholung an Geraete, die schon haben: die faengt
    // beim Empfaenger der eindeutige Index auf messages(chat_id, sender_id, id)
    // zusammen mit `INSERT OR IGNORE` ab (encrypted_database.dart,
    // chat_repository `_schreibeNachricht`). Eine Dublette, die niemand sieht,
    // ist billiger als eine Nachricht, die niemand bekommt.
    //
    // Der Relay hat Vorrang vor der Naehe: das Zeichen "kein Server war
    // beteiligt" darf nur dran, wenn wirklich keiner beteiligt war.
    //
    // MIT EINER AUSNAHME (seit 22.12.2026): die Person hat die Nachricht, und
    // nur bei einem weiteren Geraet von ihr ist der Platz voll — das Tablet,
    // das seit Tagen in der Schublade liegt. Dann ist sie gesendet, und das
    // volle Geraet bekommt sie einzeln nachgereicht. Bliebe sie ganz liegen,
    // staende neben jeder Nachricht dieser Unterhaltung die Uhr, und die Kopie
    // ans eigene Zweitgeraet ginge nie hinaus. Geheime ausgenommen: ihr Text
    // ist nach der Zustellung geschwaerzt und liesse sich nicht neu verpacken.
    final geheim = nachricht != null &&
        (_chats?.geheimeNachrichten().contains(nachricht) ?? false);
    // Und ein eben gekoppeltes Geraet, das noch keine Schluessel hinterlegt
    // hat: es bekommt die Nachricht, sobald es so weit ist.
    //
    // ODER SIE HINTERLEGT HAT, WAEHREND DIESE NACHRICHT HINAUSGING ([eben]).
    // Dann hat es inzwischen eine Sitzung, stand aber nicht unter den Zielen.
    // Bis 22.12.2026 fiel es durch beide Raster, und die Nachricht fehlte ihm
    // fuer immer (3 von 320 Laeufen, test/net/neues_geraet_test.dart).
    final alle = stand.nur == null && stand.draussen.isNotEmpty;
    final eben = alle && an != myId && identical(_store, store)
        ? ({..._bekannteGeraete(store, an)}..removeAll(ziele))
        : const <int>{};
    final ohne = alle ? {..._nochOhneSitzung(store, an), ...eben} : const <int>{};
    if (nachricht != null &&
        !geheim &&
        (stand.nurVolleFehlen || (ohne.isNotEmpty && stand.liegt.isEmpty))) {
      _chats?.merkeNachzuegler(Nachzuegler(
          chat: chat ?? an,
          id: nachricht,
          an: an,
          geraete: {...stand.voll, ...ohne},
          seit: DateTime.now().toUtc()));
      einesLiegt = false;
      // Fuer dieses Geraet kommt kein Wecker mehr: es ist ja schon da.
      if (eben.isNotEmpty) _stosseNachversandAn();
    }
    final weg = einesLiegt
        ? Weg.liegt
        : ueberRelay
        ? Weg.relay
        : ueberNaehe
        ? Weg.naehe
        : Weg.liegt;
    final ergebnis = Wegbescheid(
      weg,
      gruende.join('; '),
      beimRelay: beimRelay,
      inDerNaehe: inDerNaehe,
    );

    // Geheime Nachrichten (Teile der zwoelf Woerter) bleiben auf DIESEM
    // Geraet — ein Spiegel legte sie auf jedem weiteren ab, ungeschwaerzt.
    if (spiegeln && weg != Weg.liegt &&
        !(_chats?.geheimeNachrichten().contains(p.messageId) ?? false)) {
      await _spiegleAnEigeneGeraete(store, an, p, nachricht: nachricht);
    }
    return ergebnis;
  }

  /// Schickt eine Kopie dessen, was gerade hinausging, an die EIGENEN Geraete.
  ///
  /// ERST NACH DEM ORIGINAL, und nur wenn das Original draussen ist: sonst
  /// zeigte Geraet B eine Nachricht als versandt, die nie hinausging. Beim
  /// Nachversand geht beides zusammen hinaus, und der eindeutige Index auf
  /// messages(chat_id, sender_id, id) faengt die Wiederholung ab.
  ///
  /// NIE UEBER `sendMessage`: das ruft `_fordereKontakt(myId)`, und die eigene
  /// Adresse steht nicht in der Kontaktliste — es gaebe eine
  /// UnknownContactException fuer jede eigene Nachricht.
  ///
  /// EIN FEHLER BLEIBT HIER. Ein misslungener Spiegel darf die Nachricht, die
  /// schon bei der Gegenstelle liegt, nicht als liegengeblieben markieren — er
  /// wird fuer sich nachgeholt ([_spiegelFehlt]).
  Future<void> _spiegleAnEigeneGeraete(
    BitdmSignalStore store,
    String an,
    Payload p, {
    String? nachricht,
  }) async {
    if (!_spiegelfaehig(p.kind) || an == myId) return;
    // NUR AN SCHON BEKANNTE EIGENE GERAETE. Gaebe es hier einen Buendelabruf,
    // kostete jede einzelne Nachricht einen EIGENEN Einmalschluessel — auch
    // bei jemandem, der nur ein Telefon hat und nie eines dazustellen wird.
    // Die eigenen Geraete lernt `connect()` kennen, und das kostet keinen.
    if (!_hatEigeneGeraete(store)) return;
    final spiegel = Payload.spiegel(an, p);
    final stand = await _anEigene(store, spiegel);
    _spiegelFehlt(store, stand, spiegel, chat: an, nachricht: nachricht);
  }

  /// Welche Arten gespiegelt werden.
  ///
  /// QUITTUNGEN NICHT: sie verdoppelten das Sendevolumen fuer eine
  /// Information, die das zweite Geraet selbst erzeugt, und ihr Empfaenger ist
  /// die Gegenstelle, nicht ich. Die Folge ist eine Grenze und kein Fehler:
  /// die Haken sind je Geraet. Was GELESEN ist, sagt der Abgleich
  /// (eigene_geraete.dart).
  ///
  /// UND `contactDecline` NICHT — abweichend von Spezifikation §5.2.
  ///
  /// HIER STAND EINE FALSCHE BEGRUENDUNG, korrigiert am 01.08.2026: sie
  /// behauptete die Kette `_nimmSpiegel` -> `_lehnteAb` ->
  /// `chat_repository.entferneKontakt`, also DELETE FROM anhaenge, messages,
  /// contacts. DIESE KETTE GIBT ES NICHT. `_nimmSpiegel` ruft `_lehnteAb`
  /// nirgends auf; der einzige Aufruf haengt am Zweig fuer FREMDE Absender in
  /// `_nimmUmschlag`. Wer die Schwere einer Regel falsch aufschreibt, laesst
  /// den naechsten entweder in Panik das Falsche bauen oder die Regel achselzuckend
  /// wieder herausnehmen.
  ///
  /// WAS WIRKLICH PASSIERT, wenn eine Absage gespiegelt wird: sie faellt in
  /// `_nimmSpiegel` in den Zweig darunter, und der setzt fuer alles, was keine
  /// Kontaktanfrage ist, `ContactState.active`. Ein eingeworfener alter
  /// Absage-Spiegel LEGT also einen Kontakt AN oder macht einen abgelehnten
  /// wieder aktiv — das Gegenteil dessen, was er bedeutet.
  ///
  /// Das ist kein Datenverlust, aber es ist eine Aussage ueber den Willen des
  /// Nutzers, die ein Dritter setzen kann: wer eine Adresse abgelehnt hat, darf
  /// sie nicht dadurch zurueckbekommen, dass jemand einen alten Umschlag
  /// aufhebt. Deshalb bleibt die Art ungespiegelt, UND `_nimmSpiegel` handelt
  /// nicht auf sie (fruehes return dort) — die zweite Haelfte ist die
  /// wichtigere, weil Spiegel aus der Zeit davor beim Relay liegen.
  static bool _spiegelfaehig(PayloadKind k) => switch (k) {
    PayloadKind.text ||
    PayloadKind.anhang ||
    PayloadKind.contactRequest ||
    PayloadKind.contactAccept ||
    // Was ich auf einem Geraet an einer Nachricht aendere, soll auf dem
    // anderen genauso aussehen — sonst stuende dort der alte Text neben der
    // neuen Fassung, die die Gegenstelle sieht.
    PayloadKind.reaktion ||
    PayloadKind.bearbeitung ||
    PayloadKind.widerruf ||
    PayloadKind.anheften ||
    PayloadKind.umfrage ||
    PayloadKind.stimme => true,
    PayloadKind.contactDecline ||
    PayloadKind.deliveryReceipt ||
    PayloadKind.readReceipt ||
    // Dass ich auf dem Telefon tippe, geht mein Tablet nichts an.
    PayloadKind.tippt ||
    // Gruppenpost erreicht das eigene Zweitgeraet schon als Mitglied
    // (_sendeAnGruppe schickt sie ausdruecklich auch dorthin) — ein Spiegel
    // obendrauf kaeme doppelt.
    PayloadKind.gruppe ||
    PayloadKind.gruppenStand ||
    PayloadKind.gruppenAustritt ||
    // Eine Loeschanfrage gilt EINEM Geraet des Besitzers; gespiegelt zaehlte
    // sie auf dessen anderen Geraeten ein zweites Mal.
    PayloadKind.loeschanfrage ||
    // Die eigene Liste geht ohnehin an die eigenen Geraete (§12.3), der
    // Abgleich an niemand anderen.
    PayloadKind.geraeteliste ||
    PayloadKind.abgleich ||
    PayloadKind.spiegel => false,
  };

  /// Die Geraete, an die verschluesselt werden kann — aus dem Sitzungsspeicher.
  ///
  /// DIE EIGENE KENNUNG FAELLT HERAUS. `/prekey/<eigene Adresse>` enthaelt auch
  /// die eigene Geraetezeile; an sich selbst zu verschluesseln waere eine
  /// Sitzung mit dem eigenen Identitaetsschluessel auf beiden Seiten und
  /// erzeugte auf diesem Geraet eine Kopie jeder eigenen Nachricht.
  List<int> _bekannteGeraete(BitdmSignalStore store, String an) {
    final g = store.geraeteVon(an);
    if (an == myId) g.remove(geraetId);
    // STUFE 2 DER GERAETEABMELDUNG: hat die Adresse eine signierte Liste,
    // nur an Geraete darin. Hier und nicht an jeder Versandstelle, weil ALLE
    // Wege hier ihre Ziele holen — Text, Quittung, Gruppe, Spiegel. Eine
    // Sitzung zu einem abgemeldeten Geraet bleibt damit ungenutzt, selbst
    // wenn der Relay es weiter beliefern wollte. Fuer die EIGENE Adresse
    // schliesst das die Reflexion (MEHRGERAETE.md §12.1): ein erfundenes
    // Geraet 7 steht in keiner Liste, die der Relay faelschen koennte.
    final liste = _listeVon(an);
    if (liste != null) g.removeWhere((x) => !liste.kennungen.contains(x));
    // VERALTET (§12.3 Regel 3): ein Stempel kuendigt eine neuere Fassung an,
    // die wir noch nicht haben. Dann nur an Geraete, die sie selbst gestempelt
    // haben — ein abgemeldetes, das der Relay weiter ausliefert, gehoert
    // nicht dazu.
    final nur = _nurAn(an);
    if (nur != null) g.removeWhere((x) => !nur.contains(x));
    // Der Relay kannte es eben nicht (§12.5 c): bis zur naechsten
    // Auffrischung auslassen, die Sitzung bleibt.
    if (_relayKenntNicht.isNotEmpty) {
      final jetzt = DateTime.now();
      g.removeWhere((x) {
        final bis = _relayKenntNicht['$an:$x'];
        return bis != null && jetzt.isBefore(bis);
      });
    }
    return g;
  }

  bool _geraeteFaellig(String an) {
    final zuletzt = _chats?.geraeteGeprueft(an) ?? 0;
    return DateTime.now().toUtc().millisecondsSinceEpoch - zuletzt >=
        geraeteFenster.inMilliseconds;
  }

  /// Muss eine KONTAKTANFRAGE an [an] mit einer neuen Sitzung beginnen?
  ///
  /// GEFUNDEN AM 22.12.2026 (T07): A blockiert B, B entfernt A, A hebt auf und
  /// fragt neu an — die Anfrage kam nie an, auch nicht bei der Wiederholung.
  /// Wer blockiert, BEHAELT seine Sitzung; wer entfernt, loescht sie
  /// ([removeContact]). A verschluesselte also mit einer Sitzung, die es bei
  /// B nicht mehr gibt, und B verwarf den Umschlag still ("noSession",
  /// [_behandleEingangsfehler]). Eine Rueckmeldung gibt es mit Absicht nicht:
  /// sie waere ein Lebenszeichen an jemanden, den B entfernt hat.
  ///
  /// Eine Anfrage ist der Anfang einer Bekanntschaft und darf deshalb nichts
  /// voraussetzen. Neu aufgebaut wird
  ///   * die ERSTE Anfrage an einen eben angelegten Kontakt (sein Vermerk
  ///     `geraete_geprueft` steht auf 0), und
  ///   * jede Wiederholung ueber eine Sitzung, die die Gegenseite schon
  ///     einmal bestaetigt hat. Solange sie das NICHT hat, schickt libsignal
  ///     ohnehin PreKey-Nachrichten, die sich ihre Sitzung selbst mitbringen.
  ///
  /// Damit kostet eine unbeantwortete Anfrage genau EINEN Einmalschluessel der
  /// Gegenseite und nicht einen je Verbindung.
  Future<bool> _anfrageBrauchtNeueSitzung(
      BitdmSignalStore store, String an, List<int> bekannt) async {
    if ((_chats?.geraeteGeprueft(an) ?? 0) == 0) return true;
    for (final g in bekannt) {
      final satz =
          await store.loadSession(ProtocolAddress(name: an, deviceId: g));
      if (satz != null && offenerBasisschluessel(satz.serialize()) == null) {
        return true;
      }
    }
    return false;
  }

  /// Baut die Sitzungen mit [an] neu auf, OBWOHL welche da sind.
  ///
  /// libsignal legt den alten Stand dabei im selben Datensatz ab: was auf ihm
  /// noch unterwegs ist, laesst sich weiter lesen. Darum hier kein
  /// `deleteAllSessions`.
  ///
  /// Kommt kein Buendel, geht die Anfrage ueber die alte Sitzung hinaus —
  /// ohne Vermerk, damit das naechste Verbinden es noch einmal versucht.
  Future<List<int>> _erneuereSitzungen(
      BitdmSignalStore store, String an, List<int> bekannt) async {
    final relay = _relay;
    if (relay == null) return bekannt;
    try {
      final neu = await _bauSitzungen(store, an, await relay.fetchBundle(an),
          erneuern: true);
      if (neu.isEmpty) return bekannt;
      _chats?.setzeGeraeteGeprueft(
          an, DateTime.now().toUtc().millisecondsSinceEpoch);
      return neu;
    } catch (_) {
      return bekannt;
    }
  }

  /// Baut fuer jedes Geraet der Antwort eine Sitzung und gibt ihre Kennungen.
  ///
  /// Eine schon bestehende Sitzung wird NICHT ersetzt, ausser mit [erneuern]
  /// (nur Kontaktanfragen, [_erneuereSitzungen]): ein neuer Aufbau
  /// archiviert den alten Zustand, aber die Sendekette begaenne von vorn, und
  /// die Gegenstelle muesste den Wechsel erst mitbekommen. Fuer ein Geraet,
  /// mit dem wir schon reden, waere das Arbeit gegen den laufenden Betrieb.
  ///
  /// GERAETE OHNE KYBER (App vor 2.0.0) WERDEN UEBERSPRUNGEN, nicht zum
  /// Abbruch fuer alle. Die offizielle libsignal baut mit ihnen keine Sitzung
  /// auf; ein einzelnes altes Zweitgeraet darf aber nicht dazu fuehren, dass
  /// das aktuelle Hauptgeraet nichts mehr bekommt. Hat KEIN Geraet Kyber,
  /// fliegt [GegenstelleOhneKyberException] — dann muss die Gegenstelle
  /// aktualisieren, und das sagt die Oberflaeche: der Kontakt bekommt
  /// [Contact.brauchtNeuereApp], siehe [_merkeAppFassung]. Steht danach mit
  /// mindestens einem Geraet eine Sitzung, faellt der Vermerk wieder.
  ///
  /// MEHR ALS EINE ZAHL WIRD BEI DER EIGENEN ADRESSE GEPRUEFT — siehe
  /// [_istEigenesBuendel]. Ein feindlicher Relay kann sonst ein Geraet
  /// erfinden und ihm UNSER EIGENES Schluesselmaterial unterschieben.
  Future<List<int>> _bauSitzungen(
    BitdmSignalStore store,
    String an,
    RelayBundleResponse antwort, {
    bool erneuern = false,
  }) async {
    // DAS BUENDEL MUSS FUER DIE ANGEFRAGTE ADRESSE SEIN. Zusammen mit der
    // Pruefung in `PreKeyBundleBridge.fromRelay` (Schluessel ergibt userId)
    // schliesst das die Kette: angefragt == userId == Schluessel.
    if (BitdmAddress.normalize(antwort.userId) != BitdmAddress.normalize(an)) {
      throw FremdeIdentitaet(an);
    }
    // ALLES ODER NICHTS: scheitert ein Aufbau, darf keine halb angelegte
    // Sitzung im Speicher bleiben und beim naechsten Festschreiben in die
    // Datei wandern.
    final List<int> ziele;
    final kannte = store.geraeteVon(an);
    try {
      ziele = await _signalExklusiv(() async {
        // Die Geraeteliste, die der Relay mitschickt — geprueft und gemerkt
        // (geraeteverwaltung.dart). VOR DEM SCHNAPPSCHUSS: was sie loescht,
        // bleibt auch dann geloescht, wenn der Aufbau scheitert.
        final liste = _nimmListe(an, antwort.geraeteliste, inDerSperre: true);
        final vorher = store.schnappschuss();
        try {
          return await _bauSitzungenOhneRiegel(store, an, antwort, liste,
              erneuern: erneuern);
        } catch (_) {
          store.stelleWiederHer(vorher);
          rethrow;
        }
      });
    } catch (e) {
      if (e is GegenstelleOhneKyberException) {
        _merkeAppFassung(an, veraltet: true);
      }
      rethrow;
    }
    // JEDE SITZUNG IST SEIT 2.0.0 EINE MIT KYBER: die alten hat Stufe 15
    // geloescht (encrypted_database.dart), und neue ohne PQXDH baut libsignal
    // nicht. Ein Ziel genuegt also als Beleg, dass die Gegenstelle mitkommt.
    if (ziele.isNotEmpty) _merkeAppFassung(an, veraltet: false);
    if (identical(_store, store)) {
      _reicheGeraetenNach(an, {...ziele}..removeAll(kannte));
    }
    return ziele;
  }

  /// Haelt am Kontakt fest, ob er erst BitDM aktualisieren muss, und meldet
  /// es der Oberflaeche — aber nur, wenn sich etwas aendert.
  ///
  /// NUR FUER KONTAKTE. Die eigene Adresse (alte Zweitgeraete) und
  /// Gruppenmitglieder ohne Kontakt aendern nichts; fuer sie gibt es keinen
  /// Chat, in dem der Hinweis stehen koennte.
  ///
  /// Rueckgabe: ob der Vermerk umgesprungen ist.
  bool _merkeAppFassung(String an, {required bool veraltet}) {
    if (an == myId) return false;
    if (!(_chats?.setzeBrauchtNeuereApp(an, veraltet) ?? false)) return false;
    _contacts.add(ContactEvent(
      type: ContactEventType.needsUpdateChanged,
      contactId: an,
      at: DateTime.now().toUtc(),
    ));
    return true;
  }

  Future<List<int>> _bauSitzungenOhneRiegel(
    BitdmSignalStore store,
    String an,
    RelayBundleResponse antwort,
    // Gibt es eine, zaehlen nur Geraete darin.
    Geraeteliste? liste, {
    bool erneuern = false,
  }) async {
    final ziele = <int>[];
    GegenstelleOhneKyberException? veraltet;
    // GEDECKELT, siehe [geraeteMax]. `alleGeraete` kommt vom Relay und ist
    // damit fremde Eingabe wie jede andere.
    final alle = antwort.alleGeraete;
    for (final b in alle.length <= geraeteMax
        ? alle
        : (alle.toList()..sort((x, y) => x.deviceId.compareTo(y.deviceId)))
            .take(geraeteMax)) {
      if (an == myId && b.deviceId == geraetId) continue;
      if (liste != null && !liste.kennungen.contains(b.deviceId)) continue;
      final nur = _nurAn(an);
      if (nur != null && !nur.contains(b.deviceId)) continue;
      // KENNUNG AUSSERHALB 1..127: ein Geraet mit einer App vor 2.0.0.
      // libsignal nimmt die Kennung nicht; ueberspringen wie ein Geraet ohne
      // Kyber, statt den Versand an alle anderen umzuwerfen.
      if (b.deviceId < 1 || b.deviceId > geraeteKennungMax) continue;
      if (an == myId && await _istEigenesBuendel(store, b)) continue;
      final ziel = ProtocolAddress(name: an, deviceId: b.deviceId);
      final steht = await store.containsSession(ziel);
      if (!steht || erneuern) {
        // DAS BUENDEL GEHOERT ZUM GERAET DER LISTE (§12.5 a). Sonst baut der
        // Kontakt eine Sitzung "zum Laptop", die nur das abgemeldete Tablet
        // ausrechnen kann — sein Buendel ist vom Identitaetsschluessel ja
        // genauso unterschrieben.
        //
        // Beim ERNEUERN bleibt in beiden Faellen die Sitzung, die es schon
        // gibt: das Geraet ist dann so erreichbar wie vorher.
        if (!_buendelPasstZurListe(b, liste)) {
          if (steht) ziele.add(b.deviceId);
          continue;
        }
        final PreKeyBundle buendel;
        try {
          buendel = PreKeyBundleBridge.fromRelay(b, deviceId: b.deviceId);
        } on GegenstelleOhneKyberException catch (e) {
          if (steht) {
            ziele.add(b.deviceId);
          } else {
            veraltet ??= e;
          }
          continue;
        }
        await _sitzungsBauer(store).processPreKeyBundle(ziel, buendel);
      }
      ziele.add(b.deviceId);
    }
    if (ziele.isEmpty && veraltet != null) throw veraltet;
    ziele.sort();
    return ziele;
  }

  /// Traegt dieses angebliche EIGENE Geraet unser eigenes Schluesselmaterial?
  ///
  /// ═══════════════════════════════ DER RIEGEL GEGEN DIE REFLEXION (§12.1)
  ///
  /// Bis hierher prueft der Sitzungsaufbau bei der eigenen Adresse nur eine
  /// ZAHL: `b.deviceId != geraetId`. Ein feindlicher Relay behauptet also
  /// einfach ein Geraet 7 und legt dort UNSER EIGENES signiertes Prekey-Paar
  /// hinein, kopiert aus unserer echten Zeile. Alles Weitere haelt: die
  /// Signatur des Prekeys ist echt (wir haben sie selbst erzeugt), und die
  /// Pruefung "Schluessel ergibt Adresse" (`PreKeyBundleBridge.fromRelay`)
  /// haelt bei der EIGENEN Adresse per Konstruktion.
  ///
  /// Danach steht eine Sitzung mit uns selbst. Sie ist der Einstieg: sie macht
  /// [_bekannteGeraete] fuer die eigene Adresse nichtleer, damit spiegelt jede
  /// Nachricht an dieses Phantom, und der Relay kann diese Spiegel spaeter
  /// beliebig oft zurueckwerfen — wir entschluesseln unsere eigenen Bytes, weil
  /// DH symmetrisch ist und der Identitaetsschluessel auf beiden Seiten
  /// derselbe.
  ///
  /// EIN FREMDES Buendel kann der Relay dafuer nicht nehmen: die Signatur des
  /// signierten Prekeys muesste gegen unseren Identitaetsschluessel aufgehen,
  /// und dessen privaten Teil hat er nicht. Uebrig bleibt genau unser eigener
  /// signierter Prekey — und den erkennen wir hier an seinen rohen Bytes.
  /// Legitim ist das nie: jede Installation wuerfelt ihren eigenen
  /// (`PrivateKey.generate()` in [_fuelleVorratAuf]).
  Future<bool> _istEigenesBuendel(
      BitdmSignalStore store, RelayBundleResponse b) async {
    // ALLE EIGENEN, nicht nur der mit passender Nummer: die Nummer kommt vom
    // Relay und ist damit frei waehlbar, die Bytes sind es nicht.
    for (final id in store.state.signedPreKeys.keys) {
      final eigen = await store.loadSignedPreKey(id);
      if (eigen != null && base64.encode(eigen.publicKey()) == b.signedPreKey) {
        return true;
      }
    }
    return false;
  }

  /// Sieht nach, ob bei [an] Geraete dazugekommen sind. Best effort.
  ///
  /// ZUERST DIE BILLIGE FRAGE: `?nur_geraete=1` zieht keinen
  /// Einmalschluessel. Nur wenn dabei eine unbekannte Kennung auftaucht, wird
  /// das volle Buendel geholt — und das bringt dann gleich alle Geraete mit.
  Future<List<int>> _frischeGeraeteAuf(
    BitdmSignalStore store,
    String an,
    List<int> bekannt,
  ) async {
    final relay = _relay;
    if (relay == null || !relay.isConnected) return bekannt;
    final jetzt = DateTime.now().toUtc().millisecondsSinceEpoch;
    try {
      final liste = await relay.geraeteliste(an);
      // Ein Relay ohne die Erweiterung: es bleibt beim heutigen Verhalten,
      // und zwar OHNE Vermerk — sonst gaelte die Liste sechs Stunden lang als
      // geprueft, obwohl niemand geprueft hat.
      if (liste == null) return bekannt;
      // Was der Relay wieder kennt, wird wieder beliefert (§12.5 c).
      for (final g in liste) {
        _relayKenntNicht.remove('$an:$g');
      }
      // DIE SIGNIERTE GERAETELISTE DER GEGENSTELLE, wenn unser Relay Listen
      // kennt. Sie verraet eine Abmeldung, die die Kennungen von oben (nur
      // vom Relay, frei waehlbar) verschweigen koennten — aber NUR, wenn der
      // Relay die neue Fassung auch ausliefert. Verschweigt er sie, hilft
      // hier nichts; dagegen stehen die Listenstempel Ende-zu-Ende
      // (docs/GERAETEABMELDUNG.md §12, `_nimmStempel`). Bis 2.0.0 behauptete
      // dieser Kommentar das Gegenteil.
      if (hatGeraeteliste) {
        _nimmListe(an, await relay.holeGeraeteliste(an));
        // Frisch geholt: ein Stempel in der naechsten Minute fragt nicht
        // noch einmal (`_holeListeNach`).
        _stempelGefragt[an] =
            DateTime.now().add(const Duration(minutes: 1));
        bekannt = _bekannteGeraete(store, an);
      }
      // STEHT EIN GERAET NOCH OHNE SCHLUESSEL DA, gilt die Frage nicht sechs
      // Stunden als beantwortet ([Nachreichen._seheNochmalNach]).
      void stemple() => _chats?.setzeGeraeteGeprueft(
          an,
          _seheNochmalNach(store, an)
              ? jetzt -
                  geraeteFenster.inMilliseconds +
                  geraeteWiederholung.inMilliseconds
              : jetzt);
      if (liste.toSet().difference(bekannt.toSet()).isEmpty) {
        stemple();
        return bekannt;
      }
      // DER STEMPEL GEHOERT HINTER DEN SITZUNGSAUFBAU, nicht davor.
      //
      // Die Liste sagt nur, DASS ein Geraet dazugekommen ist; beliefern kann
      // man es erst, wenn seine Sitzung steht. Der zweite Abruf zieht ein
      // weiteres Token aus demselben IP-Eimer des Relays und kann mit 429
      // scheitern, ebenso durch ein Netzloch zwischen den beiden GETs.
      // Stempelte man vorher, gaelte die Frage sechs Stunden als beantwortet,
      // obwohl die Antwort ungenutzt verfiel — das neue Geraet der
      // Gegenstelle bliebe bis zu zwoelf statt der zugesagten sechs Stunden
      // unbeliefert (Spezifikation §4).
      final neu = await _bauSitzungen(store, an, await relay.fetchBundle(an));
      stemple();
      return neu.isEmpty ? bekannt : neu;
    } catch (e) {
      if (e is RelayException && e.statusCode == 404) {
        // DER RELAY KENNT DIE ADRESSE NICHT, das ist eine Antwort. Ohne Stempel:
        // auch der naechste Lauf der App soll fragen, bevor er verschluesselt.
        // Dass jetzt nicht jede Nachricht fragt, macht [_fehltHier].
        if (identical(_relay, relay)) _merkeUnbekannt(an, true);
        _chats?.setzeGeraeteGeprueft(an, 0);
        return bekannt;
      }
      // KEIN VOLLER STEMPEL, ABER AUCH KEIN "SOFORT WIEDER": ohne jeden
      // Vermerk kostete ein dauerhaft scheiternder Abruf ZWEI /prekey-GETs je
      // gesendeter Nutzlast, Quittungen eingeschlossen. Der Stempel wird so
      // weit zurueckdatiert, dass [_geraeteFaellig] in
      // [geraeteWiederholung] wieder wahr wird.
      _chats?.setzeGeraeteGeprueft(
        an,
        jetzt - geraeteFenster.inMilliseconds + geraeteWiederholung.inMilliseconds,
      );
      return bekannt;
    }
  }

  /// Die eigenen anderen Geraete kennenlernen — nach jedem Verbinden.
  ///
  /// OHNE DAS GIBT ES KEINEN SPIEGEL: [_spiegleAnEigeneGeraete] holt bewusst
  /// kein Buendel, weil das jede einzelne Nachricht einen eigenen
  /// Einmalschluessel kosten wuerde. Die Sitzungen zu den eigenen Geraeten
  /// entstehen deshalb genau hier, einmal je Verbindung.
  Future<void> _frischeEigeneGeraeteAuf() async {
    final store = _store;
    final relay = _relay;
    if (store == null || relay == null) return;
    try {
      // MIT GERAETELISTE ERST NACHSEHEN, OB ES UEBERHAUPT ETWAS GIBT. Steht
      // jedes Geraet der Liste schon mit einer Sitzung da (der Normalfall,
      // und bei nur einem Geraet immer), braucht es keine Frage an den Relay.
      final eigene = _listeVon(myId);
      if (eigene != null) {
        _geraeteZahl = eigene.geraete.length;
        final offen = eigene.kennungen.where((g) => g != geraetId).toSet()
            .difference(_bekannteGeraete(store, myId).toSet());
        if (offen.isEmpty) return;
      }
      final liste = await relay.geraeteliste(myId);
      if (liste == null) return;
      if (eigene == null) _merkeGeraeteZahl(liste);
      final fremd = liste
          .where((g) => g != geraetId &&
              (eigene == null || eigene.kennungen.contains(g)))
          .toSet();
      if (fremd.difference(_bekannteGeraete(store, myId).toSet()).isEmpty) {
        return;
      }
      await _bauSitzungen(store, myId, await relay.fetchBundle(myId));
      _signalRepo!.commit(store);
      // Der Nachversand haengt am `whenComplete` in `connect()` — er laeuft in
      // JEDEM Ausgang dieser Methode, auch wenn sie hier oben umkehrt.
      // WAS WARTETE, GEHT JETZT: fuer ein Geraet, das in der Liste stand, aber
      // bis eben keine Schluessel hatte.
      _stosseNachversandAn();
    } catch (_) {
      // Ein Spiegel ist eine Bequemlichkeit, kein Zustellweg.
    } finally {
      // FEHLT NOCH EINES, kommt der naechste Versuch bald (eigene_geraete.dart)
      // und nicht erst beim naechsten Verbinden: ein eben aufgenommenes Geraet
      // hinterlegt seine Schluessel erst Sekunden spaeter.
      _planeNachfassen();
      unawaited(_bitteUmAbgleich());
      unawaited(_schickeGelesen());
    }
  }

  /// Was beim Nachversand wirklich hinausgeht.
  ///
  /// ZWEI FEHLER SASSEN HIER, beide unsichtbar bis beim Empfaenger — gefunden
  /// von einem Suchagenten am 26.07.2026, nachdem sie monatelang niemandem
  /// aufgefallen waren.
  ///
  /// ERSTENS DIE ART. Es stand `Payload.text` fuer ALLES. Ein Anhang, der
  /// beim ersten Versuch liegengeblieben war, ging beim Nachversand als
  /// gewoehnliche Textnachricht hinaus: der Empfaenger bekam die Anleitung
  /// als sichtbaren Text in die Unterhaltung geschrieben statt eine Datei
  /// angeboten — und die Anleitung enthaelt die Kennungen und Schluessel
  /// aller Stuecke.
  ///
  /// ZWEITENS DIE FRIST. Ohne `lebensdauer` heisst "kein Verfall". Eine
  /// Nachricht mit eingestellter Frist, die nachversandt wurde, blieb beim
  /// Empfaenger FUER IMMER stehen, waehrend sie beim Absender verschwand.
  /// Genau die Sorte Halbwahrheit, gegen die die Frist gebaut ist.
  ///
  /// ALS EIGENE FUNKTION, weil eine Regel, die man nicht aufrufen kann, auch
  /// nicht geprueft werden kann: der erste Anlauf der Behebung stand mitten in
  /// der Schleife, und ein Mutationstest zeigte, dass kein einziger Test rot
  /// wurde, als man sie wieder zurueckdrehte.
  ///
  /// DRITTENS (25.09.2026) DER INHALT EINES ANHANGS. Die Art stimmte seit dem
  /// ersten Fund, der Text nicht: in `m.text` steht beim eigenen Anhang der
  /// ANGEZEIGTE NAME ("urlaub.zip"), nicht die Anleitung. Der Empfaenger bekam
  /// einen Anhang, dessen Anleitung ein Dateiname war, und verwarf ihn still.
  /// Die Anleitung liegt in der Ablage und kommt als [rezept] herein — mit
  /// dem Einmal-Kennzeichen, das beim Verschicken hineingeschrieben wurde.
  /// Ohne sie wirft diese Funktion: lieber "gescheitert" als ein leerer Anhang.
  ///
  /// VIERTENS DIE FRIST DER NACHRICHT SELBST ([Message.fristSekunden]). Nur
  /// wo sie unbekannt ist (vor Schema 14 gespeichert), gilt [frist], die
  /// aktuelle Einstellung.
  @visibleForTesting
  static Payload nachversand(Message m, Duration? frist, {String? rezept}) {
    final eigene = m.fristSekunden;
    final f = eigene == null
        ? frist
        : (eigene <= 0 ? null : Duration(seconds: eigene));
    return switch (m.kind) {
      MessageKind.anhang => Payload.anhang(
          m.id,
          (rezept == null || rezept.isEmpty)
              ? (throw StateError('keine Anleitung zu ${m.id}'))
              : rezept,
          m.timestamp,
          lebensdauer: f,
          antwortAuf: m.antwortAuf,
          weitergeleitet: m.weitergeleitet),
      MessageKind.umfrage => Payload.umfrage(m.id, m.text, m.timestamp,
          lebensdauer: f, antwortAuf: m.antwortAuf),
      // FUENFTENS (Dezember 2026) DER VERMERK "weitergeleitet": eine
      // Weiterleitung, die erst im Nachversand hinausgeht, traegt ihn genauso.
      MessageKind.text => Payload.text(m.id, m.text, m.timestamp,
          lebensdauer: f,
          antwortAuf: m.antwortAuf,
          weitergeleitet: m.weitergeleitet),
      // Lieber "gescheitert" als eine Anfrage, die anders hinausgeht, als
      // sie in der Blase steht.
      MessageKind.zahlung => Payload.zahlung(
          m.id,
          Zahlungsanfrage.lies(m.text) ??
              (throw StateError('keine Zahlungsanfrage in ${m.id}')),
          m.timestamp,
          lebensdauer: f,
          antwortAuf: m.antwortAuf),
      MessageKind.zahlungsbeleg => Payload.beleg(
          m.id,
          Zahlungsbeleg.lies(m.text) ??
              (throw StateError('kein Zahlungsbeleg in ${m.id}')),
          m.timestamp,
          lebensdauer: f,
          antwortAuf: m.antwortAuf),
    };
  }

  /// Stellt einen Nachversand in die Reihe. Siehe [_nachversandLauf].
  ///
  /// ZWEI ANLAESSE, EIN WEG: die Verbindung steht wieder, oder jemand ist
  /// wieder in Reichweite. Beide muenden hier, damit sie sich nicht
  /// ueberholen — sonst laesen zwei Laeufe dieselbe Liste und schickten
  /// dieselbe Nachricht zweimal.
  void _stosseNachversandAn() {
    _nachversandLauf = _nachversandLauf
        .then((_) => _sendeUnversandtes())
        .then((_) {
          // Ist die geplante hinaus? Nur fragen, wenn eine aussteht — und
          // den Zeitgeber nicht anfassen: wer ihn genau zur geplanten Zeit
          // neu stellt, verliert sie zwischen "noch nicht" und "schon vorbei".
          if (_geplantOffen != null) _merkeGeplantOffen();
        })
        // Sonst bliebe die Kette vergiftet: jeder spaetere Nachversand haengte
        // sich an eine Zukunft, die schon mit einem Fehler abgeschlossen ist,
        // und liefe nie.
        .catchError((Object _) {});
  }

  /// Ob ueberhaupt noch ein Weg offen ist.
  ///
  /// Grob mit Absicht: welchen Weg eine EINZELNE Nachricht nimmt, entscheidet
  /// die Wegwahl. Hier geht es nur darum, eine Liste nicht gegen zwei
  /// geschlossene Tueren durchzuarbeiten.
  bool get _einWegOffen => _relayOffen || (_nah?.bereit ?? false);

  /// Holt nach, was beim letzten Mal nicht rausging.
  Future<void> _sendeUnversandtes() async {
    final chats = _chats;
    // Gesperrt oder geloescht, waehrend der Lauf in der Reihe stand.
    if (chats == null) return;

    // MIT DEN VORLAEUFIGEN (nur ueber die Naehe, noch ohne Quittung), aber
    // nicht mit "nur in der Naehe": dort gibt es keinen Relay zum Nachreichen,
    // und derselbe Funkweg noch einmal fragte nur denselben Faelscher.
    for (final m in chats.unversandt(mitVorlaeufigen: !_prefs.nurNahbereich)) {
      // HIER IST GERADE NICHTS ZU SPEICHERN: der Rest wartet auf den Wecker,
      // jeder Versuch kostete sonst einen Kettenschluessel.
      if (_schreibWecker?.isActive ?? false) return;
      // NICHT MEHR NUR "IST DER RELAY ONLINE".
      //
      // Der Abbruch soll verhindern, dass der Rest der Liste gegen eine tote
      // Leitung laeuft. Mit "nur in der Naehe" ist die Leitung IMMER tot, und
      // die Schleife kehrte um, bevor sie das erste Mal etwas versucht hatte —
      // ausgerechnet in dem Modus, in dem die Naehe der einzige Weg ist. Eine
      // Nachricht blieb dort fuer immer auf "sending", auch wenn der
      // Empfaenger wieder danebenstand; von Hand nachhelfen konnte niemand,
      // MessageStatus.failed wird nirgends gesetzt.
      if (!_einWegOffen) {
        // ES BLEIBT DER WEG UEBER FREMDE, und der braucht jede Nachricht nur
        // einmal: was schon auf Reisen ist, noch einmal zu verschluesseln,
        // kostete nur einen Kettenschluessel.
        final w = _weiter;
        if (w == null) return;
        if (m.kind == MessageKind.anhang ||
            w.unterwegs(_reiseKennung(m.chatId, m.id))) {
          continue;
        }
      }

      // AUF EINEM ANDEREN GERAET BLOCKIERT: der Chat steht hier noch, und eine
      // geplante Nachricht darin ginge sonst zur Stunde trotzdem hinaus.
      if (chats.istBlockiert(m.chatId)) continue;

      // WAEHREND EINE ANDERE HINAUSGING, KANN DIESE GELOESCHT ODER VERSCHOBEN
      // WORDEN SEIN. Die Liste ist von vorhin; ohne das hier ginge sie trotzdem.
      final heute = chats.nachricht(m.chatId, myId, m.id);
      if (heute == null ||
          heute.widerrufen ||
          heute.status != m.status ||
          heute.geplantFuer != m.geplantFuer) {
        continue;
      }

      // Vorlaeufige nur ueber den Relay — siehe oben. Ist er gerade nicht
      // da, beim naechsten Verbinden.
      final vorlaeufig = m.status == MessageStatus.sent;
      if (vorlaeufig && _conn != ConnectionState.online) continue;

      // Die Entscheidung, WAS nachgeschickt wird, steht in [nachversand].
      // Womit es NICHT mehr gehen darf, steht an der Nachricht.
      final Payload p;
      try {
        // DAS LAGER LOESCHT NACH VIERZEHN TAGEN. So lange kann eine Datei auf
        // jemanden warten, der noch nicht an diesem Server ist; danach kaeme
        // nur noch eine Anleitung ins Leere. "Noch einmal senden" laedt neu hoch.
        if (m.kind == MessageKind.anhang &&
            DateTime.now().toUtc().difference(m.timestamp) > anhangHaeltBis) {
          throw StateError('die Stuecke von ${m.id} sind abgelaufen');
        }
        p = nachversand(m, _fristFuer(m.chatId),
            rezept: m.kind == MessageKind.anhang
                ? chats.rezeptText(m.chatId, myId, m.id)
                : null);
      } on StateError {
        // Ein Anhang ohne Anleitung laesst sich nicht wiederholen. Ihn
        // liegenzulassen hiesse, es bei jedem Verbinden erneut zu versuchen.
        chats.setzeStatus(m.chatId, myId, m.id, MessageStatus.failed);
        _meldeStatus(MessageStatusUpdate(
            messageId: m.id,
            chatId: m.chatId,
            status: MessageStatus.failed,
            at: DateTime.now().toUtc()));
        continue;
      }
      await _versucheZuSenden(m.chatId, p,
          eigeneNachricht: m.id,
          // Eine vorlaeufige war schon in der Luft: nicht noch einmal ueber
          // die Naehe, auch wenn der Relay mitten im Lauf wegfaellt.
          schonBeimRelay: m.schonBeimRelay || vorlaeufig,
          schonInDerNaehe: m.schonInDerNaehe,
          vorlaeufig: vorlaeufig);
    }

    await _sendeNachzueglern();

    // DER AUSGANG NACH DEN NACHRICHTEN, nicht davor: eine Reaktion oder
    // Bearbeitung kann sich auf eine Nachricht beziehen, die selbst noch
    // gerade nachgeschickt wird. Vor ihr angekommen, faende der Empfaenger
    // nichts, worauf sie zeigt, und verwuerfe sie.
    for (final a in chats.ausgang()) {
      if (!_einWegOffen) return;
      final Payload p;
      try {
        p = Payload.fromBytes(a.nutzlast);
      } on PayloadFormatException {
        // Von einer aelteren Fassung dieser App geschrieben und nicht mehr
        // lesbar. Liegenlassen hiesse, es bei jedem Verbinden erneut zu
        // versuchen — fuer immer.
        chats.trageAusDemAusgang(a.seq);
        continue;
      }
      await _versucheAusgang(a.seq, a.chatId, p, angelegt: a.angelegt);
    }
  }

  // ══════════════════════════════════════════════════════════════ Pruefnummer

  @override
  Future<SafetyNumber> getSafetyNumber(String contactId) async {
    _fordereKontakt(contactId);
    final store = _store!;
    // DIE 1 BLEIBT, UND SIE IST HIER KEINE GERAETEANGABE. `getIdentity` liest
    // `_state.identities[address.getName()]` (signal_store.dart) — die
    // Geraetenummer wird verworfen, dasselbe gilt fuer `saveIdentity`. Identitaeten liegen je ADRESSE, Sitzungen je
    // GERAETEPAAR, und genau diese Aufteilung ist fuer Mehrgeraete die
    // richtige: die Pruefnummer haengt am Identitaetsschluessel und aendert
    // sich nicht, wenn die Gegenstelle ein zweites Telefon dazustellt.
    final fremd =
        await store.getIdentity(ProtocolAddress(name: contactId, deviceId: 1));
    if (fremd == null) {
      throw UnknownContactException(
          '$contactId (noch keine Sitzung — erst eine Nachricht austauschen)');
    }

    final eigen = store.identity.rawPublicKey;
    final andere = SignalIdentityBridge.rawPublicKeyOf(fremd);

    final a = _fingerabdruck(eigen, myId);
    final b = _fingerabdruck(andere, contactId);
    // Sortiert, damit beide Seiten dieselbe Nummer sehen — sonst waere der
    // Vergleich am Telefon sinnlos.
    final digits = (a.compareTo(b) <= 0) ? '$a$b' : '$b$a';

    return SafetyNumber(
      contactId: contactId,
      digits: digits,
      // Beide oeffentlichen Schluessel, eigener zuerst. Der Abgleich
      // (SafetyNumber.passtZuQr) vergleicht also die Schluessel selbst, nicht
      // nur die 60 Ziffern daraus. Nichts davon ist geheim: der fremde
      // Schluessel steckt ohnehin in der Adresse.
      qrPayload: SafetyNumber.pruefQr(base64.encode(eigen), base64.encode(andere)),
    );
  }

  /// Signals Verfahren: 5200-mal SHA-512 ueber Schluessel und Adresse.
  ///
  /// Die vielen Durchgaenge sind kein Zierrat. Ohne sie koennte jemand
  /// Schluessel durchprobieren, bis einer eine Pruefnummer ergibt, die der
  /// echten aehnlich genug sieht, um beim Vorlesen durchzugehen. Mit 5200
  /// Durchgaengen kostet jeder Versuch so viel, dass sich das nicht lohnt.
  static const int _fingerabdruckRunden = 5200;

  static String _fingerabdruck(Uint8List schluessel, String adresse) {
    const sha = DartSha512();
    // Fassung 0, dann Schluessel, dann Adresse — wie in Signals
    // NumericFingerprintGenerator.
    final anhang = <int>[
      ...[0x00, 0x00],
      ...schluessel,
      ...utf8.encode(adresse),
    ];
    var h = Uint8List.fromList(sha.hashSync(anhang).bytes);
    for (var i = 1; i < _fingerabdruckRunden; i++) {
      h = Uint8List.fromList(sha.hashSync([...h, ...schluessel]).bytes);
    }

    return pruefziffern(h);
  }

  /// Merkt sich, dass der Nutzer die Pruefnummer verglichen hat (oder nimmt
  /// es zurueck). Nur auf diesem Geraet; die Gegenseite erfaehrt nichts.
  ///
  /// KEINE WARNUNG BEI EINEM NEUEN SCHLUESSEL, und das ist kein Versaeumnis:
  /// bei BitDM IST die Adresse der Schluessel (signal_store.dart,
  /// `getIdentity`/`saveIdentity`). Fuer eine Adresse gibt es genau einen,
  /// die Pruefnummer eines Kontakts kann sich also nie aendern. Ein anderer
  /// Schluessel ist eine andere Adresse und damit ein neuer, ungepruefter
  /// Kontakt.
  @override
  Future<void> setVerified(String contactId, bool verified) async {
    final k = _fordereKontakt(contactId);
    _chats!.speichereKontakt(k.copyWith(verified: verified));
  }

  // ═════════════════════════════════════════════════════════════ Lebenszyklus

  String _neueId() {
    final b = List.generate(16, (_) => _zufall.nextInt(256));
    return base64Url.encode(b).replaceAll('=', '');
  }

  /// Sagt dem Relay, dass dieses Geraet geht, bevor [wipeEverything] laeuft.
  ///
  /// KEHRT SOFORT ZURUECK. Der Rahmen ist beim Verlassen schon auf der
  /// Leitung; auf die Antwort wartet die Verbindung fuer sich, hoechstens
  /// [_abschiedsFrist], waehrend das Loeschen laeuft. Es haengt also nie
  /// daran, ob ein Relay antwortet. Ohne Verbindung geschieht nichts: dann
  /// vergisst der Relay das Geraet nach dreissig Tagen von selbst, wie bisher.
  ///
  /// NICHT AUF DEM PANIK-WEG und nicht bei der Fernloeschung: dort zaehlt
  /// allein, dass alles sofort weg ist.
  ///
  /// Die Geraeteliste bleibt, wie sie ist — sie ist signiert und gehoert allen
  /// Geraeten. Ein anderes Geraet nimmt dieses dort heraus.
  void verabschiedeVomRelay() {
    final r = _relay;
    if (r == null || !r.isConnected) return;
    // AUSGEHAENGT: was jetzt noch hereinkommt, gehoert zu einer Identitaet, die
    // gerade verschwindet.
    _relay = null;
    unawaited(_relayAbo?.cancel());
    _relayAbo = null;
    unawaited(() async {
      try {
        await r.meldeAb().timeout(_abschiedsFrist);
      } catch (_) {
        // Alter Relay, Abriss — das Loeschen laeuft ohnehin weiter.
      }
      try {
        await r.dispose();
      } catch (_) {}
    }());
  }

  static const Duration _abschiedsFrist = Duration(seconds: 2);

  /// Loescht Identitaet, Schluessel und Nachrichten — unwiderruflich.
  ///
  /// DIE REIHENFOLGE IST WICHTIG.
  ///   1. Was im Arbeitsspeicher steht, wie bei [lock]: bis zum ersten Warten
  ///      sind Datenbank und Schluessel zu.
  ///   2. Der Vermerk fuer den naechsten Start. Wird BitDM ab hier beendet,
  ///      bringt der es still zu Ende ([_holeLoeschenNach]).
  ///   3. Die Fachdatei. Mit App-Sperre liegt der Schluessel der Datenbank nur
  ///      dort, und ohne ihn ist sie Rauschen. Alte Anhaenge sind es nicht, sie
  ///      liegen im Klartext und kommen gleich danach, dann die Datenbank.
  ///   4. Der Schluesselspeicher des Systems ZULETZT. Bis 25.12.2026 kam er
  ///      zuerst, damit nie eine Datenbank mit vorhandenem Schluessel
  ///      liegen bleibt. Er antwortet aber, wann er will, und kann vorher nach
  ///      dem Passwort fragen; solange blieb alles andere liegen. Dass nichts
  ///      Lesbares bleibt, sichert jetzt der Vermerk.
  ///
  /// Dass die Bytes auf dem Flash-Speicher womoeglich noch physisch vorhanden
  /// sind, spielt keine Rolle, sobald der Eintrag weg ist: ohne den Schluessel
  /// sind sie Rauschen.
  ///
  /// [still]: Panik-Wort und Fernloeschung. Der Schluesselspeicher fragt dann
  /// nicht nach, wo sich das bestimmen laesst, und gewartet wird kaum
  /// ([stilleFrist]). Was offen bleibt, steht in [eintragBlieb].
  @override
  Future<void> wipeEverything({bool still = false}) {
    final lauf = _loescheAlles(still: still);
    _loeschLauf = lauf.then((_) {}, onError: (_) {});
    return lauf;
  }

  /// Der letzte Lauf von [wipeEverything]. Wirft nie. Wer etwas Neues anfaengt,
  /// wartet darauf, sonst raeumte er es gleich mit weg.
  Future<void>? _loeschLauf;

  /// So lange wartet das Loeschen auf den Schluesselspeicher, bevor es
  /// weitergeht. Auch der Start wartet nicht laenger.
  @visibleForTesting
  Duration schluesselFrist = const Duration(seconds: 2);

  /// Dasselbe bei Panik-Wort und Fernloeschung. Ein offener Schluesselspeicher
  /// ist lange vorher fertig, und auf einen anderen soll niemand warten.
  @visibleForTesting
  Duration stilleFrist = const Duration(milliseconds: 500);

  /// Und so lange am Ende, wenn sonst alles weg ist. Danach gilt es als
  /// gescheitert, damit niemand "alles geloescht" liest, solange der Eintrag
  /// noch dasteht.
  @visibleForTesting
  Duration schluesselGeduld = const Duration(seconds: 30);

  /// Das letzte Loeschen im Schluesselspeicher. Wirft nie.
  Future<void>? _eintragGeht;

  /// Ob der Eintrag im Schluesselspeicher noch zu loeschen ist.
  bool _eintragBlieb = false;
  bool get eintragBlieb => _eintragBlieb;

  /// Ob dabei alles weg soll (sonst nur die Identitaet, nach einer Abmeldung).
  bool _eintragGanz = false;

  /// Ob der Schluesselspeicher sich an "ohne Nachfrage" haelt und die Wallet
  /// gleich mitnimmt ([AlsGanzesLoeschbar.ganzUndStill]).
  bool get loeschtGanzUndStill {
    final s = secretStore;
    return s is AlsGanzesLoeschbar && (s as AlsGanzesLoeschbar).ganzUndStill;
  }

  /// Ob ein Eintrag offen ist, den [loescheEintragNochmal] ohne Nachfrage
  /// nachholt. Nach einer Abmeldung nicht: da geht nur ein Teil des Eintrags,
  /// und das laeuft ueber das Paket.
  bool get eintragGehtStill => _eintragBlieb && _eintragGanz && loeschtGanzUndStill;

  /// Ob von der Identitaet nur noch der Eintrag im Schluesselspeicher steht.
  bool get nurEintragBlieb => _eintragBlieb && _store == null && !_datenbankLiegtDa;

  bool get _datenbankLiegtDa {
    if (_imBrowser) return false;
    try {
      return File(databasePath).existsSync();
    } on FileSystemException {
      return true;
    }
  }

  /// Merkt sich ueber das Ende von BitDM hinaus, dass das Loeschen noch nicht
  /// fertig ist. WEDER NAME NOCH INHALT SAGEN, WAS HIER WAR: der Name kommt aus
  /// [restVermerk], drin steht das Salz der Datenbank ([_datenbankSalz]), und
  /// zwar umgekehrt, wenn alles weg soll ([_gekehrt]). Ohne die Datenbank
  /// daneben sind beide sechzehn zufaellige Bytes.
  File? get _loeschMerker => _imBrowser ? null : restVermerk(File(databasePath));

  /// Die ersten 16 Bytes der Datenbank. sqlite3mc legt dort das Salz ab: Zufall,
  /// je Datenbank ein anderer, und er bleibt, solange es dieselbe ist.
  /// null: es liegt keine da.
  Uint8List? _datenbankSalz() {
    final f = File(databasePath);
    if (!f.existsSync()) return null;
    final offen = f.openSync();
    try {
      final salz = offen.readSync(16);
      return salz.length == 16 ? salz : null;
    } finally {
      offen.closeSync();
    }
  }

  static Uint8List _gekehrt(Uint8List b) =>
      Uint8List.fromList([for (final x in b) x ^ 0xFF]);

  /// Legt den Vermerk fuer den naechsten Start hin. [ganz]: der loescht alles,
  /// sonst nur die Identitaet im Schluesselspeicher.
  void _vermerkeLoeschen({required bool ganz}) {
    final m = _loeschMerker;
    if (m == null) return;
    Uint8List? salz;
    try {
      salz = _datenbankSalz();
    } on FileSystemException {
      // Jemand haelt sie fest. Der Vermerk gilt dann, sobald sie weg ist.
    }
    if (salz != null && ganz) salz = _gekehrt(salz);
    try {
      m.writeAsBytesSync(salz ?? List.generate(16, (_) => _zufall.nextInt(256)),
          flush: true);
    } on FileSystemException {
      // Dann ohne: der naechste Start faende den Eintrag noch vor.
    }
  }

  /// Loescht den Eintrag im Schluesselspeicher. [ganz]: mit allem, was sonst
  /// darin steht; ohne Angabe wie beim letzten Mal.
  Future<void> _loescheEintrag({bool? ganz, bool still = false}) {
    _eintragBlieb = true;
    final alles = _eintragGanz = ganz ?? _eintragGanz;
    final s = secretStore;
    final lauf = Future<void>.sync(() => alles && s is AlsGanzesLoeschbar
        ? (s as AlsGanzesLoeschbar).loescheRest(still: still)
        : s.delete()).then<void>((_) {
      _eintragBlieb = false;
      // Hielt jemand die Datenbank oder einen Anhang fest, geht es beim
      // naechsten Start weiter.
      if (!alles || !_datenbankLiegtDa && !_dateienBlieben) _loescheMerker();
    });
    _eintragGeht = lauf.then((_) {}, onError: (_) {});
    return lauf;
  }

  void _loescheMerker() {
    final m = _loeschMerker;
    if (m == null) return;
    try {
      if (m.existsSync()) m.deleteSync();
    } on FileSystemException {
      // Laesst er sich nicht entfernen, dann vielleicht leeren: leer gilt er nicht.
      try {
        m.writeAsBytesSync(const [], flush: true);
      } on FileSystemException {
        // Neben einer anderen Datenbank gilt er nicht. Neben derselben schon,
        // danach sieht [_raeumeVermerk].
      }
    }
  }

  /// VOR DER RUECKKEHR AUF DIESELBE DATENBANK muss der Vermerk weg sein: beim
  /// naechsten Start gaelte er wieder ([_holeLoeschenNach]), und die eben
  /// zurueckgeholte Identitaet ginge mit. Bleibt er, wirft es
  /// [OrdnerFestException], bevor etwas angefangen ist.
  ///
  /// NUR BEIM WIEDERHERSTELLEN: wer neu anlegt, bekommt eine neue Datenbank.
  void _raeumeVermerk() {
    if (!_vermerkGiltHier) return;
    _loescheMerker();
    if (_vermerkGiltHier) throw const OrdnerFestException();
  }

  /// Ob ein Vermerk zu der Datenbank gehoert, die hier liegt. Laesst sich nicht
  /// nachsehen, gilt das als Ja.
  bool get _vermerkGiltHier {
    final m = _loeschMerker;
    if (m == null) return false;
    try {
      if (!m.existsSync()) return false;
      final hier = _datenbankSalz();
      if (hier == null) return false;
      final steht = m.readAsBytesSync();
      return _gleicheBytes(steht, hier) || _gleicheBytes(steht, _gekehrt(hier));
    } on FileSystemException {
      return true;
    }
  }

  /// Noch ein Versuch, wenn der Schluesselspeicher das Loeschen verweigerte.
  /// true: der Eintrag ist weg, oder hier ist laengst eine neue Identitaet.
  Future<bool> loescheEintragNochmal() async {
    await _loeschLauf;
    await _eintragGeht;
    if (!_eintragBlieb || _store != null) return true;
    try {
      await _loescheEintrag(still: true);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// VOR EINER NEUEN IDENTITAET: ein Loeschen, das noch laeuft, naehme sie sonst
  /// gleich wieder mit, und eines, das scheiterte, wird jetzt nachgeholt.
  ///
  /// SAGT DER SPEICHER WIEDER NEIN, geht es trotzdem weiter: der alte Eintrag
  /// wird dann ueberschrieben ([_legeEintragAn]). Nur wenn er gar nicht
  /// antwortet, nicht: das spaete Ja kaeme sonst nach dem Schreiben.
  Future<void> _wartAufLoeschen() async {
    await _loeschLauf;
    // DER REST VON VORHER, bevor es hier wieder Eigenes gibt: neben der neuen
    // Datenbank gilt der Vermerk nicht mehr.
    if (_dateienBlieben) _loescheAnhangOrdner();
    await _eintragGeht?.timeout(schluesselGeduld);
    if (!_eintragBlieb) return;
    try {
      await _loescheEintrag().timeout(schluesselGeduld);
    } on TimeoutException {
      rethrow;
    } catch (_) {
      // Siehe oben.
    }
  }

  /// Schreibt eine neue Identitaet, notfalls ueber einen alten Eintrag, der
  /// sich nicht loeschen liess.
  Future<void> _legeEintragAn(Uint8List entropie) async {
    // Vielleicht hat inzwischen ein weiterer Versuch angefangen.
    await _eintragGeht?.timeout(schluesselGeduld);
    final blieb = _eintragBlieb;
    _eintragBlieb = false;
    try {
      await secretStore.write(entropie);
    } catch (_) {
      _eintragBlieb = blieb;
      rethrow;
    }
    if (blieb) _loescheMerker();
  }

  /// Ob der Start gerade ein "Alles loeschen" zu Ende gebracht hat.
  bool get loeschenNachgeholt => _loeschenNachgeholt;
  bool _loeschenNachgeholt = false;

  /// Ob beim naechsten [initialize] ein "Alles loeschen" zu Ende geht. Sieht nur
  /// nach. Was vorher schon etwas anzeigen will, fragt hier.
  bool get loeschenOffen {
    final m = _loeschMerker;
    if (m == null || _store != null) return false;
    try {
      return m.existsSync() &&
          _vermerkGilt(m.readAsBytesSync(), _datenbankSalz()) == _Vermerk.alles;
    } on FileSystemException {
      return false;
    }
  }

  /// Was ein Vermerk neben der Datenbank mit dem Salz [hier] bedeutet. Neben
  /// einer anderen gilt er nicht: dann gehoert der Eintrag zu etwas Neuerem.
  _Vermerk _vermerkGilt(Uint8List steht, Uint8List? hier) {
    if (steht.length != 16) return _Vermerk.nichts;
    if (hier == null || _gleicheBytes(steht, _gekehrt(hier))) return _Vermerk.alles;
    return _gleicheBytes(steht, hier) ? _Vermerk.nurEintrag : _Vermerk.nichts;
  }

  /// BEIM START: wurde das letzte Loeschen nicht fertig, geht es jetzt zu Ende.
  /// Nach "Alles loeschen", Panik-Wort und Fernloeschung mit allen Dateien, nach
  /// einer Abmeldung nur der Eintrag im Schluesselspeicher: dort bleibt die
  /// Datenbank mit Absicht liegen.
  ///
  /// HAELT DEN START NICHT AUF. Die Dateien gehen ohne den Schluesselspeicher.
  /// Verweigert der das Loeschen oder antwortet er nicht, startet BitDM ohne
  /// Identitaet, und der Eintrag kommt spaeter dran ([loescheEintragNochmal])
  /// oder wird ueberschrieben ([_legeEintragAn]).
  Future<void> _holeLoeschenNach() async {
    if (_loeschLauf case final lauf?) await lauf;
    final m = _loeschMerker;
    if (m == null || _store != null) return;
    final _Vermerk was;
    try {
      if (!m.existsSync()) return;
      was = _vermerkGilt(m.readAsBytesSync(), _datenbankSalz());
    } on FileSystemException {
      return;
    }
    if (was == _Vermerk.nichts) return _loescheMerker();
    final ganz = was == _Vermerk.alles;
    if (ganz) {
      _loeschenNachgeholt = true;
      await _loescheAblagen((_, _) {});
    }
    try {
      await _loescheEintrag(ganz: ganz, still: true).timeout(schluesselFrist);
    } catch (_) {
      // Siehe oben.
    }
  }

  /// NUR BEIM LOESCHEN UND NACH EINER ABMELDUNG, nicht beim Sperren: was von den
  /// Kontakten jetzt noch in Merklisten steht, gehoert zu einer Identitaet, die es
  /// hier nicht mehr gibt. Es sind Bremsen, die ein Entsperren ueberdauern sollen
  /// (sonst kostete jedes eine Runde Anfragen beim Relay), und das zuletzt
  /// Geloeschte, das "Rueckgaengig" sonst noch sieben Sekunden festhielte.
  void _vergissFruehere() {
    _vergissGeloeschte();
    _listeGefragt.clear();
    _ebenGelesen.clear();
    _gruppeZuletzt.clear();
    _gestoert.clear();
    _erneuertAm.clear();
  }

  /// Wie viel von frueheren Kontakten noch im Arbeitsspeicher steht, je Merkliste.
  /// Nach dem Loeschen und nach einer Abmeldung nichts mehr.
  @visibleForTesting
  Map<String, int> get nochVonFrueher => {
        'geloeschte': _geloeschte == null ? 0 : 1,
        'listeGefragt': _listeGefragt.length,
        'ebenGelesen': _ebenGelesen.length,
        'ebenZugestellt': _ebenZugestellt.length,
        'gruppeZuletzt': _gruppeZuletzt.length,
        'gestoert': _gestoert.length,
        'erneuertAm': _erneuertAm.length,
        'listen': _listen.length,
        'stempelGefragt': _stempelGefragt.length,
        'relayKenntNicht': _relayKenntNicht.length,
        'buendelZuletzt': _buendelZuletzt.length,
        'gruppeDraussen': _gruppeDraussen.length,
        'platzVoll': _platzVoll.length,
      };

  Future<void> _loescheAlles({required bool still}) async {
    _vergissFruehere();
    _beitrittsTimer?.cancel();
    _beitrittsTimer = null;
    _bremsWecker?.cancel();
    _schreibWecker?.cancel();
    _vergissPlatz();
    _gruppeDraussen.clear();
    beendeHinzufuegen();
    final info = _infoSchluessel;
    if (info != null) info.fillRange(0, info.length, 0);
    _infoSchluessel = null;
    _geraeteSchluessel = null;
    _vergissListenZustand();
    _geraeteStand = ListenStand.unbekannt;
    _trenneNebenher();
    _eigener = null;
    _leitung.vergiss();
    // Die Geheimnisse sind aus der Identitaet gerechnet, die gleich faellt.
    // Sie stehenzulassen hiesse, nach dem Loeschen im Arbeitsspeicher noch
    // Werte zu haben, mit denen sich Kontakte wiedererkennen liessen. Der Funk
    // geht erst ganz am Ende aus, antwortet aber ab hier niemandem mehr.
    _vergissKontaktwissen();

    // JEDER SCHRITT FUER SICH. Was hier scheitert, haelt den Rest nicht auf;
    // gemeldet wird es am Ende, damit die Oberflaeche es noch einmal anbietet.
    Object? fehler;
    StackTrace? spur;
    void merke(Object e, StackTrace s) {
      fehler ??= e;
      spur ??= s;
    }

    try {
      _db?.close();
    } catch (e, s) {
      merke(e, s);
    }
    _db = null;
    _store = null;
    _chats = null;
    _signalRepo = null;
    // Die Klartextkopien liegen unter anhaenge/.klar und gehen unten mit dem
    // ganzen Ordner; hier nur Schluessel und Liste.
    _vergissRuheSchluessel();
    _klarDateien.clear();

    _vermerkeLoeschen(ganz: true);
    await _loescheAblagen(merke);

    final eintrag = _loescheEintrag(ganz: true, still: still);
    var laeuftNoch = false;
    try {
      await eintrag.timeout(still ? stilleFrist : schluesselFrist);
    } on TimeoutException {
      laeuftNoch = true;
    } catch (e, s) {
      merke(e, s);
    }

    // DER FUNK ZULETZT und mit Frist: das Telefon antwortet, wann es will.
    try {
      await _haltNahe().timeout(const Duration(seconds: 2));
    } catch (_) {
      // Ohne Identitaet hat er ohnehin nichts mehr zu sagen.
    }

    _leitung.vergiss();
    _setzeVerbindung(ConnectionState.disconnected);
    abgeholtBis = null;
    if (laeuftNoch && !still) {
      try {
        await eintrag.timeout(schluesselGeduld);
      } catch (e, s) {
        merke(e, s);
      }
    }
    // Auch nach einem Fehler: ohne Datenbank ist hier keine mehr.
    _hatIdentitaet = false;
    if (fehler != null) Error.throwWithStackTrace(fehler!, spur!);

    // IM BROWSER DIE DATEIEN ZULETZT, wenn alles andere schon getan ist. Dort
    // liegen sie nur verschluesselt, der Schluessel ist weg, und IndexedDB
    // antwortet, wann es will. Wirft nach einer Frist [BrowserDateienNochDa].
    await BrowserDateisystem.aktiv?.vernichte();
    if (_datenbankBlieb) throw const BrowserDateienNochDa('die Datenbank');
  }

  /// Ob IndexedDB die Datenbank beim letzten Loeschen nicht hergab. Nur im Browser.
  bool _datenbankBlieb = false;

  /// Alles, was auf der Platte liegt: Fachdatei, Anhaenge, Datenbank. Wartet
  /// nicht auf den Schluesselspeicher und wirft nicht; was scheitert, geht an
  /// [merke].
  Future<void> _loescheAblagen(void Function(Object, StackTrace) merke) async {
    final s = secretStore;
    if (s is AlsGanzesLoeschbar) await (s as AlsGanzesLoeschbar).loescheVorab();

    // DIE ANHAENGE GLEICH DANACH, noch vor der Datenbank.
    //
    // Fuer die Datenbankdateien gilt "ohne Schluessel sind sie Rauschen" —
    // fuer Anhaenge aus der Zeit vor dem 25.09.2026 gilt das GERADE NICHT: sie
    // liegen im Klartext. Und weil mit der Datenbank auch die Spalte `pfad`
    // verschwindet, findet sie hinterher kein Aufraeumlauf mehr. Bricht es
    // vorher ab, holt der naechste Start beides nach ([_holeLoeschenNach]).
    //
    // Die Oberflaeche verspricht "Identitaet, Kontakte und Nachrichten sofort
    // und unwiderruflich loeschen". Der Anhang IST der Inhalt der Nachricht.
    // Die Klartextkopien liegen unter Linux nicht mehr unter anhaenge/
    // (siehe [klarOrdnerFuer]) und gingen sonst beim Loeschen nicht mit.
    void raeume(void Function() was) {
      try {
        was();
      } on FileSystemException {
        // Weiter loeschen. Eine Datei, die sich nicht entfernen laesst, darf
        // den Rest nicht aufhalten — der Rest ist wichtiger.
      } on UnsupportedError {
        // Im Browser wirft `Platform`. Seine Dateien gehen ganz am Ende
        // ([BrowserDateisystem.vernichte]).
      }
    }

    _loescheAnhangOrdner();
    // Und auf Android der Zwischenspeicher der App (Kopien beim Versand,
    // bereinigte Bilder, Sicherungen auf dem Weg). Er liegt neben files/
    // und gehoert nur dieser App. NICHT auf dem Desktop: dort ist das
    // Zwischenverzeichnis das des ganzen Benutzers.
    raeume(() {
      final basis = File(databasePath).parent;
      if (!Platform.isAndroid ||
          basis.uri.pathSegments.where((s) => s.isNotEmpty).last != 'files') {
        return;
      }
      final cache = Directory('${basis.parent.path}/cache');
      if (!cache.existsSync()) return;
      for (final e in cache.listSync()) {
        raeume(() => e.deleteSync(recursive: true));
      }
    });
    // Dasselbe auf dem iPhone, wo der Behaelter der App ihr allein gehoert:
    // tmp (Kamera, gewaehlte Fotos) und Library/Caches. Jeder Ordner fuer sich.
    for (final ordner in [
      () => Directory.systemTemp,
      () => Directory('${File(databasePath).parent.parent.path}/Caches'),
    ]) {
      raeume(() {
        if (!Platform.isIOS) return;
        final d = ordner();
        if (!d.existsSync()) return;
        for (final e in d.listSync()) {
          raeume(() => e.deleteSync(recursive: true));
        }
      });
    }

    // Auf dem Geraet die drei Dateien, im Browser die Eintraege in IndexedDB
    // (sqlite_zugang_*.dart).
    try {
      _datenbankBlieb = !await loescheDatenbank(databasePath);
      // Nach "Alles loeschen" verraet die Startseite nicht, dass hier jemand war.
      _alteDatenImBrowser = false;
    } catch (e, s) {
      merke(e, s);
    }
    // NOCH EIN PAAR MAL, zusammen eine knappe halbe Sekunde: unter Windows
    // schauen Virenscanner und Suchindex kurz in jede Datei.
    for (var i = 1; _dateienBlieben && i < 4; i++) {
      await Future<void>.delayed(Duration(milliseconds: 70 * i));
      _loescheAnhangOrdner();
    }
  }

  /// Ob [_loescheAnhangOrdner] eine Datei nicht wegbekam: sie ist geschuetzt,
  /// oder unter Windows hat sie ein anderes Programm offen. Der Vermerk bleibt
  /// dann liegen ([_loescheEintrag]), und der naechste Start raeumt sie weg.
  ///
  /// GESAGT WIRD ES NUR NACH DEM KNOPF (notfall.dart, `_sagObRestBlieb`). Bis
  /// 25.12.2026 fiel ein solcher Rest niemandem auf: BitDM meldete, alles sei
  /// geloescht, und sah auch spaeter nicht mehr nach.
  bool get dateienBlieben => _dateienBlieben;
  bool _dateienBlieben = false;

  /// Die drei Ordner, in denen Dateien aus Nachrichten liegen.
  void _loescheAnhangOrdner() {
    var blieb = false;
    void weg(Directory Function() ordner) {
      try {
        final o = ordner();
        if (!o.existsSync()) return;
        try {
          o.deleteSync(recursive: true);
        } on FileSystemException {
          // DAS LOESCHEN EINES ORDNERS HOERT BEIM ERSTEN FEHLER AUF. Eine Datei,
          // die sich nicht entfernen laesst, darf die anderen nicht retten.
          _loescheEinzeln(o);
        }
        if (o.existsSync()) blieb = true;
      } on FileSystemException {
        blieb = true;
      } on UnsupportedError {
        // Im Browser wirft `Platform`. Seine Dateien gehen ganz am Ende
        // ([BrowserDateisystem.vernichte]).
      }
    }

    try {
      _raeumeKlartextAuf();
    } on Object {
      // Der ganze Ordner geht gleich mit.
    }
    weg(() => _klarOrdner);
    // Dazu die Sprachaufnahmen (SprachKanal.kt legt sie unter
    // filesDir/sprache ab) — bis 25.09.2026 ueberlebten sie jedes Loeschen,
    // unverschluesselt, auch die gesendeten Einmal-Nachrichten.
    for (final name in const ['anhaenge', 'sprache']) {
      weg(() => Directory('${File(databasePath).parent.path}/$name'));
    }
    _dateienBlieben = blieb;
  }

  /// Alles in [o], was geht, und [o] selbst, wenn nichts uebrig ist.
  static void _loescheEinzeln(Directory o) {
    for (final e in o.listSync(followLinks: false)) {
      if (e is Directory) {
        _loescheEinzeln(e);
      } else {
        try {
          e.deleteSync();
        } on FileSystemException {
          // Bleibt, siehe [dateienBlieben].
        }
      }
    }
    try {
      o.deleteSync();
    } on FileSystemException {
      // Es ist noch etwas darin.
    }
  }

  /// Hinterlegt beim Relay, wohin angestossen werden soll.
  ///
  /// Ohne Verbindung passiert NICHTS und es fliegt kein Fehler: ein Anstoss
  /// beschleunigt die Zustellung, er ist nie Voraussetzung dafuer. Wer hier
  /// wuerfe, machte den Verbindungsaufbau von etwas abhaengig, das auch
  /// fehlschlagen darf.
  /// Siehe [RelayClient.webPushSchluessel]. Null auch ohne Verbindung.
  String? get webPushSchluessel => _relay?.webPushSchluessel;

  @override
  Future<void> setPushEndpoint(String? endpoint) async {
    try {
      _relay?.setzePushEndpunkt(endpoint);
    } catch (_) {
      // Nicht verbunden. Beim naechsten Verbinden traegt die Oberflaeche ihn
      // erneut ein.
    }
  }

  /// Schliesst wieder ab, ohne etwas zu loeschen.
  ///
  /// Wichtig ist, WAS hier passiert: die Datenbankdatei wird geschlossen und
  /// die abgeleiteten Schluessel fallen aus dem Speicher. Eine Sperre, die nur
  /// den Bildschirm verdeckt, waere wertlos — die Datenbank laege weiter offen,
  /// und wer den Prozess lesen kann, kaeme daran vorbei.
  ///
  /// Die Verbindung zum Relay geht dabei mit. Das ist gewollt: solange die
  /// App zu ist, gibt es niemanden, der eine ankommende Nachricht
  /// entschluesseln koennte, und ein offener Draht waere nur ein Signal nach
  /// aussen, dass dieses Geraet gerade laeuft.
  @override
  Future<void> lock() async {
    _vergissGeloeschte();
    _beitrittsTimer?.cancel();
    _beitrittsTimer = null;
    _bremsWecker?.cancel();
    _bremsPause = bremsPauseAnfang;
    _schreibWecker?.cancel();
    _schreibPause = schreibPause;
    _vergissPlatz();
    _leitung.vergiss();
    _gruppeDraussen.clear();
    beendeHinzufuegen();
    final info = _infoSchluessel;
    if (info != null) info.fillRange(0, info.length, 0);
    _infoSchluessel = null;
    _geraeteSchluessel = null;
    _vergissListenZustand();
    // DATENBANK UND SCHLUESSEL FALLEN VOR DEM ERSTEN WARTEN, egal ob Relay
    // oder Funk noch antworten.
    _trenneNebenher();
    _eigener = null;
    _vergissKontaktwissen();
    _db?.close();
    _db = null;
    _store = null;
    _chats = null;
    _signalRepo = null;
    // DER ABLAGESCHLUESSEL UND ALLE ENTSCHLUESSELTEN KOPIEN. Eine Datei, die
    // gerade eine andere App offen hat ("oeffnen mit"), verliert sie damit —
    // gewollt: gesperrt heisst, es liegt kein Anhang mehr im Klartext da.
    _vergissRuheSchluessel();
    _raeumeKlartextAuf();
    // _hatIdentitaet bleibt stehen: es GIBT eine Identitaet, sie ist nur
    // gerade nicht zu haben. Die Oberflaeche unterscheidet daran den
    // Sperrbildschirm vom Onboarding.
    _setzeVerbindung(ConnectionState.disconnected);
    // Der Funk geht mit, aus demselben Grund wie die Verbindung: solange die
    // App zu ist, koennte niemand eine ankommende Nachricht entschluesseln,
    // und ein weiterlaufendes Leuchtfeuer waere nur ein Signal nach aussen,
    // dass dieses Geraet gerade da ist.
    await _haltNahe();
  }

  @override
  Future<void> dispose() async {
    unawaited(_lageAbo?.cancel());
    _vergissGeloeschte();
    _geraeuschTakt?.cancel();
    _abholWecker?.cancel();
    _beitrittsTimer?.cancel();
    _hinzufuegeTakt?.cancel();
    await _geraeteCtl.close();
    await _abgleich.wechsel.close();
    await _leitung.schliesse();
    await _raeumeVerbindungAb();
    await _nahAbo?.cancel();
    _nahAbo = null;
    await _nahPostAbo?.cancel();
    _nahPostAbo = null;
    await _nahDaAbo?.cancel();
    _nahDaAbo = null;
    _legeWeiterWeg();
    await _nah?.dispose();
    _nah = null;
    _nahStand = null;
    _db?.close();
    _db = null;
    _store = null;
    _chats = null;
    _signalRepo = null;
    _vergissRuheSchluessel();
    // Ein Kern, der die Sperre nie bekam, gehoert zu einem zweiten Fenster —
    // die Kopien dort sind nicht seine.
    if (_haeltInstanzSperre) {
      _raeumeKlartextAuf();
      _haeltInstanzSperre = false;
      InstanzSperre.gibFrei(databasePath);
    }
    await _connCtl.close();
    await _incoming.close();
    await _status.close();
    await _contacts.close();
    _geplantWecker?.cancel();
    _bremsWecker?.cancel();
    _schreibWecker?.cancel();
    _vergissPlatz();
    _gruppeDraussen.clear();
    await _verlaufWechsel.close();
    await _geplantWechsel.close();
    await _tippen.close();
    await _gruppenWechsel.close();
  }
}


/// Ich bin nicht mehr Mitglied dieser Gruppe — kein Netzproblem, sondern das
/// Ende dieses Versands. Siehe [RealMessengerCore._sendeAnGruppe].
class _KeinMitgliedMehr implements Exception {
  const _KeinMitgliedMehr();
}

/// Ob bei einem Versand etwas hinausgegangen sein KANN. Ein Fehlschlag allein
/// sagt das nicht ([Wegbescheid.beimRelay]).
class _Spur {
  bool vielleichtHinaus = false;
}

/// Welches Geraet eines Empfaengers einen Umschlag hat und welches nicht.
class _Geraetestand {
  _Geraetestand({this.nur, Set<int>? draussen}) : draussen = {...?draussen};

  /// Nur an diese Geraete; null heisst an alle.
  final Set<int>? nur;

  /// Beim Relay angenommen oder ueber die Naehe hinausgegangen.
  final Set<int> draussen;

  /// Vom Relay abgewiesen, weil dort kein Platz ist — oder noch in der Pause
  /// danach.
  final Set<int> voll = {};

  /// Aus einem anderen Grund liegengeblieben.
  final Set<int> liegt = {};

  bool get nurVolleFehlen =>
      draussen.isNotEmpty && voll.isNotEmpty && liegt.isEmpty;
}

/// Der Relay als Ausgang fuer die Wegwahl — eine duenne Huelle, sonst nichts.
///
/// [bereit] ist die einzige Aussage, die hier wirklich getroffen wird, und sie
/// entscheidet, ob Regel 2 aus wegwahl.dart ueberhaupt greift: nur ein
/// begonnener Versuch kann doppelt zustellen. Deshalb steht hier
/// `isConnected` und nicht bloss "es gibt ein Objekt" — nach einem
/// Leitungsabriss bleibt der Client stehen, und wer ihn dann fuer benutzbar
/// hielte, verboete der Naehe fuer immer das Einspringen. Genau das, wofuer
/// sie gebaut ist.
class _RelayAusgang implements Ausgang {
  const _RelayAusgang(this._relay, this._geraet, {this.ausdruecklich = false});

  final RelayClient? _relay;

  /// An welches Geraet der Adresse dieser Umschlag geht.
  final int _geraet;

  /// Auch Geraet 1 mit `to_device` — fuer eine Gegenstelle mit signierter
  /// Geraeteliste, deren Relay die Angabe also kennt.
  ///
  /// OHNE DIE ANGABE NIMMT DER RELAY DAS KLEINSTE GERAET, das es gerade gibt
  /// (relay_server.py, `ziel_geraet = kleinstes`) — der Rueckweg fuer alte
  /// Clients. Hat die Gegenstelle ihr Telefon verloren und die Liste auf ein
  /// Ersatzgeraet zurueckgesetzt, ist das kleinste Geraet das Ersatzgeraet:
  /// der Relay stellte ihm die Nachricht aus der alten Sitzung zu und
  /// bestaetigte sie, das Ersatzgeraet konnte sie nicht entschluesseln, und
  /// der Absender sah "gesendet" (QA-Bericht vom 18.11.2026). Mit der Angabe
  /// sagt der Relay "Zielgeraet unbekannt", die Liste wird nachgeladen, und
  /// die Nachricht geht an das neue Geraet ([_liefereNeuemGeraetNach]).
  final bool ausdruecklich;

  @override
  bool get bereit => _relay?.isConnected ?? false;

  /// Der Relay erreicht jeden oder keinen.
  @override
  bool bereitFuer(String an) => bereit;

  @override
  Future<void> schicke(String an, Uint8List umschlag) => _geraet == 1 &&
          !ausdruecklich
      // GERAET 1 GEHT UEBER DEN HEUTIGEN WEG, ohne `to_device` im Rahmen —
      // siehe RelayClient `geraeteKennung`. Das ist nicht nur
      // Rueckwaertsverträglichkeit: es ist auch der einzige Weg, der in den
      // Attrappen der bestehenden Tests existiert.
      ? _relay!.send(an, umschlag)
      : _relay!.sendeAnGeraet(an, _geraet, umschlag);
}

/// Kein Weg. Fuer die Naehe, solange sie nicht laeuft.
///
/// Lieber das als ein `null` in der Wegwahl: sie haette dann zwei Faelle zu
/// unterscheiden, wo es in Wirklichkeit nur einen gibt — dieser Weg ist nicht
/// benutzbar.
class _KeinAusgang implements Ausgang {
  const _KeinAusgang();

  @override
  bool get bereit => false;

  @override
  bool bereitFuer(String an) => false;

  @override
  Future<void> schicke(String an, Uint8List umschlag) =>
      throw StateError('dieser Weg ist nie bereit');
}

/// Die Ansicht auf den Kern, die der Verbindungstest bekommt.
class _KernUmgebung implements TestUmgebung {
  _KernUmgebung(this._k);

  final RealMessengerCore _k;

  @override
  Uri get relay => _k.relayUri;
  @override
  Uri get lager => _k.lagerUri;
  @override
  String? get eigeneAdresse => _k.isInitialized ? _k.myId : null;
  @override
  RelayClient? get relayClient => _k._relay;
  @override
  bool get nurNahbereich => _k._prefs.nurNahbereich;

  @override
  bool get naheAn => _k._prefs.naheAn;

  /// LAEUFT er, nicht: soll er laufen.
  ///
  /// FRUEHER STAND HIER `_nahStand != null`, UND DAS WAR FALSCH. Ein leerer
  /// Stand ist nicht null: wird der Nahbereich mit leerer Kontaktliste
  /// aufgesetzt, kehrt sein `starte` sofort um (richtig so — eine Werbung aus
  /// reinen Fuellbytes waere Funkverkehr fuer nichts), und `_setzeNaheAuf`
  /// vermerkte trotzdem einen Stand. Die Diagnose meldete daraufhin "laeuft",
  /// waehrend nachweislich keine einzige Werbung auf Sendung ging.
  ///
  /// Am 27.07.2026 auf einem echten Geraet genau so beobachtet — und der
  /// Bildschirm, der den Fehler haette zeigen sollen, war es, der ihn
  /// verdeckt hat.
  ///
  /// Gefragt wird jetzt den, der es weiss: den Nahbereich selbst.
  @override
  bool get naheLaeuft => _k._nah?.laeuft == true;

  @override
  int get naheKontakte => _k._nah == null ? 0 : _k._nahKontakteZahl;

  @override
  int get naheInReichweite => _k._nah?.inReichweite.length ?? 0;

  @override
  SocksZiel? get torProxy => Netzweg.proxy;

  @override
  HttpClient httpClient() => Netzweg.httpClient();

  /// EIN EIGENER CLIENT je Lauf und nicht der des Kerns: der Test wirft ihn
  /// am Ende weg, und ein laufender Anhang-Versand soll davon nichts merken.
  @override
  LagerClient lagerClient() => neuesLager(_k.lagerUri);
}

/// Die Dateien aus einer Sicherung, waehrend sie gelesen wird: jede liegt
/// verschluesselt neben den Anhaengen, wie jeder andere Anhang, als ".teil", bis
/// feststeht, dass die Sicherung echt ist und wer sie braucht.
class _EingespielteDateien {
  _EingespielteDateien(this._ordner);

  final Directory _ordner;
  Uint8List wurzel = Uint8List(0);
  final _teile = <int, File>{};
  RuheSchreiber? _offen;
  int? _nummer;

  /// Siehe [DateienSieb.nimm]. Eine Datei, die sich nicht ablegen laesst, fehlt
  /// nachher; die Nachrichten kommen trotzdem.
  Future<void> nimm(int nummer, List<int>? stueck) async {
    try {
      if (nummer != _nummer) {
        await _schliesse();
        _nummer = nummer;
        await _ordner.create(recursive: true);
        final teil = File('${_ordner.path}$pfadTrenner'
            '.einspielen-${DateTime.now().microsecondsSinceEpoch}-$nummer.teil');
        _offen = await RuheSchreiber.oeffne(teil, wurzel);
      }
      if (stueck == null) throw const FormatException('kein base64');
      await _offen?.schreibe(stueck);
    } catch (_) {
      final s = _offen;
      _offen = null;
      await s?.verwirf();
    }
  }

  Future<void> _schliesse() async {
    final s = _offen;
    _offen = null;
    if (s == null) return;
    try {
      await s.schliesse();
      _teile[_nummer!] = s.ziel;
    } catch (_) {
      await s.verwirf();
    }
  }

  /// Nach dem Lesen: alles zu.
  Future<void> beende() => _schliesse();

  File? fertig(int nummer) => _teile[nummer];

  /// Weg mit allem, was keinen Platz als Anhang fand.
  Future<void> raeume() async {
    final s = _offen;
    _offen = null;
    await s?.verwirf();
    wurzel.fillRange(0, wurzel.length, 0);
    for (final f in _teile.values) {
      try {
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
  }
}
