// id_finden.dart — eine BitDM-ID in eingefuegtem Text oder in einem QR-Code
// finden.
//
// WOZU, WENN ES idAusEinladung SCHON GIBT
// idAusEinladung (einladung.dart) nimmt GENAU eine Form: eine rohe ID oder
// einen Link, und sonst nichts. In der Zwischenablage steht aber oft mehr:
// eine ganze Einladung ("Schreib mir auf BitDM: https://bitdm.net/add#…"),
// eine ID mit "Meine ID:" davor, ein Link mit einem Punkt dahinter, weil er am
// Satzende stand. Hier wird der Text erst als Ganzes versucht und dann Wort
// fuer Wort.
//
// NUR GUELTIGE IDs. Gezaehlt wird nur, was [gueltig] annimmt (im echten Kern
// die Pruefsumme der Adresse). Sonst wuerde aus "Hallo du" die "ID"
// "hallodu" — und der Nutzer saehe erst beim Senden, dass das nichts war.
//
// Ein Fund fuegt nie von selbst jemanden hinzu: er fuellt nur das Feld,
// senden muss der Mensch.
import 'einladung.dart';

/// Zwischen diesen Zeichen steht kein Teil einer ID oder eines Links.
final _trenner = RegExp(r'''[\s<>"'()\[\]{},;]+''');

/// Satzzeichen, die am Ende eines Wortes zum Satz gehoeren, nicht zur ID.
final _satzende = RegExp(r'[.:!?]+$');

/// Die erste gueltige ID in [text]: als rohe ID (auch in Vierergruppen), als
/// Einladungslink (Web oder App) oder irgendwo darin. Normalisiert (klein,
/// ohne '-'), oder null, wenn nichts darin ist, das [gueltig] annimmt.
String? findeId(String text, {required bool Function(String id) gueltig}) {
  final ganz = idAusEinladung(text);
  if (ganz != null && gueltig(ganz)) return ganz;
  for (final wort in text.split(_trenner)) {
    final id = idAusEinladung(wort.replaceFirst(_satzende, ''));
    if (id != null && gueltig(id)) return id;
  }
  return null;
}
