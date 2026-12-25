// glas_eigen.dart — das Glas auf Android, Windows, Linux und im Browser. Dort gibt es
// Apples Material nicht, also zeichnet BitDM es selbst, an derselben Stelle im Stapel und
// aus denselben [GlasFormen].
//
// WAS UEBEREINANDER LIEGT, von unten:
//  1. DER NEBEL: der Inhalt darunter, weich, heller oder dunkler und kraeftiger in der Farbe
//  2. DIE BRECHUNG (shaders/glas.frag): derselbe Inhalt, fast scharf, am Rand gespiegelt und
//     mit Farbsaum, als duenne Schicht darueber. Nur in der Stufe [GlasStufe.brechend].
//  3. darueber [GlasRand], ausgespart unter dem Glas
//  4. Schatten, Ton und Glanzkante ([maleKante]), aus [GlasForm] selbst
// Die Werte sind an Apples Glas abgelesen (BERICHT.md). Ohne Schritt 2 bleibt alles andere
// gleich: die einfache Stufe sieht aus wie dasselbe Glas, nur ohne Linse.
//
// ANDERS ALS AM MAC LIEGT DER WEICHE RAND UEBER DIESER EBENE, nicht darunter. Apples Glas
// nimmt den Inhalt, wie er war, bevor der Rand ihn ausblendet (gemessen: im Glas aendert der
// Rand 0,5 von 100). Laege er darunter, haette das Glas hier nichts mehr zu brechen.
//
// WOHER DIE BRECHUNG IHR BILD NIMMT, ist die eine Weiche:
//  * Impeller (Android ab 10): Hintergrundfilter mit eigenem Shader.
//  * Skia (Windows, Linux, altes Android): den Filter gibt es dort nicht, Flutter wirft.
//    Deshalb wird alles, was unter der Ebene liegt (glas_abzug.dart), noch einmal in ein
//    kleines Bild gezeichnet, und derselbe Shader liest daraus. Nur die Streifen, auf denen Glas liegt.
//  * CanvasKit (Browser): derselbe Weg waere viel zu langsam, Flutter liest dort jedes solche
//    Bild von der Grafikkarte zurueck und laedt es wieder hinauf (gemessen: 12 bis 35 ms). Also
//    ohne Shader und ohne Bild: der Inhalt wird in fuenf Ringen vom Rand nach innen noch einmal
//    gezeichnet, jeder um die Mitte gestreckt, und das Ganze ein wenig weich ([_ausRingen]). Der
//    Farbsaum fehlt dort.
//
// GEZEICHNET WIRD BEIM ZUSAMMENLEGEN DES BILDES ([Layer.addToScene]): da liegt alles, auch
// was nur gerollt oder verschoben wurde, und das Glas kommt nie ein Bild zu spaet. Eigene
// Bilder loest es keine aus.
//
// EIN HINTERGRUND FUER ALLES (nur Impeller). Jeder Hintergrundfilter kostet sonst einen Wechsel
// des ganzen Bildes, und das ist auf dem Handy das Teure daran. Nebel, Brechung und weicher
// Rand nennen deshalb dieselbe Nummer ([GlasFormen.hintergrund]): Impeller holt das Bild
// einmal, und alle lesen es, wie es VOR dem Glas war. ZWEI FILTER MIT EINER NUMMER DUERFEN NIE
// GLEICH SEIN: gleiche rechnet Impeller zusammen ueber das ganze Fenster und zeichnet sie ohne
// eigene Ebene, und was darin maskiert (`dstIn`), schneidet dann ein Loch bis ins Schwarze
// (impeller/display_list/canvas.cc, `all_filters_equal`). Dafuer sorgt [ungleich].
//
// KEINE [Opacity] DARUM: ihre Zwischenebene ist fuer beide Wege ein leerer Hintergrund.

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../core/glas.dart';
import 'glas_abzug.dart';
import 'glas_ebene.dart';
import 'glas_guete.dart';

/// Ein Stueck Glas, wie es in diesem Bild liegt.
@immutable
class GlasStueck {
  const GlasStueck({
    required this.nr,
    required this.lage,
    required this.rund,
    required this.rang,
    this.ton,
    this.sicht = 1,
    this.dunkel,
    this.linse = true,
  });

  /// Ob es brechen soll. Unter einem dichten Schleier (Menue, Dialog, Blatt) saehe man davon
  /// nichts, und jede Linse kostet auf dem Handy eine eigene Zwischenebene.
  final bool linse;

  /// Haelt es hell oder dunkel fest ([GlasForm.dunkel]).
  final bool? dunkel;

  final int nr, rang;
  final Rect lage;
  final double rund, sicht;
  final Color? ton;

  RSuperellipse get form => RSuperellipse.fromRectAndRadius(lage, Radius.circular(rund));

  /// Voll getoentes Glas laesst nichts durch: dann braucht es auch keinen Filter.
  bool get dicht => ton != null && ton!.a >= 1;

  @override
  bool operator ==(Object other) =>
      other is GlasStueck &&
      other.nr == nr &&
      other.rang == rang &&
      other.lage == lage &&
      other.rund == rund &&
      other.sicht == sicht &&
      other.dunkel == dunkel &&
      other.linse == linse &&
      other.ton == ton;
  @override
  int get hashCode => Object.hash(nr, rang, lage, rund, sicht, ton);
}

/// Wie das Material aussieht. Ohne den Schleier: den malt [GlasForm], wie am Mac.
@immutable
class GlasWerte {
  const GlasWerte({
    required this.nebel,
    required this.scharf,
    required this.rand,
    required this.hell,
    required this.bunt,
    required this.grund,
    required this.glanz,
    required this.auflage,
    required this.linieOben,
    required this.linieSeite,
    required this.schatten,
    required this.flach,
  });

  /// So weich ist der Nebel. Am Mac nimmt Apple weniger als die Haelfte.
  final double nebel;

  /// Ein Bildpunkt wird [scharf] mal der gebrochene Inhalt, [hell] mal die Helligkeit und
  /// [bunt] mal die Farbigkeit des Nebels, und [grund]. Am Rand kommt vom gebrochenen Inhalt
  /// noch [rand] dazu.
  final double scharf, rand, hell, bunt, grund;

  /// Deckkraft von Glanzkante, Haarlinie und Schatten, und was Glas auf Glas heller wird.
  final double glanz, linieOben, linieSeite, schatten, auflage;

  /// Die Flaeche der Stufe [GlasStufe.flach]: so sieht das Glas vor leerem Grund aus.
  final Color flach;

  /// ABGELESEN AM IPHONE 17 (iOS 27.3) UND AM MAC (27.3.1), im Mittel auf 1,5 von 100 genau.
  /// Beim Mac ist eingerechnet, was glas_rand.dart dort unter den Kapseln daempft.
  ///
  /// ZWEI ABWEICHUNGEN MIT ABSICHT: [scharf] ist unter dem Finger groesser als bei Apple
  /// (hell 0,09, dunkel 0,13), weil es hier weicher ist und man die Brechung sonst nicht sieht.
  /// Und im Dunkeln ist [hell] kleiner (Apple 0,55): vor einem weissen Foto kaeme weisse
  /// Schrift sonst auf 3,6 : 1. So hat gedaempfte Schrift vor jeder Farbe ueber 4,5 : 1,
  /// am schlechtesten vor reinem Gruen im Dunkeln (glas_eigen_test.dart).
  static const handHell = GlasWerte(
      nebel: 14, scharf: 0.14, rand: 0.10, hell: 0.27, bunt: 0.75, grund: 0.59,
      glanz: 0.55, linieOben: 0.09, linieSeite: 0.28, schatten: 0.05, auflage: 0.4, flach: Color(0xF5FDFDFD));
  static const handDunkel = GlasWerte(
      nebel: 14, scharf: 0.18, rand: 0.22, hell: 0.18, bunt: 0.80, grund: 0.145,
      glanz: 0.20, linieOben: 0.10, linieSeite: 0.25, schatten: 0.10, auflage: 0.09, flach: Color(0xF0252525));
  static const macHell = GlasWerte(
      nebel: 6, scharf: 0.23, rand: 0.10, hell: 0.01, bunt: 0.68, grund: 0.76,
      glanz: 0.60, linieOben: 0.08, linieSeite: 0.27, schatten: 0.05, auflage: 0.4, flach: Color(0xF5FDFDFD));
  static const macDunkel = GlasWerte(
      nebel: 6, scharf: 0.18, rand: 0.22, hell: 0.05, bunt: 0.50, grund: 0.20,
      glanz: 0.24, linieOben: 0.20, linieSeite: 0.60, schatten: 0.18, auflage: 0.08, flach: Color(0xF2404040));

  /// Was gerade gilt. OHNE DURCHSICHT (Kontrast, "Transparenz reduzieren") unter dem Finger
  /// deckend, mit kraeftigerer Linie; unter dem Zeiger macht das [GlasForm.deckend].
  static GlasWerte hier({bool? dunkel}) {
    final stand = Glas.instanz.stand.value;
    final w = fuer(dunkel: dunkel ?? stand.dunkel, hand: appleHand);
    return !deckt ? w : w._deckend(stand.mehrKontrast);
  }

  /// Ob gar nichts durchscheinen soll.
  static bool get deckt {
    final stand = Glas.instanz.stand.value;
    return stand.ohneTransparenz || stand.mehrKontrast;
  }

  GlasWerte _deckend(bool kontrast) => GlasWerte(
      nebel: nebel, scharf: scharf, rand: rand, hell: hell, bunt: bunt, grund: grund,
      glanz: glanz * 0.4,
      linieOben: kontrast ? 0.6 : linieSeite, linieSeite: kontrast ? 0.6 : linieSeite,
      schatten: schatten, auflage: auflage, flach: flach.withValues(alpha: 1));

  /// DIE SEITENLEISTE LAESST MEHR FARBE DURCH und bricht nichts: sie reicht bis an den Rand, und
  /// darunter liegt nur ein Widerschein, dessen Helligkeit apple_spiegel.dart begrenzt.
  /// Abgelesen am Mac (27.3.1) an vier Stellen der Leiste: was darunter liegt, wird um ein
  /// Zehntel heller, die Farbe bleibt.
  static const leisteHell = GlasWerte(
      nebel: 9, scharf: 0, rand: 0, hell: 1, bunt: 1.05, grund: 0.08,
      glanz: 0, linieOben: 0, linieSeite: 0, schatten: 0, auflage: 0, flach: Color(0xF5F7FAFD));
  static const leisteDunkel = GlasWerte(
      nebel: 9, scharf: 0, rand: 0, hell: 1, bunt: 1.0, grund: 0.095,
      glanz: 0, linieOben: 0, linieSeite: 0, schatten: 0, auflage: 0, flach: Color(0xF236393E));

  static GlasWerte fuer({required bool dunkel, required bool hand}) =>
      hand ? (dunkel ? handDunkel : handHell) : (dunkel ? macDunkel : macHell);

  /// Der Nebel als Farbmatrix. Liegt die Brechung darueber, nimmt sie ihm [scharf] von seiner
  /// Wirkung weg, deshalb wird durch den Rest geteilt. Ohne sie uebernimmt er ihren Teil.
  List<double> matrix({required bool brechend}) {
    const grau = [0.2126, 0.7152, 0.0722];
    final t = brechend ? 1 / (1 - scharf) : 1.0, mehr = brechend ? 0.0 : scharf;
    return [
      for (var z = 0; z < 3; z++) ...[
        for (var s = 0; s < 3; s++) t * (grau[s] * (hell - bunt) + (z == s ? bunt + mehr : 0)),
        0,
        t * grund * 255,
      ],
      0, 0, 0, 1, 0,
    ];
  }
}

/// Die Glasebene fuer alles ausser Mac und iPhone. Schnittstelle: [GlasEbene].
class EigeneGlasEbene extends StatefulWidget {
  const EigeneGlasEbene(this.formen, {super.key});

  final GlasFormen formen;

  /// So tief ist die Linse, so breit ihr Rand und ihr Farbsaum.
  /// Dazu, wie weich die Brechung ist: so viel, dass keine Buchstaben im Glas stehen.
  static const tiefe = 17.6, breite = 12.0, saum = 0.12, weich = 3.0;

  static ui.FragmentProgram? _programm;
  static Future<void>? _laedt;

  /// Vor dem ersten Bild aufrufen, dann fehlt die Brechung nie. Schlaegt es fehl, bleibt es
  /// bei der einfachen Stufe.
  static Future<void> lade() => _laedt ??= () async {
        // Der Browser rechnet ohne Shader ([_GlasLayer._ausRingen]) und hat ihn nicht dabei.
        if (GlasGuete.weg == GlasWeg.ringe) return;
        try {
          _programm = await ui.FragmentProgram.fromAsset('shaders/glas.frag');
        } catch (e) {
          debugPrint('Glas ohne Brechung: $e');
        }
      }();

  @override
  State<EigeneGlasEbene> createState() => _EigeneGlasEbeneState();
}

class _EigeneGlasEbeneState extends State<EigeneGlasEbene> {
  @override
  void initState() {
    super.initState();
    if (GlasGuete.weg != GlasWeg.ringe && EigeneGlasEbene._programm == null) {
      unawaited(EigeneGlasEbene.lade().then((_) => mounted ? setState(() {}) : null));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([Glas.instanz.stand, GlasGuete.stufe]),
        builder: (context, _) => _Flaeche(
          formen: widget.formen,
          dunkel: Glas.instanz.stand.value.dunkel,
          dichte: MediaQuery.devicePixelRatioOf(context),
          stufe: GlasWerte.deckt
              ? GlasStufe.flach
              : GlasGuete.stufe.value == GlasStufe.brechend &&
                  GlasGuete.weg != GlasWeg.ringe &&
                  EigeneGlasEbene._programm == null
              ? GlasStufe.einfach
              : GlasGuete.stufe.value,
        ),
      );
}

class _Flaeche extends LeafRenderObjectWidget {
  const _Flaeche(
      {required this.formen, required this.dunkel, required this.dichte, required this.stufe});

  final GlasFormen formen;
  final bool dunkel;
  final double dichte;
  final GlasStufe stufe;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderEigen(this);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderEigen).w = this;
}

class _RenderEigen extends RenderBox {
  _RenderEigen(this._w);

  _Flaeche _w;
  set w(_Flaeche neu) {
    if (neu.formen == _w.formen && neu.dunkel == _w.dunkel && neu.dichte == _w.dichte &&
        neu.stufe == _w.stufe) {
      return;
    }
    _w = neu;
    markNeedsPaint();
  }

  final _halt = LayerHandle<_GlasLayer>();

  @override
  bool get sizedByParent => true;
  @override
  bool get alwaysNeedsCompositing => true;
  @override
  bool get isRepaintBoundary => true;
  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;
  @override
  bool hitTestSelf(Offset position) => false;

  @override
  void paint(PaintingContext context, Offset offset) {
    context.addLayer((_halt.layer ??= _GlasLayer(this))
      ..ort = offset
      .._bilder.vergiss());
  }

  @override
  void dispose() {
    _halt.layer = null;
    super.dispose();
  }
}

/// Was sich beim Rollen nicht aendert.
class _Bilder {
  List<GlasStueck>? von;
  ui.Picture? auflage;

  /// Je Nebel seine Formen, und ein Bild nur, solange eine davon erst kommt oder geht.
  final gruppen = <(Path, ui.Picture?)>[];

  void vergiss() {
    von = null;
    auflage?.dispose();
    for (final (_, m) in gruppen) {
      m?.dispose();
    }
    auflage = null;
    gruppen.clear();
  }
}

class _GlasLayer extends Layer {
  _GlasLayer(this.render);

  final _RenderEigen render;
  Offset ort = Offset.zero;

  final _bilder = _Bilder();
  final _linsen = <ui.FragmentShader>[];
  ui.Picture? _brechung;

  /// IM BROWSER NACH DEM BILD WEGWERFEN: die Maske darin ist ein Abzug, und Flutter raeumt nur
  /// die ab, die zu seinen eigenen Ebenen gehoeren.
  final _masken = <ui.EngineLayer>[];

  Size _platz = Size.zero;

  @override
  bool get alwaysNeedsAddToScene => true;
  @override
  bool supportsRasterization() => true;

  @override
  void dispose() {
    _bilder.vergiss();
    _brechung?.dispose();
    for (final l in _linsen) {
      l.dispose();
    }
    super.dispose();
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    engineLayer = builder.pushOffset(ort.dx, ort.dy, oldLayer: engineLayer as ui.OffsetEngineLayer?);
    for (final m in _masken) {
      m.dispose();
    }
    _masken.clear();
    if (render.attached && render.hasSize) _zeichne(builder);
    builder.pop();
  }

  void _zeichne(ui.SceneBuilder b) {
    final w = render._w;
    final alle = w.formen.lies(render);
    if (alle.isEmpty) return;
    final werte = GlasWerte.hier(dunkel: alle.first.dunkel);
    if (!listEquals(alle, _bilder.von)) _baue(alle, werte);

    final klar = _fest(alle);
    if (klar.isNotEmpty && w.stufe != GlasStufe.flach) {
      final gruppen = _gruppen(klar);
      final bricht = w.stufe == GlasStufe.brechend &&
          (GlasGuete.weg == GlasWeg.filter || allesGezeichnet(this));
      final matrix = werte.matrix(brechend: bricht);
      final leiste = _leiste(alle.first.dunkel ?? w.dunkel);
      final nummer = GlasGuete.teilen ? w.formen.hintergrund : null;
      for (final (i, (form, maske)) in _bilder.gruppen.indexed) {
        final unten = _istLeiste(gruppen[i]);
        b.pushClipPath(form);
        final ebene = b.pushBackdropFilter(
            unten
                ? _nebel(leiste.matrix(brechend: false), leiste.nebel, i)
                : _nebel(matrix, werte.nebel, i),
            backdropId: nummer);
        if (maske != null) {
          b.addPicture(Offset.zero, maske, willChangeHint: true);
          _masken.add(ebene);
        }
        b.pop();
        b.pop();
      }
      if (bricht && !gruppen.every(_ohneLinse)) {
        switch (GlasGuete.weg) {
          case GlasWeg.filter:
            _filter(b, gruppen, w.dichte, werte, nummer);
          case GlasWeg.bild:
            _lege(b, _ausBild(gruppen, w.dichte, werte));
          case GlasWeg.ringe:
            _lege(b, _ausRingen(gruppen, werte));
        }
      }
    }
    if (_bilder.auflage case final a?) b.addPicture(Offset.zero, a);
  }

  static GlasWerte _leiste(bool dunkel) =>
      dunkel ? GlasWerte.leisteDunkel : GlasWerte.leisteHell;

  /// Eine Seitenleiste bis an den Rand des Fensters: keine Rundung, also keine Linse.
  static bool _istLeiste(List<GlasStueck> g) => g.first.rang == 0 && g.first.rund == 0;

  /// Was ohne Linse bleibt.
  static bool _ohneLinse(List<GlasStueck> g) => _istLeiste(g) || !g.any((f) => f.linse);

  /// AUF IMPELLER ERST DIE FARBE, DANN DER WEICHZEICHNER: umgekehrt kaeme das weiche Bild in
  /// Kaestchen von acht Bildpunkten heraus. Impeller rechnet es verkleinert, und seine
  /// Farbmatrix liest es ohne Glaettung (color_matrix_filter_contents.cc). Anders als auf Skia
  /// wird dabei schon vor dem Verwischen abgeschnitten, was ueber Weiss oder unter Schwarz
  /// liegt; zu sehen ist das kaum.
  static ui.ImageFilter _nebel(List<double> matrix, double weich0, int nr) {
    final farbe = ColorFilter.matrix(matrix);
    final s = ungleich(weich0, nr);
    final weich = ui.ImageFilter.blur(sigmaX: s, sigmaY: s, tileMode: TileMode.mirror);
    return ui.ImageFilter.isShaderFilterSupported
        ? ui.ImageFilter.compose(outer: weich, inner: farbe)
        : ui.ImageFilter.compose(outer: farbe, inner: weich);
  }

  /// Was wirklich Inhalt unter sich hat. GLAS AUF GLAS (Filter, Reiter auf der Seitenleiste)
  /// bricht nicht noch einmal, es wird nur heller.
  static List<GlasStueck> _klar(List<GlasStueck> alle) => [
        for (final f in alle)
          if (!f.dicht && !_aufGlas(f, alle)) f,
      ];

  /// Dasselbe ohne die grossen Tafeln, die gerade erst kommen oder gehen: ein Menue, das waechst,
  /// und ein Blatt, das noch unter den Rand reicht. IHR NEBEL WAERE BEI JEDEM BILD EINE ANDERS
  /// GROSSE ZWISCHENEBENE, und das kostete auf dem Handy mehr Speicher als alles andere. Unter
  /// ihrem dichten Schleier sieht man die eine Fuenftelsekunde nichts davon.
  List<GlasStueck> _fest(List<GlasStueck> alle) {
    final platz = (Offset.zero & render.size).inflate(1);
    return [
      for (final f in _klar(alle))
        if (f.linse || f.sicht >= 1 && platz.expandToInclude(f.lage) == platz) f,
    ];
  }

  static bool _aufGlas(GlasStueck f, List<GlasStueck> alle) =>
      f.rang > 0 && alle.any((l) => l.rang == 0 && l.lage.inflate(0.5).contains(f.lage.center));

  /// Ein Weichzeichner rechnet ueber das ganze Rechteck um seine Formen. Was weit
  /// auseinander liegt (Kopf und Schreibzeile), bekommt deshalb jedes seinen eigenen.
  static List<List<GlasStueck>> _gruppen(List<GlasStueck> klar) {
    final aus = <List<GlasStueck>>[
      for (final f in klar)
        if (f.rang == 0) [f],
    ];
    final rest = [for (final f in klar) if (f.rang != 0) f]
      ..sort((a, b) => a.lage.top.compareTo(b.lage.top));
    var unten = double.negativeInfinity;
    for (final f in rest) {
      // ACHT FORMEN KENNT DER SHADER, mehr hat keine Seite von BitDM nebeneinander.
      f.lage.top > unten + 42 || aus.last.length == 8
          ? aus.add([f])
          : aus.last.add(f);
      unten = math.max(unten, f.lage.bottom);
    }
    return aus;
  }

  // ---- Was sich nur mit den Formen aendert ----

  void _baue(List<GlasStueck> alle, GlasWerte v) {
    _bilder
      ..vergiss()
      ..von = alle;
    final flach = render._w.stufe == GlasStufe.flach;
    final oben = [for (final f in alle) if (!f.dicht && _aufGlas(f, alle)) f];
    final fest = _fest(alle), los = [for (final f in _klar(alle)) if (!fest.contains(f)) f];
    if (oben.isNotEmpty || los.isNotEmpty || flach) {
      _bilder.auflage = _bild((c) {
        for (final f in flach ? _klar(alle) : los) {
          final farbe = _istLeiste([f]) ? _leiste(f.dunkel ?? render._w.dunkel).flach : v.flach;
          c.drawRSuperellipse(f.form, Paint()..color = farbe.withValues(alpha: farbe.a * f.sicht));
        }
        for (final f in oben) {
          c.drawRSuperellipse(
              f.form, Paint()..color = Color.fromRGBO(255, 255, 255, v.auflage * f.sicht));
        }
      });
    }
    for (final g in _gruppen(fest)) {
      final form = Path();
      for (final f in g) {
        form.addRSuperellipse(f.form);
      }
      _bilder.gruppen.add((
        form,
        g.every((f) => f.sicht >= 1)
            ? null
            : _bild((c) {
                for (final f in g) {
                  c.drawRSuperellipse(
                      f.form.inflate(1),
                      Paint()
                        ..blendMode = BlendMode.dstIn
                        ..color = Color.fromRGBO(0, 0, 0, f.sicht));
                }
              })
      ));
    }
  }

  static ui.Picture _bild(void Function(Canvas) male) {
    final r = ui.PictureRecorder();
    male(Canvas(r));
    return r.endRecording();
  }

  // ---- Die Brechung ----

  ui.FragmentShader _linse(int i) {
    while (_linsen.length <= i) {
      _linsen.add(EigeneGlasEbene._programm!.fragmentShader());
    }
    return _linsen[i];
  }

  /// Von der Ebene zum Fenster: Versatz und Massstab. Gedreht wird Glas nicht.
  ///
  /// UEBER DIE EBENEN UND NICHT UEBER [RenderObject.getTransformTo]: faehrt eine Seite herein,
  /// liegt sie als Bild da ([GlasAbbild]), und beim Aufnehmen zaehlt dessen Rand und nicht der des
  /// Fensters. Die Wurzel rechnet nur Punkte in Bildpunkte um, sie bleibt weg.
  (Offset, double) get _zumFenster {
    final weg = <Layer>[this];
    for (ContainerLayer? p = parent; p != null; p = p.parent) {
      weg.add(p);
    }
    final m = Matrix4.identity();
    for (var i = weg.length - 2; i > 0; i--) {
      (weg[i] as ContainerLayer).applyTransform(weg[i - 1], m);
    }
    return (MatrixUtils.transformPoint(m, ort), m.getMaxScaleOnAxis());
  }

  void _setze(ui.FragmentShader s, Size bild, Offset hier, double hierMass, double hierPunkte, Offset bildOrt,
      double bildMass, Rect grenze, List<GlasStueck> formen, Offset fenster, double mass, GlasWerte v) {
    var i = 0;
    void f(double v) => s.setFloat(i++, v);
    void vier(double a, double b, double c, double d) {
      f(a);
      f(b);
      f(c);
      f(d);
    }

    f(bild.width);
    f(bild.height);
    vier(hier.dx, hier.dy, hierMass, hierPunkte);
    vier(bildOrt.dx, bildOrt.dy, bildMass, 0);
    vier(grenze.left, grenze.top, grenze.right, grenze.bottom);
    vier(EigeneGlasEbene.tiefe * mass, EigeneGlasEbene.breite * mass, EigeneGlasEbene.saum,
        EigeneGlasEbene.weich * mass);
    vier(v.scharf, v.rand, 0, 0);
    for (var n = 0; n < 8; n++) {
      if (n < formen.length) {
        final l = formen[n].lage;
        final o = l.topLeft * mass + fenster;
        vier(o.dx, o.dy, o.dx + l.width * mass, o.dy + l.height * mass);
      } else {
        vier(0, 0, 0, 0);
      }
    }
    for (var n = 0; n < 8; n++) {
      n < formen.length
          ? vier(formen[n].rund * mass, formen[n].sicht, 0, 0)
          : vier(0, 0, 0, 0);
    }
  }

  void _lege(ui.SceneBuilder b, ui.Picture neu) {
    _brechung?.dispose();
    b.addPicture(Offset.zero, _brechung = neu, willChangeHint: true);
  }

  // JE GRUPPE FUER SICH: die Ebene eines Filters ist so gross wie das Rechteck um seine Formen.
  // Von der Kopfzeile bis zur Schreibzeile waere das der ganze Schirm.
  void _filter(ui.SceneBuilder b, List<List<GlasStueck>> gruppen, double dichte, GlasWerte werte,
      int? nummer) {
    final (fenster, mass) = _zumFenster;
    final ganz = fenster & (render.size * mass);
    for (final (n, g) in gruppen.indexed) {
      if (_ohneLinse(g)) continue;
      final s = _linse(n);
      // Ein halber Bildpunkt Abstand vom Rand: dahinter liest der Filter Leeres.
      _setze(s, Size.zero, Offset.zero, 1 / dichte, 1, Offset.zero, dichte,
          ganz.deflate(0.5 / dichte), g, fenster, mass, werte);
      b
        ..pushClipPath(_bilder.gruppen[n].$1)
        // JEDES MAL EIN NEUER FILTER: er merkt sich die Werte von dem Augenblick, in dem er
        // entsteht.
        ..pushBackdropFilter(ui.ImageFilter.shader(s), backdropId: nummer)
        ..pop()
        ..pop();
    }
  }

  ui.Picture _ausBild(List<List<GlasStueck>> alle, double dichte, GlasWerte werte) {
    final gruppen = [for (final g in alle) if (!_ohneLinse(g)) g];
    final (fenster, mass) = _zumFenster;
    // Die Streifen stehen untereinander in EINEM Bild.
    final streifen = <(Rect, double)>[]; // im Fenster, und wo er im Bild anfaengt
    var hoch = 0.0, breit = 0.0;
    final ganz = fenster & (render.size * mass);
    for (final g in gruppen) {
      var r = g.first.lage;
      for (final f in g) {
        r = r.expandToInclude(f.lage);
      }
      r = Rect.fromLTRB(r.left * mass, r.top * mass, r.right * mass, r.bottom * mass)
          .shift(fenster)
          .inflate(2)
          .intersect(ganz);
      if (r.isEmpty) r = Rect.fromLTWH(ganz.left, ganz.top, 1, 1);
      streifen.add((r, hoch));
      hoch += r.height + 2;
      breit = math.max(breit, r.width);
    }
    final fein = math.min(dichte, GlasGuete.feinheit);
    double auf(double v, double da) {
      final n = (v * fein / 64).ceil() * 64.0;
      return n > da || n < da / 2 ? n : da;
    }

    _platz = Size(auf(breit, _platz.width), auf(hoch, _platz.height));
    final abzug = _bild((c) {
      c.scale(fein);
      for (final (r, y) in streifen) {
        c
          ..save()
          ..translate(-r.left, y - r.top)
          ..clipRect(r);
        maleDarunter(c, this);
        c.restore();
      }
    });
    final bild = abzug.toImageSync(_platz.width.toInt(), _platz.height.toInt());
    abzug.dispose();
    final fertig = _bild((c) {
      for (var n = 0; n < gruppen.length; n++) {
        final (r, y) = streifen[n];
        final g = gruppen[n];
        final s = _linse(n);
        _setze(s, _platz, fenster, mass, mass * dichte, Offset(r.left, r.top - y), fein,
            r.deflate(0.5 / fein), g, fenster, mass, werte);
        s.setImageSampler(0, bild, filterQuality: FilterQuality.low);
        for (final f in g) {
          c.drawPath(glasPfad(f.form), Paint()..shader = s);
        }
      }
      if (GlasGuete.zeigBild) {
        c.drawImageRect(bild, Offset.zero & _platz,
            const Offset(0, 300) & (_platz / fein), Paint());
      }
    });
    bild.dispose();
    return fertig;
  }

  /// So weit vom Rand faengt jeder Ring an, bis hinein, wo die Linse aufhoert.
  static const _raender = [0.0, 1.2, 2.8, 5.0, 8.0, 12.0];

  /// Wie weit man in der Tiefe [s] hineinsieht: dieselbe Kurve wie in shaders/glas.frag.
  @visibleForTesting
  static double tiefe(double s, double kurz) {
    final breite = math.min(EigeneGlasEbene.breite, kurz);
    final t = (1 - s / breite).clamp(0.0, 1.0);
    return EigeneGlasEbene.tiefe * breite / EigeneGlasEbene.breite * (1 - math.sqrt(1 - t * t));
  }

  ui.Picture _ausRingen(List<List<GlasStueck>> gruppen, GlasWerte v) {
    final (fenster, mass) = _zumFenster;
    final weich = ui.ImageFilter.blur(sigmaX: 1.6, sigmaY: 1.6, tileMode: TileMode.decal);
    return _bild((c) {
      for (final (n, g) in gruppen.indexed) {
        // DIE SEITENLEISTE NICHT: unter ihr liegt nur Widerschein, und sie waere allein so
        // teuer wie alles andere zusammen.
        if (g.first.rang == 0 || _ohneLinse(g)) continue;
        final form = _bilder.gruppen[n].$1, kasten = form.getBounds();
        // EINMAL ABZEICHNEN, OFT HINLEGEN.
        final inhalt = _bild((c) {
          c
            ..clipRect(kasten.inflate(2))
            ..scale(1 / mass)
            ..translate(-fenster.dx, -fenster.dy);
          maleDarunter(c, this);
        });
        c
          ..save()
          ..clipPath(form)
          ..saveLayer(
              kasten,
              Paint()
                ..imageFilter = weich
                // OHNE [GlasWerte.rand]: eine Ebene hat ueberall dieselbe Deckkraft, und unter
                // der Schrift kostete mehr davon Kontrast (4,4 statt 4,6 : 1).
                ..color = Color.fromRGBO(
                    0, 0, 0, v.scharf * g.map((f) => f.sicht).reduce(math.min)));
        for (final f in g) {
          final m = f.lage.center, x = f.lage.width / 2, y = f.lage.height / 2;
          final kurz = math.min(x, y);
          // VON AUSSEN NACH INNEN, jeder Ring deckt die Mitte des vorigen zu. Beschnitten wird
          // auf runde Ecken statt auf Apples Kurve: das rechnet die Grafikkarte von selbst,
          // einen Pfad muesste der Prozessor zerlegen. Den Rand schneidet [form].
          for (var i = 0; i < _raender.length && _raender[i] < kurz - 1; i++) {
            final von = _raender[i], bis = i + 1 < _raender.length ? _raender[i + 1] : von;
            final s = (von + math.min(bis, kurz - 1)) / 2;
            final d = i + 1 < _raender.length ? tiefe(s, kurz) * f.sicht : 0.0;
            double streck(double halb) => 1 / math.max(1 - d / (halb - s), 0.15);
            c
              ..save()
              ..clipRRect(RRect.fromRectAndRadius(f.lage.deflate(von),
                  Radius.circular(math.max(f.rund - von, 0))))
              ..translate(m.dx, m.dy)
              ..scale(streck(x), streck(y))
              ..translate(-m.dx, -m.dy)
              ..drawPicture(inhalt)
              ..restore();
          }
        }
        c
          ..restore()
          ..restore();
        inhalt.dispose();
      }
    });
  }
}

/// ALLES MIT FARBVERLAUF ODER SHADER ALS PFAD: `drawRSuperellipse` verschiebt im Browser
/// (CanvasKit) erst die Leinwand, und der Verlauf faengt dann woanders an.
Path glasPfad(RSuperellipse r) => Path()..addRSuperellipse(r);

/// Schatten, Ton und Kante. Oben und unten faengt die Kante Licht, an den Seiten steht sie
/// dunkel gegen den Grund. [dichte]: Bildpunkte je Punkt.
void maleKante(Canvas c, RSuperellipse form,
    {required GlasWerte werte,
    required double dichte,
    Color? ton,
    double sicht = 1,
    bool nurFlaeche = false}) {
  final r = form.outerRect, v = werte;
  if (r.height < 4 || sicht <= 0) return;
  if (nurFlaeche) {
    if (ton != null) c.drawRSuperellipse(form, Paint()..color = ton.withValues(alpha: ton.a * sicht));
    return;
  }
  c
    ..save()
    ..clipPath(Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(r.inflate(40))
      ..addRSuperellipse(form))
    ..drawRSuperellipse(
        form.shift(const Offset(0, 3)),
        Paint()
          ..color = Color.fromRGBO(0, 0, 0, v.schatten * sicht)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8))
    ..restore();
  if (ton != null) c.drawRSuperellipse(form, Paint()..color = ton.withValues(alpha: ton.a * sicht));

  final haar = math.max(1 / dichte, 0.5);
  final rund = math.min(form.tlRadiusY / r.height, 0.5);
  Paint strich(double b, Color farbe, List<double> a, List<double> wo) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = b
    ..shader = ui.Gradient.linear(r.topCenter, r.bottomCenter,
        [for (final x in a) farbe.withValues(alpha: (x * sicht).clamp(0, 1))], wo);
  c.drawPath(
      glasPfad(form.inflate(haar / 2)),
      strich(haar, const Color(0xFF000000), [v.linieOben, v.linieSeite, v.linieSeite, v.linieOben],
          [0, rund, 1 - rund, 1]));
  final aus = rund * 0.7;
  for (final (b, a) in [(1.0, v.glanz), (2.6, v.glanz * 0.35)]) {
    c.drawPath(glasPfad(form.deflate(b / 2)),
        strich(b, const Color(0xFFFFFFFF), [a, a * 0.12, a * 0.12, a], [0, aus, 1 - aus, 1]));
  }
}

/// Dieselbe Weichheit, um ein Hundertstel verschoben: sieht gleich aus und ist fuer Impeller
/// ein anderer Filter.
double ungleich(double weich, int nr) => weich + nr * 0.01;

/// Ein Hintergrundfilter mit einer Nummer von [GlasFormen.hintergrund]. Flutters eigener
/// [BackdropKey] gibt seine nicht heraus, und das Glas zeichnet an ihm vorbei.
class NummerFilterLayer extends BackdropFilterLayer {
  NummerFilterLayer({required this.nummer, required super.filter});

  final int? nummer;

  static int _letzte = 1 << 30; // Weit ueber denen, die Flutter vergibt.
  static int naechste() => _letzte++;

  @override
  void addToScene(ui.SceneBuilder builder) {
    engineLayer = builder.pushBackdropFilter(filter!,
        blendMode: blendMode,
        oldLayer: engineLayer as ui.BackdropFilterEngineLayer?,
        backdropId: nummer);
    addChildrenToScene(builder);
    builder.pop();
  }
}
