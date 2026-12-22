// gruppen_meldung.dart — wann eine Aenderung an den Gruppen eine Meldung wert
// ist.
//
// Bis 22.12.2026 stand eine Gruppe, in die einen jemand gesteckt hatte,
// einfach in der Liste: keine Meldung, und im Verlauf kein Wort dazu.
//
// VERGLICHEN WIRD DIE LISTE, nicht das Ereignis des Kerns — aus denselben
// Gruenden wie bei den Kontakten (kontakt_meldung.dart): das Ereignis kommt
// bei jeder Umbenennung, die Liste sagt, was sich fuer mich geaendert hat.
//
// PURE DART wie models.dart: laeuft im Test ohne Flutter.

import 'models.dart';

/// Was seit [vorher] fuer [ich] neu ist: Gruppen, in die ihn jemand (wieder)
/// aufgenommen hat, und Gruppen, die er jetzt verwaltet.
///
/// Was man selbst angelegt hat, ist keine Meldung wert — auch nicht auf dem
/// eigenen Zweitgeraet.
({List<Gruppe> neue, List<Gruppe> uebernommen}) neuAnGruppen(
    List<Gruppe> vorher, List<Gruppe> nachher, String ich) {
  final alt = {for (final g in vorher) g.id: g};
  final neue = <Gruppe>[];
  final uebernommen = <Gruppe>[];
  for (final g in nachher) {
    if (!g.aktiv) continue;
    final war = alt[g.id];
    if (g.admin == ich) {
      if (war != null && war.aktiv && war.admin != ich) uebernommen.add(g);
    } else if (war == null || !war.aktiv) {
      neue.add(g);
    }
  }
  return (neue: neue, uebernommen: uebernommen);
}
