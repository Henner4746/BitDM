// verlauf_lesen_test.dart — der Verlauf im Chat (Nacht vom 22.12.2026): mehr
// als 50 Nachrichten, Tageszeilen, die Linie "Neue Nachrichten", der Sprung
// zu einer Nachricht. Die Liste selbst prueft verlaufsliste_test.dart.

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter_test/flutter_test.dart';

import '../support/verlauf_hilfe.dart';

void main() {
  late VerlaufKern kern;
  late AppState st;

  setUp(() {
    meldeFensterkanal();
    kern = VerlaufKern();
    st = AppState(kern)..funk = FunkAttrappe();
  });

  tearDown(() {
    raeumeFensterkanal();
    st.dispose();
  });

  final liste = find.byKey(const ValueKey('verlaufsliste'));
  ScrollPosition ort(WidgetTester tester) =>
      tester.widget<CustomScrollView>(liste).controller!.position;

  bool imBild(WidgetTester tester, Finder f) =>
      f.evaluate().isNotEmpty &&
      tester.getRect(liste).overlaps(tester.getRect(f.first));

  Finder zeile(int i) => find.text('Zeile $i');

  testWidgets('MEHR ALS 50: HOCHSCROLLEN HOLT DIE AELTEREN, BIS ZUR ERSTEN',
      (tester) async {
    await bisZumPartner(tester, st, kern);
    kern.fuelle(170);
    await oeffnePartner(tester);
    expect(imBild(tester, zeile(169)), isTrue);
    expect(kern.mengen.last, 50, reason: 'beim Oeffnen reichen 50');

    for (var i = 0; i < 60 && !imBild(tester, zeile(0)); i++) {
      await tester.drag(liste, const Offset(0, 400));
      await warte(tester, 200);
    }
    expect(imBild(tester, zeile(0)), isTrue,
        reason: 'die erste Nachricht ist unerreichbar');
    expect(st.verlaufVon(kern.partner!).length, 170);
    expect(st.hatAeltere(kern.partner!), isFalse);

    // EINE REAKTION, EIN HAKEN, EINE BEARBEITUNG laedt neu — und warf bis
    // hierher alles ueber 50 weg, unter dem Lesenden.
    await warte(tester, 600);
    final vorher = tester.getRect(zeile(3));
    kern.meldeWechsel();
    await warte(tester);
    expect(st.verlaufVon(kern.partner!).length, 170);
    expect(tester.getRect(zeile(3)), vorher, reason: 'die Leseposition sprang');

    // Wieder hinein: unten, und nur so viel wie noetig.
    await tester.binding.handlePopRoute();
    await warte(tester, 600);
    await oeffnePartner(tester);
    expect(imBild(tester, zeile(169)), isTrue);
    expect(st.verlaufVon(kern.partner!).length, 50);
  });

  testWidgets('BEIM NACHLADEN BLEIBT STEHEN, WAS MAN GERADE LIEST', (tester) async {
    await bisZumPartner(tester, st, kern);
    kern.fuelle(120);
    await oeffnePartner(tester);
    final o = ort(tester);
    o.jumpTo(o.maxScrollExtent - 1200);
    await tester.pump();
    expect(st.verlaufVon(kern.partner!).length, 50,
        reason: 'Vorbedingung: noch nicht geladen');
    o.jumpTo(o.maxScrollExtent - 600);
    await tester.pump();
    final sichtbar =
        [for (var i = 70; i < 120; i++) if (imBild(tester, zeile(i))) i][2];
    final vorher = tester.getRect(zeile(sichtbar));
    await warte(tester);
    expect(st.verlaufVon(kern.partner!).length, 100);
    expect(tester.getRect(zeile(sichtbar)), vorher);
  });

  testWidgets('HUNDERT AUF EINMAL, WAEHREND AELTERE LADEN: NICHTS FAELLT HERAUS',
      (tester) async {
    await bisZumPartner(tester, st, kern);
    kern.fuelle(200);
    await oeffnePartner(tester);
    final laedt = st.ladeAeltere(kern.partner!);
    for (var i = 0; i < 120; i++) {
      kern.empfange(kern.baue('neu $i'));
    }
    await tester.runAsync(() => laedt);
    await warte(tester);
    final da = [for (final m in st.verlaufVon(kern.partner!)) m.text];
    expect(da, containsAllInOrder(['Zeile 100', 'Zeile 199', 'neu 0', 'neu 119']));
    expect(da.toSet(), hasLength(da.length), reason: 'doppelt');
  });

  testWidgets('ZWEI LESEN NEBENEINANDER: WAS SCHON DA WAR, BLEIBT DA', (tester) async {
    await bisZumPartner(tester, st, kern);
    kern.fuelle(200);
    await oeffnePartner(tester);
    final id = kern.partner!;
    // Beim Hochscrollen kommt gerade eine Reaktion an.
    await tester.runAsync(() => Future.wait([st.ladeAeltere(id), st.holeVerlauf(id)]));
    expect(st.verlaufVon(id), hasLength(100),
        reason: 'das zweite Lesen warf die aelteren wieder hinaus');
  });

  testWidgets('EIN HAKEN, DER WAEHREND DES LESENS KOMMT, GEHT NICHT VERLOREN',
      (tester) async {
    await bisZumPartner(tester, st, kern);
    kern.fuelle(5);
    kern.setzeStatus('z3', MessageStatus.sending);
    await oeffnePartner(tester);
    final id = kern.partner!;
    kern.nachDemLesen = () => kern.setzeStatus('z3', MessageStatus.delivered);
    await tester.runAsync(() => st.holeVerlauf(id));
    expect(st.verlaufVon(id)[3].status, MessageStatus.delivered,
        reason: 'die Uhr blieb bis zum naechsten Oeffnen stehen');
  });

  testWidgets('NACH DEM ENTSPERREN: DIE LINIE STEHT AUCH VOR MEHR ALS FUENFZIG NEUEN',
      (tester) async {
    await bisZumPartner(tester, st, kern);
    kern.verlauf.addAll([for (var i = 0; i < 120; i++) kern.baue('Zeile $i', id: 'z$i')]);
    await oeffnePartner(tester);
    final id = kern.partner!;
    // Der Chat war offen, als zugesperrt wurde; ungelesen sind achtzig.
    expect(st.offeneUnterhaltung, id);
    st.vergissVerlauf(id);
    st.ungelesen[id] = 80;
    await tester.runAsync(() => st.unterhaltungOeffnen(id));
    expect(st.neuAb[id], 'z40');
  });

  testWidgets('TAGESZEILEN: HEUTE, GESTERN, DATUM, DAS JAHR NUR WENN NOETIG',
      (tester) async {
    await bisZumPartner(tester, st, kern);
    // Hoch genug, dass alles auf einmal zu sehen ist.
    stelleGroesse(tester, const Size(600, 1600));
    final jetzt = DateTime.now();
    final heute = DateTime(jetzt.year, jetzt.month, jetzt.day);
    final alt = DateTime(jetzt.year - 1, 3, 4, 9, 5);
    kern.verlauf.addAll([
      kern.baue('vor einem Jahr', um: alt),
      kern.baue('gestern eins', um: heute.subtract(const Duration(hours: 3))),
      kern.baue('gestern zwei', um: heute.subtract(const Duration(hours: 2))),
      kern.baue('heute eins', um: heute.add(const Duration(seconds: 1))),
      // Lag einen Tag beim Relay und kommt erst jetzt an.
      kern.baue('verspaetet', um: heute.subtract(const Duration(hours: 1))),
      // Eine Uhr, die drei Tage vorgeht.
      kern.baue('Uhr geht vor', um: heute.add(const Duration(days: 3, hours: 4))),
      kern.baue('heute zwei', um: heute.add(const Duration(seconds: 2))),
    ]);
    await oeffnePartner(tester);

    const tage = [
      'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday',
    ];
    expect(find.text('${tage[alt.weekday - 1]}, 4 March ${alt.year}'), findsOneWidget);
    expect(find.text('Yesterday'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    double y(String s) => tester.getTopLeft(find.text(s)).dy;
    expect(y('Yesterday'), lessThan(y('gestern eins')));
    expect(y('Today'), greaterThan(y('gestern zwei')));
    expect(y('Today'), lessThan(y('heute eins')));
    // Unter der Tageszeile reicht die Uhrzeit ...
    expect(find.text('09:05'), findsOneWidget);
    expect(find.text('00:00'), findsNWidgets(2));
    // ... aber was nicht dazu passt, sagt seinen Tag selbst.
    expect(find.textContaining(RegExp(r'^\d\d\.\d\d\. 23:00$')), findsOneWidget);
    expect(find.textContaining(RegExp(r'^\d\d\.\d\d\. 04:00$')), findsOneWidget);

    await st.setzeEinstellungen(st.einstellungen.copyWith(sprache: 'de'));
    await warte(tester);
    expect(find.text('Heute'), findsOneWidget);
    expect(find.textContaining('4. März ${alt.year}'), findsOneWidget);
  });

  // Funktionstest vom 25.12.2026, B-010: man stand bei der letzten, und nichts
  // wies auf den Anfang hin.
  testWidgets('VIELE NEUE: DER CHAT GEHT AN DER ERSTEN AUF, nicht an der letzten',
      (tester) async {
    await bisZumPartner(tester, st, kern);
    kern.fuelle(30);
    st.ungelesen.clear();
    await oeffnePartner(tester);
    await tester.binding.handlePopRoute();
    await warte(tester, 600);
    for (var i = 0; i < 25; i++) {
      kern.empfange(kern.baue('neu $i', id: 'n$i'));
    }
    await warte(tester);
    await oeffnePartner(tester);
    final linie = find.byKey(const ValueKey('neue-linie'));
    expect(imBild(tester, linie), isTrue);
    expect(tester.getTopLeft(linie).dy - tester.getTopLeft(liste).dy, inInclusiveRange(0, 60),
        reason: 'oben, damit moeglichst viel Neues zu sehen ist');
    expect(imBild(tester, find.text('neu 0')), isTrue);
    expect(imBild(tester, find.text('neu 24')), isFalse);

    // Der Knopf nach unten sagt, wie viel noch kommt, und bringt ans Ende.
    final o = ort(tester);
    expect(o.pixels - o.minScrollExtent, greaterThan(260));
    await tester.tap(find.byKey(const ValueKey('nach-unten')));
    await warte(tester, 800);
    expect(imBild(tester, find.text('neu 24')), isTrue);
  });

  testWidgets('DIE LINIE "NEUE NACHRICHTEN" STEHT VOR DER ERSTEN UNGELESENEN',
      (tester) async {
    await bisZumPartner(tester, st, kern);
    stelleGroesse(tester, const Size(600, 1400));
    kern.fuelle(8);
    final linie = find.byKey(const ValueKey('neue-linie'));
    // Der Demo-Kontakt bringt Ungelesenes mit.
    st.ungelesen.clear();
    await oeffnePartner(tester);
    expect(linie, findsNothing, reason: 'nichts ist ungelesen');
    await tester.binding.handlePopRoute();
    await warte(tester, 600);

    // Drei fremde und eine eigene (vom anderen Geraet) dazwischen.
    kern.empfange(kern.baue('neu eins', id: 'n1'));
    kern.empfange(kern.baue('selbst', id: 'n2', eigene: true));
    kern.empfange(kern.baue('neu zwei', id: 'n3'));
    kern.empfange(kern.baue('neu drei', id: 'n4'));
    await warte(tester);
    expect(st.ungelesenIn(kern.partner!), 3);
    await oeffnePartner(tester);
    expect(linie, findsOneWidget);
    expect(tester.getCenter(find.text('New messages')).dx,
        closeTo(tester.getCenter(find.byKey(const ValueKey('verlaufsliste'))).dx, 1),
        reason: 'der rechte Strich hoert mitten im Bild auf');
    final y = tester.getTopLeft(linie).dy;
    expect(y, greaterThan(tester.getTopLeft(find.text('Zeile 7')).dy));
    expect(y, lessThan(tester.getTopLeft(find.text('neu eins')).dy));

    // Sie bleibt, solange man liest, und geht mit der eigenen Antwort.
    kern.empfange(kern.baue('noch eine', id: 'n5'));
    await warte(tester);
    expect(linie, findsOneWidget);
    await tester.enterText(schreibfeld, 'gelesen');
    await tippeSenden(tester);
    await warte(tester);
    expect(find.text('gelesen'), findsOneWidget);
    expect(linie, findsNothing);
  });

  testWidgets('KOMMT ETWAS, WAEHREND DIE APP HINTEN LIEGT, STEHT DIE LINIE DAVOR',
      (tester) async {
    await bisZumPartner(tester, st, kern);
    stelleGroesse(tester, const Size(600, 1400));
    kern.fuelle(8);
    await oeffnePartner(tester);
    st.vordergrund(false);
    kern.empfange(kern.baue('neu eins', id: 'n1'));
    kern.empfange(kern.baue('neu zwei', id: 'n2'));
    await warte(tester);
    st.vordergrund(true);
    await warte(tester);
    final linie = find.byKey(const ValueKey('neue-linie'));
    expect(linie, findsOneWidget);
    final y = tester.getTopLeft(linie).dy;
    expect(y, lessThan(tester.getTopLeft(find.text('neu eins')).dy));
    expect(y, greaterThan(tester.getTopLeft(find.text('Zeile 7')).dy));
  });

  // Nachttest r5 vom 22.12.2026: Android trennt im Hintergrund die Leitung,
  // und die Nachrichten kommen erst nach dem Zurueckkommen.
  testWidgets('KOMMT ES ERST NACH DEM ZURUECKKOMMEN AN, STEHT DIE LINIE TROTZDEM',
      (tester) async {
    await bisZumPartner(tester, st, kern);
    stelleGroesse(tester, const Size(600, 1400));
    kern.fuelle(8);
    await oeffnePartner(tester);
    st.vordergrund(false);
    final weg = DateTime.now().toUtc().subtract(const Duration(seconds: 5));
    await warte(tester);
    st.vordergrund(true);
    await warte(tester);
    kern.empfange(kern.baue('neu eins', id: 'n1', um: weg));
    kern.empfange(kern.baue('neu zwei', id: 'n2', um: weg));
    await warte(tester);
    expect(st.neuAb[kern.partner!], 'n1');
    expect(find.byKey(const ValueKey('neue-linie')), findsOneWidget);
  });

  testWidgets('WAS LIVE KOMMT, BEKOMMT KEINE LINIE', (tester) async {
    await bisZumPartner(tester, st, kern);
    kern.fuelle(8);
    await oeffnePartner(tester);
    st.vordergrund(false);
    await warte(tester);
    st.vordergrund(true);
    await warte(tester);
    kern.empfange(kern.baue('gerade eben', id: 'n1',
        um: DateTime.now().toUtc().add(const Duration(seconds: 1))));
    await warte(tester);
    expect(st.neuAb[kern.partner!], isNot('n1'));
  });

  testWidgets('HOCHGESCROLLT: DER KNOPF ZAEHLT DIE NEUEN UND FUEHRT NACH UNTEN',
      (tester) async {
    await bisZumPartner(tester, st, kern);
    kern.fuelle(40);
    await oeffnePartner(tester);
    final knopf = find.byKey(const ValueKey('nach-unten'));
    expect(knopf, findsNothing);
    ort(tester).jumpTo(900);
    await tester.pump();
    await tester.pump();
    expect(knopf, findsOneWidget);
    expect(find.byKey(const ValueKey('nach-unten-zahl')), findsNothing);
    expect(tester.getSize(knopf).shortestSide, greaterThanOrEqualTo(48));

    kern.empfange(kern.baue('neu eins'));
    kern.empfange(kern.baue('neu zwei'));
    await warte(tester);
    expect(tester.widget<Text>(find.byKey(const ValueKey('nach-unten-zahl'))).data, '2');
    expect(imBild(tester, find.text('neu zwei')), isFalse);

    await tester.tap(knopf);
    await warte(tester);
    expect(imBild(tester, find.text('neu zwei')), isTrue);
    expect(knopf, findsNothing);
  });

  group('oeffneChatBeiNachricht', () {
    testWidgets('eine, die viel aelter ist als der geladene Teil', (tester) async {
      await bisZumPartner(tester, st, kern);
      kern.fuelle(400);
      await oeffnePartner(tester);
      await tester.runAsync(() => st.oeffneChatBeiNachricht(kern.partner!, 'z20'));
      await warte(tester);
      expect(imBild(tester, zeile(20)), isTrue);
      expect(st.sprung, isNull,
          reason: 'sonst spraenge sie beim naechsten Oeffnen wieder');
      expect(st.letzterFehler, isNull);
      await warte(tester, 2000);
      // Nach unten geht es wieder ans Ende.
      await tester.tap(find.byKey(const ValueKey('nach-unten')));
      await warte(tester);
      expect(imBild(tester, zeile(399)), isTrue);
    });

    testWidgets('eine, die es nicht mehr gibt: unten auf und ein klarer Satz',
        (tester) async {
      await bisZumPartner(tester, st, kern);
      kern.fuelle(120);
      await oeffnePartner(tester);
      await tester
          .runAsync(() => st.oeffneChatBeiNachricht(kern.partner!, 'gibt es nicht'));
      await warte(tester);
      expect(imBild(tester, zeile(119)), isTrue);
      final satz = find.text('This message is no longer here.');
      expect(satz, findsOneWidget);

      // Der naechste Sprung gelingt: dann stimmt der Satz nicht mehr.
      await tester.runAsync(() => st.oeffneChatBeiNachricht(kern.partner!, 'z20'));
      await warte(tester);
      expect(imBild(tester, zeile(20)), isTrue);
      expect(satz, findsNothing);
      await warte(tester, 2000);

      // Und wer weiterschreibt, hat ihn gelesen.
      await tester
          .runAsync(() => st.oeffneChatBeiNachricht(kern.partner!, 'gibt es nicht'));
      await warte(tester);
      expect(satz, findsOneWidget);
      await tester.enterText(schreibfeld, 'x');
      await warte(tester);
      expect(satz, findsNothing);
    });

    testWidgets('ein gewoehnliches Oeffnen danach geht wieder unten auf', (tester) async {
      await bisZumPartner(tester, st, kern);
      kern.fuelle(120);
      await oeffnePartner(tester);
      await tester.runAsync(() => st.oeffneChatBeiNachricht(kern.partner!, 'z5'));
      await warte(tester, 2000);
      await tester.binding.handlePopRoute();
      await warte(tester, 600);
      await oeffnePartner(tester);
      expect(imBild(tester, zeile(119)), isTrue);
    });
  });

  testWidgets('EIN ZITAT AUF ETWAS LAENGST VERGANGENES IST NICHT "NICHT MEHR DA"',
      (tester) async {
    await bisZumPartner(tester, st, kern);
    kern.fuelle(120);
    kern.verlauf.add(kern.baue('darauf antworte ich', antwortAuf: 'z4'));
    await oeffnePartner(tester);
    expect(find.text('Zeile 4'), findsOneWidget, reason: 'das Zitat zeigt den Text nicht');
    // Und eine, die erst jetzt ankommt.
    kern.empfange(kern.baue('noch eine', antwortAuf: 'z6'));
    await warte(tester);
    expect(find.text('Zeile 6'), findsOneWidget);
  });

  testWidgets('ANGEHEFTETES BLEIBT OBEN, AUCH WENN ES LAENGST VORBEI IST', (tester) async {
    await bisZumPartner(tester, st, kern);
    kern.fuelle(120);
    kern.verlauf[2] =
        kern.baue('Zeile 2', id: 'z2', angeheftetAm: DateTime.now().toUtc());
    await oeffnePartner(tester);
    expect(find.text('Zeile 2'), findsOneWidget);
    expect(st.angeheftete(kern.partner!).single.id, 'z2');
  });

  testWidgets('ANTIPPEN SPRINGT: DAS ZITAT ZUM ORIGINAL, DIE LEISTE ZUM ANGEHEFTETEN',
      (tester) async {
    await bisZumPartner(tester, st, kern);
    kern.fuelle(200);
    DateTime um(int i) => DateTime.now().toUtc().subtract(Duration(minutes: i));
    kern.verlauf[10] = kern.baue('Zeile 10', id: 'z10', angeheftetAm: um(1));
    kern.verlauf[90] = kern.baue('Zeile 90', id: 'z90', angeheftetAm: um(2));
    kern.verlauf.add(kern.baue('darauf antworte ich', id: 'a', antwortAuf: 'z30'));
    kern.verlauf.add(kern.baue('auf nichts', id: 'b', antwortAuf: 'gibt es nicht'));
    await oeffnePartner(tester);

    // Ein Zitat, dessen Nachricht weg ist, fuehrt nirgendwohin.
    await tester.tap(find.byKey(const ValueKey('zitat-b')));
    await warte(tester);
    expect(imBild(tester, find.text('auf nichts')), isTrue);
    expect(st.letzterFehler, isNull);

    await tester.tap(find.byKey(const ValueKey('zitat-a')));
    await warte(tester);
    expect(imBild(tester, zeile(29)), isTrue);
    expect(imBild(tester, zeile(31)), isTrue);
    await warte(tester, 2000);

    final leiste = find.byKey(const ValueKey('angeheftet-leiste'));
    await tester.tap(leiste);
    await warte(tester);
    expect(imBild(tester, zeile(9)), isTrue);
    await warte(tester, 2000);
    // Der naechste Tipp fuehrt zur naechsten.
    await tester.tap(leiste);
    await warte(tester);
    expect(imBild(tester, zeile(89)), isTrue);
    await warte(tester, 2000);
  });

  testWidgets('NICHT GESENDET: ES STEHT DA, UND EIN TIPP SCHICKT SIE NOCH EINMAL',
      (tester) async {
    await bisZumPartner(tester, st, kern);
    kern.fuelle(3);
    kern.verlauf.add(kern.baue('blieb liegen',
        id: 'g', eigene: true, status: MessageStatus.failed));
    await oeffnePartner(tester);
    final zeileG = find.byKey(const ValueKey('gescheitert-g'));
    expect(find.text('Not sent · Send again'), findsOneWidget);
    expect(tester.getSize(zeileG).height, greaterThanOrEqualTo(28));

    // Geht es nicht, sagt die App es, statt still nichts zu tun.
    kern.nochmalGeht = false;
    await tester.tap(zeileG);
    await warte(tester);
    expect(find.textContaining('cannot be sent again'), findsOneWidget);
    expect(zeileG, findsOneWidget);

    kern.nochmalGeht = true;
    await tester.tap(zeileG);
    await warte(tester);
    expect(kern.nochmal, ['g', 'g']);
    expect(zeileG, findsNothing);
    expect(find.text('blieb liegen'), findsOneWidget);
    expect(find.textContaining('cannot be sent again'), findsNothing,
        reason: 'es ging, aber da steht noch, dass es nicht geht');
  });

  testWidgets('ZWEIMAL SCHNELL AUF "ERNEUT SENDEN" IST KEIN FEHLER', (tester) async {
    await bisZumPartner(tester, st, kern);
    kern.verlauf.add(kern.baue('blieb liegen',
        id: 'g', eigene: true, status: MessageStatus.failed));
    await oeffnePartner(tester);
    final ort = tester.getCenter(find.byKey(const ValueKey('gescheitert-g')));
    // Ohne ein Bild dazwischen: die Zeile steht beim zweiten Tipp noch da.
    await tester.tapAt(ort);
    await tester.tapAt(ort);
    await warte(tester);
    expect(kern.nochmal, ['g', 'g'], reason: 'Vorbedingung: beide Tipps trafen');
    expect(st.letzterFehler, isNull,
        reason: '"Schick es bitte neu" braechte sie doppelt zum Empfaenger');
  });

  testWidgets('"FUER MICH LOESCHEN" FRAGT NACH, UND EINE GEPLANTE SAGT, WAS PASSIERT',
      (tester) async {
    await bisZumPartner(tester, st, kern);
    kern.verlauf.add(Message(
        id: 'p',
        chatId: kern.partner!,
        senderId: 'ich',
        text: 'spaeter',
        isMine: true,
        timestamp: DateTime.now().toUtc().add(const Duration(hours: 2)),
        geplantFuer: DateTime.now().toUtc().add(const Duration(hours: 2)),
        status: MessageStatus.sending));
    kern.verlauf.add(kern.baue('sofort', id: 's', eigene: true));
    await oeffnePartner(tester);

    await tester.longPress(find.text('sofort'));
    await warte(tester);
    expect(find.text('Delete for everyone'), findsOneWidget);
    await tester.tap(find.text('Delete for me'));
    await warte(tester);
    expect(find.byKey(const ValueKey('fuer-mich-frage')), findsOneWidget);
    expect(kern.geloescht, isEmpty);
    await tester.tap(find.text('Cancel'));
    await warte(tester);
    expect(kern.geloescht, isEmpty);

    await tester.longPress(find.text('spaeter'));
    await warte(tester);
    expect(find.text('Edit'), findsOneWidget);
    // Bei der Gegenseite liegt noch nichts, das man dort loeschen koennte.
    expect(find.text('Delete for everyone'), findsNothing);
    await tester.tap(find.text('Delete and do not send'));
    await warte(tester);
    expect(find.textContaining('will not be sent'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('fuer-mich-ja')));
    await warte(tester);
    expect(kern.geloescht, ['p']);
  });

  testWidgets('ZURUECKGENOMMEN, BEVOR SIE HINAUSGING: KEINE EWIGE UHR', (tester) async {
    await bisZumPartner(tester, st, kern);
    kern.verlauf.add(kern
        .baue('', id: 'w', eigene: true, status: MessageStatus.sending)
        .copyWith(widerrufen: true));
    await oeffnePartner(tester);
    expect(find.descendant(of: liste, matching: find.text('◷')), findsNothing);
  });

  testWidgets('WAS VERGESSEN WERDEN SOLL, IST GANZ WEG', (tester) async {
    await bisZumPartner(tester, st, kern);
    kern.fuelle(120);
    kern.verlauf.add(kern.baue('Antwort', antwortAuf: 'z4'));
    await oeffnePartner(tester);
    final m = kern.verlauf.last;
    expect(st.bezugVon(m), isNotNull);
    st.vergissVerlauf(kern.partner!);
    expect(st.bezugVon(m), isNull,
        reason: 'der Text der alten Nachricht blieb im Speicher');
    expect(st.hatAeltere(kern.partner!), isFalse);
  });

  group('ES LAEUFT NICHTS UEBER', () {
    for (final groesse in const [Size(360, 640), Size(411, 891), Size(1280, 800)]) {
      for (final schrift in const [1.0, 1.5, 2.0]) {
        testWidgets(
            '${groesse.width.toInt()}x${groesse.height.toInt()}, Schrift $schrift',
            (tester) async {
          await bisZumPartner(tester, st, kern);
          stelleGroesse(tester, groesse, schrift: schrift);
          final jetzt = DateTime.now();
          kern.fuelle(60, um: (i) => jetzt.subtract(Duration(days: 60 - i)));
          await oeffnePartner(tester);
          for (final sprache in const ['en', 'de']) {
            await st.setzeEinstellungen(st.einstellungen.copyWith(sprache: sprache));
            await warte(tester);
            // Ein Tag mit langem Namen, die Linie und der Knopf mit Zahl.
            st.neuAb[kern.partner!] = 'z20';
            ort(tester).jumpTo(1500);
            await tester.pump();
            for (var i = 0; i < 120; i++) {
              kern.empfange(kern.baue('neu $sprache $i'));
            }
            await warte(tester);
            expect(
                tester.widget<Text>(find.byKey(const ValueKey('nach-unten-zahl'))).data, '99+',
                reason: '${ort(tester)}');
            ort(tester).jumpTo(ort(tester).minScrollExtent);
            await warte(tester);
          }
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
