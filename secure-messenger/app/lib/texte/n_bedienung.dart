// n_bedienung.dart — Texte aus dem Bedien-Paket vom 22.12.2026: eigene offene
// Anfragen unter den Chats, Verteilerliste nach einem halben Versand.
//
// Aufbau wie in lib/data.dart; eingehaengt in lib/texte/alle.dart.

const Map<String, Map<String, String>> texteNBedienung = {
  'en': <String, String>{
    // Alle, die jetzt auf der Liste stehen, haben den Text schon.
    'n_bedienung.listeFertig': 'Everyone on this list already has this message.',
    // Die Sammelzeile fuer eigene Anfragen, ab dreien.
    'n_bedienung.offeneAnfragen': '{n} open requests',
    'n_bedienung.offeneAnfragenWas': 'They have not answered you yet.',
  },
  'de': <String, String>{
    'n_bedienung.listeFertig': 'Alle auf dieser Liste haben die Nachricht schon.',
    'n_bedienung.offeneAnfragen': '{n} offene Anfragen',
    'n_bedienung.offeneAnfragenWas': 'Hier hat noch niemand geantwortet.',
  },
};
