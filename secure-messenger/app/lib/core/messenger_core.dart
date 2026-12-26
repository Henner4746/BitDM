// messenger_core.dart
// =====================================================================
//  THE CONTRACT between Person A (UI) and Person B (crypto/backend).
//  FROZEN v1 — change only by mutual agreement.
//
//  * Person A builds the UI against THIS interface + FakeMessengerCore.
//  * Person B implements RealMessengerCore (libsignal + WebSocket + storage).
//  * Neither edits the other's files. This file changes only together.
//
//  Import this one file to get everything (models + errors are re-exported).
// =====================================================================

import 'dart:io';
import 'dart:typed_data';

import 'chat_vorschau.dart';
import 'gruppen_hinweise.dart';
import 'models.dart';
import 'zahlung/zahlungsanfrage.dart';
import 'zahlung/zahlungsbeleg.dart';

export 'models.dart';
export 'errors.dart';
export 'gruppen_hinweise.dart';
export 'chat_vorschau.dart' show ChatVorschau;
export 'zahlung/zahlungsanfrage.dart'
    show Zahlungsanfrage, Waehrung, ZahlungsFehler, ZahlungsPruefung, LightningRechnung;
export 'zahlung/zahlungsbeleg.dart' show Zahlungsbeleg;
export 'store/sicherung.dart' show SicherungPasstNichtException;
export 'anhang/ruhe_datei.dart' show RuheDateiKaputt, RuheDateiZuGross;
export 'spitzname.dart' show Spitzname;

/// Max UTF-8 byte length of a single text message.
const int kMaxTextBytes = 4096;

/// Bis zu dieser Groesse behaelt BitDM eine eigene Kopie von dem, was man
/// sendet. Ein grosser Versand soll nicht den Platz verdoppeln.
const int eigeneKopieBis = 50 * 1024 * 1024;

/// Number of words in a recovery phrase (BIP39, 128 bits of entropy).
const int kRecoveryPhraseWords = 12;

/// Wie lange nach dem Absenden eine eigene Nachricht noch bearbeitet werden
/// darf, und wie oft. Die Zahlen sind Signals (support.signal.org, "Edit
/// Message"): Bearbeiten ist zum Ausbessern da, nicht zum Umschreiben der
/// Vergangenheit.
const Duration kBearbeitungsFrist = Duration(hours: 24);
const int kMaxBearbeitungen = 10;

/// Wie lange "fuer alle loeschen" angeboten wird — ebenfalls Signals Frist.
const Duration kWiderrufsFrist = Duration(hours: 24);

/// So lange laesst sich "Fuer mich loeschen" zuruecknehmen.
const Duration rueckholFrist = Duration(seconds: 7);

abstract class MessengerCore {
  // ------------------------------------------------------------- identity
  //
  // NOTE ON THE LIFECYCLE (changed 2026-07-25, see PLAN.md §2):
  // `initialize()` used to create an identity on first launch. That is wrong
  // once recovery phrases exist: the user must first CHOOSE between "new
  // identity" and "restore from phrase", and that choice happens in the UI.
  // Silently creating one would leave a user who wanted to restore already
  // holding a different identity.
  //
  // The flow is therefore:
  //     initialize()            -> false  (no identity yet)
  //        UI shows welcome screen
  //        -> createIdentity()      (new)      -> show the 12 words
  //        -> restoreIdentity(...)  (restore)
  //     initialize()            -> true   (identity loaded, go to chats)

  /// Open local storage and load an existing identity if there is one.
  /// Does NOT create anything. Idempotent.
  ///
  /// Returns `true` if an identity was loaded (proceed to the app), `false` if
  /// none exists yet (show onboarding).
  /// Throws `StorageException`.
  Future<bool> initialize();

  /// True once an identity is loaded — i.e. [initialize] returned true, or
  /// [createIdentity] / [restoreIdentity] completed.
  bool get isInitialized;

  /// Whether local storage already holds an identity. Cheap, synchronous
  /// snapshot of what [initialize] returned.
  bool get hasIdentity;

  /// The own address ("long number") to share so others can add you.
  /// Throws `NotInitializedException` if read before an identity exists.
  String get myId;

  /// Create a BRAND NEW identity and persist it.
  ///
  /// Returns the [kRecoveryPhraseWords]-word recovery phrase. The UI MUST show
  /// it and make the user write it down — it is the only way back after losing
  /// the device, and it cannot be recovered afterwards from anywhere else.
  ///
  /// Throws `StateError` if an identity already exists (call [initialize]
  /// first), `StorageException`, `CryptoException`.
  Future<List<String>> createIdentity();

  /// Restore an identity from a recovery phrase and persist it.
  /// Returns the resulting [myId].
  ///
  /// The old device (if any) keeps working until it next connects; the server
  /// hands out the newest prekeys, so "last restore wins". Message history is
  /// NOT restored — only the identity and, with it, the ability to be reached.
  ///
  /// Throws `InvalidRecoveryPhraseException` if the phrase fails its checksum,
  /// `StateError` if an identity already exists, `StorageException`.
  Future<String> restoreIdentity(List<String> words);

  /// Cheap, OFFLINE check of a recovery phrase (word list + checksum).
  /// The UI calls this to validate the input fields before [restoreIdentity].
  bool isValidRecoveryPhrase(List<String> words);

  /// The recovery phrase of the current identity, for "show my phrase" in
  /// settings. Guard this behind device authentication in the UI.
  /// Throws `NotInitializedException`, `StorageException`.
  Future<List<String>> getRecoveryPhrase();

  /// Cheap, OFFLINE format + checksum check of a peer address (no network).
  /// The UI calls this to validate the paste field before [addContact].
  bool isValidAddress(String address);

  // ----------------------------------------------------------- connection
  /// Open and authenticate the link to the relay/key server.
  /// Does NOT throw on network failure — progress/failure is reported via
  /// [connectionStateChanges] / [connectionState]. Throws only
  /// `NotInitializedException`.
  Future<void> connect();

  /// Close the server link. Safe to call when already disconnected.
  Future<void> disconnect();

  /// Current link state (synchronous snapshot).
  ConnectionState get connectionState;

  /// Broadcast stream of link-state transitions. Does NOT replay the current
  /// value on listen — read [connectionState] once, then listen.
  Stream<ConnectionState> get connectionStateChanges;

  // ------------------------------------------------------------- contacts
  /// All active + pending contacts, newest first.
  Future<List<Contact>> getContacts();

  /// Add a peer by address and send a contact request.
  /// Returns the new contact in `ContactState.outgoingPending`.
  /// A peer whose request is already waiting (`incomingPending`) is accepted
  /// instead and returned `active`; any other known contact is returned
  /// unchanged.
  /// Throws `InvalidAddressException`, `NotInitializedException`.
  Future<Contact> addContact(String address, {String? displayName});

  /// Accept an incoming request (contact in `ContactState.incomingPending`).
  /// Throws `UnknownContactException`.
  Future<void> acceptRequest(String contactId);

  /// Decline/ignore an incoming request.
  Future<void> declineRequest(String contactId);

  /// Remove a contact locally and tear down the session. Unilateral, no confirm.
  Future<void> removeContact(String contactId);

  /// Broadcast stream of contact-side events (incoming request, request
  /// accepted by peer, declined, removed). See [ContactEvent].
  Stream<ContactEvent> get contactEvents;

  // ----------------------------------------------------------- Blockieren
  //
  // Hinzugekommen 2026-12-20 (Paket "blockieren", winget-Richtlinie 2.12).
  // NUR AUF DIESEM GERAET: weder der Relay noch die Gegenstelle noch die
  // eigenen anderen Geraete erfahren davon.

  /// Blockiert [adresse]: was von ihr kommt — Nachrichten, Anfragen,
  /// Quittungen —, verwirft der Kern ab jetzt still. Nichts wird gespeichert,
  /// nichts gemeldet, und es geht nichts an sie zurueck.
  ///
  /// Ist sie ein Kontakt (auch eine offene Anfrage), verschwindet er samt
  /// Verlauf und Anhaengen von diesem Geraet — wie bei [removeContact], aber
  /// OHNE Absage: das ist "Ablehnen und blockieren". In gemeinsamen Gruppen
  /// bleibt sie Mitglied; ihre Nachrichten dort kommen nicht mehr an, ihre
  /// Aenderungen am Gruppenstand schon (sonst liefe die Gruppe auseinander).
  ///
  /// Wirft `InvalidAddressException` (auch fuer die eigene Adresse) und
  /// `NotInitializedException`.
  Future<void> blockiere(String adresse);

  /// Hebt die Blockierung auf. Ein entfernter Kontakt kommt dadurch nicht
  /// zurueck; die Adresse kann aber wieder schreiben und anfragen. Auch
  /// [addContact] hebt sie auf — wer eine Adresse selbst hinzufuegt, will
  /// von ihr hoeren.
  Future<void> hebeBlockierungAuf(String adresse);

  /// Die blockierten Adressen, in der Reihenfolge des Blockierens.
  Future<List<BlockierteAdresse>> getBlockierte();

  // ------------------------------------------------------------- messages
  /// Local history for a conversation, oldest → newest.
  /// Throws `UnknownContactException`.
  Future<List<Message>> getMessages(String contactId, {int limit = 50, DateTime? before});

  /// Encrypt + send a text message. Returns immediately with the stored
  /// [Message] in `MessageStatus.sending`; later transitions arrive on
  /// [messageStatusUpdates]. Encryption/session setup happen internally.
  /// Throws `UnknownContactException`, `MessageTooLargeException`,
  /// `NotInitializedException`.
  ///
  /// [antwortAuf] nennt die Nachricht, auf die geantwortet wird. Es reist nur
  /// die Kennung, kein Zitat (siehe Payload.antwortAuf).
  ///
  /// [um] plant die Nachricht: sie wird sofort gespeichert und geht zu diesem
  /// Zeitpunkt hinaus (oder beim ersten Verbinden danach). Ihre Verfasszeit
  /// ist dann [um], nicht jetzt — die Gegenstelle soll sie dort einsortieren,
  /// wo sie hingehoert.
  ///
  /// [geheim]: der Text verschwindet nach der Zustellung aus dem eigenen
  /// Verlauf und geht nicht an die eigenen Zweitgeraete (Teile der zwoelf
  /// Woerter fuer Vertrauenskontakte). Sie geht immer OHNE Selbstloesch-Frist
  /// hinaus, auch wenn der Chat eine hat: der Freund soll sie aufheben.
  ///
  /// [weitergeleitet]: der Text stammt aus einer anderen Unterhaltung. Es
  /// reist nur der Vermerk (Payload.weitergeleitet), nie der alte Absender.
  Future<Message> sendMessage(String contactId, String text,
      {String? antwortAuf,
      DateTime? um,
      bool geheim = false,
      bool weitergeleitet = false});

  // ------------------------------------------ reactions, edits, deletions

  /// Setzt die eigene Reaktion auf eine Nachricht; null oder leer nimmt sie
  /// zurueck. Je Person und Nachricht eine, eine neue ersetzt die alte.
  ///
  /// Geht auch ohne Verbindung: sie wartet im Ausgang.
  Future<void> reagiere(String contactId, String messageId, String? zeichen);

  /// Nachrichtenkennung → wer → Zeichen, fuer eine ganze Unterhaltung.
  Future<Map<String, Reaktionen>> getReaktionen(String contactId);

  /// Aendert den Text einer EIGENEN Textnachricht.
  ///
  /// Wirft `BearbeitungNichtMoeglichException`, wenn die Nachricht nicht
  /// eigene Text ist, widerrufen wurde, aelter als [kBearbeitungsFrist] ist
  /// oder schon [kMaxBearbeitungen] Mal bearbeitet wurde.
  Future<Message> bearbeite(String contactId, String messageId, String neuerText);

  /// "Fuer alle loeschen" — nur eigene Nachrichten, nur innerhalb von
  /// [kWiderrufsFrist]. Wirft sonst `BearbeitungNichtMoeglichException`.
  Future<void> widerrufe(String contactId, String messageId);

  /// Schickt eine Umfrage. Wirft [ArgumentError], wenn sie nicht taugt (zu
  /// wenige oder zu viele Antworten, zu lang).
  Future<Message> sendeUmfrage(String contactId, Umfrage umfrage,
      {String? antwortAuf});

  /// Schickt eine Zahlungsanfrage: Empfangsadresse oder Rechnung, wahlweise
  /// mit Betrag und Notiz (lib/core/zahlung/zahlungsanfrage.dart). Wirft
  /// [ArgumentError], wenn sie nicht taugt.
  ///
  /// BitDM verwahrt dabei nichts und fragt nichts ab — es schickt nur die
  /// Angaben, die der Nutzer eingegeben hat.
  Future<Message> sendeZahlungsanfrage(String contactId, Zahlungsanfrage anfrage,
      {String? antwortAuf});

  /// Schickt einen Zahlungsbeleg (txid, Betrag, Adresse) — nach einer Zahlung
  /// aus der eingebauten Wallet.
  Future<Message> sendeZahlungsbeleg(String contactId, Zahlungsbeleg beleg,
      {String? antwortAuf});

  /// Gibt die eigene Stimme ab; leer zieht sie zurueck.
  Future<void> stimme(String contactId, String umfrageId, List<int> auswahl);

  /// Beendet die eigene Umfrage: danach zaehlt keine Stimme mehr. Wirft
  /// [BearbeitungNichtMoeglichException] bei einer fremden oder beendeten.
  Future<void> beendeUmfrage(String contactId, String umfrageId);

  /// Umfrage → wer → Auswahl, fuer eine ganze Unterhaltung.
  Future<Map<String, Stimmen>> getStimmen(String contactId);

  /// Heftet eine Nachricht oben an ([an]) oder loest sie — fuer beide Seiten.
  /// Hoechstens drei je Unterhaltung; die vierte verdraengt die aelteste.
  Future<void> hefteAn(String contactId, String messageId, bool an);

  /// "Fuer mich loeschen" — jede Nachricht, nur auf diesem Geraet.
  Future<void> loescheFuerMich(String contactId, String messageId);

  /// Markiert eine Nachricht mit einem Stern ([an]) oder nimmt ihn. Nur auf
  /// diesem Geraet, die Gegenstelle erfaehrt nichts.
  Future<void> setzeStern(String contactId, String messageId, bool an);

  /// Alle markierten Nachrichten, zuletzt markierte zuerst.
  Future<List<Message>> sterne();

  /// Einzelne Nachrichten von [contactId], egal wie alt: die mit einer Kennung
  /// aus [ids] und dazu alle angehefteten. Fuer Zitate und die Leiste
  /// "Angeheftet", deren Nachricht vor dem geladenen Teil steht.
  Future<List<Message>> getEinzelne(String contactId, Set<String> ids);

  /// Schickt eine eigene, gescheiterte Nachricht noch einmal los — dieselbe,
  /// mit derselben Kennung und derselben Stelle im Verlauf. Kam sie doch schon
  /// an, erkennt die Gegenseite sie daran wieder.
  ///
  /// false: daran ist nichts mehr zu wiederholen (nicht gescheitert, oder ein
  /// Anhang, zu dem hier nichts mehr liegt).
  Future<bool> sendeErneut(String contactId, String messageId);

  /// Meldet die Unterhaltung (Kontaktadresse), deren Verlauf sich geaendert
  /// hat, OHNE dass eine neue Nachricht dazukam: bearbeitet, widerrufen,
  /// Reaktion gesetzt. Die Oberflaeche laedt diese Unterhaltung dann neu.
  Stream<String> get verlaufGeaendert;

  /// Sucht in allen Textnachrichten (oder nur in [contactId]), neueste zuerst.
  /// Nur lokal — es gibt keinen Server, den man fragen koennte.
  Future<List<Message>> suche(String text, {String? contactId, int limit = 100});

  /// Sagt der Gegenstelle, dass hier gerade getippt wird ([tippt]) oder
  /// nicht mehr. Tut NICHTS, wenn die Anzeige aus ist, keine Verbindung
  /// besteht, der Relay keine fluechtigen Rahmen kennt oder es noch keine
  /// Sitzung gibt — eine Tipp-Meldung ist nie ein Grund, ein Schluesselbuendel
  /// zu holen.
  Future<void> meldeTippen(String contactId, bool tippt);

  /// Tipp-Meldungen der Gegenstellen, nur wenn die eigene Anzeige an ist.
  Stream<TippMeldung> get tippen;

  /// Eigene Loeschfrist fuer eine Unterhaltung: null folgt der
  /// Grundeinstellung, [Duration.zero] heisst "hier nie".
  Future<void> setzeChatFrist(String contactId, Duration? frist);

  /// Der Verlauf als verschluesselte Datei — Kontakte, Nachrichten,
  /// Reaktionen, Stimmen, Anleitungen der Anhaenge; KEINE Schluessel und
  /// Sitzungen (siehe lib/core/store/sicherung.dart). Aufgehen tut sie nur
  /// mit denselben zwoelf Woertern.
  ///
  /// [mitDateien]: die geholten Anhaenge selbst kommen mit — hoechstens
  /// [Sicherung.dateienGrenze] zusammen; was darueber liegt, bleibt draussen
  /// (Einmal-Ansichten immer).
  Future<Uint8List> erstelleSicherung({bool mitDateien = false});

  /// Spielt eine Sicherung ein, ohne Vorhandenes zu ueberschreiben. Rueckgabe:
  /// wie viele Nachrichten dazukamen. Wirft `SicherungPasstNichtException`,
  /// wenn sie zu einer anderen Identitaet gehoert oder beschaedigt ist.
  Future<int> spieleSicherungEin(Uint8List daten);

  /// Legt die Unterhaltung "Notizen" an, falls es sie noch nicht gibt, und
  /// gibt ihre Kennung zurueck — die eigene Adresse.
  ///
  /// Was dort geschrieben wird, geht an niemanden; es wird nur an die eigenen
  /// anderen Geraete gespiegelt (wie bei Signals "Notiz an mich").
  Future<String> oeffneNotizen();

  // ---------------------------------------------------------------- Gruppen

  /// Legt eine Gruppe an; [mitglieder] muessen aktive Kontakte sein. Man
  /// selbst ist Admin. Wirft [ArgumentError], wenn es zu viele sind oder der
  /// Name nicht taugt.
  ///
  /// Alle Nachrichten-Methoden oben nehmen die Gruppenkennung wie eine
  /// Kontaktadresse: getMessages, sendMessage, sendeAnhang, reagiere, ...
  Future<Gruppe> legeGruppeAn(String name, List<String> mitglieder);

  Future<List<Gruppe>> getGruppen();

  /// Fernloeschung durch Vertrauenskontakte (siehe [Fernloeschung]).
  Future<Fernloeschung> getFernloeschung();
  Future<void> setzeFernloeschung(Fernloeschung f);

  /// Bittet [contactId], sich zu loeschen — als dessen Vertrauenskontakt.
  /// false: gespeichert, geht aber erst hinaus, wenn die Verbindung wieder da ist.
  Future<bool> sendeLoeschanfrage(String contactId);

  /// Meldet, wenn genug Vertrauenskontakte gebeten haben (mit Faelligkeit).
  Stream<Fernloeschung> get fernloeschungAusgeloest;

  /// Ob ein Fernloesch-Codewort gesetzt ist (siehe fern_codewort.dart).
  Future<bool> hatFernCodewort();

  /// Setzt das Codewort — oder nimmt es weg, wenn [wort] null ist. Gespeichert
  /// wird nur ein gesalzener Hash. Wirft [ArgumentError], wenn das Wort nach
  /// dem Normalisieren kuerzer als `FernCodewort.minLaenge` ist.
  ///
  /// Eine Textnachricht, die dazu passt und von einem aktiven Vertrauten
  /// kommt, zaehlt wie eine Loeschanfrage und landet NICHT im Verlauf.
  Future<void> setzeFernCodewort(String? wort);

  /// Die neueste veroeffentlichte App-Fassung laut Relay, oder null, solange
  /// er es nicht gesagt hat (aeltere Relays sagen es nie).
  String? get neuesteFassung;

  /// Meldet nach jeder Anmeldung [neuesteFassung], auch null: dann nennt der
  /// Relay keine, oder keine mehr.
  Stream<String?> get neuesteFassungGemeldet;

  /// Welche Mitglieder eine eigene Gruppennachricht schon haben.
  Future<Set<String>> zugestelltAn(String gruppe, String messageId);

  /// An wen eine eigene Gruppennachricht ging: die Mitglieder beim Senden,
  /// ohne einen selbst. null, wenn es dazu nichts gibt (vor dem 22.12.2026
  /// geschrieben, oder nicht von hier).
  Future<Set<String>?> empfaengerVon(String gruppe, String messageId);

  /// Wer eine Gruppe, die man selbst verwaltet, noch nicht bestaetigt hat:
  /// Gruppenkennung → Adresse → seit wann. Entweder ist sein Geraet aus, oder
  /// er hat einen nicht in den Kontakten; dann nimmt es die Gruppe nicht an.
  Future<Map<String, Map<String, DateTime>>> getGruppenWartende();

  /// Wer aus einer Gruppe SELBST ausgetreten und seitdem nicht wieder
  /// aufgenommen ist: Gruppenkennung → Adressen. Wer entfernt wurde, steht
  /// nicht darin. Nur, was DIESES Geraet mitbekommen hat; nur oertlich.
  Future<Map<String, List<String>>> getAusgetretene();

  /// Verteilerlisten — nur oertlich, der Relay erfaehrt nichts.
  Future<List<Verteiler>> getVerteiler();
  Future<void> speichereVerteiler(List<Verteiler> liste);

  /// Angefangene Nachrichten je Unterhaltung. Nur hier, in der
  /// verschluesselten Ablage; sie gehen in keine Sicherung und auf kein
  /// anderes Geraet.
  Future<Map<String, Entwurf>> getEntwuerfe();

  /// null: nichts mehr angefangen.
  Future<void> speichereEntwurf(String contactId, Entwurf? entwurf);

  /// Geplante Nachrichten einer Unterhaltung, deren Zeit noch nicht da ist,
  /// die naechste zuerst.
  Future<List<Message>> getGeplante(String contactId);

  /// Verschiebt eine geplante Nachricht auf [um], ohne [um] geht sie gleich
  /// hinaus. false: sie ist inzwischen schon draussen, vielleicht unterwegs oder
  /// geloescht. Ist ihre Zeit um, sie aber sicher noch hier, geht es weiter.
  Future<bool> verschiebeGeplante(String contactId, String messageId, DateTime? um);

  /// Wie [loescheFuerMich], aber nur, solange eine geplante Nachricht SICHER noch
  /// hier ist, auch nach ihrer Zeit. false: sie ist schon draussen oder kann
  /// unterwegs sein, und nichts wurde geloescht.
  Future<bool> loescheGeplante(String contactId, String messageId);

  /// Holt zurueck, was das letzte [loescheFuerMich] wegnahm — solange dessen
  /// Dateien noch da sind ([rueckholFrist]). false: zu spaet.
  Future<bool> holeGeloeschteZurueck(String contactId, String messageId);

  /// Loescht alle Nachrichten einer Unterhaltung auf diesem Geraet, auch
  /// geplante und nicht gesendete. Kontakt, Gruppe und Sitzung bleiben.
  Future<void> leereChat(String contactId);

  /// Nur der Admin. Neue muessen aktive Kontakte sein.
  Future<void> fuegeZuGruppeHinzu(String gruppeId, List<String> neue);

  /// Nur der Admin.
  Future<void> entferneAusGruppe(String gruppeId, String mitglied);

  /// Nur der Admin.
  Future<void> benenneGruppe(String gruppeId, String name);

  /// Austreten. Der Verlauf bleibt lesbar; schreiben geht danach nicht mehr.
  Future<void> verlasseGruppe(String gruppeId);

  /// Loescht eine Gruppe, in der man nicht mehr ist, samt Verlauf und
  /// Anhaengen — nur auf diesem Geraet. Wirft
  /// [BearbeitungNichtMoeglichException], solange man noch dabei ist.
  Future<void> loescheGruppe(String gruppeId);

  /// Wie der Nutzer Gruppenmitglieder nennt, die nicht in seinen Kontakten
  /// stehen (Adresse → Name). Nur auf diesem Geraet, wie [setzeSpitzname].
  Future<Map<String, String>> getMitgliedsNamen();
  Future<void> setzeMitgliedsName(String adresse, String? name);

  /// Eine Gruppe ist entstanden oder hat sich geaendert.
  Stream<String> get gruppenGeaendert;

  /// Die grauen Zeilen im Verlauf der Gruppe — wer dazukam, ging, entfernt
  /// wurde, wie sie jetzt heisst (siehe gruppen_hinweise.dart). Aelteste
  /// zuerst. Nur, was dieses Geraet selbst erfahren hat; eine unbekannte
  /// Gruppe hat keine. Geaendert wird mit [gruppenGeaendert] gemeldet.
  Future<List<GruppenHinweis>> getGruppenHinweise(String gruppeId);

  /// Anheften und archivieren (auch auf den eigenen anderen Geraeten),
  /// stummschalten (nur auf diesem).
  Future<void> setzeOrdnung(String contactId,
      {bool? angeheftet, bool? archiviert, bool? stumm});

  /// Gibt einem Kontakt einen Namen, den nur man selbst sieht — oder
  /// nimmt ihn weg ([name] null oder leer). Geglaettet wird mit
  /// `Spitzname.bereinigt`.
  ///
  /// NICHT AN DIE GEGENSTELLE und nicht im Klartext an den Relay. Die eigenen
  /// anderen Geraete bekommen ihn verschluesselt (eigene_geraete.dart).
  /// Wirft [UnknownContactException] fuer eine Adresse, die kein Kontakt ist
  /// (auch fuer eine Gruppe).
  Future<void> setzeSpitzname(String contactId, String? name);

  /// Broadcast stream of newly received, already-DECRYPTED inbound messages.
  /// The core also persists them; this is the live push for the UI.
  Stream<Message> get incomingMessages;

  /// Broadcast stream of status changes for messages I sent
  /// (sending → sent → delivered → read, or → failed).
  Stream<MessageStatusUpdate> get messageStatusUpdates;

  // ------------------------------------------------------------ Anhaenge
  //
  // Hinzugekommen 2026-07-25 (Vertrag v1.3). Der Weg dahinter steht in
  // lib/core/anhang/ und in docs/ZWISCHENLAGER.md.
  //
  // WAS UEBER DEN RELAY GEHT, ist nur die Anleitung: wo die Stuecke liegen und
  // womit sie aufgehen. Die Bytes selbst laufen ueber dateien.bitdm.net und
  // sind dort verschluesselt — der Schluessel kommt dort nie vorbei.

  /// Schickt [datei] an [contactId].
  ///
  /// Kehrt erst zurueck, wenn ALLES oben ist und die Anleitung verschickt
  /// wurde — anders als [sendMessage]. Der Grund ist die Dauer: bei drei
  /// Gigabyte laeuft das minutenlang, und der Aufrufer braucht ein Ende, an
  /// dem er weiss, dass es geklappt hat. Der Fortschritt kommt waehrenddessen
  /// ueber [anhangFortschritt].
  ///
  /// Wirft `UnknownContactException`, `AnhangZuGross`, `LagerVoll`,
  /// `RelayException` (etwa "Tagesmenge erschoepft"), `NotInitializedException`.
  /// [name] und [groesse] werden hereingereicht, wenn der Pfad sie nicht
  /// hergibt. Der Dateiwaehler liefert /proc/self/fd/<nr>; dort waere der
  /// geratene Name "7".
  ///
  /// [weitergeleitet]: wie bei [sendMessage]. Die Datei geht NEU hinaus — neu
  /// verschluesselt und neu hochgeladen, nicht die Anleitung des Originals.
  Future<Message> sendeAnhang(String contactId, File datei,
      {String? name,
      int? groesse,
      bool einmal = false,
      bool weitergeleitet = false});

  /// Haelt den laufenden [sendeAnhang] auf: es geht kein weiteres Byte
  /// hinaus, und [sendeAnhang] wirft `AnhangAbgebrochen`. Nichts kommt in den
  /// Verlauf. Ohne laufenden Versand tut es nichts.
  Future<void> brichAnhangVersandAb();

  /// Haelt ein laufendes [holeAnhang] auf. Der Anhang steht danach wieder auf
  /// [AnhangZustand.angekuendigt] und laesst sich von vorn holen; [holeAnhang]
  /// wirft `AnhangAbgebrochen`. Ohne laufenden Empfang tut es nichts.
  Future<void> brichAnhangHolenAb(String contactId, String messageId);

  /// Eine empfangene Einmal-Ansicht wurde angesehen: Datei loeschen, Zustand
  /// [AnhangZustand.verbraucht]. Tut nichts bei einem gewoehnlichen Anhang.
  Future<void> verbraucheEinmal(String contactId, String messageId);

  /// Holt einen empfangenen Anhang ins Dateisystem.
  ///
  /// AUSDRUECKLICH UND NICHT VON SELBST. Ein Anhang kann drei Gigabyte gross
  /// sein; ihn ungefragt zu holen, waere ein Griff in fremdes Datenvolumen.
  /// Die Oberflaeche zeigt Name und Groesse und fragt.
  ///
  /// Rueckgabe: der Eintrag im neuen Zustand. Bei Erfolg
  /// [AnhangZustand.da] mit gesetztem Pfad.
  ///
  /// Wirft `UnknownContactException`, `AnhangKaputt`, `LagerLeer`.
  Future<AnhangEintrag> holeAnhang(String contactId, String messageId);

  /// Die Anhaenge einer Unterhaltung, nach Nachrichtenkennung.
  ///
  /// In einem Rutsch statt je Nachricht: eine Unterhaltung mit fuenfzig
  /// Anhaengen ergaebe sonst fuenfzig Abfragen beim Zeichnen einer Liste.
  Future<Map<String, AnhangEintrag>> getAnhaenge(String contactId);

  /// Fortschritt beim Schicken und Holen. Meldet sich mehrmals je Sekunde.
  Stream<AnhangFortschritt> get anhangFortschritt;

  /// Zustandswechsel eines Anhangs (angekuendigt → laedt → da / gescheitert).
  Stream<AnhangEintrag> get anhangAenderungen;

  // Hinzugekommen 2026-09-25 (Vertrag v1.4): Anhaenge liegen auf dem Geraet
  // VERSCHLUESSELT (anhang/ruhe_datei.dart). [AnhangEintrag.pfad] zeigt auf
  // die verschluesselte Datei — wer den Inhalt braucht, geht ueber die drei
  // Methoden hier und nie direkt ueber den Pfad.

  /// Der Klartext eines geholten Anhangs als kurzlebige Datei — fuer "mit
  /// einer anderen App oeffnen", die Sprachwiedergabe und grosse Bilder.
  ///
  /// Die Datei liegt in einem privaten Unterordner der App mit zufaelligem
  /// Namen. Sie verschwindet mit [gibAnhangFrei], spaetestens beim naechsten
  /// Sperren, beim Loeschen oder beim naechsten Start.
  ///
  /// Wirft `StateError`, wenn der Anhang nicht (mehr) da ist,
  /// `NotInitializedException`, wenn gesperrt, und `RuheDateiKaputt`, wenn
  /// die Datei nicht aufgeht.
  Future<File> entschluesselterAnhang(String contactId, String messageId);

  /// Derselbe Klartext Stueck fuer Stueck, ohne Datei. Wirft wie
  /// [entschluesselterAnhang], auch wenn mittendrin gesperrt wird.
  Stream<Uint8List> anhangStuecke(String contactId, String messageId);

  /// Der Klartext eines geholten Anhangs im Speicher, hoechstens [grenze]
  /// Byte (sonst `RuheDateiZuGross`). Fuer Vorschaubilder — ohne Datei.
  Future<Uint8List> anhangInhalt(String contactId, String messageId,
      {int grenze = 20 * 1024 * 1024});

  /// Loescht eine von [entschluesselterAnhang] ausgegebene Klartextdatei.
  /// Alles andere bleibt unberuehrt. Wirft nie.
  Future<void> gibAnhangFrei(File datei);

  /// Tell the core the user has opened/viewed [contactId]'s messages, so it can
  /// send a read receipt to the peer (if read receipts are enabled). No-op
  /// otherwise. Throws `UnknownContactException`.
  Future<void> markRead(String contactId);

  /// Wie viele fremde Nachrichten je Unterhaltung ungelesen sind — nur
  /// Unterhaltungen mit mindestens einer. Zaehlt ab dem letzten [markRead].
  Future<Map<String, int>> ungelesenJeChat();

  /// Stellt die neueste fremde Nachricht in [contactId] wieder auf ungelesen.
  /// Nur auf diesem Geraet, die Gegenstelle erfaehrt nichts. false, wenn dort
  /// noch niemand sonst geschrieben hat.
  Future<bool> markiereUngelesen(String contactId);

  /// Je Kontakt und Gruppe die neueste Nachricht und wann dort zuletzt etwas
  /// war — fuer die Zeilen und die Reihenfolge der Chatliste.
  Future<Map<String, ChatVorschau>> vorschauen();

  // ------------------------------------------------------------ settings
  /// The settings the core enforces. Persisted in the encrypted database.
  ///
  /// Added 2026-07-25 (contract v1.2). Before that the three switches existed
  /// only as UI state and changed nothing — see [AppPreferences].
  Future<AppPreferences> getPreferences();

  /// Store settings. Takes effect immediately.
  ///
  /// Changing [AppPreferences.messageLifetime] does NOT rewrite existing
  /// messages: each one keeps the expiry it was given when it arrived.
  /// Otherwise turning the setting off would resurrect messages the user
  /// believed were gone, and turning it on would silently delete history.
  Future<void> setPreferences(AppPreferences prefs);

  /// Ob diesem Kontakt gegenueber die eigene Anwesenheit gezeigt wird.
  ///
  /// WIRKT IN BEIDE RICHTUNGEN, und das ist keine Bequemlichkeit: mit `false`
  /// wird fuer ihn kein Leuchtfeuer mehr ausgesendet UND keines von ihm mehr
  /// erwartet. Nur eine der beiden Richtungen abzuschalten waere die
  /// schlechtere Haelfte von beidem — man faende ihn nicht mehr, zeigte ihm
  /// aber weiter, wo man ist.
  ///
  /// Nachrichten an ihn nehmen danach immer den Relay. Das ist die Folge, die
  /// die Oberflaeche mitsagen muss.
  Future<void> setContactPresence(String contactId, bool zeigen);

  /// Delete every message whose time is up. Returns how many went.
  ///
  /// Call on start and whenever the app comes back to the foreground. Cheap
  /// when there is nothing to do.
  Future<int> purgeExpiredMessages();

  // --------------------------------------------------------- verification
  /// The out-of-band verification number for a contact (Signal-style).
  /// Throws `UnknownContactException`.
  Future<SafetyNumber> getSafetyNumber(String contactId);

  /// Mark a contact verified (or not) after the user compared numbers.
  Future<void> setVerified(String contactId, bool verified);

  // ------------------------------------------------------------ lifecycle
  /// Delete the identity, every key and the whole local database.
  ///
  /// Added 2026-07-25 (v1.1 of this contract). The UI has always had a "wipe
  /// everything" button; until now nothing behind it actually deleted
  /// anything, because there was nothing real to delete. There is now.
  ///
  /// WHY THIS IS FINAL: the local database is encrypted with a key derived
  /// from the recovery entropy. Deleting that entropy makes the file
  /// permanently unreadable — even to us, even if the bytes survive on flash
  /// storage. That is the strongest form of deletion available on a phone,
  /// and it is why this cannot be undone without the 12 words.
  ///
  /// After this the core is back to its pre-identity state: [initialize]
  /// returns false and the UI must show onboarding again. Unlike [dispose]
  /// the instance stays usable.
  Future<void> wipeEverything();

  /// Tell the relay where to nudge this device when it is offline, or null to
  /// stop. Silently does nothing when not connected — a push endpoint only
  /// speeds delivery up; it is never required for a message to arrive.
  Future<void> setPushEndpoint(String? endpoint);

  /// Close the database and drop every derived key from memory, WITHOUT
  /// deleting anything. Call when the app lock should re-engage.
  ///
  /// WHY THIS IS NOT A UI FLAG: hiding the screen behind an overlay would
  /// leave the database open and the keys live in RAM. Anyone who can read
  /// the process — a debugger, a memory dump, a rooted phone — walks past the
  /// overlay. This actually closes the file and forgets the keys, so the next
  /// [initialize] has to go through the key slot again.
  ///
  /// The streams above stay open; the instance stays usable. After this
  /// [isInitialized] is false and [initialize] behaves as it does on a cold
  /// start: it asks the secret store, which is where the lock lives.
  Future<void> lock();

  /// Der Schluessel, mit dem die Ablage der Bitcoin-Wallet verschlossen
  /// wird (wallet/wallet_tresor.dart), oder null, solange gesperrt.
  ///
  /// Er haengt am Ablageschluessel der Anhaenge und lebt damit genau so lange
  /// wie dieser: von [initialize] bis [lock]. Jeder Aufruf liefert eine
  /// frische Kopie; der Aufrufer ueberschreibt sie nach Gebrauch.
  Future<Uint8List?> walletAblageSchluessel();

  /// Die Vermerke ueber eigene Zahlungen (wallet/vermerk.dart), oder null.
  /// Beides wirft, solange gesperrt.
  Future<String?> walletVermerke();
  Future<void> setzeWalletVermerke(String json);

  /// Release all resources and CLOSE every stream above. The instance is
  /// unusable afterwards. Call on app shutdown.
  Future<void> dispose();
}
