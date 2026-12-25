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
    // Ueber den zwoelf Woertern; die Erklaerung (phraseSub) steht darunter.
    'n_einstieg.woerterSub': 'Write them down now, in this order.',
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
        'No answer yet. Compare the code and keep it open on the other device. If it is wrong, cancel and enter it again.',

    // "Kontakt hinzufuegen" mit der eigenen ID.
    // "Einfügen", und es kommt nichts heraus.
    'n_einstieg.ablageNichts':
        'The clipboard is empty, or BitDM is not allowed to read it. Paste directly into the field.',
    'n_einstieg.anfrageGingNicht':
        'The request could not be saved and was not sent. Check whether this device still has free space, then try again.',
    'n_einstieg.eigeneId': "That is your own ID. Enter your friend's ID here.",

    // Schritt 2 in der leeren Chatliste, wo es keinen Scanner gibt.
    'n_einstieg.schritt2OhneKamera':
        "One of you is enough: enter your friend's ID, or paste their invitation link, and send a request.",

  },
  'de': <String, String>{
    'n_einstieg.woerterSub': 'Schreib sie jetzt auf, in dieser Reihenfolge.',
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
        'Noch keine Antwort. Vergleiche den Code und lass ihn auf dem anderen Gerät offen. Stimmt er nicht, brich ab und gib ihn neu ein.',

    'n_einstieg.ablageNichts':
        'Die Zwischenablage ist leer, oder BitDM darf sie nicht lesen. Füg es direkt im Feld ein.',
    'n_einstieg.anfrageGingNicht':
        'Die Anfrage ließ sich nicht speichern und ging nicht hinaus. Prüf, ob auf dem Gerät noch Platz ist, und versuch es noch einmal.',
    'n_einstieg.eigeneId': 'Das ist deine eigene ID. Hier kommt die ID deines Freundes hinein.',

    'n_einstieg.schritt2OhneKamera':
        'Einer von euch reicht: Gib die ID deines Freundes ein oder füge seinen Einladungslink ein und sende eine Anfrage.',

  },
};
