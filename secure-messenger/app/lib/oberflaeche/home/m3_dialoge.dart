// m3_dialoge.dart — das Thema "Material": Fenster mit Eingabefeldern, Teilen, Fotos und
// Verteilerlisten.
//
// Teil von home.dart (part). NUR DAS AUSSEHEN: Ablauf und Rueckfragen stehen in eingabe_dialog.dart,
// teilen.dart, fotos.dart und verteiler.dart.
part of '../home.dart';

extension _M3Dialoge on _HomeState {
  /// Ein Fenster mit Feldern ([_EingabeDialog._zeigeEingabe]).
  ///
  /// EIN FELD IST EINE RUECKFRAGE, EINE LISTE ODER EIN FORMULAR EINE GANZE SEITE ([voll]): in einem
  /// kleinen Kasten blieb von fuenfzig Kontakten nur ein Schlitz. Auf Tablets ist beides ein
  /// Fenster in der Mitte, so sagt es Google (full-screen dialog).
  Widget _m3Eingabe(
    BuildContext ctx, {
    required bool voll,
    required String titel,
    required List<Widget> inhalt,
    required String tun,
    required Key tunKey,
    required VoidCallback? los,
    required ({Key key, String text, void Function(BuildContext ctx) tu})? ausserdem,
    required String? fehler,
    required String? stand,
  }) {
    final f = _m3!, s = f.s, mq = MediaQuery.of(ctx);
    final eng = mq.size.height - mq.viewInsets.bottom < 480;
    final ganz = voll && mq.size.width < 600;
    final fehlerZeile = fehler == null
        ? null
        : Padding(
            key: const ValueKey('eingabe-fehler'),
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Semantics(container: true, child: _eingabeFehler(fehler))),
          );
    final standZeile = stand == null
        ? null
        : Semantics(
            container: true,
            child: Text(stand,
                key: const ValueKey('eingabe-stand'), style: M3Schrift.textMittel(s.onSurfaceVariant)));
    Widget knopf(String text, VoidCallback? los, {Key? key, M3Art art = M3Art.text}) =>
        M3Knopf(text, los, key: key, art: art);

    if (ganz) {
      return Dialog.fullscreen(
        key: const ValueKey('eingabe-dialog'),
        backgroundColor: f.grund,
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 64),
                child: Row(children: [
                  const SizedBox(width: 4),
                  // Fragt nach, sobald etwas dasteht. NICHT, WAEHREND ES HINAUSGEHT: da geht nichts
                  // verloren, und unter der Frage bliebe das Formular danach stehen.
                  M3Symbolknopf('xmark', t('cancel'),
                      () => los == null ? Navigator.pop(ctx) : unawaited(Navigator.maybePop(ctx)),
                      key: const ValueKey('eingabe-zu'), farbe: s.onSurface),
                  const Spacer(),
                  knopf(tun, los, key: tunKey, art: M3Art.gefuellt),
                  const SizedBox(width: 12),
                ]),
              ),
              ?fehlerZeile,
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    // DER TITEL STEHT UNTER DEM KOPF und rollt mit: neben dem Knopf war bei grosser
                    // Schrift von "Zahlung anfordern" nur "Zahlung a…" zu lesen.
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 8, 8, 20),
                      child: Semantics(
                        namesRoute: true,
                        container: true,
                        header: true,
                        child: M3Worte(titel, stil: M3Schrift.kopfMittel(s.onSurface)),
                      ),
                    ),
                    ...inhalt,
                    if (ausserdem != null) ...[
                      const SizedBox(height: 16),
                      M3Knopf(ausserdem.text, () => ausserdem.tu(ctx),
                          key: ausserdem.key, art: M3Art.getoent, warnend: true, breit: true),
                    ],
                  ]),
                ),
              ),
              // BLEIBT STEHEN, auch wenn die Liste darueber rollt.
              if (standZeile != null)
                Container(
                    color: s.surfaceContainer,
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
                    child: standZeile),
            ]),
          ),
        ),
      );
    }
    return Dialog(
      key: const ValueKey('eingabe-dialog'),
      insetPadding: EdgeInsets.symmetric(
          horizontal: mq.size.width < 480 || eng ? 16 : 40, vertical: eng ? 4 : 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: voll ? 560 : 440),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(24, eng ? 12 : 24, 24, 4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Semantics(
                  namesRoute: true,
                  container: true,
                  child: M3Worte(titel, stil: M3Schrift.kopfKlein(s.onSurface)),
                ),
                const SizedBox(height: 16),
                ...inhalt,
              ]),
            ),
          ),
          if (standZeile != null)
            Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                child: Align(alignment: AlignmentDirectional.centerStart, child: standZeile)),
          ?fehlerZeile,
          Padding(
            padding: EdgeInsets.fromLTRB(16, eng ? 0 : 8, 16, eng ? 4 : 16),
            child: Row(children: [
              Expanded(
                child: OverflowBar(
                    alignment: MainAxisAlignment.end,
                    overflowAlignment: OverflowBarAlignment.end,
                    spacing: 8,
                    children: [
                      if (ausserdem != null)
                        M3Knopf(ausserdem.text, () => ausserdem.tu(ctx),
                            key: ausserdem.key, art: M3Art.text, warnend: true),
                      knopf(t('cancel'), () => Navigator.pop(ctx)),
                      knopf(tun, los, key: tunKey),
                    ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  /// Googles Wahlchip, eins aus wenigen: Netz, Waehrung, Gebuehr. FLUTTERS EIGENER, in Googles Farben.
  Widget _m3Wahlchip(String text, {Key? key, required bool an, required VoidCallback waehle, Widget? wort}) {
    final s = _m3!.s;
    return ChoiceChip(
      key: key,
      label: wort ?? Text(text),
      labelStyle: M3Schrift.wortGross(an ? s.onSecondaryContainer : s.onSurfaceVariant),
      selected: an,
      onSelected: (_) {
        if (!an) AppleHaptik.auswahl();
        waehle();
      },
      showCheckmark: true,
      checkmarkColor: s.onSecondaryContainer,
      selectedColor: s.secondaryContainer,
      backgroundColor: Colors.transparent,
      side: BorderSide(color: an ? Colors.transparent : s.outlineVariant),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(M3Ecke.klein)),
    );
  }

  /// Flutters Kalender und Uhr. IHRE SCHRIFT WAECHST NUR EIN STUECK MIT: das Gitter der Tage und das
  /// Zifferblatt wachsen nicht, und mit doppelter Schrift lagen die Zahlen uebereinander.
  Widget _m3Waehler(Widget kind) => MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: kind);

  /// Flutters Uhr mit den grossen Ziffern in unserer Schrift (TimePickerTokens).
  Widget _m3Uhr(BuildContext ctx, Widget uhr) {
    final gross = M3Schrift.anzeigeKlein().copyWith(fontSize: 57, height: 64 / 57, letterSpacing: -.25);
    final thema = Theme.of(ctx);
    return Theme(
      data: thema.copyWith(
          timePickerTheme: thema.timePickerTheme.copyWith(
              hourMinuteTextStyle: gross,
              timeSelectorSeparatorTextStyle: WidgetStatePropertyAll(gross))),
      child: _m3Waehler(uhr),
    );
  }

  // ---- Teilen ----

  /// Was geteilt werden soll, oben im Blatt.
  Widget _m3GeteilterText(String text) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: BoxDecoration(color: _m3BlattKarte, borderRadius: BorderRadius.circular(M3Ecke.gross)),
        child: Text(text,
            key: const ValueKey('teilen-text'),
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: M3Schrift.textMittel(_m3!.s.onSurface)),
      );

  Widget _m3TeilenZeile(String id, Gruppe? g, String titel) {
    final s = _m3!.s;
    final unter = g != null
        ? t('teilen_nach_bitdm.gruppe')
        : st.istNotizen(id) || st.spitznameVon(id) == null
            ? null
            : kurzId(id);
    return Semantics(
      container: true,
      button: true,
      child: M3Flaeche(
        key: ValueKey('teilen-ziel-$id'),
        onTap: () => unawaited(_teileNach(id)),
        rund: BorderRadius.circular(M3Ecke.gross),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Row(children: [
            const SizedBox(width: 8),
            ExcludeSemantics(
                child: g != null
                    ? _m3Zeichenbild('person.3.fill', g.id.hashCode, 44)
                    : st.istNotizen(id)
                        ? _m3Zeichenbild('note.text', 1, 44)
                        : _m3Bild(id, 44)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(titel, maxLines: 1, overflow: TextOverflow.ellipsis, style: _zeilenTitel),
                    if (unter != null)
                      Text(unter,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: M3Schrift.textMittel(s.onSurfaceVariant)),
                  ]),
            ),
            const SizedBox(width: 8),
          ]),
        ),
      ),
    );
  }

  // ---- Fotos und Dateien ----

  /// [satz] mit dem Bild dessen davor, der es bekommt. Nur in "Material".
  Widget _m3AnWen(String cid, Widget satz) {
    if (_m3 == null) return satz;
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 6),
      child: Row(children: [
        ExcludeSemantics(
            child: st.gruppeZu(cid) != null
                ? _m3Zeichenbild('person.3.fill', cid.hashCode, 32)
                : st.istNotizen(cid)
                    ? _m3Zeichenbild('note.text', 1, 32)
                    : _m3Bild(cid, 32)),
        const SizedBox(width: 12),
        Expanded(child: satz),
      ]),
    );
  }

  /// Die gewaehlten Fotos: eins gross, mehrere als Kacheln zu dritt.
  Widget _m3FotoGitter(List<_FotoWahl> fotos, void Function(_FotoWahl)? weglassen) => LayoutBuilder(
        builder: (_, c) {
          final eins = fotos.length == 1;
          final kante = eins ? c.maxWidth : (c.maxWidth - 16) / 3;
          return Wrap(spacing: 8, runSpacing: 8, children: [
            for (final f in fotos) _m3FotoKachel(f, kante, eins: eins, weg: weglassen == null ? null : () => weglassen(f)),
          ]);
        },
      );

  Widget _m3FotoKachel(_FotoWahl f, double kante, {required bool eins, VoidCallback? weg}) {
    final s = _m3!.s;
    final zuGross = !AppState.passtInsLager(f.groesse);
    return SizedBox(
      width: kante,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Stack(clipBehavior: Clip.none, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(eins ? M3Ecke.groesser : M3Ecke.mittel),
            child: Container(
              width: kante,
              height: eins ? kante * .72 : kante,
              color: s.surfaceContainerHighest,
              alignment: Alignment.center,
              child: Image(
                  image: ResizeImage(GeprueftesDateibild(f.datei), width: eins ? 760 : 320),
                  width: kante,
                  height: eins ? kante * .72 : kante,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => endungsKaestchen(f.name)),
            ),
          ),
          if (weg != null)
            PositionedDirectional(
              // Die Tippflaeche ist groesser als der Kreis: ohne den Versatz saesse er auf einer
              // kleinen Kachel fast in der Mitte.
              top: -6,
              end: -6,
              child: M3Symbolknopf('xmark', t('fotos.entfernen'), weg,
                  key: ValueKey('foto-weglassen:${f.name}'),
                  groesse: 28,
                  kasten: 18,
                  farbe: Colors.white,
                  grund: const Color(0x99000000)),
            ),
        ]),
        if (!eins || zuGross)
          Padding(
            padding: const EdgeInsets.only(top: 4, left: 4),
            child: Text(zuGross ? t('fotos.zuGrossMarke') : groesseText(f.groesse, lang),
                style: M3Schrift.textKlein(zuGross ? _m3!.warnText : s.onSurfaceVariant)),
          ),
      ]),
    );
  }

  // ---- Verteilerliste ----

  /// Oben im Schreibblatt einer Liste: ihr Name und wer darauf steht.
  Widget _m3VerteilerKopf(Verteiler v) {
    final s = _m3!.s;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        ExcludeSemantics(child: _m3Zeichenbild('megaphone.fill', v.id.hashCode, 56)),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Semantics(
                container: true,
                header: true,
                child: Text(v.name, style: M3Schrift.titelGross(s.onSurface))),
            Text(_mitgliederZahl(v.mitglieder.length), style: M3Schrift.textMittel(s.onSurfaceVariant)),
          ]),
        ),
      ]),
      const SizedBox(height: 16),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final m in v.mitglieder)
          Container(
            padding: const EdgeInsetsDirectional.fromSTEB(4, 4, 12, 4),
            decoration: ShapeDecoration(color: s.secondaryContainer, shape: const StadiumBorder()),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              ExcludeSemantics(child: _m3Bild(m, 24)),
              const SizedBox(width: 8),
              Flexible(
                child: Text(kontaktTitel(m),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: M3Schrift.wortGross(s.onSecondaryContainer)),
              ),
            ]),
          ),
      ]),
      const SizedBox(height: 12),
      Text(t('listExplain'), style: M3Schrift.textMittel(s.onSurfaceVariant)),
      const SizedBox(height: 16),
    ]);
  }
}
