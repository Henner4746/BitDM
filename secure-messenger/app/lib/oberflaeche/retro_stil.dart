// retro_stil.dart: das Thema "Retro". Farben, Schrift, Kanten und das Thema fuer Flutters eigene
// Teile. Die Oberflaeche sieht aus wie ein Programm auf einem alten PC der Neunziger.
//
// ALLES SELBST GEZEICHNET: keine fremden Zeichen, Namen, Bilder oder Klaenge (docs/RETRO.md).
//
// DIE KANTE IST DAS GANZE THEMA. Zwei Punkte breit, oben und links hell, unten und rechts dunkel:
// erhaben. Andersherum: eingedrueckt. Kein Schatten, keine Rundung, kein Verlauf ausser in der
// Titelleiste.

import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';

import '../data.dart' show Pal;
import '../themen.dart' show Thema, symbolSchriften;
import 'app_thema.dart' show bitThema;
import 'glas_schrift.dart' show GlasSchriften, glasFest, glasSchrift, glasText;
import 'lesbar.dart' show lesbarePalette;
import 'retro_zeichen.dart' show RetroZeichen;

const retroId = 'retro';

/// Die Farben, hell oder dunkel. Die Kontraste rechnet test/oberflaeche/retro_stil_test.dart nach.
@immutable
class RetroFarben {
  const RetroFarben._({
    required this.dunkel,
    required this.hoch,
    required this.tisch,
    required this.flaeche,
    required this.flaecheHell,
    required this.feld,
    required this.tinte,
    required this.leise,
    required this.blass,
    required this.titelA,
    required this.titelB,
    required this.titelStill,
    required this.akzent,
    required this.eigen,
    required this.fremd,
    required this.zettel,
    required this.zettelTinte,
    required this.warn,
    required this.licht,
    required this.schatten,
    required this.kante,
    required this.scrim,
  });

  factory RetroFarben({required bool dunkel, bool hoch = false}) {
    final f = dunkel ? _dunkel : _hell;
    if (!hoch) return f;
    // HOHER KONTRAST: Schrift und Kanten ganz schwarz oder ganz weiss, die Flaechen bleiben.
    final voll = dunkel ? const Color(0xFFFFFFFF) : const Color(0xFF000000);
    return RetroFarben._(
      dunkel: dunkel, hoch: true, tisch: f.tisch, flaeche: f.flaeche, flaecheHell: f.flaecheHell,
      feld: dunkel ? const Color(0xFF000000) : f.feld,
      tinte: voll, leise: voll, blass: voll,
      titelA: dunkel ? const Color(0xFF3B2F80) : const Color(0xFF21175A),
      titelB: dunkel ? const Color(0xFF3B2F80) : const Color(0xFF21175A),
      titelStill: const Color(0xFF3A3733),
      akzent: dunkel ? const Color(0xFFE4DFFF) : const Color(0xFF21175A),
      eigen: f.eigen, fremd: f.fremd, zettel: f.zettel, zettelTinte: voll,
      warn: dunkel ? const Color(0xFFFFD3CC) : const Color(0xFF6B0F0B),
      licht: f.licht,
      schatten: dunkel ? const Color(0xFFFFFFFF) : const Color(0xFF3A3733),
      kante: voll, scrim: f.scrim,
    );
  }

  static const _hell = RetroFarben._(
    dunkel: false,
    hoch: false,
    tisch: Color(0xFF7FA8A2),
    flaeche: Color(0xFFCFCBC3),
    flaecheHell: Color(0xFFE6E3DC),
    feld: Color(0xFFFFFFFF),
    tinte: Color(0xFF16130F),
    leise: Color(0xFF46423B),
    blass: Color(0xFF524E47),
    titelA: Color(0xFF3B2F80),
    titelB: Color(0xFF4F4399),
    titelStill: Color(0xFF65615B),
    akzent: Color(0xFF3B2F80),
    eigen: Color(0xFFDDD7F6),
    fremd: Color(0xFFEFEDE7),
    zettel: Color(0xFFFBF2C0),
    zettelTinte: Color(0xFF2B2410),
    warn: Color(0xFF8C1D18),
    licht: Color(0xFFFFFFFF),
    schatten: Color(0xFF8B867C),
    kante: Color(0xFF2A2722),
    scrim: Color(0x66201D18),
  );

  static const _dunkel = RetroFarben._(
    dunkel: true,
    hoch: false,
    tisch: Color(0xFF1F2E2D),
    flaeche: Color(0xFF3B3942),
    flaecheHell: Color(0xFF4A4752),
    feld: Color(0xFF1C1B20),
    tinte: Color(0xFFF2F0F6),
    leise: Color(0xFFCBC8D3),
    blass: Color(0xFFBDB9C6),
    titelA: Color(0xFF5A4CB0),
    titelB: Color(0xFF6A5CC0),
    titelStill: Color(0xFF55525E),
    akzent: Color(0xFFC6BEFF),
    eigen: Color(0xFF403A66),
    fremd: Color(0xFF34323B),
    zettel: Color(0xFF4B4427),
    zettelTinte: Color(0xFFFAF1C6),
    warn: Color(0xFFFFB4A9),
    licht: Color(0xFF918C9E),
    schatten: Color(0xFF232127),
    kante: Color(0xFF0A090C),
    scrim: Color(0x99050507),
  );

  final bool dunkel, hoch;

  /// Der Schreibtisch hinter den Fenstern.
  final Color tisch;

  /// Woraus Fenster und Knoepfe sind; [flaecheHell] fuer das, was gewaehlt ist.
  final Color flaeche, flaecheHell;

  /// Der Grund eines eingedrueckten Felds.
  final Color feld;
  final Color tinte, leise, blass;

  /// Die Titelleiste von links nach rechts, und die eines Fensters, in dem man gerade nicht ist.
  final Color titelA, titelB, titelStill;
  Color get aufTitel => const Color(0xFFFFFFFF);

  /// Links und Zeichen auf Flaeche und Feld.
  final Color akzent;

  /// Was gewaehlt ist, steht hell auf dieser Farbe.
  Color get wahl => titelA;
  Color get aufWahl => aufTitel;

  final Color eigen, fremd;
  final Color zettel, zettelTinte, warn;

  /// Die drei Toene einer Kante.
  final Color licht, schatten, kante;
  final Color scrim;

  /// Der Umriss der gezeichneten Bilder: im Dunkeln tiefschwarz, sonst wie die Schrift.
  Color get zeichenRand => dunkel ? const Color(0xFF0A090C) : tinte;

  /// Dieselben Farben in den Rollen, die alle Bildschirme kennen.
  ///
  /// [Pal.surf2] IST DAS EINGEDRUECKTE FELD und [Pal.surf] die erhabene Flaeche: danach
  /// entscheidet [RetroKasten], welche Kante etwas bekommt.
  Pal get pal => Pal(
        shell: tisch,
        bg: flaeche,
        surf: flaecheHell,
        surf2: feld,
        navbg: flaeche,
        ink: tinte,
        muted: leise,
        dim: blass,
        line: schatten,
        lineSoft: schatten,
        accent: titelA,
        accLight: akzent,
        wash: akzent.withValues(alpha: .16),
        tint: zettel,
        tintLine: schatten,
        tintInk: zettelTinte,
        scrim: scrim,
        onAcc: aufTitel,
        accHover: akzent,
      );

  /// Sechs Farben fuer die Kennungsbilder.
  List<Color> get avatar => dunkel
      ? const [
          Color(0xFF7A6CD0), Color(0xFF4F9A92), Color(0xFFD18B2C),
          Color(0xFFD6D3CC), Color(0xFFB9564E), Color(0xFF2E2A45),
        ]
      : const [
          Color(0xFF5A4CB0), Color(0xFF4F9A92), Color(0xFFE0A73E),
          Color(0xFFF6F3EC), Color(0xFFC2413A), Color(0xFF2E2A45),
        ];
}

/// Eine Kante: wie sie steht und wie dick sie ist.
enum RetroArt {
  /// Zwei Punkte, kommt heraus: Fenster, Knoepfe.
  erhaben,

  /// Zwei Punkte, geht hinein: Felder, gedrueckte Knoepfe.
  versenkt,

  /// Ein Punkt hinein: Statuszeile, kleine Faecher.
  fach,

  /// Eine eingeritzte Linie ringsum: Gruppenrahmen.
  rille,

  /// Der Knopf, den die Eingabetaste meint: erhaben mit dunklem Umriss.
  haupt,

  /// Ein Zettel: ein Punkt dunkel ringsum.
  zettel,
}

/// Zeichnet die Kante [art] innen an [r].
void maleRetroKante(Canvas canvas, Rect r, RetroFarben f, RetroArt art) {
  final pinsel = Paint()..isAntiAlias = false;
  void ring(Rect r, Color oben, Color unten) {
    if (r.width < 2 || r.height < 2) return;
    pinsel.color = oben;
    canvas
      ..drawRect(Rect.fromLTRB(r.left, r.top, r.right, r.top + 1), pinsel)
      ..drawRect(Rect.fromLTRB(r.left, r.top + 1, r.left + 1, r.bottom), pinsel);
    pinsel.color = unten;
    canvas
      ..drawRect(Rect.fromLTRB(r.left, r.bottom - 1, r.right, r.bottom), pinsel)
      ..drawRect(Rect.fromLTRB(r.right - 1, r.top, r.right, r.bottom - 1), pinsel);
  }

  switch (art) {
    case RetroArt.erhaben:
      ring(r, f.licht, f.kante);
      ring(r.deflate(1), f.flaecheHell, f.schatten);
    case RetroArt.versenkt:
      ring(r, f.schatten, f.licht);
      ring(r.deflate(1), f.kante, f.flaecheHell);
    case RetroArt.fach:
      ring(r, f.schatten, f.licht);
    case RetroArt.rille:
      ring(r, f.schatten, f.licht);
      ring(r.deflate(1), f.licht, f.schatten);
    case RetroArt.haupt:
      ring(r, f.kante, f.kante);
      ring(r.deflate(1), f.licht, f.kante);
      ring(r.deflate(2), f.flaecheHell, f.schatten);
    case RetroArt.zettel:
      ring(r, f.kante, f.kante);
  }
}

/// Eine Flaeche mit Kante. EINE [BoxDecoration], weil jeder Kasten der App eine hat
/// (`_deko` in home/bausteine.dart).
class RetroKasten extends BoxDecoration {
  const RetroKasten(this.f, this.art, {super.color, super.border});

  final RetroFarben f;
  final RetroArt art;

  @override
  EdgeInsetsGeometry get padding => border?.dimensions ?? EdgeInsets.zero;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _KastenMaler(this);

  @override
  bool operator ==(Object other) =>
      other is RetroKasten && other.f == f && other.art == art && other.color == color && other.border == border;

  @override
  int get hashCode => Object.hash(f, art, color, border);
}

class _KastenMaler extends BoxPainter {
  _KastenMaler(this.k);
  final RetroKasten k;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final r = offset & configuration.size!;
    if (k.color case final c?) canvas.drawRect(r, Paint()..color = c..isAntiAlias = false);
    maleRetroKante(canvas, r, k.f, k.art);
  }
}

/// Dieselbe Kante als Form, fuer alles, was Flutter selbst zeichnet: Dialoge, Blaetter, Knoepfe,
/// Rollbalken.
class RetroForm extends OutlinedBorder {
  const RetroForm(this.f, [this.art = RetroArt.erhaben]) : super(side: BorderSide.none);

  final RetroFarben f;
  final RetroArt art;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  RetroForm copyWith({BorderSide? side}) => this;

  @override
  RetroForm scale(double t) => this;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => Path()..addRect(rect);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => Path()..addRect(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) =>
      maleRetroKante(canvas, rect, f, art);

  @override
  bool operator ==(Object other) => other is RetroForm && other.f == f && other.art == art;

  @override
  int get hashCode => Object.hash(f, art);
}

/// Die Schrift. INTER, die auch das Thema "Glas" mitbringt (SIL OFL 1.1), auf Mac und iPhone die
/// Helvetica des Geraets. Nur mager und fett: mehr gab es nicht.
abstract final class RetroSchrift {
  static bool get _amApfel =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS);

  /// Fuer Flutters eigene Teile.
  static String get familie => _amApfel ? 'Helvetica Neue' : glasText;
  static String get familieFest => _amApfel ? 'Menlo' : glasFest;

  /// Vor dem ersten Bild, wie bei "Glas". Null: nichts zu holen.
  static Future<void>? vorDemBild() => _amApfel || GlasSchriften.geladen ? null : GlasSchriften.lade();

  /// Die Groesse, die ein Entwurf nennt, hier etwas groesser: seine kleinsten Grade sind fuer eine
  /// Schrift mit fester Breite gedacht.
  static double grad(double g) => switch (g) {
        < 9 => 11,
        < 11 => 12,
        < 12 => 13,
        < 13 => 13.5,
        < 14 => 14.5,
        < 16 => 15.5,
        < 20 => g,
        < 30 => 20,
        _ => 26,
      };

  static TextStyle zu(double g, FontWeight dicke, Color? farbe, {double? hoehe}) =>
      genau(grad(g), fett: dicke.value >= 600, farbe: farbe, hoehe: hoehe ?? 1.35);

  static TextStyle genau(double g, {bool fett = false, Color? farbe, double hoehe = 1.35}) {
    final dicke = fett ? FontWeight.w700 : FontWeight.w400;
    return (_amApfel
            ? TextStyle(fontFamily: familie, fontSize: g, fontWeight: dicke, color: farbe, height: hoehe)
            : glasSchrift(g, gewicht: dicke, farbe: farbe, hoehe: hoehe, genau: true))
        .copyWith(fontFamilyFallback: symbolSchriften);
  }

  /// Fuer IDs und Pruefnummern: jedes Zeichen gleich breit.
  static TextStyle kennung(TextStyle stil) => stil.copyWith(
        fontFamily: familieFest,
        letterSpacing: 0,
        fontVariations: _amApfel
            ? const []
            : [FontVariation('wght', (stil.fontWeight ?? FontWeight.w400).value.clamp(400, 700).toDouble())],
      );
}

/// Sagt Dialogen, Blaettern und Seiten ausserhalb von Home, dass dieses Thema gilt. Wie `M3Stil`.
class RetroStil extends InheritedWidget {
  const RetroStil({super.key, required this.farben, required super.child});

  /// Null in jedem anderen Thema.
  final RetroFarben? farben;

  static RetroFarben? von(BuildContext context) {
    final f = context.dependOnInheritedWidgetOfExactType<RetroStil>()?.farben;
    return f == null ? null : _letzte = f;
  }

  static RetroFarben? _letzte;

  /// Fuer Teile, die es nur hier gibt: wechselt das Thema, waehrend eines ausblendet, gelten die
  /// Farben, mit denen es aufging.
  static RetroFarben fest(BuildContext context) => von(context) ?? _letzte ?? RetroFarben(dunkel: false);

  /// Der Kasten einer Karte ausserhalb von Home (geraete_seite.dart). Null in jedem anderen Thema.
  static BoxDecoration? kasten(BuildContext context, Color farbe) => switch (von(context)) {
        null => null,
        final f => RetroKasten(f, farbe == f.zettel ? RetroArt.zettel : RetroArt.versenkt, color: farbe),
      };

  /// Der Innenabstand eines Textknopfs, der in den anderen Themen buendig mit dem Text darueber
  /// steht. Hier hat er einen Rand und braucht Luft.
  static EdgeInsets verweisInnen(BuildContext context) =>
      EdgeInsets.symmetric(vertical: 8, horizontal: von(context) == null ? 0 : 14);

  /// NUR IM TEST: Beschriftungen in Grossbuchstaben wie in den alten Themen, damit deren Tests auch
  /// hier laufen.
  static bool versalienImTest = false;

  @override
  bool updateShouldNotify(RetroStil alt) => alt.farben != farben;
}

final _retroThemen = <(bool, bool), Thema>{};

/// Ein Eintrag: hell oder dunkel, wie das Geraet gerade steht.
///
/// JE STAND IMMER DASSELBE THEMA: daran sieht die Oberflaeche, dass sich nichts geaendert hat.
Thema retroThema({required bool dunkel, bool hoch = false}) => _retroThemen.putIfAbsent((dunkel, hoch), () {
      final f = RetroFarben(dunkel: dunkel, hoch: hoch);
      return Thema(
        id: retroId,
        name: const {'en': 'Retro', 'de': 'Retro'},
        pal: f.pal,
        avatar: f.avatar,
        dunkel: dunkel,
        anzeigeSchrift: null,
        monoSchrift: null,
        chiffre: '',
        retro: f,
      );
    });

final _themaDaten = <(RetroFarben, TargetPlatform), ThemeData>{};

/// Das Thema fuer alles, was Flutter selbst zeichnet.
ThemeData retroThemaDaten(RetroFarben f) =>
    _themaDaten.putIfAbsent((f, defaultTargetPlatform), () => _baueThemaDaten(f));

ThemeData _baueThemaDaten(RetroFarben f) {
  final p = lesbarePalette(f.pal, hoch: f.hoch);
  final grund = bitThema(p, dunkel: f.dunkel, mono: RetroSchrift.familie, text: RetroSchrift.familie);
  final fenster = RetroForm(f);
  // JEDER TEXTKNOPF IST HIER EIN RICHTIGER KNOPF. Er drueckt sich ein, und mit der Tastatur bekommt
  // er den dunklen Umriss.
  final knopf = ButtonStyle(
    foregroundColor: WidgetStateProperty.resolveWith(
        (z) => z.contains(WidgetState.disabled) ? f.blass.withValues(alpha: .6) : f.tinte),
    backgroundColor: WidgetStatePropertyAll(f.flaeche),
    overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    textStyle: WidgetStatePropertyAll(RetroSchrift.genau(15)),
    padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 18, vertical: 10)),
    minimumSize: const WidgetStatePropertyAll(Size(88, 48)),
    tapTargetSize: MaterialTapTargetSize.padded,
    animationDuration: Duration.zero,
    splashFactory: NoSplash.splashFactory,
    elevation: const WidgetStatePropertyAll(0),
    shape: WidgetStateProperty.resolveWith((z) => RetroForm(
        f,
        z.contains(WidgetState.pressed)
            ? RetroArt.versenkt
            : z.contains(WidgetState.focused)
                ? RetroArt.haupt
                : RetroArt.erhaben)),
  );
  return grund.copyWith(
    scaffoldBackgroundColor: f.flaeche,
    canvasColor: f.flaeche,
    // GETIPPT WIRD MIT EINER FLAECHE, nicht mit einer Welle. Ueber der Maus aendert sich nichts.
    splashFactory: NoSplash.splashFactory,
    splashColor: Colors.transparent,
    hoverColor: Colors.transparent,
    highlightColor: f.akzent.withValues(alpha: .25),
    focusColor: f.akzent.withValues(alpha: .25),
    dividerColor: f.schatten,
    iconTheme: IconThemeData(color: f.tinte, size: 20),
    // Die Seiten, die neben Home im Navigator liegen (Wallet): dieselbe Titelleiste.
    appBarTheme: AppBarTheme(
      backgroundColor: f.titelA,
      foregroundColor: f.aufTitel,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: RetroSchrift.genau(15.5, fett: true, farbe: f.aufTitel),
    ),
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) => _Leistenknopf(f, 'chevron.left'),
      closeButtonIconBuilder: (_) => _Leistenknopf(f, 'xmark'),
    ),
    dialogTheme: DialogThemeData(
      constraints: const BoxConstraints(minWidth: 280, maxWidth: 480),
      backgroundColor: f.flaeche,
      surfaceTintColor: Colors.transparent,
      barrierColor: f.scrim,
      elevation: 0,
      shape: fenster,
      titleTextStyle: RetroSchrift.genau(15.5, fett: true, farbe: f.tinte),
      contentTextStyle: RetroSchrift.genau(15, farbe: f.tinte, hoehe: 1.4),
      actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
    ),
    textButtonTheme: TextButtonThemeData(style: knopf),
    filledButtonTheme: FilledButtonThemeData(style: knopf),
    outlinedButtonTheme: OutlinedButtonThemeData(style: knopf),
    bottomSheetTheme: BottomSheetThemeData(
      constraints: const BoxConstraints(maxWidth: 560),
      backgroundColor: f.flaeche,
      surfaceTintColor: Colors.transparent,
      modalBarrierColor: f.scrim,
      elevation: 0,
      modalElevation: 0,
      shape: fenster,
      showDragHandle: true,
      dragHandleColor: f.schatten,
      dragHandleSize: const Size(48, 4),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: f.feld,
      hoverColor: Colors.transparent,
      contentPadding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      hintStyle: RetroSchrift.genau(15, farbe: p.dim),
      labelStyle: RetroSchrift.genau(15, farbe: p.muted),
      floatingLabelStyle: RetroSchrift.genau(15, fett: true, farbe: f.tinte),
      counterStyle: RetroSchrift.genau(12, farbe: p.dim),
      helperStyle: RetroSchrift.genau(12, farbe: p.dim),
      errorStyle: RetroSchrift.genau(13, farbe: f.warn),
      // NUR `border`, mit Zustaenden, aus demselben Grund wie in m3_stil.dart: alles andere bekaemen
      // auch die Felder, die ihren Kasten selbst zeichnen.
      border: RetroFeldRand(f),
    ),
    textSelectionTheme: TextSelectionThemeData(
        cursorColor: f.tinte,
        selectionColor: f.akzent.withValues(alpha: .35),
        selectionHandleColor: f.akzent),
    checkboxTheme: CheckboxThemeData(
      side: BorderSide.none,
      shape: RetroForm(f, RetroArt.versenkt),
      fillColor: WidgetStatePropertyAll(f.feld),
      checkColor: WidgetStatePropertyAll(f.tinte),
      splashRadius: 0,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: f.titelA, linearTrackColor: f.feld),
    datePickerTheme: grund.datePickerTheme.copyWith(
      backgroundColor: f.flaeche,
      headerBackgroundColor: f.titelA,
      headerForegroundColor: f.aufTitel,
      dividerColor: f.schatten,
      shape: fenster,
      dayShape: const WidgetStatePropertyAll(RoundedRectangleBorder()),
      yearShape: const WidgetStatePropertyAll(RoundedRectangleBorder()),
      dayBackgroundColor: WidgetStateProperty.resolveWith(
          (z) => z.contains(WidgetState.selected) ? f.wahl : Colors.transparent),
      dayForegroundColor: WidgetStateProperty.resolveWith((z) => z.contains(WidgetState.selected)
          ? f.aufWahl
          : z.contains(WidgetState.disabled)
              ? f.blass.withValues(alpha: .6)
              : f.tinte),
      todayBackgroundColor: WidgetStateProperty.resolveWith(
          (z) => z.contains(WidgetState.selected) ? f.wahl : Colors.transparent),
      todayForegroundColor: WidgetStateProperty.resolveWith(
          (z) => z.contains(WidgetState.selected) ? f.aufWahl : f.tinte),
      todayBorder: BorderSide(color: f.tinte),
      cancelButtonStyle: knopf,
      confirmButtonStyle: knopf,
    ),
    timePickerTheme: grund.timePickerTheme.copyWith(
      backgroundColor: f.flaeche,
      dialBackgroundColor: f.feld,
      dialHandColor: f.wahl,
      dialTextColor: WidgetStateColor.resolveWith(
          (z) => z.contains(WidgetState.selected) ? f.aufWahl : f.tinte),
      hourMinuteColor: WidgetStateColor.resolveWith(
          (z) => z.contains(WidgetState.selected) ? f.wahl : f.feld),
      hourMinuteTextColor: WidgetStateColor.resolveWith(
          (z) => z.contains(WidgetState.selected) ? f.aufWahl : f.tinte),
      hourMinuteShape: RetroForm(f, RetroArt.versenkt),
      dayPeriodShape: RetroForm(f),
      shape: fenster,
      cancelButtonStyle: knopf,
      confirmButtonStyle: knopf,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: f.zettel,
      contentTextStyle: RetroSchrift.genau(14.5, farbe: f.zettelTinte),
      actionTextColor: f.akzent,
      elevation: 0,
      shape: RetroForm(f, RetroArt.zettel),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: RetroKasten(f, RetroArt.zettel, color: f.zettel),
      textStyle: RetroSchrift.genau(13, farbe: f.zettelTinte),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    ),
    pageTransitionsTheme: PageTransitionsTheme(builders: {
      for (final p in TargetPlatform.values)
        // MIT DER ZURUECK-GESTE SIEHT MAN SCHON, WOHIN ES GEHT, wo das System sie meldet. Sonst
        // geht ein Fenster einfach auf.
        p: switch (p) {
          TargetPlatform.android => const PredictiveBackPageTransitionsBuilder(),
          TargetPlatform.iOS => const CupertinoPageTransitionsBuilder(),
          _ => const _OhneUebergang(),
        },
    }),
  );
}

/// Zurueck und Schliessen in einer [AppBar]: das Bild eines kleinen Knopfs, gedrueckt wird der von
/// Flutter.
class _Leistenknopf extends StatelessWidget {
  const _Leistenknopf(this.f, this.zeichen);
  final RetroFarben f;
  final String zeichen;

  @override
  Widget build(BuildContext context) => Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: RetroKasten(f, RetroArt.erhaben, color: f.flaeche),
      child: RetroZeichen(zeichen));
}

class _OhneUebergang extends PageTransitionsBuilder {
  const _OhneUebergang();

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation,
          Animation<double> secondaryAnimation, Widget child) =>
      child;
}

/// Der Rand eines Eingabefelds: eingedrueckt, beim Schreiben mit dunklem Umriss, bei einem Fehler
/// rot.
class RetroFeldRand extends InputBorder implements WidgetStateProperty<InputBorder> {
  const RetroFeldRand(this.f, {this.umriss}) : super(borderSide: BorderSide.none);

  final RetroFarben f;
  final Color? umriss;

  @override
  bool get isOutline => false;

  @override
  EdgeInsetsGeometry get dimensions => const EdgeInsets.all(2);

  @override
  InputBorder resolve(Set<WidgetState> z) => RetroFeldRand(f,
      umriss: z.contains(WidgetState.error)
          ? f.warn
          : z.contains(WidgetState.focused)
              ? f.akzent
              : null);

  @override
  RetroFeldRand copyWith({BorderSide? borderSide}) => this;

  @override
  RetroFeldRand scale(double t) => this;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => Path()..addRect(rect);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => Path()..addRect(rect);

  @override
  void paint(Canvas canvas, Rect rect,
      {double? gapStart, double gapExtent = 0, double gapPercentage = 0, TextDirection? textDirection}) {
    maleRetroKante(canvas, rect, f, RetroArt.versenkt);
    if (umriss case final c?) {
      canvas.drawRect(rect.deflate(1),
          Paint()..color = c..style = PaintingStyle.stroke..strokeWidth = 2..isAntiAlias = false);
    }
  }

  @override
  bool operator ==(Object other) => other is RetroFeldRand && other.f == f && other.umriss == umriss;

  @override
  int get hashCode => Object.hash(f, umriss);
}
