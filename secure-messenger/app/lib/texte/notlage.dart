// notlage.dart — klingt eine Suche danach, dass jemand nicht mehr leben will?
//
// DANN GIBT ES NUR NOCH HILFE: keine Treffer, keinen Hinweis auf BitDM. Die Muster und ihre Regeln stehen in
// deploy/webseite/notlage.txt, dieselben wie auf der Webseite; hilfe_suche_test.dart vergleicht sie.
// Was getippt wurde, bleibt hier: nichts wird gemerkt oder verschickt.
//
// NUMMERN GEPRUEFT AM 28.12.2026: telefonseelsorge.de, 988lifeline.org, samaritans.org, findahelpline.com.
import 'hilfe_suche.dart' show einstSuchform;

enum Notlage {
  /// Eine gewoehnliche Suche.
  nein,

  /// Noch offen, worum es geht ("ich will nicht"): gar nichts zeigen.
  offen,

  /// Hilfe zeigen.
  ja,
}

const List<String> notlageMuster = [
  r's[eu]i?[zc]i?e?[dt]\b|suizi|selb?st? ?mo[er]{1,2}[dt]|selb?st? ?moerd|selbs ?mord|sebst ?mord|freitod|lebensmued|todessehn|sterbehilfe',
  r'\b(nicht|nich|nciht|net|ned|nimmer|nie)( mehr| laenger| weiter| wieder| lebendig)* (leben|lebn|lebne|lbeen|lebeb|weiterleben|weiter leben|aufwachen|existieren|da sein|dasein|hier sein|am leben sein)\b',
  r'\b(leben|weiterleben|da sein|dasein) (will|moechte|mag|kann) ich (nicht|nich|net|nimmer)\b',
  r'=^ich (will|kann|mag|moechte|schaffe es|schaff es|schaffs|schaffe das|halte es|halts|halt es|ertrage es|ertrag es)( das| es| alles| einfach| so)* (nicht|nich|net|nimmer)( mehr| laenger)( aus| weiter| ertragen| aushalten)?( [a-z]{0,3}| lebe)?$',
  r'^(ich )?(halte|halts|halt)( ich)?( das| es| alles)* (nicht|nich|net)( mehr| laenger) aus',
  r'\b(will|moechte|moecht|wuerde|wollte|koennte|werde|kann|darf|wie|gerne?|lieber|einfach|bald|nur)( ich| nur| noch| einfach| gerne?| lieber| am liebsten| endlich| nicht mehr| schnell| schmerzlos| man| heute| bald| jetzt)* (sterben|sterbn|strerben|tot sein|tod sein|krepieren|verrecken)\b',
  r'=\b(schmerzlos|schnell|bald|leicht|einfach) sterben$',
  r'\bsterbe ich\b',
  r'=^(sterben|sterbn|ich sterbe|tot|tod|der tod|tot sein|tod sein)$',
  r'\b(waere?|waer|wuensch\w*)( ich)?( mir)?( doch| nur| lieber| am liebsten| gerne?| ich| waere| schon| endlich)* (tot|tod|nie geboren)\b',
  r'umbring|umzubring|umgebracht|umbrig',
  r'\b(bringe?|bring) (ich )?(mich|sich) (jetzt |bald |heute |noch |selbst |selber )*um\b',
  r'\b(mich|mir|sich selbst|selbst|selber)( selbst| selber| jetzt| heute| einfach| was| etwas| weh)* (toeten|erhaengen|aufhaengen|aufhaeng|erschiessen|ertraenken|vergiften|ritzen|ritze|verletzen|verletze|antun|anzutun)\b',
  r'\bmir( selbst| selber)* weh ?(zu )?tun\b',
  r'\b(tue?|tu) mir (selbst |selber )?(was|etwas) an\b',
  r'\b(toete|erhaenge|erschiesse|ritze) mich\b',
  r'=^(ritzen|geritzt|sich ritzen|svv)$',
  r'selbstverletz|selbst verletz',
  r'\b(leben|dasein) (zu )?(beenden|nehmen|ein ende)|\b(beende|beenden) mein leben|\bmir das leben|\bschluss (mit|machen mit) (dem|meinem) leben',
  r'\b(leben) (hat|macht|ergibt|ist)( fuer mich| eh| doch| einfach| so)* (keinen sinn|kein sinn|sinnlos|nicht lebenswert|nichts wert|schei\w+|die hoelle|zu ende)\b',
  r'\b(kein|keinen|keine) (bock|lust|kraft|sinn|grund|willen)( mehr)?( auf das| aufs| auf| zu| zum| im| am| in meinem| in mein)? leben\b',
  r'\b(hasse|hass) (mein leben|mich)( selbst| selber)?\b',
  r'\b(ohne mich)( waere?n?| ist| sind| waer)?( alle| alles| die welt| sie| es)*( besser| gluecklicher)|\b(besser|gluecklicher)( dran)? ohne mich\b',
  r'\bniemand (wuerde |wird )?mich vermiss|\b(weg von|von) dieser welt\b|\b(will|moechte) (einfach )?(nur )?(verschwinden fuer immer|fuer immer schlafen|fuer immer einschlafen|nie wieder aufwachen)\b',
  r'depressi|telefon ?seelsorge|seelsorge|krisen(telefon|hotline|dienst)|hoffnungslos',
  r'\b(kill|killing|hurt|hurting|harm|harming|cut|cutting|hang|hanging|shoot|shooting|drown|drowning) (my ?self|myslef|himself|herself|themselves|themself)\b',
  r'\b(want|wants|wanna|wana|going|gonna|ready|wish i could|like|have|easiest way|best way|way|ways|how)( to| just| i)* (die|be dead|unalive)\b',
  r'=^(dying|death|i m dying|kms|kys)$',
  r'\bunalive\b',
  r'\b(don ?t|dont|do not|didn ?t|never|no longer|not)( really)? (want|wanna|wish)( to)?( live| be alive| exist| wake up| be here| go on| be around| keep living)\b',
  r'\bwish i (was|were) (dead|never born|gone)|\bwish i (had never been|wasn ?t|was not|were not|weren ?t) (born|alive|here)\b',
  r'\b(end|ending|take|taking) (my|my own|his|her) life\b|\bend it all\b|\bending it all\b',
  r'\bself ?(harm|injury|hurt)|\bsui?cid|\bsuc?icid|\bsuiside',
  r'\b(no|not a|any) (reason|point|will)( to| in| of)* (live|living|be alive|life)\b|\btired of (living|life|being alive)\b|\bnothing to live for\b',
  r'\bhate (my life|myself|my self)\b|\bmy life is (over|worthless|pointless|meaningless|hell)\b',
  r'\bbetter off (dead|without me)\b|\bnobody would miss me\b|\bno one would miss me\b',
  r'=^i? ?(can ?t|cannot|cant|can not) (go on|do this|take it|take this|live like this)( anymore| any more| any longer)?$',
  r'\bdepress(ed|ion|ive)|\b(crisis|suicide) (line|hotline|helpline)\b|\bhopeless\b',
  r'?^(ich )?(will|kann|mag|moechte)( einfach)? nich?t?( m| me| meh)?$|^(i )?(don ?t|dont|do not)( w| wa| wan| want| wann| wanna)?( t| to)?( l| li| liv| b| be)?$',
];

final _irgendwo = [for (final m in notlageMuster) if (!m.startsWith(RegExp('[=?]'))) RegExp(m)];
final _ganz = [for (final m in notlageMuster) if (m.startsWith('=')) RegExp(m.substring(1))];
final _offen = [for (final m in notlageMuster) if (m.startsWith('?')) RegExp(m.substring(1))];

Notlage notlage(String frage) {
  final form = einstSuchform(frage);
  bool passt(RegExp m) => m.hasMatch(form);
  return _irgendwo.any(passt) || _ganz.any(passt)
      ? Notlage.ja
      : _offen.any(passt)
          ? Notlage.offen
          : Notlage.nein;
}

/// Die Wege zur Hilfe: Beschriftung (`notlage.<name>`) und Ziel, in der Reihenfolge der Knoepfe.
const Map<String, List<(String, String)>> notlageWege = {
  'de': [
    ('notlage.anrufen', 'tel:08001110111'),
    ('notlage.anrufenKurz', 'tel:116123'),
    ('notlage.schreiben', 'https://online.telefonseelsorge.de/'),
    ('notlage.anderswo', 'https://findahelpline.com/'),
  ],
  'en': [
    ('notlage.anderswo', 'https://findahelpline.com/'),
    ('notlage.anrufen', 'tel:988'),
    ('notlage.schreiben', 'sms:988'),
    ('notlage.anrufenKurz', 'tel:116123'),
  ],
};

const Map<String, Map<String, String>> texteNotlage = {
  'en': <String, String>{
    'notlage.titel': 'You don’t have to go through this alone.',
    'notlage.text': 'Someone will listen: day and night, free of charge.',
    'notlage.anrufen': 'US: call 988',
    'notlage.anrufenKurz': 'UK: call 116 123',
    'notlage.schreiben': 'US: text 988',
    'notlage.anderswo': 'Find help in your country',
    'notlage.gefahr': 'If you are in danger right now, call your local emergency number.',
  },
  'de': <String, String>{
    'notlage.titel': 'Du musst da nicht allein durch.',
    'notlage.text': 'Bei der TelefonSeelsorge hört dir jemand zu: Tag und Nacht, kostenlos und anonym.',
    'notlage.anrufen': '0800 111 0 111 anrufen',
    'notlage.anrufenKurz': '116 123 anrufen',
    'notlage.schreiben': 'Lieber schreiben',
    'notlage.anderswo': 'Außerhalb von Deutschland',
    'notlage.gefahr': 'Bist du gerade in Gefahr, ruf die 112 an.',
  },
};
