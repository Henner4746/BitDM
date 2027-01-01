"""Was die Suche der Webseite findet. Die Alltagswoerter kommen aus der App (app/lib/texte/hilfe_worte.dart)."""
import re
from pathlib import Path

APP = Path(__file__).resolve().parents[2] / 'app/lib/texte'

# Seite -> (Listen aus der App, weitere Woerter deutsch, weitere Woerter englisch)
SEITEN_WORTE = {
    'messaging-without-internet-bluetooth': (['funk'], '', ''),
    'large-files': (['dateien'], '', ''),
    'your-id': (['finden'], 'ohne nummer ohne telefonnummer registrieren registrierung', 'without number register registration'),
    'groups': (['liste'], 'gruppe gruppenchat klasse verein familie umfrage abstimmen abstimmung doodle', 'group chat class club family poll vote survey'),
    'encryption': ([], 'verschlüsselt ende zu ende sicher sicherheit krypto quantencomputer signal protokoll abhörsicher knacken hacken gehackt hacker', 'encrypted end to end secure security crypto quantum signal protocol crack hack hacked hacker'),
    'what-the-server-sees': (['server'], '', ''),
    'twelve-words': (['woerter'], '', ''),
    'lost-phone': (['verloren', 'wechsel'], '', ''),
    'panic-word': (['panik'], '', ''),
    'remote-wipe': (['vertraute'], '', ''),
    'app-lock': (['schloss'], '', ''),
    'screenshot-protection': (['aufnahme'], '', ''),
    'limits': (['grenzen', 'anrufe'], '', ''),
    'devices': (['mehrere'], 'auf dem pc sprachnachricht sprachmemo unterschied', 'voice message difference'),
    'install-android': (['updates'], 'runterladen laden holen bekommen kriegen handy samsung xiaomi pixel apk wo gibt es installiert nicht blockiert schädlich warnung', 'get where phone samsung xiaomi pixel apk wont install blocked harmful warning'),
    'install-iphone': ([], 'iphone apple ios ipad app store appstore safari sidestore homebildschirm runterladen installieren', 'iphone apple ios ipad app store appstore safari sidestore home screen download install'),
    'install-windows': ([], 'windows pc computer rechner laptop exe smartscreen warnung blockiert unbekannter herausgeber virus runterladen installieren', 'windows pc computer laptop exe smartscreen warning blocked unknown publisher virus download install'),
    'install-mac': ([], 'mac macbook imac macos apple dmg lässt sich nicht öffnen beschädigt papierkorb runterladen installieren', 'mac macbook imac macos apple dmg cant open damaged trash download install'),
    'install-linux': ([], 'linux ubuntu debian fedora arch tar gz runterladen installieren', 'linux ubuntu debian fedora arch tar gz download install'),
    'free': (['kosten'], 'finanzierung finanziert spenden spende investor investoren einnahmen kostenpflichtig', 'cost price free paid pay money funding donate donation investor catch'),
    'made-in-germany': ([], 'deutschland deutsch herkunft land serverstandort standort eu europa bundesdatenschutzgesetz', 'germany german country origin server location europe eu'),
    'install-browser': ([], 'browser internet online chrome firefox edge ohne installieren ausprobieren testen webseite öffnen starten', 'browser online chrome firefox edge without installing try test open start'),
}
# Seiten mit eigenem, altem Text: Titel, ein Satz, Woerter
WEITERE = [
    ('screenshots.html', ('So sieht BitDM aus', 'What BitDM looks like'), ('Bilder aus der App, vom Einrichten bis zu jedem Thema.', 'Screenshots of the app, from setup to every theme.'),
     'bilder bildschirmfoto bildschirmfotos screenshot screenshots ansehen aussehen design thema themen farben dunkel hell dunkelmodus oberfläche tablet vorschau', 'screenshots screenshot pictures images look looks design theme themes colours colors dark light mode interface tablet preview'),
    ('vs.html', ('Vergleich mit anderen Messengern', 'Compared with other messengers'), ('WhatsApp, Signal, Threema, Session und SimpleX.', 'WhatsApp, Signal, Threema, Session and SimpleX.'),
     'whatsapp signal threema telegram session simplex messenger besser alternative unterschied vergleichen warum nicht', 'whatsapp signal threema telegram session simplex messenger better alternative difference compare why not'),
    ('docs.html', ('Den Server selbst betreiben', 'Run your own server'), ('Mit einem Befehl auf der eigenen Maschine.', 'One command on your own machine.'),
     'eigener server selbst hosten selfhost self hosting raspberry docker vps relay installieren betreiben', 'own server self host selfhosting raspberry docker vps relay install run'),
    ('privacy.html', ('Datenschutz', 'Privacy policy'), ('Was gespeichert wird, wo und wie lange.', 'What is stored, where and for how long.'),
     'dsgvo datenschutzerklärung daten gespeichert cookies tracking schutzdienst packets decreaser auskunft', 'gdpr privacy policy data stored cookies tracking protection service packets decreaser'),
    ('privacy.html#impressum', ('Impressum und Kontakt', 'Imprint and contact'), ('So erreichst du uns.', 'How to reach us.'),
     'kontakt email mail adresse schreiben fragen melden support hilfe hotline betreiber verantwortlich', 'contact email mail address write ask report support help hotline operator responsible'),
    ('terms.html', ('Nutzungsregeln', 'Rules of use'), ('Was erlaubt ist und wie du Missbrauch meldest.', 'What is allowed and how to report abuse.'),
     'regeln agb erlaubt verboten missbrauch melden belästigung alter kinder', 'rules terms allowed forbidden abuse report harassment age children'),
    ('iphone/', ('iPhone-Testversion: Anleitung', 'iPhone test version: guide'), ('Die Testversion fürs iPhone, Schritt für Schritt.', 'The iPhone test version, step by step.'),
     'sidestore altstore iloader wireguard 503 erneuern entwicklermodus testversion', 'sidestore altstore iloader wireguard 503 refresh developer mode test version'),
]


def _aus_dart(datei, name):
    """Liest `const Map<String, Map<String, String>> name = {...}` als {sprache: {schluessel: text}}."""
    s = (APP / datei).read_text('utf-8')
    s = s[s.index(name + ' = {'):]
    s = s[:s.index('\n};')]
    aus = {}
    for sprache, teil in re.findall(r"(?s)\n  '(\w\w)': \{(.*?)\n  \},", s + '\n'):
        aus[sprache] = {k: ' '.join(re.findall(r"'([^']*)'", t)) for k, t in re.findall(r"(?s)\n    '(\w+)':((?:\s*'[^']*')+),", teil)}
    return aus


WORTE = _aus_dart('hilfe_worte.dart', 'hilfeWorte')
# Woerter ohne eigene Bedeutung ("wie", "ist", "mein"), dieselben wie in app/lib/texte/hilfe_suche.dart.
FUELL = (Path(__file__).parent / 'fuellwoerter.txt').read_text('utf-8').split()


def worte(listen, de='', en=''):
    return [' '.join([d] + [WORTE[s][k] for k in listen]).strip() for s, d in (('de', de), ('en', en))]
