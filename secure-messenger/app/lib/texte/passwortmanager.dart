// Texte fuer "Im Passwortmanager speichern" und "Aus dem Passwortmanager holen"
// (oberflaeche/home/passwortmanager.dart). KURZ: Meldungen hoechstens 90 Zeichen, Fehler 120. Was
// man sonst wissen will, steht in der Hilfe ('hilfe.passwortmanager').
//
// NIE "GESPEICHERT" BEHAUPTEN, WO ES NIEMAND WEISS: der Browser sagt nicht, ob der
// Nutzer zugestimmt hat ('browserFragt'). Bei einem unbekannten Fehler auch nicht das
// Gegenteil ('unklar').
const Map<String, Map<String, String>> textePasswortmanager = {
  'en': <String, String>{
    'passwortmanager.speichern': 'Save to password manager',
    'passwortmanager.warnTitel': 'Save to your password manager?',
    'passwortmanager.warnText':
        'Anyone who gets into your password manager has your whole identity. The entry stays there even if you delete BitDM.',
    'passwortmanager.trotzdem': 'Save anyway',
    'passwortmanager.gespeichert': 'Saved to your password manager. Keep the words on paper too.',
    'passwortmanager.browserFragt': 'Your browser may now ask. Check afterwards that the entry is there.',
    'passwortmanager.nichts': 'Nothing was saved.',
    'passwortmanager.unklar': 'BitDM does not know whether it was saved. Check your password manager.',
    'passwortmanager.keiner': 'No password manager set up here supports this. You can copy the words.',
    'passwortmanager.anderer': 'Other password manager',
    // Steht ueber den Woertern in den Einstellungen, wo es den Knopf gibt; sonst
    // 'phraseShowWarn' ("do not type them anywhere").
    'passwortmanager.zeigenWarn':
        'Anyone who sees these words can be you. No photos, and only enter them in BitDM.',

    'passwortmanager.holen': 'Get from password manager',
    'passwortmanager.geholt': '12 words filled in. They must be for your BitDM identity, not your wallet.',
    'passwortmanager.ungueltig': 'This entry does not contain 12 valid words. Nothing was filled in.',
    'passwortmanager.keinEintrag': 'No entry was found or chosen.',
    'passwortmanager.holenFehler':
        'That did not work. Nothing was filled in.',

    // Das Formular im Browser (web/passwortmanager.js).
    'passwortmanager.formSpeichern':
        'Tap “Save”. Your browser or password manager will then ask.',
    'passwortmanager.formHolen': 'Tap the field and choose the “BitDM” entry.',
    'passwortmanager.formName': 'Entry',
    'passwortmanager.formWoerter': '12 words',
    'passwortmanager.formUebernehmen': 'Fill in',
    'passwortmanager.formJa': 'Save',

    // Wo es den Knopf nicht gibt. Warum, steht in der Hilfe ('hilfe.passwortmanager').
    'passwortmanager.nichtHier': 'In this app, only copying gets them into your password manager.',
  },
  'de': <String, String>{
    'passwortmanager.speichern': 'Im Passwortmanager speichern',
    'passwortmanager.warnTitel': 'Wirklich im Passwortmanager speichern?',
    'passwortmanager.warnText':
        'Wer in deinen Passwortmanager kommt, hat deine ganze Identität. Der Eintrag bleibt dort, auch wenn du BitDM löschst.',
    'passwortmanager.trotzdem': 'Trotzdem speichern',
    'passwortmanager.gespeichert': 'Im Passwortmanager gespeichert. Behalte die Wörter auch auf Papier.',
    'passwortmanager.browserFragt':
        'Dein Browser fragt jetzt vielleicht. Sieh danach nach, ob der Eintrag da ist.',
    'passwortmanager.nichts': 'Es wurde nichts gespeichert.',
    'passwortmanager.unklar':
        'BitDM weiß nicht, ob gespeichert wurde. Sieh in deinem Passwortmanager nach.',
    'passwortmanager.keiner': 'Kein passender Passwortmanager eingerichtet. Du kannst die Wörter kopieren.',
    'passwortmanager.anderer': 'Anderer Passwortmanager',
    'passwortmanager.zeigenWarn':
        'Wer diese Wörter sieht, kann du sein. Nicht fotografieren, nur in BitDM eingeben.',

    'passwortmanager.holen': 'Aus dem Passwortmanager holen',
    'passwortmanager.geholt':
        'Zwölf Wörter eingetragen. Es müssen die deiner Identität sein, nicht die der Wallet.',
    'passwortmanager.ungueltig':
        'In diesem Eintrag stehen keine gültigen zwölf Wörter. Nichts wurde übernommen.',
    'passwortmanager.keinEintrag': 'Kein Eintrag gefunden oder gewählt.',
    'passwortmanager.holenFehler':
        'Das hat nicht geklappt. Es wurde nichts übernommen.',

    'passwortmanager.formSpeichern':
        'Tippe auf „Speichern“. Danach fragt dein Browser oder Passwortmanager.',
    'passwortmanager.formHolen': 'Tippe ins Feld und wähle den Eintrag „BitDM“.',
    'passwortmanager.formName': 'Eintrag',
    'passwortmanager.formWoerter': '12 Wörter',
    'passwortmanager.formUebernehmen': 'Übernehmen',
    'passwortmanager.formJa': 'Speichern',

    'passwortmanager.nichtHier': 'In den Passwortmanager geht es in dieser App nur über Kopieren.',
  },
};
