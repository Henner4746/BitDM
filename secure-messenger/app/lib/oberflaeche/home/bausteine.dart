// bausteine.dart — Wiederkehrende Bausteine: Knoepfe, Karten, Hinweiskaesten, Zeit- und Fristtexte.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
part of '../home.dart';

/// Legt das kleine Menue an die Stelle, an der geklickt wurde — und schiebt
/// es so weit herein, dass es ganz im Fenster steht.
class _AnDerMaus extends SingleChildLayoutDelegate {
  const _AnDerMaus(this.stelle, {this.ueber = false, this.rand = EdgeInsets.zero});

  final Offset stelle;

  /// Mit der Unterkante knapp darueber, statt darunter.
  final bool ueber;

  /// iPhone: Uhr, Balken und Aussparung. Dorthin geht das Menue nicht.
  final EdgeInsets rand;

  /// So viel bleibt bis zum Fensterrand frei.
  static const _luft = 8.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints c) =>
      BoxConstraints.loose(c.biggest).deflate(rand + const EdgeInsets.all(_luft));

  @override
  Offset getPositionForChild(Size platz, Size kind) => Offset(
        math.max(rand.left + _luft,
            math.min(stelle.dx, platz.width - rand.right - kind.width - _luft)),
        math.max(
            rand.top + _luft,
            math.min(ueber ? stelle.dy - kind.height - _luft : stelle.dy,
                platz.height - rand.bottom - kind.height - _luft)),
      );

  @override
  bool shouldRelayout(_AnDerMaus alt) =>
      alt.stelle != stelle || alt.ueber != ueber || alt.rand != rand;
}

/// Fristen, die die Oberflaeche anbietet. null = aus.
const Map<String, Duration?> _fristen = {
  "off": null,
  "1h": Duration(hours: 1),
  "24h": Duration(hours: 24),
  "7d": Duration(days: 7),
};

extension _Bausteine on _HomeState {
  // ---- helpers ----
  /// Uhrzeit einer Nachricht, bei aelteren zusaetzlich der Tag.
  String zeitVon(DateTime utc) {
    final l = utc.toLocal();
    final heute = DateTime.now();
    final hm = '${l.hour.toString().padLeft(2, '0')}:'
        '${l.minute.toString().padLeft(2, '0')}';
    if (l.year == heute.year && l.month == heute.month && l.day == heute.day) {
      return hm;
    }
    return '${l.day.toString().padLeft(2, '0')}.'
        '${l.month.toString().padLeft(2, '0')}. $hm';
  }

  String fristText(Duration? d) {
    if (d == null) return t("off");
    if (d.inHours <= 1) return t("h1");
    if (d.inHours <= 24) return t("h24");
    return t("d7");
  }

  String get _fristSchluessel {
    final d = st.einstellungen.messageLifetime;
    if (d == null) return "off";
    if (d.inHours <= 1) return "1h";
    if (d.inHours <= 24) return "24h";
    return "7d";
  }

  /// Eine kurze Rueckmeldung am unteren Rand. [dauer] laenger, wo es mehr zu
  /// lesen oder mit [aktion] etwas zu tun gibt. Ueber einem offenen Fenster steht
  /// sie darueber (meldung.dart).
  void _hinweis(String text,
      {Duration dauer = const Duration(seconds: 2), SnackBarAction? aktion}) {
    if (mounted) Melder.von(context).melde(text, dauer: dauer, aktion: aktion);
  }

  /// Wie [_hinweis], bleibt aber stehen, bis man ihn wegtippt: fuer etwas, das
  /// niemand uebersehen darf.
  void _hinweisBleibt(String text) {
    if (!mounted) return;
    Melder.von(context).melde(text,
        bleibt: true, aktion: SnackBarAction(label: t('close'), onPressed: () {}));
  }

  /// Eine kleine Rahmen-Marke in Monoschrift — derselbe Aufbau wie die
  /// Marke "VIA NEARBY" an einer Nachricht.
  ///
  /// STATT FARB-EMOJIS. Die App zeichnet ihre Zeichen als Text in ihrer
  /// eigenen Schrift (‹, +, ✓✓, ◷); ein buntes 📌 oder 🔕 aus dem
  /// Emoji-Satz des Telefons faellt darin heraus und sieht auf jedem
  /// Hersteller anders aus.
  Widget marke(String text) => _retro != null ? _retroMarke(text) : Container(
        padding: EdgeInsets.symmetric(horizontal: _eigeneForm ? 7 : 5, vertical: 2),
        decoration: _deko(
            color: _eigeneForm ? p.tint : null,
            borderRadius: BorderRadius.circular(_eigeneForm ? 99 : 4),
            border: _eigeneForm ? null : Border.all(color: p.tintLine)),
        child: Text(gross(text),
            style: mono(size: 8, weight: FontWeight.w600, color: _m3 != null ? p.tintInk : p.accLight, spacing: 0.9)),
      );

  /// Die Wahl-Markierung einer Umfrage-Antwort: gezeichnet, nicht als
  /// Unicode-Zeichen — Kreis fuer Einzelwahl, Kaestchen fuer Mehrfachwahl.
  Widget wahlZeichen(bool gewaehlt, bool mehrfach, Key key) => _retro != null
      ? RetroKaestchen(key: key, an: gewaehlt, rund: !mehrfach, groesse: 18)
      : _m3 != null && !_m3InBlase
      ? KeyedSubtree(key: key, child: mehrfach ? M3Haken(an: gewaehlt) : M3Wahlkreis(an: gewaehlt))
      : _eigeneForm
      ? SizedBox(
          key: key,
          width: 18,
          height: 18,
          child: Center(
              child: Zeichen(
                  mehrfach
                      ? (gewaehlt ? 'checkmark.square.fill' : 'square')
                      : (gewaehlt ? 'checkmark.circle.fill' : 'circle'),
                  groesse: 14,
                  farbe: p.accLight)))
      : Container(
        key: key,
        width: 14,
        height: 14,
        alignment: Alignment.center,
        decoration: _deko(
          shape: mehrfach ? BoxShape.rectangle : BoxShape.circle,
          borderRadius: mehrfach ? BorderRadius.circular(3) : null,
          border: Border.all(color: p.accLight, width: 1.4),
        ),
        child: gewaehlt
            ? Container(
                width: 7,
                height: 7,
                decoration: _deko(
                  color: p.accLight,
                  shape: mehrfach ? BoxShape.rectangle : BoxShape.circle,
                  borderRadius: mehrfach ? BorderRadius.circular(1.5) : null,
                ),
              )
            : null,
      );

  /// Die Zahl der ungelesenen Nachrichten als Pille — leer, wenn keine.
  Widget ungelesenMarke(int zahl) => zahl <= 0
      ? const SizedBox(height: 16)
      : _apple != null
      ? _appleZahl(zahl)
      : _m3 != null
      ? _m3Zahl(zahl)
      : _retro != null
      ? _retroZahl(zahl)
      : Container(
          key: const ValueKey('ungelesen-zahl'),
          constraints: const BoxConstraints(minWidth: 18),
          height: 18,
          padding: const EdgeInsets.symmetric(horizontal: 5),
          alignment: Alignment.center,
          decoration: _deko(color: p.accent, borderRadius: BorderRadius.circular(99)),
          child: Text(zahl > 99 ? '99+' : '$zahl',
              // In 18 Punkten Hoehe passt keine doppelte Schrift.
              textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4),
              style: mono(size: 9.5, weight: FontWeight.w700, color: p.onAcc, height: 1)),
        );

  /// Eine Flaeche mit Rand und runden Ecken.
  ///
  /// IM THEMA "LIQUID GLASS" OHNE RAHMEN und runder: dort trennt die Fuellung, nicht
  /// die Linie. Alle anderen bekommen genau, was dasteht.
  BoxDecoration _deko(
      {Color? color,
      BorderRadius? borderRadius,
      BoxBorder? border,
      BoxShape shape = BoxShape.rectangle}) {
    final f = _apple;
    if (_retro case final r?) return _retroDeko(r, color: color, border: border, shape: shape);
    if (_m3 != null) {
      // MATERIAL TRENNT MIT DER FLAECHE. Ein Rahmen bleibt nur, wo es keine Fuellung gibt.
      final weg = color != null && border is Border && border.isUniform;
      final r = borderRadius?.topLeft.x ?? 0;
      return BoxDecoration(
        color: color,
        shape: shape,
        border: weg ? null : border,
        borderRadius: borderRadius == null || r < 3
            ? borderRadius
            : BorderRadius.circular(switch (r) {
                <= 4 => M3Ecke.klein, <= 8 => M3Ecke.mittel, <= 14 => M3Ecke.gross, _ => r }),
      );
    }
    if (f == null) {
      return BoxDecoration(color: color, borderRadius: borderRadius, border: border, shape: shape);
    }
    final rahmen = border is Border && border.isUniform && border.top.style != BorderStyle.none;
    final r = borderRadius?.topLeft.x ?? 0;
    return BoxDecoration(
      color: color ?? (rahmen ? (_palDarin?.surf2 ?? f.fuellZart) : null),
      shape: shape,
      border: rahmen ? null : border,
      borderRadius: borderRadius == null || !rahmen && r != 4
          ? borderRadius
          : BorderRadius.circular(switch (r) { <= 4 => 9, <= 8 => 12, <= 14 => 16, _ => r }),
    );
  }

  /// Rand und Flaeche einer Leiste ueber der Schreibzeile. In "Liquid Glass" liegt sie
  /// schon auf einer eigenen Tafel und bringt nichts mit.
  EdgeInsets _leistenRand([EdgeInsets sonst = const EdgeInsets.fromLTRB(17, 0, 17, 8)]) =>
      _apple == null ? sonst : EdgeInsets.zero;

  BoxDecoration? _leistenDeko({Color? color, BorderRadius? borderRadius, BoxBorder? border}) =>
      _apple == null ? _deko(color: color, borderRadius: borderRadius, border: border) : null;

  /// Ein Zeichen, das der Entwurf als Buchstaben setzt. In "Liquid Glass" ist es ein
  /// SF Symbol ([sf]).
  Widget _symbol(String text, String sf, TextStyle stil, {TextScaler? textScaler}) => _retro != null
      ? RetroZeichen(sf, farbe: _retroFest.tinte)
      : _m3 != null
      ? M3Zeichen(sf, kasten: 20, farbe: stil.color ?? p.muted)
      : _apple == null
      ? Text(text, textScaler: textScaler, style: stil)
      : Zeichen(sf,
          groesse: math.min(16, (stil.fontSize ?? 14) * 0.8),
          gewicht: Gewicht.mittel,
          farbe: stil.color ?? p.muted);

  // ---- small UI atoms ----
  //
  // DIE UEBERSCHRIFTEN SIND FUER DIE VORLESEFUNKTION WELCHE (`header`): damit
  // springt man von Abschnitt zu Abschnitt, statt durch acht Bildschirme
  // Einstellungen zu wischen. Vorgelesen in gewoehnlicher Schreibweise, ein
  // Wort in Grossbuchstaben buchstabiert manche Stimme.
  /// Eine Ueberschrift. [neben]: wie viel Breite in derselben Zeile schon weg
  /// ist, etwa fuer den Zurueck-Knopf.
  ///
  /// SO GROSS, DASS DAS LAENGSTE WORT IN EINE ZEILE PASST. Mit Schrift 2,0
  /// stand auf einem kleinen Telefon "WIEDERHERST" und darunter "ELLEN"
  /// (Nachttest r10, 22.12.2026).
  Widget h2(String s, {double size = 26, double neben = 0}) {
    if (_retro != null) return _retroTitel(s, size, neben);
    if (_apple != null && !appleHand) {
      return _ausserhalb(Semantics(
          container: true,
          header: true,
          child: Text(s, style: doto(size: size, weight: FontWeight.w700, color: p.ink, height: 1.2))));
    }
    // UNTER DEM FINGER APPLES DREI TITEL: gross, 1 und 2. Auch dort bricht kein Wort um.
    // Auf einer Seite ([_mitSchirm]) der grosse, in einem Blatt der kleinere.
    if (_apple != null) {
      size = size >= 26 || _schirmDarin != null ? 34 : size >= 22 ? 28 : 22;
    }
    // MATERIAL: auf einer Seite Googles mittlerer Titel (AppBarMediumFlexible). Der grosse mit 36
    // braeche bei "Aussehen & Sprache" um. Sonst die gewoehnlichen Kopfzeilen.
    // Auf den Reitern steht der Titel schon im Kopf ([_m3Kopf]).
    if (_m3 != null && reiter.contains(_schirmDarin)) return _ausserhalb(const SizedBox.shrink());
    if (_m3 != null) size = _schirmDarin != null ? 28 : size >= 26 ? 32 : 24;
    TextStyle stil(double g) => _m3 != null
        ? M3Schrift.kopfGross(p.ink).copyWith(fontSize: g, height: g >= 30 ? 1.2 : 1.3)
        : _apple != null
        ? systemschrift(g, genau: true, gewicht: FontWeight.w700, farbe: p.ink, hoehe: 1.2)
        : doto(size: g, weight: FontWeight.w700, color: p.ink, spacing: 0.4, height: 1.1);
    final platz = math.max(80.0, MediaQuery.sizeOf(context).width - 44 - neben);
    var breit = 0.0;
    for (final wort in gross(s).split(RegExp(r'[\s-]+'))) {
      final m = TextPainter(
          text: TextSpan(text: wort, style: stil(size)),
          textDirection: TextDirection.ltr,
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1)
        ..layout();
      breit = math.max(breit, m.width);
      m.dispose();
    }
    final fertig = Semantics(
      container: true,
      header: true,
      child: Text(gross(s),
          semanticsLabel: s,
          style: stil(breit > platz ? (size * platz / breit).floorToDouble() : size)),
    );
    if (_m3 != null && _schirmDarin != null) {
      // Unter dem Kopf, und mit Luft bis zu dem, was folgt.
      return _ausserhalb(Padding(padding: const EdgeInsets.only(top: 8, bottom: 12), child: fertig));
    }
    return _eigeneForm ? _ausserhalb(fertig) : fertig;
  }

  Widget label6(String s) => _retro != null
      ? _RetroUeberschrift(gross(s), s)
      : _apple != null
      ? _ausserhalb(_appleUeberschrift(s))
      : _m3 != null
      ? _ausserhalb(_m3Ueberschrift(s))
      : Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Semantics(
          container: true,
          header: true,
          child: Text(gross(s), semanticsLabel: s, style: mono(size: 10, color: p.dim, spacing: 1.8)),
        ),
      );

  /// [onTap] darf null sein: dann ist der Knopf sichtbar, aber nicht bedienbar
  /// — und behaelt den Standardzeiger, statt eine Hand zu zeigen, die nichts
  /// verspricht. [fuellung] und [rahmen] sind fuer die Faelle, in denen ein
  /// Knopf einen Hintergrund traegt (der Start des Verbindungstests) — dort
  /// gehoeren Fuellung und Rahmen zusammen, `accent` allein trifft es nicht.
  Widget outlineBtn(String labelTxt, VoidCallback? onTap,
      {bool accent = true, double fontSize = 12, EdgeInsets? padding, FontWeight weight = FontWeight.w600, Color? textColor, Color? fuellung, Color? rahmen}) {
    if (_apple != null) {
      return _appleKnopfWie(labelTxt, onTap, accent: accent, padding: padding, fuellung: fuellung);
    }
    if (_m3 != null) {
      return _m3KnopfWie(labelTxt, onTap, accent: accent, padding: padding, fuellung: fuellung);
    }
    if (_retro != null) {
      return _retroKnopfWie(labelTxt, onTap, accent: accent, padding: padding, fuellung: fuellung);
    }
    // RUECKMELDUNG OHNE LAYOUT: nur Rahmenfarbe und Fuellung wechseln, nie
    // Rahmenbreite oder Abstand. Ein Fokusring aussen herum haette jeden Knopf
    // im Fenster um 3 px verschoben — auch auf den vier fertigen
    // Schreibtisch-Bildschirmen, die outlineBtn mitbenutzen.
    //
    // p.accHover lag seit dem Entwurf in beiden Paletten und wurde nirgends
    // benutzt (data.dart:58/80, nachgesehen am 30.07.2026). Die Entscheidung
    // war also getroffen, nur nie angeschlossen.
    return _knopfAnsage(labelTxt, onTap != null, _Bedienbar(
      imFenster: _imFenster,
      onTap: onTap,
      bau: (ueber, fokus) => GestureDetector(
        onTap: onTap,
        child: ExcludeSemantics(child: Container(
          padding: padding ?? const EdgeInsets.symmetric(vertical: 13),
          alignment: Alignment.center,
          decoration: _deko(
            color: fokus ? p.wash : fuellung,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
                color: ueber || fokus
                    ? p.accHover
                    : (rahmen ?? (accent ? p.accent : p.line))),
          ),
          child: Text(gross(labelTxt),
              // Bricht eine lange Beschriftung um, bleibt sie mittig.
              textAlign: TextAlign.center,
              style: mono(size: fontSize, weight: weight, color: textColor ?? (accent ? p.ink : p.muted), spacing: fontSize * 0.12)),
        )),
      ),
    ));
  }

  /// Sagt der Vorlesefunktion, dass [knopf] ein Knopf ist, wie er heisst und
  /// ob er gerade geht.
  ///
  /// DIE EIGENEN KNOEPFE WAREN FUER DEN SCREENREADER NUR TEXT. Ein
  /// GestureDetector um einen Container meldet zwar "antippbar", aber keine
  /// Rolle: vorgelesen wurde die Beschriftung, nicht dass es ein Knopf ist,
  /// und ob er gerade gesperrt ist, sagte niemand (Erstnutzer-Bewertung vom
  /// 20.12.2026).
  ///
  /// `container` macht daraus einen eigenen Knoten, sonst verschmilzt der
  /// Knopf mit dem Text daneben. KEIN `excludeSemantics` HIER: das Antippen
  /// (vom GestureDetector) und der Fokus am Rechner (von [_Bedienbar])
  /// muessen in diesen Knoten hineinlaufen, sonst fehlt ihm die Aktion zum
  /// Antippen. Ausgeblendet wird an der Aufrufstelle nur, was UNTER dem
  /// GestureDetector liegt — die sichtbare Beschriftung steht in
  /// Grossbuchstaben da, und ein Wort in Grossbuchstaben kann je nach Stimme
  /// buchstabiert werden; ein Zeichen wie '‹' hat gar keinen brauchbaren Namen.
  Widget _knopfAnsage(String name, bool geht, Widget knopf) => Semantics(
        container: true,
        button: true,
        enabled: geht,
        label: name,
        child: knopf,
      );

  /// Ein kleiner runder Knopf. SICHTBAR 30 dp, ANTIPPBAR 48.
  ///
  /// Die beiden Masse gehoeren nicht zusammen: 30 dp sieht richtig aus, 48 dp
  /// trifft man. Wer den Knopf auf 48 aufblaest, damit er sich treffen laesst,
  /// bekommt eine Oberflaeche aus lauter Klotzen; wer ihn bei 30 laesst, wird
  /// danebengetippt — nicht von ungeschickten Leuten, sondern von allen, nur
  /// unterschiedlich oft.
  ///
  /// [name] ist das, was die Vorlesefunktion sagt. '‹' ist auf jedem
  /// Bildschirm, der es zeigt, der sichtbare Weg zurueck, und heisst deshalb
  /// ohne Angabe "Zurueck"; jedes andere Zeichen braucht einen eigenen Namen.
  Widget iconBtn(String glyph, VoidCallback onTap, {Color? color, double fontSize = 15, String? name}) =>
      _retro != null
      ? _retroIconKnopf(glyph, onTap, name)
      : _m3 != null
      // DEN WEG ZURUECK HAT SCHON DER KOPF ([_m3Kopf]).
      ? (glyph == '‹' && color == null && _m3ImInneren
          ? const SizedBox.shrink()
          : M3Symbolknopf(_M3Bausteine._m3Glyphen[glyph] ?? glyph,
              name ?? (glyph == '‹' ? t('barrierefreiheit_semantik.zurueck') : glyph), onTap,
              farbe: color))
      : _apple != null
      // NEBEN DER SEITENLEISTE STEHT DER WEG ZURUECK SCHON OBEN in der
      // Titelzone ([_appleSeitenKopf]).
      ? (glyph == '‹' && color == null && _appleImInneren
          ? const SizedBox.shrink()
          : _appleZeichenKnopf(glyph == '‹' ? 'chevron.left' : glyph,
              name ?? t('barrierefreiheit_semantik.zurueck'), onTap,
              farbe: color))
      : _knopfAnsage(name ?? (glyph == '‹' ? t('barrierefreiheit_semantik.zurueck') : glyph), true, _Bedienbar(
        imFenster: _imFenster,
        onTap: onTap,
        bau: (ueber, fokus) => Masse.trefferflaeche(
          onTap: onTap,
          child: ExcludeSemantics(child: Container(
            width: 30, height: 30, alignment: Alignment.center,
            decoration: _deko(
                color: fokus ? p.wash : null,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                    color: ueber || fokus ? p.accHover : p.line)),
            // Der Kasten waechst nicht mit, also das Zeichen nur, soweit es
            // hineinpasst: bei doppelter Schrift fehlte sonst das halbe '‹'.
            child: Text(glyph,
                textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4),
                style: TextStyle(color: ueber ? p.accHover : (color ?? p.muted), fontSize: fontSize, height: 1)),
          )),
        ),
      ));

  /// Ein Zeichen in einem Kasten fester Groesse: es waechst mit der Schrift nur, soweit es
  /// hineinpasst. Bei der groessten Systemschrift waren die Emojis im Nachrichtenmenue sonst
  /// unten abgeschnitten, und das Plus am Schreibfeld sass zu tief (AP-039).
  Widget _imKreis(Widget zeichen) =>
      MediaQuery.withClampedTextScaling(maxScaleFactor: 1.25, child: zeichen);

  Widget smallBtn(String labelTxt, VoidCallback onTap) => _retro != null
      ? RetroKnopf(gross(labelTxt), onTap, ansage: labelTxt, klein: true)
      : _m3 != null
      ? _m3KleinerKnopf(labelTxt, onTap)
      : _apple != null
      ? _appleKapsel(labelTxt, onTap, klein: true)
      : _knopfAnsage(labelTxt, true, _Bedienbar(
        imFenster: _imFenster,
        onTap: onTap,
        bau: (ueber, fokus) => Masse.trefferflaeche(
          onTap: onTap,
          child: ExcludeSemantics(child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
            decoration: _deko(
                color: fokus ? p.wash : null,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: ueber || fokus ? p.accHover : p.line)),
            child: Text(gross(labelTxt),
                style: mono(
                    size: 11,
                    weight: FontWeight.w400,
                    color: ueber ? p.accHover : p.muted,
                    spacing: 1.2)),
          )),
        ),
      ));

  /// Was ueber der Eingabezeile steht, wenn etwas schiefging.
  ///
  /// AN EINER STELLE STATT AN FUENF. Vorher hing hier nur 'zuLang'; jede neue
  /// Fehlerart haette eine weitere if-Zeile im Aufbau gebraucht, und die
  /// erste, die jemand vergisst, verschwindet spurlos. Genau so war 'zuLang'
  /// selbst einmal gesetzt und nirgends gezeigt.
  /// Der dauerhafte Hinweis der Browser-Fassung. Gleiche Farben wie die
  /// Meldung nach dem Loeschen (`wiped`) — ein Hinweis, kein Fehler.
  ///
  /// Mit [knopf] steht der Weg gleich darunter, und der ganze Kasten nimmt den
  /// Tipp: eine Warnung, die nur sagt, wo man suchen muss, hilft nicht.
  Widget webHinweis(String text, {String? knopf, VoidCallback? beiKnopf}) {
    // EIN EIGENER HALT: am Rechner ging der Knopf sonst in dem der ganzen Seite auf.
    if (knopf == null || beiKnopf == null) {
      return Semantics(container: true, child: _webKasten(text, null));
    }
    // Jetzt gelesen, wie in [keineVerbindungZeile].
    final pal = eigenesGlas ? _palDarin : null;
    return Semantics(
      container: true,
      button: true,
      label: '$text $knopf',
      excludeSemantics: true,
      onTap: beiKnopf,
      child: _Bedienbar(
        imFenster: _imFenster,
        onTap: beiKnopf,
        bau: (ueber, fokus) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: beiKnopf,
          child: pal == null
              ? _webKasten(text, knopf, hervor: ueber || fokus)
              : _mitPalette(pal, () => _webKasten(text, knopf, hervor: ueber || fokus)),
        ),
      ),
    );
  }

  Widget _webKasten(String text, String? knopf, {bool hervor = false}) => _retro != null
      ? _retroZettel(text, knopf: knopf)
      : _m3 != null
      ? _m3WebKasten(text, knopf)
      : Container(
        width: double.infinity,
        padding: _aufLeiste
            ? const EdgeInsets.symmetric(horizontal: 15, vertical: 11)
            : const EdgeInsets.all(11),
        decoration: _aufLeiste
            ? null
            : _deko(
            color: p.tint,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: p.tintLine)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(text, style: mono(size: 11.5, color: p.tintInk, height: 1.45)),
          if (knopf != null) ...[
            const SizedBox(height: 6),
            // Mit festem Leerzeichen: allein in der naechsten Zeile sagte der Pfeil nichts.
            Text('$knopf\u00A0›',
                style: mono(size: 12, weight: FontWeight.w600, color: p.tintInk, height: 1.45)
                    .copyWith(
                        decoration: hervor ? TextDecoration.underline : TextDecoration.none)),
          ],
        ]),
      );

  /// Ein Balken. Duenn, ohne Rahmen, ohne Rundung an den Enden — er soll den
  /// Blick nicht auf sich ziehen, sondern nur sagen, dass es vorangeht.
  Widget fortschrittsBalken(double anteil, {bool mitZahl = true}) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_m3 != null)
            M3Balken(anteil, farbe: p.accent, spur: _m3InBlase ? p.tintLine : null)
          else if (_retro != null)
            RetroBalken(anteil)
          else
          Container(
            width: _apple == null ? null : double.infinity,
            height: _apple == null ? 3 : 4,
            decoration: _deko(
                color: _apple == null ? p.line : p.ink.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(2)),
            child: FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: anteil.clamp(0.0, 1.0),
              child: Container(
                decoration: _deko(
                    color: p.accent, borderRadius: BorderRadius.circular(2)),
              ),
            ),
          ),
          if (mitZahl) ...[
            const SizedBox(height: 4),
            Text('${(anteil * 100).clamp(0, 100).toStringAsFixed(0)} %',
                style: mono(size: 9.5, color: p.dim)),
          ],
        ],
      );

  /// Eine Karte in den Einstellungen. Mit [onTap] ist sie eine ANTIPPBARE
  /// Zeile — und dann im Fenster auch zeigerbar, ueberfahrbar und tabbar.
  ///
  /// HIER UND NICHT AN JEDER ZEILE: 'set' hat die meisten antippbaren Zeilen der
  /// App, und die liefen alle als blanke GestureDetector um diese Karte. Ein
  /// [_Bedienbar] je Aufrufstelle waere derselbe Fehler in sechs Ausfuehrungen —
  /// die siebte Zeile haette ihn wieder. Ohne [onTap] bleibt die Karte reine
  /// Anzeige (die Fingerabdruck-Zeile), und dort gehoert kein Zeigerwechsel hin.
  ///
  /// Eine antippbare Karte sagt der Vorlesefunktion auch, dass sie ein Knopf
  /// ist; ihr Name ist der Text darin. [knopf] ist nur fuer [toggleRow]
  /// abschaltbar: die sagt "Schalter, an" und braucht keinen zweiten Knoten.
  Widget settingCard({required Widget child, VoidCallback? onTap, bool knopf = true}) {
    if (_apple != null) return _appleZeile(child, onTap, knopf: knopf);
    if (_m3 != null) return _m3Zeile(child, onTap, knopf: knopf);
    if (_retro != null) return _retroZeile(child, onTap, knopf: knopf);
    Widget karte(bool ueber, bool fokus) => Container(
          width: double.infinity,
          padding: const EdgeInsets.all(11),
          // RUECKMELDUNG OHNE LAYOUT, wie bei `outlineBtn`: nur die Fuellung
          // wechselt, kein Rahmen — ein Rahmen haette den Inhalt jeder Zeile
          // beim Ueberfahren um 1 px eingerueckt. `p.wash` liegt UEBER der
          // Flaeche und ersetzt sie nicht (er ist durchscheinend, 0x24/0x1F in
          // data.dart), sonst waere die Karte beim Ueberfahren verschwunden.
          decoration: _deko(
              color: ueber || fokus
                  ? Color.alphaBlend(p.wash, p.surf2)
                  : p.surf2,
              borderRadius: BorderRadius.circular(8)),
          child: child,
        );
    if (onTap == null) return karte(false, false);
    final bedienbar = _Bedienbar(
      imFenster: _imFenster,
      onTap: onTap,
      bau: (ueber, fokus) =>
          GestureDetector(onTap: onTap, child: karte(ueber, fokus)),
    );
    if (!knopf) return bedienbar;
    return Semantics(container: true, button: true, child: bedienbar);
  }

  /// [sub] darf leer sein: sagt der Name schon alles, steht nichts darunter, und es bleibt auch
  /// kein Loch.
  Widget settingHead(String title, String sub) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Nur auf einer Seite: in einem Fenster ginge es nicht (siehe [M3Worte]).
        if (_m3 != null && _schirmDarin != null) M3Worte(title, stil: _zeilenTitel)
        else Text(title, style: _zeilenTitel),
        if (sub.isNotEmpty) ...[
          if (_apple != null) const SizedBox(height: 2),
          Text(sub, style: _zeilenText),
        ],
      ]);

  /// Und was darunter steht.
  TextStyle get _zeilenText =>
      _m3 != null ? M3Schrift.textMittel(p.dim) : mono(size: 11, color: p.dim);

  /// Der Name einer Zeile in den Einstellungen.
  TextStyle get _zeilenTitel => _retro != null
      ? RetroSchrift.genau(15.5, farbe: p.ink, hoehe: 1.3)
      : _m3 != null
      ? M3Schrift.textGross(p.ink).copyWith(letterSpacing: .15)
      : _apple == null
      ? TextStyle(fontSize: 13.5, color: p.ink)
      : systemschrift(13, farbe: p.ink, hoehe: 1.25);

  /// Das "›" am Ende einer Zeile, die weiterfuehrt.
  Widget get _weiterPfeil => _retro != null
      ? const RetroWeiter()
      : _apple != null && eigenesGlas
      // Laeuft der Text bis an den Pfeil, kleben beide sonst aneinander.
      ? Padding(padding: const EdgeInsets.only(left: 8), child: _pfeil)
      : _pfeil;

  Widget get _pfeil => ExcludeSemantics(
      // MATERIAL ZEIGT KEINEN: dass eine Zeile weiterfuehrt, sagt dort ihre Flaeche.
      child: _retro != null
          ? const RetroZeichen('chevron.right')
          : _m3 != null
          ? const SizedBox.shrink()
          : _apple == null
          ? Text('›', style: TextStyle(fontSize: 18, color: p.dim))
          : Zeichen('chevron.right', groesse: 11, gewicht: Gewicht.halbfett, farbe: p.dim));

  Widget segmented(List<String> keys, List<String> labels, String cur, ValueChanged<String> onPick) {
    if (_apple != null) return _appleSegmente(keys, labels, cur, onPick);
    if (_retro != null) return _retroWahl(keys, labels, cur, onPick);
    if (_m3 != null) {
      return M3Knopfgruppe(
          namen: labels, wahl: keys.indexOf(cur), beiWahl: (i) => onPick(keys[i]));
    }
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: _deko(color: p.bg, borderRadius: BorderRadius.circular(8)),
      child: Row(children: [
        for (int i = 0; i < keys.length; i++)
          Expanded(
            // Welche Wahl gilt, sieht man an der Fuellung — die
            // Vorlesefunktion erfaehrt es nur ueber `selected`.
            child: Semantics(container: true, button: true, selected: cur == keys[i],
                value: _gewaehltAmMac(cur == keys[i]), child: _Bedienbar(
              imFenster: _imFenster,
              onTap: () => onPick(keys[i]),
              bau: (ueber, fokus) => GestureDetector(
                onTap: () => onPick(keys[i]),
                child: Container(
                  margin: EdgeInsets.only(right: i < keys.length - 1 ? 3 : 0),
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  alignment: Alignment.center,
                  decoration: _deko(
                      color: cur == keys[i]
                          ? p.tint
                          : (ueber || fokus ? p.wash : Colors.transparent),
                      borderRadius: BorderRadius.circular(4)),
                  // NIE MITTEN IM WORT UMBRECHEN: bei grosser Schrift stand
                  // hier "Staendi / g". Was nicht passt, wird so weit kleiner,
                  // bis es in eine Zeile passt.
                  child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(labels[i], maxLines: 1, style: mono(size: 11, weight: FontWeight.w500, color: cur == keys[i] ? p.tintInk : p.muted))),
                ),
              ),
            )),
          ),
      ]),
    );
  }

  /// Eine Zeile mit Schalter.
  ///
  /// DER ZUSTAND MUSS ANGESAGT WERDEN, und er wurde es nicht.
  ///
  /// Der Schalter ist reine Grafik: eine Farbe und eine Ausrichtung. Wer ihn
  /// sieht, weiss sofort, ob er an ist. Wer ihn vorlesen laesst, hoerte
  /// bisher nur "Neuen Nachrichten folgen. Springt zur neuesten Nachricht." —
  /// weder den Zustand noch ueberhaupt, dass es ein Schalter ist. Damit war
  /// jede Einstellung der App fuer einen blinden Nutzer unlesbar: umlegen
  /// ginge, feststellen wohin nicht.
  ///
  /// Aufgefallen am 29.07.2026 beim Durchgehen der taeglichen Ablaeufe auf
  /// dem Emulator — betroffen waren ALLE fuenf Schalter der Einstellungen.
  ///
  /// `toggled` setzt in Android die Merkmale "checkable" und "checked"; die
  /// Vorlesefunktion sagt dann von sich aus "an" oder "aus" dazu. `container`
  /// haelt den Knoten beisammen — sonst verschmilzt der Zustand mit der
  /// Nachbarzeile und haengt an beiden. `enabled` braucht das iPhone: ohne
  /// Angabe haelt es einen Schalter fuer abgeschaltet (25.12.2026).
  Widget toggleRow(String title, String sub, bool on, VoidCallback onTap) => _retro != null
      ? _retroSchalter(title, sub, on, onTap)
      : Semantics(
        toggled: on,
        enabled: true,
        container: true,
        child: settingCard(
          onTap: !_eigeneForm
              ? onTap
              : () {
                  AppleHaptik.auswahl();
                  onTap();
                },
          knopf: false,
          child: Row(children: [
            Expanded(
              child: settingHead(title, sub),
            ),
            SizedBox(width: _m3 != null ? 16 : 12),
            if (_apple != null) AppleSchalter(an: on, um: onTap)
            else if (_m3 != null) M3Schalter(an: on)
            else
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 40, height: 22, padding: const EdgeInsets.all(2),
              alignment: on ? Alignment.centerRight : Alignment.centerLeft,
              decoration: _deko(color: on ? p.tint : p.surf, borderRadius: BorderRadius.circular(99), border: Border.all(color: on ? p.accent : p.line)),
              child: Container(width: 16, height: 16, decoration: _deko(color: on ? p.accLight : p.muted, shape: BoxShape.circle)),
            ),
          ]),
        ),
      );

  // ══════════════════════════════════════════════════════════ In der Naehe

  // ---- OVERLAYS ----

  /// AM HANDY MIT GESCHLOSSENER TASTATUR den Fokus vor einem Blatt abgeben.
  /// Sonst gibt Flutter ihn beim Schliessen dem Feld zurueck, und die Tastatur
  /// springt auf, obwohl man sie gerade zugemacht hatte.
  void _tastaturBleibtZu() {
    if (!_imFenster && View.of(context).viewInsets.bottom == 0) {
      FocusManager.instance.primaryFocus?.unfocus();
    }
  }

  /// Oeffnet ein Menue: als Blatt von unten — oder, wenn mit der Maus geklickt
  /// wurde ([stelle]), als kleines Menue genau dort.
  ///
  /// EIN INHALT FUER BEIDES. Bis 2.2.0 kam auch am Rechner das Telefonblatt,
  /// quer ueber den unteren Fensterrand und weit weg vom Zeiger. Die Eintraege
  /// sind dieselben; nur wo sie stehen, haengt am Zeiger.
  ///
  /// [ueber] ist die linke obere Ecke eines Knopfes, ueber dem es aufgehen soll.
  void _zeigeMenue(WidgetBuilder inhalt, {Offset? stelle, Offset? ueber, double breite = 280}) {
    _tastaturBleibtZu();
    if (_m3 != null && (stelle ?? ueber) != null) {
      return _zeigeM3Menue((ctx) => [[inhalt(ctx)]],
          stelle: (stelle ?? ueber)!, ueber: ueber != null, breite: breite);
    }
    if (_retro != null && (stelle ?? ueber) != null) {
      return _zeigeRetroMenue(inhalt, stelle: (stelle ?? ueber)!, ueber: ueber != null, breite: breite);
    }
    // AUF DEM IPHONE GEHT ES DORT AUF, WO DER FINGER IST, wie bei Apple. Nur in "Liquid
    // Glass"; sonst bleibt es das Blatt von unten.
    if ((stelle ?? ueber) != null && (_imFenster || _apple != null && appleHand)) {
      if (_apple != null) {
        unawaited(showGeneralDialog<void>(
          context: context,
          barrierDismissible: true,
          barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
          barrierColor: Colors.transparent,
          transitionDuration: Duration(milliseconds: appleHand ? 280 : 90),
          // Auf dem iPhone blendet das Glas selbst ([GlasTafel.blende]).
          transitionBuilder: appleHand || eigenesGlas ? (_, _, _, kind) => kind : null,
          pageBuilder: (ctx, _, _) => GlasMenue(
              key: const ValueKey('maus-menue'),
              platz: _AnDerMaus((stelle ?? ueber)!,
                  ueber: ueber != null,
                  rand: appleHand ? MediaQuery.viewPaddingOf(ctx) : EdgeInsets.zero),
              // Aus der Mitte des Knopfs, oder unter dem Finger hervor.
              aus: ueber == null ? stelle : ueber + Offset(_appleKnopf / 2, 0),
              // MIT DER SCHRIFT BREITER: sonst braeche "Fotos auswählen" mitten im Wort um.
              breite: appleHand
                  ? math.min(
                      MediaQuery.sizeOf(ctx).width - 24,
                      math.max(250, breite * 1.02) *
                          (MediaQuery.textScalerOf(ctx).scale(17) / 17).clamp(1, 1.6))
                  : breite,
              child: appleHand
                  ? RolltMitRand(child: Padding(padding: const EdgeInsets.all(8), child: inhalt(ctx)))
                  : Padding(padding: const EdgeInsets.all(5), child: inhalt(ctx))),
        ));
        return;
      }
      unawaited(showGeneralDialog<void>(
        context: context,
        barrierDismissible: true,
        barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
        // Kein Abdunkeln: ein Menue ist kein Dialog.
        barrierColor: Colors.transparent,
        transitionDuration: const Duration(milliseconds: 90),
        pageBuilder: (ctx, _, _) => CustomSingleChildLayout(
          delegate: _AnDerMaus((stelle ?? ueber)!, ueber: ueber != null),
          child: Material(
            key: const ValueKey('maus-menue'),
            color: p.surf,
            elevation: 6,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: p.line)),
            child: SizedBox(width: breite, child: inhalt(ctx)),
          ),
        ),
      ));
      return;
    }
    zeigeBlatt<void>(
      context: context,
      backgroundColor: p.surf,
      // HOEHER ALS DIE VORGABE, WENN NOETIG. Ohne das darf ein Blatt nur
      // 9/16 des Bildschirms hoch sein, und das Nachrichtenmenue lief im
      // Querformat unten ueber (Widget-Test, 600 px Hoehe: 18 px zu viel).
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
      builder: inhalt,
    );
  }

  /// Schliesst das Menue und tut, was gewaehlt wurde.
  ///
  /// OHNE DASS DIE TASTATUR AUFZUCKT. War die Schreibzeile vorher dran, gibt Flutter ihr den Fokus
  /// zurueck, sobald das Menue weg ist. Oeffnet der Punkt eine Frage ("Diese Nachricht löschen?"),
  /// fuhr die Tastatur dafuer eine Zehntelsekunde halb hoch und wieder weg (Aufnahme mit 120 Bildern
  /// je Sekunde, 25.12.2026). Deshalb bekommt sie ihn erst, wenn nichts darueberliegt.
  void _menueZu(BuildContext ctx, VoidCallback tun) {
    final feld = _entwurfFokus;
    final warten = !_imFenster && _homeFokus(feld);
    if (warten) feld.canRequestFocus = false;
    Navigator.pop(ctx);
    tun();
    if (!warten) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      feld.canRequestFocus = true;
      if (_homeObenauf && _schreibzeileDa) feld.requestFocus();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// Ob [feld] dran ist, sobald die Seite wieder oben liegt.
  bool _homeFokus(FocusNode feld) => feld.enclosingScope?.focusedChild == feld;

  /// Eine Zeile in einem Menue. [tun] null: abgeschaltet, grau und ohne Wirkung; [grund] sagt
  /// dann darunter, warum. [zeichen] steht davor, in jedem Thema.
  Widget _menueZeile(BuildContext ctx, String text, VoidCallback? tun,
      {String? zeichen, bool warnend = false, String? grund}) {
    void los() => _menueZu(ctx, tun!);

    if (_apple != null) {
      return _appleMenueZeile(text, tun == null ? null : los, zeichen, warnend, grund: grund);
    }
    if (_m3 != null) {
      return _m3MenueZeile(ctx, text, tun == null ? null : los, zeichen, warnend, grund: grund);
    }
    if (_retro != null) return _retroMenueZeile(text, tun == null ? null : los, zeichen, warnend, grund);
    final farbe = tun == null ? p.dim : warnend ? p.tintInk : p.ink;
    return InkWell(
      onTap: tun == null ? null : los,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
        child: Row(children: [
          if (zeichen != null) ...[
            ExcludeSemantics(
                child: SizedBox(
                    width: 22,
                    child: Center(
                        child: Zeichen(zeichen,
                            groesse: 17,
                            farbe: tun == null ? p.dim : warnend ? p.tintInk : p.accLight)))),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(text, style: mono(size: 13.5, color: farbe)),
              if (grund != null) Text(grund, style: mono(size: 11, color: p.dim, height: 1.4)),
            ]),
          ),
        ]),
      ),
    );
  }

  /// Verdunkelt alles dahinter und zeigt [child] darauf.
  ///
  /// HOECHSTENS SO BREIT WIE EINE FENSTERSPALTE. Am Rechner gingen die Blaetter
  /// sonst ueber das ganze Fenster: 1900 Pixel lange Zeilen und ein Knopf von
  /// Rand zu Rand. Am hochkant gehaltenen Telefon aendert sich nichts.
  ///
  /// WAS VERDECKT IST, WIRD NICHT MEHR VORGELESEN. Diese Blaetter sind keine
  /// eigene Seite im Navigator, sondern liegen nur obenauf. Bis 22.12.2026
  /// ging TalkBack deshalb erst durch den ganzen verdeckten Chat, und bei
  /// "Alles löschen?" hoerte man die Warnung gar nicht (Nachttest t12, Fund 1).
  /// `BlockSemantics` nimmt alles davor Gezeichnete heraus, und der Bereich
  /// (`scopesRoute`) sagt [titel] an und holt die Vorlesefunktion hinein, wie
  /// bei einem Dialog von Flutter.
  ///
  /// Das Danebentippen steht nicht im Vorlesebaum: es waere ein namenloser
  /// Halt ueber den ganzen Bildschirm. Jedes Blatt hat unten seinen Knopf, und
  /// die Zurueck-Geste schliesst es auch.
  ///
  /// [bogen]: auf dem iPhone in "Liquid Glass" ueber die ganze Hoehe, [child] ist dann ein
  /// [HandBogen].
  Widget scrim(Widget child, {required String titel, Alignment align = Alignment.bottomCenter, VoidCallback? onTapOutside, bool bogen = false}) {
    if (_apple != null && appleHand) {
      return Positioned.fill(
        child: BlockSemantics(
          child: Semantics(
            scopesRoute: true,
            namesRoute: true,
            explicitChildNodes: true,
            label: titel,
            child: HandUeberlager(
                grund: p.scrim,
                mitte: align == Alignment.center,
                bogen: bogen,
                zu: onTapOutside,
                child: child),
          ),
        ),
      );
    }
    if (_apple != null) {
      return Positioned.fill(
        child: BlockSemantics(
          child: Semantics(
            scopesRoute: true,
            namesRoute: true,
            explicitChildNodes: true,
            label: titel,
            child: eigenesGlas
                ? GlasUeberlager(
                    grund: p.scrim,
                    zu: onTapOutside,
                    child: GlasBlatt(
                        child: Center(
                            child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 480), child: child))))
                : _Einblenden(
              child: Stack(fit: StackFit.expand, children: [
                GestureDetector(
                    excludeFromSemantics: true,
                    onTap: onTapOutside,
                    child: ColoredBox(color: p.scrim)),
                GlasBlatt(
                  child: Center(
                      child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 480), child: child)),
                ),
              ]),
            ),
          ),
        ),
      );
    }
    return Positioned.fill(
      child: BlockSemantics(
        child: Semantics(
          scopesRoute: true,
          namesRoute: true,
          explicitChildNodes: true,
          label: titel,
          // ES FAEHRT EIN WIE JEDES ANDERE BLATT. Bis 25.12.2026 stand es in einem Bild da,
          // waehrend die aus [zeigeBlatt] von unten kommen.
          child: _BlattAuftritt(
            vonUnten: align == Alignment.bottomCenter,
            bau: (da, rutsch) => GestureDetector(
              excludeFromSemantics: true,
              onTap: onTapOutside,
              child: Container(
                color: p.scrim.withValues(alpha: p.scrim.a * da),
                alignment: align,
                child: GestureDetector(
                    excludeFromSemantics: true,
                    onTap: () {},
                    child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: _m3 != null ? 640 : _fensterspalte),
                        child: rutsch(_retro != null ? _retroUeberlager(titel, onTapOutside, child) : child))),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Ein Blatt, das von unten hereinkommt.
  ///
  /// SCROLLBAR UND IN DER HOEHE BEGRENZT, seit dem 25.07.2026: die Anleitung
  /// zum Anstoss-Verteiler ist laenger als der Bildschirm. Vorher lief sie
  /// unten heraus — der Schliessen-Knopf lag ausserhalb, und weil die Karte
  /// den ganzen Bildschirm fuellte, gab es auch daneben nichts mehr zum
  /// Antippen. Das Blatt liess sich schlicht nicht mehr schliessen.
  ///
  /// 85 Prozent, damit oben ein Streifen frei bleibt: dort tippt man hin, um
  /// abzubrechen, und ohne ihn faende man diesen Weg nicht.
  Widget sheetCard({required List<Widget> children}) => _apple != null && appleHand
      ? SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                // Den Griff bringt das Blatt selbst mit ([zeigeBlatt]).
                children: [for (final k in children) if (!_istGriff(k)) k]),
          ),
        )
      : _apple != null
      ? Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: GlasTafel(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  // Der Griff zum Herunterziehen gehoert ans Telefon.
                  children: [for (final k in children) if (!_istGriff(k)) k]),
            ),
          ),
        )
      : _m3 != null
      ? _m3Blatt(children)
      : _retro != null
      ? _retroBlatt(children)
      : ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: Container(
          width: double.infinity,
          decoration: _deko(color: p.surf, borderRadius: const BorderRadius.vertical(top: Radius.circular(14)), border: Border.all(color: p.line)),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
                22, 22, 22, 22 + MediaQuery.of(context).padding.bottom),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: children),
          ),
        ),
      );

  static bool _istGriff(Widget w) =>
      w is Center && w.child is Container && (w.child! as Container).constraints?.maxHeight == 3;

  /// Entsorgt Eingabefelder eines Dialogs ERST NACH seiner Schliess-Animation.
  ///
  /// `showDialog` kehrt zurueck, sobald `pop` gerufen ist — der Dialog
  /// zeichnet sich danach aber noch einmal, waehrend er ausblendet, und
  /// greift dabei auf seine Felder zu. Sofort entsorgt, warf das "A
  /// TextEditingController was used after being disposed" (Widget-Test
  /// 25.09.2026). Die Ausblendung eines Dialogs dauert 150 ms; eine halbe
  /// Sekunde laesst reichlich Luft.
  void _entsorgeNachDemSchliessen(List<ChangeNotifier> felder) {
    Future<void>.delayed(const Duration(milliseconds: 500), () {
      for (final f in felder) {
        f.dispose();
      }
    });
  }

  Widget kvRow(String k, String v, {bool mono2 = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        // Name und Wert sind EIN Halt.
        child: Semantics(container: true, child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Flexible(child: Text(k, style: mono(size: 12, color: p.muted))),
          const SizedBox(width: 16),
          // Bricht um, statt bei grosser Schrift rechts hinauszulaufen.
          Flexible(child: Text(v, textAlign: TextAlign.end, style: mono2 ? _alsKennung(doto(size: 12, weight: FontWeight.w600, color: p.ink, spacing: 0.8)) : TextStyle(fontSize: _pt(12), color: p.ink))),
        ])),
      );

  /// Ein Textfeld im Stil der App, fuer Geheimnisse — mit Auge zum Anzeigen
  /// (oberflaeche/geheim_feld.dart).
  Widget _geheimFeld(TextEditingController ctl, String hinweis,
      {Key? feldKey,
      bool aktiv = true,
      bool nurZahlen = false,
      FocusNode? fokus,
      TextInputAction? weiter,
      double? luftUnten,
      VoidCallback? beiFertig,
      VoidCallback? beiAenderung}) {
    final feld = _nacktesGeheimFeld(ctl, hinweis,
        feldKey: feldKey,
        aktiv: aktiv,
        nurZahlen: nurZahlen,
        rahmenlos: true,
        fokus: fokus,
        weiter: weiter,
        luftUnten: luftUnten,
        beiFertig: beiFertig,
        beiAenderung: beiAenderung);
    if (_apple != null) {
      return _appleFeldkasten(
          child: Padding(padding: EdgeInsets.only(left: mass(12, 14)), child: feld));
    }
    // MATERIAL HAT SEINEN KASTEN SCHON im Feld selbst (m3_stil.dart).
    if (_m3 != null) {
      return _nacktesGeheimFeld(ctl, hinweis,
          feldKey: feldKey, aktiv: aktiv, nurZahlen: nurZahlen, fokus: fokus, weiter: weiter,
          luftUnten: luftUnten, beiFertig: beiFertig, beiAenderung: beiAenderung);
    }
    return Container(
      decoration: _deko(
          color: p.surf2,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: p.line)),
      padding: const EdgeInsets.only(left: 12),
      child: feld,
    );
  }

  /// Dasselbe ohne den Kasten darum — fuer Dialoge.
  Widget _nacktesGeheimFeld(TextEditingController ctl, String hinweis,
          {Key? feldKey,
          bool aktiv = true,
          bool nurZahlen = false,
          bool autofokus = false,
          bool rahmenlos = false,
          FocusNode? fokus,
          TextInputAction? weiter,
          double? luftUnten,
          VoidCallback? beiFertig,
          VoidCallback? beiAenderung}) =>
      GeheimFeld(
        feldKey: feldKey,
        controller: ctl,
        hinweis: hinweis,
        schrift: mono(size: 14, color: p.ink, spacing: 1),
        hinweisSchrift: mono(size: 13, color: p.dim),
        augeFarbe: p.muted,
        zeigenText: t('n_sperre.zeigen'),
        verbergenText: t('n_sperre.verbergen'),
        aktiv: aktiv,
        nurZahlen: nurZahlen,
        autofokus: autofokus,
        rahmenlos: rahmenlos,
        fokus: fokus,
        weiter: weiter,
        luftUnten: luftUnten,
        beiFertig: beiFertig,
        beiAenderung: beiAenderung,
      );

  /// Die Bausteine fuer die Oberflaeche der Geraeteabmeldung
  /// (geraete_seite.dart).
  GeraeteStil get _geraeteStil => GeraeteStil(
        p: p,
        t: t,
        text: (g, f, {fett = false}) => mono(
            size: g, color: f, weight: fett ? FontWeight.w600 : FontWeight.w400),
        titel: (g, f) => doto(size: g, color: f, weight: FontWeight.w700),
        hinweis: (s, {warnend = true}) => _hinweisKasten(s, warnend: warnend),
        frischBestaetigt: () => frischBestaetigt(),
        mehrDazu: _mehrDazuImFenster,
      );

  /// Ein Kasten fuer etwas, das der Nutzer wissen muss.
  ///
  /// ZWEI BEDEUTUNGEN, ZWEI AUSSEHEN. Bis zum 25.07.2026 sah beides gleich
  /// aus: "dein Fingerabdruck wurde nicht erkannt" und "so richtest du ntfy
  /// ein" hatten dieselbe Farbe. Wer eine Oberflaeche schnell ueberfliegt —
  /// und das tut jeder — liest Farbe vor Text. Zwei Dinge in derselben Farbe
  /// sind fuer ihn dasselbe Ding.
  ///
  /// Der Akzent bleibt dem vorbehalten, was schiefging oder Aufmerksamkeit
  /// braucht. Ruhige Hinweise bekommen die gewoehnliche Umrandung — sie
  /// stehen da, ohne zu rufen.
  /// Wird vorgelesen, sobald es erscheint: ein Fehlersatz, nach dem niemand sucht.
  Widget _angesagt(Widget kind) =>
      Semantics(container: true, liveRegion: true, child: kind);

  Widget _hinweisKasten(String text, {bool warnend = true}) => _retro != null
      ? _retroZettel(text, warnend: warnend)
      : _apple != null
      ? _appleHinweis(text, warnend: warnend)
      : _m3 != null
      ? _m3Hinweis(text, warnend: warnend)
      : Container(
        width: double.infinity,
        padding: const EdgeInsets.all(Masse.innen),
        decoration: _deko(
            color: warnend ? p.tint : p.surf2,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: warnend ? p.tintLine : p.line)),
        child: Text(text,
            style: mono(
                size: 11.5,
                color: warnend ? p.tintInk : p.muted,
                height: 1.5)),
      );

  /// Eine nummerierte Zeile in einer Anleitung.
  Widget _schritt(int nummer, String titel, String text,
      {List<Widget> knoepfe = const []}) {
    if (_m3 != null) return _m3Schritt(nummer, titel, text, knoepfe);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: _deko(
              color: p.tint,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: p.tintLine)),
          child: Text('$nummer',
              style: mono(size: 10.5, weight: FontWeight.w600, color: p.tintInk)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(titel, style: _zeilenTitel),
            const SizedBox(height: 3),
            Text(text, style: mono(size: 11.5, color: p.muted, height: 1.5)),
            if (knoepfe.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, children: knoepfe),
            ],
          ]),
        ),
      ]),
    );
  }

  /// Ein kleiner Knopf innerhalb einer Anleitung.
  Widget _kleinerKnopf(String text, VoidCallback tun) => _retro != null
      ? RetroKnopf(gross(text), tun, ansage: text, klein: true)
      : _m3 != null
      ? _m3KleinerKnopf(text, tun)
      : _apple != null
      ? _appleKapsel(text, tun, klein: true)
      : _knopfAnsage(text, true, Masse.trefferflaeche(
        onTap: tun,
        child: ExcludeSemantics(child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: _deko(
              color: p.surf,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: p.line)),
          child: Text(gross(text),
              style: mono(
                  size: 10,
                  weight: FontWeight.w500,
                  color: p.accLight,
                  spacing: 1.1)),
        )),
      ));

  Future<void> _oeffneLink(String url) async {
    final ziel = Uri.parse(url);
    if (ziel.host == Uri.parse(webseiteUrl).host) {
      if (!await Webseite.oeffne(ziel)) _hinweis(t('einstieg.seiteFehlt'));
      return;
    }
    try {
      await launchUrl(ziel, mode: LaunchMode.externalApplication);
    } catch (e) {
      if (mounted) setState(() => lockFehler = '$e');
    }
  }
}

/// Laesst ein Blatt einmal einfahren: der Schleier wird dichter, das Blatt kommt von unten, eins
/// in der Mitte wird sichtbar. [bau] bekommt, wie weit es ist, und womit es sein Blatt umgibt.
class _BlattAuftritt extends StatelessWidget {
  const _BlattAuftritt({required this.vonUnten, required this.bau});

  final bool vonUnten;
  final Widget Function(double da, Widget Function(Widget) rutsch) bau;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: Bewegung.aus(context) ? 1 : 0, end: 1),
        duration: Bewegung.wechsel,
        curve: Curves.easeOutCubic,
        builder: (_, da, _) => bau(
            da,
            (kind) => vonUnten
                ? FractionalTranslation(translation: Offset(0, 1 - da), child: kind)
                : Opacity(opacity: da, child: kind)),
      );
}
