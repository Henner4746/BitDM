// Texte fuer das Paket "gruppen_hinweise" (Erstnutzer-Paket, Dezember 2026).
//
// Jeder neue Schluessel beginnt mit "gruppen_hinweise." und steht in 'en' UND 'de'.
// Abgerufen wird er wie jeder andere Text mit t('gruppen_hinweise.…') bzw. textFuer().
//
// Die grauen Zeilen im Gruppenverlauf (lib/core/gruppen_hinweise.dart).
// {wer} ist der Spitzname oder die Kurzform der Adresse, {name} der neue
// Gruppenname. Die "du"-Fassungen gelten, wenn es einen selbst betrifft.
const Map<String, Map<String, String>> texteGruppenHinweise = {
  'en': <String, String>{
    'gruppen_hinweise.hinzugefuegt': '{wer} was added',
    'gruppen_hinweise.duHinzugefuegt': 'You were added',
    'gruppen_hinweise.verlassen': '{wer} left the group',
    'gruppen_hinweise.duVerlassen': 'You left the group',
    'gruppen_hinweise.entfernt': '{wer} was removed',
    'gruppen_hinweise.duEntfernt': 'You were removed',
    'gruppen_hinweise.nichtMehrDabei': '{wer} is no longer in the group',
    'gruppen_hinweise.duNichtMehrDabei': 'You are no longer in the group',
    'gruppen_hinweise.umbenannt': 'Group renamed to "{name}"',
    'gruppen_hinweise.zweiterVerwalter':
        'Two people claim to be the admin of this group, one of them is {wer}',
  },
  'de': <String, String>{
    'gruppen_hinweise.hinzugefuegt': '{wer} wurde hinzugefügt',
    'gruppen_hinweise.duHinzugefuegt': 'Du wurdest hinzugefügt',
    'gruppen_hinweise.verlassen': '{wer} hat die Gruppe verlassen',
    'gruppen_hinweise.duVerlassen': 'Du hast die Gruppe verlassen',
    'gruppen_hinweise.entfernt': '{wer} wurde entfernt',
    'gruppen_hinweise.duEntfernt': 'Du wurdest entfernt',
    'gruppen_hinweise.nichtMehrDabei': '{wer} ist nicht mehr in der Gruppe',
    'gruppen_hinweise.duNichtMehrDabei': 'Du bist nicht mehr in der Gruppe',
    'gruppen_hinweise.umbenannt': 'Gruppe umbenannt in „{name}“',
    'gruppen_hinweise.zweiterVerwalter':
        'Zwei Personen geben sich als Admin dieser Gruppe aus, eine davon ist {wer}',
  },
};
