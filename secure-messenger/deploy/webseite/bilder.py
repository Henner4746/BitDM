#!/usr/bin/env python3
"""Welche Bilder der App wo stehen, und wie aus den gezeichneten PNG die Dateien werden.

    python deploy/webseite/bilder.py <Ordner mit den PNG>     # macht bilder_neu.sh

Gezeichnet werden sie von der App selbst (app/test_manuell/galerie_bilder_test.dart). HIER WIRD NUR
VERKLEINERT UND ZUGESCHNITTEN, nie etwas hineingemalt.

EIN NEUES THEMA: eine Zeile in ABSCHNITTE unter "Aussehen", eine in galerie_bilder_test.dart.
Unterschriften haben hoechstens sechs Woerter.
"""
import sys
from pathlib import Path

WURZEL = Path(__file__).resolve().parents[2]
ZIEL = WURZEL / 'website/bilder/app'
FASTLANE = WURZEL / 'app/fastlane/metadata/android'

# (Ueberschrift, wie viele Spalten er hoechstens braucht, [(Bild, Unterschrift)])
ABSCHNITTE = [
    (('Einrichten', 'Getting started'), 6, [
        ('einrichten', ('Ohne Nummer, ohne E-Mail', 'No number, no e-mail')),
        ('zwoelf-woerter', ('Deine zwölf Wörter', 'Your twelve words')),
        ('erster-kontakt', ('Dein erster Kontakt', 'Your first contact')),
        ('wiederherstellen', ('Mit zwölf Wörtern zurück', 'Back in with twelve words')),
        ('meine-id', ('Deine ID', 'Your ID')),
        ('kontakt-hinzufuegen', ('Jemanden hinzufügen', 'Adding someone')),
    ]),
    (('Ohne Internet', 'Without internet'), 2, [
        ('ohne-internet', ('Direkt über Bluetooth', 'Directly over Bluetooth')),
        ('in-der-naehe', ('So schaltest du es ein', 'How to switch it on')),
    ]),
    (('Chats', 'Chats'), 8, [
        ('chatliste', ('Alle Chats', 'All chats')),
        ('chat', ('Eine Unterhaltung', 'A conversation')),
        ('menue', ('Reagieren, antworten, anheften', 'React, reply, pin')),
        ('sprachnachricht', ('Sprachnachrichten', 'Voice messages')),
        ('fotos', ('Fotos im Chat', 'Photos in a chat')),
        ('foto-gross', ('Ein Foto ganz groß', 'A photo in full')),
        ('einmal-ansehen', ('Fotos zum einmaligen Ansehen', 'View-once photos')),
        ('grosse-datei', ('4,2 GB sind unterwegs', '4.2 GB on the way')),
        ('antworten', ('Antworten auf eine Nachricht', 'Replying to a message')),
        ('suche', ('Suche in allen Chats', 'Search in all chats')),
        ('spaeter-senden', ('Später senden', 'Send later')),
        ('geplant', ('Wartet bis morgen früh', 'Waiting until tomorrow morning')),
        ('selbstloeschend', ('Nachrichten, die verschwinden', 'Messages that disappear')),
        ('frist-wahl', ('Wie lange sie bleiben', 'How long they stay')),
        ('plus-menue', ('Was du mitschicken kannst', 'What you can attach')),
        ('chatliste-dunkel', ('Dunkel, wie dein Handy', 'Dark, like your phone')),
    ]),
    (('Gruppen', 'Groups'), 6, [
        ('gruppe', ('Eine Gruppe', 'A group')),
        ('umfrage', ('Eine Umfrage', 'A poll')),
        ('umfrage-stimmen', ('Wer wofür gestimmt hat', 'Who voted for what')),
        ('umfrage-neu', ('Eine Umfrage anlegen', 'Creating a poll')),
        ('gruppe-info', ('Wer dabei ist', 'Who is in it')),
        ('verteiler', ('Allen einzeln schreiben', 'Write to everyone separately')),
    ]),
    (('Eigener Server', 'Your own server'), 2, [
        ('eigener-server', ('Dein Server passt', 'Your server works')),
        ('verbindung', ('Tor, Tarnverkehr, Server', 'Tor, cover traffic, server')),
    ]),
    (('Sicherheit', 'Security'), 8, [
        ('sperre', ('BitDM ist abgeschlossen', 'BitDM is locked')),
        ('app-sperre', ('Womit du entsperrst', 'How you unlock')),
        ('app-passwort', ('Ein Passwort nur für BitDM', 'A password just for BitDM')),
        ('kontakt', ('Mara ist geprüft', 'Mara is verified')),
        ('pruefnummer', ('Die Prüfnummer vergleichen', 'Comparing the safety number')),
        ('panik-festlegen', ('Ein Panik-Wort festlegen', 'Setting a panic word')),
        ('panik-wort', ('Panik-Wort beim Entsperren', 'Panic word at unlock')),
        ('nach-panik', ('Danach: wie frisch installiert', 'Afterwards: like freshly installed')),
        ('notfall', ('Für den Notfall', 'For emergencies')),
        ('fernloeschung', ('Wer für dich löschen darf', 'Who may wipe for you')),
        ('fernloeschung-laeuft', ('Zehn Minuten zum Abbrechen', 'Ten minutes to cancel')),
        ('geraete', ('Deine Geräte', 'Your devices')),
        ('geraet-hinzufuegen', ('Ein Gerät dazunehmen', 'Adding a device')),
        ('privatsphaere', ('Privatsphäre', 'Privacy')),
        ('sicherung', ('Eine Sicherung', 'A backup')),
        ('grenzen', ('Was BitDM nicht kann', 'What BitDM can’t do')),
    ]),
    (('Aussehen', 'Appearance'), 8, [
        ('thema-material-hell', ('Material, hell', 'Material, light')),
        ('thema-material-dunkel', ('Material, dunkel', 'Material, dark')),
        ('thema-material-gruen', ('Farben deines Hintergrunds', 'Colours of your wallpaper')),
        ('thema-material-blau', ('Ein anderer Hintergrund', 'Another wallpaper')),
        ('thema-glas-hell', ('Glas, hell', 'Glass, light')),
        ('thema-glas-dunkel', ('Glas, dunkel', 'Glass, dark')),
        ('thema-nocturne', ('Nocturne', 'Nocturne')),
        ('thema-papier', ('Papier', 'Paper')),
        ('thema-leere', ('Leere', 'Void')),
        ('thema-phosphor', ('Phosphor', 'Phosphor')),
        ('thema-bernstein', ('Bernstein', 'Amber')),
        ('thema-enigma', ('Enigma', 'Enigma')),
        ('thema-aurora', ('Aurora', 'Aurora')),
        ('thema-retro', ('Retro', 'Retro')),
        ('themenwahl', ('Hier wählst du', 'Choose yours here')),
        ('einstellungen', ('Die Einstellungen', 'The settings')),
    ]),
    (('Tablet und PC', 'Tablet and PC'), 3, [
        ('pc-chat', ('BitDM am PC', 'BitDM on a PC')),
        ('tablet-chat', ('Auf dem Tablet', 'On a tablet')),
        ('pc-glas', ('Am PC, Thema Glas', 'On a PC, Glass theme')),
        ('tablet-gruppe', ('Eine Gruppe auf dem Tablet', 'A group on a tablet')),
        ('pc-nocturne', ('Am PC, Thema Nocturne', 'On a PC, Nocturne theme')),
        ('pc-einstellungen', ('Einstellungen am PC', 'Settings on a PC')),
        ('pc-retro', ('Am PC, Thema Retro', 'On a PC, Retro theme')),
        ('pc-retro-dunkel', ('Retro, dunkel', 'Retro, dark')),
        ('pc-retro-einstellungen', ('Einstellungen in Retro', 'Settings in Retro')),
    ]),
]
NAMEN = {n: u for _, _, bilder in ABSCHNITTE for n, u in bilder}

# Die Reihe auf der Startseite. Auf schmalen Schirmen stehen davon nur die ersten vier.
START = ['chatliste', 'chat', 'gruppe', 'fotos', 'thema-glas-hell', 'umfrage', 'sprachnachricht', 'ohne-internet']

# Themenseite -> ihre Bilder
SEITENBILDER = {
    'messaging-without-internet-bluetooth': ['ohne-internet', 'in-der-naehe'],
    'large-files': ['grosse-datei', 'fotos'],
    'your-id': ['meine-id', 'kontakt-hinzufuegen'],
    'groups': ['gruppe', 'umfrage'],
    'encryption': ['pruefnummer', 'kontakt'],
    'twelve-words': ['zwoelf-woerter', 'wiederherstellen'],
    'lost-phone': ['wiederherstellen', 'geraete'],
    'panic-word': ['panik-wort', 'nach-panik'],
    'remote-wipe': ['fernloeschung', 'fernloeschung-laeuft'],
    'app-lock': ['app-sperre', 'sperre'],
    'screenshot-protection': ['privatsphaere'],
    'limits': ['grenzen'],
    'devices': ['geraete', 'geraet-hinzufuegen'],
    'install-android': ['einrichten', 'chatliste'],
    'install-windows': ['pc-chat', 'pc-glas'],
}

# Ausschnitte fuer die vier Karten der Startseite: Bild, linker/oberer/rechter/unterer Rand in Punkten
# des Handys (360 mal 800). Alle gleich hoch.
KARTEN = {
    'karte-pruefnummer': ('pruefnummer', (0, 178, 360, 383)),
    'karte-ohne-internet': ('ohne-internet', (0, 241, 360, 446)),
    'karte-datei': ('grosse-datei', (0, 517, 360, 722)),
    'karte-panik': ('panik-wort', (0, 408, 360, 613)),
    'karte-nach-panik': ('nach-panik', (0, 303, 360, 508)),
}

# F-Droid zeigt sie in dieser Reihenfolge. Auch die README nimmt daraus.
FDROID = ['chatliste', 'chat', 'gruppe', 'ohne-internet', 'grosse-datei', 'zwoelf-woerter', 'app-sperre', 'thema-glas-dunkel']
README = ['chatliste', 'chat', 'umfrage', 'ohne-internet', 'thema-glas-hell']

SPRACHEN = {'de': 'de-DE', 'en': 'en-US'}


def quer(name):
    return name.startswith(('pc-', 'tablet-'))


def masse(name):
    """Breite und Hoehe der grossen Datei."""
    return (1600, 1000) if quer(name) else (720, 1600)


def dateien(roh):
    from PIL import Image

    def webp(bild, datei, breite, guete):
        h = round(bild.height * breite / bild.width)
        # Eine neue Flaeche: so kommen keine Angaben aus der Quelle mit.
        neu = Image.new('RGB', (breite, h))
        neu.paste(bild.resize((breite, h), Image.LANCZOS))
        ziel = ZIEL / f'{datei}.webp'
        neu.save(ziel, 'WEBP', quality=guete, method=6)
        while ziel.stat().st_size > 60000 and guete > 50:
            guete -= 5
            neu.save(ziel, 'WEBP', quality=guete, method=6)

    ZIEL.mkdir(parents=True, exist_ok=True)
    fehlt = [f'{n}-{s}' for n in NAMEN for s in SPRACHEN if not (roh / f'{n}-{s}.png').exists()]
    if fehlt:
        raise SystemExit('Es fehlen: ' + ', '.join(fehlt))
    soll = set()
    for s, ort in SPRACHEN.items():
        lade = lambda n: Image.open(roh / f'{n}-{s}.png').convert('RGB')
        for n in NAMEN:
            b, _ = masse(n)
            webp(lade(n), f'{n}-{s}', b, 80)
            webp(lade(n), f'{n}-{s}-klein', b // 2, 78)
            soll |= {f'{n}-{s}.webp', f'{n}-{s}-klein.webp'}
            if n in START:
                webp(lade(n), f'{n}-{s}-mittel', 540, 78)
                soll.add(f'{n}-{s}-mittel.webp')
        for k, (n, rand) in KARTEN.items():
            bild = lade(n)
            f = bild.width / 360
            webp(bild.crop(tuple(round(x * f) for x in rand)), f'{k}-{s}', 720, 80)
            soll.add(f'{k}-{s}.webp')
        ordner = FASTLANE / ort / 'images/phoneScreenshots'
        ordner.mkdir(parents=True, exist_ok=True)
        for alt in ordner.glob('*.png'):
            alt.unlink()
        for i, n in enumerate(FDROID, 1):
            neu = Image.new('RGB', lade(n).size)
            neu.paste(lade(n))
            neu.save(ordner / f'{i}.png', optimize=True)
    for alt in ZIEL.glob('*.webp'):
        if alt.name not in soll:
            alt.unlink()
    uebersicht(roh)
    alle = sorted(ZIEL.glob('*.webp'), key=lambda d: -d.stat().st_size)
    print(len(NAMEN), 'Motive,', len(alle), 'Dateien,', sum(d.stat().st_size for d in alle) // 1000, 'KB')
    print('Die schwersten:', ', '.join(f'{d.name} {d.stat().st_size // 1000} KB' for d in alle[:5]))


def uebersicht(roh):
    """Alles auf einem Blatt, zum Ansehen: <roh>/uebersicht-de.png und -en.png."""
    from PIL import Image
    for s in SPRACHEN:
        reihen = []
        for _, _, bilder in ABSCHNITTE:
            for i in range(0, len(bilder), 8):
                teil = [Image.open(roh / f'{n}-{s}.png').convert('RGB') for n, _ in bilder[i:i + 8]]
                b = 610 if quer(bilder[i][0]) else 300
                reihen.append([t.resize((b, t.height * b // t.width), Image.LANCZOS) for t in teil])
        breit = max(sum(x.width + 12 for x in r) for r in reihen) + 12
        blatt = Image.new('RGB', (breit, sum(r[0].height + 12 for r in reihen) + 12), (120, 122, 130))
        y = 12
        for r in reihen:
            x = 12
            for t in r:
                blatt.paste(t, (x, y))
                x += t.width + 12
            y += r[0].height + 12
        blatt.save(roh / f'uebersicht-{s}.png', optimize=True)


if __name__ == '__main__':
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    dateien(Path(sys.argv[1]))
