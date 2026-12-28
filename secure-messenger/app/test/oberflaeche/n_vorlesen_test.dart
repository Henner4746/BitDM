// n_vorlesen_test.dart — was TalkBack hoert (Nachttest t12 vom 22.12.2026,
// Funde 1, 2, 4 und 8, dazu k1 Fund 6 und Idee 6).
//
// Geprueft wird der Vorlesebaum selbst, nicht der Widget-Baum: was nicht im
// Vorlesebaum steht, ist fuer TalkBack nicht da, und was drinsteht, wird
// vorgelesen, auch wenn ein Blatt darueberliegt.

import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/models.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/einst.dart';
import '../support/echte_schriften.dart';
import '../support/n_dialoge_hilfe.dart';
import '../support/zeichen_finder.dart';

const _telefon = Size(411, 891);

/// Alle Knoten in der Reihenfolge des Baums.
List<SemanticsNode> knoten(WidgetTester tester) {
  final aus = <SemanticsNode>[];
  void geh(SemanticsNode n) {
    aus.add(n);
    n.visitChildren((k) {
      geh(k);
      return true;
    });
  }

  geh(tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!);
  return aus;
}

String _satz(SemanticsNode n) =>
    n.getSemanticsData().label.replaceAll('\n', ', ');

/// Was vorgelesen wird, je Halt ein Satz.
List<String> ansagen(WidgetTester tester) =>
    [for (final n in knoten(tester)) if (_satz(n).isNotEmpty) _satz(n)];

/// Der eine Halt, der genau so heisst oder zu [name] passt.
SemanticsNode halt(WidgetTester tester, Pattern name) {
  final da = knoten(tester).where((n) {
    final s = _satz(n);
    return name is String ? s == name : name.allMatches(s).isNotEmpty;
  }).toList();
  expect(da, hasLength(1), reason: '"$name" in ${ansagen(tester)}');
  return da.single;
}

/// Ohne den Entschluesselungs-Effekt: der rechnet mit der echten Uhr und ist im
/// Test nie fertig.
Future<void> ohneEffekt(WidgetTester tester, AppState st) => tester.runAsync(
    () => st.setzeEinstellungen(st.einstellungen.copyWith(entschluesseln: false)));

/// Tippt so an, wie es TalkBack beim Doppeltippen tut.
Future<void> doppeltippen(WidgetTester tester, SemanticsNode k) async {
  k.owner!.performAction(k.id, SemanticsAction.tap);
  await warte(tester);
}

void aufDemTelefon(String name, Future<void> Function(WidgetTester) koerper) =>
    aufPlattform(name, koerper, plattform: TargetPlatform.android);

FakeMessengerCore kernVon(AppState st) => st.core as FakeMessengerCore;

Message post(String cid, String text,
        {String id = 'neu1', String? von, bool meine = false,
        MessageStatus status = MessageStatus.delivered,
        MessageKind art = MessageKind.text, String? antwortAuf}) =>
    Message(
        id: id, chatId: cid, senderId: von ?? cid, text: text, isMine: meine,
        kind: art, timestamp: DateTime.now(), status: status, antwortAuf: antwortAuf);

List<int> _u32(int n) => (ByteData(4)..setUint32(0, n)).buffer.asUint8List();

Future<void> reiter(WidgetTester tester, String name) async {
  await tester.tap(find.text(name).last);
  await warte(tester);
}

void main() {
  setUpAll(ladeEchteSchriften);

  // ── Fund 1: Was ein Blatt verdeckt ────────────────────────────────────────

  aufDemTelefon('CHAT-INFOS: DER VERDECKTE CHAT WIRD NICHT VORGELESEN', (tester) async {
    await starteApp(tester, groesse: _telefon);
    await oeffneDemoChat(tester);
    expect(ansagen(tester).where((s) => s.contains('Yes, everything arrived.')), isNotEmpty);

    await doppeltippen(tester, halt(tester, 'Chat info'));
    final da = ansagen(tester);
    expect(da.where((s) => s.contains('Yes, everything arrived.')), isEmpty,
        reason: 'der verdeckte Verlauf wird noch vorgelesen: $da');
    expect(da, isNot(contains('Send')));
    expect(da, isNot(contains('Back')));
    // Der Bereich heisst wie der Knopf, der ihn oeffnet, und sagt sich an.
    expect(halt(tester, 'Chat info'),
        isSemantics(scopesRoute: true, namesRoute: true));
    // Die Pruefnummer am Stueck, nicht zwoelf Halte.
    expect(da.where((s) => RegExp(r'^\d{5}(, \d{5}){11}$').hasMatch(s)), hasLength(1));

    // Zu ist zu: danach ist der Chat wieder da.
    await tester.ensureVisible(find.text('CLOSE'));
    await warte(tester);
    await doppeltippen(tester, halt(tester, 'Close'));
    expect(ansagen(tester).where((s) => s.contains('Yes, everything arrived.')), isNotEmpty);
  });

  aufDemTelefon('ALLES LOESCHEN: ERST DIE WARNUNG, NICHTS VON DAHINTER', (tester) async {
    await starteApp(tester, groesse: _telefon);
    await reiter(tester, 'SETTINGS');
    await tester.ensureVisible(textMit('Panic mode'));
    await warte(tester);
    final davor = ansagen(tester).toSet();
    await tester.tap(textMit('Panic mode'));
    await warte(tester);

    final da = ansagen(tester);
    expect(da.first, 'Delete everything?');
    expect(da[1], 'Delete everything?', reason: 'Ueberschrift');
    expect(da[2], startsWith('Identity, contacts and messages'));
    expect(da.skip(3), ['Cancel', 'Delete'],
        reason: 'hinter der Warnung wird noch vorgelesen');
    expect(davor.length, greaterThan(5), reason: 'sonst prueft das hier nichts');

    await doppeltippen(tester, halt(tester, 'Cancel'));
    expect(ansagen(tester), contains('Settings'));
  });

  aufDemTelefon('APP-PASSWORT: NUR DAS BLATT', (tester) async {
    await starteApp(tester, groesse: _telefon);
    await reiter(tester, 'SETTINGS');
    await oeffneGruppe(tester, 'sperre');
    await tester.ensureVisible(textMit('App password').first);
    await warte(tester);
    await tester.tap(textMit('App password').first);
    await warte(tester);
    final da = ansagen(tester);
    expect(da.first, 'Set an app password');
    expect(da, isNot(contains('My ID')), reason: 'die Reiter liegen darunter');
    expect(da.where((s) => s.startsWith('Biometrics')), isEmpty);
  });

  aufDemTelefon('GESPERRT: NUR DIE SPERRE', (tester) async {
    // Hier liegt nichts dahinter: der Bildschirm wird ersetzt. Das soll so
    // bleiben.
    final st = await starteApp(tester, groesse: _telefon);
    await oeffneDemoChat(tester);
    st.gesperrt = true;
    await tester.runAsync(() => st.setzeEinstellungen(st.einstellungen));
    await warte(tester);
    final da = ansagen(tester);
    expect(da.where((s) => s.contains('everything arrived') || s.startsWith('Chats')),
        isEmpty, reason: '$da');
  });

  // ── Fund 2: Kopf der Chatliste ────────────────────────────────────────────

  aufDemTelefon('CHATLISTE: UEBERSCHRIFT, STAND UND SUCHE SIND DREI HALTE', (tester) async {
    await starteApp(tester, groesse: _telefon);
    expect(ansagen(tester).take(4),
        ['Chats', 'connected', 'Add contact', 'Search chats and messages']);
    expect(halt(tester, 'Chats'), isSemantics(isHeader: true, isTextField: false));
    final feld = halt(tester, 'Search chats and messages');
    expect(feld, isSemantics(isTextField: true, hasTapAction: true));
    // So gross wie das Feld, nicht wie der Bildschirm.
    expect(feld.rect.height, lessThan(60));
    // Kein Halt, der die ganze Seite einsammelt.
    for (final n in knoten(tester)) {
      if (_satz(n).isEmpty) continue;
      expect(n.rect.height, lessThan(400), reason: _satz(n));
    }
  });

  aufPlattform('AM RECHNER GENAUSO', (tester) async {
    await starteApp(tester);
    await oeffneDemoChat(tester);
    expect(halt(tester, 'Chats'), isSemantics(isHeader: true));
    expect(halt(tester, 'connected'), isNotNull);
    expect(halt(tester, 'Search chats and messages'), isSemantics(isTextField: true));
    for (final n in knoten(tester)) {
      if (_satz(n).isEmpty) continue;
      expect(n.rect.height, lessThan(700), reason: _satz(n));
    }
  });

  aufPlattform('AM RECHNER VERDECKT EIN BLATT AUCH DIE LISTE DANEBEN', (tester) async {
    await starteApp(tester);
    await oeffneDemoChat(tester);
    await doppeltippen(tester, halt(tester, 'Chat info'));
    final da = ansagen(tester);
    for (final weg in ['Chats', 'My ID', 'New group', 'Send']) {
      expect(da, isNot(contains(weg)));
    }
    expect(da, contains('Close'));
  });

  aufDemTelefon('EINE ANFRAGE IST KEIN TEXTFELD', (tester) async {
    await starteApp(tester, groesse: _telefon);
    await warte(tester, 3000);
    final karte = halt(tester, RegExp('Wants to start an encrypted chat'));
    expect(karte, isSemantics(isTextField: false));
    expect(halt(tester, 'Accept'), isSemantics(isButton: true, hasTapAction: true));
  });

  aufDemTelefon('EINSTELLUNGEN UND MEINE ID HABEN UEBERSCHRIFTEN', (tester) async {
    await starteApp(tester, groesse: _telefon, sprache: 'de');
    await reiter(tester, 'EINSTELLUNGEN');
    expect(
        [for (final n in knoten(tester)) if (n.getSemanticsData().flagsCollection.isHeader) _satz(n)],
        allOf(contains('Einstellungen'), hasLength(greaterThan(3))));
    await reiter(tester, 'MEINE ID');
    expect(
        [for (final n in knoten(tester)) if (n.getSemanticsData().flagsCollection.isHeader) _satz(n)],
        contains('Meine ID'));
  });

  // ── Fund 4: Eine Nachricht ────────────────────────────────────────────────

  aufDemTelefon('EINE NACHRICHT SAGT WER, WAS, WANN, WIE WEIT', (tester) async {
    final st = await starteApp(tester, groesse: _telefon);
    final cid = demoId(st, demoEins);
    await oeffneDemoChat(tester);
    final eigene = halt(tester, RegExp('Yes, everything arrived'));
    expect(_satz(eigene), matches(r'^You, Yes, everything arrived\., \d\d:\d\d, Read$'));
    expect(eigene, isSemantics(hasLongPressAction: true, onLongPressHint: 'open the menu'));

    kernVon(st).simuliereNachricht(post(cid, 'Schau *hier*'));
    await warte(tester, 3000);
    expect(ansagen(tester).where((s) => RegExp(r'^The other person, Schau hier, \d\d:\d\d$').hasMatch(s)),
        hasLength(1), reason: '${ansagen(tester)}');

    // Mit eigenem Namen steht der da.
    await tester.runAsync(() => st.setzeSpitzname(cid, 'Oma Erika'));
    await warte(tester, 3000);
    expect(_satz(halt(tester, RegExp(r', Schau hier, '))), startsWith('Oma Erika, Schau'));
  });

  aufDemTelefon('NICHT GESENDET: DAS STEHT AN DER NACHRICHT, DER WEG DARUNTER', (tester) async {
    final st = await starteApp(tester, groesse: _telefon, sprache: 'de');
    final cid = demoId(st, demoEins);
    kernVon(st).simuliereNachricht(post(cid, 'Klappt nicht',
        von: st.meineAdresse, meine: true, status: MessageStatus.failed));
    await oeffneDemoChat(tester);
    expect(_satz(halt(tester, RegExp('Klappt nicht'))),
        matches(r'^Du, Klappt nicht, \d\d:\d\d, Nicht angekommen$'));
    expect(halt(tester, 'Nicht gesendet. Erneut senden'),
        isSemantics(isButton: true, hasTapAction: true));
  });

  aufDemTelefon('EIN LINK BLEIBT EIN HALT, DER SATZ BLEIBT GANZ', (tester) async {
    final st = await starteApp(tester, groesse: _telefon);
    final cid = demoId(st, demoEins);
    await ohneEffekt(tester, st);
    await oeffneDemoChat(tester);
    kernVon(st).simuliereNachricht(post(cid, 'Siehe https://bitdm.net und mehr'));
    await warte(tester, 3000);
    expect(ansagen(tester).where((s) => s.startsWith('The other person, Siehe https://bitdm.net und mehr, ')),
        hasLength(1), reason: '${ansagen(tester)}');
    final link = halt(tester, 'https://bitdm.net');
    expect(link, isSemantics(isLink: true, hasTapAction: true));
    await doppeltippen(tester, link);
    expect(find.byType(AlertDialog), findsOneWidget, reason: 'die Rueckfrage vor dem Oeffnen');
  });

  aufDemTelefon('EIN SPOILER WIRD NICHT VERRATEN', (tester) async {
    final st = await starteApp(tester, groesse: _telefon);
    final cid = demoId(st, demoEins);
    await ohneEffekt(tester, st);
    await oeffneDemoChat(tester);
    kernVon(st).simuliereNachricht(post(cid, 'Es war ||der Gaertner https://a.de||'));
    await warte(tester, 3000);
    expect(ansagen(tester).where((s) => s.contains('Gaertner') || s.contains('a.de')), isEmpty,
        reason: '${ansagen(tester)}');
  });

  aufDemTelefon('DOPPELT TIPPEN TUT ETWAS ODER WIRD NICHT ANGEBOTEN', (tester) async {
    final st = await starteApp(tester, groesse: _telefon);
    final cid = demoId(st, demoEins);
    await ohneEffekt(tester, st);
    await oeffneDemoChat(tester);
    expect(halt(tester, RegExp('Yes, everything arrived')), isSemantics(hasTapAction: false));

    // Ein Spoiler gehoert zum Satz, und doppelt tippen deckt ihn auf.
    kernVon(st).simuliereNachricht(post(cid, 'Es war ||der Gaertner|| glaub ich'));
    await warte(tester, 3000);
    final zu = halt(tester, RegExp('^The other person, Es war .* glaub ich, '));
    expect(zu, isSemantics(hasTapAction: true, hasLongPressAction: true));
    await doppeltippen(tester, zu);
    expect(halt(tester, RegExp('^The other person, Es war der Gaertner glaub ich, ')),
        isSemantics(hasTapAction: false));

    // Der lange Druck oeffnet das Menue.
    final eigene = halt(tester, RegExp('Yes, everything arrived'));
    eigene.owner!.performAction(eigene.id, SemanticsAction.longPress);
    await warte(tester);
    expect(find.byType(BottomSheet), findsOneWidget);
  });

  aufDemTelefon('NIE ABGEHOLT STEHT NUR EINMAL DA', (tester) async {
    final st = await starteApp(tester, groesse: _telefon, sprache: 'de');
    final cid = demoId(st, demoEins);
    kernVon(st).simuliereNachricht(Message(
        id: 'alt', chatId: cid, senderId: st.meineAdresse, isMine: true,
        text: 'Huhu', timestamp: DateTime.now(),
        beimRelaySeit: DateTime.now().subtract(const Duration(days: 20))));
    await oeffneDemoChat(tester);
    expect(_satz(halt(tester, RegExp('Huhu'))),
        matches(r'^Du, Huhu, \d\d:\d\d, Nicht angekommen$'));
    expect(find.text('Nicht angekommen'), findsOneWidget, reason: 'zu sehen bleibt es');
  });

  aufDemTelefon('EINE REAKTION IST EIN KLEINER HALT NACH DER NACHRICHT', (tester) async {
    final st = await starteApp(tester, groesse: _telefon);
    final cid = demoId(st, demoEins);
    await tester.runAsync(() => st.legeGruppeAn('Wanderung', [cid]));
    final gid = st.gruppen.single.id;
    for (final (chat, wo, ansage) in [
      (cid, demoEins, '👍 1'),
      (gid, 'Wanderung', RegExp('^👍, 1')),
    ]) {
      // Die erste des Tages: darueber steht "Today".
      final nr = 'r-$wo';
      kernVon(st).simuliereNachricht(post(chat, 'Prima', id: nr, von: cid));
      kernVon(st).simuliereReaktion(chat, nr, st.meineAdresse, '👍');
      await warte(tester);
      await oeffneDemoChat(tester, wo);
      final reaktion = halt(tester, ansage);
      expect(reaktion, isSemantics(isButton: true, isHeader: false, hasTapAction: true));
      expect(reaktion.rect.height, lessThan(40), reason: wo);
      for (SemanticsNode? n = halt(tester, RegExp(', Prima, ')).parent; n != null; n = n.parent) {
        expect(_satz(n), isEmpty, reason: 'die Nachricht steckt in "${_satz(n)}"');
      }
      expect(halt(tester, 'Today').rect.height, lessThan(40));
      // In der Reihenfolge, in der man hindurchwischt.
      final folge = [
        for (final n in tester.semantics.simulatedAccessibilityTraversal()) _satz(n)
      ];
      final satz = folge.indexWhere((s) => s.contains(', Prima, '));
      expect(folge.indexOf('Today'), inExclusiveRange(-1, satz), reason: '$folge');
      expect(folge[satz + 1], _satz(reaktion), reason: '$folge');
      await doppeltippen(tester, halt(tester, 'Back'));
    }
  });

  for (final (plattform, eigenerSpieler) in [
    (TargetPlatform.android, true),
    (TargetPlatform.windows, false),
  ]) {
    aufPlattform('SPRACHNACHRICHT: DIE LAENGE KLINGT NICHT WIE EINE UHRZEIT', (tester) async {
      final st = await starteApp(tester, sprache: 'de');
      st.spracheMoeglich = eigenerSpieler;
      final cid = demoId(st, demoEins);
      await oeffneDemoChat(tester);
      final tmp = Directory.systemTemp.createTempSync('bitdm_vorlesen');
      addTearDown(() => tmp.deleteSync(recursive: true));
      List<int> atom(String art, List<int> inhalt) =>
          [..._u32(inhalt.length + 8), ...art.codeUnits, ...inhalt];
      final datei = File('${tmp.path}/ton.m4a')
        ..writeAsBytesSync(atom('moov', atom('mvhd', [
          ..._u32(0), ..._u32(0), ..._u32(0), ..._u32(1000), ..._u32(67250),
          ...List.filled(80, 0),
        ])));
      const name = 'Sprachnachricht-20261222-011500.m4a';
      kernVon(st).simuliereAnhang(
          post(cid, name, art: MessageKind.anhang),
          AnhangEintrag(
              messageId: 'neu1', chatId: cid, senderId: cid, name: name,
              groesse: datei.lengthSync(), zustand: AnhangZustand.da, pfad: datei.path));
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
        await warte(tester);
      }
      expect(find.textContaining('1:07'), findsOneWidget, reason: 'zu sehen');
      expect(_satz(halt(tester, RegExp('^Gegenüber, Sprachnachricht'))),
          allOf(contains(', 1 Min. 7 Sek.'), isNot(contains('1:07'))));
    }, plattform: plattform);
  }

  aufDemTelefon('ANTWORT: DAS ZITAT IST EIN EIGENER KNOPF', (tester) async {
    final st = await starteApp(tester, groesse: _telefon);
    final cid = demoId(st, demoEins);
    await oeffneDemoChat(tester);
    final bezug = st.verlaufVon(cid).last.id;
    kernVon(st).simuliereNachricht(post(cid, 'Prima', antwortAuf: bezug));
    await warte(tester, 3000);
    expect(halt(tester, 'Reply to, Yes, everything arrived.'),
        isSemantics(isButton: true, hasTapAction: true));
    expect(_satz(halt(tester, RegExp(', Prima, '))),
        isNot(contains('everything arrived')), reason: 'doppelt');
  });

  aufDemTelefon('ANHANG UND SPRACHNACHRICHT SIND SAETZE', (tester) async {
    final st = await starteApp(tester, groesse: _telefon, sprache: 'de');
    final cid = demoId(st, demoEins);
    await oeffneDemoChat(tester);
    for (final (id, name) in [('a1', 'rechnung.pdf'), ('a2', 'Sprachnachricht-20261222-011500.m4a')]) {
      kernVon(st).simuliereAnhang(
          post(cid, name, id: id, art: MessageKind.anhang),
          AnhangEintrag(
              messageId: id, chatId: cid, senderId: cid, name: name,
              groesse: 1200000, zustand: AnhangZustand.angekuendigt));
    }
    await warte(tester, 3000);
    // Ohne die Endung "PDF" davor.
    expect(ansagen(tester).where((s) => RegExp(r'^Gegenüber, Anhang: rechnung\.pdf, 1,2 MB, ').hasMatch(s)),
        hasLength(1), reason: '${ansagen(tester)}');
    expect(ansagen(tester).where((s) => RegExp(r'^Gegenüber, Sprachnachricht, 1,2 MB, ').hasMatch(s)),
        hasLength(1), reason: '${ansagen(tester)}');
    expect(ansagen(tester).where((s) => s == 'Datei holen'), hasLength(2));
  });

  aufDemTelefon('IN DER GRUPPE: DER NAME EINMAL, HAKEN SIND EIN KNOPF', (tester) async {
    final st = await starteApp(tester, groesse: _telefon);
    final cid = demoId(st, demoEins);
    await tester.runAsync(() async {
      await st.setzeSpitzname(cid, 'Oma Erika');
      await st.legeGruppeAn('Wanderung', [cid]);
    });
    final gid = st.gruppen.single.id;
    kernVon(st).simuliereGruppenpost(gid, cid, 'Um acht');
    kernVon(st).simuliereNachricht(
        post(gid, 'Gut', id: 'e1', von: st.meineAdresse, meine: true, status: MessageStatus.sent));
    await warte(tester);
    await oeffneDemoChat(tester, 'Wanderung');
    final fremd = halt(tester, RegExp('Um acht'));
    expect(_satz(fremd), matches(r'^Oma Erika, Um acht, \d\d:\d\d$'));
    expect(
        fremd.getSemanticsData().customSemanticsActionIds!
            .map((i) => CustomSemanticsAction.getAction(i)?.label),
        contains('Who is this?'));
    expect(_satz(halt(tester, RegExp(', Gut, '))), matches(r'^You, Gut, \d\d:\d\d, Sent$'));
    expect(halt(tester, 'Who has it'), isSemantics(isButton: true, hasTapAction: true));
  });

  // ── Fund 8: Kleinigkeiten ─────────────────────────────────────────────────

  aufDemTelefon('DIE REITER SIND KNOEPFE, EINER IST AUSGEWAEHLT', (tester) async {
    await starteApp(tester, groesse: _telefon);
    expect(halt(tester, 'Settings'),
        isSemantics(isButton: true, isSelected: false, hasTapAction: true));
    await doppeltippen(tester, halt(tester, 'My ID'));
    // Ueberschrift und Reiter heissen gleich.
    final ids = knoten(tester).where((n) => _satz(n) == 'My ID').toList();
    expect(ids, hasLength(2));
    expect(ids.last, isSemantics(isButton: true, isSelected: true));
    expect(halt(tester, 'QR code with my BitDM ID'), isSemantics(isImage: true));
  });

  aufDemTelefon('NEUE GRUPPE UND SENDEN SIND KNOEPFE, OHNE PLUS', (tester) async {
    await starteApp(tester, groesse: _telefon);
    for (final name in ['Note to self', 'New group', 'New distribution list']) {
      expect(halt(tester, name), isSemantics(isButton: true, hasTapAction: true), reason: name);
    }
    await oeffneDemoChat(tester);
    expect(halt(tester, 'Send'),
        isSemantics(isButton: true, hasTapAction: true, hasLongPressAction: true));
  });

  aufDemTelefon('KEIN MITTELPUNKT, KEINE BEISPIEL-ID', (tester) async {
    await starteApp(tester, groesse: _telefon);
    await tester.tap(zeichen('+'));
    await warte(tester);
    expect(halt(tester, 'BitDM ID'), isSemantics(isTextField: true, hasTapAction: true));
    final beispiel = beispielAdresse.replaceAll(RegExp('[^A-Za-z0-9]'), '').substring(0, 8);
    expect(ansagen(tester).where((s) =>
        s.replaceAll(RegExp('[^A-Za-z0-9]'), '').toLowerCase().contains(beispiel.toLowerCase())),
        isEmpty, reason: '${ansagen(tester)}');
    // Zu sehen ist sie weiter.
    expect(find.text(beispielAdresse), findsOneWidget);
    await doppeltippen(tester, halt(tester, 'Back'));
    await reiter(tester, 'SETTINGS');
    await oeffneGruppe(tester, 'sperre');
    await tester.ensureVisible(textMit('App password').first);
    await warte(tester);
    expect(ansagen(tester).where((s) => s.startsWith('·') || s == '·'), isEmpty,
        reason: '${ansagen(tester)}');
  });

  aufDemTelefon('EINE NEUE NACHRICHT IM OFFENEN CHAT WIRD EINMAL ANGESAGT', (tester) async {
    final st = await starteApp(tester, groesse: _telefon);
    final cid = demoId(st, demoEins);
    await oeffneDemoChat(tester);
    List<String> laut() => [
          for (final n in knoten(tester))
            if (n.getSemanticsData().flagsCollection.isLiveRegion) _satz(n)
        ];
    expect(laut(), isEmpty, reason: 'beim Oeffnen wird nichts angesagt');

    // Die eigene nicht.
    kernVon(st).simuliereNachricht(post(cid, 'Von mir', id: 'm1', von: st.meineAdresse, meine: true));
    await warte(tester);
    expect(laut(), isEmpty);

    kernVon(st).simuliereNachricht(post(cid, 'Bist du da?', id: 'f1'));
    await warte(tester);
    expect(laut(), ['The other person: Bist du da?']);
    // Und danach nicht noch einmal.
    await tester.pump(const Duration(seconds: 5));
    await warte(tester);
    expect(laut(), isEmpty);
    await tester.runAsync(() => st.setzeSpitzname(cid, 'Oma Erika'));
    await warte(tester);
    expect(laut(), isEmpty);
  });

  aufDemTelefon('WER WEITER OBEN LIEST, HOERT ES AM KNOPF NACH UNTEN', (tester) async {
    final st = await starteApp(tester, groesse: _telefon);
    final cid = demoId(st, demoEins);
    await ohneEffekt(tester, st);
    for (var i = 0; i < 30; i++) {
      kernVon(st).simuliereNachricht(post(cid, 'Zeile $i', id: 'z$i'));
    }
    await oeffneDemoChat(tester);
    await tester.drag(find.byKey(const ValueKey('verlaufsliste')), const Offset(0, 900));
    await warte(tester, 3000);
    List<String> laut() => [
          for (final n in knoten(tester))
            if (n.getSemanticsData().flagsCollection.isLiveRegion) _satz(n)
        ];
    expect(laut(), isEmpty, reason: 'Hochrollen allein sagt nichts');
    kernVon(st).simuliereNachricht(post(cid, 'Bist du da?', id: 'f1'));
    await warte(tester);
    expect(laut(), ['1 new message. Go to the newest']);
  });

  // ── k1 Fund 6: Zahl am Reiter CHATS ───────────────────────────────────────

  aufDemTelefon('DER REITER SAGT, DASS ES NEUES GIBT', (tester) async {
    final st = await starteApp(tester, groesse: _telefon);
    final eins = demoId(st, demoEins), zwei = demoId(st, demoZwei);
    final zahl = find.byKey(const ValueKey('reiter-zahl'));
    Text text() => tester.widget<Text>(find.descendant(of: zahl, matching: find.byType(Text)));

    // Der Entwurfskern bringt eine ungelesene Nachricht mit und gleich darauf
    // eine Anfrage.
    await reiter(tester, 'MY ID');
    await warte(tester, 3000);
    expect(st.offeneAnfragen, hasLength(1));
    expect(text().data, '2');
    expect(halt(tester, 'Chats, 2 new'), isSemantics(isButton: true, isSelected: false));
    final hoehe = tester.getSize(find.ancestor(of: zahl, matching: find.byType(Row)).last).height;

    // Je Chat eins, nicht je Nachricht.
    kernVon(st)
      ..simuliereNachricht(post(eins, 'a', id: 'a'))
      ..simuliereNachricht(post(zwei, 'b', id: 'b'))
      ..simuliereNachricht(post(zwei, 'c', id: 'c'));
    await warte(tester);
    expect(text().data, '3');

    // Eine Anfrage zaehlt dazu.
    kernVon(st).simuliereAnfrage('bitdmDEMOzoe5qp2m9x4tvb8hrsj3nc5wdy6zfmq2lx7wab');
    await warte(tester);
    expect(text().data, '4');

    // Ein stummer Chat nicht.
    await tester.runAsync(() => st.setzeOrdnung(zwei, stumm: true));
    await warte(tester);
    expect(text().data, '3');

    // Gelesen ist weg.
    await tester.runAsync(() => st.unterhaltungOeffnen(eins));
    await warte(tester);
    expect(text().data, '2');
    expect(tester.getSize(find.ancestor(of: zahl, matching: find.byType(Row)).last).height, hoehe);
  });

  for (final (groesse, plattform) in [
    (const Size(360, 640), TargetPlatform.android),
    (_telefon, TargetPlatform.android),
    (const Size(1280, 800), TargetPlatform.windows),
  ]) {
    for (final sprache in ['de', 'en']) {
      for (final faktor in [1.0, 1.5, 2.0]) {
        aufPlattform('DIE ZAHL SPRENGT NICHTS $groesse $sprache $faktor', (tester) async {
          final st = await starteApp(tester,
              groesse: groesse, sprache: sprache, systemSchrift: faktor);
          final zahl = find.byKey(const ValueKey('reiter-zahl'));
          final leiste = find.ancestor(of: zahl, matching: find.byType(Row)).last;
          final mit = tester.getSize(leiste).height;
          expect(tester.takeException(), isNull);
          for (var i = 0; i < 120; i++) {
            kernVon(st).simuliereAnfrage('bitdmDEMO$i');
          }
          await warte(tester);
          expect(find.text('99+'), findsOneWidget);
          expect(tester.getSize(leiste).height, mit);
          expect(tester.takeException(), isNull);
        }, plattform: plattform);
      }
    }
  }

  // ── Idee 6: Was sich antippen laesst, hat einen Namen ─────────────────────

  for (final sprache in ['de', 'en']) {
    aufDemTelefon('ALLES ANTIPPBARE HAT EINEN NAMEN $sprache', (tester) async {
      await starteApp(tester, groesse: _telefon, sprache: sprache);
      final id = sprache == 'de' ? 'MEINE ID' : 'MY ID';
      final ein = sprache == 'de' ? 'EINSTELLUNGEN' : 'SETTINGS';
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline), reason: 'Chatliste');
      await reiter(tester, id);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline), reason: 'Meine ID');
      await reiter(tester, ein);
      // Die Einstellungen sind viele Bildschirme lang; geprueft wird jeweils,
      // was zu sehen ist.
      for (var seite = 0; seite < 14; seite++) {
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline),
            reason: 'Einstellungen, Seite $seite');
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
        await warte(tester);
      }
      await reiter(tester, 'CHATS');
      await oeffneDemoChat(tester);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline), reason: 'Chat');
    });
  }

  aufDemTelefon('NEUE GRUPPE: wie viele gewaehlt sind und was fehlt, ist jedes fuer sich da',
      (tester) async {
    final griff = tester.ensureSemantics();
    await starteApp(tester, groesse: _telefon);
    final zeile = find.textContaining(textFuer('en', 'groupCreate'), findRichText: true);
    await tester.scrollUntilVisible(zeile, 200,
        scrollable: find
            .descendant(of: find.byType(ListView), matching: find.byType(Scrollable))
            .first);
    await tester.ensureVisible(zeile);
    await warte(tester);
    await tester.tap(zeile);
    await warte(tester);
    await tester.tap(find.byKey(const ValueKey('eingabe-tun')));
    await warte(tester);
    final fehler = find.descendant(
        of: find.byKey(const ValueKey('eingabe-fehler')), matching: find.byType(Text));
    for (final was in [find.byKey(const ValueKey('eingabe-stand')), fehler]) {
      expect(tester.getSemantics(was).label, tester.widget<Text>(was).data,
          reason: 'es ging im Namen des Fensters auf');
    }
    expect(tester.getSemantics(fehler), isSemantics(isLiveRegion: true));
    griff.dispose();
  });

  aufDemTelefon('AUCH AUF DER STARTSEITE', (tester) async {
    setzeGroesse(tester, _telefon);
    addTearDown(tester.view.reset);
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    addTearDown(() =>
        m.setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null));
    final st = AppState(FakeMessengerCore())..funk = NahfunkAttrappe();
    addTearDown(st.dispose);
    await tester.runAsync(st.boot);
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
    expect(halt(tester, 'Get started'), isSemantics(isButton: true));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  });
}
