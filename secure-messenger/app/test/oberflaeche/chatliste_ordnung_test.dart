// chatliste_ordnung_test.dart — Anheften, Archivieren, Stummschalten und die
// Suche in der Chatliste, von der Oberflaeche aus.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/m3_teile.dart' show M3Zeichen;
import 'package:bitdm/oberflaeche/retro_zeichen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../support/woerter_probe_hilfe.dart';
import '../support/zeichen_finder.dart';

class FunkAttrappe implements Nahfunk {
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

void main() {
  late AppState st;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    st = AppState(FakeMessengerCore())..funk = FunkAttrappe();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    st.dispose();
  });

  Finder textEgalWie(String teil) => find.byWidgetPredicate(
      (w) => w is Text && (w.data ?? '').toUpperCase().contains(teil.toUpperCase()));

  /// Die Zeile des Demo-Kontakts, dessen Adresse auf "2L-X" endet.
  Finder zeile() => find.byWidgetPredicate(
      (w) => w is Text && (w.data ?? '').contains('2L-X'));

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
    await tester.tap(find.text('GET STARTED'));
    await tester.pump(const Duration(milliseconds: 600));
    await warte(tester, 600);
    await bisInDieChats(tester);
    await warte(tester);
  }

  Future<void> menuePunkt(WidgetTester tester, String punkt) async {
    await tester.longPress(zeile().first);
    await warte(tester);
    await tester.tap(textEgalWie(punkt).last);
    await warte(tester);
  }

  testWidgets('ANHEFTEN UND STUMMSCHALTEN ZEIGEN SICH AN DER ZEILE', (tester) async {
    await zurListe(tester);
    await menuePunkt(tester, 'Pin');
    final fest = inMaterial
        ? find.byWidgetPredicate((w) => w is M3Zeichen && w.name == 'pin.fill')
        : inRetro
        ? find.byWidgetPredicate((w) => w is RetroZeichen && w.name == 'pin')
        : find.text('PINNED');
    expect(fest, findsOneWidget);
    await menuePunkt(tester, 'Mute');
    expect(
        inMaterial
            ? find.byWidgetPredicate((w) => w is M3Zeichen && w.name == 'bell.slash.fill')
            : inRetro
            ? find.byWidgetPredicate((w) => w is RetroZeichen && w.name == 'bell.slash')
            : find.text('MUTED'),
        findsOneWidget);
    // Und zurueck.
    await menuePunkt(tester, 'Unpin');
    expect(fest, findsNothing);
    // Keine Farb-Emojis als Bedienzeichen — sie fallen aus dem Design.
    expect(find.textContaining('📌'), findsNothing);
    expect(find.textContaining('🔕'), findsNothing);
  });

  testWidgets('ARCHIVIEREN NIMMT DIE ZEILE HERAUS, DAS ARCHIV HOLT SIE ZURUECK',
      (tester) async {
    await zurListe(tester);
    expect(zeile(), findsWidgets);
    await menuePunkt(tester, 'Archive');
    expect(zeile(), findsNothing, reason: 'die archivierte Zeile steht noch da');
    if (inMaterial || inRetro) await rolleListeBis(tester, textEgalWie('ARCHIVED (1)'));
    expect(textEgalWie('ARCHIVED (1)'), findsOneWidget);
    // Der Demo-Kontakt hat etwas Ungelesenes geschickt. Das muss auch dann
    // auffallen, wenn sein Chat im Archiv liegt.
    expect(find.byKey(const ValueKey('ungelesen-zahl')), findsOneWidget,
        reason: 'von aussen sieht man nicht, dass im Archiv etwas wartet');

    await tester.ensureVisible(textEgalWie('ARCHIVED (1)'));
    await tester.pump();
    await tester.tap(textEgalWie('ARCHIVED (1)'));
    await warte(tester);
    expect(zeile(), findsWidgets, reason: 'im Archiv fehlt sie');
    await menuePunkt(tester, 'Unarchive');
    // Es war der einzige: das Archiv schliesst sich von selbst.
    expect(textEgalWie('Back to chats'), findsNothing);
    expect(zeile(), findsWidgets);
    expect(textEgalWie('ARCHIVED'), findsNothing);
  });

  testWidgets('UNGELESEN: DIE ZAHL VERSCHWINDET BEIM LESEN UND KOMMT FUER DIE OFFENE NICHT', (tester) async {
    await zurListe(tester);
    final zahl = find.byKey(const ValueKey('ungelesen-zahl'));
    expect(zahl, findsOneWidget, reason: 'die fremde Demo-Nachricht zaehlt nicht');

    await tester.tap(zeile().first, warnIfMissed: false);
    await warte(tester, 600);
    // Waehrend die Unterhaltung offen ist, antwortet der Entwurfskern.
    await tester.enterText(find.byType(TextField).last, 'Hallo');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await warte(tester, 1400);
    await tester.tap(zeichen('‹').first, warnIfMissed: false);
    await warte(tester);
    expect(zahl, findsNothing,
        reason: 'gelesen ist gelesen — auch die Antwort, die in die offene Unterhaltung kam');
  });

  testWidgets('ALS UNGELESEN MARKIEREN, UND WIEDER ALS GELESEN', (tester) async {
    await zurListe(tester);
    final zahl = find.byKey(const ValueKey('ungelesen-zahl'));
    expect(zahl, findsOneWidget);
    await menuePunkt(tester, 'Mark as read');
    expect(zahl, findsNothing);
    await menuePunkt(tester, 'Mark as unread');
    expect(find.descendant(of: zahl, matching: find.text('1')), findsOneWidget);

    // Wo noch niemand geschrieben hat, sagt die App das, statt still nichts
    // zu tun.
    final leer = st.aktiveKontakte.firstWhere((k) => st.vorschauen[k.id]?.nachricht == null).id;
    await tester.runAsync(() => st.senden(leer, 'Hallo?'));
    await tester.pump();
    await tester.longPress(find.byKey(ValueKey('chat-$leer')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(textEgalWie('Mark as unread').last);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Nobody has written to you here yet.'), findsOneWidget);
    await warte(tester, 2400);
  });

  testWidgets('VERTEILERLISTE: EINE NACHRICHT GEHT EINZELN AN JEDES MITGLIED', (tester) async {
    await zurListe(tester);
    final kontakt = st.aktiveKontakte.first.id;
    await tester.runAsync(() => st.legeVerteilerAn('Nachbarn', [kontakt]));
    await warte(tester);
    expect(find.text('Nachbarn'), findsOneWidget, reason: 'die Liste steht nicht in der Chatliste');

    await tester.tap(find.text('Nachbarn'));
    await warte(tester);
    await tester.enterText(find.byKey(const ValueKey('verteiler-text')), 'Grillen am Samstag');
    // "Senden" ist grau, bis etwas dasteht.
    await tester.pump();
    await tester.tap(textEgalWie('Send').last);
    await warte(tester);
    expect(st.verlaufVon(kontakt).where((m) => m.isMine).last.text, 'Grillen am Samstag',
        reason: 'die Nachricht kam nicht im Einzelchat an');
    await warte(tester, 2400);
  });

  testWidgets('MARKIEREN: STERN AN DER BLASE, DER FILTER ★ ZEIGT SIE', (tester) async {
    await zurListe(tester);
    await tester.tap(zeile().first, warnIfMissed: false);
    await warte(tester, 600);
    await tester.longPress(find.text('Did you get the file?').last);
    await warte(tester);
    await tester.tap(textEgalWie('Star').last);
    await warte(tester);
    expect(zeichen('★'), findsOneWidget, reason: 'kein Stern an der Blase');

    await tester.tap(zeichen('‹').first, warnIfMissed: false);
    await warte(tester);
    await tester.tap(find.byKey(const ValueKey('filter-stern')));
    await warte(tester);
    expect(find.text('Did you get the file?'), findsOneWidget,
        reason: 'die markierte Nachricht fehlt unter ★');

    await tester.tap(find.byKey(const ValueKey('filter-gruppen')));
    await warte(tester);
    expect(zeile(), findsNothing, reason: 'unter "Gruppen" steht ein Kontakt');
    // Zurueck hebt den Filter auf, statt die App zu beenden.
    await tester.binding.handlePopRoute();
    await warte(tester);
    expect(zeile(), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('filter-alle')));
    await warte(tester);
    expect(zeile(), findsWidgets);
    await warte(tester, 2400);
  });

  testWidgets('EIN ANGEHEFTETER KONTAKT STEHT UEBER EINER GRUPPE', (tester) async {
    await zurListe(tester);
    await tester.runAsync(
        () => st.legeGruppeAn('Wanderung', [st.aktiveKontakte.first.id]));
    await warte(tester);
    double oben(Finder f) => tester.getTopLeft(f.first).dy;
    expect(oben(find.text('Wanderung')), lessThan(oben(zeile())),
        reason: 'Ausgangslage: Gruppen vor Kontakten');

    await menuePunkt(tester, 'Pin');
    expect(oben(zeile()), lessThan(oben(find.text('Wanderung'))),
        reason: 'der angeheftete Kontakt steht noch unter der Gruppe');
  });

  testWidgets('EINE GRUPPE ANLEGEN, SCHREIBEN, AUSTRETEN', (tester) async {
    await zurListe(tester);
    if (inRetro) await rolleListeBis(tester, textEgalWie('New group'));
    await tester.ensureVisible(textEgalWie('New group').last);
    await tester.pump();
    await tester.tap(textEgalWie('New group').last);
    await warte(tester);
    final dialog = find.byKey(const ValueKey('eingabe-dialog'));
    await tester.enterText(
        find.descendant(of: dialog, matching: find.byType(TextField)), 'Wanderung');
    await tester.tap(find.descendant(of: dialog, matching: find.byType(Checkbox)).first);
    await warte(tester);
    await tester.tap(find.descendant(of: dialog, matching: rueckfrageKnopf()).last);
    await warte(tester, 600);

    expect(find.text('Wanderung'), findsWidgets, reason: 'der Gruppenchat ist nicht offen');
    expect(st.gruppen, hasLength(1));
    final gid = st.gruppen.single.id;

    await tester.enterText(find.byType(TextField).last, 'Samstag um neun?');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await warte(tester);
    expect(st.verlaufVon(gid).map((m) => m.text), contains('Samstag um neun?'));

    // Kopf antippen -> Gruppenblatt -> austreten.
    await tester.tap(find.text('Wanderung').first, warnIfMissed: false);
    await warte(tester);
    expect(textEgalWie('ADMIN'), findsOneWidget, reason: 'kein Gruppenblatt');
    if (inMaterial || inRetro) await tester.ensureVisible(textEgalWie('Leave group'));
    await tester.pump();
    await tester.tap(textEgalWie('Leave group'));
    await warte(tester);
    // SEIT 22.11.2026 MIT RUECKFRAGE: ein Fehlgriff im Blatt tritt nicht
    // mehr sofort aus. Erst nach "Leave group" im Dialog.
    expect(textEgalWie('Leave this group?'), findsOneWidget,
        reason: 'keine Rueckfrage vor dem Austreten');
    expect(st.gruppen.single.aktiv, isTrue,
        reason: 'ausgetreten, bevor jemand bestaetigt hat');
    await tester.tap(find.descendant(
        of: find.byType(AlertDialog), matching: rueckfrageKnopf()).last);
    await warte(tester);
    expect(textEgalWie('no longer a member'), findsOneWidget,
        reason: 'nach dem Austritt steht noch die Eingabezeile da');
  });

  testWidgets('DIE SUCHE FINDET EINEN SATZ UND OEFFNET SEINE UNTERHALTUNG',
      (tester) async {
    await zurListe(tester);
    await tester.enterText(find.byType(TextField).first, 'FILE');
    await warte(tester);
    expect(find.text('Did you get the file?'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'gibt es nicht');
    await warte(tester);
    expect(textEgalWie('Nothing found'), findsOneWidget);
  });

  testWidgets('EIN SUCHTREFFER IN EINER GRUPPE ZEIGT IHREN NAMEN, NICHT DEN SPOILER',
      (tester) async {
    await zurListe(tester);
    final gid = (await tester.runAsync(
        () => st.legeGruppeAn('Wanderung', [st.aktiveKontakte.first.id])))!;
    await tester.runAsync(() => st.senden(gid, 'Treffpunkt ist ||am Bahnhof||'));
    await warte(tester);

    await tester.enterText(find.byType(TextField).first, 'Treffpunkt');
    await warte(tester);
    expect(find.text('Wanderung'), findsOneWidget, reason: 'statt des Namens steht die Kennung da');
    expect(find.text('Treffpunkt ist ▒▒▒'), findsOneWidget);
    expect(find.textContaining('Bahnhof'), findsNothing, reason: 'der Spoiler steht im Klartext da');
  });
}
