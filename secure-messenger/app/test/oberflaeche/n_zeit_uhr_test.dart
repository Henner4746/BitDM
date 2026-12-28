// n_zeit_uhr_test.dart — die Uhr an verschwindenden Nachrichten (t05, Fund 6),
// die Frist in den Notizen (Fund 7) und das Zurueckkommen in die App (Fund 15).

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/oberflaeche/home.dart' show Restzeituhr, restzeit;
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter_test/flutter_test.dart';

import '../support/verlauf_hilfe.dart';
import '../support/zeichen_finder.dart';

/// Zaehlt mit, wie oft aufgeraeumt wurde.
class _Zaehlkern extends VerlaufKern {
  int aufgeraeumt = 0;

  @override
  Future<int> purgeExpiredMessages() {
    aufgeraeumt++;
    return super.purgeExpiredMessages();
  }
}

void main() {
  late _Zaehlkern kern;
  late AppState st;

  setUp(() {
    meldeFensterkanal();
    kern = _Zaehlkern();
    st = AppState(kern)..funk = FunkAttrappe();
  });
  tearDown(() {
    raeumeFensterkanal();
    st.dispose();
  });

  Message mit(String id, Duration rest,
      {bool eigene = false,
      MessageStatus status = MessageStatus.delivered,
      int? frist,
      bool naehe = false,
      DateTime? geplant}) {
    final jetzt = DateTime.now().toUtc();
    return Message(
        id: id,
        chatId: kern.partner!,
        senderId: eigene ? 'ich' : kern.partner!,
        text: 'Text $id',
        isMine: eigene,
        timestamp: geplant ?? jetzt,
        geplantFuer: geplant,
        status: status,
        ueberNaehe: naehe,
        fristSekunden: frist,
        verfaelltAm: jetzt.add(rest));
  }

  test('DIE RESTZEIT IN EINER EINHEIT, und wann sie sich aendert', () {
    String s(Duration d) => '${restzeit(d).n} ${restzeit(d).art}';
    expect(s(const Duration(days: 7) - const Duration(seconds: 2)), '7 tage');
    expect(s(const Duration(hours: 24) - const Duration(seconds: 2)), '24 stunden');
    expect(s(const Duration(hours: 1) - const Duration(seconds: 2)), '1 stunden');
    expect(s(const Duration(minutes: 59)), '59 minuten');
    expect(s(const Duration(seconds: 61)), '2 minuten');
    expect(s(const Duration(seconds: 60)), '0 gleich');
    expect(s(const Duration(seconds: -5)), '0 gleich');
    expect(restzeit(const Duration(seconds: 5)).bis, isNull);
    // Der Wecker trifft genau den Wechsel.
    for (final d in [
      const Duration(days: 3, hours: 5),
      const Duration(hours: 5, minutes: 20),
      const Duration(minutes: 12, seconds: 7),
    ]) {
      final r = restzeit(d);
      expect(restzeit(d - r.bis! + const Duration(seconds: 1)).n, r.n);
      expect(restzeit(d - r.bis! - const Duration(seconds: 1)), isNot(r.n));
      expect(s(d - r.bis!), isNot(s(d)));
    }
  });

  test('BEIM SENDEN BEGINNT DIE FRIST, danach nie wieder', () {
    kern.partner = 'x';
    final m = mit('a', const Duration(seconds: -9),
        eigene: true, status: MessageStatus.sending, frist: 3600);
    final jetzt = DateTime.now().toUtc();
    expect(m.abgelaufen(jetzt), isFalse, reason: 'ungesendet verfaellt nicht');
    expect(m.copyWith(status: MessageStatus.failed).abgelaufen(jetzt), isFalse);
    final ab = m.mitStatus(MessageStatus.sent);
    expect(ab.verfaelltAm!.difference(jetzt).inSeconds, closeTo(3600, 5));
    expect(ab.mitStatus(MessageStatus.read).verfaelltAm, ab.verfaelltAm);
    expect(mit('b', const Duration(seconds: -9)).abgelaufen(jetzt), isTrue);
  });

  Finder uhr(String id) => find.byKey(ValueKey('restzeit-$id'));
  Finder inUhr(String id, String text) =>
      find.descendant(of: uhr(id), matching: find.text(text));

  testWidgets('BEIDE SEITEN SEHEN DIE UHR; ungesendet steht die ganze Frist da', (tester) async {
    stelleGroesse(tester, const Size(411, 891));
    await bisZumPartner(tester, st, kern);
    await st.setzeEinstellungen(st.einstellungen.copyWith(sprache: 'de'));
    kern.verlauf.addAll([
      mit('fremd', const Duration(hours: 5, minutes: 30)),
      mit('mein', const Duration(minutes: 11, seconds: 50), eigene: true, frist: 3600),
      mit('wartet', const Duration(minutes: 2),
          eigene: true, status: MessageStatus.sending, frist: 604800),
      mit('tage', const Duration(days: 3, hours: 2)),
      kern.baue('bleibt', id: 'ohne'),
    ]);
    await oeffnePartner(tester);
    expect(inUhr('fremd', '5 Std.'), findsOneWidget);
    expect(inUhr('mein', '12 Min.'), findsOneWidget);
    expect(inUhr('wartet', '7 Tage'), findsOneWidget);
    expect(uhr('ohne'), findsNothing);
    final griff = tester.ensureSemantics();
    expect(find.bySemanticsLabel(RegExp('Verschwindet in 5 Std.')), findsWidgets);
    expect(find.bySemanticsLabel(RegExp('Verschwindet 7 Tage nach dem Senden')), findsWidgets);
    expect(find.bySemanticsLabel(RegExp('Verschwindet in 3 Tagen')), findsWidgets);
    griff.dispose();
    await warte(tester, 2400);
  });

  for (final (groesse, schrift, sprache) in [
    (const Size(360, 640), 1.0, 'de'),
    (const Size(360, 640), 2.0, 'de'),
    (const Size(411, 891), 1.5, 'en'),
    (const Size(1280, 800), 1.0, 'en'),
  ]) {
    testWidgets('OHNE UEBERLAUF: $groesse, Schrift $schrift, $sprache', (tester) async {
      stelleGroesse(tester, groesse);
      await bisZumPartner(tester, st, kern);
      await st.setzeEinstellungen(st.einstellungen.copyWith(sprache: sprache));
      kern.verlauf.addAll([
        mit('a', const Duration(days: 6), naehe: true).copyWith(
            bearbeitet: true, sternAm: DateTime.now()),
        mit('b', const Duration(days: 6),
            eigene: true, naehe: true, status: MessageStatus.read)
            .copyWith(bearbeitet: true, sternAm: DateTime.now()),
        mit('c', const Duration(days: 6),
            eigene: true,
            status: MessageStatus.sending,
            frist: 604800,
            geplant: DateTime.now().toUtc().add(const Duration(days: 40))),
      ]);
      await oeffnePartner(tester);
      stelleGroesse(tester, groesse, schrift: schrift);
      await warte(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(Restzeituhr), findsWidgets);
      await warte(tester, 2400);
    });
  }

  testWidgets('NACH DEM ZURUECKKOMMEN steht Abgelaufenes nicht noch einmal da', (tester) async {
    stelleGroesse(tester, const Size(411, 891));
    await bisZumPartner(tester, st, kern);
    kern.verlauf.addAll([
      kern.baue('bleibt', id: 'bleibt'),
      mit('weg', const Duration(seconds: -5)),
      mit('ungesendet', const Duration(seconds: -5),
          eigene: true, status: MessageStatus.sending, frist: 60),
    ]);
    await oeffnePartner(tester);
    st.sterne = [kern.verlauf[1]];
    st.vordergrund(false);
    st.vordergrund(true);
    // SOFORT, ohne ein await dazwischen: das naechste Bild kommt sonst zuerst.
    expect(st.verlaufVon(kern.partner!).map((m) => m.id), ['bleibt', 'ungesendet']);
    expect(st.sterne, isEmpty);
    await warte(tester, 2400);
  });

  testWidgets('HAT DER RECHNER GESCHLAFEN, wird gleich danach aufgeraeumt', (tester) async {
    stelleGroesse(tester, const Size(411, 891));
    await bisZumPartner(tester, st, kern);
    final faellig = DateTime.now().add(const Duration(seconds: 1));
    st.verfallsQuelle = () => faellig;
    // Irgendeine Nachricht stellt den Wecker.
    await st.senden(kern.partner!, 'eins');
    final vorher = kern.aufgeraeumt;
    // SCHLAFEN heisst: die Uhr geht weiter, die Zeitgeber nicht. Genau das ist
    // hier echtes Warten ohne pump.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 4300)));
    await st.senden(kern.partner!, 'zwei');
    await tester.pump(const Duration(milliseconds: 1050));
    expect(kern.aufgeraeumt, greaterThan(vorher),
        reason: 'der Wecker sitzt die ganze alte Wartezeit noch einmal ab');
    st.verfallsQuelle = () => null;
    await warte(tester, 2400);
  });

  testWidgets('NOTIZEN: die Vorgabe gilt dort nicht, die Uhr ist trotzdem da', (tester) async {
    stelleGroesse(tester, const Size(411, 891));
    await bisZumPartner(tester, st, kern);
    await st.setzeEinstellungen(
        st.einstellungen.copyWith(messageLifetime: const Duration(hours: 24)));
    final cid = await st.notizenOeffnen();
    expect(st.fristFuer(kern.partner!), const Duration(hours: 24));
    expect(st.fristFuer(cid), isNull);
    await warte(tester);
    await tester.tap(zeileMit('Note to self').hitTestable().first, warnIfMissed: false);
    await warte(tester, 600);
    expect(find.text(inMaterial ? 'Only for you' : 'ONLY FOR YOU'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('frist-knopf')));
    await warte(tester, 600);
    expect(find.byKey(const ValueKey('frist-std')), findsNothing,
        reason: 'eine Vorgabe, die hier nicht gilt, steht nicht zur Wahl');
    await tester.tap(find.byKey(const ValueKey('frist-1h')));
    await warte(tester, 600);
    expect(st.fristFuer(cid), const Duration(hours: 1));
    await warte(tester, 2400);
  });
}
