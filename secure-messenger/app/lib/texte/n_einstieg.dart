// Texte fuer das Paket "n_einstieg" (Nachtlauf vom 22.12.2026): Einstieg,
// zwoelf Woerter, Wiederherstellen, eigene ID.
//
// Jeder neue Schluessel beginnt mit "n_einstieg." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('n_einstieg.…') bzw. textFuer().
//
// KEIN "Telefon"/"phone" in diesen Texten: die Ersetzungen fuer den Rechner
// (geraetErsetzungen in data.dart) kennen nur die alten Schluessel.
const Map<String, Map<String, String>> texteNEinstieg = {
  'en': <String, String>{
    // Die drei Schritte (home/einstieg.dart). JE SCHRITT EIN SATZ BIS 80
    // ZEICHEN, eine Karte bis 90; alles Weitere steht in der Hilfe.
    'n_einstieg.schritt': 'Step {n} of 3',
    'n_einstieg.s1Titel': 'Your identity',
    'n_einstieg.s1Satz': 'No phone number, no email.',
    'n_einstieg.s2Satz':
        'Keep them safe and secret: only they bring your identity back.',
    'n_einstieg.s2Passwort':
        'Without an app password your identity is gone once you reload this page.',
    // Der Weg "Ich habe BitDM schon": was zurueckkommt und was nicht.
    'n_einstieg.wiederherstellen':
        'Your twelve words bring back your identity, only a backup brings back chats.',
    // Im Feld, unter "word1 word2 …": Teile von Vertrauenskontakten gehen auch.
    'n_einstieg.oderTeile': "or your friends' parts",
    // Nach dem Passwortmanager des Browsers: ob es geklappt hat, weiss nur
    // der Mensch davor.
    'n_einstieg.gesichert': 'They are saved, continue',
    'n_einstieg.spaeter': 'Later',
    'n_einstieg.s3Titel': 'Your first contact',
    'n_einstieg.s3Satz':
        'Send someone your link or have them scan the code.',
    'n_einstieg.s3Einladung':
        'Once this ID accepts your request, you can write to each other.',
    'n_einstieg.idEingeben': 'Enter ID',
    // Wo der Knopf allein steht (ohne Kamera) und Platz hat.
    'n_einstieg.idOderLink': 'Enter ID or link',
    'n_einstieg.ueberspringen': 'Skip',

    // Die Karten ueber den Chats (home/woerter_sichern.dart).
    'n_einstieg.karteWoerter': 'Save your twelve words',
    'n_einstieg.karteWoerterSub':
        'Without them your identity is gone if this device is.',
    'n_einstieg.karteSchutz': 'Set an app password?',
    'n_einstieg.karteSchutzSub':
        'Without one, anyone who uses this device can read along.',
    'n_einstieg.karteZu': 'Close card',

    // Einstellungen, "Identity & devices".
    'n_einstieg.pruefen': 'Check your 12 words',
    'n_einstieg.pruefenSub': 'Three short questions. Have your note ready.',

    // Mehrere Nummern falsch; eine einzelne: 'einstieg.probeFalsch'.
    // Zum Vorlesen, hinter einem Wort, das es in der Liste nicht gibt.
    'n_einstieg.wortFremd': 'not in the word list',
    'n_einstieg.probeFalschMehr':
        "Words {n} don't match. Compare your note with the words here, then try again.",
    'n_einstieg.und': 'and',

    // "Woerter neu eingeben", und es sind andere als die dieser Identitaet.
    'n_einstieg.ersetzenTitel': 'Replace this identity?',
    'n_einstieg.ersetzenText':
        'These words belong to a different identity. The one on this device, with its contacts and messages, will be deleted here.',
    'n_einstieg.ersetzenWallet':
        'A wallet on this device is deleted too. Without its own 12 words, its money is gone.',
    'n_einstieg.ersetzenJa': 'Delete and replace',

    // Auf den Code zum Hinzufuegen dieses Geraets kam keine Antwort.
    'n_einstieg.beitrittStumm':
        'No answer yet. Keep the code open on the other device. If it is wrong, cancel and enter it again.',

    // "Kontakt hinzufuegen" mit der eigenen ID.
    // "Einfügen", und es kommt nichts heraus.
    'n_einstieg.ablageNichts':
        'The clipboard is empty, or BitDM is not allowed to read it. Paste directly into the field.',
    'n_einstieg.anfrageGingNicht':
        'The request could not be saved and was not sent. Check the free space and try again.',
    'n_einstieg.eigeneId': "That is your own ID. Enter your friend's ID here.",

    // Schritt 2 in der leeren Chatliste, wo es keinen Scanner gibt.

  },
  'de': <String, String>{
    'n_einstieg.schritt': 'Schritt {n} von 3',
    'n_einstieg.s1Titel': 'Deine Identität',
    'n_einstieg.s1Satz': 'Keine Telefonnummer, keine E\u2060-\u2060Mail.',
    'n_einstieg.s2Satz':
        'Heb sie gut und geheim auf: Nur sie bringen deine Identität zurück.',
    'n_einstieg.s2Passwort':
        'Ohne App-Passwort ist deine Identität weg, sobald du diese Seite neu lädst.',
    'n_einstieg.wiederherstellen':
        'Deine zwölf Wörter holen deine Identität zurück, Chats nur eine Sicherung.',
    'n_einstieg.oderTeile': 'oder die Teile deiner Freunde',
    'n_einstieg.gesichert': 'Sie sind gespeichert, weiter',
    'n_einstieg.spaeter': 'Später',
    'n_einstieg.s3Titel': 'Dein erster Kontakt',
    'n_einstieg.s3Satz':
        'Schick jemandem deinen Link oder lass den Code scannen.',
    'n_einstieg.s3Einladung':
        'Nimmt diese ID deine Anfrage an, könnt ihr euch schreiben.',
    'n_einstieg.idEingeben': 'ID eingeben',
    'n_einstieg.idOderLink': 'ID oder Link eingeben',
    'n_einstieg.ueberspringen': 'Überspringen',

    'n_einstieg.karteWoerter': 'Sichere deine zwölf Wörter',
    'n_einstieg.karteWoerterSub':
        'Ohne sie ist deine Identität weg, wenn dieses Gerät weg ist.',
    'n_einstieg.karteSchutz': 'App-Passwort einrichten?',
    'n_einstieg.karteSchutzSub':
        'Ohne kann jeder mitlesen, der dieses Gerät benutzt.',
    'n_einstieg.karteZu': 'Karte schließen',

    'n_einstieg.pruefen': '12 Wörter prüfen',
    'n_einstieg.pruefenSub': 'Drei kurze Fragen. Leg deine Notiz bereit.',

    'n_einstieg.wortFremd': 'steht nicht in der Wortliste',
    'n_einstieg.probeFalschMehr':
        'Die Wörter {n} stimmen nicht. Vergleiche deine Notiz mit den Wörtern hier und versuch es noch einmal.',
    'n_einstieg.und': 'und',

    'n_einstieg.ersetzenTitel': 'Identität ersetzen?',
    'n_einstieg.ersetzenText':
        'Diese Wörter gehören zu einer anderen Identität. Die jetzige wird hier gelöscht, mit ihren Kontakten und Nachrichten.',
    'n_einstieg.ersetzenWallet':
        'Auch eine Wallet auf diesem Gerät wird gelöscht. Ohne ihre eigenen 12 Wörter ist das Geld darin weg.',
    'n_einstieg.ersetzenJa': 'Löschen und ersetzen',

    'n_einstieg.beitrittStumm':
        'Noch keine Antwort. Lass den Code auf dem anderen Gerät offen. Stimmt er nicht, brich ab und gib ihn neu ein.',

    'n_einstieg.ablageNichts':
        'Die Zwischenablage ist leer, oder BitDM darf sie nicht lesen. Füg es direkt im Feld ein.',
    'n_einstieg.anfrageGingNicht':
        'Die Anfrage ließ sich nicht speichern und ging nicht hinaus. Prüf den freien Platz und versuch es noch einmal.',
    'n_einstieg.eigeneId': 'Das ist deine eigene ID. Hier kommt die ID deines Freundes hinein.',


  },
};
