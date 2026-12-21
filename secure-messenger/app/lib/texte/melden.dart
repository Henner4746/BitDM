// Texte fuer das Paket "melden" (Erstnutzer-Paket, Dezember 2026).
//
// Jeder neue Schluessel beginnt mit "melden." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('melden.…') bzw. textFuer().
//
// "melden.text.…" sind die Beschriftungen IM Meldetext (lib/core/meldung.dart),
// alles andere steht im Meldeblatt (lib/oberflaeche/home/melden.dart).
const Map<String, Map<String, String>> texteMelden = {
  'en': <String, String>{
    'melden.knopf': 'Report',
    'melden.titel': 'Report',
    'melden.id': 'Reported ID',
    'melden.grundFrage': 'Why are you reporting?',
    'melden.grund.belaestigung': 'Harassment',
    'melden.grund.betrug': 'Fraud or spam',
    'melden.grund.illegal': 'Illegal content',
    'melden.grund.sonstiges': 'Something else',
    'melden.grundFehlt': 'Pick a reason first.',
    'melden.nachrichten': 'Include messages (optional)',
    'melden.nachrichtenHinweis':
        'BitDM can’t read your chats. The report only includes the messages you tick here, as readable text. Nothing is ticked at first.',
    'melden.du': 'You',
    'melden.umfang0': 'The report includes: the ID and the reason.',
    'melden.umfang1':
        'The report includes: the ID, the reason and 1 message you picked.',
    'melden.umfang':
        'The report includes: the ID, the reason and {n} messages you picked.',
    'melden.blockieren': 'Report and block',
    'melden.blockierenSub':
        'Also blocks this ID on this device and deletes the chat here. The report is put together first.',
    'melden.blockierenFehler': 'Blocking didn’t work.',
    'melden.wir':
        'What we do: we can’t see any messages, only what you send us. We can block this ID on our own relay. We report criminal content to the authorities when it is reported to us.',
    'melden.mailHinweis':
        'The report goes as an email from your mail app to kontakt@bitdm.net. We will see your email address. An email is not as well protected as a BitDM chat.',
    'melden.senden': 'Send by email',
    'melden.kopieren': 'Copy text',
    'melden.kopiert':
        'The report is copied. Send it by email to kontakt@bitdm.net.',
    'melden.keinMail':
        'No mail app opened. The report is copied. Send it by email to kontakt@bitdm.net.',
    'melden.zuLang':
        'The report was too long for the mail link. It is copied: paste it into the email.',
    'melden.einfuegen': '(Paste the copied report here.)',
    'melden.mailOffen':
        'Your mail app is open. The report is only sent once you send the email there.',
    'melden.text.id': 'Reported ID',
    'melden.text.grund': 'Reason',
    'melden.text.nachrichten': 'Selected messages',
    'melden.text.ich': 'Me',
    'melden.text.gemeldet': 'Reported',
  },
  'de': <String, String>{
    'melden.knopf': 'Melden',
    'melden.titel': 'Melden',
    'melden.id': 'Gemeldete ID',
    'melden.grundFrage': 'Warum meldest du?',
    'melden.grund.belaestigung': 'Belästigung',
    'melden.grund.betrug': 'Betrug oder Spam',
    'melden.grund.illegal': 'Illegale Inhalte',
    'melden.grund.sonstiges': 'Sonstiges',
    'melden.grundFehlt': 'Wähl zuerst einen Grund.',
    'melden.nachrichten': 'Nachrichten mitschicken (freiwillig)',
    'melden.nachrichtenHinweis':
        'BitDM kann deine Chats nicht lesen. Mit der Meldung gehen nur die Nachrichten mit, die du hier ankreuzt, als lesbarer Text. Am Anfang ist nichts angekreuzt.',
    'melden.du': 'Du',
    'melden.umfang0': 'In der Meldung steht: die ID und der Grund.',
    'melden.umfang1':
        'In der Meldung steht: die ID, der Grund und 1 Nachricht, die du ausgewählt hast.',
    'melden.umfang':
        'In der Meldung steht: die ID, der Grund und {n} Nachrichten, die du ausgewählt hast.',
    'melden.blockieren': 'Melden und blockieren',
    'melden.blockierenSub':
        'Blockiert diese ID auf diesem Gerät gleich mit und löscht den Chat hier. Die Meldung entsteht vorher.',
    'melden.blockierenFehler': 'Blockieren hat nicht geklappt.',
    'melden.wir':
        'Was wir tun: Wir sehen keine Nachrichten, nur das, was du uns schickst. Wir können diese ID an unserem eigenen Relay sperren. Strafbare Inhalte melden wir den Behörden, wenn sie uns gemeldet werden.',
    'melden.mailHinweis':
        'Die Meldung geht als E-Mail aus deinem Mailprogramm an kontakt@bitdm.net. Wir sehen dann deine Mailadresse. Eine E-Mail ist nicht so gut geschützt wie ein BitDM-Chat.',
    'melden.senden': 'Per E-Mail senden',
    'melden.kopieren': 'Text kopieren',
    'melden.kopiert':
        'Die Meldung ist kopiert. Schick sie per E-Mail an kontakt@bitdm.net.',
    'melden.keinMail':
        'Es ging kein Mailprogramm auf. Die Meldung ist kopiert. Schick sie per E-Mail an kontakt@bitdm.net.',
    'melden.zuLang':
        'Die Meldung war zu lang für den Mail-Link. Sie ist kopiert: Füg sie in die E-Mail ein.',
    'melden.einfuegen': '(Füg hier die kopierte Meldung ein.)',
    'melden.mailOffen':
        'Dein Mailprogramm ist offen. Die Meldung ist erst raus, wenn du die E-Mail dort abschickst.',
    'melden.text.id': 'Gemeldete ID',
    'melden.text.grund': 'Grund',
    'melden.text.nachrichten': 'Ausgewählte Nachrichten',
    'melden.text.ich': 'Ich',
    'melden.text.gemeldet': 'Gemeldet',
  },
};
