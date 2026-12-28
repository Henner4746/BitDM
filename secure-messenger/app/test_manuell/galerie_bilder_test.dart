// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
// galerie_bilder_test.dart: alle Bilder fuer bitdm.net/screenshots.html, die Themenseiten, die README
// und F-Droid, gezeichnet von der App selbst, auf Deutsch und Englisch.
//
// AUFRUF: bash deploy/webseite/bilder_neu.sh (macht danach auch die WebP- und PNG-Dateien daraus).
// Mit --dart-define=NUR=chat,umfrage nur, was so anfaengt.
//
// EIN NEUES THEMA IST EINE ZEILE in [_themen], und eine in deploy/webseite/bilder.py.

import 'dart:io';

import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/oberflaeche/apple_stil.dart' show liquidGlassId;
import 'package:bitdm/oberflaeche/m3_stil.dart' show materialAutoId;
import 'package:bitdm/oberflaeche/retro_stil.dart' show retroId;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter_test/flutter_test.dart';

import 'galerie_buehne.dart';

const _nur = String.fromEnvironment('NUR');
const _passwort = 'Kupfer-Regen-Turm-Zaun-9042';

/// Derselbe Chat in jedem Thema: (Name des Bildes, Thema, dunkel, Androids Farben).
const _themen = <(String, String, bool, Color?)>[
  ('material-hell', materialAutoId, false, null),
  ('material-dunkel', materialAutoId, true, null),
  ('material-gruen', materialAutoId, false, Color(0xFF3B6939)),
  ('material-blau', materialAutoId, true, Color(0xFF1565C0)),
  ('glas-hell', liquidGlassId, false, null),
  ('glas-dunkel', liquidGlassId, true, null),
  ('nocturne', 'nocturne', true, null),
  ('papier', 'papier', false, null),
  ('leere', 'oled', true, null),
  ('phosphor', 'phosphor', true, null),
  ('bernstein', 'bernstein', true, null),
  ('enigma', 'enigma', true, null),
  ('aurora', 'aurora', true, null),
  ('retro', retroId, false, null),
];

/// Ein Rundgang: der erste Name waehlt ihn mit NUR aus, er darf mehrere Bilder machen.
final _gaenge = <(String, Schirm, Future<void> Function(Galerie))>[
  ('einrichten', Schirm.handy, _einrichten),
  ('id', Schirm.handy, _id),
  ('chatliste', Schirm.handy, _chatliste),
  ('chat', Schirm.handy, _chat),
  ('fotos', Schirm.handy, _fotos),
  ('zeit', Schirm.handy, _zeit),
  ('gruppe', Schirm.handy, _gruppe),
  ('sicher', Schirm.handy, _sicher),
  ('notfall', Schirm.handy, _notfall),
  ('panik', Schirm.handy, _panik),
  ('geraete', Schirm.handy, _geraete),
  ('nahe', Schirm.handy, _nahe),
  ('server', Schirm.handy, _server),
  ('aussehen', Schirm.handy, _aussehen),
  for (final (name, id, dunkel, farbe) in _themen)
    ('thema-$name', Schirm.handy, (g) async {
      await g.starte(thema: id, dunkel: dunkel, farbe: farbe);
      await g.chat(mara);
      await g.bild('thema-$name');
    }),
  ('tablet', Schirm.tablet, _tablet),
  ('pc', Schirm.pc, _pc),
];

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await ladeSchriften();
    Directory(bilderZiel).createSync(recursive: true);
  });
  for (final (name, form, gang) in _gaenge) {
    if (_nur.isNotEmpty && !_nur.split(',').any(name.startsWith)) continue;
    for (final sprache in ['de', 'en']) {
      testWidgets('$name $sprache', (tester) async {
        debugDefaultTargetPlatformOverride = form.art;
        final g = Galerie(tester, sprache, form);
        try {
          await gang(g);
          await g.schluss();
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      });
    }
  }
}

Future<void> _einrichten(Galerie g) async {
  await g.starte(neu: true);
  await g.bild('einrichten');
  await g.tippe('einstieg-los', runden: 8);
  await g.bild('zwoelf-woerter');
  await g.starte(neu: true, dunkel: true);
  await g.tippe('einstieg-los', runden: 8);
  await g.tippe('woerter-aufgeschrieben');
  await g.bild('erster-kontakt');
  await g.starte(neu: true, dunkel: true);
  await g.tippe('einstieg-woerter');
  await g.schreibe(find.byType(TextField), 'velvet orbit maple cinnamon harbor puzzle');
  await g.bild('wiederherstellen');
}

Future<void> _id(Galerie g) async {
  await g.starte();
  await g.tippe('reiter-id');
  await g.bild('meine-id');
  await g.starte(dunkel: true);
  await g.tippe(find.bySemanticsLabel(g.t('addContact')));
  await g.bild('kontakt-hinzufuegen');
}

Future<void> _chatliste(Galerie g) async {
  await g.starte(gelesen: false);
  await g.bild('chatliste');
  await g.starte(dunkel: true, gelesen: false);
  await g.bild('chatliste-dunkel');
  await g.schreibe('suchfeld', g.s('Samstag', 'Saturday'));
  await g.warte();
  await g.ohneFokus();
  await g.bild('suche');
}

Future<void> _chat(Galerie g) async {
  await g.starte();
  await g.chat(mara);
  await g.bild('chat');
  // Antworten und Bearbeitet.
  await g.starte();
  g.kern
    ..sagt(greta, null, 'Ich gieße Freitag wieder', 'I’ll water them again on Friday', um(9, 30))
    ..sagt(greta, greta, 'Du bist die Rettung! Nimm dir gern Tomaten mit.', 'You’re a lifesaver! Do take some tomatoes.', um(9, 34));
  final frage = g.kern.sagt(greta, greta, 'Soll ich dir den Schlüssel in den Briefkasten legen?', 'Shall I leave the key in your letterbox?', um(9, 35));
  g.kern
    ..sagt(greta, null, 'Ja, bitte. Ich hole ihn um sieben.', 'Yes, please. I’ll get it at seven.', um(9, 41), auf: frage, bearbeitet: true)
    ..sagt(greta, greta, 'Kanne steht im Schuppen, links hinter der Tür.', 'The can is in the shed, left behind the door.', um(9, 44));
  await g.warte();
  await g.chat(greta);
  final kanne = g.text(g.s('Kanne steht', 'The can is'));
  await g.tippe(kanne, lang: true);
  await g.tippe(g.text(g.t('reply')));
  await g.schreibe('schreibfeld', g.s('Gefunden, danke!', 'Found it, thanks!'));
  await g.bild('antworten');
  // Das Menue an einer Nachricht.
  await g.starte(dunkel: true);
  await g.chat(mara);
  await g.tippe(g.text(g.s('Komm Samstag mit', 'Join us on Saturday')).last, lang: true);
  await g.bild('menue');
  // Sprachnachrichten.
  await g.starte();
  await g.chat(theo);
  await g.bild('sprachnachricht');
  await g.tippe('plus-knopf');
  await g.bild('plus-menue');
}

Future<void> _fotos(Galerie g) async {
  await g.starte(dunkel: true);
  await g.chat(nele);
  await g.bild('fotos');
  await g.tippe(find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('bild-g')), runden: 10);
  await g.bild('foto-gross');
  await g.starte();
  await g.chat(ida);
  await g.bild('einmal-ansehen');
  await g.starte(dunkel: true);
  g.st.fortschritt[g.kern.merk['film']!] = AnhangFortschritt(
      messageId: g.kern.merk['film']!, chatId: milo, fertigeBytes: 3100000000, gesamtBytes: 4200000000);
  await g.chat(milo);
  await g.bild('grosse-datei');
}

Future<void> _zeit(Galerie g) async {
  await g.starte();
  await g.chat(amira);
  await g.bild('selbstloeschend');
  await g.tippe('frist-knopf');
  await g.bild('frist-wahl');
  await g.starte(dunkel: true);
  await g.chat(tilda);
  await g.schreibe('schreibfeld', g.s('Alles Liebe zum Geburtstag, Tilda! 🎂', 'Happy birthday, Tilda! 🎂'));
  await g.tippe('plus-knopf');
  await g.tippe(g.text(g.t('n_lesbar.spaeter')));
  await g.bild('spaeter-senden');
  await g.starte(dunkel: true);
  final j = DateTime.now();
  g.kern.sagt(tilda, null, 'Alles Liebe zum Geburtstag, Tilda! 🎂', 'Happy birthday, Tilda! 🎂', j.toUtc(),
      geplant: DateTime(j.year, j.month, j.day + 1, 7, 0).toUtc(), stand: MessageStatus.sending);
  await g.warte();
  await g.chat(tilda);
  await g.bild('geplant');
}

Future<void> _gruppe(Galerie g) async {
  await g.starte();
  await g.chat(g.kern.wandern);
  await g.bild('gruppe');
  await g.tippe('info-knopf');
  await g.bild('gruppe-info');
  await g.starte(dunkel: true);
  await g.chat(g.kern.wandern);
  await g.rolle(g.text(g.s('Was essen wir', 'What do we eat')), .35);
  await g.bild('umfrage');
  await g.tippe('wer-stimmte-${g.kern.merk['umfrage']}');
  await g.bild('umfrage-stimmen');
  await g.starte(dunkel: true);
  await g.chat(g.kern.wandern);
  await g.tippe('plus-knopf');
  await g.tippe(g.text(g.t('pollNew')));
  final felder = find.descendant(of: g.key('eingabe-dialog'), matching: find.byType(TextField));
  for (final (i, x) in [
    g.s('Wann gehen wir los?', 'When do we leave?'), g.s('Samstag um acht', 'Saturday at eight'), g.s('Samstag um zehn', 'Saturday at ten'),
  ].indexed) {
    if (felder.evaluate().length > i) await g.tester.enterText(felder.at(i), x);
  }
  await g.warte(2);
  await g.ohneFokus();
  await g.bild('umfrage-neu');
  await g.starte();
  await g.tester.runAsync(() => g.st.legeVerteilerAn(g.s('Einladung Sommerfest', 'Summer party'), [mara, nele, greta, samir, jule, tilda]));
  await g.warte();
  await g.tippe('verteiler-${g.st.verteiler.first.id}');
  await g.schreibe('verteiler-text', g.s('Am Sonntag feiern wir im Hof. Kommst du?', 'We’re having a party on Sunday. Will you come?'));
  await g.ohneFokus();
  await g.bild('verteiler');
}

Future<void> _sicher(Galerie g) async {
  await g.starte();
  await g.einst('sperre');
  await g.bild('app-sperre');
  await g.starte(dunkel: true);
  await g.einst('sperre');
  await g.tippe(g.text(g.t('pw')));
  await g.schreibe('passwort-eins', _passwort);
  await g.ohneFokus();
  await g.bild('app-passwort');
  await g.starte();
  await g.chat(mara);
  await g.tippe('info-knopf');
  await g.bild('kontakt');
  await g.rolle(find.descendant(of: g.key('blatt-lauf'), matching: g.text(g.t('safetyNumber'))), .02);
  await g.bild('pruefnummer');
  await g.einst('privat');
  await g.bild('privatsphaere');
  await g.starte(dunkel: true);
  await g.einst('sicherung');
  await g.bild('sicherung');
  await g.starte();
  await g.tippe('reiter-set');
  await g.tippe('hilfe-zeile');
  await g.tippe('hilfe-grenzen', wo: .1);
  await g.rolle(g.key('hilfe-grenzen'));
  await g.bild('grenzen');
}

Future<void> _notfall(Galerie g) async {
  await g.starte();
  await g.einst('notfall');
  await g.bild('notfall');
  await g.tippe(find.descendant(of: g.key('einst-seite-notfall'), matching: find.text(g.t('wipeSetup'))));
  await g.tippe(g.text(g.t('wipeEnable')), runden: 2);
  for (final wer in ['Greta', 'Mara', 'Theo']) {
    await g.tippe(find.text(wer), runden: 2);
  }
  await g.ohneFokus();
  await g.rolle(g.text(g.t('wipeEnable')), .4);
  await g.bild('fernloeschung');
  await g.starte(dunkel: true);
  g.st.fernloeschung = Fernloeschung(
      an: true, vertraute: [mara, theo, greta], faellig: DateTime.now().toUtc().add(const Duration(minutes: 9)));
  g.st.notifyListeners();
  await g.warte();
  await g.bild('fernloeschung-laeuft');
}

Future<void> _panik(Galerie g) async {
  await g.starte(dunkel: true);
  await g.tester.runAsync(() async {
    await g.st.fuegePasswortHinzu(_passwort);
    await g.st.bestaetigeMitPasswort(_passwort);
  });
  await g.warte();
  await g.einst('notfall');
  await g.tippe(find.descendant(of: g.key('einst-seite-notfall'), matching: g.text(g.t('panicPw'))));
  // Erst zeigen, dass man es selbst ist.
  await g.tester.enterText(find.byType(TextField).last, _passwort);
  await g.tippe(find.text(g.t('n_notfall.bestaetigen')));
  // Das Passwort nachzurechnen dauert, auf einem vollen Rechner laenger.
  for (var i = 0; i < 200 && !g.da('panik-eins'); i++) {
    await g.warte(1);
  }
  await g.schreibe('panik-eins', 'Kiwi Mango');
  await g.schreibe('panik-zwei', 'Kiwi Mango');
  await g.ohneFokus();
  await g.bild('panik-festlegen');
  await g.starte(dunkel: true);
  await g.tester.runAsync(() async {
    await g.st.fuegePasswortHinzu(_passwort);
    await g.st.bestaetigeMitPasswort(_passwort);
    await g.st.setzePanikPasswort('Kiwi Mango');
    await g.st.sperreWieder();
  });
  await g.warte();
  await g.bild('sperre');
  await g.schreibe('sperre-passwort', 'Kiwi Mango');
  if (g.da('passwort-auge')) await g.tippe('passwort-auge', runden: 2);
  await g.bild('panik-wort');
  await g.tester.testTextInput.receiveAction(TextInputAction.done);
  await g.warte(40);
  await g.bild('nach-panik');
}

Future<void> _geraete(Galerie g) async {
  await g.starte(dunkel: true);
  await g.einst('konto');
  await g.tippe('einstellungen-geraete');
  await g.bild('geraete');
  await g.starte();
  await g.einst('konto');
  await g.tippe('einstellungen-geraete');
  await g.tippe('geraet-hinzufuegen');
  await g.bild('geraet-hinzufuegen');
}

Future<void> _nahe(Galerie g) async {
  await g.starte(dunkel: true, naheAn: true);
  await g.tester.runAsync(() => g.kern.disconnect());
  await g.warte();
  await g.chat(jule);
  await g.bild('ohne-internet');
  await g.starte(naheAn: true, dazu: (e) => e.copyWith(weiterreichen: true, weiterGefragt: true));
  await g.einst('verbindung');
  final nah = g.text(g.t('nearbyUse'));
  if (nah.evaluate().isNotEmpty) {
    await Scrollable.ensureVisible(g.tester.element(nah.first), alignment: .12);
    await g.warte(2);
  }
  await g.bild('in-der-naehe');
}

Future<void> _server(Galerie g) async {
  await g.starte();
  await g.einst('verbindung');
  await g.bild('verbindung');
  await g.tippe('einstellungen-server');
  await g.schreibe('server-adresse', 'chat.example.org');
  await g.ohneFokus();
  await g.tippe('server-pruefen');
  await g.bild('eigener-server');
}

Future<void> _aussehen(Galerie g) async {
  await g.starte();
  await g.einst('aussehen');
  await g.bild('themenwahl');
  await g.starte(dunkel: true);
  await g.tippe('reiter-set');
  await g.bild('einstellungen');
}

Future<void> _tablet(Galerie g) async {
  await g.starte(gelesen: false);
  await g.chat(mara);
  await g.bild('tablet-chat');
  await g.starte(dunkel: true, gelesen: false);
  await g.chat(g.kern.wandern);
  await g.bild('tablet-gruppe');
}

Future<void> _pc(Galerie g) async {
  await g.starte(dunkel: true, gelesen: false);
  await g.chat(mara);
  await g.bild('pc-chat');
  await g.starte(gelesen: false);
  await g.tippe('reiter-set');
  await g.tippe('einst-aussehen');
  await g.bild('pc-einstellungen');
  await g.starte(thema: 'nocturne', dunkel: true, gelesen: false);
  await g.chat(mara);
  await g.bild('pc-nocturne');
  await g.starte(thema: liquidGlassId, gelesen: false);
  await g.chat(mara);
  await g.bild('pc-glas');
  await g.starte(thema: retroId, gelesen: false);
  await g.chat(mara);
  await g.bild('pc-retro');
  await g.starte(thema: retroId, dunkel: true, gelesen: false);
  await g.chat(g.kern.wandern);
  await g.bild('pc-retro-dunkel');
  await g.starte(thema: retroId, gelesen: false);
  await g.tippe('reiter-set');
  await g.tippe('einst-aussehen');
  await g.bild('pc-retro-einstellungen');
}
