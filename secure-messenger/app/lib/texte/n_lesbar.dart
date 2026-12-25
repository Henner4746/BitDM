// Texte fuer das Paket "lesbar" (Nachttest vom 22.12.2026: t12, k1).
//
// Jeder neue Schluessel beginnt mit "n_lesbar." und steht in 'en' UND 'de'.
const Map<String, Map<String, String>> texteNLesbar = {
  'en': <String, String>{
    // Im Plus-Menue: der zweite Weg zum Planen, neben dem langen Druck auf
    // Senden.
    'n_lesbar.spaeter': 'Send later',
    'n_lesbar.spaeterLeer':
        'Write your message first. Then you can choose here when it goes out.',
    // Im Browser an einer sehr grossen Datei, statt "Datei holen".
    'n_lesbar.nurInDerApp':
        'This file is too large for the browser. You can get it in the BitDM app.',
  },
  'de': <String, String>{
    'n_lesbar.spaeter': 'Später senden',
    'n_lesbar.spaeterLeer':
        'Schreib erst deine Nachricht. Dann kannst du hier wählen, wann sie rausgeht.',
    'n_lesbar.nurInDerApp':
        'Diese Datei ist zu groß für den Browser. In der BitDM-App kannst du sie holen.',
  },
};
