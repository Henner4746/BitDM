// chatliste_reihenfolge_test.dart — die Chatliste sortiert nach der neuesten
// Nachricht, Kontakte und Gruppen gemischt (Paket "liste", 22.12.2026).
//
// ANLASS: bis dahin standen erst alle Gruppen, dann alle Kontakte, jeweils
// nach dem Tag des Hinzufuegens. Eine neue Nachricht schob nichts nach oben,
// und bei zwanzig Chats musste man suchen, wer geschrieben hat.

import 'dart:async';
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/chat_vorschau.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart' hide ConnectionState;
import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../support/einst.dart';
import '../support/woerter_probe_hilfe.dart';

class FunkAttrappe implements Nahfunk {
  @override
  Future<Funkzustand> zustand() async => const Funkzustand(
      zuAlt: false, vorhanden: true, an: true, rechte: true, jeWerbung: 20);
  @override
  dynamic noSuchMethod(Invocation i) =>
      throw UnsupportedError('${i.memberName} wird hier nicht gebraucht');
}

/// Ein Entwurfskern mit so vielen Kontakten, wie der Test braucht.
class ListenKern extends FakeMessengerCore {
  final dazu = <Contact>[];
  final neueste = <String, Message>{};
  final _an = StreamController<Message>.broadcast();
  int vorschauAbfragen = 0;

  @override
  Stream<Message> get incomingMessages => _an.stream;

  @override
  Future<List<Contact>> getContacts() async =>
      [...await super.getContacts(), ...dazu];

  @override
  Future<Map<String, ChatVorschau>> vorschauen() async {
    vorschauAbfragen++;
    return {
      ...await super.vorschauen(),
      for (final k in dazu) k.id: ChatVorschau(aktiv: k.addedAt),
      for (final m in neueste.values)
        m.chatId: ChatVorschau(nachricht: m, aktiv: m.timestamp),
    };
  }

  /// Als kaeme [text] gerade von [chat] an.
  void kommtAn(String chat, String text, {DateTime? am}) {
    final m = Message(
        id: 'an-${neueste.length}-$text', chatId: chat, senderId: chat,
        text: text, isMine: false, timestamp: am ?? DateTime.now().toUtc());
    neueste[chat] = m;
    _an.add(m);
  }
}

/// Eine gueltig aussehende Adresse, die sich vorne und hinten unterscheidet.
String adresse(int n) => 'W${n.toString().padLeft(3, '0').replaceAll('0', 'A').replaceAll('1', 'B')}'
    '${'QXYZ' * 6}$n'.padRight(32, 'M').substring(0, 32);

void main() {
  late ListenKern kern;
  late AppState st;

  // MIT DEN ECHTEN SCHRIFTEN. Die Testschrift baut jeden Buchstaben so breit
  // wie hoch; damit laeuft schon die Kopfzeile ueber, die auf dem Geraet passt.
  setUpAll(() async {
    for (final (familie, datei) in const [
      ('Doto', 'Doto.ttf'),
      ('Chivo Mono', 'ChivoMono.ttf'),
      ('BitDM Symbole', 'NotoSansSymbols2-BitDM.ttf'),
    ]) {
      final bytes = File('assets/fonts/$datei').readAsBytesSync();
      await (FontLoader(familie)
            ..addFont(Future.value(ByteData.sublistView(bytes))))
          .load();
    }
  });

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('bitdm/fenster'), (_) async => true);
    kern = ListenKern();
    st = AppState(kern)..funk = FunkAttrappe();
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

  /// Die Unterhaltungen von oben nach unten, wie sie auf dem Bildschirm stehen.
  List<String> zeilen(WidgetTester tester) {
    final gefunden = <(double, String)>[];
    for (final e in find
        .byWidgetPredicate((w) =>
            w is Builder &&
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('chat-'))
        .evaluate()) {
      final kasten = e.renderObject! as RenderBox;
      gefunden.add((
        kasten.localToGlobal(Offset.zero).dy,
        ((e.widget.key!) as ValueKey<String>).value.substring(5),
      ));
    }
    gefunden.sort((a, b) => a.$1.compareTo(b.$1));
    return [for (final (_, id) in gefunden) id];
  }

  testWidgets('EINE NEUE NACHRICHT SCHIEBT DEN CHAT NACH OBEN, AUCH UEBER EINE GRUPPE',
      (tester) async {
    await zurListe(tester);
    final a = st.aktiveKontakte[0].id, b = st.aktiveKontakte[1].id;
    final gruppe =
        (await tester.runAsync(() => st.legeGruppeAn('Wanderung', [a])))!;
    await warte(tester);
    expect(zeilen(tester).first, gruppe, reason: 'die neue Gruppe steht nicht oben');

    kern.kommtAn(b, 'Hallo aus dem Zug');
    await warte(tester);
    expect(zeilen(tester).first, b,
        reason: 'der Chat mit der neuesten Nachricht steht nicht oben');
    expect(find.text('Hallo aus dem Zug'), findsOneWidget);

    // Und was man selbst schreibt, zaehlt genauso.
    await tester.runAsync(() => st.senden(gruppe, 'Samstag um neun?'));
    await warte(tester);
    expect(zeilen(tester).first, gruppe);

    // Angeheftet bleibt oben, egal wer schreibt.
    await tester.runAsync(() => st.setzeOrdnung(a, angeheftet: true));
    kern.kommtAn(b, 'Noch etwas');
    await warte(tester);
    expect(zeilen(tester).take(2), [a, b]);
    await warte(tester, 2400);
  });

  testWidgets('NACH EINER SICHERUNG STEHT IN JEDER ZEILE DIE LETZTE NACHRICHT',
      (tester) async {
    await zurListe(tester);
    final b = st.aktiveKontakte[1].id;
    // Wie nach dem Einspielen: der Kern kennt die Nachricht, gemeldet hat sie
    // niemand. Bis Dezember 2026 stand dort "New contact".
    kern.neueste[b] = Message(
        id: 'alt', chatId: b, senderId: b, text: 'Aus der Sicherung',
        isMine: false, timestamp: DateTime.now().toUtc());
    await tester.runAsync(() => st.setzeOrdnung(b, stumm: true));
    await warte(tester);
    expect(find.text('Aus der Sicherung'), findsOneWidget);
  });

  testWidgets('DREIHUNDERT CHATS: EINE ABFRAGE, UND NUR SICHTBARE ZEILEN',
      (tester) async {
    await zurListe(tester);
    final vor = DateTime.now().toUtc().subtract(const Duration(days: 30));
    kern.dazu.addAll([
      for (var i = 0; i < 300; i++)
        Contact(id: adresse(i), addedAt: vor.add(Duration(minutes: i))),
    ]);
    kern.vorschauAbfragen = 0;
    await tester.runAsync(() => st.setzeOrdnung(st.aktiveKontakte[0].id, stumm: true));
    await warte(tester);
    expect(st.aktiveKontakte, hasLength(greaterThan(300)));
    expect(kern.vorschauAbfragen, 1, reason: 'eine Abfrage fuer alle, nicht je Chat');
    expect(zeilen(tester).length, lessThan(40),
        reason: 'die ganze Liste wird gebaut, nicht nur was zu sehen ist');
    // Der Letzte rutscht mit einer Nachricht an die Spitze.
    kern.kommtAn(adresse(0), 'Lange nichts gehoert');
    await warte(tester);
    expect(zeilen(tester).first, adresse(0));
  });

  for (final sprache in ['EN', 'DE']) {
    for (final groesse in const [Size(360, 640), Size(411, 891), Size(1280, 800)]) {
      for (final schrift in const [1.0, 1.5, 2.0]) {
        testWidgets(
            'PASST: $sprache ${groesse.width.toInt()}x${groesse.height.toInt()} '
            'Schrift $schrift', (tester) async {
          await zurListe(tester);
          final a = st.aktiveKontakte[0].id, b = st.aktiveKontakte[1].id;
          await tester.runAsync(() async {
            // Die Anfragekarte ist hoch; hier geht es um die Zeilen darunter.
            for (final k in st.offeneAnfragen) {
              await st.anfrageAblehnen(k.id);
            }
            await st.setzeSpitzname(a, 'Katharina Obermüller-Schmidt');
            await st.setzeOrdnung(a, angeheftet: true, stumm: true);
            await st.legeGruppeAn('Wandergruppe Sächsische Schweiz 2026', [a]);
          });
          final jetzt = DateTime.now().toUtc();
          kern.kommtAn(b, 'Eine ziemlich lange letzte Nachricht aus dem vorigen Jahr',
              am: DateTime.utc(jetzt.year - 1, 11, 25, 12));
          await warte(tester);
          if (sprache == 'DE') {
            await tester.tap(find.text('SETTINGS'));
            await warte(tester);
            await oeffneGruppe(tester, 'aussehen');
            await tester.tap(find.text('Deutsch'));
            await warte(tester);
            await zurUebersicht(tester);
            await tester.tap(find.text('CHATS').first, warnIfMissed: false);
            await warte(tester);
            expect(find.text('OBEN'), findsWidgets,
                reason: 'die Liste ist nicht auf Deutsch');
          }

          tester.view.devicePixelRatio = 1.0;
          tester.view.physicalSize = groesse;
          tester.platformDispatcher.textScaleFactorTestValue = schrift;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          await warte(tester);
          final fehler = tester.takeException();
          expect(fehler, isNull,
              reason: fehler is FlutterError ? fehler.toStringDeep() : '$fehler');
          expect(zeilen(tester), isNotEmpty);
        });
      }
    }
  }
}
