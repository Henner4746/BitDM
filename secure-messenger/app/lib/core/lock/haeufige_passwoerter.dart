// haeufige_passwoerter.dart — was bei der Staerkeschaetzung fast nichts zaehlt.
//
// WOFUER: PassphraseFactor.schaetzeBits rechnet Zeichenvorrat hoch Laenge und
// tut dabei so, als waere jedes Zeichen gewuerfelt. "Passwort123456" kam so auf
// ueber 80 Bit und galt als stark; in Wahrheit steht es weit vorn in jeder
// Liste, die ein Angreifer als Erstes durchprobiert (Befund vom 22.12.2026).
//
// KLEIN UND FEST EINGEBAUT, KEIN NETZ: eine App, die ein Passwort zur Pruefung
// verschickt — und sei es gehasht —, waere hier das Falsche. Vollstaendig muss
// die Liste nicht sein: sie faengt die Faelle, die Leute wirklich tippen; alles
// uebrige haelt die hohe Mindeststaerke auf.
//
// WAS HIER NICHT HINEINGEHOERT: gewoehnliche Woerter wie "Baum" oder "Lampe".
// Vier zufaellige Woerter sind genau das, was die App empfiehlt.
//
// Alles klein und ohne Ziffern-Ersatz ("p4ssw0rt" wird vor dem Vergleich zu
// "passwort", siehe unlock_factor.dart).
const Set<String> haeufigePasswoerter = {
  // Weltweit vorn.
  'password', 'passw', 'letmein', 'welcome', 'iloveyou', 'admin', 'administrator',
  'login', 'monkey', 'dragon', 'master', 'superman', 'batman', 'pokemon',
  'starwars', 'football', 'baseball', 'basketball', 'princess', 'sunshine',
  'shadow', 'michael', 'jennifer', 'jordan', 'ashley', 'charlie', 'daniel',
  'thomas', 'andrea', 'nicole', 'jessica', 'secret', 'freedom', 'whatever',
  'trustno', 'google', 'facebook', 'instagram', 'whatsapp', 'samsung', 'iphone',
  'android', 'computer', 'internet', 'minecraft', 'fortnite', 'killer', 'hello',
  'access', 'changeme', 'default', 'summer', 'spring', 'autumn', 'winter',
  'chocolate', 'cookie', 'cheese', 'flower', 'loveme', 'lovely', 'testtest',
  // Deutsch.
  'passwort', 'kennwort', 'geheim', 'hallo', 'willkommen', 'schatz', 'ichliebedich',
  'liebe', 'sommer', 'herbst', 'fruehling', 'schalke', 'dortmund', 'borussia',
  'bayern', 'hamburg', 'berlin', 'muenchen', 'fussball', 'deutschland',
  'sonnenschein', 'schnucki', 'mausi', 'hasi', 'engel', 'prinzessin', 'einhorn',
  'ficken', 'arschloch', 'scheisse', 'christian', 'stefan', 'andreas', 'sabine',
  'alexander', 'sebastian', 'florian', 'martin', 'katharina',
  // Dieselben mit Umlaut getippt.
  'frühling', 'münchen', 'fußball', 'scheiße', 'märz', 'tschüss', 'tschuess',
  // Monate, in beiden Sprachen — meist mit einer Jahreszahl dahinter.
  'januar', 'februar', 'maerz', 'april', 'august', 'september', 'oktober',
  'november', 'dezember', 'january', 'february', 'october', 'december',
  // Diese App.
  'bitdm', 'messenger', 'signal',
};

/// Tastenreihen (deutsch und englisch), vorwaerts wie rueckwaerts geprueft.
const List<String> tastenReihen = [
  'qwertzuiopü', 'asdfghjklöä', 'yxcvbnm',
  'qwertyuiop', 'zxcvbnm',
  '1234567890',
  // Schraeg nach unten, wie man es auf dem Ziffernblock und der Tastatur wischt.
  '1qay2wsx3edc4rfv5tgb6zhn', '1qaz2wsx3edc4rfv5tgb6yhn', '147258369',
];
