// errors.dart — exception hierarchy the MessengerCore contract throws.
//
// RULE: methods throw only for programmer/usage errors and bad input.
// Transient network/connection problems are NOT thrown — they surface on
// `MessengerCore.connectionStateChanges` and as `MessageStatus.failed`.

class MessengerException implements Exception {
  final String message;
  final Object? cause;
  const MessengerException(this.message, [this.cause]);
  @override
  String toString() => '$runtimeType: $message${cause == null ? '' : ' ($cause)'}';
}

/// A method needing an identity was called before `initialize()` completed.
class NotInitializedException extends MessengerException {
  const NotInitializedException([super.message = 'call initialize() first']);
}

/// Die lokale Datei eines Anhangs ist nicht (mehr) da — etwa bei einem
/// eigenen Anhang aus einer Fassung vor 1.8.0, deren Pfad auf die kurzlebige
/// Kennung des Dateiwaehlers zeigte. Der Kern hat den Zustand dann schon
/// berichtigt: ein empfangener Anhang steht wieder auf "angekuendigt" (kann
/// neu geholt werden, solange das Lager ihn hat), ein eigener auf "weg".
class AnhangFehltException extends MessengerException {
  const AnhangFehltException([super.message = 'die Datei des Anhangs fehlt']);
}

/// Im Browser: der Speicher mit den Dateien ging bei diesem Start nicht auf.
/// Die Datei ist womoeglich noch da, deshalb bleibt der Zustand, wie er ist.
class AnhangSpeicherKlemmt extends MessengerException {
  const AnhangSpeicherKlemmt([super.message = 'der Dateispeicher ging nicht auf']);
}

/// The given address is malformed or fails its checksum. Thrown by
/// `addContact()`. Use `isValidAddress()` to pre-check in the UI.
class InvalidAddressException extends MessengerException {
  final String address;
  const InvalidAddressException(this.address) : super('invalid address: $address');
}

/// The given recovery phrase is not a valid BIP39 phrase — unknown word,
/// wrong word count, or failed checksum. Thrown by `restoreIdentity()`.
/// Use `isValidRecoveryPhrase()` to pre-check in the UI.
///
/// Deliberately carries NO copy of the phrase: an exception message tends to
/// end up in logs and crash reports, and this one would be the user's identity.
class InvalidRecoveryPhraseException extends MessengerException {
  const InvalidRecoveryPhraseException(
      [super.message = 'invalid recovery phrase']);
}

/// Referenced a contact/chat id that is not a known contact.
class UnknownContactException extends MessengerException {
  final String contactId;
  const UnknownContactException(this.contactId) : super('unknown contact: $contactId');
}

/// Message text exceeds `kMaxTextBytes` (UTF-8).
class MessageTooLargeException extends MessengerException {
  final int bytes;
  final int maxBytes;
  const MessageTooLargeException(this.bytes, this.maxBytes)
      : super('message too large: $bytes > $maxBytes bytes');
}

/// Local encrypted storage failed (open/read/write).
class StorageException extends MessengerException {
  const StorageException(super.message, [super.cause]);
}

/// Der Schluesselspeicher des Systems hat nicht geantwortet — unter Linux
/// meist ein gesperrter oder gar nicht laufender Schluesselbund (GNOME Keyring,
/// KWallet; libsecret meldet dann `KeyringLocked`).
///
/// EIGENE AUSNAHME, weil die Oberflaeche darauf etwas anderes sagen muss als
/// auf eine kaputte Datei: hier ist nichts verloren, der Speicher ist nur
/// gerade zu. Wer das mit "keine Identitaet" verwechselt, bietet an, eine neue
/// anzulegen. Erbt von [StorageException], damit jeder bisherige Faenger sie
/// weiter faengt.
class SchluesselspeicherException extends StorageException {
  const SchluesselspeicherException(super.message, [super.cause]);
}

/// Auf diesem Geraet liegt noch eine verschluesselte Datenbank, die zu einer
/// ANDEREN Identitaet gehoert — oder zu einer, deren Schluessel gerade fehlt.
///
/// EIGENE AUSNAHME, weil darauf eine Frage gehoert und kein Fehler: mit den
/// zwoelf Woertern der alten Identitaet geht sie wieder auf, und wer
/// weitermacht, loescht sie. Bis 2.2.0 loeschte "Identitaet erstellen" sie
/// ohne ein Wort.
class AlteDatenException extends MessengerException {
  const AlteDatenException()
      : super('hier liegen noch verschluesselte Daten einer anderen Identitaet');
}

/// BitDM kann in seinem eigenen Ordner eine Datei weder entfernen noch leeren.
///
/// EIGENE AUSNAHME, weil ein Neustart des Geraets hilft und noch nichts
/// angefangen wurde: beides soll dastehen.
class OrdnerFestException extends StorageException {
  const OrdnerFestException(
      [super.message = 'eine Datei im eigenen Ordner laesst sich nicht aendern']);
}

/// Ein ANDERES BitDM auf diesem Rechner hat die Datenbank gerade offen
/// (store/instanz_sperre.dart).
///
/// EIGENE AUSNAHME wie [SchluesselspeicherException]: es ist nichts kaputt und
/// nichts verloren, dieses Fenster ist nur eines zu viel. Die Oberflaeche sagt
/// das und bietet weder Anlegen noch Wiederherstellen an.
class SchonOffenException extends StorageException {
  const SchonOffenException(
      [super.message = 'ein anderes BitDM hat die Datenbank offen']);
}

/// Cryptographic failure (key setup, session). A single message that fails to
/// decrypt should surface as `MessageStatus.failed`, NOT throw.
class CryptoException extends MessengerException {
  const CryptoException(super.message, [super.cause]);
}

/// Der Nutzer hat "nur in der Naehe" eingeschaltet, und diese Sache braucht
/// einen Server.
///
/// EIGENE AUSNAHME und kein RelayException: die Oberflaeche muss darauf etwas
/// anderes sagen. "Keine Verbindung — versuch es noch einmal" waere hier
/// falsch; es liegt nicht am Netz, sondern an einer Entscheidung, die der
/// Nutzer selbst getroffen hat und selbst zuruecknehmen kann.
class NurNahbereichException extends MessengerException {
  const NurNahbereichException()
      : super('nur in der Naehe: dafuer braeuchte es einen Server');
}

/// Die Datei liegt auf dem Server, der vor dem Umstellen galt
/// (serverwechsel.dart). Dort zurueck, laesst sie sich wieder laden.
class AnhangAmAnderenServer extends MessengerException {
  const AnhangAmAnderenServer() : super('die Datei liegt auf dem anderen Server');
}

/// Bearbeiten oder "fuer alle loeschen" ist fuer diese Nachricht nicht (mehr)
/// erlaubt — fremde Nachricht, zu alt, zu oft bearbeitet, schon geloescht.
///
/// EIGENE AUSNAHME, damit die Oberflaeche den Menuepunkt nicht erst anbietet
/// und dann scheitert: sie prueft dieselben Regeln vorher, und wenn sich
/// dazwischen etwas geaendert hat (die Frist lief waehrend des Tippens ab),
/// sagt diese Ausnahme genau das.
/// Das Panik-Passwort oeffnet ein echtes Fach — es waere dasselbe Wort mit
/// zwei Bedeutungen.
class PanikGleichException extends MessengerException {
  const PanikGleichException()
      : super('das Panik-Passwort darf kein echtes Passwort sein');
}

/// Warum ein Panik-Wort nicht angenommen wird.
enum PanikWortFehler {
  /// Weniger als vier Zeichen (ohne Leerzeichen am Rand).
  zuKurz,

  /// Leerzeichen am Anfang oder Ende — am Sperrbildschirm tippt man sie
  /// kaum je wieder genauso mit.
  randLeer,
}

class PanikWortUngueltigException extends MessengerException {
  const PanikWortUngueltigException(this.grund)
      : super('das Panik-Wort taugt so nicht');
  final PanikWortFehler grund;
}

class BearbeitungNichtMoeglichException extends MessengerException {
  const BearbeitungNichtMoeglichException(super.message);
}
