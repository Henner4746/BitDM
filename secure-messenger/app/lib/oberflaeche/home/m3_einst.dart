// m3_einst.dart — das Thema "Material": die Uebersicht der Einstellungen, die Themenkachel und das
// eine Angebot, es auszuprobieren.
//
// Teil von home.dart (part).
part of '../home.dart';

extension _M3Einst on _HomeState {
  /// Das Zeichen einer Gruppe auf seinem Kreis, wie in den Einstellungen von Android 16. DIE FARBE
  /// GEHOERT ZUM ABSCHNITT, nicht zur Zeile: Schutz, Nachrichten, App.
  Widget _m3EinstKachel(String zeichen) {
    final s = _m3!.s;
    final (grund, auf) = switch (zeichen) {
      'exclamationmark.octagon.fill' => (s.errorContainer, s.onErrorContainer),
      'person.crop.circle' || 'lock.fill' || 'hand.raised' || 'archivebox' => (s.primaryContainer, s.onPrimaryContainer),
      'bell' || 'bubble.left.and.bubble.right' || 'safari' || 'network' => (s.tertiaryContainer, s.onTertiaryContainer),
      _ => (s.secondaryContainer, s.onSecondaryContainer),
    };
    return ExcludeSemantics(
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: grund, shape: BoxShape.circle),
        child: M3Zeichen(zeichen, kasten: 22, farbe: auf),
      ),
    );
  }

  Widget _m3EinstSuche(TextEditingController ctl, String name, String key,
      {FocusNode? fokusKnoten, required bool leerbar, required bool schliesst, required VoidCallback leeren}) {
    final f = _m3!, s = f.s;
    return M3Suchkapsel(
      farbe: f.dunkel ? s.surfaceContainerHigh : s.surfaceBright,
      kind: Feldname(
          name,
          TextField(
            autofillHints: ausfuellen,
            key: ValueKey(key),
            controller: ctl,
            focusNode: fokusKnoten,
            enableIMEPersonalizedLearning: false,
            textInputAction: TextInputAction.search,
            onChanged: (_) => setState(() {}),
            style: M3Schrift.textGross(s.onSurface),
            decoration: InputDecoration.collapsed(
                hintText: name, hintMaxLines: 1, hintStyle: M3Schrift.textGross(s.onSurfaceVariant)),
          )),
      hinten: !leerbar
          ? null
          : M3Symbolknopf('xmark', t(schliesst ? 'hilfe.sucheZu' : 'n_liste.sucheLeeren'), leeren,
              key: ValueKey('$key-leeren')),
    );
  }

  /// "Alles loeschen" am Ende der Uebersicht.
  Widget _m3PanikZeile(VoidCallback tun) {
    final s = _m3!.s;
    return _m3Zeile(
      Row(children: [
        M3Zeichen('exclamationmark.octagon.fill', farbe: s.onErrorContainer),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('panic'), style: M3Schrift.titelMittel(s.onErrorContainer)),
            if (t('panicSub').isNotEmpty)
              Text(t('panicSub'), style: M3Schrift.textMittel(s.onErrorContainer)),
          ]),
        ),
      ]),
      tun,
      farbe: s.errorContainer,
      auf: s.onErrorContainer,
    );
  }

  // ---- Themenwahl ----

  /// Die drei Eintraege als EINE breite Kachel: folgt dem Geraet, immer hell, immer dunkel. In
  /// jedem Thema gleich, in ihren eigenen Farben.
  Widget _m3Kachel(List<Thema> alle, double breite) {
    Thema th(String id) => alle.firstWhere((t) => t.id == id);
    const ids = [materialAutoId, materialHellId, materialDunkelId];
    final gewaehlt = ids.indexOf(st.einstellungen.thema);
    final f = th(gewaehlt < 0 ? materialAutoId : ids[gewaehlt]).m3!, s = f.s;
    Widget balken(double w, Color c, {double h = 7}) => Container(
        width: w, height: h, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(h / 2)));
    return M3Stil(
      farben: f,
      child: Container(
        key: const ValueKey('thema-material-kachel'),
        width: breite,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: f.grund,
          borderRadius: BorderRadius.circular(_m3 == null ? 12 : M3Ecke.groesser),
          border: Border.all(
              color: gewaehlt >= 0 ? s.primary : s.outlineVariant, width: gewaehlt >= 0 ? 2 : 1),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            ExcludeSemantics(
              child: Container(
                width: 64,
                height: 84,
                padding: const EdgeInsets.fromLTRB(6, 7, 6, 6),
                decoration: BoxDecoration(color: s.surfaceContainerHighest, borderRadius: BorderRadius.circular(12)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Align(alignment: Alignment.centerLeft, child: balken(24, s.onSurface, h: 4)),
                  const SizedBox(height: 5),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(color: f.blatt, borderRadius: BorderRadius.circular(8)),
                      child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        Align(alignment: Alignment.centerLeft, child: balken(26, f.fremd, h: 9)),
                        Align(alignment: Alignment.centerRight, child: balken(30, f.blase, h: 9)),
                        Row(children: [
                          Expanded(child: balken(20, f.fremd, h: 9)),
                          const SizedBox(width: 3),
                          Container(width: 9, height: 9, decoration: BoxDecoration(color: s.primary, shape: BoxShape.circle)),
                        ]),
                      ]),
                    ),
                  ),
                ]),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Material', style: M3Schrift.titelMittel(s.onSurface)),
                const SizedBox(height: 2),
                Text(t(MaterialFarben.instanz.stand.value.farben.isEmpty ? 'n_material.sub' : 'n_material.subFarben'),
                    style: M3Schrift.textMittel(s.onSurfaceVariant)),
              ]),
            ),
          ]),
          const SizedBox(height: 8),
          M3Knopfgruppe(
            namen: [t('n_material.auto'), t('n_material.hell'), t('n_material.dunkel')],
            ansagen: [
              for (final k in const ['auto', 'hell', 'dunkel']) 'Material, ${t('n_material.$k')}',
            ],
            schluessel: [for (final id in ids) ValueKey('thema-$id')],
            wahl: gewaehlt,
            beiWahl: (i) => unawaited(_waehleThema(ids[i])),
          ),
        ]),
      ),
    );
  }

  // ---- Das Angebot ----

  /// EINMAL, UND NUR WER BITDM SCHON HATTE: neue Installationen fangen mit Material an. Weg ist es
  /// mit jedem der beiden Knoepfe; wer es mag, hat es danach.
  bool get _m3Anbieten =>
      _nurAufAndroid && _m3 == null && !st.einstellungen.materialAngeboten;

  Widget _m3Angebot() => Container(
        key: const ValueKey('material-angebot'),
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: _deko(
            color: p.surf2, borderRadius: BorderRadius.circular(8), border: Border.all(color: p.line)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t('n_material.angebotTitel'), style: _zeilenTitel),
          const SizedBox(height: 4),
          Text(t('n_material.angebot'), style: mono(size: 11.5, color: p.muted, height: 1.5)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 4, children: [
            _kleinerKnopf(t('n_material.ansehen'), () async {
              await st.setzeEinstellungen(st.einstellungen.copyWith(materialAngeboten: true));
              await _waehleThema(materialAutoId);
            }),
            _kleinerKnopf(t('n_material.behalten'),
                () => unawaited(st.setzeEinstellungen(st.einstellungen.copyWith(materialAngeboten: true)))),
          ]),
        ]),
      );
}
