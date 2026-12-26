// meldetexte.dart — reicht die uebersetzten Texte fuer Meldungen durch.
//
// Der Kern kennt die Sprache nicht und soll sie auch nicht kennen. Eine
// eigene Datei, weil es zwei Aufrufer gibt: die Oberflaeche (home.dart) und
// der Start OHNE Oberflaeche, wenn Android BitDM zum Nachsehen weckt.

import 'dart:async';

import 'package:flutter/widgets.dart';

import '../app_state.dart';
import '../core/benachrichtigungen.dart';
import '../data.dart';

/// Der Meldungskanal in den Einstellungen von Android.
Future<void> benenneMeldekanal(String lang) => Benachrichtigungen.instanz.benenneKanal(
    name: textFuer(lang, 'n_meldungen.kanal'),
    beschreibung: textFuer(lang, 'n_meldungen.kanalText'));

void setzeMeldetexte(AppState st, String lang) {
  String t(String k) => textFuer(lang, k);
  unawaited(benenneMeldekanal(lang));
  st
    ..fernWarnText = t('wipeNotify')
    ..updateMeldeText = ((v) => t('updateNotif').replaceFirst('{neu}', v))
    ..einNeuText = t('notifOne')
    // MIT der Zahl — hier stand '' als Ersatz, und die Meldung hiess
    // " new messages".
    ..mehrereNeuText = ((n) => t('notifMany').replaceFirst('{n}', '$n'))
    ..empfangTitelText = t('bgNotifTitle')
    ..empfangLaeuftText = t('bgNotifText')
    ..meldetexte = Meldetexte(
      sprache: lang,
      imTakt: (minuten) => t(minuten <= 15
          ? 'n_meldungen.alle15'
          : minuten <= 60
              ? 'n_meldungen.alle60'
              : 'n_meldungen.alle240'),
      bisSperre: t('n_meldungen.bisSperre'),
      vielleicht: t('n_meldungen.vielleicht'),
      gesperrtSeitNeustart: t('n_zustellung.oeffnen'),
      geplantWartet: t('n_zustellung.geplantWartet'),
      schwaecher: t('n_meldungen.schwaecher'),
      anstossWeg: t('n_meldungen.anstossWeg'),
      anfrage: t('n_meldungen.anfrage'),
      zusage: t('n_meldungen.zusage'),
      neueGruppe: t('n_gruppen.meldungNeu'),
      gruppeUebernommen: t('n_gruppen.meldungAdmin'),
      webPush: t('n_webtabs.pushMeldung'),
    );
}

/// Fuer den Start ohne Oberflaeche: die Sprache, die zuletzt galt. Die
/// Einstellung selbst liegt in der Datenbank, und die ist dann noch zu.
Future<void> setzeMeldetexteVomMerkzettel(AppState st) async {
  final merk = (await st.empfangswecker?.merkzettel())?.sprache;
  final system = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
  setzeMeldetexte(st, (merk ?? system) == 'de' ? 'de' : 'en');
}
