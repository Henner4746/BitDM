// Texte fuer das Paket "n_geraete" (Nachtlauf vom 22.12.2026): mehrere eigene
// Geraete, der Code zum Hinzufuegen, ein unerwartetes neues Geraet.
//
// Jeder neue Schluessel beginnt mit "n_geraete." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('n_geraete.…') bzw. textFuer().
//
// KEIN "Telefon"/"phone": alles hier steht auch am Rechner und im Browser.
const Map<String, Map<String, String>> texteNGeraete = {
  'en': <String, String>{
    // Startbildschirm am Rechner und im Browser. {knopf}: 'restoreLink'.
    'n_geraete.startMitbenutzen':
        'Already using BitDM on another device? Take "{knopf}" and use the same identity here too.',

    // Die Zeile in den Einstellungen.
    'n_geraete.zeileEins': 'Only this one. Add another here.',
    'n_geraete.zeileMehr': '{n} devices. Add, rename or sign out.',

    // Kontakt entfernen, wenn es weitere Geraete gibt.
    'n_geraete.entfernenNurHier': 'On your other devices the contact stays.',

    // Die Liste.
    'n_geraete.nichtInListe':
        'This device is not confirmed yet. Once it is, you can sign out other devices here.',
    'n_geraete.umbenennen': 'Rename',
    'n_geraete.nameTitel': 'Name for this device',
    'n_geraete.nameHinweis': 'Only you see it, on all your devices.',
    'n_geraete.nameFeld': 'e.g. Living room tablet',
    'n_geraete.nameSpeichern': 'Save',

    // Der Server hat Daten verloren, siehe listeBeimServerAelter.
    'n_geraete.listeAelter':
        'The server has an older device list than this device and does not let it in. Your network is fine. Most likely the server lost data. The way back: create a backup in the settings, delete everything on this device, enter your 12 words, and confirm with a code from your other device. Then restore the backup.',

    // Das Fenster mit dem Code.
    'n_geraete.codeOffen': 'Keep this window open until the device is added.',
    'n_geraete.codeRest': 'Valid for {zeit} more',
    'n_geraete.codeFalsch':
        'A wrong code was entered on the new device. Compare it and try again there.',
    'n_geraete.codeAbgelaufen': 'This code has expired.',
    'n_geraete.codeNeu': 'New code',
    'n_geraete.codeAbbrechen': 'Cancel',
    'n_geraete.fertig': 'Done',
    'n_geraete.kommtMit':
        'Contacts and groups follow on their own in a moment. Older messages do not: create a backup in Settings under "{sicherung}" and restore it on the new device.',
    'n_geraete.nameFrage': 'What should it be called?',

    // Am neuen Geraet.
    'n_geraete.beitrittCodeZu':
        'The other device no longer shows this code. Show a new one there and enter it here.',
    'n_geraete.beitrittAbgelaufen':
        'The other device did not confirm in time. Get a new code there and enter it here.',
    'n_geraete.beitrittVoll':
        'This identity already has 5 devices. Sign one out on another device first, then add this one.',

    // Ein Geraet mit den zwoelf Woertern, das hier niemand erwartet.
    'n_geraete.neuTitel':
        'A new device wants to use your identity. Was that you?',
    'n_geraete.neuText':
        'It knows your 12 words{art}. It gets no messages until you give it a code from here.',
    'n_geraete.neuArt': ' (kind: {art})',
    'n_geraete.neuJa': 'Yes, show code',
    'n_geraete.neuNein': 'No',
    'n_geraete.neuNeinTitel': 'Then someone knows your 12 words',
    'n_geraete.neuNeinText':
        'Do not give anyone a code. Whoever has your 12 words can still sign out your devices and take over. Look at your devices now, then create a new identity and give your contacts the new ID.',

    // Unter einem Chat mit jemandem, den man anderswo blockiert hat.
    'n_geraete.chatBlockiert':
        'You blocked this person. Nothing from them arrives any more.',
    'n_geraete.wiederFrei': 'Unblocked. You can write to each other again.',
  },
  'de': <String, String>{
    'n_geraete.startMitbenutzen':
        'Du benutzt BitDM schon auf einem anderen Gerät? Nimm „{knopf}“, dann gilt dieselbe Identität auch hier.',

    'n_geraete.zeileEins': 'Nur dieses. Hier fügst du ein weiteres hinzu.',
    'n_geraete.zeileMehr': '{n} Geräte. Hinzufügen, umbenennen, abmelden.',

    'n_geraete.entfernenNurHier':
        'Auf deinen anderen Geräten bleibt der Kontakt.',
    'n_geraete.nichtInListe':
        'Dieses Gerät ist noch nicht bestätigt. Danach kannst du hier andere Geräte abmelden.',
    'n_geraete.umbenennen': 'Umbenennen',
    'n_geraete.nameTitel': 'Name für dieses Gerät',
    'n_geraete.nameHinweis': 'Nur du siehst ihn, auf allen deinen Geräten.',
    'n_geraete.nameFeld': 'z. B. Tablet im Wohnzimmer',
    'n_geraete.nameSpeichern': 'Speichern',

    'n_geraete.listeAelter':
        'Der Server hat eine ältere Geräteliste als dieses Gerät und lässt es nicht herein. An deinem Netz liegt es nicht. Wahrscheinlich hat der Server Daten verloren. So kommst du zurück: Erstelle in den Einstellungen eine Sicherung, lösche auf diesem Gerät alles, gib deine 12 Wörter ein und bestätige es mit einem Code von deinem anderen Gerät. Danach spielst du die Sicherung ein.',

    'n_geraete.codeOffen':
        'Lass dieses Fenster offen, bis das Gerät hinzugefügt ist.',
    'n_geraete.codeRest': 'Gilt noch {zeit}',
    'n_geraete.codeFalsch':
        'Auf dem neuen Gerät wurde ein falscher Code eingegeben. Vergleiche ihn und versuch es dort noch einmal.',
    'n_geraete.codeAbgelaufen': 'Dieser Code ist abgelaufen.',
    'n_geraete.codeNeu': 'Neuer Code',
    'n_geraete.codeAbbrechen': 'Abbrechen',
    'n_geraete.fertig': 'Fertig',
    'n_geraete.kommtMit':
        'Kontakte und Gruppen kommen gleich von selbst mit. Ältere Nachrichten nicht: Erstelle dafür in den Einstellungen unter „{sicherung}“ eine Sicherung und spiel sie auf dem neuen Gerät ein.',
    'n_geraete.nameFrage': 'Wie soll es heißen?',

    'n_geraete.beitrittCodeZu':
        'Das andere Gerät zeigt diesen Code nicht mehr. Lass dir dort einen neuen zeigen und gib ihn hier ein.',
    'n_geraete.beitrittAbgelaufen':
        'Das andere Gerät hat nicht rechtzeitig bestätigt. Hol dir dort einen neuen Code und gib ihn hier ein.',
    'n_geraete.beitrittVoll':
        'Diese Identität hat schon 5 Geräte. Melde erst auf einem anderen Gerät eines davon ab, dann füg dieses hinzu.',

    'n_geraete.neuTitel':
        'Ein neues Gerät möchte deine Identität benutzen. Warst du das?',
    'n_geraete.neuText':
        'Es kennt deine 12 Wörter{art}. Nachrichten bekommt es erst, wenn du ihm von hier einen Code gibst.',
    'n_geraete.neuArt': ' (Art: {art})',
    'n_geraete.neuJa': 'Ja, Code zeigen',
    'n_geraete.neuNein': 'Nein',
    'n_geraete.neuNeinTitel': 'Dann kennt jemand deine 12 Wörter',
    'n_geraete.neuNeinText':
        'Gib niemandem einen Code. Wer deine 12 Wörter hat, kann deine Geräte trotzdem abmelden und selbst übernehmen. Sieh jetzt nach deinen Geräten. Leg danach eine neue Identität an und gib deinen Kontakten die neue ID.',

    'n_geraete.chatBlockiert':
        'Du hast diese Person blockiert. Von ihr kommt nichts mehr an.',
    'n_geraete.wiederFrei': 'Aufgehoben. Ihr könnt euch wieder schreiben.',
  },
};
