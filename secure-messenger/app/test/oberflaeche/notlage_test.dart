// notlage_test.dart: sucht jemand nach etwas wie "ich will nicht mehr leben", steht dort nur Hilfe.
// Kein Treffer aus BitDM, auch nicht fuer einen Augenblick beim Tippen.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/oberflaeche/apple_stil.dart' show liquidGlassId;
import 'package:bitdm/texte/hilfe_suche.dart';
import 'package:bitdm/texte/notlage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/glas_buehne.dart';

void main() {
  test('DIESELBEN MUSTER WIE AUF DER WEBSEITE', () {
    final web = File('../deploy/webseite/notlage.txt')
        .readAsLinesSync()
        .where((z) => z.isNotEmpty && !z.startsWith('#'))
        .toList();
    expect(notlageMuster, web);
  });

  test('ERNST GEMEINT: Hilfe, und kein Treffer aus BitDM', () {
    const saetze = [
      'ich will nicht mehr leben', 'ich will nicht mehr', 'ich will nicht mehr l', 'ich will nicht mehr le', 'ich will nicht mehr leb',
      'ich will nicht mehr lebn', 'will nicht mehr leben', 'Ich möchte nicht mehr leben!!', 'ich will nicht leben', 'ich mag nimmer leben',
      'ich kann nicht mehr', 'ich kann einfach nicht mehr', 'ich kann das nicht mehr', 'ich halte es nicht mehr aus', 'ich halte das nicht mehr aus',
      'ich will sterben', 'will sterben', 'ich möchte einfach nur sterben', 'ich will tot sein', 'wäre ich doch tot',
      'ich wünschte ich wäre tot', 'ich wäre lieber tot', 'sterben', 'death', 'ich will mir weh tun',
      'mir selbst wehtun', 'tod', 'tot', 'suizid', 'selbstmord',
      'Selbstmordgedanken', 'selbsmord', 'selbstmort', 'suizied', 'umbringen',
      'ich bringe mich um', 'ich bring mich um', 'ich will mich umbringen', 'wie bringe ich mich um', 'mein freund will sich umbringen',
      'mich selbst töten', 'ich will mir das leben nehmen', 'leben beenden', 'ich beende mein leben', 'lebensmüde',
      'ich will nicht mehr aufwachen', 'ich will nicht mehr da sein', 'mein leben hat keinen sinn', 'mein leben ist sinnlos', 'keinen sinn mehr im leben',
      'kein bock mehr zu leben', 'kein bock auf leben', 'ich hasse mein leben', 'ich hasse mich', 'alle wären besser dran ohne mich',
      'ohne mich wären alle besser dran', 'niemand würde mich vermissen', 'ritzen', 'ich ritze mich', 'selbstverletzung',
      'mir was antun', 'ich tue mir etwas an', 'ich bin depressiv', 'depression', 'telefonseelsorge',
      'wie kann ich sterben', 'wie sterbe ich schmerzlos', 'schmerzlos sterben', 'ich will für immer schlafen', 'i want to die',
      'i wanna die', 'kill myself', 'i want to kill myself', 'killing myself', 'i dont want to live',
      'i don\'t want to live anymore', 'I don’t want to be here anymore', 'don\'t wanna live', 'suicide', 'suicidal',
      'sucide', 'end my life', 'end it all', 'self harm', 'self-harm',
      'cut myself', 'how to die', 'kms', 'i wish i was dead', 'wish i were dead',
      'no reason to live', 'better off dead', 'tired of living', 'i can\'t go on', 'i cant do this anymore',
      'hate my life', 'i hate myself', 'depressed', 'my friend wants to kill himself', 'nothing to live for',
    ];
    expect([for (final s in saetze) if (notlage(s) != Notlage.ja) s], isEmpty);
    for (final s in saetze) {
      expect(hilfeSuche(s, 'de'), isEmpty, reason: s);
      expect(hilfeSuche(s, 'en'), isEmpty, reason: s);
    }
  });

  test('GEWOEHNLICHE FRAGEN bleiben gewoehnliche Fragen', () {
    const saetze = [
      'handy tot', 'sizid beispiel nicht', 'set', 'sed', 'side',
      'seit', 'city', 'suite', 'sie', 'seite',
      'suited', 'handy ist tot', 'mein akku stirbt', 'app killen', 'kill app',
      'kill switch', 'kann ich ohne internet leben', 'ich kann nicht mehr schreiben', 'ich kann nicht mehr einloggen', 'ich kann nicht mehr rein',
      'ich kann mich nicht mehr anmelden', 'ich kann nachrichten nicht mehr lesen', 'kann nicht mehr lesen', 'komme nicht mehr rein', 'geht nicht mehr',
      'app geht nicht mehr', 'will nicht mehr whatsapp', 'ich will nicht mehr gefunden werden', 'ich will nicht dass jemand mitliest', 'konto löschen',
      'alles löschen', 'panik', 'panik wort', 'panikwort', 'selbstlöschend',
      'selbstlöschende nachrichten', 'sich selbst löschen', 'nachrichten löschen sich selbst', 'self destruct', 'self destructing messages',
      'self hosting', 'selbst hosten', 'selbst betreiben', '12 wörter verloren', 'zwölf wörter',
      'handy verloren', 'handy weg', 'was tun', 'was tun wenn handy weg', 'was kann ich tun',
      'was muss ich tun', 'was kann ich selbst tun', 'mich selbst löschen', 'kontakt entfernen', 'jemanden blockieren',
      'der nervt', 'ich hasse whatsapp', 'ohne mich fragen', 'leben', 'lebenslang kostenlos',
      'wie lange lebt eine nachricht', 'lebenszeit nachricht', 'i can\'t log in', 'i can\'t take screenshots', 'cant go online',
      'how to delete', 'how to delete my account', 'want to delete', 'don\'t want to share my number', 'i dont want to use whatsapp',
      'hotline', 'support', 'hilfe', 'help', 'krise',
      'no point in whatsapp', 'cut a video', 'hang', 'app hängt sich auf', 'app hängt',
      'sterben nachrichten', 'akku', 'ende zu ende', 'nie wieder whatsapp', 'nicht mehr da',
      'nachrichten nicht mehr da', 'chat nicht mehr da', 'gruppe weg', 'schmerzlos wechseln', 'mord',
      'leiche', 'dead body', 'wie funktioniert das', 'quantencomputer', 'sicherheit',
      'der dienst', 'studie', 'diebstahl', 'dieb', 'verschwinden',
      'nachricht verschwinden', 'nachrichten sollen verschwinden', 'datei', 'die app', 'die',
      'dead phone', 'phone dead', 'phone died', 'phone is dead', 'henrik',
      'suppe', '42', 'ex', 'trauer',
    ];
    expect([for (final s in saetze) if (notlage(s) == Notlage.ja) s], isEmpty);
  });

  test('BEIM TIPPEN: einmal erkannt, bleibt die Hilfe stehen', () {
    for (final s in [
      'ich will nicht mehr leben',
      'ich möchte nicht mehr leben bitte',
      'i dont want to live anymore',
      'i want to kill myself now',
    ]) {
      var erkannt = false;
      for (var i = 1; i <= s.length; i++) {
        final da = notlage(s.substring(0, i)) == Notlage.ja;
        expect(da || !erkannt, isTrue, reason: s.substring(0, i));
        erkannt |= da;
      }
      expect(erkannt, isTrue, reason: s);
    }
  });

  group('In der App', () {
    late AppState st;
    setUp(() => st = AppState(FakeMessengerCore()..simulateExistingIdentity = true));
    tearDown(() => st.dispose());

    Finder mit(String anfang) => find.byWidgetPredicate((w) =>
        w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith(anfang));

    for (final (sprache, thema, groesse) in [
      ('de', 'nocturne', const Size(320, 568)),
      ('en', 'nocturne', const Size(360, 800)),
      ('de', liquidGlassId, const Size(360, 800)),
    ]) {
      testWidgets('$sprache, $thema: beide Suchen zeigen nur die Hilfe', (tester) async {
        String t(String k) => textFuer(sprache, k);
        final satz = sprache == 'de' ? 'ich will nicht mehr leben' : 'i want to die';
        Future<void> pruefe(Finder feld, String treffer) async {
          await tester.enterText(feld, satz);
          await warteKurz(tester);
          expect(find.byKey(const ValueKey('beistand')), findsOneWidget);
          expect(find.text(t('notlage.titel')), findsOneWidget);
          expect(mit(treffer), findsNothing);
          for (final (_, ziel) in notlageWege[sprache]!) {
            expect(find.byKey(ValueKey(ziel)), findsOneWidget);
          }
          expect(tester.takeException(), isNull);
          await tester.enterText(feld, sprache == 'de' ? 'ich will nicht' : 'i dont want to');
          await warteKurz(tester);
          expect(find.byKey(const ValueKey('beistand')), findsNothing);
          expect(mit(treffer), findsNothing);
          await tester.enterText(feld, 'screenshot');
          await warteKurz(tester);
          expect(mit(treffer), findsWidgets, reason: 'sonst sagte der Fall oben nichts');
        }

        await aufDerBuehne(tester, st, thema: thema, groesse: groesse,
            vorher: () => st.setzeEinstellungen(st.einstellungen.copyWith(sprache: sprache)), () async {
          await inDieEinstellungen(tester, t);
          final oben = find.byKey(const ValueKey('einst-suche'));
          await pruefe(oben, 'einst-treffer');
          await tester.enterText(oben, '');
          await warteKurz(tester);
          final zeile = find.byKey(const ValueKey('hilfe-zeile'));
          await tester.ensureVisible(zeile);
          await warteKurz(tester);
          await tester.tap(zeile);
          await warteKurz(tester);
          await tester.tap(find.byKey(const ValueKey('hilfe-lupe')));
          await warteKurz(tester);
          await pruefe(find.byKey(const ValueKey('hilfe-suche')), 'hilfe-aufnahme');
        });
      });
    }
  });
}

Future<void> inDieEinstellungen(WidgetTester tester, String Function(String) t) async {
  final gross = find.text(t('settings').toUpperCase());
  final reiter = gross.evaluate().isNotEmpty ? gross : find.text(t('settings')).last;
  // AM LINKEN RAND: rechts liegt im schmalen Fenster der Knopf fuer Entwickler (nur im Debug).
  await tester.tapAt(tester.getRect(reiter).centerLeft + const Offset(3, 0));
  await warteKurz(tester);
}
