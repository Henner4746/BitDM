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
    // Im Browser an einer fremden Datei, statt "Datei holen".
    'n_lesbar.nurInDerApp':
        'You can only see this file in the BitDM app. It does not work in the browser.',
    'n_lesbar.anhoerenNurInDerApp':
        'You can only listen to this in the BitDM app. It does not work in the browser.',
  },
  'de': <String, String>{
    'n_lesbar.spaeter': 'Später senden',
    'n_lesbar.spaeterLeer':
        'Schreib erst deine Nachricht. Dann kannst du hier wählen, wann sie rausgeht.',
    'n_lesbar.nurInDerApp':
        'Diese Datei siehst du nur in der BitDM-App. Im Browser geht das nicht.',
    'n_lesbar.anhoerenNurInDerApp':
        'Anhören geht nur in der BitDM-App. Im Browser geht das nicht.',
  },
};
