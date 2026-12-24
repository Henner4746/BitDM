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
import 'package:bitdm/core/fenster.dart';
import 'package:bitdm/core/fido/stick_zugang.dart';
import 'package:bitdm/core/geraetespeicher.dart';
import 'package:bitdm/core/lock/key_vault.dart' show UnlockFailedException;
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/messenger_core.dart' show ConnectionState;
import 'package:bitdm/core/models.dart' show MessageStatus;
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/secret_store.dart';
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
      if (await _hole('phase') == 'wieder') {
        await _nachNeustart(tester);
      } else {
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
