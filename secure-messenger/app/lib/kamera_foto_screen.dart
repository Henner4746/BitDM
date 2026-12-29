// kamera_foto_screen.dart — ein Foto aufnehmen, um es zu schicken.
//
// Dasselbe Kamerapaket wie beim QR-Scan (qr_scan_screen.dart), nur mit
// Ausloeser statt Bildstrom. Das Foto bleibt auf dem Geraet, bis der Nutzer
// in der Vorschau "Senden" drueckt. Dann geht es den Weg jedes Anhangs:
// Metadaten raus, neutraler Name, verschluesselt (AppState.anhangSenden).
// Danach wird die Aufnahme geloescht — gesendet oder nicht (home/fotos.dart).
//
// WO ES DIE KAMERA GIBT: in der Android-App und auf dem iPhone. Das Paket camera bringt fuer
// Windows, Linux und den Mac keine Umsetzung mit (camera_windows ist nicht
// eingebunden, fuer die anderen beiden gibt es keine), und im Browser fehlt der Anhang-Weg
// ganz. Dort zeigt das Plus-Menue den Punkt gar nicht erst
// ([kameraFotoMoeglich]).

import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;

import 'core/zwischenordner.dart';
import 'oberflaeche/apple_bogen.dart';
import 'oberflaeche/m3_schwarz.dart';
import 'oberflaeche/m3_stil.dart';
import 'oberflaeche/m3_teile.dart';
import 'oberflaeche/systemschrift.dart';

/// Ob es hier eine Kamera gibt, die BitDM bedienen kann: fuer "Foto aufnehmen"
/// und den QR-Scanner. In der Android-App und auf dem iPhone.
///
/// [imBrowser] MUSS zuerst geprueft werden: im Browser auf einem Android-
/// Telefon meldet defaultTargetPlatform android (siehe Dateien.auswahlFehltAuf).
bool kameraFotoMoeglich({bool imBrowser = kIsWeb, TargetPlatform? plattform}) =>
    !imBrowser &&
    switch (plattform ?? defaultTargetPlatform) {
      TargetPlatform.android || TargetPlatform.iOS => true,
      _ => false,
    };

/// So nennt camera_android_camerax eine Aufnahme im Zwischenspeicher der App:
/// `File.createTempFile("CAP", ".jpg", cacheDir)` (ImageCaptureProxyApi). Die
/// Zahl dahinter kann unter Android negativ sein. Auf dem iPhone heisst sie
/// "CAP_<UUID>.jpg" (DefaultCamera.swift, getTemporaryFilePath).
final _kameraRest = RegExp(r'^CAP(-?\d+|_[0-9A-Fa-f-]{36})\.(jpg|heic|heif)$');

/// Wo die Aufnahmen auf dem iPhone landen: `tmp/camera/pictures`, NICHT im
/// Zwischenspeicher, den path_provider nennt (das ist dort Library/Caches).
Directory iphoneKameraOrdner() =>
    Directory('${Directory.systemTemp.path}/camera/pictures');

/// Loescht Aufnahmen, die ein frueherer Lauf liegen liess — etwa weil die App
/// zwischen Aufnehmen und Senden beendet wurde. Sie liegen unverschluesselt
/// und MIT ihren Metadaten im Zwischenspeicher; dort haben sie nichts
/// verloren. Rueckgabe: wie viele es waren. Wirft nie.
///
/// Nur aufrufen, solange kein Anhang hinausgeht: eine Aufnahme, die gerade
/// gesendet wird, sieht genauso aus.
Future<int> raeumeKameraResteAuf([Directory? ordner]) async {
  var weg = 0;
  try {
    final d = ordner ??
        (defaultTargetPlatform == TargetPlatform.iOS
            ? iphoneKameraOrdner()
            : await zwischenordner());
    await for (final e in d.list(followLinks: false)) {
      if (e is! File) continue;
      if (!_kameraRest.hasMatch(e.uri.pathSegments.last)) continue;
      try {
        await e.delete();
        weg++;
      } catch (_) {
        // Liegt fest — beim naechsten Mal.
      }
    }
  } catch (_) {
    // Kein Zwischenspeicher, kein Zugriff: dann gibt es auch nichts zu tun.
  }
  return weg;
}

/// Gibt den Pfad der Aufnahme zurueck, oder null, wenn abgebrochen wurde.
///
/// Wer einen Pfad bekommt, ist fuer die Datei verantwortlich und loescht sie,
/// sobald sie nicht mehr gebraucht wird.
class KameraFotoScreen extends StatefulWidget {
  const KameraFotoScreen({
    super.key,
    required this.hinweis,
    required this.keineKamera,
    required this.streikt,
    required this.abbrechen,
    required this.ausloesen,
    required this.wechseln,
  });

  final String hinweis;
  final String keineKamera;

  /// Es gibt eine Kamera, und BitDM darf sie benutzen, aber es ging schief.
  final String streikt;
  final String abbrechen;

  /// Fuer den Bildschirmleser: der Ausloeser ist ein Kreis ohne Text.
  final String ausloesen;
  final String wechseln;

  @override
  State<KameraFotoScreen> createState() => _KameraFotoScreenState();
}

class _KameraFotoScreenState extends State<KameraFotoScreen> {
  CameraController? _kamera;
  List<CameraDescription> _kameras = const [];
  int _welche = 0;
  bool _nimmtAuf = false;
  String? _fehler;

  /// Die letzte Aufnahme kam nicht zustande; steht statt des Hinweises oben.
  bool _misslungen = false;

  @override
  void initState() {
    super.initState();
    unawaited(_starte());
  }

  Future<void> _starte() async {
    try {
      final kameras = await availableCameras();
      if (kameras.isEmpty) {
        if (mounted) setState(() => _fehler = widget.keineKamera);
        return;
      }
      _kameras = kameras;
      // Die hintere zuerst: Fotos fuer andere macht man meist von etwas,
      // nicht von sich.
      final hinten =
          kameras.indexWhere((c) => c.lensDirection == CameraLensDirection.back);
      await _oeffne(hinten < 0 ? 0 : hinten);
    } on CameraException catch (e) {
      _zeigeFehler(e);
    } catch (_) {
      // Kein Kamera-Plugin (etwa MissingPluginException): dasselbe wie
      // keine Kamera, nicht ein Absturz.
      if (mounted) setState(() => _fehler = widget.keineKamera);
    }
  }

  Future<void> _oeffne(int welche) async {
    final alt = _kamera;
    if (mounted) setState(() => _kamera = null);
    await alt?.dispose();
    // HOHE AUFLOESUNG, anders als beim QR-Scan: hier ist das Bild das
    // Ergebnis. ultraHigh (bis 3840x2160) und nicht max — das waeren bei
    // manchen Telefonen 50 Megapixel und Dateien weit ueber dem, was die
    // Bereinigung im Speicher zerlegt (AppState.bildGrenze).
    //
    // enableAudio: false — ein Foto braucht kein Mikrofon, und ohne das Flag
    // fordert der Kameratreiber es mit an.
    final ctl = CameraController(
      _kameras[welche],
      ResolutionPreset.ultraHigh,
      enableAudio: false,
    );
    try {
      await ctl.initialize();
    } on CameraException catch (e) {
      await ctl.dispose();
      _zeigeFehler(e);
      return;
    }
    if (!mounted) {
      await ctl.dispose();
      return;
    }
    setState(() {
      _kamera = ctl;
      _welche = welche;
    });
  }

  void _zeigeFehler(CameraException e) {
    // Auch eine verweigerte Berechtigung landet hier. Kein Absturz, ein
    // Hinweis — wie beim QR-Scan.
    //
    // OHNE e.description: das ist englischer Techniktext aus dem Treiber
    // ("Camera error: ... ERROR_CAMERA_DEVICE") und hilft niemandem weiter.
    final verboten = e.code.toLowerCase().contains('access') ||
        e.code.toLowerCase().contains('permission');
    if (mounted) {
      setState(() => _fehler = verboten ? widget.keineKamera : widget.streikt);
    }
  }

  Future<void> _ausloesen() async {
    final ctl = _kamera;
    if (ctl == null || _nimmtAuf || !ctl.value.isInitialized) return;
    setState(() {
      _nimmtAuf = true;
      _misslungen = false;
    });
    try {
      final bild = await ctl.takePicture();
      if (!mounted) {
        // Die Seite ist zu (etwa durch die Sperre), das Foto kam trotzdem:
        // dann gehoert es niemandem — weg damit.
        try {
          await File(bild.path).delete();
        } catch (_) {}
        return;
      }
      Navigator.of(context).pop(bild.path);
    } on CameraException {
      // Das Kamerabild steht ja noch: der Satz kommt nach oben, und der
      // Ausloeser geht wieder. Bis 22.12.2026 sah man hier gar nichts.
      if (!mounted) return;
      setState(() {
        _nimmtAuf = false;
        _misslungen = true;
      });
    }
  }

  @override
  void dispose() {
    unawaited(_kamera?.dispose());
    super.dispose();
  }

  /// DER AUSLOESER. Ein Kreis, gross genug fuer den Daumen; grau, solange die Kamera nicht
  /// bereit ist oder gerade aufnimmt — ein zweiter Druck wuerde sonst ein zweites Foto
  /// anstossen.
  Widget _ausloeser() {
    final bereit = _kamera != null && !_nimmtAuf;
    return Semantics(
      button: true,
      enabled: bereit,
      label: widget.ausloesen,
      child: GestureDetector(
        key: const ValueKey('kamera-ausloesen'),
        onTap: bereit ? _ausloesen : null,
        child: Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: bereit ? Colors.white : Colors.white24, width: 4),
          ),
          padding: const EdgeInsets.all(5),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: bereit ? Colors.white : Colors.white24,
            ),
          ),
        ),
      ),
    );
  }

  /// Auf dem iPhone in "Liquid Glass": wie Apples Kamera, der Ausloeser unten in der Mitte und
  /// alles andere aus Glas.
  Widget _hand(BuildContext context) {
    final kamera = _kamera;
    Text satz(String s, double grad) => Text(s,
        textAlign: TextAlign.center,
        style: systemschrift(grad, genau: true, farbe: HandSchwarz.schrift, hoehe: 1.35)
            .copyWith(shadows: const [Shadow(color: Color(0xCC000000), blurRadius: 8)]));
    return HandSchwarz(
      schliessen: widget.abbrechen,
      zuKey: const ValueKey('kamera-abbrechen'),
      unten: Column(mainAxisSize: MainAxisSize.min, children: [
        if (kamera != null)
          Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: satz(_misslungen ? widget.streikt : widget.hinweis, 13)),
        SizedBox(
          height: 76,
          child: Stack(children: [
            Center(child: _ausloeser()),
            if (_kameras.length > 1)
              Align(
                alignment: Alignment.centerRight,
                child: GlasKnopf(
                    'arrow.triangle.2.circlepath.camera',
                    widget.wechseln,
                    kamera == null || _nimmtAuf
                        ? null
                        : () => unawaited(_oeffne((_welche + 1) % _kameras.length)),
                    key: const ValueKey('kamera-wechseln'),
                    groesse: 50,
                    aufSchwarz: true),
              ),
          ]),
        ),
      ]),
      child: kamera != null
          ? Center(child: CameraPreview(kamera))
          : Center(
              child: _fehler == null
                  ? const CircularProgressIndicator(strokeWidth: 2, color: Colors.white54)
                  : Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32), child: satz(_fehler!, 16)),
            ),
    );
  }

  /// In "Material" (m3_schwarz.dart).
  Widget _m3(BuildContext context) {
    final kamera = _kamera;
    return M3Schwarz(
      schliessen: widget.abbrechen,
      zuKey: const ValueKey('kamera-abbrechen'),
      unten: Column(mainAxisSize: MainAxisSize.min, children: [
        if (kamera != null) ...[
          M3BildSatz(_misslungen ? widget.streikt : widget.hinweis, warnend: _misslungen),
          const SizedBox(height: 20),
        ],
        SizedBox(
          height: 80,
          child: Stack(children: [
            Center(child: _ausloeser()),
            if (_kameras.length > 1)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: M3Symbolknopf(
                    'arrow.clockwise',
                    widget.wechseln,
                    kamera == null || _nimmtAuf
                        ? null
                        : () => unawaited(_oeffne((_welche + 1) % _kameras.length)),
                    key: const ValueKey('kamera-wechseln'),
                    groesse: 56,
                    farbe: Colors.white,
                    grund: m3UeberBild),
              ),
          ]),
        ),
      ]),
      child: kamera != null ? Center(child: CameraPreview(kamera)) : M3OhneBild(text: _fehler),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (glasHand(context)) return _hand(context);
    if (M3Stil.von(context) != null) return _m3(context);
    final kamera = _kamera;
    // Weisse Uhr auf Schwarz, in jedem Thema.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(children: [
          if (kamera != null)
            Center(child: CameraPreview(kamera))
          else if (_fehler != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Text(_fehler!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.6)),
              ),
            )
          else
            const Center(
                child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 1, color: Colors.white24))),
          Positioned(
            left: 24, right: 24, top: 16,
            child: Text(_misslungen ? widget.streikt : widget.hinweis,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white70, fontSize: 12, height: 1.5)),
          ),
          Positioned(
            left: 16, right: 16, bottom: 24,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      key: const ValueKey('kamera-abbrechen'),
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(widget.abbrechen.toUpperCase(),
                          style: const TextStyle(
                              color: Colors.white, fontSize: 12, letterSpacing: 1.2)),
                    ),
                  ),
                ),
                _ausloeser(),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: _kameras.length > 1
                        ? TextButton(
                            key: const ValueKey('kamera-wechseln'),
                            onPressed: kamera == null || _nimmtAuf
                                ? null
                                : () => _oeffne((_welche + 1) % _kameras.length),
                            child: Text(widget.wechseln.toUpperCase(),
                                textAlign: TextAlign.end,
                                style: const TextStyle(
                                    color: Colors.white, fontSize: 12, letterSpacing: 1.2)),
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
              ],
            ),
          ),
        ]),
      ),
      ),
    );
  }
}
