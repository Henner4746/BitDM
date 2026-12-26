// pruef_hand.dart — das echte BitDM, von aussen gefuehrt. Fuer tools/windows_pruefung.py; laeuft
// auch mit 2.3.1 (tools/windows_testbau.py legt die Datei dort hinein).
//
// Startet lib/main.dart unveraendert. Steht BITDM_PROBE in der Umgebung, nimmt es Befehle aus der
// Datei "befehl" in diesem Ordner, einen je Datei, und legt die Antwort in "antwort". Ohne
// BITDM_PROBE ist es einfach die App.
//
// NIE EIN WORT ODER EIN PASSWORT IN DIE ANTWORT: von den Woertern geht nur ein Fingerabdruck
// hinaus, damit sich zwei Starts vergleichen lassen.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/wallet/adresse.dart';
import 'package:bitdm/fassung.dart';
import 'package:bitdm/main.dart' as app;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

void _alle(void Function(Element) nimm) {
  void geh(Element e) {
    nimm(e);
    e.visitChildren(geh);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(geh);
}

AppState? _zustand() {
  AppState? st;
  _alle((e) {
    if (e.widget case final app.BitApp w) st ??= w.state;
  });
  return st;
}

/// FNV-1a, 64 Bit.
String _abdruck(String? s) {
  if (s == null) return '';
  var h = BigInt.parse('cbf29ce484222325', radix: 16);
  for (final b in utf8.encode(s)) {
    h = (h ^ BigInt.from(b)) * BigInt.from(0x100000001b3) & (BigInt.one << 64) - BigInt.one;
  }
  return h.toRadixString(16);
}

String _meldung(Object e) => '${e.runtimeType}';

/// Wo der Updater steht. OHNE IHN BEIM NAMEN ZU NENNEN: 2.3.1 kennt ihn nicht, und diese Datei muss
/// auch dort uebersetzen.
String? _update(AppState st) {
  try {
    final Object? lage = ((st as dynamic).update as dynamic)?.lage;
    return lage == null ? null : (lage as Enum).name;
  } on NoSuchMethodError {
    return null;
  }
}

/// Drueckt wie ein Finger auf die Mitte des Textes [text] (gross oder klein). False: er steht nicht
/// da.
Future<bool> _druecke(String text) async {
  RenderBox? ziel;
  _alle((e) {
    if (e.widget case Text(:final data?) when data.toLowerCase() == text.toLowerCase()) {
      if (e.renderObject case final RenderBox r when r.hasSize) ziel = r;
    }
  });
  final z = ziel;
  if (z == null) return false;
  final wo = z.localToGlobal(z.size.center(Offset.zero));
  final b = GestureBinding.instance;
  b.handlePointerEvent(PointerDownEvent(pointer: 91, position: wo));
  await Future<void>.delayed(const Duration(milliseconds: 60));
  b.handlePointerEvent(PointerUpEvent(pointer: 91, position: wo));
  return true;
}

Future<Object?> _tu(AppState st, Map<String, Object?> b) async {
  String s(String was) => b[was]! as String;
  switch (b['tu']) {
    case 'anlegen':
      await st.identitaetAnlegen();
      await st.setzeEinstellungen(st.einstellungen.copyWith(blockScreenshots: false, sprache: 'de'));
    case 'wallet':
      await st.legeWalletAn(BitcoinNetz.regtest);
    case 'kontakt':
      return (await st.kontaktHinzufuegen(s('id'))).art.name;
    case 'annehmen':
      await st.anfrageAnnehmen(s('id'));
    case 'senden':
      return st.senden(s('id'), s('text'));
    case 'sperre':
      await st.fuegePasswortHinzu(s('passwort'));
      await st.bestaetigeMitPasswort(s('passwort'));
      await st.setzePanikPasswort(s('panik'));
    case 'entsperren':
      return st.entsperreMitPasswort(s('passwort'));
    case 'thema':
      await st.setzeEinstellungen(st.einstellungen.copyWith(thema: s('thema')));
    case 'loeschen':
      await st.allesLoeschen();
    case 'notizen':
      await st.notizenOeffnen();
    case 'entwurf':
      st.merkeEntwurf(s('id'), (text: s('text'), antwortAuf: null));
    case 'druecke':
      return _druecke(s('text'));
    case 'eingabe':
      // Wie getippt: ins Feld, das da ist, und die Eingabetaste. Gleich nach dem Start steht der
      // Sperrbildschirm noch nicht.
      EditableTextState? feld;
      for (var i = 0; feld == null && i < 400; i++) {
        if (i > 0) await Future<void>.delayed(const Duration(milliseconds: 25));
        _alle((e) {
          if (e case StatefulElement(:final EditableTextState state)) feld = state;
        });
      }
      final f = feld;
      if (f == null) return false;
      f.userUpdateTextEditingValue(
          TextEditingValue(
              text: s('text'), selection: TextSelection.collapsed(offset: s('text').length)),
          SelectionChangedCause.keyboard);
      await WidgetsBinding.instance.endOfFrame;
      f.performAction(f.widget.textInputAction ?? TextInputAction.done);
    case 'bild':
      RenderRepaintBoundary? ganz;
      _alle((e) {
        if (e.renderObject case final RenderRepaintBoundary r) ganz ??= r;
      });
      final bild = await ganz!.toImage();
      final d = await bild.toByteData(format: ui.ImageByteFormat.png);
      File(s('wohin')).writeAsBytesSync(d!.buffer.asUint8List(), flush: true);
  }
  return true;
}

Future<Map<String, Object?>> _stand(AppState st) async {
  final da = st.hatIdentitaet && !st.gesperrt;
  return {
    'bereit': st.bereit,
    'identitaet': st.hatIdentitaet,
    'gesperrt': st.gesperrt,
    'speicherZu': st.schluesselspeicherZu,
    'alteDaten': st.alteDaten,
    'fehler': st.letzterFehler,
    'fassung': appFassung,
    'update': _update(st),
    'thema': st.anzeigeThemaId,
    'id': da ? st.meineAdresse : '',
    'wallet': da ? _abdruck(st.walletWoerter?.join(' ')) : '',
    'kontakte': [
      if (da)
        for (final k in st.kontakte) {'id': k.id, 'zustand': k.state.name},
    ],
    'entwuerfe': {
      if (da)
        for (final MapEntry(:key, :value) in (await st.core.getEntwuerfe()).entries) key: value.text,
    },
    'verlauf': {
      if (da)
        for (final k in st.aktiveKontakte)
          // Vom Kern: der Zustand kennt nur Chats, die schon offen waren.
          k.id: [for (final m in await st.core.getMessages(k.id)) m.text],
    },
  };
}

Future<void> main(List<String> args) async {
  final probe = Platform.environment['BITDM_PROBE'];
  if (probe == null) return app.main(args);
  WidgetsFlutterBinding.ensureInitialized();
  var arbeitet = false;
  Timer.periodic(const Duration(milliseconds: 25), (_) async {
    final f = File('$probe/befehl');
    if (arbeitet || !f.existsSync()) return;
    arbeitet = true;
    try {
      final b = jsonDecode(f.readAsStringSync()) as Map<String, Object?>;
      f.deleteSync();
      final st = _zustand();
      Object? ergebnis, fehler;
      if (st != null && b['tu'] != 'stand') {
        try {
          ergebnis = await _tu(st, b);
          if (b['tu'] == 'wallet' || b['tu'] == 'entsperren') await st.ladeWallet();
        } catch (e) {
          fehler = _meldung(e);
        }
      } else if (st != null && st.hatIdentitaet && !st.gesperrt) {
        await st.ladeWallet();
      }
      File('$probe/antwort.neu')
        ..writeAsStringSync(
            jsonEncode({
              'nr': b['nr'],
              'ergebnis': ergebnis,
              'ausnahme': fehler,
              if (st != null) ...await _stand(st),
            }),
            flush: true)
        ..renameSync('$probe/antwort');
    } on Object catch (e) {
      stderr.writeln('hand: ${_meldung(e)}');
    } finally {
      arbeitet = false;
    }
  });
  await app.main(args);
}
