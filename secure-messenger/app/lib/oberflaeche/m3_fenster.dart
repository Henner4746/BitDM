// m3_fenster.dart — das Thema "Material": Fenster mit viel Inhalt, Karten, Listeneintraege,
// Wahlkreis und Haken.
//
// Wie m3_teile.dart kein Teil von Home: Geraete, Server und die Karten ueber der Chatliste
// brauchen dieselben Teile.

import 'package:flutter/material.dart';

import '../bewegung.dart';
import 'm3_stil.dart';
import 'm3_teile.dart';

/// Ab hier ist Platz fuer ein Fenster neben etwas anderem (Googles "medium").
bool m3Schmal(BuildContext context) => MediaQuery.sizeOf(context).width < 600;

/// Ein Fenster mit eigenem Inhalt: Geraete, Server, eine Auswahl.
///
/// AUF DEM HANDY NIMMT ES DEN GANZEN BILDSCHIRM (Googles "full-screen dialog"): links oben der Weg
/// zurueck, rechts oben, was es tut. Ein schwebendes Kaestchen liesse dort fuer eine Liste keine
/// 300 Punkt. Auf dem Tablet und am Rechner schwebt es.
///
/// MIT `useSafeArea: false` OEFFNEN: den Rand fuer Uhr und Knopfleiste laesst es selbst, sonst
/// bliebe dort ein Streifen der Seite dahinter stehen.
class M3Fenster extends StatelessWidget {
  const M3Fenster({super.key, required this.titel, required this.kind, required this.knoepfe});

  final String titel;
  final Widget kind;

  /// Der erste schliesst. Ein zweiter tut, wofuer das Fenster da ist.
  final List<TextButton> knoepfe;

  static String _wort(TextButton k) => switch (k.child) { Text(data: final d?) => d, _ => '' };

  @override
  Widget build(BuildContext context) {
    final f = M3Stil.fest(context), s = f.s;
    final zu = knoepfe.first, tun = knoepfe.length > 1 ? knoepfe.last : null;
    if (!m3Schmal(context)) {
      return SafeArea(child: Dialog(
        backgroundColor: f.dunkel ? s.surfaceContainerHigh : s.surfaceContainer,
        insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _titel(M3Schrift.kopfKlein(s.onSurface)),
                  const SizedBox(height: 16),
                  kind,
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: OverflowBar(alignment: MainAxisAlignment.end, spacing: 8, children: [
                for (final k in knoepfe) M3Knopf(_wort(k), k.onPressed, key: k.key, art: M3Art.text),
              ]),
            ),
          ]),
        ),
      ));
    }
    final mq = MediaQuery.of(context);
    return Dialog.fullscreen(
      backgroundColor: f.grund,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: EdgeInsetsDirectional.fromSTEB(4, mq.viewPadding.top + 8, 12, 8),
          child: Row(children: [
            M3Symbolknopf(tun == null ? 'zurueck' : 'xmark', _wort(zu), zu.onPressed, key: zu.key),
            const Spacer(),
            if (tun != null) M3Knopf(_wort(tun), tun.onPressed, key: tun.key),
          ]),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(16 + mq.viewPadding.left, 0, 16 + mq.viewPadding.right,
                24 + (mq.viewInsets.bottom > 0 ? 0 : mq.viewPadding.bottom)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                  padding: const EdgeInsets.fromLTRB(11, 8, 11, 24),
                  child: _titel(M3Schrift.zu(28, FontWeight.w400, s.onSurface))),
              kind,
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _titel(TextStyle stil) => Semantics(
      container: true, header: true, namesRoute: true, child: M3Worte(titel, stil: stil));
}

/// Zeilen, die zusammengehoeren, mit zwei Punkt Abstand und gemeinsamen Ecken.
class M3Gruppe extends StatelessWidget {
  const M3Gruppe({super.key, required this.zeilen});
  final List<Widget> zeilen;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, z) in zeilen.indexed) ...[
          if (i > 0) const SizedBox(height: 2),
          M3InGruppe(
              platz: zeilen.length == 1
                  ? M3Platz.allein
                  : i == 0
                      ? M3Platz.oben
                      : i == zeilen.length - 1
                          ? M3Platz.unten
                          : M3Platz.mitten,
              child: z),
        ],
      ]);
}

/// Text, IN DEM KEIN WORT MITTEN DURCHBRICHT: mit doppelter Schrift passt "Sicherheitsschluessel"
/// neben einem Zeichen in keine Zeile. Dann wird er so weit kleiner, bis es passt.
///
/// Nicht in Fenster legen, die sich nach ihrem Inhalt richten (AlertDialog): die fragen vorher
/// nach der Breite, und darauf hat ein LayoutBuilder keine Antwort.
class M3Worte extends StatelessWidget {
  const M3Worte(this.text, {super.key, required this.stil, this.ansage, this.textKey});
  final String text;

  /// Fuer den Text selbst, wo ihn jemand unter seinem Namen sucht.
  final Key? textKey;
  final String? ansage;
  final TextStyle stil;

  @override
  Widget build(BuildContext context) {
    final skala = MediaQuery.textScalerOf(context);
    if (skala.scale(10) < 13) return Text(text, key: textKey, semanticsLabel: ansage, style: stil);
    return LayoutBuilder(builder: (context, platz) {
      var breit = 0.0;
      for (final wort in text.split(RegExp(r'[\s-]+'))) {
        final m = TextPainter(
            text: TextSpan(text: '$wort-', style: stil),
            textDirection: TextDirection.ltr,
            textScaler: skala,
            maxLines: 1)
          ..layout();
        if (m.width > breit) breit = m.width;
        m.dispose();
      }
      return Text(text,
          key: textKey,
          semanticsLabel: ansage,
          style: breit <= platz.maxWidth
              ? stil
              : stil.copyWith(fontSize: (stil.fontSize! * platz.maxWidth / breit * 2).floorToDouble() / 2));
    });
  }
}

/// Ein Zeichen auf seinem Kreis, vorn an einer Zeile.
class M3Kreis extends StatelessWidget {
  const M3Kreis(this.zeichen, {super.key, this.grund, this.auf, this.kind});
  final String zeichen;
  final Color? grund, auf;

  /// Statt des Zeichens, etwa die Ladeanzeige.
  final Widget? kind;

  @override
  Widget build(BuildContext context) {
    final s = M3Stil.fest(context).s;
    return ExcludeSemantics(
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: grund ?? s.primaryContainer, shape: BoxShape.circle),
        child: kind ?? M3Zeichen(zeichen, kasten: 22, farbe: auf ?? s.onPrimaryContainer),
      ),
    );
  }
}

/// Ein Listeneintrag ausserhalb von Home: Kreis, Name, eine Zeile darunter, und was dazugehoert.
class M3Eintrag extends StatelessWidget {
  const M3Eintrag({super.key, required this.titel, this.unter = '', this.vorn, this.hinten, this.dazu, this.onTap});

  final String titel, unter;
  final Widget? vorn, hinten;

  /// Unter den Worten, etwa Knoepfe.
  final Widget? dazu;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = M3Stil.fest(context).s;
    return M3Zeile(
      onTap: onTap,
      platz: M3InGruppe.von(context) ?? M3Platz.allein,
      innen: EdgeInsets.fromLTRB(16, 13, 16, dazu == null ? 13 : 5),
      child: Row(crossAxisAlignment: dazu == null ? CrossAxisAlignment.center : CrossAxisAlignment.start, children: [
        if (vorn != null) ...[vorn!, const SizedBox(width: 16)],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            MergeSemantics(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                M3Worte(titel, stil: M3Schrift.textGross(s.onSurface).copyWith(letterSpacing: .15)),
                if (unter.isNotEmpty) Text(unter, style: M3Schrift.textMittel(s.onSurfaceVariant)),
              ]),
            ),
            ?dazu,
          ]),
        ),
        if (hinten != null) ...[const SizedBox(width: 12), hinten!],
      ]),
    );
  }
}

/// Eine Karte, die etwas will: Titel, ein, zwei Saetze, Knoepfe. [ernst] ist rot.
class M3Karte extends StatelessWidget {
  const M3Karte(
      {super.key, required this.zeichen, required this.titel, required this.text, required this.kinder, this.ernst = false});

  final String zeichen, titel, text;
  final List<Widget> kinder;
  final bool ernst;

  /// Schrift auf der Karte.
  static Color auf(BuildContext context, {required bool ernst}) {
    final s = M3Stil.fest(context).s;
    return ernst ? s.onErrorContainer : s.onSecondaryContainer;
  }

  @override
  Widget build(BuildContext context) {
    final s = M3Stil.fest(context).s;
    final farbe = auf(context, ernst: ernst);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      decoration: BoxDecoration(
          color: ernst ? s.errorContainer : s.secondaryContainer,
          borderRadius: BorderRadius.circular(M3Ecke.groesser)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ExcludeSemantics(child: M3Zeichen(zeichen, farbe: farbe)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Semantics(
                  container: true,
                  liveRegion: true,
                  child: M3Worte(titel, stil: M3Schrift.titelMittel(farbe))),
              const SizedBox(height: 4),
              M3Worte(text, stil: M3Schrift.textMittel(farbe)),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        ...kinder,
      ]),
    );
  }
}

/// Googles Wahlkreis (RadioButtonTokens): 20 gross, der Punkt 10.
class M3Wahlkreis extends StatelessWidget {
  const M3Wahlkreis({super.key, required this.an});
  final bool an;

  @override
  Widget build(BuildContext context) {
    final s = M3Stil.fest(context).s;
    final dauer = Bewegung.aus(context) ? Duration.zero : M3Feder.wirkung.dauer;
    return SizedBox.square(
      dimension: 24,
      child: Center(
        child: AnimatedContainer(
          duration: dauer,
          width: 20,
          height: 20,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: an ? s.primary : s.onSurfaceVariant, width: 2)),
          child: AnimatedContainer(
              duration: dauer,
              width: an ? 10 : 0,
              height: an ? 10 : 0,
              decoration: BoxDecoration(color: s.primary, shape: BoxShape.circle)),
        ),
      ),
    );
  }
}

/// Googles Haken zum Ankreuzen (CheckboxTokens): 18 gross, Ecken 2.
class M3Haken extends StatelessWidget {
  const M3Haken({super.key, required this.an});
  final bool an;

  @override
  Widget build(BuildContext context) {
    final s = M3Stil.fest(context).s;
    return SizedBox.square(
      dimension: 24,
      child: Center(
        child: AnimatedContainer(
          duration: Bewegung.aus(context) ? Duration.zero : M3Feder.wirkung.dauer,
          width: 18,
          height: 18,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              color: an ? s.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(2),
              border: Border.all(color: an ? s.primary : s.onSurfaceVariant, width: 2)),
          child: an
              ? OverflowBox(
                  maxWidth: 18, maxHeight: 18, child: M3Zeichen('checkmark', kasten: 16, kraeftig: true, farbe: s.onPrimary))
              : null,
        ),
      ),
    );
  }
}
