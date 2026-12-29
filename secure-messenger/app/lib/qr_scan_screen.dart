// qr_scan_screen.dart — Adresse per QR einlesen.
//
// Eine BitDM-Adresse hat 56 Zeichen. Abtippen ist fehleranfaellig, und die
// Pruefsumme faengt zwar Tippfehler ab, aber erst nachdem man sich geaergert
// hat. Der eigentliche Gewinn liegt woanders: ein QR-Code, den man im
// persoenlichen Gespraech abliest, geht durch keinen Kanal, den jemand
// veraendern koennte. Das ist der sicherste Weg, eine Adresse auszutauschen.

import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;

import 'core/qr_leser.dart';
import 'oberflaeche/apple_bogen.dart';
import 'oberflaeche/m3_schwarz.dart';
import 'oberflaeche/m3_stil.dart';
import 'oberflaeche/systemschrift.dart';

class QrScanScreen extends StatefulWidget {
  const QrScanScreen({
    super.key,
    required this.titel,
    required this.hinweis,
    required this.keineKamera,
    required this.abbrechen,
    required this.istGueltig,
    this.keinZugriff,
    this.stattdessen,
    this.fremderCode,
    this.kameras = availableCameras,
  });

  final String titel;
  final String hinweis;
  final String keineKamera;
  final String abbrechen;

  /// Prueft, ob das Gelesene ueberhaupt eine BitDM-Adresse ist.
  ///
  /// Ohne das wuerde jeder beliebige QR-Code — eine WLAN-Konfiguration, eine
  /// Speisekarte — als Adresse zurueckgereicht und erst spaeter abgelehnt.
  final bool Function(String) istGueltig;

  /// Statt [keineKamera], wenn die Berechtigung fehlt: dann hilft etwas
  /// anderes als bei einem Geraet ohne Kamera.
  final String? keinZugriff;

  /// Was man ohne Kamera tun kann. Steht unter jeder der beiden Meldungen —
  /// ein Bildschirm, der nur sagt, was NICHT geht, ist eine Sackgasse.
  final String? stattdessen;

  /// Steht unten, sobald ein QR-Code gelesen wurde, der nicht passt. Ohne das
  /// suchte der Leser stumm weiter, und es sah aus, als ginge er nicht.
  final String? fremderCode;

  /// NUR FUER TESTS: woher die Liste der Kameras kommt.
  final Future<List<CameraDescription>> Function() kameras;

  @override
  State<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends State<QrScanScreen> {
  CameraController? _kamera;
  final _leser = QrLeser();
  bool _amLesen = false;
  bool _fertig = false;
  String? _fehler;

  /// Ob zuletzt ein QR-Code gelesen wurde, der nicht passt.
  bool _fremd = false;

  /// Meldet sich, wenn die Kamera nach [_geduld] noch nicht da ist.
  Timer? _wecker;

  /// Ob es schon so lange dauert, dass der Ausweg dastehen soll.
  bool _dauert = false;

  /// Wie lange nur der Kreis steht.
  ///
  /// KEIN ABBRUCH, nur ein Hinweis: davor fragt Android nach der Erlaubnis,
  /// und dafuer darf sich jemand Zeit lassen. Kommt die Kamera spaeter doch,
  /// verschwindet der Hinweis mit dem Kreis.
  static const _geduld = Duration(seconds: 8);

  @override
  void initState() {
    super.initState();
    _wecker = Timer(_geduld, () {
      if (mounted && _kamera == null && _fehler == null) {
        setState(() => _dauert = true);
      }
    });
    unawaited(_starte());
  }

  /// [text] und darunter, was stattdessen geht.
  String _mitAusweg(String text) => widget.stattdessen == null
      ? text
      : '$text\n\n${widget.stattdessen}';

  /// Zeigt [text] statt der Kamera. AUCH, WENN IHR BILD SCHON DA STAND: der
  /// Bildstrom startet erst danach, und scheitert er, liest den Sucher niemand.
  void _zeigeFehler(String text) {
    final tot = _kamera;
    _kamera = null;
    unawaited(tot?.dispose());
    if (mounted) setState(() => _fehler = _mitAusweg(text));
  }

  Future<void> _starte() async {
    try {
      final kameras = await widget.kameras();
      if (kameras.isEmpty) {
        _zeigeFehler(widget.keineKamera);
        return;
      }
      final hinten = kameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => kameras.first,
      );

      // Niedrige Aufloesung ist hier BESSER: ein QR-Code ist auch bei 640x480
      // gut lesbar, und jedes Bild wird in Dart durchgerechnet. Volle
      // Aufloesung wuerde nur Akku kosten und die Erkennung verlangsamen.
      //
      // enableAudio: false — diese App hat keinen Grund, je ein Mikrofon
      // anzufassen, und ohne das Flag fordert der Kameratreiber es mit an.
      final ctl = CameraController(
        hinten,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );
      await ctl.initialize();
      if (!mounted) {
        await ctl.dispose();
        return;
      }
      setState(() => _kamera = ctl);
      await ctl.startImageStream(_pruefeBild);
    } on CameraException catch (e) {
      // Eine verweigerte Berechtigung. Die Codes heissen auf allen
      // Plattformen CameraAccess… (denied, denied without prompt, restricted).
      _zeigeFehler(e.code.startsWith('CameraAccess')
          ? widget.keinZugriff ?? widget.keineKamera
          : widget.keineKamera);
    } catch (_) {
      // NICHT NUR CameraException. Auf einem Geraet ohne Kamera scheitert
      // schon die Frage nach den Kameras, und zwar als PlatformException
      // (CameraX) oder MissingPluginException. Bis 22.12.2026 fing die
      // niemand, und der Kreis drehte sich fuer immer.
      _zeigeFehler(widget.keineKamera);
    }
  }

  /// Wann zuletzt gerechnet wurde. Siehe [_pruefeBild].
  DateTime _zuletzt = DateTime.fromMillisecondsSinceEpoch(0);

  /// Hoechstens so oft je Sekunde rechnen.
  ///
  /// Ein QR-Code laeuft nicht weg. Fuenf Versuche je Sekunde fuehlen sich
  /// unmittelbar an, und jedes Bild darueber hinaus ist ein vollstaendiger
  /// Durchlauf des Lesers in Dart — bei 30 Bildern je Sekunde also das
  /// Sechsfache an Rechenarbeit fuer keinen erkennbaren Gewinn.
  ///
  /// WAS DAZU GEMESSEN IST UND WAS NICHT: im Emulator lag die App beim
  /// Scannen bei 141 bis 189 % CPU, mit und ohne diese Drossel. Die Last
  /// steckt dort also NICHT im Lesen, sondern im Kamerabild, das der Emulator
  /// mit swiftshader in Software rendert. Auf einem Telefon mit echter GPU
  /// faellt dieser Teil weg; wie viel die Drossel dort spart, ist offen. Sie
  /// bleibt trotzdem: mehr als fuenf Versuche je Sekunde koennen nichts
  /// verbessern, weil kein Nutzer eine Kamera so schnell ruhig haelt.
  static const _abstand = Duration(milliseconds: 200);

  void _pruefeBild(CameraImage bild) {
    // Nur ein Bild gleichzeitig. Ohne diese Sperre stapeln sich die Aufrufe,
    // weil die Kamera schneller liefert als Dart rechnet.
    if (_amLesen || _fertig) return;

    final jetzt = DateTime.now();
    if (jetzt.difference(_zuletzt) < _abstand) return;
    _zuletzt = jetzt;

    _amLesen = true;

    try {
      final y = bild.planes.first;
      final text = _leser.lies(
          y.bytes, y.bytesPerRow, bild.width, bild.height);

      if (text != null) nimmText(text);
    } finally {
      _amLesen = false;
    }
  }

  /// Ein gelesener QR-Code: passt er, geht die Seite damit zu. Sonst steht da,
  /// dass es der falsche ist, und der Leser sucht weiter.
  @visibleForTesting
  void nimmText(String text) {
    if (_fertig) return;
    if (!widget.istGueltig(text)) {
      if (!_fremd && mounted) setState(() => _fremd = true);
      return;
    }
    _fertig = true;
    // Kamera sofort anhalten, sonst laufen noch Bilder ein, waehrend die
    // Seite schon zugeht.
    unawaited(_kamera?.stopImageStream());
    if (mounted) Navigator.of(context).pop(text);
  }

  @override
  void dispose() {
    _wecker?.cancel();
    unawaited(_kamera?.dispose());
    super.dispose();
  }

  /// Mittig zwischen Titel und Abbrechen. Rollt, wenn grosse Schrift den Platz
  /// sprengt, statt sich ueber den Knopf zu legen.
  Widget _mitte(Widget kind) => Positioned.fill(
        top: 56,
        bottom: 84,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: kind,
          ),
        ),
      );

  /// Eine Meldung, die von selbst erscheint — deshalb auch vorgelesen.
  Widget _meldung(String text) => Semantics(
        liveRegion: true,
        child: Text(text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.6)),
      );

  /// Auf dem iPhone in "Liquid Glass": die Kamera ueber den ganzen Schirm.
  Widget _hand(BuildContext context) {
    final kamera = _kamera;
    final ohne = kamera == null && (_fehler != null || _dauert);
    return HandSchwarz(
      schliessen: widget.abbrechen,
      zuKey: const ValueKey('qr-abbrechen'),
      titel: widget.titel,
      unten: ohne
          ? null
          : Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              child: Semantics(
                liveRegion: _fremd,
                child: Text(_fremd && widget.fremderCode != null ? widget.fremderCode! : widget.hinweis,
                    textAlign: TextAlign.center,
                    style: systemschrift(15, genau: true, farbe: HandSchwarz.schrift, hoehe: 1.35).copyWith(
                        shadows: const [Shadow(color: Color(0xCC000000), blurRadius: 8)])),
              ),
            ),
      child: Stack(fit: StackFit.expand, children: [
        if (kamera != null)
          VollesKamerabild(kamera)
        else
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: ohne
                  ? Semantics(
                      liveRegion: true,
                      child: Text(_fehler ?? _mitAusweg(widget.keineKamera),
                          textAlign: TextAlign.center,
                          style: systemschrift(16, genau: true, farbe: HandSchwarz.schrift, hoehe: 1.4)))
                  : const CircularProgressIndicator(strokeWidth: 2, color: Colors.white54),
            ),
          ),
        if (kamera != null)
          Center(
            child: Container(
              width: 250,
              height: 250,
              decoration: ShapeDecoration(
                  shape: RoundedSuperellipseBorder(
                      borderRadius: BorderRadius.circular(38),
                      side: const BorderSide(color: Color(0xE6FFFFFF), width: 3))),
            ),
          ),
      ]),
    );
  }

  /// In "Material" (m3_schwarz.dart).
  Widget _m3(BuildContext context) {
    final kamera = _kamera;
    final ohne = kamera == null && (_fehler != null || _dauert);
    final fremd = _fremd && widget.fremderCode != null;
    return M3Schwarz(
      schliessen: widget.abbrechen,
      zuKey: const ValueKey('qr-abbrechen'),
      titel: widget.titel,
      unten: ohne
          ? null
          : Semantics(
              liveRegion: _fremd,
              child: M3BildSatz(fremd ? widget.fremderCode! : widget.hinweis, warnend: fremd)),
      child: kamera == null
          ? M3OhneBild(text: ohne ? _fehler ?? _mitAusweg(widget.keineKamera) : null)
          : Stack(fit: StackFit.expand, children: [VollesKamerabild(kamera), const M3Suchrahmen()]),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (glasHand(context)) return _hand(context);
    if (M3Stil.von(context) != null) return _m3(context);
    // WEISSE UHR AUF SCHWARZ, in jedem Thema: in einem hellen stand sie schwarz darauf.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(children: [
          if (_kamera != null)
            Center(child: CameraPreview(_kamera!))
          else if (_fehler != null)
            _mitte(_meldung(_fehler!))
          else
            _mitte(Column(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 1, color: Colors.white24)),
              if (_dauert) ...[
                const SizedBox(height: 22),
                _meldung(_mitAusweg(widget.keineKamera)),
              ],
            ])),

          // Sucherrahmen. Rein zur Orientierung — gelesen wird das ganze Bild,
          // weil ein Ausschnitt nur eine weitere Fehlerquelle waere.
          if (_kamera != null)
            Center(
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.white38),
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),

          Positioned(
            left: 0, right: 0, top: 16,
            child: Text(widget.titel.toUpperCase(),
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Colors.white, fontSize: 13, letterSpacing: 1.8)),
          ),
          Positioned(
            left: 24, right: 24, bottom: 84,
            // Ohne Kamera gibt es nichts, worauf man sie halten koennte. Kommt
            // sie nach [_geduld] doch noch (jemand las erst die Frage nach der
            // Erlaubnis), gehoeren Hinweis und "falscher Code" wieder hierher.
            child: _kamera == null && (_fehler != null || _dauert)
                ? const SizedBox.shrink()
                : _fremd && widget.fremderCode != null
                    ? _meldung(widget.fremderCode!)
                    : Text(widget.hinweis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: Colors.white54, fontSize: 12, height: 1.6)),
          ),
          Positioned(
            left: 24, right: 24, bottom: 24,
            child: Semantics(
              container: true,
              button: true,
              label: widget.abbrechen,
              child: GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: ExcludeSemantics(
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white38),
                    ),
                    child: Text(widget.abbrechen.toUpperCase(),
                        style: const TextStyle(color: Colors.white, fontSize: 12, letterSpacing: 1.2)),
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
      ),
    );
  }
}

/// Das Kamerabild ueber den ganzen Platz, beschnitten statt mit Balken.
class VollesKamerabild extends StatelessWidget {
  const VollesKamerabild(this.kamera, {super.key});
  final CameraController kamera;

  @override
  Widget build(BuildContext context) {
    final g = kamera.value.previewSize;
    if (g == null) return const SizedBox.shrink();
    final hoch = MediaQuery.orientationOf(context) == Orientation.portrait;
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        // Die Kamera nennt ihre Masse quer.
        child: SizedBox(
            width: hoch ? g.shortestSide : g.longestSide,
            height: hoch ? g.longestSide : g.shortestSide,
            child: CameraPreview(kamera)),
      ),
    );
  }
}
