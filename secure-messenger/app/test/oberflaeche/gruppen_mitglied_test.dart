// gruppen_mitglied_test.dart — was der Bericht T08 (22.12.2026) an den Gruppen
// fand: Mitglieder ohne Kontakt, nicht bestaetigte Gruppen, "Zugestellt an",
// Loeschen, Verlassen, und wer wie abgestimmt und reagiert hat.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/models.dart';
import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/woerter_probe_hilfe.dart';

class _FunkAttrappe implements Nahfunk {
  @override
  Future<Funkzustand> zustand() async => const Funkzustand(
      zuAlt: false, vorhanden: true, an: true, rechte: true, jeWerbung: 20);
  @override
  Future<Rechtelage> fordereRechte() async => Rechtelage.erteilt;
  @override
  Future<void> oeffneEinstellungen() async {}
  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnsupportedError('${i.memberName} wird hier nicht gebraucht');
}

/// Ein Kern, dessen Leitung wegbleibt, solange [ohneNetz] gilt.
class _Kern extends FakeMessengerCore {
  bool ohneNetz = false;
  @override
  Future<void> connect() async => ohneNetz ? null : super.connect();
}

const _fremd = 'bitdmDEMOzoe5qp2m9x4tvb8hrsj3nc5wdy6zfmq2lx7wab';
const _gid = 'g-abcdefghijklmnopqrstuv';

void main() {
  late _Kern kern;
  late AppState st;

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    kern = _Kern();
    st = AppState(kern)..funk = _FunkAttrappe();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  Future<void> warte(WidgetTester tester, [int ms = 400]) async {
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
      await tester.pump(Duration(milliseconds: ms ~/ 2));
    }
  }

  Future<void> zurListe(WidgetTester tester) async {
    await tester.runAsync(() async => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('CREATE IDENTITY'));
    await tester.pump(const Duration(milliseconds: 600));
    await warte(tester, 600);
    await woerterNotiert(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('SKIP FOR NOW'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const ValueKey('ohne-schutz-weiter')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('CHATS'));
    await warte(tester);
  }

  List<String> kontakte() => st.aktiveKontakte
      .map((k) => k.id)
      .where((id) => !st.istNotizen(id))
      .toList();

  Future<void> tippe(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pump();
    await tester.tap(f);
    await warte(tester);
  }

  /// Eine Gruppe, die [admin] verwaltet, mit einem Fremden darin; ihr Chat
  /// ist danach offen.
  Future<void> gruppe(WidgetTester tester, {String? admin, List<String>? mitglieder}) async {
    final ich = st.meineAdresse;
    kern.simuliereStand(Gruppe(
        id: _gid, name: 'Verein', admin: admin ?? ich,
        mitglieder: mitglieder ?? [ich, kontakte().first, _fremd]));
    await warte(tester);
    await tester.tap(find.text('Verein').first);
    await warte(tester, 600);
  }

  Future<void> zumBlatt(WidgetTester tester) async {
    await tester.tap(find.text('i').last);
    await warte(tester);
  }

  testWidgets('FUND 2: ein Fremder in der Gruppe — ganze ID, Name, Kontakt',
      (tester) async {
    await zurListe(tester);
    await gruppe(tester);
    await zumBlatt(tester);
    await tippe(tester, find.byKey(const ValueKey('mitglied-$_fremd')));

    final id = tester.widget<SelectableText>(find.byKey(const ValueKey('mitglied-id'))).data!;
    expect(id.replaceAll('-', '').toLowerCase(), _fremd.toLowerCase(),
        reason: 'die ID ist gekuerzt');
    expect(find.text('Not in your contacts. You only know each other from the group.'),
        findsOneWidget);

    // Ein solcher Name ist nicht in der Sicherung; also steht es auch so da.
    expect(find.textContaining('not part of a backup'), findsOneWidget);

    String? kopie;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform, (c) async {
      if (c.method == 'Clipboard.setData') kopie = (c.arguments as Map)['text'] as String;
      return null;
    });
    await tippe(tester, find.text('COPY ID'));
    expect(kopie, id);
    expect(find.text('ID COPIED'), findsOneWidget);

    // Ein Name nur fuer mich — ohne dass daraus ein Kontakt wird.
    await tester.runAsync(() => st.setzeSpitzname(_fremd, 'Zoe'));
    await warte(tester);
    expect(st.spitznameVon(_fremd), 'Zoe');
    expect(st.kontakte.any((k) => k.id == _fremd), isFalse);
    expect(find.text('Zoe'), findsWidgets);

    await tippe(tester, find.text('ADD AS CONTACT'));
    await warte(tester);
    final k = st.kontakte.where((k) => k.id == _fremd).single;
    expect(k.displayName, 'Zoe', reason: 'der Name ging beim Hinzufuegen verloren');
    expect(find.text('ADD AS CONTACT'), findsNothing);

    // Name loeschen loescht ihn ganz — nicht nur am Kontakt.
    await tester.runAsync(() => st.setzeSpitzname(_fremd, null));
    expect(st.spitznameVon(_fremd), isNull);
    await warte(tester, 2400);
  });

  testWidgets('OHNE NETZ steht am Mitglied nicht "gesendet"', (tester) async {
    await zurListe(tester);
    await gruppe(tester);
    kern.ohneNetz = true;
    await tester.runAsync(kern.disconnect);
    await zumBlatt(tester);
    await tippe(tester, find.byKey(const ValueKey('mitglied-$_fremd')));
    await tippe(tester, find.text('ADD AS CONTACT'));
    String stand() =>
        tester.widget<Text>(find.byKey(const ValueKey('mitglied-stand'))).data!;
    expect(stand(), startsWith('Saved, but not sent yet.'));

    // Verbunden: jetzt ist sie hinaus.
    kern.ohneNetz = false;
    await tester.runAsync(kern.connect);
    await tester.pump(const Duration(milliseconds: 50));
    expect(stand(), isNot(startsWith('Saved')));
    await warte(tester, 2400);
  });

  testWidgets('NUR IN DER NAEHE: die Anfrage wartet auf den Schalter, nicht auf '
      'eine Verbindung', (tester) async {
    await zurListe(tester);
    await gruppe(tester);
    await tester.runAsync(() async => st.setzeEinstellungen(
        st.einstellungen.copyWith(naheAn: true, nurNahbereich: true)));
    await zumBlatt(tester);
    await tippe(tester, find.byKey(const ValueKey('mitglied-$_fremd')));
    await tippe(tester, find.text('ADD AS CONTACT'));
    expect(find.textContaining('once you switch that off'), findsOneWidget);
    expect(find.textContaining('request sent'), findsNothing);
    expect(find.textContaining('as soon as there is a connection'), findsNothing);
    await warte(tester, 2400);
  });

  testWidgets('FUND 2 UND 14: Menue, Absender in Liste und Zitat', (tester) async {
    await zurListe(tester);
    await gruppe(tester, admin: kontakte().first);
    await tester.runAsync(() => st.setzeSpitzname(_fremd, 'Zoe'));
    final m = kern.simuliereGruppenpost(_gid, _fremd, 'Bis Samstag');
    await warte(tester);
    await tester.longPress(find.byKey(ValueKey('absender-${m.id}')));
    await warte(tester);
    await tippe(tester, find.text('View Zoe'));
    expect(find.byKey(const ValueKey('mitglied-id')), findsOneWidget);
    Navigator.of(tester.element(find.byKey(const ValueKey('mitglied-id')))).pop();
    await warte(tester);

    await tester.runAsync(() => st.senden(_gid, 'Passt', antwortAuf: m.id));
    await warte(tester);
    final meine = st.verlaufVon(_gid).last;
    expect(find.byKey(ValueKey('zitat-von-${meine.id}')), findsOneWidget);
    await tester.tap(find.text('‹'));
    await warte(tester);
    for (var i = 0; i < 40 && find.text('You: Passt').evaluate().isEmpty; i++) {
      await warte(tester, 40);
    }
    expect(find.text('You: Passt'), findsOneWidget);
    kern.simuliereGruppenpost(_gid, _fremd, 'Gut');
    // Unter Last braucht die Liste mehr als eine Runde (1 von 3 Laeufen).
    for (var i = 0; i < 20 && find.text('Zoe: Gut').evaluate().isEmpty; i++) {
      await warte(tester);
    }
    expect(find.text('Zoe: Gut'), findsOneWidget);
    await warte(tester, 2400);
  });

  testWidgets('FUND 3: der Admin erfaehrt, wer die Gruppe nicht bestaetigt hat',
      (tester) async {
    await zurListe(tester);
    kern.gruppenWartende[_gid] = {_fremd: DateTime.now().subtract(const Duration(minutes: 3))};
    await gruppe(tester);
    expect(find.byKey(const ValueKey('hinweis-gruppe-wartet')), findsNothing,
        reason: 'nach drei Minuten ist es meist nur ein ausgeschaltetes Geraet');
    await zumBlatt(tester);
    expect(find.byKey(const ValueKey('gruppe-wartet-$_fremd')), findsOneWidget);
    expect(find.byKey(const ValueKey('gruppe-wartet-erklaerung')), findsOneWidget);
    Navigator.of(tester.element(find.byKey(const ValueKey('gruppe-wartet-erklaerung')))).pop();
    await warte(tester);

    kern.gruppenWartende[_gid] = {_fremd: DateTime.now().subtract(const Duration(hours: 1))};
    await tester.runAsync(() => st.benenneGruppe(_gid, 'Verein 2'));
    await warte(tester);
    expect(find.byKey(const ValueKey('hinweis-gruppe-wartet')), findsOneWidget);

    // Bestaetigt: der Hinweis geht von selbst.
    kern.gruppenWartende.clear();
    await tester.runAsync(() => st.benenneGruppe(_gid, 'Verein 3'));
    await warte(tester);
    expect(find.byKey(const ValueKey('hinweis-gruppe-wartet')), findsNothing);
  });

  testWidgets('FUND 4: "Zugestellt an" nennt, wer beim Senden dabei war',
      (tester) async {
    await zurListe(tester);
    final a = kontakte().first;
    await gruppe(tester, mitglieder: [st.meineAdresse, a]);
    await tester.runAsync(() => st.senden(_gid, 'Vor Zoe'));
    await tester.runAsync(() => st.fuegeZuGruppeHinzu(_gid, [_fremd]));
    await warte(tester);
    final m = st.verlaufVon(_gid).last;
    await tippe(tester, find.byKey(ValueKey('haken-${m.id}')));
    expect(find.byKey(ValueKey('zustellung-$a')), findsOneWidget);
    expect(find.byKey(const ValueKey('zustellung-$_fremd')), findsNothing,
        reason: 'sie hat die Nachricht nie bekommen koennen');
    await warte(tester, 2400);
  });

  testWidgets('FUND 5 UND 15: Hinzufuegen heisst so, und nichts geht still verloren',
      (tester) async {
    await zurListe(tester);
    await gruppe(tester, mitglieder: [st.meineAdresse, kontakte().first]);
    await zumBlatt(tester);
    await tippe(tester, find.text('ADD MEMBERS'));
    expect(find.text('Set up'), findsNothing);
    expect(find.text('Add'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await warte(tester);

    // Umbenennen ohne Namen: das Fenster bleibt und sagt, was fehlt.
    await zumBlatt(tester);
    await tippe(tester, find.text('RENAME'));
    await tester.enterText(find.byType(TextField).last, '  ');
    await tester.tap(find.text('Save'));
    await warte(tester);
    expect(find.text('The group needs a name.'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await warte(tester);
    await tester.tap(find.text('‹'));
    await warte(tester);

    // Neue Gruppe: ein Tipp daneben fragt, wenn schon etwas dasteht. Die Zeile
    // steht am Ende der Liste, unter dem Bild ist sie noch nicht gebaut.
    await tester.dragUntilVisible(find.text('+ New group'), find.byType(ListView),
        const Offset(0, -100));
    await tippe(tester, find.text('+ New group'));
    await tester.enterText(find.byType(TextField).last, 'Kegeln');
    await tester.tapAt(const Offset(4, 4));
    await warte(tester);
    expect(find.text('Discard the new group?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await warte(tester);
    expect(find.text('Kegeln'), findsOneWidget, reason: 'der Name ist weg');
    await tester.tapAt(const Offset(4, 4));
    await warte(tester);
    await tester.tap(find.text('Discard'));
    await warte(tester);
    expect(find.text('Kegeln'), findsNothing);

    // Leer schliesst es wie bisher.
    await tippe(tester, find.text('+ New group'));
    await tester.tapAt(const Offset(4, 4));
    await warte(tester);
    expect(find.text('Discard the new group?'), findsNothing);
    expect(find.byKey(const ValueKey('gruppe-neu-verteiler-hinweis')), findsNothing);
  });

  testWidgets('FUND 8, 12 UND 13: verlassen, nichts mehr tun, loeschen',
      (tester) async {
    await zurListe(tester);
    final a = kontakte().first;
    await tester.runAsync(() => st.setzeSpitzname(a, 'Lena'));
    await gruppe(tester, mitglieder: [st.meineAdresse, a, _fremd]);
    final gruss = kern.simuliereGruppenpost(_gid, a, 'Hallo zusammen');
    await warte(tester);
    await zumBlatt(tester);
    await tippe(tester, find.text('LEAVE GROUP'));
    final text = tester.widget<Text>(find.byKey(const ValueKey('gruppe-verlassen-text'))).data!;
    expect(text, contains('Lena'), reason: 'wer uebernimmt, steht nicht da');
    expect(text, startsWith('You are the admin.'));
    await tester.tap(find.text('Leave group').last);
    await warte(tester);

    expect(find.byKey(const ValueKey('schreibfeld')), findsNothing);
    expect(find.textContaining('is now the admin of the group'), findsOneWidget);
    await tester.longPress(find.byKey(ValueKey('absender-${gruss.id}')));
    await warte(tester);
    expect(find.byKey(const ValueKey('reaktion-👍')), findsNothing);
    expect(find.text('Reply'), findsNothing);
    expect(find.text('Copy'), findsOneWidget, reason: 'lesen und kopieren geht weiter');
    Navigator.of(tester.element(find.text('Copy'))).pop();
    await warte(tester);

    await tippe(tester, find.text('DELETE GROUP'));
    await tester.tap(find.text('Cancel'));
    await warte(tester);
    expect(st.gruppeZu(_gid), isNotNull);
    await tippe(tester, find.text('DELETE GROUP'));
    await tester.tap(find.byKey(const ValueKey('gruppe-loeschen-ja')));
    await warte(tester);
    expect(st.gruppeZu(_gid), isNull);
    expect(find.text('Verein'), findsNothing);
    expect(find.text('+ New group'), findsOneWidget, reason: 'zurueck in der Liste');
  });

  testWidgets('FUND 14: wer wie abgestimmt und reagiert hat', (tester) async {
    await zurListe(tester);
    final a = kontakte().first;
    await tester.runAsync(() => st.setzeSpitzname(a, 'Lena'));
    await gruppe(tester);
    await tester.runAsync(() => st.sendeUmfrage(_gid, const Umfrage('Wann?', ['Samstag', 'Sonntag'])));
    await warte(tester);
    final m = st.verlaufVon(_gid).last;
    expect(find.byKey(ValueKey('wer-stimmte-${m.id}')), findsNothing,
        reason: 'ohne Stimmen gibt es keine Namen');
    kern
      ..simuliereStimme(_gid, m.id, a, [1])
      ..simuliereReaktion(_gid, m.id, a, '🎉')
      ..simuliereReaktion(_gid, m.id, st.meineAdresse, '👍');
    await warte(tester);
    await tippe(tester, find.byKey(ValueKey('wer-stimmte-${m.id}')));
    expect(find.byKey(ValueKey('stimme-1-$a')), findsOneWidget);
    expect(find.byKey(ValueKey('stimme-0-$a')), findsNothing);
    Navigator.of(tester.element(find.byKey(ValueKey('stimme-1-$a')))).pop();
    await warte(tester);

    await tippe(tester, find.text('🎉').first);
    expect(find.byKey(ValueKey('reaktion-von-$a')), findsOneWidget);
    await tippe(tester, find.text('Take back'));
    expect(st.reaktionenZu(_gid, m.id).keys, [a]);
    await warte(tester, 2400);
  });

  // ── Passt es ueberall hin? ──────────────────────────────────────────────

  for (final (groesse, schrift, sprache) in const [
    (Size(360, 640), 1.0, 'de'),
    (Size(360, 640), 2.0, 'de'),
    (Size(360, 640), 2.0, 'en'),
    (Size(411, 891), 1.5, 'de'),
    (Size(1280, 800), 1.0, 'en'),
    (Size(1280, 800), 2.0, 'de'),
  ]) {
    testWidgets('KEIN UEBERLAUF: $groesse, Schrift $schrift, $sprache', (tester) async {
      await zurListe(tester);
      await tester.runAsync(() => st.setzeEinstellungen(
          st.einstellungen.copyWith(sprache: sprache)));
      await warte(tester);
      kern.gruppenWartende[_gid] = {_fremd: DateTime.now().subtract(const Duration(hours: 1))};
      final a = kontakte().first;
      kern.simuliereStand(Gruppe(
          id: _gid, name: 'Kegelverein Blau-Weiss', admin: st.meineAdresse,
          mitglieder: [st.meineAdresse, a, _fremd]));
      await warte(tester);
      await tippe(tester, find.text('Kegelverein Blau-Weiss').first);
      // Erst jetzt: geprueft wird die Gruppe, nicht die Chatliste.
      tester.view
        ..physicalSize = groesse
        ..devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = schrift;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await warte(tester);
      await tester.runAsync(() => st.sendeUmfrage(_gid,
          const Umfrage('Wann treffen wir uns zum Kegeln?', ['Samstag', 'Sonntag'])));
      await warte(tester);
      final m = st.verlaufVon(_gid).last;
      kern
        ..simuliereStimme(_gid, m.id, a, [0])
        ..simuliereReaktion(_gid, m.id, a, '🎉');
      await warte(tester);
      final zu = find.byType(BottomSheet);
      Future<void> schliesse() async {
        Navigator.of(tester.element(zu.last)).pop();
        await warte(tester);
      }

      await tippe(tester, find.byKey(ValueKey('wer-stimmte-${m.id}')));
      await schliesse();
      await tippe(tester, find.text('🎉').first);
      await schliesse();
      await tippe(tester, find.byKey(ValueKey('haken-${m.id}')));
      await schliesse();
      await zumBlatt(tester);
      await tippe(tester, find.byKey(const ValueKey('mitglied-$_fremd')));
      expect(find.byKey(const ValueKey('mitglied-id')), findsOneWidget);
      await schliesse();
      await schliesse();
      await tester.runAsync(() => st.verlasseGruppe(_gid));
      await warte(tester);
      await tippe(tester, find.text(sprache == 'de' ? 'GRUPPE LÖSCHEN' : 'DELETE GROUP'));
      expect(find.byKey(const ValueKey('gruppe-loeschen-frage')), findsOneWidget);
      await warte(tester, 2400);
      expect(tester.takeException(), isNull);
    });
  }
}
