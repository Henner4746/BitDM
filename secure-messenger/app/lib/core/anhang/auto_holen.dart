// auto_holen.dart — darf ein Anhang von selbst geholt werden?
//
// Seit 22.12.2026. Bis dahin musste man jedes Foto und jede Sprachnachricht
// einzeln antippen; ein Bild war erst nach zwei Schritten zu sehen.
//
// WAS DAS HOLEN VERRAET. Das Zwischenlager sieht bei jedem Abruf, dass von
// dieser Adresse aus jetzt ein bestimmter Block geholt wird (nicht, was darin
// steckt und nicht, von wem er kommt). Das sieht es beim Antippen genauso.
// Neu waere nur der ZEITPUNKT, wenn die App ungefragt im Hintergrund holte —
// deshalb geschieht es allein in der Unterhaltung, die gerade offen ist.
//
// AB WERK "NUR WLAN". Ein Foto hat ein paar Megabyte; unterwegs kostet das
// Datenvolumen, das niemand freigegeben hat. "Nie" waere sparsamer, liesse
// aber jeden mit einer Liste von Dateinamen statt Fotos zurueck.
//
// NIE, egal was eingestellt ist:
//   * ueber Tor — dort ist jeder Abruf langsam und soll bewusst geschehen;
//   * bei "Nur in der Naehe" — da geht gar nichts an einen Server;
//   * von jemandem, der kein bestaetigter Kontakt ist (auch in Gruppen);
//   * bei einer Einmal-Ansicht — die gehoert dem, der sie oeffnet;
//   * ueber [autoHolGrenze] — ein "Foto" von 200 MB ist keins.

import '../messenger_core.dart';
import '../sprache.dart';

enum BilderHolen {
  nie,
  wlan,
  immer;

  /// Aus dem gespeicherten Wort; Unbekanntes ist die Vorgabe ab Werk.
  static BilderHolen aus(String? wort) => switch (wort) {
        'nie' => nie,
        'immer' => immer,
        _ => wlan,
      };
}

/// Zehn Megabyte: jedes gewoehnliche Handyfoto und rund vierzig Minuten
/// Sprache, aber kein Video.
const int autoHolGrenze = 10 * 1000 * 1000;

final _bild = RegExp(r'\.(jpe?g|png|webp|gif|heic|heif|avif)$', caseSensitive: false);

/// Ob [a] ueberhaupt in Frage kommt — ohne Blick auf das Netz.
bool autoHolbar(
  AnhangEintrag a, {
  required BilderHolen wahl,
  required bool absenderBestaetigt,
  required bool tor,
  required bool nurNahbereich,
}) =>
    wahl != BilderHolen.nie &&
    absenderBestaetigt &&
    !tor &&
    !nurNahbereich &&
    !a.einmal &&
    a.zustand == AnhangZustand.angekuendigt &&
    a.groesse > 0 &&
    a.groesse <= autoHolGrenze &&
    (_bild.hasMatch(a.name) || sprachName.hasMatch(a.name));
