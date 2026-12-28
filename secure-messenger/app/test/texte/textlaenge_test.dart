// textlaenge_test.dart — die Seiten sagen, was man tun kann. Warum und wie genau, steht in der Hilfe.
//
// Erklaerungen gehoeren in die Hilfe. Damit es so bleibt, hat jede Stelle eine Obergrenze. WIRD EIN TEXT ZU LANG:
// kuerzen, und was dabei wegfaellt, in lib/texte/hilfe.dart unterbringen. Passt die Wahrheit nicht
// hinein (eine Warnung vor Datenverlust, Geldverlust oder Mitlesen), kommt er mit Grund in
// [_ausnahmen].
import 'dart:io';

import 'package:bitdm/data.dart';
import 'package:bitdm/texte/alle.dart';
import 'package:bitdm/texte/n_webtabs.dart' show browserFassung;
import 'package:flutter_test/flutter_test.dart';

/// Karte, Hinweis, Meldung, Satz in einem Fenster: alles, was unten nicht genannt ist.
const _sonst = 90;

/// Unter dem Namen einer Zeile in den Einstellungen.
const _zeile = 50;
const _zeilen = {
  'autoScrollSub', 'coverSub', 'decryptFxSub', 'nearOnlySub', 'nearOthersSub', 'nearbyUseSub',
  'panicPwSub', 'panicSub', 'phraseShowSub', 'presenceSub', 'quietHoursSub', 'themeDriftSub',
  'torSub', 'trustSub', 'walletSub', 'wipeSub', 'bioSub', 'devpinSub', 'hwSub', 'pwSub',
  'screenshotSub', 'connTestRowSub', 'wipeCodeNone', 'wipeCodeIsSet',
  'barrierefreiheit_darstellung.kontrast_hinweis', 'barrierefreiheit_darstellung.schrift_hinweis',
  'blockieren.listeSub', 'gruppen_verwaltung.anheftenSub', 'gruppen_verwaltung.stummSub',
  'melden.blockierenSub', 'hilfe.zeileSub', 'n_apple.leisteSub', 'n_apple.meldungenHandSub', 'n_apple.naheHandSub',
  'n_apple.screenshotIphone', 'n_apple.screenshotMac', 'n_apple.torIphone',
  'n_apple.bioSub', 'n_apple.bioHandSub', 'n_einst.holenSub', 'n_einst.leseSub',
  'n_einst.panikBraucht', 'n_einst.selbstSub', 'n_einst.sperreAus', 'n_einst.tippSub',
  'n_einst.kontoSub', 'n_einst.sicherungSub', 'n_einst.chatsSub', 'n_geraete.zeileEins',
  'n_geraete.zeileMehr', 'n_glas.sub', 'n_glas.folgt', 'n_apple.glasSub', 'n_apple.glasSubHand',
  'n_pcstart.keinScreenshotSchutz', 'n_rest.datenschutzSub', 'n_update.schalterSub',
  'n_webtabs.pushPasswort', 'sicherung.erinnernSub', 'sicherung.untertitel',
};

/// Eine leere Liste.
const _leer = 60;
const _leere = {
  'noChats', 'starEmpty', 'noResults', 'notesEmpty', 'myIdEmpty', 'blockieren.leer',
  'n_einst.nichts', 'n_liste.leerGruppen', 'walletNoHistory',
};

/// Etwas ging nicht, oder es stimmt etwas nicht: was los ist und was man tun kann.
const _fehler = 120;
const _fehlertexte = {
  'restoreChecksum', 'restoreFailed', 'wipeFailed', 'lockedNoFactor', 'lockNoScreenLockBody',
  'geraeteRelayVerschweigt', 'geraetelisteWiderspruch', 'backupFailed', 'attachNoPicker',
  'keyStoreOther', 'payErr_woerter', 'payNoWallet', 'walletIdentitaetsWoerter', 'walletServerHttps',
  'einladungslink_app.linkKaputt', 'fotos.keineKamera', 'melden.keinMail',
  'n_apple.schluesselbundIphone', 'n_apple.schluesselbundMac', 'n_apple.offenText', 'n_apple.ratTor',
  'n_apple.kameraMac', 'n_apple.fingerFehlt', 'n_apple.fingerGesperrt', 'n_apple.bioUngueltig',
  'n_apple.bioWoerter', 'n_apple.bioHandWoerter', 'n_apple.bioHandFehlt', 'n_apple.bioHandGesperrt',
  'n_browser.dateienNochDa', 'n_browser.speicherVoll',
  'n_geraete.codeFalsch', 'n_geraete.beitrittCodeZu', 'n_geraete.beitrittAbgelaufen',
  'n_geraete.beitrittVoll', 'n_leitung.keinInternet', 'n_leitung.ratInternet', 'n_leitung.ratServer',
  'n_leitung.ratIdWeg', 'n_leitung.ratFunk', 'n_leitung.ratTor', 'n_meldungen.ausTextWeb',
  'n_meldungen.ausGehtNicht', 'n_meldungen.pushFremd', 'n_notfall.bundZu', 'n_pcstart.offenText',
  'relay.gesperrt', 'relay.geraeteVoll', 'n_rest.zuGross', 'n_rest.kameraStreikt',
  'n_sicher.fremdeDatenPruefen', 'n_sicher.ordnerFest', 'n_sicher.speicherAusweg',
  'n_sicher.neuAnfangenFehler', 'n_sicher.walletUnlesbar', 'n_sicher.walletNichtGeloescht',
  'n_sperre.datenKaputt', 'n_sperre.keinPlatz', 'n_sperre.bioUngueltig', 'n_sperre.bioWoerter',
  'n_sperre.geraetUngueltig', 'n_sperre.geraetWoerter', 'n_sperre.geraet.keinFinger',
  'n_sperre.geraet.keineSperre', 'n_sperre.stick.nichtEingesteckt', 'n_sperre.stick.fehler',
  'n_sperre.stick.neuAnsetzen', 'n_sperre.stick.nichtBeruehrt', 'n_verlauf.linkName',
  'n_verlauf.linkZeichen', 'n_verlauf.linkOffen', 'n_wallet.unklarText', 'n_wallet.zuViele',
  'n_wallet.unverstaendlich', 'n_wallet.serverNichtGespeichert', 'n_wallet.woerter_pruefsumme',
  'n_webtabs.anhangKlemmt', 'n_webtabs.pushVerboten', 'n_anhang.keinPlatz',
  'passwort_staerke.zuSchwach', 'qr_am_pc.keineIdInAblage', 'qr_am_pc.keinQrImBild',
  'schluessel_pruefung.qrPasstNicht', 'sicherung.ohneText', 'einstieg.probeFalsch',
  'n_einstieg.probeFalschMehr', 'n_einstieg.beitrittStumm', 'n_einstieg.anfrageGingNicht',
};

/// Eine Rueckfrage, bevor etwas geschieht: die Folge.
const _rueckfrage = 160;
const _rueckfragen = {
  'backupFilesAsk',
  'geraeteAbmeldenFrage', 'geraeteDiesesAbmeldenFrage', 'beitrittZuruecksetzenFrage', 'panicBody',
  'deleteAllBody', 'wipeAskText', 'panicPwBody', 'removeAsk', 'metaKept', 'wipeCodeBody',
  'walletWordsText', 'empfang_hinweise.sofortText', 'n_sperre.sofortText',
  'gruppen_verwaltung.entfernenText', 'gruppen_verwaltung.wiederText', 'n_geraete.neuNeinText',
  'n_gruppen.verlassenText', 'n_gruppen.verlassenAdmin', 'n_gruppen.verlassenAllein',
  'n_gruppen.loeschenText', 'n_kontaktweg.ablehnenText', 'n_notfall.letzteText',
  'n_notfall.walletGehtMit', 'n_notfall.teilFrageText', 'n_notfall.teilSchon',
  'n_notfall.teileZuWenigText', 'n_sicher.alteDatenFrage', 'n_sicher.fremdeDatenFrage',
  'n_sicher.neuAnfangenFrage', 'n_sperre.reset1Text', 'n_sperre.reset2Text',
  'n_sperre.neuNachWoertern', 'n_sperre.neuNachSchaden', 'n_update.androidFrage',
  'n_wallet.nochmalText', 'n_wallet.nochmalUnklar', 'n_wallet.vergessenFrage',
  'secureSkipBody', 'n_einstieg.ersetzenText', 'n_einstieg.ersetzenWallet',
  'n_webtabs.tabOhnePasswort', 'n_webtabs.tabFrageText', 'n_zeit.leerenText', 'n_zeit.leerenNotizen',
};

/// Laenger als erlaubt, und warum. Der Wert ist die Laenge, bei der es bleiben muss.
const _ausnahmen = <String, (int, String)>{
  'keyStoreLinux': (170, 'BitDM geht hier nicht auf, die Hilfe ist also nicht zu erreichen'),
  'walletIntro': (140, 'Geldverlust und wer mitsieht, beides vor dem Anlegen'),
  'trustMsg': (180, 'Nachricht an einen Freund, der sonst nichts davon weiss'),
  'export.fileNoOnce': (110, 'steht in der exportierten Datei'),
  'n_apple.leisteSubFrist': (75, 'auch der gesperrte Mac beendet den Empfang, das erraet niemand'),
  'n_apple.leisteSubSofort': (75, 'dasselbe'),
  'n_update.macSchritte': (290, 'Handgriffe ausserhalb von BitDM, waehrend es zu ist'),
};

/// Der Passwortmanager hat seine eigene Pruefung (passwortmanager_test.dart). Was im Einstieg
/// noch kuerzer sein muss als hier, prueft einstieg_test.dart.
bool _woanders(String k) => k.startsWith('passwortmanager.');

/// Nicht auf einer Seite zu lesen: die Hilfe selbst, die Nutzungsregeln, Woerter fuer die Suche,
/// Texte fuer die Vorlesefunktion.
bool _nichtSichtbar(String k) =>
    k.startsWith('hilfe.') && k != 'hilfe.zeileSub' ||
    k.startsWith('nutzungsregeln.') ||
    k.startsWith('n_einst.w_') ||
    k.startsWith('barrierefreiheit_semantik.') ||
    k.startsWith('n_vorlesen.') ||
    const {'n_apple.geoeffnet', 'n_webtabs.pushHilfe', 'n_verlauf.monate', 'n_verlauf.wochentage'}
        .contains(k);

int _grenze(String k) =>
    _ausnahmen[k]?.$1 ??
    (_zeilen.contains(k)
        ? _zeile
        : _leere.contains(k)
            ? _leer
            : _fehlertexte.contains(k)
                ? _fehler
                : _rueckfragen.contains(k)
                    ? _rueckfrage
                    : _sonst);

void main() {
  final tabellen = [strings, ...zusatzTexte, browserFassung];

  test('KEIN TEXT IST LAENGER, ALS SEINE STELLE VERTRAEGT', () {
    final zuLang = <String>[
      for (final tabelle in tabellen)
        for (final MapEntry(key: sprache, value: texte) in tabelle.entries)
          for (final MapEntry(key: k, value: text) in texte.entries)
            if (!_woanders(k) && !_nichtSichtbar(k) && text.length > _grenze(k))
              '$sprache/$k: ${text.length} statt hoechstens ${_grenze(k)}: $text',
    ];
    expect(zuLang, isEmpty,
        reason: 'Kuerzen; was wegfaellt, kommt in die Hilfe (siehe oben).\n${zuLang.join('\n')}');
  });

  test('die Listen nennen nur, was es gibt', () {
    final da = {for (final t in tabellen) ...t['de']!.keys};
    for (final k in [..._zeilen, ..._leere, ..._fehlertexte, ..._rueckfragen, ..._ausnahmen.keys]) {
      expect(da, contains(k), reason: k);
    }
  });

  // Beim Kuerzen und beim Zusammenfuehren faellt leicht ein Schluessel weg, den noch jemand
  // benutzt. Zu sehen waere dann der Schluessel selbst.
  test('JEDER TEXT, DEN EINE SEITE HOLT, IST DA', () {
    final da = {for (final t in tabellen) ...t['de']!.keys};
    final fehlt = <String>{};
    final holt = RegExp(r"\bt\(\s*'([\w.]+)'\s*\)");
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      // Dort setzt t() den Anfang selbst davor.
      final davor = f.path.endsWith('tab_hinweis.dart') ? 'n_webtabs.' : '';
      for (final m in holt.allMatches(f.readAsStringSync())) {
        if (!da.contains('$davor${m[1]}')) fehlt.add('${f.path}: ${m[1]}');
      }
    }
    expect(fehlt, isEmpty);
  });

  // DIE FOLGE STEHT AN ORT UND STELLE, nicht nur in der Hilfe.
  test('vor Datenverlust, Geldverlust und Mitlesen warnt der Text selbst', () {
    void sagt(String k, String de, String en, {bool? browser}) {
      expect(textFuer('de', k, browser: browser), contains(de), reason: k);
      expect(textFuer('en', k, browser: browser), contains(en), reason: k);
    }

    sagt('panicBody', 'für immer weg', 'gone for good');
    sagt('n_notfall.walletGehtMit', 'das Geld verloren', 'the money is lost');
    sagt('panicPwBody', 'löscht', 'deletes everything');
    sagt('wipeSub', 'nur, solange BitDM entsperrt und online ist', 'while BitDM is unlocked and online');
    sagt('n_notfall.fernGrenze', 'nur, solange BitDM hier entsperrt und online ist',
        'Only works while BitDM is unlocked and online');
    sagt('export.warn', 'NICHT verschlüsselt', 'NOT encrypted');
    sagt('walletIntro', 'Echtes Geld kann verloren gehen', 'real money can be lost');
    sagt('walletIntro', 'deine IP-Adresse', 'your IP address');
    sagt('webVolatile', 'ist deine Identität weg', 'your identity is gone');
    sagt('n_notfall.letzteText', 'ist deine Identität weg', 'your identity is gone', browser: true);
    sagt('n_sperre.reset1Text', 'das Geld weg', 'the money is gone');
    sagt('nearOnlyWarn', 'Nichts verlässt', 'Nothing leaves');
    sagt('geraetelisteWiderspruch', 'liest jemand mit', 'reading along');
    sagt('blockieren.wirkung', 'sie kann es merken', 'they may notice');
    sagt('beitrittZuruecksetzenFrage', 'Wer deine 12 Wörter kennt, kann das auch',
        'Anyone who knows your 12 words can do this too');
    sagt('n_weiter.wen', 'nur, wenn jemand vorbeikommt', 'only works if someone comes by');
  });
}
