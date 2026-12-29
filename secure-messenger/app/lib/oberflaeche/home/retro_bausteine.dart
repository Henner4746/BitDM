// retro_bausteine.dart: das Thema "Retro": was aus den Bausteinen der App wird.
//
// Teil von home.dart (part). Die Bausteine in bausteine.dart fragen [_retro] und geben hierher ab.
//
// WO ES HIER NICHTS EIGENES GIBT, LAEUFT DER WEG DER ALTEN THEMEN, nicht der von "Liquid Glass" und
// "Material": [_M3Bausteine._eigeneForm] ist hier falsch. Ein Bildschirm, den niemand eigens fuer
// Retro gebaut hat, steht deshalb trotzdem richtig da: seine Kaesten kommen aus [_Bausteine._deko],
// und die gibt hier Kanten statt Rundungen.
part of '../home.dart';

extension _RetroBausteine on _HomeState {
  /// Die Farben, wenn gerade "Retro" gilt, sonst null.
  ///
  /// DIE DRITTE WEICHE, gebaut wie [_Thema._apple] und [_Thema._m3] und nie zugleich mit ihnen.
  RetroFarben? get _retro => _schriftThema.retro;

  /// Der Kasten zu [_Bausteine._deko]. Die Farbe sagt, was es ist: [Pal.surf2] ein Feld zum
  /// Hineinschreiben, [Pal.tint] ein Zettel, alles andere kommt heraus.
  BoxDecoration _retroDeko(RetroFarben f,
      {Color? color, BoxBorder? border, BoxShape shape = BoxShape.rectangle}) {
    final rahmen = border is Border && border.isUniform && border.top.style != BorderStyle.none;
    // Ein Kaestchen mit einer ID, einem Wort oder einer Pruefnummer.
    if (!rahmen && border == null && shape == BoxShape.rectangle && color == p.surf2) {
      return RetroKasten(f, RetroArt.fach, color: color);
    }
    if (shape == BoxShape.circle || !rahmen) {
      return BoxDecoration(color: color, border: border, shape: shape);
    }
    final fokus = color == p.wash;
    if (color == null || fokus || color.a == 0) {
      return RetroKasten(f, fokus ? RetroArt.haupt : RetroArt.erhaben, color: f.flaeche, border: border);
    }
    final art = color == p.surf2
        ? RetroArt.versenkt
        : color == p.tint
            ? RetroArt.zettel
            : RetroArt.erhaben;
    return RetroKasten(f, art, color: color, border: border);
  }

  /// [_Bausteine.h2]. AUF EINER SEITE STEHT DER TITEL SCHON IN DER LEISTE des Fensters.
  Widget _retroTitel(String s, double size, double neben) {
    if (_schirmDarin != null) return _ausserhalb(const SizedBox.shrink());
    final platz = math.max(80.0, MediaQuery.sizeOf(context).width - 60 - neben);
    var g = size >= 26 ? 24.0 : 19.0;
    final b = s.split(RegExp(r'[\s-]+')).map((w) => _retroBreite(gross(w), g)).reduce(math.max);
    if (b > platz) g = (g * platz / b).floorToDouble();
    return Semantics(
        container: true,
        header: true,
        child: Text(gross(s),
            semanticsLabel: s, style: RetroSchrift.genau(g, fett: true, farbe: p.ink, hoehe: 1.2)));
  }

  /// Wie breit [s] fett in der Groesse [g] steht.
  double _retroBreite(String s, double g) {
    final m = TextPainter(
        text: TextSpan(text: s, style: RetroSchrift.genau(g, fett: true)),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1)
      ..layout();
    final breit = m.width;
    m.dispose();
    return breit;
  }

  /// [_Bausteine.outlineBtn].
  Widget _retroKnopfWie(String text, VoidCallback? tun, {required bool accent, EdgeInsets? padding, Color? fuellung}) {
    final hoch = (padding?.vertical ?? 26) >= 24;
    // IN DEN EINSTELLUNGEN STEHT IN JEDER ZWEITEN ZEILE EINER: dort ist keiner der wichtigste.
    final reihe = _appleImInneren && istEinstellung(screen) && enroll == null && !panic;
    final haupt = fuellung != null || accent && !reihe;
    return RetroKnopf(gross(text), tun,
        ansage: text, haupt: haupt, klein: !hoch, breit: hoch || !reihe, warnend: panic && haupt);
  }

  Widget _retroIconKnopf(String glyph, VoidCallback tun, String? name) {
    // DEN WEG ZURUECK HAT AUF EINER SEITE SCHON DIE TITELLEISTE.
    if (glyph == '‹' && _schirmDarin != null) return const SizedBox.shrink();
    return RetroBildknopf(
        const {'×': 'xmark', '+': 'plus', '−': 'minus', '‹': 'chevron.left', '›': 'chevron.right'}[glyph] ?? glyph,
        name ?? (glyph == '‹' ? t('barrierefreiheit_semantik.zurueck') : glyph),
        tun);
  }

  /// [_Bausteine.settingCard]: eine flache Zeile auf der Flaeche. Druecken druecken sie ein.
  Widget _retroZeile(Widget kind, VoidCallback? onTap, {bool knopf = true}) {
    if (onTap == null) {
      return Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          alignment: AlignmentDirectional.centerStart,
          child: kind);
    }
    final zeile = RetroTaste(
      onTap: onTap,
      bau: (druck, fokus) => RetroGedrueckt(
        an: druck,
        child: RetroFokus(
          an: fokus,
          innen: 3,
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            alignment: AlignmentDirectional.centerStart,
            decoration: druck ? RetroKasten(_retroFest, RetroArt.fach, color: _retroFest.flaecheHell) : null,
            child: kind,
          ),
        ),
      ),
    );
    return knopf ? Semantics(container: true, button: true, child: zeile) : zeile;
  }

  /// Fuer das, was erst spaeter baut: da kann das Thema schon ein anderes sein.
  RetroFarben get _retroFest => _retro ?? RetroStil.fest(context);

  /// [_Bausteine.toggleRow]: das Kaestchen steht links vor der Zeile.
  Widget _retroSchalter(String titel, String unter, bool an, VoidCallback um) => Semantics(
        toggled: an,
        enabled: true,
        container: true,
        child: _retroZeile(
          Row(children: [
            RetroKaestchen(an: an),
            const SizedBox(width: 12),
            Expanded(child: settingHead(titel, unter)),
          ]),
          um,
          knopf: false,
        ),
      );

  /// [_Bausteine.segmented]: Tasten nebeneinander, die gewaehlte bleibt eingedrueckt. PASST EIN WORT
  /// NICHT DARAUF, stehen sie als Punkte untereinander, statt winzig zu werden.
  Widget _retroWahl(List<String> keys, List<String> labels, String cur, ValueChanged<String> beiWahl) {
    final f = _retro!;
    final je = (math.min(MediaQuery.sizeOf(context).width, 560) - 62) / keys.length - 12;
    if (labels.any((l) => _retroBreite(l, 14) * .85 > je)) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, k) in keys.indexed)
          Semantics(
            container: true,
            button: true,
            selected: cur == k,
            value: _gewaehltAmMac(cur == k),
            child: RetroTaste(
              onTap: () => beiWahl(k),
              bau: (_, fokus) => RetroFokus(
                an: fokus,
                innen: 2,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Row(children: [
                    RetroKaestchen(an: cur == k, rund: true),
                    const SizedBox(width: 12),
                    Expanded(child: Text(labels[i], style: RetroSchrift.genau(14.5, farbe: f.tinte, hoehe: 1.3))),
                  ]),
                ),
              ),
            ),
          ),
      ]);
    }
    return Row(children: [
      for (final (i, k) in keys.indexed)
        Expanded(
          child: Semantics(
            container: true,
            button: true,
            selected: cur == k,
            value: _gewaehltAmMac(cur == k),
            child: RetroTaste(
              onTap: () => beiWahl(k),
              bau: (druck, fokus) => RetroFokus(
                an: fokus,
                innen: 5,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: EdgeInsets.fromLTRB(
                      cur == k || druck ? 7 : 5, cur == k || druck ? 3 : 1, 5, cur == k || druck ? 1 : 3),
                  alignment: Alignment.center,
                  decoration: cur == k || druck
                      ? RetroKasten(f, RetroArt.versenkt, color: f.flaecheHell)
                      : RetroKasten(f, RetroArt.erhaben, color: f.flaeche),
                  child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(labels[i],
                          maxLines: 1,
                          style: RetroSchrift.genau(14, fett: cur == k, farbe: f.tinte, hoehe: 1.2))),
                ),
              ),
            ),
          ),
        ),
    ]);
  }

  /// Ein Zettel: ruhig mit einem i, sonst mit dem Warndreieck. [knopf] steht als Verweis darunter.
  Widget _retroZettel(String text, {bool warnend = false, String? knopf}) {
    final f = _retro!;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(11, 10, 12, 10),
      decoration: RetroKasten(f, RetroArt.zettel, color: f.zettel),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        RetroZeichen(warnend ? 'exclamationmark.triangle.fill' : 'info.circle', groesse: 24),
        const SizedBox(width: 11),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(text, style: RetroSchrift.genau(14, farbe: f.zettelTinte, hoehe: 1.4)),
            if (knopf != null) ...[
              const SizedBox(height: 6),
              Text(knopf,
                  style: RetroSchrift.genau(14.5, fett: true, farbe: f.akzent, hoehe: 1.4)
                      .copyWith(decoration: TextDecoration.underline, decorationColor: f.akzent)),
            ],
          ]),
        ),
      ]),
    );
  }

  Widget _retroMarke(String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        decoration: RetroKasten(_retro!, RetroArt.fach),
        child: Text(gross(text), style: RetroSchrift.genau(11, fett: true, farbe: p.muted, hoehe: 1.2)),
      );

  Widget _retroZahl(int zahl, {bool aufWahl = false}) {
    final f = _retro!;
    return Container(
      key: const ValueKey('ungelesen-zahl'),
      constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      color: aufWahl ? f.aufWahl : f.wahl,
      child: Text(zahl > 99 ? '99+' : '$zahl',
          textAlign: TextAlign.center,
          textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4),
          style: RetroSchrift.genau(12.5, fett: true, farbe: aufWahl ? f.wahl : f.aufWahl, hoehe: 1.2)),
    );
  }

  /// Der Entwurf sagt schon, was zusammengehoert (siehe [_AppleBausteine._gruppiert]): hier werden
  /// daraus Gruppenrahmen, und die Ueberschrift steht auf der Linie.
  List<Widget> _retroGruppiert(List<Widget> kinder) {
    final aus = <Widget>[];
    var gruppe = <Widget>[];
    _RetroUeberschrift? kopf;
    void schliesse() {
      final zeilen = gruppe, titel = kopf;
      gruppe = [];
      kopf = null;
      if (zeilen.isEmpty) {
        if (titel != null) aus.add(titel);
        return;
      }
      aus.add(RetroGruppe(
        key: ValueKey(('retro-gruppe', zeilen.first.key ?? aus.length)),
        titel: titel?.text,
        ansage: titel?.ansage,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (i, z) in zeilen.indexed) ...[
            if (i > 0) const RetroRille(rand: EdgeInsets.symmetric(horizontal: 8)),
            z,
          ],
        ]),
      ));
    }

    for (final k in kinder) {
      switch (k) {
        case SizedBox(height: final h?, child: null):
          if (h <= 6) continue;
          schliesse();
          aus.add(SizedBox(height: math.min(h, 14)));
        case _Ausserhalb(child: SizedBox(width: 0)):
          // Der Titel, der in der Leiste steht.
          schliesse();
        case _Ausserhalb():
          schliesse();
          aus.add(k);
        case _RetroUeberschrift():
          schliesse();
          kopf = k;
        default:
          gruppe.add(k);
      }
    }
    schliesse();
    return aus;
  }

  // ---- Fenster ueber der Seite ----

  /// Was [_Bausteine.scrim] zeigt: ein Fenster mit seinem Namen und dem Kreuz.
  Widget _retroUeberlager(String titel, VoidCallback? zu, Widget kind) => Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 24, 4, 4),
          child: RetroFenster(
            fuellt: false,
            leiste: RetroTitelleiste(titel: titel, zeilen: 3, rechts: [
              if (zu != null) RetroBildknopf('xmark', t('close'), zu, groesse: 28, imTabweg: false),
            ]),
            child: kind,
          ),
        ),
      );

  /// [_Bausteine.sheetCard] darin.
  Widget _retroBlatt(List<Widget> kinder) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .78),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).padding.bottom),
          child: SizedBox(
            width: double.infinity,
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [for (final k in kinder) if (!_Bausteine._istGriff(k)) k]),
          ),
        ),
      );

  /// Ein Menue am Zeiger. ES STEHT SOFORT DA.
  void _zeigeRetroMenue(WidgetBuilder inhalt, {required Offset stelle, required bool ueber, required double breite}) {
    final f = _retro!;
    unawaited(showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.transparent,
      transitionDuration: Duration.zero,
      pageBuilder: (ctx, _, _) => CustomSingleChildLayout(
        delegate: _AnDerMaus(stelle, ueber: ueber, rand: MediaQuery.viewPaddingOf(ctx)),
        child: Material(
          key: const ValueKey('maus-menue'),
          color: f.flaeche,
          shape: RetroForm(f),
          child: Padding(
              padding: const EdgeInsets.all(3), child: SizedBox(width: breite, child: inhalt(ctx))),
        ),
      ),
    ));
  }

  Widget _retroMenueZeile(String text, VoidCallback? los, String? zeichen, bool warnend, String? grund) =>
      RetroMenueZeile(text, los,
          // DIE MASKE STEHT FUER PRIVATES. Wer jemanden blockiert, bekommt ein Schild.
          zeichen: zeichen == 'hand.raised' ? 'sperren' : zeichen, warnend: warnend, grund: grund);
}

/// Eine Ueberschrift ueber Zeilen: fett, und eine Rille bis zum Rand. Vor einer Gruppe steht sie auf
/// deren Rahmen ([_RetroBausteine._retroGruppiert]).
class _RetroUeberschrift extends StatelessWidget {
  const _RetroUeberschrift(this.text, this.ansage);
  final String text, ansage;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: LayoutBuilder(
          builder: (_, platz) => Row(children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: platz.maxWidth * .85),
              child: Semantics(
                container: true,
                header: true,
                child: Text(text,
                    semanticsLabel: ansage,
                    style: RetroSchrift.genau(14, fett: true, farbe: RetroStil.fest(context).tinte)),
              ),
            ),
            const SizedBox(width: 8),
            const Expanded(child: RetroRille()),
          ]),
        ),
      );
}
