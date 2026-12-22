// kontakt_meldung.dart — wann eine Aenderung an den Kontakten eine Meldung
// wert ist.
//
// Bis 22.12.2026 kam bei einer Kontaktanfrage gar nichts, auch nicht bei der
// Zusage: wer jemanden einlud, sah erst beim naechsten Oeffnen, dass es
// geklappt hatte.
//
// VERGLICHEN WIRD DIE LISTE, nicht das Ereignis des Kerns. Das Ereignis
// "neue Anfrage" kommt auch bei einer Nachricht, die sich nicht entschluesseln
// liess, und "angenommen" auch dann, wenn man selbst angenommen hat. Die Liste
// luegt nicht: neu ist nur, wer vorher nicht darin stand. Blockierte und
// verworfene Anfragen kommen gar nicht erst hinein.

import 'models.dart';

/// Was seit [vorher] neu ist.
({List<Contact> anfragen, List<Contact> zusagen}) neuAnKontakten(
    List<Contact> vorher, List<Contact> nachher) {
  final alt = {for (final k in vorher) k.id: k.state};
  final anfragen = <Contact>[];
  final zusagen = <Contact>[];
  for (final k in nachher) {
    final war = alt[k.id];
    if (k.state == ContactState.incomingPending && war == null) anfragen.add(k);
    if (k.state == ContactState.active && war == ContactState.outgoingPending) {
      zusagen.add(k);
    }
  }
  return (anfragen: anfragen, zusagen: zusagen);
}
