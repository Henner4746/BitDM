// server_seite_test.dart — die Wahl des Servers, wie ein Mensch sie erlebt.
//
// Was Umschalten im Kern bewirkt, prueft test/net/serverwechsel_test.dart, was
// die Pruefung erkennt, server_pruefung_test.dart. Hier geht es darum, dass man
// den einen Satz liest, bevor etwas passiert, und dass nichts von selbst
// passiert.

import 'dart:async';

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/browser/im_browser.dart';
import 'package:bitdm/core/einladung.dart' show einladungsLink;
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/messenger_core.dart' show ConnectionState;
import 'package:bitdm/core/net/eigener_server.dart';
import 'package:bitdm/core/net/server_pruefung.dart';
import 'package:bitdm/data.dart';
import 'package:bitdm/geraete_seite.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/server_seite.dart';
import 'package:bitdm/texte/n_server.dart';
import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/echte_schriften.dart';
import '../support/einst.dart';
import '../support/n_dialoge_hilfe.dart' show oeffneDemoChat;
import '../support/woerter_probe_hilfe.dart';

class _Stand extends AppState {
  _Stand(super.core);

  EigenerServer? server;
  final umgestellt = <EigenerServer?>[];
  final geprueft = <Uri>[];
  ServerErgebnis Function(EigenerServer) urteil =
      (s) => ServerErgebnis(ServerBefund.gut, s, anhaenge: true, push: false);
  Completer<void>? warteAuf;
  Object? wirft;
  final fehlen = <String>{};
  int offeneDateien = 0;

  @override
  EigenerServer? get eigenerServer => server;
  @override
  bool istMitgeliefert(EigenerServer s) => s.relay.host.endsWith('bitdm.net');
  @override
  int get nochNichtGeladen => offeneDateien;
  @override
  bool serverKenntNicht(String id) => fehlen.contains(id);
  @override
  Future<ServerErgebnis> pruefeServerAdresse(EigenerServer s) async {
    geprueft.add(s.relay);
    await warteAuf?.future;
    return urteil(s);
  }

  @override
  Future<void> stelleServerUm(EigenerServer? neu) async {
    if (wirft case final w?) throw w;
    umgestellt.add(neu);
    server = neu;
    notifyListeners();
  }

  void melde() => notifyListeners();
}

void main() {
  setUpAll(ladeEchteSchriften);
  late _Stand st;

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true);
    st = _Stand(FakeMessengerCore());
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), null);
    imBrowserFuerTests = null;
    st.dispose();
  });

  Future<void> warte(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  String en(String k) => textFuer('en', k);
  Finder key(String k) => find.byKey(ValueKey(k));

  Future<void> start(WidgetTester tester, {Size groesse = const Size(411, 890)}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = groesse;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async => st.boot());
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
    await tester.tap(find.text('GET STARTED'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 10)));
    await tester.pump(const Duration(milliseconds: 600));
    await bisInDieChats(tester);
    await warte(tester);
  }

  Future<void> oeffneServer(WidgetTester tester) async {
    await tester.tap(find.text('SETTINGS'));
    await warte(tester);
    await oeffneGruppe(tester, 'verbindung');
    await tester.ensureVisible(key('einstellungen-server'));
    await tester.tap(key('einstellungen-server'));
    await warte(tester);
    expect(key('server-dialog'), findsOneWidget);
  }

  Future<void> druecke(WidgetTester tester, String k) async {
    // IN DIE MITTE und dann ausrollen lassen: solange die Liste noch rollt,
    // nimmt sie keinen Druck an.
    await Scrollable.ensureVisible(tester.element(key(k)), alignment: .5);
    await warte(tester);
    await warte(tester);
    expect(key(k).hitTestable(), findsOneWidget, reason: '$k ist nicht zu treffen');
    await tester.tap(key(k));
    await warte(tester);
  }

  Future<void> pruefe(WidgetTester tester, String adresse) async {
    await tester.enterText(key('server-adresse'), adresse);
    await druecke(tester, 'server-pruefen');
  }

  testWidgets('EINTIPPEN, PRUEFEN, UMSCHALTEN, und davor steht der eine Satz', (tester) async {
    await start(tester);
    await oeffneServer(tester);
    expect(find.descendant(of: key('server-jetzt'), matching: find.text('bitdm.net')),
        findsOneWidget);
    expect(key('server-zurueck'), findsNothing);
    expect(key('server-umschalten'), findsNothing, reason: 'erst pruefen');

    st.offeneDateien = 3;
    await pruefe(tester, 'relay.beispiel.de');
    expect(st.geprueft, [Uri.parse('https://relay.beispiel.de')]);
    expect(key('server-befund-gut'), findsOneWidget);
    expect(st.umgestellt, isEmpty, reason: 'Pruefen stellt nicht um');

    await druecke(tester, 'server-umschalten');
    expect(find.textContaining(en('n_server.frage')), findsOneWidget);
    expect(find.textContaining('not downloaded yet: 3'), findsOneWidget);
    await tester.tap(find.descendant(of: key('server-frage'), matching: find.text(en('cancel'))));
    await warte(tester);
    expect(st.umgestellt, isEmpty);

    await druecke(tester, 'server-umschalten');
    await tester.tap(key('server-frage-ja'));
    await warte(tester);
    expect(st.umgestellt.single!.relay, Uri.parse('https://relay.beispiel.de'));
    expect(find.descendant(of: key('server-jetzt'), matching: find.text('relay.beispiel.de')),
        findsOneWidget);

    // Und an derselben Stelle zurueck, ohne Pruefung davor.
    st
      ..geprueft.clear()
      ..offeneDateien = 0;
    await druecke(tester, 'server-zurueck');
    expect(find.text(en('n_server.frage')), findsOneWidget);
    await tester.tap(key('server-frage-ja'));
    await warte(tester);
    expect(st.umgestellt.last, isNull);
    expect(st.geprueft, isEmpty);
    expect(key('server-zurueck'), findsNothing);
  });

  testWidgets('JEDER ANDERE BEFUND sagt etwas und bietet kein Umschalten an', (tester) async {
    await start(tester);
    await oeffneServer(tester);
    for (final b in ServerBefund.values.where((b) => b != ServerBefund.gut)) {
      st.urteil = (s) => ServerErgebnis(b, s);
      await pruefe(tester, '${b.name.toLowerCase()}.beispiel.de');
      expect(find.textContaining(en('n_server.b_${b.name}')), findsOneWidget, reason: b.name);
      expect(key('server-umschalten'), findsNothing, reason: b.name);
    }
    st.geprueft.clear();
    for (final (s, f) in [('', 'leer'), ('x y', 'unlesbar'), ('http://relay.beispiel.de', 'nurHttps')]) {
      await pruefe(tester, s);
      expect(find.text(en('n_server.$f')), findsOneWidget, reason: f);
    }
    expect(st.geprueft, isEmpty, reason: 'dafuer braucht es kein Netz');
    expect(st.umgestellt, isEmpty);
  });

  testWidgets('WER DIE ADRESSE DANACH AENDERT, muss neu pruefen', (tester) async {
    await start(tester);
    await oeffneServer(tester);
    await pruefe(tester, 'relay.beispiel.de');
    expect(key('server-umschalten'), findsOneWidget);
    await tester.enterText(key('server-adresse'), 'relay.anders.de');
    await warte(tester);
    expect(key('server-umschalten'), findsNothing);
    // Und solange die Antwort aussteht, laesst sich nichts daran aendern.
    st.warteAuf = Completer();
    await pruefe(tester, 'relay.beispiel.de');
    expect(tester.widget<TextField>(key('server-adresse')).enabled, isFalse);
    expect(key('server-umschalten'), findsNothing);
    st.warteAuf!.complete();
    await warte(tester);
    expect(tester.widget<TextField>(key('server-adresse')).enabled, isTrue);
    expect(key('server-umschalten'), findsOneWidget);
  });

  testWidgets('"bitdm.net" EINGETIPPT heisst zurueck, beim mitgelieferten nichts', (tester) async {
    await start(tester);
    await oeffneServer(tester);
    await pruefe(tester, 'bitdm.net');
    expect(find.text(en('n_server.schonDa')), findsOneWidget);
    st.server = EigenerServer(Uri.parse('https://relay.beispiel.de'));
    st.melde();
    await pruefe(tester, 'bitdm.net');
    await tester.tap(key('server-frage-ja'));
    await warte(tester);
    expect(st.umgestellt, [null]);
  });

  testWidgets('GEHT ES NICHT, steht da, dass sich nichts geaendert hat', (tester) async {
    await start(tester);
    await oeffneServer(tester);
    st.wirft = StateError('voll');
    await pruefe(tester, 'relay.beispiel.de');
    await druecke(tester, 'server-umschalten');
    await tester.tap(key('server-frage-ja'));
    await warte(tester);
    expect(find.text(en('n_server.fehler')), findsOneWidget);
  });

  testWidgets('IM BROWSER STEHT NUR, WARUM NICHT', (tester) async {
    await start(tester);
    await oeffneServer(tester);
    imBrowserFuerTests = true;
    st.melde();
    await warte(tester);
    expect(key('server-im-browser'), findsOneWidget);
    expect(key('server-adresse'), findsNothing);
    expect(key('server-pruefen'), findsNothing);
  });

  testWidgets('AUCH QUER, SCHMAL UND MIT GROSSER SCHRIFT ist alles zu erreichen', (tester) async {
    for (final g in const [Size(320, 560), Size(740, 340)]) {
      st = _Stand(FakeMessengerCore());
      await start(tester);
      st.server = EigenerServer(Uri.parse('https://ein-ziemlich-langer-name.relay.beispiel.de:8443'));
      await oeffneServer(tester);
      tester.view.physicalSize = g;
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await warte(tester);
      await pruefe(tester, 'relay.beispiel.de');
      await druecke(tester, 'server-umschalten');
      await tester.tap(key('server-frage-ja').hitTestable());
      await warte(tester);
      expect(tester.takeException(), isNull, reason: '$g');
      expect(st.umgestellt, hasLength(1));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    }
  });

  test('KURZ: kein Text ueber dem, was BitDM 3.1 an seiner Stelle erlaubt', () {
    // Rueckfrage 160, alles andere hoechstens 120 (Fehler). Was laenger ist,
    // gehoert in die Hilfe. Die Zeile im Einladungstext liest jemand anderes.
    for (final sprache in ['de', 'en']) {
      for (final MapEntry(key: k, value: text) in texteNServer[sprache]!.entries) {
        final grenze = k.startsWith('n_server.frage') ? 160 : 120;
        expect(text.length, lessThanOrEqualTo(grenze), reason: '$sprache $k');
      }
      expect(textFuer(sprache, 'hilfe.eigenserver.antwort'),
          allOf(contains(textFuer(sprache, 'n_einst.verbindung')), contains(textFuer(sprache, 'n_server.titel'))));
    }
  });

  testWidgets('DIE SUCHE IN DEN EINSTELLUNGEN findet ihn', (tester) async {
    await start(tester);
    await tester.tap(find.text('SETTINGS'));
    await warte(tester);
    await tester.enterText(key('einst-suche'), 'server');
    await warte(tester);
    expect(key('einst-treffer-verbindung-server'), findsOneWidget);
  });

  testWidgets('IM CHAT: ruhig "noch nicht an deinem Server", und nur dort', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(411, 890);
    addTearDown(tester.view.reset);
    final kern = FakeMessengerCore()..simulateExistingIdentity = true;
    st.dispose();
    st = _Stand(kern);
    await tester.runAsync(() async {
      await st.boot();
      while (kern.connectionState == ConnectionState.connecting) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpWidget(BitApp(state: st));
    await warte(tester);
    await tester.pump(const Duration(seconds: 1));
    await oeffneDemoChat(tester);
    final id = st.offeneUnterhaltung!;
    expect(key('hinweis-nicht-am-server'), findsNothing);
    st
      ..server = EigenerServer(Uri.parse('https://relay.beispiel.de'))
      ..fehlen.add(id)
      ..melde();
    await warte(tester);
    expect(
        find.descendant(
            of: key('hinweis-nicht-am-server'), matching: find.text(en('n_server.nochNicht'))),
        findsOneWidget);
    st
      ..fehlen.clear()
      ..melde();
    await warte(tester);
    expect(key('hinweis-nicht-am-server'), findsNothing);
  });

  group('IM EINSTIEG', () {
    final stil = GeraeteStil(
      p: palDark,
      t: (k) => textFuer('de', k),
      text: (g, f, {fett = false}) => TextStyle(fontSize: g, color: f),
      titel: (g, f) => TextStyle(fontSize: g, color: f),
      hinweis: (s, {warnend = true}) => Text(s),
    );

    Future<void> zeige(WidgetTester tester) => tester.pumpWidget(MaterialApp(
        home: Scaffold(body: ServerKnopf(st: st, stil: stil))));

    testWidgets('der Knopf oeffnet dieselbe Wahl und zeigt danach, was gilt', (tester) async {
      await zeige(tester);
      await tester.tap(find.text('Eigener Server'));
      await warte(tester);
      await pruefe(tester, 'relay.beispiel.de');
      await druecke(tester, 'server-umschalten');
      expect(find.text(textFuer('de', 'n_server.frageNeu')), findsOneWidget);
      await tester.tap(key('server-frage-ja'));
      await warte(tester);
      expect(key('server-teilen'), findsNothing, reason: 'noch gibt es keine ID');
      await tester.tap(find.text(textFuer('de', 'close')));
      await warte(tester);
      expect(find.text('Server: relay.beispiel.de'), findsOneWidget);
    });

    testWidgets('im Browser gibt es ihn nicht', (tester) async {
      imBrowserFuerTests = true;
      await zeige(tester);
      expect(find.byType(TextButton), findsNothing);
    });
  });

  testWidgets('EINLADUNG MIT SERVER: der Link darin bleibt der alte', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    try {
      String? kopiert;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform,
          (c) async {
        if (c.method == 'Clipboard.setData') kopiert = (c.arguments as Map)['text'] as String;
        return null;
      });
      await start(tester);
      st.server = EigenerServer(Uri.parse('https://relay.beispiel.de'));
      await oeffneServer(tester);
      await druecke(tester, 'server-teilen');
      expect(kopiert, contains('https://relay.beispiel.de'));
      expect(kopiert!.split(RegExp(r'\s')).where((w) => w.contains('add#')).single,
          einladungsLink(st.meineAdresse));
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 2));
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
