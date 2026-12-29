// hilfe_suche_test.dart: die Suche in der Hilfe. Sie draengt sich nicht auf, und wer sucht, findet.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/texte/hilfe.dart';
import 'package:bitdm/texte/hilfe_suche.dart';
import 'package:bitdm/texte/hilfe_worte.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/woerter_probe_hilfe.dart';

class _NachVerlust extends AppState {
  _NachVerlust(super.core);

  @override
  bool get listeBeimServerAelter => true;
}

void main() {
  group('Finden', () {
    void erste(String sprache, Map<String, String> faelle) {
      // Alle auf einmal, damit man beim Ergaenzen der Woerter nicht einen nach dem anderen sieht.
      final falsch = [
        for (final MapEntry(key: frage, value: soll) in faelle.entries)
          if (hilfeSuche(frage, sprache) case final treffer when treffer.firstOrNull != soll || treffer.length > 5)
            '"$frage" soll $soll → $treffer',
      ];
      expect(falsch, isEmpty, reason: falsch.join('\n'));
    }

    test('SO, WIE LEUTE FRAGEN (deutsch)', () {
      erste('de', {
        'Handy geklaut': 'verloren',
        'mein handy wurde gestohlen was tun': 'verloren',
        'handywechsel': 'wechsel',
        'neues handy chats mitnehmen': 'wechsel',
        'zwölf wörter': 'woerter',
        'passwort vergessen': 'woerter',
        'bluetooth': 'funk',
        'Geht das ohne Netz?': 'funk',
        'Wie groß darf ein Video sein': 'dateien',
        'screenshot': 'aufnahme',
        'Discord': 'aufnahme',
        'fingerabdruck': 'schloss',
        'telefonieren': 'anrufe',
        'kostet das was': 'kosten',
        'benachrichtigungen kommen nicht': 'hintergrund',
        'freunde einladen': 'finden',
        'zweites gerät': 'mehrere',
        'Bitwarden': 'passwortmanager',
        'wörter im passwortmanager speichern': 'passwortmanager',
        'schlüsselbund': 'passwortmanager',
      });
    });

    test('VON LEUTEN OHNE AHNUNG: Alltag statt Fachwort', () {
      erste('de', {
        'Handy ins Klo gefallen': 'verloren',
        'mein display ist gesprungen': 'verloren',
        'komme nicht mehr rein': 'woerter',
        'pin vergessen': 'woerter',
        'Oma hinzufügen': 'finden',
        'wie schreibe ich jemanden an': 'finden',
        'es piept nicht': 'hintergrund',
        'kein ton': 'hintergrund',
        'nachrichten kommen zu spät': 'hintergrund',
        'datenvolumen leer': 'funk',
        'im flugzeug schreiben': 'funk',
        'kann die polizei mitlesen': 'server',
        'liest da jemand mit': 'server',
        'schwarzer bildschirm': 'aufnahme',
        'meine geschwister gucken in mein handy': 'schloss',
        'whatsapp web': 'mehrere',
        'videoanruf': 'anrufe',
        'wie snapchat': 'weg',
        'ist das umsonst': 'kosten',
        'zwei blaue haken': 'haken',
        'der nervt': 'nerven',
        'aus versehen geschickt': 'zurueck',
        'einkaufszettel': 'notiz',
        'ist das ein virus': 'grenzen',
        'app deinstallieren': 'alles',
        'konto löschen': 'alles',
        'jemand schreibt mir komische sachen': 'nerven',
        'handy voll speicher': 'dateien',
        'wer hat das gemacht': 'kosten',
        'sieht der andere dass ich gelesen habe': 'haken',
        'mein sohn hat mein handy kaputt gemacht': 'verloren',
        'bild lässt sich nicht verschicken': 'dateien',
        'kein empfang im keller': 'funk',
        'kann ich das auch am computer': 'mehrere',
        'server hat daten verloren': 'geraeteliste',
      });
      erste('en', {
        'dropped my phone in the toilet': 'verloren',
        'locked out': 'woerter',
        'no sound': 'hintergrund',
        'on a plane': 'funk',
        'who can see my messages': 'server',
        'sent to the wrong chat': 'zurueck',
        'blue ticks': 'haken',
        'server lost data': 'geraeteliste',
      });
    });

    test('SO, WIE LEUTE FRAGEN (englisch)', () {
      erste('en', {
        'phone stolen': 'verloren',
        'new phone move chats': 'wechsel',
        '12 words': 'woerter',
        'offline': 'funk',
        'how big can a video be': 'dateien',
        'screenshots': 'aufnahme',
        'fingerprint': 'schloss',
        'add a friend': 'finden',
        'is it free': 'kosten',
      });
    });

    test('ein Tippfehler schadet nicht, Unsinn findet nichts', () {
      erste('de', {'blutooth': 'funk', 'fingerabdurck': 'schloss', 'Sreenshot': 'aufnahme'});
      for (final s in ['xqzvw', '', '   ', '???']) {
        expect(hilfeSuche(s, 'de'), isEmpty, reason: s);
      }
    });

    test('alles ist in beiden Sprachen da, und jede Antwort laesst sich ueber ihre Frage finden', () {
      for (final sprache in ['de', 'en']) {
        for (final n in [...hilfeFragen, ...hilfeVersteckt, ...hilfeNurSuche]) {
          expect(hilfeWorte[sprache]![n], isNotNull, reason: '$sprache $n');
          for (final teil in ['frage', 'antwort']) {
            expect(textFuer(sprache, 'hilfe.$n.$teil'), isNot('hilfe.$n.$teil'), reason: '$sprache $n');
          }
          expect(hilfeSuche(textFuer(sprache, 'hilfe.$n.frage'), sprache), contains(n), reason: '$sprache $n');
        }
      }
    });

    test('DIE ANTWORTEN NENNEN DIE STELLEN DER APP, wie sie dort heissen', () {
      const belege = [
        ('woerter', 'phraseShow'), ('woerter', 'n_einst.konto'), ('wechsel', 'backup'), ('wechsel', 'restoreLink'),
        ('funk', 'nearbyUse'), ('funk', 'n_einst.verbindung'), ('server', 'n_einst.verbindung'),
        ('aufnahme', 'screenshot'), ('aufnahme', 'n_einst.privat'), ('schloss', 'n_einst.sperre'),
        ('mehrere', 'n_einst.konto'), ('mehrere', 'geraeteTitel'), ('weg', 'n_einst.privat'),
        ('haken', 'n_einst.privat'), ('nerven', 'blockieren.knopf'), ('zurueck', 'edit'), ('zurueck', 'deleteAll'), ('alles', 'panic'),
        ('geraeteliste', 'beitrittZuruecksetzen'), ('geraeteliste', 'geraeteTitel'), ('geraeteliste', 'n_einst.konto'),
      ];
      for (final sprache in ['de', 'en']) {
        for (final (name, stelle) in belege) {
          expect(textFuer(sprache, 'hilfe.$name.antwort'), contains(textFuer(sprache, stelle)),
              reason: '$sprache: $name nennt $stelle anders');
        }
      }
    });
  });

  group('Oberflaeche', () {
    late AppState st;

    Future<void> warte(WidgetTester tester) async {
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
    }

    Future<void> zurHilfe(WidgetTester tester, AppState st) async {
      await tester.runAsync(() async => st.boot());
      await tester.pumpWidget(BitApp(state: st));
      await warte(tester);
      await tester.tap(find.text('GET STARTED'));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 10)));
      await warte(tester);
      await bisInDieChats(tester);
      await warte(tester);
      await tester.tap(find.text('SETTINGS'));
      await warte(tester);
      final zeile = find.byKey(const ValueKey('hilfe-zeile'));
      await tester.ensureVisible(zeile);
      await warte(tester);
      await tester.tap(zeile);
      await warte(tester);
    }

    setUp(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
      st = AppState(FakeMessengerCore());
    });
    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
      st.dispose();
    });

    testWidgets('VON DER KARTE NACH EINEM DATENVERLUST zur Antwort, schon aufgeklappt, und zurueck',
        (tester) async {
      final nach = _NachVerlust(FakeMessengerCore());
      addTearDown(nach.dispose);
      await zurHilfe(tester, nach);
      await tester.binding.handlePopRoute();
      await warte(tester);
      await tester.tap(find.text('CHATS'));
      await warte(tester);
      final mehr = find.byKey(const ValueKey('nach-verlust-mehr'));
      expect(mehr, findsOneWidget);
      await tester.tap(mehr);
      await warte(tester);
      expect(find.byKey(const ValueKey('hilfe-geraeteliste-antwort')), findsOneWidget);
      await tester.binding.handlePopRoute();
      await warte(tester);
      expect(mehr, findsOneWidget);
    });

    final lupe = find.byKey(const ValueKey('hilfe-lupe'));
    final feld = find.byKey(const ValueKey('hilfe-suche'));
    Finder frage(String n) => find.byKey(ValueKey('hilfe-$n'));

    testWidgets('OHNE ZU SUCHEN STEHT NUR EINE LUPE DA, und die Liste bleibt kurz', (tester) async {
      await zurHilfe(tester, st);
      expect(lupe, findsOneWidget);
      expect(feld, findsNothing);
      for (final n in hilfeNurSuche) {
        expect(frage(n), findsNothing, reason: n);
      }
      expect(frage('verloren'), findsOneWidget);
    });

    testWidgets('Lupe, tippen, Antwort lesen, zurueck schliesst erst die Suche', (tester) async {
      await zurHilfe(tester, st);
      await tester.tap(lupe);
      await warte(tester);
      expect(tester.widget<TextField>(feld).focusNode!.hasFocus, isTrue, reason: 'gleich tippen koennen');
      await tester.enterText(feld, 'screenshot');
      await warte(tester);
      expect(frage('aufnahme'), findsOneWidget);
      expect(frage('verloren'), findsNothing);
      await tester.tap(frage('aufnahme'));
      await warte(tester);
      expect(find.byKey(const ValueKey('hilfe-aufnahme-antwort')), findsOneWidget);
      await tester.enterText(feld, 'xqzvw');
      await warte(tester);
      expect(find.byKey(const ValueKey('hilfe-nichts')), findsOneWidget);
      await tester.binding.handlePopRoute();
      await warte(tester);
      expect(feld, findsNothing);
      expect(frage('verloren'), findsOneWidget, reason: 'noch in der Hilfe');
      // Das Kreuz im Feld: erst leeren, dann schliessen. Danach ist die Lupe wieder da.
      await tester.tap(lupe);
      await warte(tester);
      expect(lupe, findsNothing);
      await tester.enterText(feld, 'kosten');
      await warte(tester);
      final kreuz = find.byKey(const ValueKey('hilfe-suche-leeren'));
      await tester.tap(kreuz);
      await warte(tester);
      expect(tester.widget<TextField>(feld).controller!.text, isEmpty);
      await tester.tap(kreuz);
      await warte(tester);
      expect(feld, findsNothing);
      expect(lupe, findsOneWidget);
    });

    testWidgets('DIE SUCHE DER EINSTELLUNGEN fuehrt auch zu den stillen Antworten', (tester) async {
      await zurHilfe(tester, st);
      await tester.binding.handlePopRoute();
      await warte(tester);
      await tester.enterText(find.byKey(const ValueKey('einst-suche')), 'phone stolen');
      await warte(tester);
      expect(find.byKey(const ValueKey('einst-treffer-hilfe-verloren')), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('einst-suche')), 'offline');
      await warte(tester);
      final ziel = find.byKey(const ValueKey('einst-treffer-hilfe-funk'));
      await tester.ensureVisible(ziel);
      await tester.tap(ziel);
      await warte(tester);
      expect(find.byKey(const ValueKey('hilfe-funk-antwort')), findsOneWidget, reason: 'schon aufgeklappt');
    });
  });
}
