// offener_versand.dart — was hinausgehen sollte und noch nicht hinaus ist.
//
// Seit 22.12.2026. Bis dahin verschwand ein Anhang spurlos, wenn das Senden
// scheiterte oder abgebrochen wurde: keine Blase, kein "Nochmal", nur eine
// Meldung. Bei einer Sprachnachricht war das Datenverlust — die Aufnahme gab
// es nur hier, und sie wurde geloescht. Jetzt bleibt sie als Karte ueber der
// Schreibzeile stehen (AppState.offeneVersande), bis der Nutzer sie sendet
// oder verwirft.
//
// NUR IM SPEICHER DIESER SITZUNG, nie in der Datenbank. Der Zugang zu einer
// gewaehlten Datei (Android: ein offener Dateideskriptor) ueberlebt das
// Beenden ohnehin nicht, und eine Aufnahme ist unverschluesselter Ton: beim
// Sperren geht sie weg, und mit ihr die Karte.

import 'dart:io';

import '../sprache.dart';

/// Eine gewaehlte Datei mit dem Namen und der Groesse aus der Auswahl.
typedef BildZumSenden = ({File datei, String name, int groesse});

class OffenerVersand {
  OffenerVersand(
    this.chatId,
    this.dateien, {
    this.einmal = false,
    this.weitergeleitet = false,
    this.unterschrift = '',
    this.dauer,
    Future<void> Function()? freigabe,
  }) : _freigabe = freigabe;

  /// Eine Aufnahme. Sie wird geloescht, sobald sie draussen oder verworfen
  /// ist — sie liegt unverschluesselt im Speicher der App.
  factory OffenerVersand.aufnahme(String chatId, Aufnahme a, {bool einmal = false}) {
    final datei = File(a.pfad);
    return OffenerVersand(chatId, [(datei: datei, name: '', groesse: -1)],
        einmal: einmal, dauer: a.dauer, freigabe: () => datei.delete());
  }

  final String chatId;
  final List<BildZumSenden> dateien;
  final bool einmal;

  /// Aus einer anderen Unterhaltung; die Gegenseite sieht den Vermerk.
  final bool weitergeleitet;

  /// Die Bildunterschrift. Sie geht als eigene Nachricht nach den Fotos.
  final String unterschrift;

  /// Gesetzt: es ist eine Sprachnachricht dieser Laenge.
  final Duration? dauer;

  /// Wartet, bis ein anderer Versand fertig ist, und geht dann von selbst.
  /// Sonst wartet sie auf den Nutzer.
  bool wartet = false;

  final Future<void> Function()? _freigabe;

  bool get istAufnahme => dauer != null;

  /// Was nach einem abgerissenen Stapel noch aussteht.
  OffenerVersand mit(List<BildZumSenden> rest, {required String unterschrift}) =>
      OffenerVersand(chatId, rest,
          einmal: einmal,
          weitergeleitet: weitergeleitet,
          unterschrift: unterschrift,
          dauer: dauer,
          freigabe: _freigabe);

  /// Gibt die Dateien wieder her: loescht die Aufnahme, schliesst den Zugang
  /// der Dateiwahl. Wirft nie.
  Future<void> gibFrei() async {
    try {
      await _freigabe?.call();
    } catch (_) {
      // Schon weg.
    }
  }
}
