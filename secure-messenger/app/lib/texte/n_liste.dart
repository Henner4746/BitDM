// Texte fuer die Chatliste und ihre Suche (Paket "liste", 22.12.2026).
//
// Jeder Schluessel beginnt mit "n_liste." und steht in 'en' UND 'de'.
const Map<String, Map<String, String>> texteNListe = {
  'en': <String, String>{
    // Die Zeit in einer Zeile (listenzeit.dart). Woche ab Montag.
    'n_liste.gestern': 'Yesterday',
    'n_liste.wochentage': 'Mon Tue Wed Thu Fri Sat Sun',
    'n_liste.monate': 'Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec',
    'n_liste.datum': '{tag} {monat}',
    'n_liste.datumMitJahr': '{tag} {monat} {jahr}',

    // Die Abschnitte der Suche.
    'n_liste.treffer_chats': 'Chats',
    'n_liste.treffer_nachrichten': 'Messages',
    'n_liste.sucheLeeren': 'Clear search',

    // Im Menue einer Unterhaltung.
    'n_liste.alsUngelesen': 'Mark as unread',
    'n_liste.alsGelesen': 'Mark as read',
    'n_liste.nichtsZuLesen': 'Nobody has written to you here yet.',

    // Ein Filter, zu dem gerade nichts passt.
    'n_liste.leerUngelesen': 'Nothing unread here.',
    'n_liste.leerGruppen': 'No groups here yet. You can create one below.',
  },
  'de': <String, String>{
    'n_liste.gestern': 'Gestern',
    'n_liste.wochentage': 'Mo Di Mi Do Fr Sa So',
    'n_liste.monate': 'Jan Feb Mär Apr Mai Jun Jul Aug Sep Okt Nov Dez',
    'n_liste.datum': '{tag2}.{monat2}.',
    'n_liste.datumMitJahr': '{tag2}.{monat2}.{jahr2}',

    'n_liste.treffer_chats': 'Chats',
    'n_liste.treffer_nachrichten': 'Nachrichten',
    'n_liste.sucheLeeren': 'Suche leeren',

    'n_liste.alsUngelesen': 'Als ungelesen markieren',
    'n_liste.alsGelesen': 'Als gelesen markieren',
    'n_liste.nichtsZuLesen': 'Hier hat dir noch niemand geschrieben.',

    'n_liste.leerUngelesen': 'Hier ist nichts Ungelesenes.',
    'n_liste.leerGruppen': 'Hier ist noch keine Gruppe. Unten kannst du eine anlegen.',
  },
};
