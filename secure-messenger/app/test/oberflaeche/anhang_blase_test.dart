// anhang_blase_test.dart — was ein Mensch von Anhaengen sieht und antippt
// (Nachtlauf vom 22.12.2026): Vorschau, speichern, noch nicht Gesendetes,
// Sprachnachricht mit Anhalten und Tempo, Aufnahmezeile, Einmal-Ansicht,
// abgelaufene Anhaenge, die Einstellung zum Holen — und dass davon auf einem
// kleinen Bildschirm mit doppelter Schrift nichts ueberlaeuft.

import 'dart:async';
import 'dart:io';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/anhang/offener_versand.dart';
import 'package:bitdm/core/dateien.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart' hide ConnectionState;
import 'package:bitdm/core/nah/funk.dart';
import 'package:bitdm/core/sprache.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/verlaufsliste.dart';
import 'package:bitdm/oberflaeche/m3_teile.dart' show M3Zeichen;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import '../support/einst.dart';
import '../support/grosses_png.dart';
import '../support/sende_stelle.dart';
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

/// Haelt den Versand an, solange [halt] nicht erfuellt ist.
class HaltKern extends FakeMessengerCore {
  Completer<void>? halt;
  @override
  Future<Message> sendeAnhang(String contactId, File datei,
      {String? name,
      int? groesse,
      bool einmal = false,
      bool weitergeleitet = false}) async {
    await halt?.future;
    return super.sendeAnhang(contactId, datei,
        name: name, groesse: groesse, einmal: einmal, weitergeleitet: weitergeleitet);
  }
}

class WahlAttrappe extends DateiWahl {
  final gespeichert = <String>[];
  final geteilt = <String>[];
  Object? wirft;
  @override
  bool teilenGeht = true;
  @override
  Future<GewaehlteDatei?> waehlen() async => null;
  @override
  Future<void> gibFrei(String zettel) async {}
  @override
  Future<bool> oeffne(String pfad, {String? name}) async => true;
  @override
  Future<String?> speichere(String quelle, String name) async {
    if (wirft != null) throw wirft!;
    gespeichert.add(name);
    return name;
  }

  @override
  Future<bool> teile(String pfad, {String? name}) async {
    geteilt.add(name ?? '');
    return true;
  }

  /// Wie BrowserDateiWahl: kein "Oeffnen", und alles stueckweise.
  bool browser = false;
  @override
  bool get oeffnetFremdes => !browser;
  @override
  bool get nimmtStuecke => browser;
  final stuecke = <List<int>>[];
  bool zuLangsam = false;
  int klartextVergessen = 0;

  @override
  Future<String?> speichereStuecke(Stream<List<int>> s, String name) async {
    if (wirft != null) throw wirft!;
    stuecke.add([await for (final b in s) ...b]);
    gespeichert.add(name);
    return name;
  }

  @override
  Future<bool> teileStuecke(
      Object kennung, Stream<List<int>> Function() s, String name) async {
    if (zuLangsam) throw const NochmalTippen();
    stuecke.add([await for (final b in s()) ...b]);
    geteilt.add(name);
    return true;
  }

  @override
  void vergissKlartext() => klartextVergessen++;
}

void main() {
  late AppState st;
  late HaltKern kern;
  late WahlAttrappe wahl;
  late Directory tmp;
  late bool mitSprache;
  Map<String, Object?>? stand;
  final rufe = <String>[];
  const sprachKanal = MethodChannel('bitdm/sprache');
  const fenster = MethodChannel('bitdm/fenster');
  TestDefaultBinaryMessenger bote() =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('bitdm_blase');
    rufe.clear();
    mitSprache = true;
    stand = {'ms': 5000, 'dauer': 12000};
    bote().setMockMethodCallHandler(fenster, (_) async => true);
    bote().setMockMethodCallHandler(sprachKanal, (c) async {
      if (!mitSprache) throw MissingPluginException();
      if (c.method == 'stand') return stand;
      rufe.add(c.method);
      return switch (c.method) {
        'verfuegbar' || 'starte' || 'spiele' => true,
        'rechte' => 'ja',
        'stoppe' => {
            'pfad': (File('${tmp.path}/aufnahme.m4a')
                  ..writeAsBytesSync(List.filled(2048, 1)))
                .path,
            'ms': 3000,
          },
        _ => null,
      };
    });
    kern = HaltKern();
    wahl = WahlAttrappe();
    st = AppState(kern, dateien: wahl)..funk = FunkAttrappe();
  });

  tearDown(() {
    bote().setMockMethodCallHandler(fenster, null);
    bote().setMockMethodCallHandler(sprachKanal, null);
    st.dispose();
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
  });

  Future<void> warte(WidgetTester tester, [int ms = 400]) async {
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(
          () async => Future<void>.delayed(const Duration(milliseconds: 15)));
      await tester.pump(Duration(milliseconds: ms ~/ 4));
    }
  }

  /// Wartet, bis [f] da ist. Entschluesselt wird mit echter Ein- und Ausgabe,
  /// und wie viele Runden die braucht, haengt vom Rechner ab.
  Future<void> bisDa(WidgetTester tester, Finder f) async {
    for (var i = 0; i < 60 && f.evaluate().isEmpty; i++) {
      await warte(tester, 40);
    }
    expect(f, findsOneWidget);
  }

  /// Bis in die erste Unterhaltung; danach Groesse, Schrift und Sprache.
  Future<String> inDenChat(WidgetTester tester,
      {String sprache = 'de', Size? groesse, double schrift = 1}) async {
    await tester.runAsync(() async => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('GET STARTED'));
    await tester.pump(const Duration(milliseconds: 600));
    await warte(tester, 600);
    await bisInDieChats(tester);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(
        find.byWidgetPredicate((w) => w is Text && (w.data ?? '').contains('2L-X')).first,
        warnIfMissed: false);
    await warte(tester, 600);
    await tester.runAsync(
        () => st.setzeEinstellungen(st.einstellungen.copyWith(sprache: sprache)));
    if (groesse != null) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = groesse;
      addTearDown(tester.view.reset);
    }
    if (schrift != 1) {
      tester.platformDispatcher.textScaleFactorTestValue = schrift;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    }
    await warte(tester);
    return st.offeneUnterhaltung!;
  }

  var zaehler = 0;
  Future<Message> kommt(WidgetTester tester, String cid, String name,
      {AnhangZustand zustand = AnhangZustand.angekuendigt,
      List<int>? inhalt,
      bool einmal = false,
      bool meine = false,
      int groesse = 1200000}) async {
    final id = 'x${zaehler++}';
    String? pfad;
    if (inhalt != null) {
      pfad = '${tmp.path}/$id';
      File(pfad).writeAsBytesSync(inhalt);
    }
    final von = meine ? st.meineAdresse : cid;
    final m = Message(
        id: id, chatId: cid, senderId: von, text: name, kind: MessageKind.anhang,
        isMine: meine, timestamp: DateTime.now(), status: MessageStatus.delivered);
    kern.simuliereAnhang(
        m,
        AnhangEintrag(
            messageId: id, chatId: cid, senderId: von, name: name,
            groesse: inhalt?.length ?? groesse, zustand: zustand, pfad: pfad,
            einmal: einmal));
    await tester.runAsync(() => st.unterhaltungOeffnen(cid));
    await warte(tester);
    return m;
  }

  List<int> png() => File('test/anhang/proben/mit_text.png').readAsBytesSync();

  Future<void> tippe(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(f);
    await warte(tester);
  }

  testWidgets('DAS × BEIM HOCHLADEN hat einen Namen, nicht nur einen Tooltip', (tester) async {
    final cid = await inDenChat(tester);
    st
      ..schwebendeKennung = 'geht-hinaus'
      ..schwebenderName = 'film.mp4'
      ..schwebenderChat = cid;
    await kommt(tester, cid, 'bild-a.jpg');
    final halt = tester.ensureSemantics();
    await tester.pump();
    expect(tester.getSemantics(find.byKey(const ValueKey('anhang-abbrechen'))),
        isSemantics(label: textFuer('de', 'attachCancel'), isButton: true, isEnabled: true));
    halt.dispose();
    st.schwebendeKennung = null;
    await warte(tester);
  });

  testWidgets('FOTO: VORHER NAME UND GROESSE, NACHHER DIE VORSCHAU', (tester) async {
    final cid = await inDenChat(tester);
    await kommt(tester, cid, 'bild-a.jpg');
    expect(find.text('bild-a.jpg'), findsOneWidget);
    expect(find.text('1,2 MB'), findsOneWidget);
    expect(find.text('DATEI HOLEN'), findsOneWidget);

    final m = await kommt(tester, cid, 'bild-b.png',
        zustand: AnhangZustand.da, inhalt: png());
    final vorschau = find.byKey(ValueKey('bild-${m.id}'));
    expect(vorschau, findsOneWidget);
    final vorher = tester.getSize(vorschau);
    if (!inMaterial) expect(vorher, const Size(220, 200));
    await bisDa(tester, find.descendant(of: vorschau, matching: find.byType(Image)));
    expect(tester.getSize(vorschau), vorher,
        reason: 'die Blase waechst sonst nach dem Entschluesseln');
    // In "Material" steht ein Foto fuer sich, ohne Zeile darunter.
    if (!inMaterial) expect(find.textContaining('Auf diesem Gerät'), findsOneWidget);

    await tester.runAsync(
        () => st.setzeEinstellungen(st.einstellungen.copyWith(sprache: 'en')));
    await warte(tester);
    expect(find.text('GET FILE'), findsOneWidget);
    if (!inMaterial) expect(find.text('SAVE'), findsOneWidget);
  });

  testWidgets('SPEICHERN: ERST DER SATZ, DANN DER DIALOG, DANN WOHIN', (tester) async {
    final cid = await inDenChat(tester);
    await kommt(tester, cid, 'plan.pdf', zustand: AnhangZustand.da, inhalt: [1, 2, 3]);
    await tippe(tester, find.text('SPEICHERN'));
    expect(find.textContaining('Unverschlüsselt: Andere Apps sehen die Kopie'), findsOneWidget);
    expect(wahl.gespeichert, isEmpty, reason: 'gespeichert, bevor es dastand');
    await tippe(tester, find.text('Speichern unter …'));
    expect(wahl.gespeichert, ['plan.pdf']);
    expect(find.text('Gespeichert: plan.pdf'), findsOneWidget);

    await tippe(tester, find.text('SPEICHERN'));
    await tippe(tester, find.text('Teilen …'));
    expect(wahl.geteilt, ['plan.pdf']);

    wahl
      ..teilenGeht = false
      // Windows meldet "voll" mit einer eigenen Nummer (ERROR_DISK_FULL).
      ..wirft = FileSystemException(
          'voll', 'x', OSError('voll', Platform.isWindows ? 112 : 28));
    await tippe(tester, find.text('SPEICHERN'));
    expect(find.text('Teilen …'), findsNothing, reason: 'am PC gibt es kein Teilen-Menü');
    await tippe(tester, find.text('Speichern unter …'));
    expect(find.text('Auf diesem Gerät ist nicht genug Platz frei.'), findsOneWidget,
        reason: 'ein gescheitertes Speichern sah aus wie ein Abbruch');
    await warte(tester, 8000);
  });

  testWidgets('IM NACHRICHTENMENUE AUCH — ABER NIE BEI EINER EINMAL-ANSICHT',
      (tester) async {
    final cid = await inDenChat(tester);
    await kommt(tester, cid, 'einmal.png',
        zustand: AnhangZustand.da, inhalt: png(), einmal: true);
    expect(find.text('SPEICHERN'), findsNothing);
    await tester.longPress(find.text('ANSEHEN'));
    await warte(tester);
    expect(find.text('Antworten'), findsOneWidget);
    expect(find.text('Speichern'), findsNothing);
    await tester.tapAt(const Offset(10, 10));
    await warte(tester);

    await kommt(tester, cid, 'plan.pdf', zustand: AnhangZustand.da, inhalt: [1]);
    await tester.ensureVisible(find.text('plan.pdf'));
    await tester.longPress(find.text('plan.pdf'));
    await warte(tester);
    expect(find.text('Speichern'), findsOneWidget);
  });

  testWidgets('EIGENE GROSSE DATEI OHNE KOPIE: EIN SATZ STATT EINES TOTEN KNOPFS',
      (tester) async {
    final cid = await inDenChat(tester);
    final m = await kommt(tester, cid, 'film.mp4',
        zustand: AnhangZustand.da, meine: true, groesse: 200000000);
    expect(find.byKey(ValueKey('ohne-kopie-${m.id}')), findsOneWidget);
    expect(find.text('ÖFFNEN'), findsNothing);
    expect(find.textContaining('Auf diesem Gerät'), findsNothing);
  });

  testWidgets('ABGELAUFEN: WARUM, UND EINE BITTE AN DEN ABSENDER', (tester) async {
    final cid = await inDenChat(tester);
    final m = await kommt(tester, cid, 'bild-a.jpg', zustand: AnhangZustand.weg);
    expect(find.textContaining('höchstens 14 Tage'), findsOneWidget);
    await tippe(tester, find.text('NOCHMAL ANFORDERN'));
    final feld = tester.widget<TextField>(find.byType(TextField).last);
    expect(feld.controller!.text, startsWith('Schickst du mir das noch einmal?'));
    expect(st.verlaufVon(cid).last.id, m.id, reason: 'es ging ungefragt hinaus');

    await tippeMikro(tester, 'senden-knopf');
    await warte(tester);
    // Nicht die letzte: der Entwurfskern antwortet von selbst.
    final neu = st.verlaufVon(cid).lastWhere((x) => x.isMine && x.id != m.id);
    expect(neu.text, startsWith('Schickst du mir das noch einmal?'));
    expect(neu.antwortAuf, m.id, reason: 'der Absender weiss nicht, was gemeint ist');
    await warte(tester, 2400);
  });

  testWidgets('EIGENER ANHANG IST WEG: KEIN "NOCHMAL ANFORDERN"', (tester) async {
    final cid = await inDenChat(tester);
    await kommt(tester, cid, 'bild-a.jpg', zustand: AnhangZustand.weg, meine: true);
    expect(find.text('NOCHMAL ANFORDERN'), findsNothing);
    expect(find.text('Die Datei ist nicht mehr auf diesem Gerät.'), findsOneWidget);
  });

  testWidgets('NOCH NICHT GESENDET: DIE KARTE, UND DAS PLUS BLEIBT OFFEN', (tester) async {
    final cid = await inDenChat(tester);
    final f = File('${tmp.path}/plan.txt')..writeAsBytesSync([1, 2, 3]);
    var frei = 0;
    await tester.runAsync(() => st.hebeAuf(OffenerVersand(
        cid, [(datei: f, name: 'plan.txt', groesse: 3)],
        unterschrift: 'Stand von heute', freigabe: () async => frei++)));
    await warte(tester);
    expect(find.text('„plan.txt“ noch nicht gesendet'), findsOneWidget);
    expect(find.text('Stand von heute'), findsOneWidget);
    await tippe(tester, find.text('VERWERFEN').evaluate().isEmpty
        ? find.text('Verwerfen')
        : find.text('VERWERFEN'));
    expect(find.text('„plan.txt“ noch nicht gesendet'), findsNothing);
    expect(frei, 1);
  });

  testWidgets('BEIM SENDEN IST DIE KARTE ZU SEHEN, AUCH VON WEITER OBEN', (tester) async {
    final cid = await inDenChat(tester);
    for (var i = 0; i < 6; i++) {
      await kommt(tester, cid, 'plan$i.pdf', zustand: AnhangZustand.da, inhalt: [1]);
    }
    final verlauf = find.byType(Verlaufsliste);
    final liste = tester
        .state<ScrollableState>(
            find.descendant(of: verlauf, matching: find.byType(Scrollable)).first)
        .position;
    expect(liste.maxScrollExtent - liste.minScrollExtent, greaterThan(300),
        reason: 'nichts zu rollen');
    liste.jumpTo(liste.maxScrollExtent); // ganz oben, die Liste steht auf dem Kopf
    await warte(tester);

    kern.halt = Completer<void>();
    await tippeMikro(tester);
    await warte(tester);
    await tippeMikro(tester, 'mikro-laeuft');
    await warte(tester);
    final karte = find.byKey(const ValueKey('versand-karte'));
    expect(karte, findsOneWidget, reason: 'es lud hoch, und niemand sah es');
    expect(tester.getRect(karte).bottom,
        lessThanOrEqualTo(tester.getRect(verlauf).bottom + 0.5));

    kern.halt!.complete();
    await warte(tester, 2400);
    expect(st.verlaufVon(cid).where((m) => m.isMine && m.kind == MessageKind.anhang),
        hasLength(1));
  });

  testWidgets('EINE LAUFENDE AUFNAHME UEBERLEBT DAS VERLASSEN DER APP', (tester) async {
    final cid = await inDenChat(tester);
    await tippeMikro(tester);
    await warte(tester);
    expect(find.byType(TextField), findsNothing,
        reason: 'neben den Aufnahmeknoepfen bleibt vom Feld nur ein Streifen');
    // Senden ist auch hier der Pfeil (eingabe_senden.dart).
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('mikro-laeuft')),
            matching: inMaterial
                ? find.byWidgetPredicate((w) => w is M3Zeichen && w.name == 'arrow.up')
                : find.byKey(const ValueKey('sende-pfeil'))),
        findsOneWidget);

    for (final z in [
      AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(z);
    }
    await warte(tester);
    for (final z in [
      AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(z);
    }
    await warte(tester);
    expect(rufe.where((r) => r == 'verwirf'), isEmpty,
        reason: 'die halbe Minute Gesprochenes war still weg');
    expect(st.offeneVersande.single.chatId, cid);
    expect(find.text('Sprachnachricht noch nicht gesendet (0:03)'), findsOneWidget);
    expect(find.byKey(const ValueKey('mikro-bereit')), findsOneWidget);
    expect(st.verlaufVon(cid).where((m) => m.isMine && m.kind == MessageKind.anhang),
        isEmpty, reason: 'sie ging ungefragt hinaus');
  });

  testWidgets('ANDERE SEITE WAEHREND DER AUFNAHME: ANGEHALTEN, NICHT WEG', (tester) async {
    final cid = await inDenChat(tester);
    await tippeMikro(tester);
    await warte(tester);
    await tester.tap(zeichen('‹').first);
    await warte(tester);
    expect(rufe.last, 'stoppe', reason: 'das Mikrofon lief unsichtbar weiter');
    expect(st.offeneVersande.single.chatId, cid);
  });

  testWidgets('SPRACHNACHRICHT: SPIELEN, STAND, ANHALTEN, TEMPO', (tester) async {
    final cid = await inDenChat(tester);
    final m = await kommt(tester, cid, 'Sprachnachricht-20261222-011500.m4a',
        zustand: AnhangZustand.da, inhalt: List.filled(4000, 1));
    expect(find.text('Sprachnachricht'), findsOneWidget);
    expect(find.textContaining('.m4a'), findsNothing);
    final knopf = find.byKey(ValueKey('sprache-spielen-${m.id}'));
    final zeit = find.byKey(ValueKey('sprache-zeit-${m.id}'));

    await tippe(tester, knopf);
    expect(rufe, contains('spiele'));
    expect(tester.widget<Text>(zeit).data, '0:05 / 0:12');
    await tippe(tester, knopf);
    expect(rufe.last, 'pause');
    await tippe(tester, knopf);
    expect(rufe.last, 'weiter');
    final tempo = find.byKey(ValueKey('sprache-tempo-${m.id}'));
    await tippe(tester, tempo);
    expect(find.text('1,5×'), findsOneWidget);
    await tippe(tester, tempo);
    expect(find.text('2×'), findsOneWidget);

    stand = null; // zu Ende
    await warte(tester, 600);
    expect(tester.widget<Text>(zeit).data, isNot(contains('/')));
  });

  testWidgets('AM PC: DIE SPRACHNACHRICHT SAGT, DASS EIN ANDERES PROGRAMM AUFGEHT',
      (tester) async {
    mitSprache = false;
    final cid = await inDenChat(tester);
    await kommt(tester, cid, 'Sprachnachricht-20261222-011500.m4a',
        zustand: AnhangZustand.da, inhalt: List.filled(4000, 1));
    expect(find.text('ABSPIELEN'), findsOneWidget);
    expect(find.textContaining('Audio-Player deines Computers'), findsOneWidget);

    await kommt(tester, cid, 'Sprachnachricht-20261222-011501.m4a',
        zustand: AnhangZustand.angekuendigt, einmal: true);
    expect(find.text('Anhören geht nur in der App für Android, iPhone oder Mac.'), findsOneWidget);
    expect(find.text('ABSPIELEN'), findsOneWidget,
        reason: 'der Knopf haette sie verbraucht, ohne dass etwas zu hoeren ist');
  });

  // Dort hiess "Abspielen" bis 25.12.2026: eine unverschluesselte Aufnahme liegt
  // ohne ein Wort im Download-Ordner.
  testWidgets('IM BROWSER: EINE SPRACHNACHRICHT WIRD GESPEICHERT, MIT DEM SATZ DAVOR',
      (tester) async {
    mitSprache = false;
    wahl.browser = true;
    final cid = await inDenChat(tester);
    await kommt(tester, cid, 'Sprachnachricht-20261222-011500.m4a',
        zustand: AnhangZustand.da, inhalt: List.filled(4000, 1));
    expect(find.text('ABSPIELEN'), findsNothing);
    expect(find.textContaining('Im Browser geht das nicht'), findsOneWidget);
    await tippe(tester, find.text('SPEICHERN'));
    expect(find.textContaining('Unverschlüsselt: Andere Apps sehen die Kopie'), findsOneWidget);
    expect(wahl.gespeichert, isEmpty);
    await tippe(tester, find.text('Speichern unter …'));
    expect(wahl.gespeichert, hasLength(1));
    expect(wahl.stuecke.single, hasLength(4000));
    await warte(tester, 8000);
  });

  testWidgets('IM BROWSER: TEILEN BRAUCHT MANCHMAL EIN ZWEITES TIPPEN', (tester) async {
    wahl.browser = true;
    final cid = await inDenChat(tester);
    await kommt(tester, cid, 'plan.pdf', zustand: AnhangZustand.da, inhalt: [1, 2, 3]);
    wahl.zuLangsam = true;
    await tippe(tester, find.text('SPEICHERN'));
    await tippe(tester, find.text('Teilen …'));
    expect(find.textContaining('Tippe noch einmal auf „Teilen“'), findsOneWidget);
    expect(find.textContaining('nimmt diese Datei an'), findsNothing);
    wahl.zuLangsam = false;
    await tippe(tester, find.text('SPEICHERN'));
    await tippe(tester, find.text('Teilen …'));
    expect(wahl.geteilt, ['plan.pdf']);
    expect(wahl.stuecke.single, [1, 2, 3]);
    expect(find.textContaining('Tippe noch einmal'), findsNothing);

    final vorher = wahl.klartextVergessen;
    await tester.runAsync(() => st.allesLoeschen());
    expect(wahl.klartextVergessen, greaterThan(vorher));
    await warte(tester, 8000);
  });

  group('Einmal-Ansicht', () {
    testWidgets('VERBRAUCHT, BEVOR SIE ZU SEHEN IST, UND ZU, SOBALD BITDM WEG IST',
        (tester) async {
      final cid = await inDenChat(tester);
      final m = await kommt(tester, cid, 'einmal.png',
          zustand: AnhangZustand.da, inhalt: png(), einmal: true);
      await tippe(tester, find.text('ANSEHEN'));
      await warte(tester);
      expect(find.byType(InteractiveViewer), findsOneWidget);
      expect(st.anhangZu(cid, m.id)!.zustand, AnhangZustand.verbraucht,
          reason: 'wer die App jetzt aus der Uebersicht wischt, saehe es wieder');
      expect(find.byKey(const ValueKey('bild-speichern')), findsNothing);

      for (final z in [AppLifecycleState.inactive, AppLifecycleState.hidden]) {
        tester.binding.handleAppLifecycleStateChanged(z);
      }
      await tester.pump();
      for (final z in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(z);
      }
      await tester.pump();
      expect(find.byType(InteractiveViewer), findsNothing,
          reason: 'das Bild stand beim Zurueckkommen noch einmal da');
      await warte(tester);
      expect(find.text('Angesehen, weg'), findsOneWidget);
    });

    testWidgets('DOPPELT GETIPPT: EIN BILD, NICHT ZWEI UEBEREINANDER', (tester) async {
      final cid = await inDenChat(tester);
      await kommt(tester, cid, 'einmal.png',
          zustand: AnhangZustand.da, inhalt: png(), einmal: true);
      final knopf = find.text('ANSEHEN');
      await tester.ensureVisible(knopf);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(knopf);
      await tester.tap(knopf);
      await warte(tester);
      await warte(tester);
      expect(find.byType(InteractiveViewer, skipOffstage: false), findsOneWidget,
          reason: 'nach dem Schliessen stand die Einmal-Ansicht noch einmal da');
    });

    testWidgets('LAESST SICH NICHT ZEIGEN: NICHT VERBRAUCHT', (tester) async {
      final cid = await inDenChat(tester);
      final m = await kommt(tester, cid, 'einmal.heic',
          zustand: AnhangZustand.da, inhalt: List.filled(300, 9), einmal: true);
      await tippe(tester, find.text('ANSEHEN'));
      await warte(tester);
      expect(find.byType(InteractiveViewer), findsNothing);
      expect(st.anhangZu(cid, m.id)!.zustand, AnhangZustand.da);
      expect(find.textContaining('Es gilt weiter als nicht angesehen'), findsOneWidget);
      await warte(tester, 8000);
    });
  });

  testWidgets('ENTPACKT ZU GROSS: ein Satz statt des Bildes', (tester) async {
    final cid = await inDenChat(tester);
    await kommt(tester, cid, 'flaeche.png',
        zustand: AnhangZustand.da, inhalt: grossesPng(9000, 8000));
    await warte(tester, 2000);
    expect(find.text('Dieses Bild lässt sich hier nicht zeigen.'), findsOneWidget);
  });

  testWidgets('ESC SCHLIESST DAS GROSSE BILD', (tester) async {
    final cid = await inDenChat(tester);
    final m = await kommt(tester, cid, 'bild.png', zustand: AnhangZustand.da, inhalt: png());
    await tippe(tester, find.byKey(ValueKey('bild-${m.id}')));
    expect(find.byType(InteractiveViewer), findsOneWidget);
    expect(find.byKey(const ValueKey('bild-speichern')), findsOneWidget);
    // Auf einem hellen Foto braucht jeder Knopf einen dunklen Grund.
    for (final knopf in [find.byKey(const ValueKey('bild-speichern')), zeichen('‹').last]) {
      expect(
          find.ancestor(
              of: knopf,
              matching: find.byWidgetPredicate((w) =>
                  w is DecoratedBox &&
                  w.decoration is BoxDecoration &&
                  (w.decoration as BoxDecoration).color == Colors.black54)),
          findsOneWidget);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await warte(tester);
    expect(find.byType(InteractiveViewer), findsNothing);
  });

  testWidgets('EINSTELLUNG: NIE / NUR WLAN / IMMER', (tester) async {
    await inDenChat(tester);
    await tester.tap(zeichen('‹').first);
    await warte(tester);
    await tester.tap(find.byWidgetPredicate(
        (w) => w is Text && (w.data ?? '').toUpperCase() == 'EINSTELLUNGEN').last);
    await warte(tester);
    await oeffneGruppe(tester, 'chats');
    final immer = find.text('Immer');
    await tester.scrollUntilVisible(immer, 300,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Fotos von selbst holen'), findsOneWidget);
    expect(st.einstellungen.bilderHolen, 'wlan');
    await tester.tap(immer);
    await warte(tester);
    expect(st.einstellungen.bilderHolen, 'immer');
  });

  // Ueberlaufen meldet Flutter als Ausnahme; der Test wird dann von selbst rot.
  for (final sprache in ['de', 'en']) {
    for (final (groesse, schrift) in [
      (const Size(360, 640), 1.0),
      (const Size(360, 640), 2.0),
      (const Size(411, 891), 1.5),
      (const Size(1280, 800), 1.0),
      (const Size(1280, 800), 2.0),
    ]) {
      testWidgets(
          'NICHTS LAEUFT UEBER: $sprache '
          '${groesse.width.toInt()}x${groesse.height.toInt()} Schrift $schrift',
          (tester) async {
        final cid = await inDenChat(tester,
            sprache: sprache, groesse: groesse, schrift: schrift);
        await kommt(tester, cid, 'ein-ziemlich-langer-dateiname-mit-endung.pdf',
            zustand: AnhangZustand.da, inhalt: [1]);
        await kommt(tester, cid, 'bild.png', zustand: AnhangZustand.da, inhalt: png());
        await kommt(tester, cid, 'bild.jpg');
        await kommt(tester, cid, 'bild.jpg', zustand: AnhangZustand.laedt);
        await kommt(tester, cid, 'bild.jpg', zustand: AnhangZustand.weg);
        await kommt(tester, cid, 'bild.jpg', zustand: AnhangZustand.weg, einmal: true);
        await kommt(tester, cid, 'Sprachnachricht-20261222-011500.m4a',
            zustand: AnhangZustand.da, inhalt: List.filled(99, 1));
        await kommt(tester, cid, 'Sprachnachricht-20261222-011501.m4a', einmal: true);
        for (final w in [false, true]) {
          final f = File('${tmp.path}/plan$w.txt')..writeAsBytesSync([1]);
          await tester.runAsync(() => st.hebeAuf(OffenerVersand(cid, [
                (datei: f, name: 'ein-ziemlich-langer-dateiname-mit-endung.pdf', groesse: 3),
              ], einmal: true, unterschrift: 'Mit Text')
                ..wartet = w));
        }
        await tester.runAsync(() => st.hebeAuf(OffenerVersand.aufnahme(cid,
            Aufnahme('${tmp.path}/gibtsnicht.m4a', const Duration(minutes: 12)))));
        await warte(tester);
        await tippeMikro(tester);
        await warte(tester);
        expect(find.byKey(const ValueKey('mikro-laeuft')), findsOneWidget);
        // Alles einmal durchs Bild ziehen: gezeichnet wird nur, was zu sehen ist.
        final liste = find.byWidgetPredicate((w) => w is Scrollable && w.controller != null);
        for (var i = 0; i < 6 && liste.evaluate().isNotEmpty; i++) {
          await tester.drag(liste.first, const Offset(0, 260), warnIfMissed: false);
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const ValueKey('aufnahme-verwerfen')));
        await warte(tester);
      });
    }
  }
}
