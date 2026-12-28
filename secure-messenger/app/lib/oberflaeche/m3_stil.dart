// m3_stil.dart — das Thema "Material": Farben, Schriftgrade, Formen und Federn, und was daraus
// fuer Flutters eigene Teile wird.
//
// NICHTS IST HIER GESCHAETZT. Farbrollen, Grade, Ecken und Federn sind Googles veroeffentlichte
// Werte (m3.material.io; AndroidX, compose/material3/tokens, Apache-2.0, Stand Dezember 2026).
// Uebernommen sind Zahlen, kein Code. Wo BitDM abweicht, steht es dabei und in docs/MATERIAL.md.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../core/material_farben.dart';
import '../data.dart';
import '../themen.dart';
import 'app_thema.dart';
import 'lesbar.dart';

/// Die drei Eintraege des Themas. Die beiden alten Kennungen bleiben, damit eine gespeicherte
/// Wahl weiter gilt.
const materialAutoId = 'materialAuto';
const materialDunkelId = 'material';
const materialHellId = 'materialHell';
const materialIds = {materialAutoId, materialDunkelId, materialHellId};

/// Googles Grundfarben, fuer alle Geraete ohne eigene (ColorLightTokens, ColorDarkTokens).
const m3Hell = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF6750A4), onPrimary: Color(0xFFFFFFFF),
  primaryContainer: Color(0xFFEADDFF), onPrimaryContainer: Color(0xFF21005D),
  secondary: Color(0xFF625B71), onSecondary: Color(0xFFFFFFFF),
  secondaryContainer: Color(0xFFE8DEF8), onSecondaryContainer: Color(0xFF1D192B),
  tertiary: Color(0xFF7D5260), onTertiary: Color(0xFFFFFFFF),
  tertiaryContainer: Color(0xFFFFD8E4), onTertiaryContainer: Color(0xFF31111D),
  error: Color(0xFFB3261E), onError: Color(0xFFFFFFFF),
  errorContainer: Color(0xFFF9DEDC), onErrorContainer: Color(0xFF410E0B),
  surface: Color(0xFFFEF7FF), onSurface: Color(0xFF1D1B20), onSurfaceVariant: Color(0xFF49454F),
  outline: Color(0xFF79747E), outlineVariant: Color(0xFFCAC4D0),
  surfaceDim: Color(0xFFDED8E1), surfaceBright: Color(0xFFFEF7FF),
  surfaceContainerLowest: Color(0xFFFFFFFF), surfaceContainerLow: Color(0xFFF7F2FA),
  surfaceContainer: Color(0xFFF3EDF7), surfaceContainerHigh: Color(0xFFECE6F0),
  surfaceContainerHighest: Color(0xFFE6E0E9),
  inverseSurface: Color(0xFF322F35), onInverseSurface: Color(0xFFF5EFF7),
  inversePrimary: Color(0xFFD0BCFF), surfaceTint: Color(0x00000000),
);
const m3Dunkel = ColorScheme(
  brightness: Brightness.dark,
  primary: Color(0xFFD0BCFF), onPrimary: Color(0xFF381E72),
  primaryContainer: Color(0xFF4F378B), onPrimaryContainer: Color(0xFFEADDFF),
  secondary: Color(0xFFCCC2DC), onSecondary: Color(0xFF332D41),
  secondaryContainer: Color(0xFF4A4458), onSecondaryContainer: Color(0xFFE8DEF8),
  tertiary: Color(0xFFEFB8C8), onTertiary: Color(0xFF492532),
  tertiaryContainer: Color(0xFF633B48), onTertiaryContainer: Color(0xFFFFD8E4),
  error: Color(0xFFF2B8B5), onError: Color(0xFF601410),
  errorContainer: Color(0xFF8C1D18), onErrorContainer: Color(0xFFF9DEDC),
  surface: Color(0xFF141218), onSurface: Color(0xFFE6E0E9), onSurfaceVariant: Color(0xFFCAC4D0),
  outline: Color(0xFF938F99), outlineVariant: Color(0xFF49454F),
  surfaceDim: Color(0xFF141218), surfaceBright: Color(0xFF3B383E),
  surfaceContainerLowest: Color(0xFF0F0D13), surfaceContainerLow: Color(0xFF1D1B20),
  surfaceContainer: Color(0xFF211F26), surfaceContainerHigh: Color(0xFF2B2930),
  surfaceContainerHighest: Color(0xFF36343B),
  inverseSurface: Color(0xFFE6E0E9), onInverseSurface: Color(0xFF322F35),
  inversePrimary: Color(0xFF6750A4), surfaceTint: Color(0x00000000),
);

/// Das Farbschema zu den Farben des Systems, oder Googles Grundfarben, wo es keine gibt.
///
/// AB ANDROID 14 nennt das System jede Rolle selbst, davor nur seine Tonreihen: dann werden die
/// Rollen daraus belegt wie in Compose (`dynamicLightColorScheme31`), und die Stufen der Flaechen
/// aus dem Neutralton errechnet.
ColorScheme m3Schema(Map<String, int> farben, {required bool dunkel}) {
  final grund = dunkel ? m3Dunkel : m3Hell;
  if (!farben.containsKey('accent1_600')) return grund;
  final art = dunkel ? 'dark' : 'light';
  // [hell]/[dunkelt]: Reihe und Stufe, wenn es die Rolle noch nicht gibt.
  Color rolle(String name, String hell, String dunkelt, Color sonst) {
    final w = farben['${name}_$art'] ?? farben[dunkel ? dunkelt : hell];
    return w == null ? sonst : Color(w).withValues(alpha: 1);
  }

  final neutral = farben['neutral2_600'];
  Color flaeche(String name, double hell, double dunkelt, Color sonst) {
    final w = farben['${name}_$art'];
    if (w != null) return Color(w).withValues(alpha: 1);
    return neutral == null ? sonst : mitHelligkeit(Color(neutral), dunkel ? dunkelt : hell);
  }

  return ColorScheme(
    brightness: grund.brightness,
    primary: rolle('primary', 'accent1_600', 'accent1_200', grund.primary),
    onPrimary: rolle('on_primary', 'accent1_0', 'accent1_800', grund.onPrimary),
    primaryContainer: rolle('primary_container', 'accent1_100', 'accent1_700', grund.primaryContainer),
    onPrimaryContainer:
        rolle('on_primary_container', 'accent1_900', 'accent1_100', grund.onPrimaryContainer),
    secondary: rolle('secondary', 'accent2_600', 'accent2_200', grund.secondary),
    onSecondary: rolle('on_secondary', 'accent2_0', 'accent2_800', grund.onSecondary),
    secondaryContainer:
        rolle('secondary_container', 'accent2_100', 'accent2_700', grund.secondaryContainer),
    onSecondaryContainer:
        rolle('on_secondary_container', 'accent2_900', 'accent2_100', grund.onSecondaryContainer),
    tertiary: rolle('tertiary', 'accent3_600', 'accent3_200', grund.tertiary),
    onTertiary: rolle('on_tertiary', 'accent3_0', 'accent3_800', grund.onTertiary),
    tertiaryContainer: rolle('tertiary_container', 'accent3_100', 'accent3_700', grund.tertiaryContainer),
    onTertiaryContainer:
        rolle('on_tertiary_container', 'accent3_900', 'accent3_100', grund.onTertiaryContainer),
    // ROT GIBT DAS SYSTEM ERST AB 14 HER. Davor bleibt es Googles, wie in Compose.
    error: rolle('error', '', '', grund.error),
    onError: rolle('on_error', '', '', grund.onError),
    errorContainer: rolle('error_container', '', '', grund.errorContainer),
    onErrorContainer: rolle('on_error_container', '', '', grund.onErrorContainer),
    surface: flaeche('surface', 98, 6, grund.surface),
    onSurface: rolle('on_surface', 'neutral2_900', 'neutral2_100', grund.onSurface),
    onSurfaceVariant: rolle('on_surface_variant', 'neutral2_700', 'neutral2_200', grund.onSurfaceVariant),
    outline: rolle('outline', 'neutral2_500', 'neutral2_400', grund.outline),
    outlineVariant: rolle('outline_variant', 'neutral2_200', 'neutral2_700', grund.outlineVariant),
    surfaceDim: flaeche('surface_dim', 87, 6, grund.surfaceDim),
    surfaceBright: flaeche('surface_bright', 98, 24, grund.surfaceBright),
    surfaceContainerLowest: flaeche('surface_container_lowest', 100, 4, grund.surfaceContainerLowest),
    surfaceContainerLow: flaeche('surface_container_low', 96, 10, grund.surfaceContainerLow),
    surfaceContainer: flaeche('surface_container', 94, 12, grund.surfaceContainer),
    surfaceContainerHigh: flaeche('surface_container_high', 92, 17, grund.surfaceContainerHigh),
    surfaceContainerHighest: flaeche('surface_container_highest', 90, 22, grund.surfaceContainerHighest),
    inverseSurface: Color(farben['neutral2_${dunkel ? 100 : 800}'] ?? grund.inverseSurface.toARGB32()),
    onInverseSurface: Color(farben['neutral2_${dunkel ? 800 : 50}'] ?? grund.onInverseSurface.toARGB32()),
    inversePrimary: Color(farben['accent1_${dunkel ? 600 : 200}'] ?? grund.inversePrimary.toARGB32()),
    surfaceTint: const Color(0x00000000),
  );
}

/// [c] mit der Helligkeit [ton] (0 bis 100, L* in CIELAB), Farbton und Buntheit bleiben.
///
/// Compose rechnet dasselbe in CAM16. Bei den fast grauen Flaechen, fuer die es das hier gibt,
/// liegen beide keine zwei Stufen auseinander.
Color mitHelligkeit(Color c, double ton) {
  double ausSrgb(double v) => v <= .04045 ? v / 12.92 : math.pow((v + .055) / 1.055, 2.4).toDouble();
  double nachSrgb(double v) =>
      (v <= .0031308 ? v * 12.92 : 1.055 * math.pow(v, 1 / 2.4) - .055).clamp(0.0, 1.0);
  double f(double t) => t > 216 / 24389 ? math.pow(t, 1 / 3).toDouble() : (24389 / 27 * t + 16) / 116;
  double g(double t) => t * t * t > 216 / 24389 ? t * t * t : (116 * t - 16) / (24389 / 27);
  const xn = .95047, zn = 1.08883;
  final r = ausSrgb(c.r), gr = ausSrgb(c.g), b = ausSrgb(c.b);
  final fx = f((.4124564 * r + .3575761 * gr + .1804375 * b) / xn);
  final fy = f(.2126729 * r + .7151522 * gr + .0721750 * b);
  final fz = f((.0193339 * r + .1191920 * gr + .9503041 * b) / zn);
  final nfy = (ton + 16) / 116;
  final x = xn * g(nfy + fx - fy), y = g(nfy), z = zn * g(nfy + fz - fy);
  return Color.from(
      alpha: 1,
      red: nachSrgb(3.2404542 * x - 1.5371385 * y - .4985314 * z),
      green: nachSrgb(-.9692660 * x + 1.8760108 * y + .0415560 * z),
      blue: nachSrgb(.0556434 * x - .2040259 * y + 1.0572252 * z));
}

/// Die Farben des Themas, in Googles Rollen und in denen, die der Rest der App kennt.
@immutable
class M3Farben {
  M3Farben(ColorScheme roh, {this.hoch = false}) {
    // "HOHER KONTRAST": Schrift und Linien kraeftiger, die Flaechen bleiben.
    s = !hoch
        ? roh
        : roh.copyWith(
            // Fast so kraeftig wie die Hauptschrift, wie in Googles Stufe dafuer. Nur auf 7 : 1
            // gehoben, blieb sie im Hellen, wie sie war.
            onSurfaceVariant: hebeAn(Color.lerp(roh.onSurfaceVariant, roh.onSurface, .7)!,
                [roh.surface, roh.surfaceContainer, roh.surfaceContainerHighest], mindestKontrastHoch),
            outlineVariant: roh.outline,
            outline: roh.onSurfaceVariant,
            primary: hebeAn(roh.primary, [roh.surface, roh.surfaceContainerHigh], mindestKontrastHoch),
          );
    // DIE SEITE UND WAS DARAUF LIEGT, wie in den Einstellungen von Android 16: im Hellen helle
    // Karten auf getoentem Grund. Im Dunkeln ist es umgekehrt gestuft: was naeher ist, ist heller.
    grund = dunkel ? s.surface : s.surfaceContainer;
    karte = dunkel ? s.surfaceContainer : s.surfaceBright;
    blatt = dunkel ? s.surfaceContainerLow : s.surface;
    warnText = hebeAn(s.error, [grund, karte, blatt, s.surfaceContainerHigh], mindestKontrast);
    leiseAufBlase = hebeAn(
        Color.alphaBlend(s.onPrimaryContainer.withValues(alpha: .74), s.primaryContainer),
        [s.primaryContainer],
        hoch ? mindestKontrastHoch : 5);
  }

  /// Googles Rollen. HEISST KURZ, weil es in jeder zweiten Zeile steht.
  late final ColorScheme s;
  final bool hoch;

  bool get dunkel => s.brightness == Brightness.dark;

  /// Der Grund einer Seite, eine Karte oder Zeile darauf, und die grosse Flaeche unter dem Kopf,
  /// auf der Chatliste und Verlauf liegen.
  late final Color grund, karte, blatt;

  /// Ein Menue. IM DUNKELN EINE STUFE HOEHER als Googles `surfaceContainerLow`: das ist dort schon
  /// die Flaeche darunter ([blatt]), und ein Schatten hilft auf fast Schwarz nicht.
  Color get menue => dunkel ? s.surfaceContainerHigh : s.surfaceContainerLow;

  /// Dasselbe fuer alles, was Flutter selbst zeichnet.
  ///
  /// EINMAL JE FARBSATZ: darin stecken Funktionen, und zwei gleich gebaute gelten Flutter als
  /// verschieden. Bei jeder Regung der App neu gebaut, legte es alles neu, was am Thema haengt,
  /// und jede Liste vergass, dass sie gerade am Ende stand.
  late final ThemeData themaDaten = m3ThemaDaten(this);

  /// Rote Schrift auf jeder dieser Flaechen.
  late final Color warnText;

  /// Uhrzeit und Vermerke in einer eigenen Blase.
  late final Color leiseAufBlase;

  /// Blasen: eigene und fremde.
  Color get blase => s.primaryContainer;
  Color get aufBlase => s.onPrimaryContainer;
  Color get fremd => dunkel ? s.surfaceContainerHighest : s.surfaceContainerHigh;

  late final Pal pal = Pal(
    shell: grund,
    bg: grund,
    surf: s.surfaceContainerHigh,
    surf2: karte,
    navbg: s.surfaceContainer,
    ink: s.onSurface,
    muted: s.onSurfaceVariant,
    dim: s.onSurfaceVariant,
    line: s.outlineVariant,
    lineSoft: s.outlineVariant,
    accent: s.primary,
    accLight: s.primary,
    wash: s.onSurface.withValues(alpha: .08),
    tint: s.secondaryContainer,
    tintLine: s.outlineVariant,
    tintInk: s.onSecondaryContainer,
    scrim: const Color(0xFF000000).withValues(alpha: .32),
    onAcc: s.onPrimary,
    accHover: s.primary,
  );

  /// Dieselben Rollen auf der grossen Flaeche unter dem Kopf ([blatt]).
  late final Pal palAufBlatt = _ab(pal, bg: blatt, surf2: dunkel ? s.surfaceContainerHigh : s.surfaceContainer);

  /// In einer fremden Blase.
  late final Pal palInFremd = _ab(pal,
      bg: fremd,
      surf2: Color.alphaBlend(s.onSurface.withValues(alpha: .07), fremd));

  /// In einer eigenen: dort ist alles Schrift auf ihrer Farbe.
  late final Pal palInBlase = () {
    final auf = s.onPrimaryContainer, unter = s.primaryContainer;
    final betont = hebeAn(s.primary, [unter], mindestKontrast);
    Color hauch(double a) => Color.alphaBlend(auf.withValues(alpha: a), unter);
    return Pal(
      shell: unter, bg: unter, surf: unter, surf2: hauch(.08), navbg: unter,
      ink: auf, muted: leiseAufBlase, dim: leiseAufBlase,
      line: hauch(.26), lineSoft: hauch(.18),
      accent: betont, accLight: betont,
      wash: auf.withValues(alpha: .08), tint: hauch(.12), tintLine: hauch(.3), tintInk: auf,
      scrim: pal.scrim, onAcc: unter, accHover: betont,
    );
  }();

  static Pal _ab(Pal p, {required Color bg, required Color surf2}) => Pal(
        shell: bg, bg: bg, surf: p.surf, surf2: surf2, navbg: p.navbg,
        ink: p.ink, muted: p.muted, dim: p.dim, line: p.line, lineSoft: p.lineSoft,
        accent: p.accent, accLight: p.accLight, wash: p.wash, tint: p.tint,
        tintLine: p.tintLine, tintInk: p.tintInk, scrim: p.scrim, onAcc: p.onAcc,
        accHover: p.accHover,
      );
}

/// Die Schriftgrade (TypeScaleTokens), in der Schrift des Geraets.
///
/// [M3Schrift.titelGross] und die anderen tragen Zeilenhoehe und Laufweite mit. `height` ist bei
/// Flutter ein Vielfaches der Groesse, bei Google stehen Punkte.
abstract final class M3Schrift {
  /// DIE SCHRIFT DES GERAETS, nicht Roboto: viele Hersteller und manche Nutzer haben eine eigene.
  /// Nur fuer gezeichnete Bilder im Test steht hier eine, dort gibt es keine
  /// (test_manuell/material_bilder_test.dart).
  static String? familie = geraeteSchrift;

  static TextStyle _s(double g, double zeile, double lauf, [FontWeight w = FontWeight.w400, Color? f]) =>
      TextStyle(
          fontFamily: familie,
          fontSize: g, height: zeile / g, letterSpacing: lauf, fontWeight: w, color: f,
          fontFamilyFallback: symbolSchriften,
          // DIE LUFT GLEICHMAESSIG oben und unten: sonst sitzt Schrift in Knoepfen zu tief.
          leadingDistribution: TextLeadingDistribution.even);

  static TextStyle anzeigeKlein([Color? f]) => _s(36, 44, 0, FontWeight.w400, f);
  static TextStyle kopfGross([Color? f]) => _s(32, 40, 0, FontWeight.w400, f);
  static TextStyle kopfMittel([Color? f]) => _s(28, 36, 0, FontWeight.w400, f);
  static TextStyle kopfKlein([Color? f]) => _s(24, 32, 0, FontWeight.w400, f);
  static TextStyle titelGross([Color? f]) => _s(22, 28, 0, FontWeight.w400, f);
  static TextStyle titelMittel([Color? f]) => _s(16, 24, .15, FontWeight.w500, f);
  static TextStyle titelKlein([Color? f]) => _s(14, 20, .1, FontWeight.w500, f);
  static TextStyle textGross([Color? f]) => _s(16, 24, .5, FontWeight.w400, f);
  static TextStyle textMittel([Color? f]) => _s(14, 20, .25, FontWeight.w400, f);
  static TextStyle textKlein([Color? f]) => _s(12, 16, .4, FontWeight.w400, f);
  static TextStyle wortGross([Color? f]) => _s(14, 20, .1, FontWeight.w500, f);
  static TextStyle wortMittel([Color? f]) => _s(12, 16, .5, FontWeight.w500, f);
  static TextStyle wortKlein([Color? f]) => _s(11, 16, .5, FontWeight.w500, f);

  /// Eine Groesse des Entwurfs (8 bis 36, fuer die Pixelschrift) in Googles Graden. Was noch
  /// niemand eigens fuer Material gebaut hat, bekommt so wenigstens die richtige Schrift.
  static TextStyle zu(double g, FontWeight gewicht, Color? farbe, {bool absatz = false}) {
    final stil = switch (g) {
      < 9.2 => wortKlein(farbe),
      < 10.9 => textKlein(farbe),
      < 13.2 => textMittel(farbe),
      < 15.6 => textGross(farbe),
      < 18.5 => titelGross(farbe),
      < 24.5 => kopfKlein(farbe),
      < 30 => kopfMittel(farbe),
      _ => anzeigeKlein(farbe),
    };
    return stil.copyWith(
        // HALBFETT IST BEI MATERIAL "MEDIUM". Fett bleibt fett.
        fontWeight: switch (gewicht.value) { < 450 => FontWeight.w400, < 700 => FontWeight.w500, _ => gewicht },
        height: absatz ? null : stil.height);
  }
}

/// Googles Ecken (ShapeTokens).
abstract final class M3Ecke {
  static const sehrKlein = 4.0, klein = 8.0, mittel = 12.0, gross = 16.0, groesser = 20.0,
      sehrGross = 28.0;
}

/// Eine Feder aus dem Bewegungsschema (ExpressiveMotionTokens).
///
/// RAUM UND WIRKUNG GETRENNT: was sich bewegt oder seine Form aendert, darf nachschwingen; eine
/// Farbe oder Durchsicht nicht.
class M3Feder extends Curve {
  const M3Feder._(this.steif, this.daempfung, this.dauer);

  final double steif, daempfung;

  /// Danach ist sie auf ein Tausendstel zur Ruhe gekommen.
  final Duration dauer;

  static const raumSchnell = M3Feder._(800, .6, Duration(milliseconds: 420));
  static const raum = M3Feder._(380, .8, Duration(milliseconds: 460));
  static const raumLangsam = M3Feder._(200, .8, Duration(milliseconds: 630));
  static const wirkungSchnell = M3Feder._(3800, 1, Duration(milliseconds: 150));
  static const wirkung = M3Feder._(1600, 1, Duration(milliseconds: 230));
  static const wirkungLangsam = M3Feder._(800, 1, Duration(milliseconds: 330));

  SpringDescription get beschreibung =>
      SpringDescription.withDampingRatio(mass: 1, stiffness: steif, ratio: daempfung);

  /// Fuer [AnimationController.animateWith]: faengt dort an, wo es gerade steht, mit dem Schwung,
  /// den es gerade hat.
  SpringSimulation von(double jetzt, double ziel, [double schwung = 0]) =>
      SpringSimulation(beschreibung, jetzt, ziel, schwung,
          tolerance: const Tolerance(distance: .001, velocity: .01), snapToEnd: true);

  @override
  double transformInternal(double t) =>
      SpringSimulation(beschreibung, 0, 1, 0).x(t * dauer.inMicroseconds / 1e6);
}

/// Sagt Dialogen, Blaettern und Seiten ausserhalb von Home, dass dieses Thema gilt. Wie
/// `AppleStil` und aus demselben Grund kein Teil von [ThemeData].
class M3Stil extends InheritedWidget {
  const M3Stil({super.key, required this.farben, required super.child});

  /// Null in jedem anderen Thema.
  final M3Farben? farben;

  static M3Farben? von(BuildContext context) {
    final f = context.dependOnInheritedWidgetOfExactType<M3Stil>()?.farben;
    return f == null ? null : _letzte = f;
  }

  static M3Farben? _letzte;

  /// Fuer Teile, die es NUR in diesem Thema gibt: wechselt es, waehrend eines ausblendet, gelten
  /// die Farben, mit denen es aufging.
  static M3Farben fest(BuildContext context) => von(context) ?? _letzte ?? M3Farben(m3Hell);

  /// NUR IM TEST: Beschriftungen in Grossbuchstaben wie in den anderen Themen. Damit laufen alle
  /// vorhandenen Bedientests auch in diesem, ohne dass jede Suche nach "SETTINGS" doppelt dasteht.
  static bool versalienImTest = false;

  /// NUR IM TEST: alles von rechts nach links. BitDM hat keine solche Sprache.
  static bool gespiegeltImTest = false;

  @override
  bool updateShouldNotify(M3Stil alt) => alt.farben != farben;
}

/// Die drei Eintraege zum Stand des Systems.
///
/// [systemAkzent]: nur die eine Farbe, fuer Aufrufer, die die ganze Reihe nicht haben.
List<Thema> m3Themen(MaterialStand stand, {bool hoch = false, Color? systemAkzent}) {
  ColorScheme schema(bool dunkel) => stand.farben.isEmpty && systemAkzent != null
      ? ColorScheme.fromSeed(
              seedColor: systemAkzent, brightness: dunkel ? Brightness.dark : Brightness.light)
          .copyWith(surfaceTint: const Color(0x00000000))
      : m3Schema(stand.farben, dunkel: dunkel);
  Thema thema(String id, Map<String, String> name, bool dunkel) {
    final f = M3Farben(schema(dunkel), hoch: hoch);
    final s = f.s;
    return Thema(
      id: id,
      name: name,
      pal: f.pal,
      avatar: [s.primary, s.primaryContainer, s.tertiary, s.secondary, s.tertiaryContainer, s.secondaryContainer],
      dunkel: dunkel,
      anzeigeSchrift: null,
      monoSchrift: null,
      chiffre: '',
      m3: f,
    );
  }

  return [
    thema(materialDunkelId, const {'en': 'Material dark', 'de': 'Material dunkel'}, true),
    thema(materialHellId, const {'en': 'Material light', 'de': 'Material hell'}, false),
    thema(materialAutoId, const {'en': 'Material', 'de': 'Material'}, stand.dunkel),
  ];
}

/// Das Thema fuer alles, was Flutter selbst zeichnet: Dialoge, Blaetter, Knoepfe, Felder.
ThemeData m3ThemaDaten(M3Farben f) {
  final s = f.s;
  final grund = bitThema(f.pal, dunkel: f.dunkel, mono: null);
  TextStyle mit(TextStyle t) => t.color == null ? t.copyWith(color: s.onSurface) : t;
  // EIN KNOPF WIRD BEIM DRUECKEN ECKIGER (ButtonSmallTokens.PressedContainerShape).
  final form = WidgetStateProperty.resolveWith<OutlinedBorder>((z) => RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(z.contains(WidgetState.pressed) ? M3Ecke.klein : 20)));
  final textknopf = ButtonStyle(
    foregroundColor: WidgetStateProperty.resolveWith((z) =>
        z.contains(WidgetState.disabled) ? s.onSurface.withValues(alpha: .38) : s.primary),
    textStyle: WidgetStatePropertyAll(M3Schrift.wortGross()),
    padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
    minimumSize: const WidgetStatePropertyAll(Size(48, 40)),
    tapTargetSize: MaterialTapTargetSize.padded,
    shape: form,
  );
  return grund.copyWith(
    colorScheme: s,
    scaffoldBackgroundColor: f.grund,
    canvasColor: s.surface,
    // DIE WELLE BEIM TIPPEN bleibt die des Systems; wo Flutter einen ganzen Kasten einfaerbt,
    // gelten Googles Deckkraefte (StateLayerTokens).
    highlightColor: Colors.transparent,
    splashColor: s.onSurface.withValues(alpha: .10),
    hoverColor: s.onSurface.withValues(alpha: .08),
    focusColor: s.onSurface.withValues(alpha: .10),
    dividerColor: s.outlineVariant,
    dividerTheme: DividerThemeData(color: s.outlineVariant, thickness: 1, space: 1),
    iconTheme: IconThemeData(color: s.onSurfaceVariant, size: 24),
    textTheme: TextTheme(
      displaySmall: mit(M3Schrift.anzeigeKlein()), headlineLarge: mit(M3Schrift.kopfGross()),
      headlineMedium: mit(M3Schrift.kopfMittel()), headlineSmall: mit(M3Schrift.kopfKlein()),
      titleLarge: mit(M3Schrift.titelGross()), titleMedium: mit(M3Schrift.titelMittel()),
      titleSmall: mit(M3Schrift.titelKlein()), bodyLarge: mit(M3Schrift.textGross()),
      bodyMedium: mit(M3Schrift.textMittel()), bodySmall: mit(M3Schrift.textKlein()),
      labelLarge: mit(M3Schrift.wortGross()), labelMedium: mit(M3Schrift.wortMittel()),
      labelSmall: mit(M3Schrift.wortKlein()),
    ),
    dialogTheme: DialogThemeData(
      constraints: const BoxConstraints(minWidth: 280, maxWidth: 560),
      backgroundColor: s.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      barrierColor: f.pal.scrim,
      elevation: 6,
      shadowColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(M3Ecke.sehrGross)),
      titleTextStyle: M3Schrift.kopfKlein(s.onSurface),
      contentTextStyle: M3Schrift.textMittel(s.onSurfaceVariant),
      actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
    ),
    textButtonTheme: TextButtonThemeData(style: textknopf),
    filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
            shape: form,
            textStyle: WidgetStatePropertyAll(M3Schrift.wortGross()),
            minimumSize: const WidgetStatePropertyAll(Size(48, 40)),
            padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 16)))),
    bottomSheetTheme: BottomSheetThemeData(
      constraints: const BoxConstraints(maxWidth: 640),
      backgroundColor: s.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      modalBarrierColor: f.pal.scrim,
      elevation: 1,
      modalElevation: 1,
      shadowColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(M3Ecke.sehrGross))),
      showDragHandle: true,
      dragHandleColor: s.onSurfaceVariant,
      dragHandleSize: const Size(32, 4),
    ),
    // DAS GEFUELLTE FELD (FilledTextFieldTokens): getoenter Kasten, der Strich darunter sagt, wo
    // man schreibt. Kein Rahmen ringsum.
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: s.surfaceContainerHighest,
      hoverColor: Colors.transparent,
      contentPadding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      hintStyle: M3Schrift.textGross(s.onSurfaceVariant),
      labelStyle: M3Schrift.textGross(s.onSurfaceVariant),
      // DER KLEINE NAME UEBER DEM TEXT IN 12 PUNKT: Flutter zeichnet ihn mit drei Vierteln seiner
      // Groesse, aus 12 wurden 9. Und farbig nur, wo man gerade schreibt.
      floatingLabelStyle: WidgetStateTextStyle.resolveWith((z) =>
          M3Schrift.textGross(z.contains(WidgetState.error)
              ? s.error
              : z.contains(WidgetState.focused)
                  ? s.primary
                  : s.onSurfaceVariant)),
      helperStyle: M3Schrift.textKlein(s.onSurfaceVariant),
      counterStyle: M3Schrift.textKlein(s.onSurfaceVariant),
      errorStyle: M3Schrift.textKlein(f.warnText),
      // NUR `border`, mit Zustaenden: was sonst noch hier stuende, bekaemen auch die Felder, die
      // ihren Kasten selbst zeichnen (InputDecoration.collapsed).
      border: M3FeldStrich(ruhe: s.onSurfaceVariant, fokus: s.primary, fehler: s.error),
    ),
    textSelectionTheme: TextSelectionThemeData(
        cursorColor: s.primary,
        selectionColor: s.primary.withValues(alpha: .4),
        selectionHandleColor: s.primary),
    checkboxTheme: CheckboxThemeData(
      side: BorderSide(color: s.onSurfaceVariant, width: 2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(2)),
      fillColor: WidgetStateProperty.resolveWith(
          (z) => z.contains(WidgetState.selected) ? s.primary : Colors.transparent),
      checkColor: WidgetStatePropertyAll(s.onPrimary),
    ),
    radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
            (z) => z.contains(WidgetState.selected) ? s.primary : s.onSurfaceVariant)),
    progressIndicatorTheme: ProgressIndicatorThemeData(
        color: s.primary, linearTrackColor: s.secondaryContainer, circularTrackColor: s.secondaryContainer),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: s.surfaceContainerHigh,
      surfaceTintColor: Colors.transparent,
      headerForegroundColor: s.onSurfaceVariant,
      headerHeadlineStyle: M3Schrift.kopfGross(),
      headerHelpStyle: M3Schrift.wortGross(),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(M3Ecke.sehrGross)),
      cancelButtonStyle: textknopf,
      confirmButtonStyle: textknopf,
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: s.surfaceContainerHigh,
      dialBackgroundColor: s.surfaceContainerHighest,
      hourMinuteShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(M3Ecke.klein)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(M3Ecke.sehrGross)),
      cancelButtonStyle: textknopf,
      confirmButtonStyle: textknopf,
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: s.inverseSurface,
      contentTextStyle: M3Schrift.textMittel(s.onInverseSurface),
      actionTextColor: s.inversePrimary,
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(M3Ecke.sehrKlein)),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
          color: s.inverseSurface, borderRadius: BorderRadius.circular(M3Ecke.sehrKlein)),
      textStyle: M3Schrift.textKlein(s.onInverseSurface),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      // MIT DER ZURUECK-GESTE SIEHT MAN SCHON, WOHIN ES GEHT, wo Android sie meldet.
      TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
      TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
      TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
    }),
  );
}

/// Der Strich unter dem gefuellten Feld: ein Punkt in Ruhe, zwei beim Schreiben.
class M3FeldStrich extends UnderlineInputBorder implements WidgetStateProperty<InputBorder> {
  M3FeldStrich({required this.ruhe, required this.fokus, required this.fehler, BorderSide? jetzt})
      : super(
            borderSide: jetzt ?? BorderSide(color: ruhe),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(M3Ecke.sehrKlein)));

  final Color ruhe, fokus, fehler;

  @override
  InputBorder resolve(Set<WidgetState> z) => M3FeldStrich(
      ruhe: ruhe,
      fokus: fokus,
      fehler: fehler,
      jetzt: BorderSide(
          color: z.contains(WidgetState.error)
              ? fehler
              : z.contains(WidgetState.focused)
                  ? fokus
                  : ruhe,
          width: z.contains(WidgetState.focused) ? 2 : 1));
}
