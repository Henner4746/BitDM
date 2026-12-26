// apple_stil.dart — das Thema "Liquid Glass": Farben und Schriften von Mac und iPhone, und
// was daraus fuer Flutters eigene Teile wird.
//
// NICHTS IST HIER AUSGEDACHT, WAS DAS SYSTEM SELBST WEISS. Die Farben kommen vom System
// (core/glas.dart), in seinem jetzigen Aussehen, am Mac mit seiner Akzentfarbe. Gerechnet
// wird nur, wo Apple unter 4,5 : 1 bleibt: gedaempfte Schrift und Weiss auf dem Akzent.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/glas.dart';
import '../data.dart';
import '../themen.dart';
import 'app_thema.dart';
import 'glas_schrift.dart' show glasOpsz;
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

/// Dasselbe von iOS 27.
const _hellHand = {
  'akzent': 0xFF0088FF, 'text': 0xFF000000, 'text2': 0x993C3C43, 'trenner': 0x4A3C3C43,
  'fenster': 0xFFFFFFFF, 'inhalt': 0xFFFFFFFF, 'gruppengrund': 0xFFF2F2F7, 'gruppe': 0xFFFFFFFF,
  'auswahl': 0xFF0088FF, 'auswahlMatt': 0xFFE5E5EA, 'rot': 0xFFFF383C, 'gruen': 0xFF34C759,
  'orange': 0xFFFF8D28, 'textwahl': 0x470088FF, 'fuell1': 0x33787880, 'fuell2': 0x29787880,
  'fuell3': 0x1F767680, 'fuell4': 0x14747480,
};
const _dunkelHand = {
  'akzent': 0xFF0091FF, 'text': 0xFFFFFFFF, 'text2': 0x99EBEBF5, 'trenner': 0x99545458,
  'fenster': 0xFF000000, 'inhalt': 0xFF000000, 'gruppengrund': 0xFF000000, 'gruppe': 0xFF1C1C1E,
  'auswahl': 0xFF0091FF, 'auswahlMatt': 0xFF2C2C2E, 'rot': 0xFFFF4245, 'gruen': 0xFF30D158,
  'orange': 0xFFFF9230, 'textwahl': 0x470091FF, 'fuell1': 0x5C787880, 'fuell2': 0x52787880,
  'fuell3': 0x3D767680, 'fuell4': 0x2E747480,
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

/// iPhone: wie Apples Schriftgrade mit der Einstellung "Textgroesse" wachsen (Dynamic Type).
///
/// NICHT IM GLEICHEN VERHAELTNIS, sondern um fast gleich viele Punkte: bei der groessten
/// Stufe wird aus 17 Punkt 53 und aus dem grossen Titel mit 34 nur 60. Alles mal drei
/// genommen brach "Chats" auf dem kleinen iPhone mitten im Wort um.
///
/// HOECHSTENS WIE STUFE 3 DER BEDIENUNGSHILFEN (17 wird 40). Darueber passt auf 375 Punkt
/// Breite kein deutsches Wort mehr in eine Zeile mit einem Knopf daneben.
class AppleSkalierer implements TextScaler {
  const AppleSkalierer(this.sonst);

  /// Die Schrift des Systems mal die Einstellung in BitDM.
  final TextScaler sonst;

  @override
  double scale(double fontSize) {
    final mehr = (sonst.scale(17) - 17).clamp(-3.0, 23.0);
    final anteil = fontSize >= 17
        ? 1 - 0.28 * ((fontSize - 17) / 17).clamp(0, 1)
        : 0.8 + 0.2 * ((fontSize - 11) / 6).clamp(0, 1);
    return math.max(fontSize + mehr * anteil, math.min(fontSize, 11));
  }

  // NICHT UEBER scale(), siehe [LesbarSkalierer.textScaleFactor].
  @override
  // ignore: deprecated_member_use
  double get textScaleFactor => 1 + (sonst.textScaleFactor - 1).clamp(-3 / 17, 23 / 17);

  @override
  TextScaler clamp({double minScaleFactor = 0, double maxScaleFactor = double.infinity}) =>
      TextScaler.linear(textScaleFactor)
          .clamp(minScaleFactor: minScaleFactor, maxScaleFactor: maxScaleFactor);

  @override
  bool operator ==(Object other) => other is AppleSkalierer && other.sonst == sonst;

  @override
  int get hashCode => sonst.hashCode;
}

@immutable
class AppleFarben {
  AppleFarben(this.stand, {this.hoch = false}) {
    final sonst = stand.dunkel
        ? (appleHand ? _dunkelHand : _dunkel)
        : (appleHand ? _hellHand : _hell);
    Color f(String name) => Color(stand.farben[name] ?? sonst[name] ?? 0xFFFF00FF);
    Color auf(Color oben, Color unten) => Color.alphaBlend(oben, unten);
    grund = f('inhalt').withValues(alpha: 1);
    // AUF DEM IPHONE LIEGEN GRUPPEN WEISS AUF GRAU, am Mac grau auf Weiss. Beides ist Apples
    // eigene Ordnung der Einstellungen.
    gruppe = appleHand ? f('gruppe') : auf(f('fuell4'), grund);
    seitengrund = appleHand ? f('gruppengrund') : grund;
    // EIN BLATT UEBER DIE GANZE HOEHE liegt im Dunkeln eine Stufe hoeher als die Seite, sonst
    // waere es Schwarz auf Schwarz.
    blattgrund = appleHand ? (dunkel ? const Color(0xFF1C1C1E) : seitengrund) : grund;
    gruppeHoch = appleHand && dunkel ? const Color(0xFF2C2C2E) : gruppe;
    // Nachrichten nimmt fuer die anderen ein eigenes Grau, das keine Systemfarbe
    // ist. Gemessen: E9E9EB und 3B3B3D, auf dem iPhone im Dunkeln 26262A.
    fremd = dunkel
        ? (appleHand ? const Color(0xFF26262A) : const Color(0xFF3B3B3D))
        : const Color(0xFFE9E9EB);
    text = auf(f('text'), grund);
    // KRAEFTIGER ALS APPLES `secondaryLabel`: dieselbe Schrift steht auch in Blaettern
    // aus Glas, und dort kann ein Foto darunter liegen.
    final gruende = [grund, gruppe, fremd, seitengrund, blattgrund, gruppeHoch];
    text2 = hebeAn(auf(f('text2'), grund), gruende, hoch ? mindestKontrastHoch : 5.5);
    // AUF GLAS LIEGT DAHINTER, WAS GERADE VORBEILAEUFT: dort ist die Schrift
    // kraeftiger als auf festem Grund. Gemessen vor weissen und schwarzen Fotos
    // (docs/APPLE.md).
    glasText = dunkel ? const Color(0xFFFFFFFF) : const Color(0xFF000000);
    glasText2 = glasText.withValues(
        alpha: hoch ? 0.92 : stand.deckend ? 0.66 : dunkel ? mass(0.8, 0.88) : 0.7);
    // IN DER SEITENLEISTE laeuft hoechstens ein weicher Widerschein vorbei
    // ([AppleSpiegel]): dort darf Gedaempftes gedaempft aussehen, und ein Platzhalter nicht
    // wie etwas Getipptes.
    seiteText2 = glasText.withValues(alpha: hoch ? 0.92 : dunkel ? 0.7 : 0.66);
    platzhalter = glasText.withValues(alpha: hoch ? 0.88 : dunkel ? 0.68 : 0.62);
    //
    // AUF DEM IPHONE DUNKLER: vor einem weissen Foto hatte weisse Schrift sonst zu wenig.
    // Den groesseren Teil nimmt dem Foto vorher glas_rand.dart.
    final ohneSchleier = stand.deckend || stand.ohneTransparenz;
    schleier = ohneSchleier
        ? const Color(0x00000000)
        : (dunkel ? const Color(0xFF000000) : const Color(0xFFFFFFFF))
            .withValues(
                // EIGENES GLAS LAESST DORT MEHR DURCH als Apples (glas_eigen.dart), und
                // daempft dafuer hier: vor reinem Gruen waeren es sonst 4,3 : 1.
                alpha: dunkel ? mass(0.22, stand.eigen ? 0.36 : 0.26) : 0.1);
    // "Hoher Kontrast" in BitDM selbst: Schrift und Linien, das Glas bleibt.
    trenner = hoch ? glasText.withValues(alpha: 0.5) : f('trenner');
    akzent = f('akzent');
    akzentText = hebeAn(akzent, gruende, mindestKontrast);
    // GELB, ORANGE UND GRUEN TRAGEN KEIN WEISS, ohne braun zu werden. Dort steht
    // schwarze Schrift.
    aufAkzent = kontrastVerhaeltnis(const Color(0xFFFFFFFF), akzent) >= 3
        ? const Color(0xFFFFFFFF)
        : const Color(0xFF000000);
    // AUF DEM iPHONE DASSELBE BLAU WIE AM MAC. Apples Blau ist dort heller und gruener, und so
    // weit abgedunkelt, dass es Weiss traegt, wurde ein stumpfes daraus (0079D4). Bei "Kontrast
    // erhoehen" gilt Apples kraeftigeres.
    blase = aufAkzent != const Color(0xFFFFFFFF)
        ? akzent
        : traegtWeiss(appleHand && !stand.mehrKontrast ? const Color(0xFF007AFF) : akzent);
    final tafelgrund = dunkel && appleHand ? const Color(0xFF1C1C1E) : grund;
    schleierTafel = ohneSchleier
        ? const Color(0x00000000)
        : tafelgrund.withValues(alpha: dunkel ? 0.56 : 0.72);
    // EIN MENUE IST KLEIN: eine blaue Blase darunter fuellt es ganz, und rote Schrift
    // hatte darauf noch 2,9 : 1.
    schleierMenue = ohneSchleier
        ? const Color(0x00000000)
        : tafelgrund.withValues(alpha: dunkel ? 0.74 : 0.76);
    // LIEGT DAS FENSTER HINTEN, nimmt macOS dem getoenten Glas die Farbe. Weiss
    // darauf waere dann nicht mehr zu sehen.
    aufTon = stand.aktiv || stand.deckend
        ? aufAkzent
        : (dunkel ? const Color(0xFFFFFFFF) : const Color(0xFF000000));
    auswahl = traegtWeiss(f('auswahl'));
    auswahlMatt = auf(f('auswahlMatt'), grund);
    rot = f('rot');
    fuell = f('fuell2');
    // Auch auf einem grauen Knopf, nicht nur auf der Flaeche darum.
    rotText = hebeAn(
        rot, [...gruende, auf(fuell, grund), auf(fuell, gruppe)], mindestKontrast);
    rotFlaeche = traegtWeiss(rot);
    gruen = f('gruen');
    orange = f('orange');
    textwahl = f('textwahl');
    fuellZart = f('fuell3');
    fuellHauch = f('fuell4');
    fuellWahl = dunkel ? const Color(0x29FFFFFF) : const Color(0x17000000);
    // EIGENES GLAS WIRD IM HELLEN UEBER EINEM SCHWARZEN FOTO GRAU, und blaue Schrift hatte darauf
    // noch 2 : 1. Unter den Reitern liegt deshalb mehr Weiss, und das Blau ist kraeftiger.
    // [_graustes]: was dann hoechstens noch uebrig bleibt (glas_eigen_test.dart rechnet nach).
    final eigenHell = stand.eigen && !dunkel;
    schleierReiter = eigenHell && !ohneSchleier ? const Color(0x80FFFFFF) : schleier;
    wahlZeichen = dunkel
        ? glasText
        : eigenHell
            ? hebeAn(akzent, [...gruende, _graustes], mindestKontrast)
            : akzentText;
    // Ohne Durchsicht: ein Hauch heller als der Grund (dunkel) oder weiss.
    tafel = dunkel ? auf(const Color(0x14FFFFFF), grund) : const Color(0xFFFFFFFF);
    seite = dunkel ? auf(const Color(0x0AFFFFFF), grund) : const Color(0xFFF5F5F7);
    linie = auf(stand.mehrKontrast || hoch ? text2 : trenner, tafel);
  }

  final GlasStand stand;

  /// BitDMs eigene Einstellung "Hoher Kontrast".
  final bool hoch;

  bool get dunkel => stand.dunkel;

  /// Kein Glas: Bedienungshilfen gehen vor.
  bool get deckend => stand.deckend;

  /// Der Grund des Inhalts, und die Flaeche einer Gruppe darauf.
  late final Color grund, gruppe;

  /// Der Grund einer Seite mit Gruppen (Einstellungen, Meine ID). Am Mac derselbe.
  late final Color seitengrund;

  /// iPhone: dieselben zwei in einem Blatt ueber die ganze Hoehe.
  late final Color blattgrund, gruppeHoch;

  /// Fremde Blasen, eigene, und was darauf steht.
  late final Color fremd, blase, aufAkzent;

  /// Was auf GETOENTEM GLAS steht (Senden).
  late final Color aufTon;

  /// Schrift auf festem Grund, und dieselben zwei auf Glas.
  late final Color text, text2, glasText, glasText2;

  /// Gedaempftes und Platzhalter in der Seitenleiste.
  late final Color seiteText2, platzhalter;

  /// Der Hauch zwischen Glas und Schrift. Auf einer Tafel mit Absaetzen
  /// ([schleierTafel]) ist er dichter: dort liest man, statt hinzusehen.
  late final Color schleier, schleierTafel, schleierMenue;

  /// Dasselbe unter den Reitern, wo das gewaehlte Wort farbig ist.
  late final Color schleierReiter;
  static const _graustes = Color(0xFFB6B6B6);

  /// Der Akzent des Systems, und so, dass man ihn als Schrift lesen kann.
  late final Color akzent, akzentText;

  /// Die gewaehlte Zeile, und dieselbe in einem Fenster, das hinten liegt.
  late final Color auswahl, auswahlMatt;

  late final Color trenner, rot, rotText, gruen, orange, textwahl;

  /// Der Knopf, nach dem etwas weg ist. Weisse Schrift darauf ist immer zu lesen.
  late final Color rotFlaeche;

  /// Durchscheinende Flaechen, vom Knopf bis zum Hauch beim Ueberfahren.
  late final Color fuell, fuellZart, fuellHauch;

  /// Die Wahl in einer Gruppe aus Glas, und das Zeichen darauf. IM DUNKELN WEISS: Blau
  /// hatte auf der hellen Kapsel noch 2,3 : 1.
  late final Color fuellWahl, wahlZeichen;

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

  /// Dieselben Rollen AUF GLAS, und in der Seitenleiste.
  late final Pal palAufGlas = _aufGlas(glasText2);
  late final Pal palInLeiste = _aufGlas(seiteText2);

  /// Und in den Leisten ueber der Schreibzeile und unter dem Kopf. EIGENES GLAS: dort ist auch das
  /// Betonte schwarz oder weiss. Blau hatte vor einem schwarzen Foto noch 2,1 : 1.
  late final Pal palInLeisten = stand.eigen ? _aufGlas(glasText2, betont: glasText) : palAufGlas;

  Pal _aufGlas(Color gedaempft, {Color? betont}) => Pal(
        shell: pal.shell,
        bg: pal.bg,
        surf: pal.surf,
        surf2: fuellZart,
        navbg: pal.navbg,
        ink: glasText,
        muted: gedaempft,
        dim: gedaempft,
        line: trenner,
        lineSoft: trenner,
        accent: akzent,
        accLight: betont ?? akzentText,
        wash: fuellHauch,
        tint: fuell,
        tintLine: pal.tintLine,
        tintInk: glasText,
        scrim: pal.scrim,
        onAcc: aufAkzent,
        accHover: betont ?? akzentText,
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

  static AppleFarben? von(BuildContext context) {
    final f = context.dependOnInheritedWidgetOfExactType<AppleStil>()?.farben;
    return f == null ? null : _letzte = f;
  }

  static AppleFarben? _letzte;

  /// Fuer Teile, die es NUR in diesem Thema gibt. Wechselt es, waehrend ein Menue oder
  /// Blatt offen ist (eine Fernloeschung laeuft ab), blendet das noch aus: dann gelten
  /// die Farben, mit denen es aufging.
  static AppleFarben fest(BuildContext context) =>
      von(context) ?? _letzte ?? AppleFarben(const GlasStand(moeglich: true));

  @override
  bool updateShouldNotify(AppleStil alt) => alt.farben != farben;
}

/// Das Thema zum Stand des Macs, oder null, wo es das Material nicht gibt.
Thema? liquidGlassThema(GlasStand stand, {bool hoch = false}) {
  if (!stand.moeglich) return null;
  final f = AppleFarben(stand, hoch: hoch);
  return Thema(
    id: liquidGlassId,
    // DEN NAMEN GIBT ES NUR, WO DAS GLAS VON APPLE IST.
    name: stand.eigen
        ? const {'en': 'Glass', 'de': 'Glas'}
        : const {'en': 'Liquid Glass', 'de': 'Liquid Glass'},
    pal: f.pal,
    avatar: [f.akzent, f.text2, f.trenner, f.akzentText, f.gruppe, f.blase],
    dunkel: f.dunkel,
    anzeigeSchrift: appleText,
    monoSchrift: appleText,
    textSchrift: appleText,
    // KEIN ZEICHENSALAT BEIM THEMENWECHSEL. Neue Nachrichten loesen sich trotzdem daraus
    // heraus, wenn es eingeschaltet ist (EntschluesselnderText).
    chiffre: '',
    apple: f,
  );
}

/// Das Thema fuer alles, was Flutter selbst zeichnet ([bitThema]), in Apples
/// Schriften und Formen.
ThemeData appleThemaDaten(Pal p, AppleFarben f) {
  final grund = bitThema(p, dunkel: f.dunkel, mono: appleText, text: appleText);
  TextStyle s(double g, [FontWeight w = FontWeight.w400, Color? farbe]) =>
      systemschrift(g, gewicht: w, farbe: farbe ?? p.ink)
          .copyWith(fontFamilyFallback: symbolSchriften);
  // OHNE GEWICHT IN DEN ACHSEN: viele Stellen setzen am geerbten Stil nur
  // `fontWeight`, und eine feste Achse ginge dem vor.
  final text = s(13).copyWith(fontVariations: [FontVariation('opsz', eigenesGlas ? glasOpsz(13) : 17)]);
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
      shape: rund(mass(26, 34)),
      titleTextStyle: s(13, FontWeight.w700),
      contentTextStyle: s(12, FontWeight.w400, p.muted),
    ),
    textButtonTheme: TextButtonThemeData(style: knopf),
    bottomSheetTheme: grund.bottomSheetTheme
        .copyWith(backgroundColor: f.tafel, modalBarrierColor: p.scrim, showDragHandle: false),
    // EIN FELD WIE IN MACOS 27: eine Zeile hoch, ohne Rand, und sein Name steht als
    // Platzhalter darin. Ueber den Text hinaus schweben laesst ihn nur Android; fuer die
    // Vorlesefunktion bleibt er der Name des Felds.
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      isDense: true,
      floatingLabelBehavior: FloatingLabelBehavior.never,
      fillColor: f.fuell,
      hoverColor: Colors.transparent,
      contentPadding: appleHand
          ? const EdgeInsets.fromLTRB(14, 11, 14, 12)
          : const EdgeInsets.fromLTRB(11, 7, 11, 8),
      // NUR `border`: was hier sonst noch stuende, bekaemen auch die Felder, die sich
      // selbst einen Kasten zeichnen (InputDecoration.collapsed).
      border: _FeldRand(
          ruhe: f.stand.mehrKontrast || f.hoch ? BorderSide(color: f.linie) : BorderSide.none,
          // DER RING IST DER DES MACS. Auf dem iPhone sagt die Schreibmarke, wo man ist.
          fokus: appleHand
              ? (f.stand.mehrKontrast || f.hoch ? BorderSide(color: f.akzentText, width: 1.5) : BorderSide.none)
              : BorderSide(color: f.akzent.withValues(alpha: 0.6), width: 3),
          fehler: BorderSide(color: f.rot, width: 1.5)),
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
      // Rund unter dem Finger, eckig am Mac.
      shape: appleHand
          ? const CircleBorder()
          : RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      fillColor: WidgetStateProperty.resolveWith(
          (z) => z.contains(WidgetState.selected) ? f.blase : Colors.transparent),
      checkColor: WidgetStatePropertyAll(f.aufAkzent),
      splashRadius: 0,
    ),
    // Kaestchen und Wort stehen nah beieinander, wie bei NSButton.
    listTileTheme: const ListTileThemeData(horizontalTitleGap: 6, minLeadingWidth: 0),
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

/// Ohne Rand, und mit dem Ring des Systems um das Feld, in dem man gerade schreibt.
class _FeldRand extends OutlineInputBorder implements WidgetStateProperty<InputBorder> {
  // Unter dem Finger runder: das Feld ist dort fast doppelt so hoch.
  _FeldRand({required this.ruhe, required this.fokus, required this.fehler, BorderSide? jetzt})
      : super(
            borderSide: jetzt ?? ruhe,
            borderRadius: BorderRadius.all(Radius.circular(mass(8, 14))),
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
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  /// DER RING LIEGT AUSSEN, damit im Feld nichts verrutscht.
  @override
  void paint(Canvas canvas, Rect rect,
      {double? gapStart, double gapExtent = 0, double gapPercentage = 0, TextDirection? textDirection}) {
    if (borderSide.style == BorderStyle.none) return;
    canvas.drawRRect(
        borderRadius.toRRect(rect).inflate(borderSide.width > 2 ? 1 : 0), borderSide.toPaint());
  }
}
