// apple_zwei_test.dart — zwei echte BitDM schreiben sich: Mac mit Mac, oder
// iPhone (Simulator) mit Mac.
//
// Kein Lauf von `flutter test`, sondern EIN Bau, der zweimal startet:
//
//   tools/apple_lauf.sh mac      baut, startet Anna und Ben am Mac
//   tools/apple_lauf.sh iphone   Anna im Simulator, Ben am Mac
//
// Wer wer ist, sagt die Umgebung (BITDM_ROLLE = anna oder ben). Die IDs
// tauschen beide ueber tools/apple_treffpunkt.py; dorthin gehen auch die
// Bilder und das Ergebnis, denn aus dem Sandkasten des Macs kaeme eine Datei
// nicht einfach heraus.
//
// ANNA IST DIE GANZE APP: sie startet ueber `main()`, mit dem echten
// Schluesselbund und dem echten Ordner. Ben laeuft aus demselben Programm
// daneben und braucht deshalb einen eigenen Ordner und einen eigenen Eintrag
// im Schluesselbund. Bedient werden beide wie von einem Menschen, ueber die
// Knoepfe.
//
// NIE DER ECHTE RELAY: ohne BITDM_RELAY auf 127.0.0.1 bricht der Lauf ab.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/benachrichtigungen.dart';
import 'package:bitdm/core/fenster.dart';
import 'package:bitdm/core/fido/stick_zugang.dart';
import 'package:bitdm/core/geraetespeicher.dart';
import 'package:bitdm/core/lock/key_vault.dart' show UnlockFailedException;
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/messenger_core.dart' show ConnectionState;
import 'package:bitdm/core/models.dart' show AnhangEintrag, AnhangZustand, MessageStatus;
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/core/sprach_spieler.dart';
import 'package:bitdm/core/sprache.dart';
import 'package:bitdm/core/wallet/wallet_ablage.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/main.dart' as app;
import 'package:bitdm/oberflaeche/home.dart' show Home;
import 'package:flutter/material.dart' hide ConnectionState;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';

import '../test/support/woerter_probe_hilfe.dart';

final _umgebung = Platform.environment;
final _rolle = _umgebung['BITDM_ROLLE'] ?? 'anna';
final _anna = _rolle == 'anna';
final _treff = Uri.parse(_umgebung['BITDM_TREFF'] ?? 'http://127.0.0.1:8613');

// ═════════════════════════════════════════════════════════════ Treffpunkt

final _http = HttpClient();

Future<(int, List<int>)> _ruf(String art, String weg, [List<int>? was]) async {
  final r = await _http.openUrl(art, _treff.resolve(weg));
  if (was != null) r.add(was);
  final a = await r.close();
  final b = BytesBuilder();
  await a.forEach(b.add);
  return (a.statusCode, b.takeBytes());
}

Future<void> _lege(String name, String wert) =>
    _ruf('PUT', '/w/$name', utf8.encode(wert));

Future<String> _hole(String name, {int sekunden = 180}) async {
  final ende = DateTime.now().add(Duration(seconds: sekunden));
  while (DateTime.now().isBefore(ende)) {
    final (code, b) = await _ruf('GET', '/w/$name');
    if (code == 200) return utf8.decode(b);
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }
  throw TimeoutException('$_rolle wartete vergeblich auf "$name"');
}

/// Nach stderr: vom Simulator kommt nur das im Protokoll an, nicht `print`.
void _sag(String s) => stderr.writeln('[$_rolle] $s');

// ════════════════════════════════════════════════════════════════ Bedienung

String _t(String k) => textFuer('de', k);

/// Ein Text der Oberflaeche, egal ob in Grossbuchstaben gezeigt.
Finder _text(String was) => find.byWidgetPredicate((w) {
      final s = w is Text ? (w.data ?? w.textSpan?.toPlainText()) : null;
      return s != null && s.toLowerCase() == was.toLowerCase();
    }, description: 'Text "$was"');

Finder _mit(String teil) => find.byWidgetPredicate((w) {
      final s = switch (w) {
        Text() => w.data ?? w.textSpan?.toPlainText(),
        SelectableText() => w.data ?? w.textSpan?.toPlainText(),
        _ => null,
      };
      return s != null && s.contains(teil);
    }, description: 'Text mit "$teil"');

extension on WidgetTester {
  Future<void> ruhe([int ms = 400]) => pump(Duration(milliseconds: ms));

  Future<void> warte(String worauf, bool Function() b, {int sekunden = 60}) async {
    final ende = DateTime.now().add(Duration(seconds: sekunden));
    while (!b()) {
      if (DateTime.now().isAfter(ende)) {
        await bild('fehler');
        throw TestFailure('$_rolle: "$worauf" kam nicht in $sekunden s');
      }
      await ruhe(200);
    }
    _sag('$worauf: da');
  }

  Future<void> da(Finder f, {int sekunden = 60}) =>
      warte('$f', () => any(f), sekunden: sekunden);

  Future<void> tippe(Finder f) async {
    await da(f);
    await ensureVisible(f.first);
    await ruhe(150);
    await tap(f.first, warnIfMissed: false);
    await ruhe();
  }

  /// Tippt [was] in [feld], ueber denselben Weg wie die Tastatur.
  ///
  /// NICHT `enterText`: das meldet sich mit einer Kennung, die Flutter nur in
  /// Debug-Bauten annimmt. In der Release-Fassung blieb das Feld leer.
  Future<void> gibEin(Finder feld, String was) async {
    await da(feld);
    await tap(feld, warnIfMissed: false);
    await ruhe(200);
    state<EditableTextState>(find.descendant(of: feld, matching: find.byType(EditableText)))
        .userUpdateTextEditingValue(
            TextEditingValue(
                text: was, selection: TextSelection.collapsed(offset: was.length)),
            SelectionChangedCause.keyboard);
    await ruhe();
  }

  /// Ein Bild der Oberflaeche, von Flutter selbst gezeichnet. Der Treffpunkt
  /// macht im selben Augenblick eins vom echten Fenster, wenn er darf.
  Future<void> bild(String name) async {
    // Nach vorn: am Mac liegt sonst das andere BitDM darueber.
    await Fenster.nachVorn();
    await ruhe(600);
    final ansicht = binding.renderViews.first;
    // ignore: invalid_use_of_protected_member
    final lage = ansicht.layer! as OffsetLayer;
    final b = await lage.toImage(
        Offset.zero & (ansicht.size * ansicht.flutterView.devicePixelRatio));
    final png = await b.toByteData(format: ui.ImageByteFormat.png);
    b.dispose();
    await _ruf('PUT', '/bild/$_rolle-$name', png!.buffer.asUint8List());
    _sag('Bild $name');
  }

  AppState get zustand => widget<Home>(find.byType(Home)).state;
}

// ════════════════════════════════════════════════════════════════════ Ben

/// Ben: dieselbe Zusammensetzung wie in main.dart, nur mit eigenem Ordner und
/// eigenem Eintrag im Schluesselbund.
Future<void> _starteBen() async {
  final basis = '${(await getApplicationSupportDirectory()).path}/ben';
  await Directory(basis).create(recursive: true);
  final tresor = VaultSecretStore(
    datei: vaultDateiIn(basis),
    basis: DeviceSecretStore(storage: _bensSpeicher),
    jetzt: () => DateTime.now().millisecondsSinceEpoch,
  );
  final kern = RealMessengerCore(
    secretStore: tresor,
    databasePath: '$basis/bitdm.db',
    relayUri: Uri.parse(app.relayBasis),
    lagerUri: Uri.parse(app.lagerBasis),
  );
  runApp(app.BitApp(
      state: AppState(kern, tresor: tresor, stickZugang: (weg) => stickOeffner(weg)())
        ..verbindungImHintergrund = true));
}

const _bensSpeicher = FlutterSecureStorage(
  iOptions: IOSOptions(accountName: 'bitdm-probe-ben'),
  mOptions: MacOsOptions(
      accountName: 'bitdm-probe-ben', usesDataProtectionKeychain: false),
);

// ═══════════════════════════════════════════════════════════════════ Lauf

Future<void> _einrichten(WidgetTester tester) async {
  await tester.da(_text(_t('create')));
  await tester.bild('01-start');
  await tester.tippe(_text(_t('create')));
  // Die zwoelf Woerter kommen NICHT ins Bild, auch nicht die einer Probe.
  await tester.da(_text(_t('phraseDone')));
  final woerter = List<String>.of(tester.zustand.frischePhrase!);
  await tester.tippe(_text(_t('phraseDone')));
  await beantworteProbe(tester, woerter);
  await tester.tippe(find.byKey(const ValueKey('probe-pruefen')));
  await tester.tippe(find.byKey(const ValueKey('probe-weiter')));
  await tester.da(_text(_t('secureSkip')));
  await tester.bild('02-absichern');
  await tester.tippe(_text(_t('secureSkip')));
  await tester.tippe(find.byKey(const ValueKey('ohne-schutz-weiter')));
  await tester.warte('verbunden',
      () => tester.zustand.verbindung == ConnectionState.online);
  // DIE SPERRE WIRKLICH SETZEN UND LOESEN. Danach bleibt sie aus, sonst waeren
  // die Bilder vom Mac leer.
  final sperre = await Fenster.screenshotSperre(true);
  expect(sperre, Platform.isMacOS && await Fenster.sperreMoeglichAmMac());
  _sag('Screenshot-Sperre wirkt: $sperre');
  await tester.zustand.setzeEinstellungen(
      tester.zustand.einstellungen.copyWith(blockScreenshots: false));
}

Future<void> _schreibe(WidgetTester tester, String text) async {
  final feld = find.descendant(
      of: find.byKey(const ValueKey('eingabezeile')), matching: find.byType(TextField));
  await tester.gibEin(feld.first, text);
  await tester.tippe(find.byKey(const ValueKey('senden-knopf')));
}

Future<void> _oeffneChat(WidgetTester tester, String id) async {
  await tester.warte('Kontakt aktiv', () => tester.zustand.aktiveKontakte.any((k) => k.id == id));
  // Die Frage nach Meldungen kommt mit dem ersten Kontakt; sie laege im Weg.
  // Erlauben muss es ohnehin ein Mensch, im Fenster von macOS.
  final frage = find.byKey(const ValueKey('hinweis-nein'));
  for (var i = 0; i < 10 && !tester.any(frage); i++) {
    await tester.ruhe(300);
  }
  if (tester.any(frage)) {
    await tester.bild('03-frage-meldungen');
    await tester.tippe(frage);
  }
  if (tester.zustand.offeneUnterhaltung == id) return;
  final zeile = find.byKey(ValueKey('chat-$id'));
  final knopf = _text(_t('openChat'));
  // Wer gerade hinzugefuegt hat, hat den Knopf vor sich; sonst die Liste.
  if (!tester.any(zeile) && !tester.any(knopf)) await tester.tippe(_text(_t('chats')));
  await tester.tippe(tester.any(zeile) ? zeile : knopf);
  await tester.ruhe(800);
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('ZWEI BITDM SCHREIBEN SICH', (tester) async {
    var gut = false;
    try {
      final relay = Uri.tryParse(app.relayBasis);
      if (relay == null || relay.host != '127.0.0.1') {
        throw StateError('Test-Relay fehlt: BITDM_RELAY=${app.relayBasis}');
      }
      _anna ? await app.main(const []) : await _starteBen();
      await tester.ruhe(1500);
      await tester.da(find.byType(Home));

      // Vom Treffpunkt und nicht aus der Umgebung: der Simulator reicht die
      // nicht verlaesslich weiter. Deshalb ist Anna auch die Vorgabe.
      switch (await _hole('phase')) {
        case 'wieder':
          await _nachNeustart(tester);
        case 'hand':
          await _vonHand(tester);
        default:
          await _ersterLauf(tester);
      }
      gut = true;
    } catch (e, s) {
      _sag('FEHLER $e\n$s');
      await _lege('fehler-$_rolle', '$e'.replaceAll('\n', ' '));
      rethrow;
    } finally {
      await _lege('ergebnis-$_rolle', gut ? 'gut' : 'schlecht');
      _sag('ERGEBNIS ${gut ? 'gut' : 'schlecht'}');
    }
  }, timeout: const Timeout(Duration(minutes: 8)));
}

Future<void> _ersterLauf(WidgetTester tester) async {
  await _einrichten(tester);
  final st = tester.zustand;
  await _lege('id-$_rolle', st.meineAdresse);
  final andere = await _hole('id-${_anna ? 'ben' : 'anna'}');

  // DER SCHLUESSELBUND HAT IHN WIRKLICH, und die Datenbank ist verschluesselt.
  if (_anna) {
    expect(await DeviceSecretStore().read(), isNotNull,
        reason: 'die Identitaet steht nicht im Schluesselbund');
    await _pruefeSchluesselbund();
  }
  final ordner = (await getApplicationSupportDirectory()).path;
  final db = File(_anna ? '$ordner/bitdm.db' : '$ordner/ben/bitdm.db');
  final kopf = latin1.decode((await db.openRead(0, 16).first));
  expect(kopf.startsWith('SQLite format 3'), isFalse,
      reason: 'die Datenbank liegt im Klartext da');
  _sag('Schluesselbund und Datenbank geprueft: ${db.path}');

  if (_anna) {
    // Kontakt hinzufuegen, wie ein Mensch: Chats, +, ID, senden.
    await tester.tippe(_text(_t('chats')));
    await tester.tippe(_text('+'));
    final feld = find.byWidgetPredicate(
        (w) => w is TextField && w.key != const ValueKey('neuer-name'));
    await tester.gibEin(feld.last, andere);
    await tester.bild('03-hinzufuegen');
    await tester.tippe(_text(_t('sendReq')));
    await tester.warte('Anfrage angenommen',
        () => st.aktiveKontakte.any((k) => k.id == andere),
        sekunden: 120);
    await _oeffneChat(tester, andere);
    await _schreibe(tester, 'Hallo Ben, hier ist BitDM auf ${Platform.isIOS ? 'dem iPhone' : 'dem Mac'}.');
    await tester.da(_mit('Hallo Anna'), sekunden: 120);
    await _schreibe(tester, 'Kommt an. Grüße, Umlaute und 🔐 auch.');
    await tester.warte('zugestellt', () {
      final eigene = st.verlaufVon(andere).where((m) => m.isMine);
      return eigene.length >= 2 &&
          eigene.every((m) => m.status.index >= MessageStatus.delivered.index);
    });
    await _lege('anna-fertig', 'ja');
    await _hole('ben-fertig');
    await tester.bild('04-chat');
  } else {
    await tester.warte('Anfrage da', () => st.offeneAnfragen.any((k) => k.id == andere),
        sekunden: 180);
    await tester.tippe(_text(_t('chats')));
    await tester.bild('03-anfrage');
    await tester.tippe(_text(_t('accept')));
    await _oeffneChat(tester, andere);
    await tester.da(_mit('Hallo Ben'), sekunden: 120);
    await _schreibe(tester, 'Hallo Anna, angekommen!');
    await tester.da(_mit('Umlaute und'), sekunden: 120);
    await tester.bild('04-chat');
    await _lege('ben-fertig', 'ja');
    await _hole('anna-fertig');
  }

  // Einstellungen: was hier fehlt, muss dastehen.
  // Am Telefon verdeckt der Chat die Reiter: erst zurueck.
  if (!tester.any(_text(_t('settings')))) await tester.tippe(_text('‹'));
  await tester.tippe(_text(_t('settings')));
  await tester.ruhe(800);
  await tester.bild('05-einstellungen');
  await tester.ensureVisible(_text(_t('screenshot')).first);
  if (Platform.isIOS) expect(_mit(_t('n_apple.screenshotIphone')), findsWidgets);
  await tester.bild('06-sicherheit');
  if (Platform.isIOS) {
    await tester.ensureVisible(_mit(_t('n_apple.empfangIphone')).first);
    await tester.bild('07-empfang');
  }

  // APP-PASSWORT: der Schluessel wandert aus dem Schluesselbund in das Fach
  // hinter dem Passwort. Nur Anna; Ben soll beim zweiten Lauf ohne aufgehen.
  if (_anna) {
    await st.fuegePasswortHinzu('apfel-probe-9431');
    expect(await DeviceSecretStore().read(), isNull,
        reason: 'der Schluessel liegt trotz Passwort noch offen im Schluesselbund');
    await st.sperreWieder();
    await tester.ruhe(800);
    await tester.bild('08-gesperrt');
    await expectLater(
        st.entsperreMitPasswort('falsch-falsch'), throwsA(isA<UnlockFailedException>()));
    expect(await st.entsperreMitPasswort('apfel-probe-9431'), isTrue);
    await tester.ruhe(800);
    expect(st.gesperrt, isFalse);
  }

  // Zwischenablage: gesetzt, und nach "raeume" wieder leer.
  const ablage = MethodChannel('bitdm/ablage');
  expect(await ablage.invokeMethod<bool>('kopiere', {'text': 'probe-geheim', 'sekunden': 60}), isTrue);
  expect((await Clipboard.getData(Clipboard.kTextPlain))?.text, 'probe-geheim');
  await ablage.invokeMethod<bool>('raeume');
  expect((await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '', isEmpty);
  _sag('Zwischenablage geprueft');
}

/// Ueberschreiben und zweimal loeschen: daran scheiterte der Mac bis
/// flutter_secure_storage_darwin 0.4.1 (pubspec.yaml, dependency_overrides).
Future<void> _pruefeSchluesselbund() async {
  const probe = FlutterSecureStorage(
    iOptions: IOSOptions(accountName: 'bitdm-probe-bund'),
    mOptions: MacOsOptions(
        accountName: 'bitdm-probe-bund', usesDataProtectionKeychain: false),
  );
  final s = DeviceSecretStore(storage: probe);
  await s.delete();
  await s.write(Uint8List.fromList(List.filled(16, 1)));
  await s.write(Uint8List.fromList(List.filled(16, 2)));
  expect(await s.read(), everyElement(2));
  await s.delete();
  await s.delete();
  expect(await s.read(), isNull);
}

/// Zweiter Start auf denselben Daten: ohne Einrichtung wieder da, und die
/// Leitung steht. Danach raeumt der Lauf hinter sich auf.
Future<void> _nachNeustart(WidgetTester tester) async {
  final st = tester.zustand;
  if (_anna) {
    await tester.warte('gesperrt nach Neustart', () => st.gesperrt);
    await tester.bild('09-neustart-gesperrt');
    expect(await st.entsperreMitPasswort('apfel-probe-9431'), isTrue);
  }
  await tester.warte('Identitaet wieder da', () => st.hatIdentitaet && !st.gesperrt);
  await tester.warte('verbunden', () => st.verbindung == ConnectionState.online);
  final andere = st.aktiveKontakte.single.id;
  await _oeffneChat(tester, andere);
  await tester.da(_mit(_anna ? 'Hallo Anna' : 'Hallo Ben'));
  await tester.bild('10-nach-neustart');

  await st.allesLoeschen();
  await tester.ruhe(1000);
  expect(st.hatIdentitaet, isFalse);
  final speicher = _anna ? geraeteSchluesselspeicher : _bensSpeicher;
  // Nicht `readAll`: das kann der Anmelde-Schluesselbund am Mac nicht (-50).
  expect(await DeviceSecretStore(storage: speicher).read(), isNull,
      reason: 'die Identitaet liegt noch im Schluesselbund');
  expect(await GeraeteWalletAblage(speicher: speicher).lies(), isNull);
  await tester.bild('11-geloescht');
}

// ═══════════════════════════════════════════ Von Hand (BITDM_PHASEN=hand)

/// Echte Tastendruecke an dieses BitDM, siehe tools/apple_tasten.swift.
Future<void> _tasten(WidgetTester tester, String art, String was, {int danach = 900}) async {
  final (code, b) = await _ruf('PUT', '/tasten/$art-$pid', utf8.encode(was));
  if (code != 200) throw TestFailure('Tasten "$art": ${utf8.decode(b)}');
  if (danach > 0) await tester.ruhe(danach);
}

/// OHNE FENSTER ZEICHNET FLUTTER NICHT, und `pump` wartet dann fuer immer. Also
/// nach der Uhr.
Future<void> _uhr(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

Future<void> _warteOhneBild(String worauf, bool Function() b) async {
  for (var i = 0; i < 300 && !b(); i++) {
    await _uhr(200);
  }
  if (!b()) throw TestFailure('$_rolle: "$worauf" kam nicht in 60 s');
  _sag('$worauf: da');
}

/// Was die Tastatur allein nicht zeigt: Tippen mit echten Tasten, Foto und Datei
/// durch Apples Dialoge, eine Meldung bei verkleinertem Fenster.
///
/// EIN SCHRITT, DER SCHEITERT, HAELT DIE ANDEREN NICHT AUF: ob der Mac entsperrt
/// ist und Meldungen erlaubt sind, liegt nicht am Lauf. Am Ende steht, was ging.
Future<void> _vonHand(WidgetTester tester) async {
  final schlecht = <String>[];
  Future<void> schritt(String name, Future<void> Function() tun) async {
    try {
      await tun();
      _sag('SCHRITT gut: $name');
    } catch (e) {
      schlecht.add(name);
      _sag('SCHRITT SCHLECHT: $name: ${'$e'.split('\n').first}');
      await tester.bild('fehler-${schlecht.length}');
    }
  }

  await _einrichten(tester);
  final st = tester.zustand;
  await _lege('id-$_rolle', st.meineAdresse);
  if (_anna) await _lege('gegenueber', Platform.isIOS ? 'iphone' : 'mac');
  final andere = await _hole('id-${_anna ? 'ben' : 'anna'}');
  final probe = await _hole('probe');
  if (_anna) {
    await tester.tippe(_text(_t('chats')));
    await tester.tippe(_text('+'));
    await tester.gibEin(
        find.byWidgetPredicate(
            (w) => w is TextField && w.key != const ValueKey('neuer-name')).last,
        andere);
    await tester.tippe(_text(_t('sendReq')));
  } else {
    await tester.warte('Anfrage da', () => st.offeneAnfragen.any((k) => k.id == andere),
        sekunden: 180);
    await tester.tippe(_text(_t('chats')));
    await tester.tippe(_text(_t('accept')));
  }
  await _oeffneChat(tester, andere);
  bool hat(String text) => st.verlaufVon(andere).any((m) => m.text == text);
  List<AnhangEintrag> anhaenge() => (st.anhaenge[andere] ?? const {}).values.toList();

  const getippt = 'Grüße aus Köln: ÄÖÜ äöüß, 5 € & "é" @ 100 %?';
  const mehrzeilig = 'erste Zeile\nzweite Zeile';
  const eingefuegt = 'Eingefügt: Zürich 🔐';

  if (_anna && Platform.isIOS) {
    await _vonHandIphone(tester, st, andere, schritt);
  } else if (_anna) {
    final feld = find.byKey(const ValueKey('schreibfeld'));
    String steht() => tester.widget<TextField>(feld).controller!.text;
    await Fenster.nachVorn();
    await tester.tippe(feld);
    await schritt('Tippen mit Umlauten', () async {
      await _tasten(tester, 'text', getippt);
      expect(steht(), getippt);
      await tester.bild('21-getippt');
    });
    await schritt('Eingabetaste sendet', () async {
      await _tasten(tester, 'taste', 'return');
      expect(steht(), isEmpty);
      expect(hat(getippt), isTrue);
    });
    await schritt('Umschalt und Eingabe: neue Zeile', () async {
      await _tasten(tester, 'text', 'erste Zeile');
      await _tasten(tester, 'taste', 'shift+return');
      await _tasten(tester, 'text', 'zweite Zeile');
      expect(steht(), mehrzeilig);
      await _tasten(tester, 'taste', 'return');
      expect(hat(mehrzeilig), isTrue);
    });
    await schritt('Einfuegen mit Cmd+V', () async {
      await _tasten(tester, 'einfuegen', eingefuegt);
      expect(steht(), eingefuegt);
      await _tasten(tester, 'taste', 'return');
      expect(hat(eingefuegt), isTrue);
    });

    Future<void> waehle(String punkt, String datei) async {
      await tester.tippe(find.descendant(
          of: find.byKey(const ValueKey('eingabezeile')), matching: find.text('+')));
      await tester.tippe(_text(_t(punkt)));
      await tester.ruhe(2500);
      await _tasten(tester, 'dialog', '$probe/$datei', danach: 1500);
    }

    for (final foto in ['Foto.jpg', 'Foto.heic']) {
      await schritt('Foto waehlen und senden: $foto', () async {
        final vorher = anhaenge().length;
        await waehle('fotos.auswaehlen', foto);
        await tester.da(find.byKey(const ValueKey('foto-vorschau')), sekunden: 15);
        await tester.ruhe(1200);
        await tester.bild('22-${foto.replaceAll('.', '-')}');
        await tester.tippe(find.byKey(const ValueKey('foto-senden')));
        await tester.warte('$foto hinaus', () => anhaenge().length > vorher);
      });
    }
    await schritt('Datei waehlen und senden', () async {
      final vorher = anhaenge().length;
      await waehle('attach', 'Prüfung Größe.txt');
      await tester.da(find.byKey(const ValueKey('datei-senden')), sekunden: 15);
      await tester.bild('22-Datei');
      await tester.tippe(find.byKey(const ValueKey('datei-senden')));
      await tester.warte('Datei hinaus', () => anhaenge().length > vorher, sekunden: 30);
    });
    await schritt('Sprachnachricht senden', () async {
      final vorher = anhaenge().length;
      await waehle('attach', 'Sprachnachricht-20261224-120000.m4a');
      await tester.tippe(find.byKey(const ValueKey('datei-senden')));
      await tester.warte('Sprachnachricht hinaus', () => anhaenge().length > vorher, sekunden: 30);
    });
    if (await _hole('mikrofon') == 'ja') await _nimmAuf(tester, st, andere, schritt);
    await schritt('Sicherung speichern', () async {
      ({String wo, bool geprueft})? fertig;
      unawaited(st.sichere().then((w) => fertig = w ?? (wo: 'abgebrochen', geprueft: false)));
      await tester.ruhe(4000);
      await _tasten(tester, 'dialog', '$probe/ziel');
      await tester.warte('Sicherung liegt da', () => fertig != null, sekunden: 30);
      _sag('gespeichert: $fertig');
      expect(fertig!.wo, startsWith('$probe/ziel/'));
      expect(fertig!.geprueft, isTrue);
    });
    await _lege('anhaenge', '${anhaenge().length}');
    await tester.bild('23-gesendet');
    await _hole('ben-fertig', sekunden: 300);

    // MELDUNG: das Fenster geht ins Dock, dann schreibt Ben.
    //
    // AUSGEBLENDET STATT VERKLEINERT: mit Stage Manager geht kein Fenster ins
    // Dock, auch ein fremdes nicht. Der Weg danach ist derselbe.
    await schritt('Ausgeblendet (Cmd+H): empfaengt und gilt als weggelegt', () async {
      // Nur nachsehen. Erlauben muss es ein Mensch, im Fenster von macOS.
      final darf = await Benachrichtigungen.instanz.darfMelden();
      _sag('Meldungen erlaubt: $darf');
      expect(darf, isNotNull, reason: 'der Benachrichtigungsdienst ging nicht auf');
      // Ohne Fokus nimmt ein Programm keine Menuetasten, und eben war Ben vorn.
      await Fenster.nachVorn();
      await tester.ruhe(1000);
      await _tasten(tester, 'taste', 'cmd+h', danach: 0);
      await _uhr(1500);
      _sag('Zustand ausgeblendet: ${WidgetsBinding.instance.lifecycleState}');
      expect(st.weggelegt, isTrue, reason: 'sonst greift die Sperrfrist nicht');
      await _lege('anna-verkleinert', 'ja');
      await _warteOhneBild('Nachricht ausgeblendet empfangen', () => hat('Bist du da?'));
      expect(st.verbindung, ConnectionState.online);
      expect(st.ungelesen[andere], 1, reason: 'gelesen, ohne dass jemand hinsah');
      if (darf != true) _sag('OHNE MELDUNG: die muss ein Mensch erst erlauben');
    });
    await _lege('anna-verkleinert', 'ja');
    await Fenster.nachVorn();
    await _uhr(1500);
    await tester.ruhe(500);
    await schritt('Fenster kommt zurueck, Nachricht gelesen', () async {
      expect(st.weggelegt, isFalse);
      expect(st.ungelesen[andere], isNull);
      await tester.bild('24-zurueck');
    });
    // MENUELEISTE: Fenster zu heisst nicht beendet (macos/Runner/Menueleiste.swift).
    await schritt('Fenster zu: BitDM bleibt in der Menueleiste und empfaengt', () async {
      await _tasten(tester, 'taste', 'cmd+w', danach: 0);
      await _uhr(1500);
      await _tasten(tester, 'leiste', 'da', danach: 0);
      expect(st.weggelegt, isTrue, reason: 'sonst greift die Sperrfrist nicht');
      await _lege('anna-zu', 'ja');
      await _warteOhneBild('Nachricht ohne Fenster empfangen', () => hat('Und jetzt?'));
      expect(st.verbindung, ConnectionState.online);
      expect(st.ungelesen[andere], 1);
    });
    await _lege('anna-zu', 'ja');
    await Fenster.nachVorn();
    await _uhr(1500);
    await tester.ruhe(500);
    await schritt('Fenster kommt aus der Menueleiste zurueck', () async {
      expect(st.weggelegt, isFalse);
      expect(st.ungelesen[andere], isNull);
      await _tasten(tester, 'text', 'wieder da');
      expect(steht(), 'wieder da');
      await tester.bild('25-aus-der-leiste');
    });
    await schritt('Schalter aus, waehrend das Fenster zu ist: es kommt zurueck', () async {
      await _tasten(tester, 'leiste', 'weg');
      await _tasten(tester, 'taste', 'cmd+w', danach: 0);
      await _uhr(1500);
      await _tasten(tester, 'leiste', 'da', danach: 0);
      await Fenster.menueleiste(an: false, oeffnen: 'auf', beenden: 'zu');
      await _uhr(1500);
      await _tasten(tester, 'leiste', 'weg', danach: 0);
      expect(st.weggelegt, isFalse);
    });
  } else if (await _hole('gegenueber') == 'iphone') {
    await _benMitIphone(tester, st, andere, schritt);
  } else {
    for (final text in [getippt, mehrzeilig, eingefuegt]) {
      await schritt('angekommen: ${text.split('\n').first}',
          () => tester.warte(text, () => hat(text), sekunden: 90));
    }
    final zahl = int.parse(await _hole('anhaenge', sekunden: 300));
    await schritt('$zahl Anhaenge empfangen', () async {
      await tester.warte('angekuendigt', () => anhaenge().length >= zahl);
      for (final a in anhaenge()) {
        if (a.zustand == AnhangZustand.angekuendigt) await st.anhangHolen(andere, a.messageId);
      }
      await tester.warte('geholt', () => anhaenge().every((a) => a.zustand == AnhangZustand.da));
      await tester.ruhe(1500);
      await tester.bild('30-empfangen');
    });
    await schritt('Sprachnachricht abspielen', () => _spieleAb(tester, st, anhaenge()));
    for (final a in anhaenge()) {
      if (sprachName.hasMatch(a.name)) continue;
      await schritt('Oeffnen: ${a.name}', () async {
        expect(await st.anhangOeffnen(a), isTrue);
        await tester.ruhe(1500);
      });
      await Fenster.nachVorn();
      await schritt('Speichern: ${a.name}', () async {
        final wo = st.anhangSpeichern(a);
        await tester.ruhe(2500);
        await _tasten(tester, 'dialog', '$probe/ziel');
        String? ort;
        unawaited(wo.then((w) => ort = w ?? 'abgebrochen'));
        await tester.warte('gespeichert', () => ort != null, sekunden: 15);
        _sag('gespeichert: $ort');
        expect(ort, startsWith('$probe/ziel/'));
      });
    }
    await _lege('ben-fertig', 'ja');
    await _hole('anna-verkleinert');
    await _schreibe(tester, 'Bist du da?');
    await _hole('anna-zu');
    await _schreibe(tester, 'Und jetzt?');
    await _hole('ergebnis-anna');
  }
  expect(schlecht, isEmpty);
}

/// Spielt die empfangene Sprachnachricht wirklich ab: laeuft, haelt an, laeuft
/// schneller weiter und hoert von selbst auf (apple/SprachKanal.swift).
Future<void> _spieleAb(WidgetTester tester, AppState st, List<AnhangEintrag> alle) async {
  expect(st.spracheMoeglich, isTrue);
  final a = alle.lastWhere((a) => sprachName.hasMatch(a.name));
  final klar = (await st.anhangAlsDatei(a.chatId, a.messageId))!;
  final spieler = SprachSpieler();
  try {
    expect(await spieler.spiele(a.messageId, klar), isTrue);
    await tester.ruhe(900);
    final da = spieler.stand;
    _sag('Sprachnachricht: ${spieler.dauer.inMilliseconds} ms, nach 0,9 s bei ${da.inMilliseconds}');
    expect(spieler.dauer.inMilliseconds, greaterThan(1500));
    expect(da.inMilliseconds, greaterThan(200));
    await spieler.pauseOderWeiter();
    await tester.ruhe(300);
    final steht = (await Sprache.stand())!.stand;
    await tester.ruhe(700);
    expect((await Sprache.stand())!.stand, steht, reason: 'laeuft trotz Pause');
    await spieler.naechstesTempo();
    await spieler.naechstesTempo();
    await spieler.pauseOderWeiter();
    await tester.warte('zu Ende gespielt', () => !spieler.istDran(a.messageId), sekunden: 15);
  } finally {
    await spieler.halt();
    spieler.dispose();
    await st.gibAnhangFrei(klar);
  }
}

/// iPhone und Mac tauschen Fotos, eine Datei und eine Sprachnachricht.
///
/// NUR DIE AUSWAHL IST VORGEGEBEN: Apples Fotowahl laesst sich im Simulator
/// nicht fernsteuern. Die Dateien liegen im Ordner der App
/// (tools/apple_lauf.sh), alles dahinter ist der echte Weg.
void _gibVor(WidgetTester tester, File Function() naechste) {
  const kanal = MethodChannel('bitdm/dateien');
  const c = StandardMethodCodec();
  final bote = tester.binding.defaultBinaryMessenger;
  bote.setMockMessageHandler(kanal.name, (roh) async {
    final ruf = c.decodeMethodCall(roh);
    Map<String, Object?> eine() {
      final f = naechste();
      return {
        'pfad': f.path,
        'name': f.uri.pathSegments.last,
        'groesse': f.lengthSync(),
        'zettel': 'probe',
        'kopiert': false,
      };
    }

    return switch (ruf.method) {
      'waehlen' => c.encodeSuccessEnvelope(eine()),
      'waehlenMehrere' => c.encodeSuccessEnvelope(
          {'dateien': [eine()], 'ausgelassen': 0, 'zuViele': 0}),
      _ => await bote.delegate.send(kanal.name, roh),
    };
  });
}

typedef _Schritt = Future<void> Function(String name, Future<void> Function() tun);

Future<void> _vonHandIphone(
    WidgetTester tester, AppState st, String andere, _Schritt schritt) async {
  final ordner = '${(await getApplicationDocumentsDirectory()).path}/probe';
  late String datei;
  _gibVor(tester, () => File('$ordner/$datei'));
  List<AnhangEintrag> anhaenge() => (st.anhaenge[andere] ?? const {}).values.toList();
  Future<void> plus(String punkt, String name) async {
    datei = name;
    await tester.tippe(find.descendant(
        of: find.byKey(const ValueKey('eingabezeile')), matching: find.text('+')));
    await tester.tippe(_text(_t(punkt)));
  }

  for (final foto in ['Foto.jpg', 'Foto.heic']) {
    await schritt('Foto senden: $foto', () async {
      final vorher = anhaenge().length;
      await plus('fotos.auswaehlen', foto);
      await tester.da(find.byKey(const ValueKey('foto-senden')), sekunden: 20);
      await tester.ruhe(1000);
      await tester.bild('40-${foto.replaceAll('.', '-')}');
      await tester.tippe(find.byKey(const ValueKey('foto-senden')));
      await tester.warte('$foto hinaus', () => anhaenge().length > vorher);
    });
  }
  await schritt('Datei senden', () async {
    final vorher = anhaenge().length;
    await plus('attach', 'Datei.txt');
    await tester.tippe(find.byKey(const ValueKey('datei-senden')));
    await tester.warte('Datei hinaus', () => anhaenge().length > vorher);
  });
  await schritt('Sprachnachricht senden und hier abspielen', () async {
    final vorher = anhaenge().length;
    await plus('attach', 'Sprachnachricht-20261224-120000.m4a');
    await tester.tippe(find.byKey(const ValueKey('datei-senden')));
    await tester.warte('hinaus', () => anhaenge().length > vorher);
    await _spieleAb(tester, st, anhaenge());
  });
  if (await _hole('mikrofon') == 'ja') await _nimmAuf(tester, st, andere, schritt);
  await _lege('anhaenge', '${anhaenge().length}');
  await tester.bild('42-gesendet');
  await _hole('ben-geschickt', sekunden: 300);
  await schritt('Foto vom Mac empfangen und oeffnen', () async {
    AnhangEintrag? neu() => anhaenge().where((a) => a.senderId == andere).firstOrNull;
    await tester.warte('angekuendigt', () => neu() != null);
    if (neu()!.zustand == AnhangZustand.angekuendigt) {
      await st.anhangHolen(andere, neu()!.messageId);
    }
    await tester.warte('geholt', () => neu()!.zustand == AnhangZustand.da);
    await tester.ruhe(1200);
    await tester.bild('43-empfangen');
    expect(await st.anhangOeffnen(neu()!), isTrue);
    // Apples Vorschau liegt jetzt darueber, Flutter zeichnet nicht.
    await _uhr(2500);
    await _ruf('PUT', '/bild/anna-44-vorschau', const []);
  });
}

/// Nimmt wirklich auf (BITDM_MIKROFON=ja). Braucht einen Menschen, der das
/// Mikrofon am Mac erlaubt; der Simulator benutzt dasselbe.
Future<void> _nimmAuf(WidgetTester tester, AppState st, String andere, _Schritt schritt) async {
  List<AnhangEintrag> anhaenge() => (st.anhaenge[andere] ?? const {}).values.toList();
  await schritt('Sprachnachricht aufnehmen und senden', () async {
    expect(st.spracheMoeglich, isTrue);
    expect(await Sprache.rechte(), 'ja');
    final vorher = anhaenge().length;
    await tester.tippe(
        find.byWidgetPredicate((w) => '${w.runtimeType}' == '_AufnahmeKnopf'));
    await tester.ruhe(3000);
    await tester.bild('41-aufnahme');
    await tester.tippe(find.byKey(const ValueKey('mikro-laeuft')));
    await tester.warte('Aufnahme hinaus', () => anhaenge().length > vorher);
  });
}

Future<void> _benMitIphone(
    WidgetTester tester, AppState st, String andere, _Schritt schritt) async {
  final probe = await _hole('probe');
  List<AnhangEintrag> anhaenge() => (st.anhaenge[andere] ?? const {}).values.toList();
  final zahl = int.parse(await _hole('anhaenge', sekunden: 400));
  await schritt('$zahl Anhaenge vom iPhone', () async {
    expect(zahl, greaterThanOrEqualTo(4));
    await tester.warte('angekuendigt', () => anhaenge().length >= zahl);
    for (final a in anhaenge()) {
      if (a.zustand == AnhangZustand.angekuendigt) await st.anhangHolen(andere, a.messageId);
    }
    await tester.warte('geholt', () => anhaenge().every((a) => a.zustand == AnhangZustand.da));
    await tester.ruhe(1200);
    await tester.bild('45-vom-iphone');
  });
  await schritt('Sprachnachricht vom iPhone abspielen',
      () => _spieleAb(tester, st, anhaenge()));
  await schritt('Foto zurueck ans iPhone', () async {
    final vorher = anhaenge().length;
    // Aus dem eigenen Ordner: ohne Dialog darf BitDM im Sandkasten nur dorthin.
    final (code, b) = await _ruf('GET', '/w/foto');
    expect(code, 200);
    final f = File('${(await getApplicationSupportDirectory()).path}/ben/Zurueck.jpg');
    await f.writeAsBytes(b);
    _gibVor(tester, () => f);
    await tester.tippe(find.descendant(
        of: find.byKey(const ValueKey('eingabezeile')), matching: find.text('+')));
    await tester.tippe(_text(_t('fotos.auswaehlen')));
    await tester.tippe(find.byKey(const ValueKey('foto-senden')));
    await tester.warte('hinaus', () => anhaenge().length > vorher);
  });
  _sag('Probeordner: $probe');
  await _lege('ben-geschickt', 'ja');
  await _hole('ergebnis-anna', sekunden: 200);
}
