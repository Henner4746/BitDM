// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
// material2_bilder_test.dart: die Bildschirme im Thema "Material" jenseits der Hauptseiten: Einstieg,
// Meine ID, Kontakt hinzufuegen, Blaetter ueber Kontakt und Gruppe, Wallet, Teilen, Fotos, Kamera.
//
//   flutter test test_manuell/material2_bilder_test.dart --dart-define=ZIEL=/tmp/bilder \
//       --dart-define=BITDM_SPRUNGKNOPF=false
//
// NUR=360-hell-100,quer waehlt Lagen, GANG=wallet,ids einzelne Rundgaenge. DIE ZWOELF WOERTER SIND
// ERFUNDEN und ergeben keine gueltige Pruefsumme, die Wallet haengt an einem Server ohne Netz.

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:bitdm/core/teilen.dart' show GeteiltesBild;
import 'package:bitdm/app_state.dart';
import 'package:bitdm/core/einladung_eingang.dart';
import 'package:bitdm/core/fake_messenger_core.dart';
import 'package:bitdm/core/glas.dart';
import 'package:bitdm/core/lock/keystore_factor.dart';
import 'package:bitdm/core/material_farben.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/passwortmanager.dart';
import 'package:bitdm/core/wallet/adresse.dart';
import 'package:bitdm/core/wallet/esplora.dart';
import 'package:bitdm/core/wallet/wallet_ablage.dart';
import 'package:bitdm/kamera_foto_screen.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/glas_schrift.dart';
import 'package:bitdm/oberflaeche/m3_stil.dart';
import 'package:bitdm/qr_scan_screen.dart';
import 'package:bitdm/themen.dart' show bauThemen;
import 'package:camera/camera.dart';
// ignore: depend_on_referenced_packages
import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../test/support/esplora_attrappe.dart';
import '../test/support/n_dialoge_hilfe.dart' show NahfunkAttrappe;
import '../test/support/passwortmanager_attrappe.dart';
import '../test/support/uebungsverlauf.dart';

const _ziel = String.fromEnvironment('ZIEL', defaultValue: '/tmp/material2-bilder');
const _nur = String.fromEnvironment('NUR');
const _gang = String.fromEnvironment('GANG');

const _woerter = [
  'velvet', 'orbit', 'maple', 'cinnamon', 'harbor', 'puzzle', //
  'lantern', 'gravity', 'meadow', 'rocket', 'pepper', 'island',
];
const _wer = 'bitdmdemodora5kq8mw3x7tvb2hrsj4nc9wdy6zfmp2fr';
const _btc = 'bcrt1q6rz28mcfaxtmd6v789l9rrlrusdprr9pz3cppk';

class _Kern extends FakeMessengerCore {
  _Kern({this.leer = false});

  /// Eine leere Chatliste, wie bei einem neuen Menschen.
  bool leer;

  @override
  Future<List<String>> createIdentity() async {
    await super.createIdentity();
    return _woerter;
  }

  @override
  Future<List<String>> getRecoveryPhrase() async => _woerter;

  @override
  Future<List<Contact>> getContacts() async =>
      [for (final k in await super.getContacts()) if (!leer || k.id.toLowerCase() == _wer) k];
}

class _Netz extends EsploraAttrappe {
  _Netz() {
    echo = true;
  }

  @override
  Future<List<Map<String, Object?>>> transaktionen(String a) async => const [];
}

class _Ablage implements SchluesselAblage {
  final daten = <String, String>{};
  @override
  Future<String?> lies(String k) async => daten[k];
  @override
  Future<void> schreibe(String k, String v) async => daten[k] = v;
  @override
  Future<void> loesche(String k) async => daten.remove(k);
}

/// Eine Kamera, die eine gemalte Landschaft zeigt.
class _Kamera extends CameraPlatform {
  @override
  Future<List<CameraDescription>> availableCameras() async => const [
        CameraDescription(name: 'hinten', lensDirection: CameraLensDirection.back, sensorOrientation: 0),
        CameraDescription(name: 'vorn', lensDirection: CameraLensDirection.front, sensorOrientation: 0),
      ];
  @override
  Future<int> createCameraWithSettings(CameraDescription c, MediaSettings s) async => 1;
  @override
  Future<int> createCamera(CameraDescription c, ResolutionPreset? r, {bool enableAudio = false}) async => 1;
  @override
  Future<void> initializeCamera(int id, {ImageFormatGroup imageFormatGroup = ImageFormatGroup.unknown}) async {}
  @override
  Stream<CameraInitializedEvent> onCameraInitialized(int id) => Stream.value(CameraInitializedEvent(
      id, 1920, 1080, ExposureMode.auto, true, FocusMode.auto, true));
  @override
  Stream<CameraErrorEvent> onCameraError(int id) => Stream.fromFuture(Completer<CameraErrorEvent>().future);
  @override
  Stream<CameraClosingEvent> onCameraClosing(int id) => const Stream.empty();
  @override
  Stream<DeviceOrientationChangedEvent> onDeviceOrientationChanged() => const Stream.empty();
  @override
  bool supportsImageStreaming() => true;
  @override
  Stream<CameraImageData> onStreamedFrameAvailable(int id, {CameraImageStreamOptions? options}) =>
      const Stream.empty();
  @override
  Widget buildPreview(int id) => const CustomPaint(painter: _See(), child: SizedBox.expand());
  @override
  Future<void> dispose(int id) async {}
}

/// Ein See am Abend.
class _See extends CustomPainter {
  const _See([this.abend = 0]);
  final int abend;

  @override
  void paint(Canvas canvas, Size g) {
    final (oben, unten) = const [
      (Color(0xFF39527E), Color(0xFFF0A46B)),
      (Color(0xFF2C7DA0), Color(0xFFCFE8EF)),
      (Color(0xFF5B3F72), Color(0xFFF2B5A7)),
    ][abend % 3];
    canvas.drawRect(Offset.zero & g,
        Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, g.height * .55), [oben, unten]));
    canvas.drawCircle(Offset(g.width * .68, g.height * .4), g.shortestSide * .07, Paint()..color = const Color(0xFFFFF2D9));
    final berge = Path()..moveTo(0, g.height * .55);
    for (var x = 0; x <= 24; x++) {
      berge.lineTo(g.width * x / 24, g.height * (.47 + .05 * math.sin(x * 1.3 + abend) + .02 * math.sin(x * 3.1)));
    }
    canvas
      ..drawPath(berge..lineTo(g.width, g.height * .56)..lineTo(0, g.height * .56), Paint()..color = const Color(0xFF2B3347))
      ..drawRect(Rect.fromLTRB(0, g.height * .55, g.width, g.height),
          Paint()..shader = ui.Gradient.linear(Offset(0, g.height * .55), Offset(0, g.height), [unten, const Color(0xFF1D2A3F)]));
  }

  @override
  bool shouldRepaint(_See alt) => alt.abend != abend;
}

Future<void> _schriften() async {
  Future<void> lade(String name, Iterable<File> dateien) async {
    final l = FontLoader(name);
    for (final d in dateien) {
      l.addFont(Future.value(d.readAsBytesSync().buffer.asByteData()));
    }
    await l.load();
  }

  for (final (name, datei) in [
    ('Doto', 'Doto'), ('Chivo Mono', 'ChivoMono'), ('BitDM Symbole', 'NotoSansSymbols2-BitDM'), //
  ]) {
    await lade(name, [File('assets/fonts/$datei.ttf')]);
  }
  final sdk = File(Platform.resolvedExecutable).parent.path.split('/bin/cache/').first;
  final ordner = '$sdk/bin/cache/artifacts/material_fonts';
  for (final name in ['Roboto', 'FlutterTest', 'monospace']) {
    await lade(name, [
      for (final s in ['Regular', 'Medium', 'Bold', 'Light', 'Italic']) File('$ordner/Roboto-$s.ttf')
    ]);
  }
  await lade('MaterialIcons', [File('$ordner/MaterialIcons-Regular.otf')]);
  final emoji = File('$sdk/engine/src/flutter/txt/third_party/fonts/NotoColorEmoji.ttf');
  await lade('BitDM Mathe', [emoji.existsSync() ? emoji : File('assets/fonts/NotoSansMath-BitDM.ttf')]);
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _schriften();
    await GlasSchriften.lade();
    Directory(_ziel).createSync(recursive: true);
  });

  for (final (form, groesse, rand) in [
    ('360', const Size(360, 800), 24.0),
    ('tablet', const Size(1280, 800), 24.0),
    ('320', const Size(320, 568), 0.0),
    ('quer', const Size(800, 360), 0.0),
  ]) {
    for (final dunkel in [false, true]) {
      for (final skala in [1.0, 2.0]) {
        final lage = '$form-${dunkel ? 'dunkel' : 'hell'}-${(skala * 100).round()}';
        if (_nur.isNotEmpty && !_nur.split(',').any(lage.startsWith)) continue;
        for (final (name, gang) in <(String, Future<void> Function(_Buehne))>[
          ('einstieg', _einstieg),
          ('einladung', _einladung),
          ('ids', _ids),
          ('info', _info),
          ('gruppen', _gruppen),
          ('wallet', _wallet),
          ('senden', _senden),
          ('kamera', _kamera),
        ]) {
          if (_gang.isNotEmpty && !_gang.split(',').contains(name)) continue;
          testWidgets('$lage $name', (tester) async {
            final b = _Buehne(tester, lage, groesse, dunkel);
            await b.rahmen(rand, skala, () => gang(b));
          });
        }
      }
    }
  }
}

class _Buehne {
  _Buehne(this.tester, this.lage, this.groesse, this.dunkel);

  final WidgetTester tester;
  final String lage;
  final Size groesse;
  final bool dunkel;
  final k = GlobalKey();
  final ordner = Directory.systemTemp.createTempSync('bitdm-bilder2');
  late AppState st;
  late _Kern kern;

  /// Was der Teilen-Kanal beim naechsten Mal herausgibt, und was die Bildauswahl.
  Map<String, Object?>? geteilt, bilder;

  Future<void> rahmen(double rand, double skala, Future<void> Function() los) async {
    debugDisableShadows = false;
    M3Schrift.familie = 'Roboto';
    M3Stil.gespiegeltImTest = const bool.fromEnvironment('RTL');
    final kante = FakeViewPadding(top: 48, bottom: rand * 2);
    tester.view
      ..devicePixelRatio = 2
      ..physicalSize = groesse * 2
      ..padding = kante
      ..viewPadding = kante;
    tester.platformDispatcher
      ..localesTestValue = const [Locale('de')]
      ..localeTestValue = const Locale('de')
      ..textScaleFactorTestValue = skala
      ..platformBrightnessTestValue = dunkel ? Brightness.dark : Brightness.light;
    final bote = tester.binding.defaultBinaryMessenger;
    bote
      ..setMockMethodCallHandler(const MethodChannel('bitdm/fenster'), (_) async => true)
      ..setMockMethodCallHandler(SystemChannels.platform, (_) async => null)
      ..setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'), (_) async => ordner.path)
      ..setMockMethodCallHandler(const MethodChannel('bitdm/teilen'), (a) async {
        if (a.method != 'hole') return null;
        final g = geteilt;
        geteilt = null;
        return g;
      })
      ..setMockMethodCallHandler(const MethodChannel('bitdm/dateien'),
          (a) async => switch (a.method) { 'waehlenMehrere' => bilder, 'waehlen' => eine, _ => null });
    final kameraVorher = CameraPlatform.instance;
    CameraPlatform.instance = _Kamera();
    Passwortmanager.dieser = AttrappenManager(PmWeg.system);
    anzeigeThema.value = bauThemen().first;
    try {
      await los();
    } finally {
      CameraPlatform.instance = kameraVorher;
      Passwortmanager.dieser = const KeinPasswortmanager();
      Glas.instanz = Glas();
      MaterialFarben.instanz = MaterialFarben();
      tester.view.reset();
      tester.platformDispatcher.clearAllTestValues();
      debugDisableShadows = true;
      try {
        ordner.deleteSync(recursive: true);
      } catch (_) {}
    }
  }

  Future<void> warte([int runden = 4]) async {
    for (var i = 0; i < runden; i++) {
      await tester.runAsync(() async => Future<void>.delayed(const Duration(milliseconds: 25)));
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  /// [neu]: noch keine Identitaet.
  Future<void> starte({bool neu = false, bool voll = true, Einladungseingang? einladungen}) async {
    kern = _Kern(leer: neu)..simulateExistingIdentity = !neu;
    final ablage = _Ablage();
    st = AppState(kern, ablagen: (_) => ablage)
      ..funk = NahfunkAttrappe()
      ..walletAblage = SpeicherWalletAblage()
      ..walletZugang = ((_) => netz);
    Glas.instanz = Glas();
    Glas.instanz.stand.value =
        GlasStand(moeglich: true, eigen: true, hand: true, systemDeckt: true, dunkel: dunkel);
    MaterialFarben.instanz = MaterialFarben();
    MaterialFarben.instanz.stand.value = MaterialStand(dunkel: dunkel);
    await tester.runAsync(() async {
      await st.boot();
      st.einstellungen = st.einstellungen.copyWith(
          sprache: 'de', thema: materialAutoId, entschluesseln: false, materialAngeboten: true,
          hoherKontrast: const bool.fromEnvironment('KONTRAST'));
      await kern.setPreferences(st.einstellungen);
    });
    await tester.pumpWidget(RepaintBoundary(key: k, child: BitApp(state: st, einladungen: einladungen)));
    st.notifyListeners();
    await warte();
    if (!neu && voll) {
      await tester.runAsync(() async {
        verlauf = Uebungsverlauf(st, kern);
        await verlauf.fuelle();
      });
      await warte();
    }
  }

  late Uebungsverlauf verlauf;
  final netz = _Netz();

  /// Was der Dateiwaehler fuer eine einzelne Datei hergibt.
  Map<String, Object?>? eine;

  Future<void> schluss() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 12));
    st.dispose();
  }

  Future<void> bild(String name) async {
    await tester.runAsync(() async {
      final i = await (k.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
      File('$_ziel/$lage-$name.png')
          .writeAsBytesSync((await i.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
    final f = tester.takeException();
    if (f != null) debugPrint('!! $lage $name: ${'$f'.split('\n').first}');
  }

  Finder s(String key) => find.byKey(ValueKey(key));

  /// Tippt, wenn es da ist, und sagt sonst, was fehlt: ein Rundgang soll nicht am ersten Halt enden.
  Future<bool> tippe(Object was, {bool still = false, int runden = 4}) async {
    final f = was is Finder ? was : was is Key ? find.byKey(was) : s('$was');
    // Was weiter unten in einer Liste steht, gibt es noch nicht.
    if (f.evaluate().isEmpty && was is String && find.byType(Scrollable).evaluate().isNotEmpty) {
      final liste = find.byKey(const PageStorageKey('m3-chatliste'));
      for (var i = 0; i < 80 && f.evaluate().isEmpty; i++) {
        final platz = i.isEven && liste.hitTestable().evaluate().isNotEmpty
            ? tester.getCenter(liste)
            : Offset(groesse.width * .6, groesse.height * .7);
        await tester.dragFrom(platz, const Offset(0, -100));
        await warte(1);
      }
    }
    if (f.evaluate().isEmpty) {
      if (!still) debugPrint('?? $lage: $was fehlt');
      return false;
    }
    await Scrollable.ensureVisible(tester.element(f.last), alignment: .5);
    await tester.pump();
    await tester.tap(f.last, warnIfMissed: false);
    await warte(runden);
    return true;
  }

  Finder text(String t) => find.textContaining(RegExp(RegExp.escape(t), caseSensitive: false));

  Future<void> zurueck() async {
    await tester.binding.handlePopRoute();
    await warte();
  }

  /// Rollt den obersten sichtbaren Lauf ans Ende.
  Future<void> rolle(Finder lauf, [double weit = 3000]) async {
    if (lauf.evaluate().isEmpty) return;
    await tester.drag(lauf.last, Offset(0, -weit), warnIfMissed: false);
    await warte(3);
  }

  Finder laufVon(Finder in_) => find.descendant(of: in_, matching: find.byType(Scrollable));

  Future<String> malen(String name, int abend) async {
    final datei = File('${ordner.path}/$name');
    await tester.runAsync(() async {
      final r = ui.PictureRecorder();
      _See(abend).paint(Canvas(r), const Size(640, 480));
      final i = await r.endRecording().toImage(640, 480);
      datei.writeAsBytesSync((await i.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
    return datei.path;
  }

  NavigatorState get navigator => tester.state<NavigatorState>(find.byType(Navigator).first);
}

// ---- Rundgaenge ----

Future<void> _einstieg(_Buehne b) async {
  await b.starte(neu: true);
  await b.bild('a1-schritt1');
  await b.tippe('tor-beim-start');
  await b.bild('a1-schritt1-tor');
  await b.tippe('tor-beim-start');
  await b.tippe('server-beim-start');
  await b.bild('a1-server');
  await b.zurueck();
  await b.tippe('einstieg-woerter');
  await b.bild('a5-wiederherstellen');
  final feld = find.byType(TextField);
  if (feld.evaluate().isNotEmpty) {
    await b.tester.enterText(feld.first, 'velvet orbit mapel cinnamon harbor');
    await b.warte(2);
    await b.bild('a5-wiederherstellen-halb');
    b.tester.view.viewInsets = FakeViewPadding(bottom: b.groesse.height * .36 * 2);
    await b.warte(2);
    await b.bild('a5-wiederherstellen-tastatur');
    b.tester.view.resetViewInsets();
    await b.warte(2);
  }
  await b.zurueck();
  await b.tippe('einstieg-los', runden: 6);
  await b.bild('a2-schritt2');
  await b.rolle(b.laufVon(b.s('schritt-2-lauf')));
  await b.bild('a2-schritt2-unten');
  await b.tippe('woerter-spaeter');
  await b.bild('a3-schritt3');
  await b.tippe('erstkontakt-weiter');
  await b.warte(6);
  await b.bild('a4-karte');
  await b.tippe(b.text('Sichere deine'));
  await b.bild('a4-woerter-dialog');
  await b.tippe('woerter-aufgeschrieben');
  b.kern.leer = false;
  b.st.merkeWoerterGesichert(false);
  await b.tester.runAsync(() async {
    await b.st.unterhaltungOeffnen(
        (await b.kern.getContacts()).firstWhere((c) => c.id.endsWith('q2lx')).id);
    b.st.kontakte = await b.kern.getContacts();
  });
  b.st.notifyListeners();
  await b.warte();
  await b.bild('a6-frage');
  await b.tippe('erinnerung-nein', still: true);
  // Die Wortabfrage aus den Einstellungen.
  await b.tippe('reiter-set');
  await b.tippe('einst-konto');
  await b.tippe('woerter-pruefen');
  await b.bild('a7-abfrage');
  for (var i = 0; i < 3; i++) {
    await b.tippe(
        find.byWidgetPredicate((w) =>
            w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('probe-wahl-$i-')),
        runden: 1);
  }
  await b.bild('a7-abfrage-gewaehlt');
  await b.tippe('probe-liste');
  await b.bild('a7-woerterliste');
  await b.schluss();
}

Future<void> _einladung(_Buehne b) async {
  await b.starte(neu: true, einladungen: Einladungseingang()..nimmId(_wer));
  await b.bild('a1-einladung');
  await b.tippe('einstieg-los', runden: 6);
  await b.tippe('woerter-aufgeschrieben');
  await b.bild('a3-einladung');
  await b.tippe('erstkontakt-senden');
  await b.bild('a3-gesendet');
  await b.schluss();
}

Future<void> _ids(_Buehne b) async {
  await b.starte();
  await b.tippe('reiter-id');
  await b.bild('b1-meine-id');
  await b.rolle(find.byType(Scrollable));
  await b.bild('b1-meine-id-unten');
  await b.tippe('freund-einladen');
  await b.bild('b2-einladen');
  await b.zurueck();
  await b.tippe('reiter-chats');
  await b.tippe(find.bySemanticsLabel('Kontakt hinzufügen'));
  await b.bild('b3-hinzufuegen');
  if (b.s('neue-id').evaluate().isNotEmpty) {
    await b.tester.enterText(b.s('neue-id'), 'falsch');
    await b.warte(1);
    await b.tippe(b.text('Anfrage senden'));
    await b.bild('b3-hinzufuegen-falsch');
    await b.tester.enterText(b.s('neue-id'), 'bitd-mvor-lage-fuer-dora-5kq8-mw3x-7tvb-2hrs-j4nc-9wdy-6zfm-p2ab-cdef');
    await b.warte(2);
    await b.bild('b3-hinzufuegen-id');
    b.tester.view.viewInsets = FakeViewPadding(bottom: b.groesse.height * .36 * 2);
    await b.warte(2);
    await b.bild('b3-hinzufuegen-tastatur');
    b.tester.view.resetViewInsets();
    await b.warte(1);
    await b.tippe(b.text('Anfrage senden'));
    await b.bild('b3-hinzufuegen-gesendet');
  }
  await b.zurueck();
  // Die Attrappe nimmt Anfragen gleich selbst an.
  b.st.kontakte = [
    for (final k in b.st.kontakte)
      k.id.toLowerCase().startsWith('bitdmvorlage')
          ? Contact(id: k.id, state: ContactState.outgoingPending, addedAt: k.addedAt)
          : k,
  ];
  b.st.notifyListeners();
  await b.warte();
  final an = b.st.eigeneAnfragen.firstOrNull;
  await b.tippe('eigene-anfrage-${an?.id}');
  await b.bild('b4-anfrage-blatt');
  await b.zurueck();
  await b.bild('b4-eigene-anfragen');
  await b.schluss();
}

Future<void> _info(_Buehne b) async {
  await b.starte();
  await b.tester.runAsync(() => b.st.setzeEinstellungen(b.st.einstellungen.copyWith(naheAn: true)));
  await b.warte(2);
  await b.tippe('chat-${b.verlauf.ben}');
  await b.tippe('info-knopf');
  await b.bild('c1-info');
  final lauf = b.s('blatt-lauf');
  await b.rolle(lauf, 500);
  await b.bild('c1-info-mitte');
  await b.tippe(b.text('Meinen Code zeigen'));
  await b.bild('c1-info-qr');
  await b.rolle(lauf);
  await b.bild('c1-info-unten');
  await b.tippe(b.text('Als geprüft'));
  await b.bild('c1-info-geprueft');
  await b.tippe(b.text('Name ändern'));
  await b.bild('c2-spitzname');
  await b.schluss();
}

Future<void> _gruppen(_Buehne b) async {
  await b.starte();
  final g = b.st.gruppen.first;
  await b.tippe('chat-${g.id}');
  await b.tippe(find.bySemanticsLabel(RegExp('Chat-Info|Verschlüsselung|Gruppe|Unterhaltung')));
  await b.bild('d1-gruppe');
  await b.rolle(find.byType(Scrollable), 700);
  await b.bild('d1-gruppe-unten');
  await b.tippe(b.text('Umbenennen'), still: true);
  await b.bild('d1-umbenennen');
  await b.tippe(b.text('Abbrechen'), still: true);
  await b.tippe(find.bySemanticsLabel(RegExp('Chat-Info|Verschlüsselung|Gruppe|Unterhaltung')), still: true);
  await b.tippe('mitglied-${g.mitglieder.firstWhere((m) => m != b.st.meineAdresse)}');
  await b.bild('d2-mitglied');
  await b.zurueck();
  await b.zurueck();
  if (b.s('schreibfeld').evaluate().isNotEmpty && b.s('chat-${g.id}').evaluate().isEmpty) await b.zurueck();
  await b.tester.drag(find.byType(Scrollable).first, const Offset(0, -2500), warnIfMissed: false);
  await b.warte(3);
  await b.tippe('gruppe-neu');
  await b.bild('d3-neue-gruppe');
  final wahl = find.byWidgetPredicate((w) =>
      w is CheckboxListTile ||
      w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('wahl-'));
  for (var i = 0; i < 2 && i < wahl.evaluate().length; i++) {
    await b.tester.tap(wahl.at(i), warnIfMissed: false);
    await b.warte(1);
  }
  final feld = find.descendant(of: b.s('eingabe-dialog'), matching: find.byType(TextField));
  if (feld.evaluate().isNotEmpty) await b.tester.enterText(feld.first, 'Radtour');
  await b.warte(2);
  await b.bild('d3-neue-gruppe-gewaehlt');
  await b.zurueck();
  await b.bild('d3-verwerfen');
  await b.tippe('eingabe-verwerfen');
  await b.tester.runAsync(() => b.st.legeVerteilerAn('Nachbarn', [for (final c in b.st.aktiveKontakte.take(4)) c.id]));
  await b.warte();
  for (var i = 0; i < 8; i++) {
    await b.tester.drag(find.byKey(const PageStorageKey('m3-chatliste')), const Offset(0, 300), warnIfMissed: false);
  }
  await b.tippe('verteiler-${b.st.verteiler.first.id}');
  await b.bild('d4-verteiler');
  await b.schluss();
}

Future<void> _wallet(_Buehne b) async {
  await b.starte();
  await b.tippe('reiter-set');
  await b.tippe('wallet-zeile');
  await b.bild('e1-anlegen');
  await b.tippe('wallet-wahl-main', still: true);
  await b.tippe('wallet-wahl-mainnet', still: true);
  await b.rolle(find.byType(Scrollable));
  await b.bild('e1-anlegen-echt');
  await b.tester.runAsync(() async {
    await b.st.legeWalletAn(BitcoinNetz.regtest);
    final a0 = b.st.wallet!.adresse(0, 0);
    b.netz.anzahl[a0] = 1;
    b.netz.muenzen[a0] = [for (var i = 1; i < 4; i++) Utxo('$i$i' * 32, 0, 412000, true)];
    await b.st.aktualisiereWallet();
  });
  await b.warte(4);
  await b.rolle(find.byType(Scrollable), -3000);
  await b.bild('e2-wallet');
  await b.tester.drag(find.byType(CustomScrollView), const Offset(0, -3000), warnIfMissed: false);
  await b.warte();
  await b.bild('e2-wallet-unten');
  await b.tippe('wallet-server-aendern', still: true);
  await b.bild('e3-server');
  await b.zurueck();
  if (b.s('wallet-senden-ziel').evaluate().isNotEmpty) {
    await b.tester.ensureVisible(b.s('wallet-senden-ziel'));
    await b.tester.enterText(b.s('wallet-senden-ziel'), _btc);
    await b.tester.enterText(b.s('wallet-senden-betrag'), '0,0015');
    await b.warte(1);
    await b.bild('e4-senden');
    await b.tippe(b.text('Zahlung vorbereiten'));
    await b.warte(4);
    await b.bild('e4-frage');
    await b.tippe('wallet-jetzt-senden');
    await b.warte(4);
    await b.bild('e4-gesendet');
    await b.tippe('wallet-ergebnis-zu', still: true);
  }
  await b.tippe(b.text('Wörter zeigen'), still: true);
  await b.warte(3);
  await b.bild('e5-woerter');
  await b.zurueck();
  await b.tester.pumpWidget(const SizedBox());
  await b.tester.pump(const Duration(seconds: 12));
  b.st.dispose();

  // Zahlungen im Chat.
  await b.starte();
  await b.tippe('chat-${b.verlauf.ben}');
  await b.tippe('plus-knopf');
  await b.tippe(b.text('Zahlung anfordern'));
  await b.bild('e6-anfordern');
  final feld = find.descendant(of: b.s('eingabe-dialog'), matching: find.byType(TextField));
  if (feld.evaluate().length > 1) {
    await b.tester.enterText(feld.first, 'bc1qcatvy7ed622ax47g3vkq93ch45tcem9lwp0czh');
    await b.warte(2);
    await b.bild('e6-anfordern-gefuellt');
  }
  await b.schluss();
}

Future<void> _senden(_Buehne b) async {
  final fotos = [
    for (final (i, n) in ['See am Abend.png', 'Steg.png', 'Boot.png'].indexed) await b.malen(n, i),
  ];
  final brief = File('${b.ordner.path}/Packliste.pdf')..writeAsBytesSync(List.filled(48000, 7));
  Map<String, Object?> datei(String pfad, String name) =>
      {'pfad': pfad, 'name': name, 'groesse': File(pfad).lengthSync(), 'zettel': pfad};
  b.geteilt = {
    'text': 'https://example.org/wanderkarte',
    'gekuerzt': false,
    'bilder': [
      for (final (i, f) in fotos.indexed)
        datei(File(f).copySync('${b.ordner.path}/${GeteiltesBild.vorsilbe}$i').path, f.split('/').last),
      {...datei(brief.copySync('${b.ordner.path}/${GeteiltesBild.vorsilbe}brief').path, 'Packliste.pdf'), 'bild': false},
    ],
    'uebersprungen': 0,
  };
  await b.starte();
  // Die Bilder kommen von der Platte.
  await b.warte(20);
  await b.bild('f1-teilen');
  if (await b.tippe('teilen-ziel-${b.verlauf.ben}', runden: 12)) await b.bild('f1-teilen-bereit');
  await b.tippe('teilen-verwerfen', still: true);
  if (b.s('schreibfeld').evaluate().isEmpty) await b.tippe('chat-${b.verlauf.ben}');
  await b.tester.enterText(b.s('schreibfeld'), 'Bis gleich am Steg!');
  await b.warte(1);
  b.bilder = {
    'dateien': [for (final f in fotos) {...datei(f, f.split('/').last), 'zettel': f}],
    'ausgelassen': 0,
    'zuViele': 0,
  };
  await b.tippe('plus-knopf');
  await b.tippe(b.text('Fotos auswählen'), runden: 20);
  await b.bild('f2-fotos');
  await b.tippe('foto-abbrechen', still: true);
  b.eine = datei(fotos.first, 'See am Abend.png');
  await b.tippe('plus-knopf');
  await b.tippe(b.text('Foto, einmal ansehen'), runden: 20);
  await b.bild('f2-datei');
  await b.tippe('datei-abbrechen', still: true);
  await b.tippe('plus-knopf');
  await b.tippe(b.text('Umfrage'));
  await b.bild('f3-umfrage');
  await b.zurueck();
  await b.tippe('plus-knopf');
  await b.tippe(b.text('Später senden'));
  await b.bild('f4-datum');
  await b.tippe(find.text('OK'));
  await b.bild('f4-zeit');
  await b.schluss();
}

Future<void> _kamera(_Buehne b) async {
  await b.starte(voll: false);
  Future<void> zeige(String name, Widget seite) async {
    unawaited(b.navigator.push(MaterialPageRoute<void>(builder: (_) => seite)));
    await b.warte(4);
    await b.bild(name);
    b.navigator.pop();
    await b.warte(3);
  }

  QrScanScreen scanner(Future<List<CameraDescription>> Function() kameras) => QrScanScreen(
        titel: 'QR-Code scannen',
        hinweis: 'Halte die Kamera auf den QR-Code.',
        keineKamera: 'Keine Kamera gefunden.',
        keinZugriff: 'BitDM darf die Kamera nicht benutzen.',
        stattdessen: 'Füge die ID stattdessen ein.',
        fremderCode: 'Das ist kein BitDM-Code.',
        abbrechen: 'Abbrechen',
        istGueltig: (_) => false,
        kameras: kameras,
      );
  await zeige('g1-scanner', scanner(availableCameras));
  await zeige('g1-scanner-ohne', scanner(() async => const []));
  await zeige(
      'g2-kamera',
      const KameraFotoScreen(
        hinweis: 'Das Foto landet nicht in deiner Galerie.',
        keineKamera: 'Keine Kamera gefunden.',
        streikt: 'Die Kamera antwortet nicht.',
        abbrechen: 'Abbrechen',
        ausloesen: 'Foto aufnehmen',
        wechseln: 'Kamera wechseln',
      ));
  await b.schluss();
}
