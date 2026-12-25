// linux_loeschen.dart — das echte BitDM, von aussen gefuehrt, fuer
// tools/linux_loeschen_lauf.sh (Loeschen mit echtem Schluesselbund).
//
//   flutter build linux --debug -t test_manuell/linux_loeschen.dart \
//     --dart-define=BITDM_RELAY=http://127.0.0.1:1
//
// Startet lib/main.dart unveraendert und nimmt Befehle aus der Datei
// $BITDM_PROBE/befehl, einen je Datei. Antworten stehen in $BITDM_PROBE/antwort.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/wallet/adresse.dart';
import 'package:bitdm/main.dart' as app;
import 'package:flutter/material.dart';

const passwort = 'ein ziemlich langes Passwort 123';
const panik = 'weg damit';

/// Die laengste Zeit ohne einen Umlauf der Ereignisschleife seit [_luecke] = 0.
/// So lange stand die Oberflaeche.
int _luecke = 0;

void _alle(bool Function(Element) nimm) {
  void geh(Element e) {
    if (nimm(e)) e.visitChildren(geh);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(geh);
}

AppState? _zustand() {
  AppState? st;
  _alle((e) {
    final w = e.widget;
    if (w is app.BitApp) st = w.state;
    return st == null;
  });
  return st;
}

List<(String, Element)> _texte() {
  final aus = <(String, Element)>[];
  _alle((e) {
    final w = e.widget;
    if (w is Offstage && w.offstage) return false;
    if (w is RichText) aus.add((w.text.toPlainText(), e));
    return true;
  });
  return aus;
}

Future<Object?> _tu(String befehl) async {
  final st = _zustand();
  if (st == null) return null;
  final teile = befehl.split(' ');
  final rest = teile.skip(1).join(' ');
  switch (teile.first) {
    case 'anlegen':
      await st.identitaetAnlegen();
      await st.legeWalletAn(BitcoinNetz.regtest);
      await st.core.sendMessage(await st.notizenOeffnen(), 'geheime Notiz');
      if (rest == 'sperre') {
        await st.fuegePasswortHinzu(passwort);
        await st.bestaetigeMitPasswort(passwort);
        await st.setzePanikPasswort(panik);
        await st.setzeEinstellungen(
            st.einstellungen.copyWith(sprache: 'de', thema: 'papier'));
      }
    case 'wechsel':
      await st.entsperreMitPasswort(passwort);
      await st.bestaetigeMitPasswort(passwort);
      const neu = 'ein anderes langes Passwort 456';
      await st.ersetzePasswort(neu);
      return await st.bestaetigeMitPasswort(neu);
    case 'fern':
      await st.setzeFernloeschung(Fernloeschung(
          an: true,
          faellig: DateTime.now().toUtc().add(Duration(seconds: int.parse(rest)))));
    case 'fokus':
      _alle((e) {
        final w = e.widget;
        if (w is EditableText) w.focusNode.requestFocus();
        return true;
      });
    case 'null':
      _luecke = 0;
    case 'wo':
      for (final (t, e) in _texte()) {
        if (t.toLowerCase() != rest.toLowerCase()) continue;
        await Scrollable.ensureVisible(e, alignment: .5);
        await WidgetsBinding.instance.endOfFrame;
        if (!e.mounted) continue;
        final r = e.renderObject;
        if (r is! RenderBox || !r.hasSize) continue;
        final m = r.localToGlobal(r.size.center(Offset.zero));
        return [m.dx.round(), m.dy.round()];
      }
      return null;
  }
  return {
    'bereit': st.bereit,
    'identitaet': st.hatIdentitaet,
    'gesperrt': st.gesperrt,
    'speicherZu': st.schluesselspeicherZu,
    'alteDaten': st.alteDaten,
    'thema': st.anzeigeThemaId,
    'nurBund': st.nurSchluesselbundOffen,
    'luecke': _luecke,
    'text': [for (final (t, _) in _texte()) if (t.trim().length > 1) t],
  };
}

Future<void> main(List<String> args) async {
  final probe = Platform.environment['BITDM_PROBE']!;
  WidgetsFlutterBinding.ensureInitialized();
  final uhr = Stopwatch()..start();
  var letzte = 0;
  Timer.periodic(const Duration(milliseconds: 20), (_) {
    final jetzt = uhr.elapsedMilliseconds;
    if (jetzt - letzte > _luecke) _luecke = jetzt - letzte;
    letzte = jetzt;
  });
  var arbeitet = false;
  Timer.periodic(const Duration(milliseconds: 50), (_) async {
    final f = File('$probe/befehl');
    if (arbeitet || !f.existsSync()) return;
    arbeitet = true;
    try {
      final befehl = f.readAsStringSync().trim();
      f.deleteSync();
      Object? antwort;
      try {
        antwort = await _tu(befehl);
      } catch (e) {
        antwort = {'fehler': '$e'};
      }
      File('$probe/antwort.neu')
        ..writeAsStringSync(jsonEncode(antwort), flush: true)
        ..renameSync('$probe/antwort');
    } finally {
      arbeitet = false;
    }
  });
  await app.main(args);
}
