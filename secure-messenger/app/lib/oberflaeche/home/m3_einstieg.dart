// m3_einstieg.dart — das Thema "Material": die drei Schritte des Einstiegs, das Wiederherstellen,
// die zwoelf Woerter und die Karten danach.
//
// Teil von home.dart (part). NUR DAS AUSSEHEN: Ablauf und Texte stehen in einstieg.dart,
// erster_kontakt.dart, identitaet.dart, wiederherstellung.dart und woerter_sichern.dart.
//
// GEBAUT WIE DIE EINRICHTUNG VON ANDROID: Ueberschrift und Satz oben, der eine grosse Knopf unten in
// Reichweite des Daumens, dazwischen viel Luft.
part of '../home.dart';

extension _M3Einstieg on _HomeState {
  /// Der gemeinsame Aufbau ([_Einstieg._einstiegSeite]). DER FUSS BLEIBT STEHEN, solange darueber
  /// genug Platz ist; sonst rollt alles zusammen.
  Widget _m3EinstiegSeite({
    required int nr,
    required String titel,
    required String satz,
    required double fussHoehe,
    required bool mittig,
    required Key lauf,
    required List<Widget> kinder,
    required List<Widget> fuss,
  }) {
    final s = _m3!.s;
    final ausrichtung = mittig ? TextAlign.center : TextAlign.start;
    return LayoutBuilder(builder: (ctx, c) {
      final skala = MediaQuery.textScalerOf(ctx).scale(14) / 14;
      // Googles Knoepfe sind hoeher als die der anderen Themen.
      final fest = c.maxHeight - (fussHoehe + 40) * skala >= 150 + 150 * skala;
      final eng = c.maxHeight < 620 || skala > 1.3;
      final unten = Padding(
        padding: EdgeInsets.fromLTRB(24, fest ? 12 : 8, 24, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: fuss),
      );
      final inhalt = Padding(
        padding: EdgeInsets.fromLTRB(24, 20, 24, fest ? 16 : 8),
        child: Column(
          crossAxisAlignment: mittig ? CrossAxisAlignment.center : CrossAxisAlignment.start,
          children: [
            _schrittBalken(nr),
            if (mittig) const Spacer(),
            SizedBox(height: !fest ? 16 : mittig ? 24 : 32),
            if (mittig && (fest || !eng)) ...[
              ExcludeSemantics(
                child: M3Keks(
                    groesse: eng ? 104 : 144,
                    farbe: s.primaryContainer,
                    child: M3Zeichen('key.fill', kasten: eng ? 48 : 64, farbe: s.onPrimaryContainer)),
              ),
              SizedBox(height: eng ? 20 : 32),
            ],
            Semantics(
              container: true,
              header: true,
              // DIE UEBERSCHRIFT WAECHST NUR HALB MIT, gross ist sie schon: sonst schob sie auf einem
              // kleinen Telefon den Hauptknopf unter den Rand.
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.6,
                child: Text(gross(titel),
                    semanticsLabel: titel,
                    textAlign: ausrichtung,
                    style: (mittig ? M3Schrift.kopfGross(s.onSurface) : M3Schrift.kopfMittel(s.onSurface))
                        .copyWith(fontWeight: FontWeight.w500)),
              ),
            ),
            const SizedBox(height: 8),
            Text(satz, textAlign: ausrichtung, style: M3Schrift.textGross(s.onSurfaceVariant)),
            if (kinder.isNotEmpty) const SizedBox(height: 20),
            ...kinder,
            if (mittig) const Spacer(flex: 2),
          ],
        ),
      );
      if (!fest) {
        return SingleChildScrollView(
          key: lauf,
          // MINDESTENS SO HOCH WIE DER BILDSCHIRM: kuerzer rutschte alles in die Mitte, und der
          // Fortschritt oben sprang von Schritt zu Schritt.
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight),
            child: mittig
                ? IntrinsicHeight(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [Expanded(child: inhalt), unten]))
                : Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [inhalt, unten]),
          ),
        );
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: LayoutBuilder(
            builder: (_, platz) => SingleChildScrollView(
              key: lauf,
              child: !mittig
                  ? inhalt
                  : ConstrainedBox(
                      constraints: BoxConstraints(minHeight: platz.maxHeight),
                      child: IntrinsicHeight(child: inhalt)),
            ),
          ),
        ),
        KeyedSubtree(key: ValueKey('schritt-$nr-fuss'), child: unten),
      ]);
    });
  }

  /// Das kleinste Telefon (320 mal 568): dort passt nur, was kleiner ist.
  bool get _m3SchmalesHandy {
    final g = MediaQuery.sizeOf(context);
    return _m3 != null && g.width < 350 && g.height < 620;
  }

  /// Ein grosser Knopf unten. Nur einer je Schritt ist gefuellt.
  Widget _m3EinstiegKnopf(String text, VoidCallback? tun, {required bool haupt, String? zeichen}) => M3Knopf(
      gross(text), tun,
      ansage: text,
      // Zwei mit Zeichen nebeneinander: gross braeche "QR scannen" in zwei Zeilen. Und bei grosser
      // Schrift "Passwortmanager" mitten im Wort.
      klein: !haupt && zeichen != null || _grosseSchrift,
      breit: true,
      art: haupt ? M3Art.gefuellt : M3Art.getoent,
      zeichen: haupt || !_m3SchmalesHandy ? zeichen : null);

  /// Der leise Weg darunter.
  Widget _m3EinstiegLeise(String text, VoidCallback tun, {required Key key}) =>
      Center(child: M3Knopf(gross(text), tun, key: key, ansage: text, art: M3Art.text));

  // ---- Die zwoelf Woerter ----

  /// Ein Wort mit seiner Nummer, auf einer eigenen Flaeche. [imDialog]: die Rueckfrage ist selbst
  /// schon getoent.
  Widget _m3WortFeld(int nummer, String wort, {required bool imDialog, required double nummerBreit}) {
    final f = _m3!, s = f.s;
    return Container(
      constraints: BoxConstraints(minHeight: imDialog ? 40 : 48),
      padding: EdgeInsets.symmetric(horizontal: imDialog ? 10 : 14, vertical: 8),
      decoration: BoxDecoration(
          color: imDialog ? s.surfaceContainerHighest : f.karte,
          borderRadius: BorderRadius.circular(M3Ecke.mittel)),
      child: Row(children: [
        SizedBox(width: nummerBreit, child: Text('$nummer', style: M3Schrift.wortMittel(p.accLight))),
        Expanded(child: Text(wort, style: _m3WortStil(imDialog))),
      ]),
    );
  }

  /// Etwas groesser als sonst: diese Woerter schreibt man ab.
  TextStyle _m3WortStil(bool imDialog) => imDialog
      ? M3Schrift.titelKlein(_m3!.s.onSurface)
      : M3Schrift.titelMittel(_m3!.s.onSurface).copyWith(fontSize: 18);

  // ---- Wiederherstellen ----

  Widget _m3Wiederherstellen() {
    final s = _m3!.s;
    final liegtNochHier = st.alteDaten || st.schluesselspeicherZu;
    final tippt = _m3Tastatur > 0;
    return LayoutBuilder(builder: (ctx, c) {
      final skala = MediaQuery.textScalerOf(ctx).scale(14) / 14;
      final fest = c.maxHeight - 96 * skala >= 260 * skala;
      final knopf = Padding(
        padding: EdgeInsets.fromLTRB(24, 8, 24, tippt ? 8 : 16),
        child: M3Knopf(gross(t('restoreDo')), _stelleWieder,
            ansage: t('restoreDo'), klein: false, breit: true),
      );
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          height: 64,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 4),
                child: _m3Zurueck(_verlasseWiederherstellung)),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            key: const ValueKey('wiederherstellen-lauf'),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  // MIT DER TASTATUR GEHT DAS FELD VOR: auf einem kleinen Telefon laege es sonst
                  // dahinter.
                  if (!tippt) ...[
                    h2(t('restoreTitle'), size: 24),
                    const SizedBox(height: 8),
                    if (!liegtNochHier)
                      Text(t('n_einstieg.wiederherstellen'), style: M3Schrift.textGross(s.onSurfaceVariant)),
                    const SizedBox(height: 16),
                  ],
                  if (liegtNochHier) ...[
                    _hinweisKasten(t('n_sicher.alteDatenWoerter'), warnend: false),
                    const SizedBox(height: 16),
                  ],
                  ..._phrasenEingabe(_stelleWieder),
                  if (!tippt) _mehrDazuImFenster(context, 'wechsel'),
                ]),
              ),
              if (!fest) knopf,
            ]),
          ),
        ),
        if (fest) knopf,
      ]);
    });
  }

  /// Ein eingegebenes Wort mit seiner Nummer. [falsch]: es steht nicht in der Liste.
  Widget _m3WortMarke(int i, String wort, {required bool falsch}) {
    final s = _m3!.s;
    final auf = falsch ? s.onErrorContainer : s.onSecondaryContainer;
    return Container(
      key: falsch ? ValueKey('wort-falsch-$i') : null,
      padding: EdgeInsetsDirectional.fromSTEB(falsch ? 8 : 12, 6, 12, 6),
      decoration: BoxDecoration(
          color: falsch ? s.errorContainer : s.secondaryContainer,
          borderRadius: BorderRadius.circular(M3Ecke.klein)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (falsch) ...[
          M3Zeichen('exclamationmark.triangle.fill', kasten: 18, farbe: auf),
          const SizedBox(width: 6),
        ],
        Flexible(child: Text('${i + 1} $wort', style: M3Schrift.wortGross(auf))),
      ]),
    );
  }

  // ---- Felder ----

  /// Ein Feld auf seiner eigenen Flaeche, mit dem Namen klein darueber. DER RAHMEN ZEIGT, WO MAN
  /// SCHREIBT. [kind] ist das nackte Eingabefeld.
  Widget _m3Feldkasten(Widget kind, {String? name, FocusNode? fokus, bool imBlatt = false}) {
    final s = _m3!.s;
    Widget kasten(bool an) => Container(
          width: double.infinity,
          padding: EdgeInsets.fromLTRB(16, name == null ? 14 : 10, 16, name == null ? 14 : 12),
          decoration: BoxDecoration(
              color: imBlatt ? s.surfaceContainerHighest : _m3!.dunkel ? s.surfaceContainerHigh : s.surfaceContainerLowest,
              borderRadius: BorderRadius.circular(M3Ecke.gross),
              border: Border.all(width: 2, color: an ? s.primary : Colors.transparent)),
          child: name == null
              ? kind
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  // Das Feld selbst traegt ihn fuer die Vorlesehilfe.
                  ExcludeSemantics(
                      child: Text(name, style: M3Schrift.textKlein(an ? s.primary : s.onSurfaceVariant))),
                  const SizedBox(height: 2),
                  kind,
                ]),
        );
    return fokus == null
        ? kasten(false)
        : ListenableBuilder(listenable: fokus, builder: (_, _) => kasten(fokus.hasFocus));
  }

  // ---- Die Wortabfrage ----

  /// Eins von vier Woertern zur Wahl.
  Widget _m3ProbeWahl(String wort, bool an, VoidCallback tun) {
    final s = _m3!.s, auf = an ? s.onPrimaryContainer : s.onSurface;
    return Semantics(
      button: true,
      selected: an,
      child: M3Flaeche(
        onTap: () {
          if (!an) AppleHaptik.auswahl();
          tun();
        },
        auf: auf,
        farbe: an ? s.primaryContainer : s.surfaceContainerHighest,
        rund: BorderRadius.circular(M3Ecke.mittel),
        rundGedrueckt: BorderRadius.circular(M3Ecke.klein),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              Expanded(child: Text(wort, style: M3Schrift.wortGross(auf))),
              if (an) ExcludeSemantics(child: M3Zeichen('checkmark', kasten: 20, farbe: auf)),
            ]),
          ),
        ),
      ),
    );
  }
}
