// melde_ziele.dart — wohin das Antippen einer Meldung fuehrt.
//
// IN DER MELDUNG STEHT KEINE ADRESSE. Was man ihr mitgibt ("payload"), liegt
// beim Betriebssystem: im Verlauf der Benachrichtigungen, bei Apps mit Zugriff
// darauf und in Sicherungen von beidem. Eine Kontaktadresse dort waere ein
// Kontaktverzeichnis ausserhalb der verschluesselten Datenbank. Mitgegeben
// wird deshalb eine Zufallszahl, und wofuer sie steht, weiss nur der
// Arbeitsspeicher von BitDM.
//
// Der Preis: ist der Prozess inzwischen beendet, sagt die Zahl nichts mehr,
// und die App oeffnet einfach die Chatliste.

import 'dart:math';

/// Wohin gesprungen wird. [chatId] null heisst: zur Chatliste — bei
/// Nachrichten aus mehreren Unterhaltungen oder einer neuen Anfrage.
class Sprungziel {
  const Sprungziel(this.chatId);
  final String? chatId;
}

class MeldeZiele {
  MeldeZiele({Random? zufall}) : _zufall = zufall ?? Random.secure();

  final Random _zufall;
  final Map<String, Sprungziel> _ziele = {};

  /// Es stehen hoechstens eine Handvoll Meldungen gleichzeitig da. Was
  /// weggewischt wurde, meldet niemand; die Aeltesten fallen heraus.
  static const int hoechstens = 16;

  /// Eine neue Kennung fuer eine Meldung, die nach [chatId] fuehrt.
  String merke(String? chatId) {
    final marke = List.generate(
        8, (_) => _zufall.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
    _ziele[marke] = Sprungziel(chatId);
    while (_ziele.length > hoechstens) {
      _ziele.remove(_ziele.keys.first);
    }
    return marke;
  }

  /// Das Ziel zu [marke], und nur EINMAL: Android bringt denselben Tipp nach
  /// einem Neuaufbau der Activity noch einmal mit.
  Sprungziel? loese(String? marke) => marke == null ? null : _ziele.remove(marke);

  void vergiss() => _ziele.clear();
}
