// apple_gleiten.dart — das Thema "Glas" / "Liquid Glass": eine Wahl, die man greifen und ziehen
// kann. Die Reiter unten, Felder nebeneinander und der Schalter.
//
// WIE BEI APPLE SEIT iOS 26: unter dem Finger hebt sich die Wahl als Linse ab, wird groesser und
// klarer, zieht sich in die Richtung, in die sie faehrt, und bricht, was darunter steht. Ueber
// dem naechsten Feld tickt das Geraet, beim Loslassen federt sie darauf. Auch ein Tipp laesst sie
// hinueberfliessen.
//
// GERECHNET WIRD MIT EINER FEDER ([GleitLauf]) UND NICHT MIT EINER KURVE: wer mitten im Flug
// zugreift oder woanders hintippt, soll keinen Ruck sehen.
//
// GEMALT WIRD NUR, NICHT GEBAUT: je Bild wird das Kind mehrmals gezeichnet, einmal
// um die Linse herum und dann darin, vergroessert und am Rand gestaucht ([_RenderLinse]). Kein
// Filter und kein Shader, also auf jedem Geraet dasselbe. Auf der flachen Stufe und ohne
// Durchsicht bleibt die Wahl eine Flaeche; greifen kann man sie trotzdem.

import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../bewegung.dart';
import '../core/glas.dart';
import 'apple_haptik.dart';
import 'apple_stil.dart';
import 'glas_eigen.dart';
import 'glas_guete.dart';

/// Wo die Wahl gerade ist, wie weit sie sich abhebt und wie lang sie gezogen ist.
///
/// KEINE WIDGETS DARIN, damit sich die Bewegung allein pruefen laesst.
class GleitLauf extends ChangeNotifier {
  GleitLauf(TickerProvider takt, {required this.beiWechsel}) {
    _takt = takt.createTicker(_tick);
  }

  /// Ein anderes Feld gilt als gewaehlt ([hervor]).
  final VoidCallback beiWechsel;
  late final Ticker _takt;
  Duration _zuletzt = Duration.zero;

  List<double> _links = const [], _breiten = const [];
  int _wahl = -1;
  bool _ruhig = false;

  /// Mitte in Punkten, und wie schnell sie faehrt.
  double _x = 0, _v = 0;

  /// Wie weit sie sich abhebt: 0 liegt sie, 1 ist sie eine Linse.
  double get hub => _hub.clamp(0.0, 1.0);
  double _hub = 0, _hubV = 0;

  /// Wie weit sie in Fahrtrichtung gedehnt ist, 0 bis [_dehnbar].
  double get dehnung => _dehnung;
  double _dehnung = 0;
  static const _dehnbar = .24;

  bool _gefasst = false;
  int? _ueber; // Feld unter der gezogenen Wahl
  double _finger = 0, _versatz = 0, _xVorher = 0;
  bool _holtAuf = false;

  /// Nach dem Loslassen, bis der Aufrufer die Wahl uebernommen hat. MANCHE FRAGEN ERST oder
  /// schreiben auf die Platte: ohne das zuckte sie so lange zurueck.
  int? _erwartet;
  double _geduld = 0;

  bool get leer => _wahl < 0 && _ueber == null || _links.isEmpty;
  bool get zieht => _ueber != null;
  double get mitte => _x;

  /// Welches Feld gerade als gewaehlt aussieht.
  int get hervor => _ueber ?? _erwartet ?? _wahl;

  double _mitteVon(int i) => _links[i] + _breiten[i] / 2;

  /// Zwischen zwei Feldern liegt auch die Breite dazwischen.
  double get breite {
    var i = 0;
    while (i < _links.length - 1 && _x > _mitteVon(i + 1)) {
      i++;
    }
    if (i >= _links.length - 1) return _breiten.last;
    final a = _mitteVon(i), b = _mitteVon(i + 1);
    final t = b <= a ? 0.0 : ((_x - a) / (b - a)).clamp(0.0, 1.0);
    return _breiten[i] + (_breiten[i + 1] - _breiten[i]) * t;
  }

  /// Ihr Umriss in einer Leiste, die [hoch] ist: darin [rand] und seitlich [seite] schmaler,
  /// abgehoben ringsum um [waechst] groesser. LAENGER HEISST AUCH FLACHER, wie bei einem Tropfen.
  RSuperellipse form(double hoch, {double rand = 0, double seite = 0, required double waechst}) {
    final mehr = 2 * waechst * hub;
    final b = (breite - 2 * seite + mehr) * (1 + _dehnung);
    final h = (hoch - 2 * rand + mehr) * (1 - _dehnung * .4);
    return RSuperellipse.fromRectAndRadius(
        Rect.fromCenter(center: Offset(_x, hoch / 2), width: b, height: h),
        Radius.circular(math.min(b, h) / 2));
  }

  /// [ruhig]: ohne Bewegung.
  void stelle(List<double> links, List<double> breiten, int wahl, {required bool ruhig}) {
    final anders = !_gleich(links, _links) || !_gleich(breiten, _breiten);
    final vorher = _wahl;
    _links = links;
    _breiten = breiten;
    _wahl = wahl;
    _ruhig = ruhig;
    if (_erwartet != null && wahl != vorher) _erwartet = null;
    if (_ueber != null) {
      if (_ueber! >= links.length) _ueber = null;
      return;
    }
    if (wahl < 0) return;
    // DIE FELDER HABEN SICH VERSCHOBEN (gedreht, groessere Schrift), oder es gab noch keine
    // Wahl: dann liegt sie gleich richtig.
    if (vorher < 0 || anders || ruhig) {
      if (_erwartet == null) _springe();
    } else if (wahl != vorher) {
      _los();
    }
  }

  static bool _gleich(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if ((a[i] - b[i]).abs() > .01) return false;
    }
    return true;
  }

  double get _ziel => _mitteVon(hervor);

  void _springe() {
    _x = _ziel;
    _v = 0;
    if (_ruhig) _hub = _hubV = _dehnung = 0;
    notifyListeners();
    if (!_ruht) _los();
  }

  void _los() {
    if (_takt.isActive) return;
    _zuletzt = Duration.zero;
    _xVorher = _x;
    _takt.start();
  }

  // ---- Der Finger ----

  bool _aufIhr(double x) => !leer && (x - _x).abs() <= breite / 2 + 4;

  /// Der Finger liegt auf. Auf der Wahl hebt sie sich gleich ab, woanders erst beim Ziehen.
  void fasse(double x) {
    if (!_aufIhr(x)) return;
    _gefasst = true;
    _los();
  }

  void lasse() {
    if (!_gefasst && _ueber == null) return;
    final war = _ueber;
    _gefasst = false;
    _ueber = null;
    if (war != null && war != _wahl) beiWechsel();
    _ruhig && !leer ? _springe() : _los();
  }

  void beginne(double x) {
    if (_links.isEmpty) return;
    // WER SIE TRIFFT, HAELT SIE DORT, WO ER SIE ANFASST. Wer daneben beginnt, zu dem kommt sie.
    if (_wahl < 0) _x = x;
    _versatz = _x - x;
    _holtAuf = !_aufIhr(x);
    _erwartet = null;
    _gefasst = true;
    _ueber = math.max(0, _wahl);
    ziehe(x);
  }

  /// Folgt ohne Verzug: gilt sofort, nicht erst mit dem naechsten Takt.
  void ziehe(double x) {
    if (_ueber == null) return;
    _finger = x;
    if (_ruhig && _holtAuf) _versatz = 0;
    _folge();
    _los();
    notifyListeners();
  }

  void _folge() {
    final a = _mitteVon(0), b = _mitteVon(_links.length - 1);
    final roh = _finger + _versatz;
    // AM ENDE GIBT SIE NACH wie ein Gummiband, hoechstens um neun Punkt.
    double gummi(double weit) => 9 * (1 - 1 / (weit / 40 + 1));
    _x = roh < a ? a - gummi(a - roh) : roh > b ? b + gummi(roh - b) : roh;
    // WER DANEBEN BEGANN, meint das Feld unter dem Finger, auch wenn sie noch unterwegs ist.
    final wo = _holtAuf ? _finger : _x;
    final neu = _feldBei(wo, _ueber!);
    if (neu == _ueber) return;
    _ueber = neu;
    beiWechsel();
    AppleHaptik.rastet();
  }

  /// DREI PUNKT UEBER DIE GRENZE HINAUS: sonst tickte ein Finger, der genau darauf liegt und
  /// ein wenig zittert, immerzu.
  int _feldBei(double x, int jetzt) {
    double grenze(int i) => (_links[i] + _breiten[i] + _links[i + 1]) / 2;
    var i = jetzt;
    while (i < _links.length - 1 && x > grenze(i) + 3) {
      i++;
    }
    while (i > 0 && x < grenze(i - 1) - 3) {
      i--;
    }
    return i;
  }

  /// Losgelassen: das Feld, auf das sie jetzt federt.
  int? ende() {
    final wo = _ueber;
    if (wo == null) return null;
    _ueber = null;
    _gefasst = false;
    if (wo != _wahl) {
      _erwartet = wo;
      _geduld = .6;
    }
    _v = _v.clamp(-1600.0, 1600.0);
    if (_ruhig) _springe();
    _los();
    return wo;
  }

  // ---- Die Feder ----

  bool get _ruht =>
      leer ||
      _erwartet == null &&
          (_ueber != null ? !_holtAuf || _versatz.abs() < .1 : (_x - _ziel).abs() < .05) &&
          _v.abs() < 1 &&
          (_hub - _hubZiel).abs() < .003 &&
          _hubV.abs() < .02 &&
          _dehnung < .002;

  /// Auch ein Tipp hebt sie an, solange sie noch ein Stueck vor sich hat.
  double get _hubZiel => _ruhig || leer
      ? 0
      : _gefasst || _ueber != null
          ? 1
          : ((_x - _ziel).abs() / (breite * .45)).clamp(0.0, 1.0);

  void _tick(Duration seit) {
    final dt = math.min((seit - _zuletzt).inMicroseconds / 1e6, 1.0);
    _zuletzt = seit;
    if (dt <= 0) return;
    if (_erwartet != null && (_geduld -= dt) <= 0) {
      _erwartet = null; // Der Aufrufer wollte nicht: zurueck.
      beiWechsel();
    }
    if (leer) return _takt.stop();
    if (_ueber != null) {
      if (_holtAuf) {
        _versatz *= math.exp(-dt / .045);
        _folge();
      }
      final gemessen = (_x - _xVorher) / dt;
      _v += (gemessen - _v) * (1 - math.exp(-dt / .035));
    } else if (_ruhig) {
      _x = _ziel;
      _v = 0;
    }
    final schritte = math.max(1, (dt * 240).ceil()), h = dt / schritte;
    for (var i = 0; i < schritte; i++) {
      if (_ueber == null && !_ruhig) {
        // Ein Drittel Sekunde, mit einem Hauch Nachschwingen.
        _v += (-300 * (_x - _ziel) - 26 * _v) * h;
        _x += _v * h;
      }
      _hubV += (-900 * (_hub - _hubZiel) - 54 * _hubV) * h;
      _hub += _hubV * h;
      final soll = _ruhig ? 0.0 : math.min(_v.abs() / 1500, 1) * _dehnbar;
      _dehnung += (soll - _dehnung) * (1 - math.exp(-h / .05));
    }
    _xVorher = _x;
    if (_ruht) {
      if (_ueber == null) _x = _ziel;
      _v = _hubV = _dehnung = 0;
      _hub = _hubZiel;
      _takt.stop();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _takt.dispose();
    super.dispose();
  }
}

/// Felder nebeneinander, unter denen die Wahl liegt.
class GleitWahl extends StatefulWidget {
  const GleitWahl({
    super.key,
    required this.links,
    required this.breiten,
    required this.wahl,
    required this.beiWahl,
    this.beiNochmal,
    required this.fuellung,
    this.saum,
    this.schatten = false,
    this.rand = 0,
    this.waechst = 6,
    required this.bau,
  });

  /// Wo jedes Feld beginnt und wie breit es ist. Sie duerfen sich ueberlappen.
  final List<double> links, breiten;

  /// Unter null: keins gilt.
  final int wahl;

  /// Hierher gezogen und losgelassen. Getippt wird auf die Felder selbst.
  final ValueChanged<int> beiWahl;

  /// Kaum bewegt und auf demselben Feld losgelassen: das war ein Tipp mit zittrigem Finger.
  final VoidCallback? beiNochmal;

  final Color fuellung;
  final BorderSide? saum;
  final bool schatten;

  /// Luft um die liegende Wahl, und um wie viel sie sich abgehoben groesser wird.
  final double rand, waechst;

  /// Die Felder. Bekommt, welches davon gerade als gewaehlt aussieht.
  final Widget Function(int hervor) bau;

  @override
  State<GleitWahl> createState() => _GleitWahlState();
}

/// Was Umschalter und Schalter gemeinsam haben: den Finger und die Feder.
mixin _Greifbar<T extends StatefulWidget> on State<T>, SingleTickerProviderStateMixin<T> {
  late final GleitLauf _lauf = GleitLauf(this, beiWechsel: _neu);
  double _begonnen = 0, _weit = 0;

  /// Wo die Felder liegen und welches gilt.
  ({List<double> links, List<double> breiten, int wahl}) get _felder;
  void _gezogen(int wohin);
  void _nochmal();

  void _neu() {
    if (mounted) setState(() {});
  }

  void _stelle() {
    final f = _felder;
    _lauf.stelle(f.links, f.breiten, f.wahl, ruhig: Bewegung.aus(context));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _stelle();
  }

  @override
  void didUpdateWidget(T alt) {
    super.didUpdateWidget(alt);
    _stelle();
  }

  @override
  void dispose() {
    _lauf.dispose();
    super.dispose();
  }

  void _ende() {
    final wo = _lauf.ende();
    if (wo == null) return;
    if (wo != _felder.wahl) {
      _gezogen(wo);
    } else if (_weit < kTouchSlop) {
      _nochmal();
    }
    _neu();
  }

  Widget _greifbar(Widget child) => RawGestureDetector(
        // DIE VORLESEFUNKTION WAEHLT DIE FELDER, sie zieht nicht.
        excludeFromSemantics: true,
        gestures: {
          GleitGeste: GestureRecognizerFactoryWithHandlers<GleitGeste>(
              GleitGeste.new,
              (g) => g
                ..onDown = ((d) => _lauf.fasse(d.localPosition.dx))
                ..onStart = ((d) {
                  _begonnen = d.localPosition.dx;
                  _weit = 0;
                  _lauf.beginne(_begonnen);
                })
                ..onUpdate = ((d) {
                  _weit = math.max(_weit, (d.localPosition.dx - _begonnen).abs());
                  _lauf.ziehe(d.localPosition.dx);
                  // WER SCHON DRUEBEN WAR und zurueckzieht, hat es sich anders ueberlegt: das ist
                  // kein zittriger Tipp mehr, auch wenn es bis dorthin nur ein kurzes Stueck war.
                  if (_lauf.hervor != _felder.wahl) _weit = double.infinity;
                })
                ..onEnd = ((_) => _ende())
                ..onCancel = _lauf.lasse),
        },
        child: child,
      );
}

class _GleitWahlState extends State<GleitWahl>
    with SingleTickerProviderStateMixin, _Greifbar<GleitWahl> {
  @override
  get _felder => (links: widget.links, breiten: widget.breiten, wahl: widget.wahl);
  @override
  void _gezogen(int wohin) => widget.beiWahl(wohin);
  @override
  void _nochmal() => widget.beiNochmal?.call();

  @override
  Widget build(BuildContext context) => _greifbar(
        // EIGENE EBENE: sonst zeichnete sich mit der Linse die ganze Seite neu.
        RepaintBoundary(
          child: ListenableBuilder(
            listenable: Listenable.merge([GlasGuete.stufe, Glas.instanz.stand]),
            builder: (_, kind) => _Linse(
              lauf: _lauf,
              fuellung: widget.fuellung,
              saum: widget.saum,
              schatten: widget.schatten,
              rand: widget.rand,
              waechst: widget.waechst,
              stufe: glasLinsenStufe,
              dichte: MediaQuery.devicePixelRatioOf(context),
              child: kind,
            ),
            child: widget.bau(_lauf.hervor),
          ),
        ),
      );
}

/// NSSwitch: 54 mal 24, der Knopf 33 mal 20. UISwitch unter iOS 26: 63 mal 28 und 39 mal 24.
///
/// ZIEHEN KANN MAN IHN AUCH. Getippt wird auf die ganze Zeile: [um] ruft hier nur das Ziehen und
/// ein zittriger Tipp.
class AppleSchalter extends StatefulWidget {
  const AppleSchalter({super.key, required this.an, required this.um});

  final bool an;
  final VoidCallback um;

  @override
  State<AppleSchalter> createState() => _AppleSchalterState();
}

class _AppleSchalterState extends State<AppleSchalter>
    with SingleTickerProviderStateMixin, _Greifbar<AppleSchalter> {
  @override
  get _felder {
    final knopf = mass(33, 39);
    return (links: [2.0, mass(54, 63) - 2 - knopf], breiten: [knopf, knopf], wahl: widget.an ? 1 : 0);
  }

  @override
  void _gezogen(int wohin) => widget.um();
  @override
  void _nochmal() {
    AppleHaptik.auswahl();
    widget.um();
  }

  @override
  Widget build(BuildContext context) {
    final f = AppleStil.fest(context);
    return _greifbar(RepaintBoundary(
      child: ListenableBuilder(
        listenable: Listenable.merge([GlasGuete.stufe, Glas.instanz.stand]),
        builder: (_, _) => CustomPaint(
          size: Size(mass(54, 63), mass(24, 28)),
          painter: _Schaltermaler(_lauf,
              aus: f.fuell,
              // AUF DEM IPHONE GRUEN, wie jeder Schalter dort.
              an: appleHand ? f.gruen : f.akzent,
              saum: f.stand.mehrKontrast || f.hoch ? f.text2 : null,
              waechst: mass(2, 5),
              klar: glasLinsenStufe != GlasStufe.flach,
              dichte: MediaQuery.devicePixelRatioOf(context)),
        ),
      ),
    ));
  }
}

class _Schaltermaler extends CustomPainter {
  _Schaltermaler(this.lauf,
      {required this.aus,
      required this.an,
      required this.saum,
      required this.waechst,
      required this.klar,
      required this.dichte})
      : super(repaint: lauf);

  final GleitLauf lauf;
  final Color aus, an;
  final Color? saum;
  final double waechst, dichte;
  final bool klar;

  @override
  void paint(Canvas canvas, Size size) {
    final bahn = RSuperellipse.fromRectAndRadius(Offset.zero & size, Radius.circular(size.height / 2));
    // DIE FARBE FAEHRT MIT DEM KNOPF.
    final halb = lauf.breite / 2 + 2;
    final weit = ((lauf.mitte - halb) / (size.width - 2 * halb)).clamp(0.0, 1.0);
    canvas.drawRSuperellipse(bahn, Paint()..color = Color.lerp(aus, an, weit)!);
    if (saum case final s?) {
      canvas.drawRSuperellipse(
          bahn.deflate(.5),
          Paint()
            ..style = PaintingStyle.stroke
            ..color = s);
    }
    maleWahl(canvas, lauf.form(size.height, rand: 2, waechst: waechst),
        fuellung: const Color(0xFFFFFFFF), schatten: true, klar: klar ? lauf.hub * .8 : 0, dichte: dichte);
  }

  @override
  bool shouldRepaint(_Schaltermaler alt) =>
      alt.aus != aus || alt.an != an || alt.saum != saum || alt.klar != klar ||
      alt.waechst != waechst || alt.dichte != dichte || alt.lauf != lauf;
}

/// Was eine Linse auf diesem Geraet zeigen darf. AUF MAC UND iPHONE IMMER ALLES: dort misst
/// [GlasGuete] nicht.
GlasStufe get glasLinsenStufe => GlasWerte.deckt
    ? GlasStufe.flach
    : eigenesGlas
        ? GlasGuete.stufe.value
        : GlasStufe.brechend;

/// Waagerecht ziehen, etwas frueher als sonst: die Wahl soll am Finger haengen und nicht erst
/// nach 18 Punkt nachkommen. WEITER ALS ACHT DARF ES NICHT HERUNTER, sonst finge jedes schraege
/// Rollen an, das auf einem Umschalter beginnt.
class GleitGeste extends HorizontalDragGestureRecognizer {
  /// OHNE DAS TRACKPAD: mit zwei Fingern rollt man, und dabei soll nicht die Wahl mitgehen, ueber
  /// der der Zeiger gerade steht. Ziehen mit gedrueckter Taste kommt als Maus.
  GleitGeste()
      : super(supportedDevices: const {
          PointerDeviceKind.touch,
          PointerDeviceKind.mouse,
          PointerDeviceKind.stylus,
          PointerDeviceKind.invertedStylus,
          PointerDeviceKind.unknown,
        }) {
    gestureSettings = const DeviceGestureSettings(touchSlop: 8);
  }
}

class _Linse extends SingleChildRenderObjectWidget {
  const _Linse({
    required this.lauf,
    required this.fuellung,
    required this.saum,
    required this.schatten,
    required this.rand,
    required this.waechst,
    required this.stufe,
    required this.dichte,
    super.child,
  });

  final GleitLauf lauf;
  final Color fuellung;
  final BorderSide? saum;
  final bool schatten;
  final double rand, waechst, dichte;
  final GlasStufe stufe;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderLinse(this);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderLinse).w = this;
}

class _RenderLinse extends RenderProxyBox {
  _RenderLinse(this._w);

  _Linse _w;
  set w(_Linse neu) {
    final alt = _w;
    _w = neu;
    if (attached && alt.lauf != neu.lauf) {
      alt.lauf.removeListener(markNeedsPaint);
      neu.lauf.addListener(markNeedsPaint);
    }
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _w.lauf.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _w.lauf.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final lauf = _w.lauf, kind = child;
    if (lauf.leer || kind == null) return super.paint(context, offset);
    final hub = lauf.hub;
    final form =
        lauf.form(size.height, rand: _w.rand, seite: _w.rand, waechst: _w.waechst).shift(offset);
    // WAS EIGENE EBENEN HAT, laesst sich hier weder beschneiden noch zweimal zeichnen.
    final linse = hub > .01 && _w.stufe != GlasStufe.flach && !kind.needsCompositing;
    maleWahl(context.canvas, form,
        fuellung: _w.fuellung,
        saum: _w.saum,
        schatten: _w.schatten,
        klar: linse ? hub : 0,
        dichte: _w.dichte);
    if (!linse) return super.paint(context, offset);
    maleGebrochen(context, form, hub,
        brechend: _w.stufe == GlasStufe.brechend, male: () => context.paintChild(kind, offset));
  }
}

/// Die Wahl selbst. [klar]: 0 eine Flaeche, 1 fast nur noch Kante, Licht und Schatten.
void maleWahl(Canvas canvas, RSuperellipse form,
    {required Color fuellung,
    BorderSide? saum,
    bool schatten = false,
    required double klar,
    required double dichte}) {
  if (schatten && klar < 1) {
    canvas.drawRSuperellipse(
        form.shift(const Offset(0, 1)),
        Paint()
          ..color = Color.fromRGBO(0, 0, 0, .12 * (1 - klar))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
  }
  canvas.drawRSuperellipse(
      form, Paint()..color = fuellung.withValues(alpha: fuellung.a * (1 - .6 * klar)));
  if (saum case final s? when s.style != BorderStyle.none) {
    canvas.drawRSuperellipse(
        form.deflate(s.width / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = s.width
          ..color = s.color);
  }
  if (klar > 0) {
    maleKante(canvas, form, werte: GlasWerte.hier(), dichte: dichte, sicht: klar);
  }
}

/// So sieht die Linse: in der Mitte ein wenig vergroessert, und zum Rand hin gestaucht, bis man
/// dort um [_saum] Punkt hinausschaut. IN [_ringe] SCHRITTEN, jeder kaum mehr als ein Punkt:
/// mit dreien war ein Wort am Rand in Stuecke geschnitten.
const _gross = 1.1, _saum = 3.0, _ringe = 7;

/// Zeichnet mit [male] einmal um [form] herum und dann darin, gebrochen.
void maleGebrochen(PaintingContext context, RSuperellipse form, double hub,
    {required bool brechend, required VoidCallback male}) {
  final c = context.canvas;
  final kasten = form.outerRect, m = kasten.center;
  final x = kasten.width / 2, y = kasten.height / 2;
  c
    ..save()
    ..clipPath(Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(kasten.inflate(4000))
      ..addRSuperellipse(form));
  male();
  c.restore();
  final rand = brechend ? math.min(13.0, math.min(x, y) * .5) : 0.0;
  void teil(double von, double? bis, double sx, double sy) {
    final weg = Path()
      ..fillType = PathFillType.evenOdd
      ..addRSuperellipse(form.deflate(von));
    // EIN DRITTEL PUNKT UEBERLAPPEN SIE: sonst stand zwischen zweien eine feine Naht.
    if (bis != null) weg.addRSuperellipse(form.deflate(bis + .35));
    c
      ..save()
      ..clipPath(weg)
      ..translate(m.dx, m.dy)
      ..scale(1 + (sx - 1) * hub, 1 + (sy - 1) * hub)
      ..translate(-m.dx, -m.dy);
    male();
    c.restore();
  }

  for (var i = 0; rand > 0 && i < _ringe; i++) {
    final von = rand * i / _ringe, s = von + rand / _ringe / 2;
    final t = Curves.easeInOut.transform(s / rand);
    // Wer [s] vom Rand steht, sieht, was um so viel weiter aussen liegt.
    double streck(double halb) {
      final innen = -(halb - rand) * (1 - 1 / _gross);
      return (halb - s) / (halb - s + _saum + (innen - _saum) * t);
    }

    teil(von, von + rand / _ringe, streck(x), streck(y));
  }
  teil(rand, null, _gross, _gross);
}
