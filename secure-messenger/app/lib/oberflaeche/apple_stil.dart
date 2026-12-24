// apple_stil.dart — das Thema "Liquid Glass": Farben und Schriften des Macs, und was
// daraus fuer Flutters eigene Teile wird.
//
// NICHTS IST HIER AUSGEDACHT, WAS DAS SYSTEM SELBST WEISS. Die Farben kommen vom Mac
// (core/glas.dart), in seinem jetzigen Aussehen und mit seiner Akzentfarbe. Gerechnet
// wird nur, wo Apple unter 4,5 : 1 bleibt: gedaempfte Schrift und Weiss auf dem Akzent.

import 'package:flutter/material.dart';

import '../core/glas.dart';
import '../data.dart';
import '../themen.dart';
import 'app_thema.dart';
import 'lesbar.dart';
import 'systemschrift.dart';

/// Kennung des Themas in den Einstellungen.
const liquidGlassId = 'liquidGlass';

/// Was macOS 27 in einem hellen und einem dunklen Fenster nennt. Gebraucht nur, wenn
/// der Mac eine Farbe schuldig bleibt (und im Test).
const _hell = {
  'akzent': 0xFF007AFF, 'text': 0xD9000000, 'text2': 0x80000000, 'trenner': 0x1A000000,
  'fenster': 0xFFFFFFFF, 'inhalt': 0xFFFFFFFF, 'auswahl': 0xFF0064E1,
  'auswahlMatt': 0xFFDCDCDC, 'rot': 0xFFFF383C, 'gruen': 0xFF34C759, 'orange': 0xFFFF8D28,
  'textwahl': 0xFFB3D7FF, 'fuell1': 0x33000000, 'fuell2': 0x19000000, 'fuell3': 0x14000000,
  'fuell4': 0x0D000000, 'fuell5': 0x08000000,
};
const _dunkel = {
  'akzent': 0xFF007AFF, 'text': 0xD9FFFFFF, 'text2': 0x8CFFFFFF, 'trenner': 0x1AFFFFFF,
  'fenster': 0xFF1E1E1E, 'inhalt': 0xFF1E1E1E, 'auswahl': 0xFF0059D1,
  'auswahlMatt': 0xFF464646, 'rot': 0xFFFF4245, 'gruen': 0xFF30D158, 'orange': 0xFFFF9230,
  'textwahl': 0xFF3F638B, 'fuell1': 0x33FFFFFF, 'fuell2': 0x19FFFFFF, 'fuell3': 0x14FFFFFF,
  'fuell4': 0x0DFFFFFF, 'fuell5': 0x08FFFFFF,
};

/// [c] so weit abgedunkelt, dass weisse Schrift darauf 4,5 : 1 hat.
Color traegtWeiss(Color c) {
  const weiss = Color(0xFFFFFFFF);
  if (kontrastVerhaeltnis(weiss, c) >= mindestKontrast) return c;
  var lo = 0.0, hi = 1.0;
  for (var i = 0; i < 14; i++) {
    final m = (lo + hi) / 2;
    kontrastVerhaeltnis(weiss, Color.lerp(c, const Color(0xFF000000), m)!) >= mindestKontrast
        ? hi = m
        : lo = m;
  }
  return Color.lerp(c, const Color(0xFF000000), hi)!;
}

@immutable
class AppleFarben {
  AppleFarben(this.stand) {
    Color f(String name) =>
        Color(stand.farben[name] ?? (stand.dunkel ? _dunkel : _hell)[name] ?? 0xFFFF00FF);
    Color auf(Color oben, Color unten) => Color.alphaBlend(oben, unten);
    grund = f('inhalt').withValues(alpha: 1);
    gruppe = auf(f('fuell4'), grund);
    // Nachrichten nimmt fuer die anderen ein eigenes Grau, das keine Systemfarbe
    // ist. Gemessen: E9E9EB und 3B3B3D.
    fremd = dunkel ? const Color(0xFF3B3B3D) : const Color(0xFFE9E9EB);
    text = auf(f('text'), grund);
    // KRAEFTIGER ALS APPLES `secondaryLabel`: dieselbe Schrift steht auch in Blaettern
    // aus Glas, und dort kann ein Foto darunter liegen.
    text2 = hebeAn(auf(f('text2'), grund), [grund, gruppe, fremd], 5.5);
    // AUF GLAS LIEGT DAHINTER, WAS GERADE VORBEILAEUFT: dort ist die Schrift
    // kraeftiger als auf festem Grund. Gemessen vor weissen und schwarzen Fotos
    // (docs/APPLE.md).
    glasText = dunkel ? const Color(0xFFFFFFFF) : const Color(0xFF000000);
    glasText2 = glasText.withValues(alpha: stand.deckend ? 0.66 : dunkel ? 0.9 : 0.7);
    schleier = stand.deckend
        ? const Color(0x00000000)
        : (dunkel ? const Color(0xFF000000) : const Color(0xFFFFFFFF))
            .withValues(alpha: dunkel ? 0.22 : 0.1);
    trenner = f('trenner');
    akzent = f('akzent');
    akzentText = hebeAn(akzent, [grund, gruppe, fremd], mindestKontrast);
    // GELB, ORANGE UND GRUEN TRAGEN KEIN WEISS, ohne braun zu werden. Dort steht
    // schwarze Schrift.
    aufAkzent = kontrastVerhaeltnis(const Color(0xFFFFFFFF), akzent) >= 3
        ? const Color(0xFFFFFFFF)
        : const Color(0xFF000000);
    blase = aufAkzent == const Color(0xFFFFFFFF) ? traegtWeiss(akzent) : akzent;
    schleierTafel = stand.deckend
        ? const Color(0x00000000)
        : grund.withValues(alpha: dunkel ? 0.5 : 0.7);
    // LIEGT DAS FENSTER HINTEN, nimmt macOS dem getoenten Glas die Farbe. Weiss
    // darauf waere dann nicht mehr zu sehen.
    aufTon = stand.aktiv || stand.deckend
        ? aufAkzent
        : (dunkel ? const Color(0xFFFFFFFF) : const Color(0xFF000000));
    auswahl = traegtWeiss(f('auswahl'));
    auswahlMatt = auf(f('auswahlMatt'), grund);
    rot = f('rot');
    rotText = hebeAn(rot, [grund, gruppe, fremd], mindestKontrast);
    gruen = f('gruen');
    orange = f('orange');
    textwahl = f('textwahl');
    fuell = f('fuell2');
    fuellZart = f('fuell3');
    fuellHauch = f('fuell4');
    // Ohne Durchsicht: ein Hauch heller als der Grund (dunkel) oder weiss.
    tafel = dunkel ? auf(const Color(0x14FFFFFF), grund) : const Color(0xFFFFFFFF);
    seite = dunkel ? auf(const Color(0x0AFFFFFF), grund) : const Color(0xFFF5F5F7);
    linie = auf(stand.mehrKontrast ? text2 : trenner, tafel);
  }

  final GlasStand stand;
  bool get dunkel => stand.dunkel;

  /// Kein Glas: Bedienungshilfen gehen vor.
  bool get deckend => stand.deckend;

  /// Der Grund des Inhalts, und die Flaeche einer Gruppe darauf.
  late final Color grund, gruppe;

  /// Fremde Blasen, eigene, und was darauf steht.
  late final Color fremd, blase, aufAkzent;

  /// Was auf GETOENTEM GLAS steht (Senden).
  late final Color aufTon;

  /// Schrift auf festem Grund, und dieselben zwei auf Glas.
  late final Color text, text2, glasText, glasText2;

  /// Der Hauch zwischen Glas und Schrift. Auf einer Tafel mit Absaetzen
  /// ([schleierTafel]) ist er dichter: dort liest man, statt hinzusehen.
  late final Color schleier, schleierTafel;

  /// Der Akzent des Systems, und so, dass man ihn als Schrift lesen kann.
  late final Color akzent, akzentText;

  /// Die gewaehlte Zeile, und dieselbe in einem Fenster, das hinten liegt.
  late final Color auswahl, auswahlMatt;

  late final Color trenner, rot, rotText, gruen, orange, textwahl;

  /// Durchscheinende Flaechen, vom Knopf bis zum Hauch beim Ueberfahren.
  late final Color fuell, fuellZart, fuellHauch;

  /// Deckende Tafeln, Seitenleiste und ihr Rand, wo kein Glas ist.
  late final Color tafel, seite, linie;

  /// Dieselben Farben in den Rollen, die der Rest der App kennt.
  late final Pal pal = Pal(
    shell: grund,
    bg: grund,
    surf: fremd,
    surf2: gruppe,
    navbg: grund,
    ink: text,
    muted: text2,
    dim: text2,
    line: Color.alphaBlend(trenner, grund),
    lineSoft: trenner,
    accent: akzent,
    accLight: akzentText,
    wash: fuellHauch,
    tint: Color.alphaBlend(akzent.withValues(alpha: dunkel ? 0.22 : 0.11), grund),
    tintLine: akzent.withValues(alpha: 0.35),
    tintInk: text,
    scrim: const Color(0xFF000000).withValues(alpha: dunkel ? 0.34 : 0.16),
    onAcc: aufAkzent,
    accHover: akzentText,
  );

  /// Dieselben Rollen AUF GLAS.
  late final Pal palAufGlas = Pal(
    shell: pal.shell,
    bg: pal.bg,
    surf: pal.surf,
    surf2: fuellZart,
    navbg: pal.navbg,
    ink: glasText,
    muted: glasText2,
    dim: glasText2,
    line: trenner,
    lineSoft: trenner,
    accent: akzent,
    accLight: akzentText,
    wash: fuellHauch,
    tint: fuell,
    tintLine: pal.tintLine,
    tintInk: glasText,
    scrim: pal.scrim,
    onAcc: aufAkzent,
    accHover: akzentText,
  );

  /// Dieselben Rollen IN EINER EIGENEN BLASE: dort ist alles Schrift auf dem Akzent.
  late final Pal palInBlase = () {
    final w = aufAkzent;
    // KAESTEN DARIN GEHEN VON DER SCHRIFT WEG: ein Hauch Weiss unter weisser Schrift
    // nahm ihr den Kontrast (3,5 : 1).
    final weg = w == const Color(0xFFFFFFFF) ? const Color(0xFF000000) : const Color(0xFFFFFFFF);
    return Pal(
      shell: blase,
      bg: blase,
      surf: blase,
      surf2: weg.withValues(alpha: 0.13),
      navbg: blase,
      ink: w,
      muted: w,
      dim: w,
      line: w.withValues(alpha: 0.38),
      lineSoft: w.withValues(alpha: 0.24),
      accent: w,
      accLight: w,
      wash: weg.withValues(alpha: 0.1),
      tint: weg.withValues(alpha: 0.18),
      tintLine: w.withValues(alpha: 0.45),
      tintInk: w,
      scrim: pal.scrim,
      onAcc: blase,
      accHover: w,
    );
  }();

  /// Farbe eines Kennungsbilds: eine aus Apples Reihe, fest je Adresse.
  static const _bunt = [
    (Color(0xFFFF9AA2), Color(0xFFE0525E)), (Color(0xFFFFC38A), Color(0xFFE8833A)),
    (Color(0xFFF7D774), Color(0xFFCF9B1C)), (Color(0xFFA5DE9A), Color(0xFF4BA557)),
    (Color(0xFF8FDCCB), Color(0xFF2E9C8B)), (Color(0xFF9CCBF2), Color(0xFF3F82C8)),
    (Color(0xFFA9B4F5), Color(0xFF5B62CF)), (Color(0xFFD2AEF2), Color(0xFF8E55C4)),
    (Color(0xFFF5AFD6), Color(0xFFC94F95)), (Color(0xFFB8BDC7), Color(0xFF717885)),
  ];
  static (Color, Color) kennungsfarbe(int zahl) => _bunt[zahl.abs() % _bunt.length];
}

/// Sagt Dialogen, Blaettern und Seiten ausserhalb von Home, dass dieses Thema gilt.
///
/// NICHT ALS TEIL VON [ThemeData]: das blendet MaterialApp ueber 200 Millisekunden, und
/// im ersten Bild danach galt noch das alte.
class AppleStil extends InheritedWidget {
  const AppleStil({super.key, required this.farben, required super.child});

  /// Null in jedem anderen Thema.
  final AppleFarben? farben;

  static AppleFarben? von(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppleStil>()?.farben;

  @override
  bool updateShouldNotify(AppleStil alt) => alt.farben != farben;
}

/// Das Thema zum Stand des Macs, oder null, wo es das Material nicht gibt.
Thema? liquidGlassThema(GlasStand stand) {
  if (!stand.moeglich) return null;
  final f = AppleFarben(stand);
  return Thema(
    id: liquidGlassId,
    name: const {'en': 'Liquid Glass', 'de': 'Liquid Glass'},
    pal: f.pal,
    avatar: [f.akzent, f.text2, f.trenner, f.akzentText, f.gruppe, f.blase],
    dunkel: f.dunkel,
    anzeigeSchrift: sfPro,
    monoSchrift: sfPro,
    textSchrift: sfPro,
    // KEIN ZEICHENSALAT: eine Nachricht steht hier gleich da.
    chiffre: '',
    apple: f,
  );
}

/// Das Thema fuer alles, was Flutter selbst zeichnet ([bitThema]), in Apples
/// Schriften und Formen.
ThemeData appleThemaDaten(Pal p, AppleFarben f) {
  final grund = bitThema(p, dunkel: f.dunkel, mono: sfPro, text: sfPro);
  TextStyle s(double g, [FontWeight w = FontWeight.w400, Color? farbe]) =>
      systemschrift(g, gewicht: w, farbe: farbe ?? p.ink)
          .copyWith(fontFamilyFallback: symbolSchriften);
  // OHNE GEWICHT IN DEN ACHSEN: viele Stellen setzen am geerbten Stil nur
  // `fontWeight`, und eine feste Achse ginge dem vor.
  final text = s(13).copyWith(fontVariations: const [FontVariation('opsz', 17)]);
  RoundedSuperellipseBorder rund(double r) => RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(r), side: BorderSide(color: f.linie));
  final knopf = TextButton.styleFrom(
    foregroundColor: p.accLight,
    textStyle: s(13, FontWeight.w500),
    shape: const StadiumBorder(),
  );
  return grund.copyWith(
    textTheme: TextTheme(
      displayLarge: s(26, FontWeight.w700), displayMedium: s(26, FontWeight.w700),
      displaySmall: s(26, FontWeight.w700), headlineLarge: s(26, FontWeight.w700),
      headlineMedium: s(22, FontWeight.w700), headlineSmall: s(17, FontWeight.w700),
      titleLarge: s(17, FontWeight.w600), titleMedium: s(13, FontWeight.w600),
      titleSmall: s(13, FontWeight.w600), bodyLarge: text, bodyMedium: text,
      bodySmall: s(11), labelLarge: s(13, FontWeight.w500), labelMedium: s(11, FontWeight.w500),
      labelSmall: s(10, FontWeight.w500),
    ),
    // Apple laesst nichts verlaufen, wo man drueckt.
    splashFactory: NoSplash.splashFactory,
    highlightColor: f.fuellZart,
    hoverColor: f.fuellHauch,
    dividerColor: f.trenner,
    dialogTheme: grund.dialogTheme.copyWith(
      backgroundColor: f.tafel,
      barrierColor: p.scrim,
      shape: rund(26),
      titleTextStyle: s(13, FontWeight.w700),
      contentTextStyle: s(12, FontWeight.w400, p.muted),
    ),
    textButtonTheme: TextButtonThemeData(style: knopf),
    bottomSheetTheme: grund.bottomSheetTheme
        .copyWith(backgroundColor: f.tafel, modalBarrierColor: p.scrim, showDragHandle: false),
    // EIN FELD IST EIN RUNDER KASTEN, sein Name steht klein darin.
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: f.fuellZart,
      hoverColor: Colors.transparent,
      contentPadding: const EdgeInsets.fromLTRB(11, 7, 11, 8),
      // NUR `border`: was hier sonst noch stuende, bekaemen auch die Felder, die sich
      // selbst einen Kasten zeichnen (InputDecoration.collapsed).
      border: _FeldRand(
          ruhe: BorderSide(color: f.trenner),
          fokus: BorderSide(color: f.akzent, width: 2),
          fehler: BorderSide(color: f.rot)),
      hintStyle: s(13, FontWeight.w400, p.muted),
      labelStyle: s(13, FontWeight.w400, p.muted),
      counterStyle: s(10, FontWeight.w400, p.muted),
      errorStyle: s(11, FontWeight.w400, f.rotText),
    ),
    textSelectionTheme: TextSelectionThemeData(
        cursorColor: f.akzent, selectionColor: f.textwahl, selectionHandleColor: f.akzent),
    chipTheme: ChipThemeData(
      shape: const StadiumBorder(),
      side: BorderSide.none,
      backgroundColor: f.fuell,
      selectedColor: p.tint,
      labelStyle: s(12, FontWeight.w500),
      checkmarkColor: f.akzentText,
    ),
    checkboxTheme: CheckboxThemeData(
      side: BorderSide(color: p.muted, width: 1.2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      fillColor: WidgetStateProperty.resolveWith(
          (z) => z.contains(WidgetState.selected) ? f.blase : Colors.transparent),
      checkColor: WidgetStatePropertyAll(f.aufAkzent),
      splashRadius: 0,
    ),
    datePickerTheme: grund.datePickerTheme.copyWith(
      backgroundColor: f.tafel,
      headerBackgroundColor: f.tafel,
      shape: rund(26),
      headerHeadlineStyle: s(22, FontWeight.w700),
      headerHelpStyle: s(11, FontWeight.w600, p.muted),
      weekdayStyle: s(11, FontWeight.w600, p.muted),
      dayStyle: s(13),
      yearStyle: s(13),
      todayBorder: BorderSide(color: f.akzent),
      cancelButtonStyle: knopf,
      confirmButtonStyle: knopf,
    ),
    timePickerTheme: grund.timePickerTheme.copyWith(
      backgroundColor: f.tafel,
      shape: rund(26),
      hourMinuteShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      helpTextStyle: s(11, FontWeight.w600, p.muted),
      hourMinuteTextStyle: s(34, FontWeight.w500),
      dialTextStyle: s(13),
      cancelButtonStyle: knopf,
      confirmButtonStyle: knopf,
    ),
    // Eine Kapsel ueber der Schreibzeile.
    snackBarTheme: grund.snackBarTheme.copyWith(
      backgroundColor: f.dunkel ? const Color(0xFF3A3A3C) : const Color(0xFFFFFFFF),
      contentTextStyle: s(12),
      actionTextColor: f.akzentText,
      elevation: 6,
      shape: rund(18),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: ShapeDecoration(color: f.tafel, shape: rund(6)),
      textStyle: s(11),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      waitDuration: const Duration(milliseconds: 700),
    ),
    // Schmal, rund und am Rand, wie die Rollbalken des Systems.
    scrollbarTheme: ScrollbarThemeData(
      thickness: WidgetStateProperty.resolveWith((z) => z.contains(WidgetState.hovered) ? 9 : 6),
      radius: const Radius.circular(5),
      crossAxisMargin: 3,
      thumbColor: WidgetStateProperty.resolveWith((z) => (f.dunkel ? Colors.white : Colors.black)
          .withValues(alpha: z.contains(WidgetState.dragged) ? 0.5 : 0.32)),
    ),
  );
}

/// Ein ganzer Rahmen, mit dem Namen des Felds darin statt in einer Luecke.
class _FeldRand extends OutlineInputBorder implements WidgetStateProperty<InputBorder> {
  const _FeldRand({required this.ruhe, required this.fokus, required this.fehler, BorderSide? jetzt})
      : super(
            borderSide: jetzt ?? ruhe,
            borderRadius: const BorderRadius.all(Radius.circular(10)),
            gapPadding: 0);

  final BorderSide ruhe, fokus, fehler;

  @override
  InputBorder resolve(Set<WidgetState> z) => _FeldRand(
      ruhe: ruhe,
      fokus: fokus,
      fehler: fehler,
      jetzt: z.contains(WidgetState.error)
          ? fehler
          : z.contains(WidgetState.focused)
              ? fokus
              : ruhe);

  @override
  bool get isOutline => false;

  @override
  void paint(Canvas canvas, Rect rect,
          {double? gapStart, double gapExtent = 0, double gapPercentage = 0, TextDirection? textDirection}) =>
      super.paint(canvas, rect, textDirection: textDirection);
}
