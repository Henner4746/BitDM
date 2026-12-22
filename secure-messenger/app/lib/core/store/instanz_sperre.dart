// instanz_sperre.dart — nur EIN BitDM je Datenbank.
//
// WARUM ES DAS GIBT (Nachttest vom 22.12.2026, t14-linux Fund 1). BitDM lief,
// ein zweiter Klick im Startmenue oeffnete es noch einmal — auf derselben
// Datenbank. Der Standzaehler in encrypted_database.dart verhinderte, dass die
// beiden sich gegenseitig die Sitzungen ueberschreiben, aber das erste Fenster
// war danach tot: "Keine Verbindung", und was man dort schrieb, war weg.
//
// ZWEI SCHICHTEN. Zuerst faengt das Startprogramm den zweiten Start ab und holt
// das offene Fenster nach vorn (linux/runner/my_application.cc,
// windows/runner/einzelstart.cpp). Das greift aber nicht immer: ohne D-Bus, bei
// einer zweiten Windows-Sitzung, als Administrator gestartet, oder wenn das
// erste Fenster haengt. DIESE SPERRE IST DER BODEN DARUNTER. Sie haelt den
// zweiten Prozess an, bevor er irgendetwas anfasst, und er sagt, was los ist.
//
// EINE DATEISPERRE UND KEINE DATEI MIT PROZESSNUMMER: die Sperre gehoert dem
// Betriebssystem. Stuerzt BitDM ab oder faellt der Strom aus, ist sie weg. Die
// leere Datei daneben bleibt liegen und bedeutet nichts.
//
// NUR AM RECHNER. Android startet eine App nie zweimal, und im Browser gibt es
// keine Dateien.

import 'dart:io';

class InstanzSperre {
  const InstanzSperre._();

  /// Was DIESER Prozess haelt, je Datei, und wie oft es genommen wurde.
  ///
  /// GEZAEHLT, weil dieselbe Datei im selben Prozess nur einmal geoeffnet sein
  /// darf: unter Linux hebt das Schliessen IRGENDEINES Zugriffs auf die Datei
  /// die Sperre des ganzen Prozesses auf (fcntl), und unter Windows wiese ein
  /// zweiter Zugriff sich selbst ab.
  static final Map<String, ({RandomAccessFile datei, int anzahl})> _gehalten = {};

  /// Die Sperrdatei neben der Datenbank [datenbank].
  static String pfadFuer(String datenbank) => '$datenbank.sperre';

  static bool get _amRechner {
    try {
      return Platform.isLinux || Platform.isWindows || Platform.isMacOS;
    } on UnsupportedError {
      return false; // Browser
    }
  }

  /// Nimmt die Sperre fuer [datenbank]. false heisst: ein ANDERER Prozess
  /// haelt sie gerade.
  ///
  /// NUR DIESE EINE ANTWORT HAELT DIE APP AN. Laesst sich die Datei nicht
  /// anlegen oder kennt das Dateisystem keine Sperren (manche Netzlaufwerke),
  /// geht es ohne weiter wie vor dieser Datei — eine Vorsichtsmassnahme darf
  /// niemanden aus seinen eigenen Nachrichten aussperren.
  static bool nimm(String datenbank) {
    if (!_amRechner) return true;
    final pfad = File(pfadFuer(datenbank)).absolute.path;
    final schon = _gehalten[pfad];
    if (schon != null) {
      _gehalten[pfad] = (datei: schon.datei, anzahl: schon.anzahl + 1);
      return true;
    }
    final RandomAccessFile datei;
    try {
      datei = File(pfad).openSync(mode: FileMode.append);
    } on FileSystemException {
      return true;
    }
    try {
      datei.lockSync(FileLock.exclusive);
    } on FileSystemException catch (e) {
      try {
        datei.closeSync();
      } on FileSystemException {
        // Ging nicht zu: dann haelt sie das Prozessende auf, mehr nicht.
      }
      return !_vonAnderemGehalten(e.osError?.errorCode);
    }
    _gehalten[pfad] = (datei: datei, anzahl: 1);
    return true;
  }

  /// Ob der Fehler beim Sperren "haelt schon jemand" heisst — und nicht "geht
  /// hier nicht".
  static bool _vonAnderemGehalten(int? code) => Platform.isWindows
      ? code == 33 // ERROR_LOCK_VIOLATION
      // EAGAIN (Linux 11, macOS 35) oder EACCES (13): POSIX erlaubt beide.
      : code == 11 || code == 13 || code == 35;

  /// Gibt sie zurueck — beim Abbau des Kerns. In der laufenden App nimmt sie
  /// das Prozessende mit.
  static void gibFrei(String datenbank) {
    if (!_amRechner) return;
    final pfad = File(pfadFuer(datenbank)).absolute.path;
    final g = _gehalten[pfad];
    if (g == null) return;
    if (g.anzahl > 1) {
      _gehalten[pfad] = (datei: g.datei, anzahl: g.anzahl - 1);
      return;
    }
    _gehalten.remove(pfad);
    try {
      g.datei.closeSync();
    } on FileSystemException {
      // Schon zu.
    }
  }
}
