// Texte fuer das Paket "export" (Erstnutzer-Paket, Dezember 2026).
//
// Jeder neue Schluessel beginnt mit "export." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('export.…') bzw. textFuer().
const Map<String, Map<String, String>> texteExport = {
  'en': <String, String>{
    'export.menu': 'Export chat',
    'export.title': 'Export chat',
    'export.warn': 'The file is NOT encrypted. Anyone who gets it can read the whole chat.',
    'export.asText': 'As text',
    'export.asHtml': 'As web page',
    'export.saved': 'Saved:',
    'export.failed': 'The chat could not be exported. No file was created.',
    'export.fileTitle': 'BitDM chat with {name}',
    'export.fileDate': 'Exported on {zeit}',
    'export.fileWarn':
        'NOTE: This file is NOT encrypted. Anyone who gets it can read it.',
    'export.fileNoOnce':
        'Not included: view-once items, messages that delete themselves and parts of the twelve words.',
    'export.me': 'Me',
    'export.attachment': 'Attachment',
    'export.poll': 'Poll',
    'export.payment': 'Payment',
    'export.deleted': 'Deleted for everyone',
    'export.empty': 'There are no messages to export.',
  },
  'de': <String, String>{
    'export.menu': 'Chat exportieren',
    'export.title': 'Chat exportieren',
    'export.warn':
        'Die Datei ist NICHT verschlüsselt. Wer sie bekommt, kann den ganzen Chat '
            'lesen.',
    'export.asText': 'Als Text',
    'export.asHtml': 'Als Webseite',
    'export.saved': 'Gespeichert:',
    'export.failed': 'Der Chat ließ sich nicht exportieren. Es wurde keine Datei angelegt.',
    'export.fileTitle': 'BitDM-Chat mit {name}',
    'export.fileDate': 'Exportiert am {zeit}',
    'export.fileWarn':
        'ACHTUNG: Diese Datei ist NICHT verschlüsselt. Wer sie bekommt, kann sie lesen.',
    'export.fileNoOnce':
        'Nicht enthalten: Einmal-Ansichten, Nachrichten, die sich selbst löschen, und Teile der zwölf Wörter.',
    'export.me': 'Ich',
    'export.attachment': 'Anhang',
    'export.poll': 'Umfrage',
    'export.payment': 'Zahlung',
    'export.deleted': 'Für alle gelöscht',
    'export.empty': 'Es gibt keine Nachrichten zu exportieren.',
  },
};
