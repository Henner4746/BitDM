// sprach_blase.dart — eine Sprachnachricht in der Unterhaltung (anhoeren,
// anhalten, Tempo) und die Zeile, solange eine aufgenommen wird.
//
// Seit 22.12.2026. Vorher war eine Sprachnachricht eine Datei mit einem Knopf
// "Abspielen": keine Laenge, kein Stand, und einmal gestartet liess sie sich
// nicht mehr anhalten.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState bzw. in
// AppState.spieler, und was beim Sperren aufhoert, regeln
// _raeumeOberflaecheAuf und AppState.sperre.
part of '../home.dart';

extension _SprachBlase on _HomeState {
  /// Tippen auf den Abspielknopf: spielen, anhalten, weiter.
  ///
  /// Die entschluesselte Kopie geht gleich nach dem Start wieder weg — der
  /// Spieler haelt sie offen (siehe [_Anhaenge.oeffneEinmal]).
  Future<void> _spieleSprache(String cid, AnhangEintrag a) async {
    final schluessel = (cid, a.messageId);
    if (st.spieler.istDran(schluessel)) return st.spieler.pauseOderWeiter();
    final klar = await st.anhangAlsDatei(cid, a.messageId);
    if (klar == null) return; // die Meldung steht schon da
    var geht = false;
    try {
      geht = await st.spieler.spiele(schluessel, klar);
    } finally {
      await st.gibAnhangFrei(klar);
    }
    if (!geht && mounted) st.setzeFehler('sprachFehler');
  }

  String _tempoText(double t) => switch (t) {
        1.5 => lang == 'de' ? '1,5×' : '1.5×',
        2.0 => '2×',
        _ => '1×',
      };

  /// Kopf einer Sprachnachricht, die noch nicht hier ist: Name und Groesse.
  /// Der Dateiname ("Sprachnachricht-20261222-011500.m4a") sagt nichts, was
  /// die Blase nicht schon zeigt.
  Widget sprachKopf(AnhangEintrag a) => anhangKopf(t('voice'), a.groesse);

  /// Eine Sprachnachricht, die hier ist und zu der es einen Spieler gibt.
  Widget sprachSpielerZeile(String cid, AnhangEintrag a) {
    final schluessel = (cid, a.messageId);
    if (_apple != null) return _appleSprache(cid, a);
    return ListenableBuilder(
      listenable: st.spieler,
      builder: (_, _) {
        final s = st.spieler;
        final dran = s.istDran(schluessel);
        final spielt = dran && !s.pausiert;
        return SizedBox(
          width: 232,
          child: Row(children: [
            _knopfAnsage(
              t(spielt ? 'n_anhang.pause' : 'voicePlay'),
              true,
              Masse.trefferflaeche(
                onTap: () => unawaited(_spieleSprache(cid, a)),
                child: Container(
                  key: ValueKey('sprache-spielen-${a.messageId}'),
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: _deko(
                      shape: BoxShape.circle,
                      color: p.tint,
                      border: Border.all(color: p.tintLine)),
                  // GEZEICHNET, wie Aufnahme- und Stoppzeichen: ein
                  // Schriftzeichen saesse auf jedem Geraet anders.
                  child: CustomPaint(
                      size: const Size(12, 13),
                      painter: _SpielZeichen(pause: spielt, farbe: p.tintInk)),
                ),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(t('voice'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: mono(size: 12, color: p.ink)),
                  const SizedBox(height: 6),
                  ExcludeSemantics(
                      child: fortschrittsBalken(dran ? s.anteil : 0, mitZahl: false)),
                  const SizedBox(height: 5),
                  FutureBuilder<Duration?>(
                    future: st.sprachDauer(a),
                    builder: (_, f) {
                      final ganz = dran && s.dauer > Duration.zero ? s.dauer : f.data;
                      return Text(
                          [
                            if (dran) dauerText(s.stand),
                            if (ganz != null) dauerText(ganz),
                          ].join(' / ').ifLeer(groesseText(a.groesse, lang)),
                          key: ValueKey('sprache-zeit-${a.messageId}'),
                          // NUR DIE LAENGE, nicht der laufende Stand: der
                          // zaehlte sonst in die eigene Nachricht hinein.
                          semanticsLabel: ganz == null ? null : _dauerAnsage(ganz),
                          style: mono(size: 9.5, color: p.dim));
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(width: 2),
            _knopfAnsage(
              t('n_anhang.tempo').replaceFirst('{x}', _tempoText(s.tempo)),
              true,
              Masse.trefferflaeche(
                onTap: () => unawaited(s.naechstesTempo()),
                child: ExcludeSemantics(
                  child: Container(
                    key: ValueKey('sprache-tempo-${a.messageId}'),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                    decoration: _deko(
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: s.tempo == 1 ? p.line : p.tintLine)),
                    child: Text(_tempoText(s.tempo),
                        style: mono(
                            size: 10.5,
                            weight: FontWeight.w600,
                            color: s.tempo == 1 ? p.muted : p.tintInk)),
                  ),
                ),
              ),
            ),
          ]),
        );
      },
    );
  }

  /// Dasselbe, wo es keinen eigenen Spieler gibt (PC): Abspielen reicht die
  /// Nachricht an das Programm des Systems weiter, und das steht auch da. IM
  /// BROWSER BLEIBT NUR SPEICHERN, ueber dasselbe Blatt wie bei jeder Datei: das
  /// sagt vorher, dass die Kopie nicht verschluesselt ist.
  Widget sprachOhneSpieler(String cid, AnhangEintrag a) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          FutureBuilder<Duration?>(
            future: st.sprachDauer(a),
            builder: (_, f) => anhangKopf(t('voice'), a.groesse,
                statt: [
                  if (f.data case final d?) dauerText(d),
                  groesseText(a.groesse, lang),
                ].join(' · '),
                ansage: [
                  if (f.data case final d?) _dauerAnsage(d),
                  groesseText(a.groesse, lang),
                ].join(', ')),
          ),
          const SizedBox(height: Masse.nah),
          st.dateien.oeffnetFremdes
              ? anhangKnopf(t('voicePlay'), () => oeffneAnhang(a), betont: true)
              : anhangKnopf(t('n_anhang.speichern'), () => unawaited(anhangWeitergeben(a)),
                  betont: true),
          const SizedBox(height: 2),
          SizedBox(
            width: 220,
            child: Text(
                t(st.dateien.oeffnetFremdes
                    ? 'n_anhang.andererSpieler'
                    : 'n_webtabs.sprachSpeichern'),
                style: mono(size: 9.5, color: p.dim, height: 1.45)),
          ),
        ],
      );

  // ═══════════════════════════════════════════════ Waehrend der Aufnahme

  /// Ob gerade fuer DIESE Unterhaltung aufgenommen wird.
  bool nimmtAuf(String cid) => _aufnahmeSeit != null && _aufnahmeChat == cid;

  /// Die Schreibzeile, solange aufgenommen wird.
  ///
  /// STATT DES TEXTFELDS, nicht daneben (seit 22.12.2026). Vorher standen
  /// fuenf Knoepfe in der Zeile, vom Feld blieb ein Streifen, und das grosse
  /// "Senden" tat nichts: verschickt wurde ueber ein Quadrat, das ueberall
  /// sonst "Stopp" heisst. Der halb getippte Text bleibt im Feld und ist nach
  /// der Aufnahme wieder da.
  List<Widget> aufnahmeZeile(String cid) => [
        Semantics(
          button: true,
          label: t('voiceDiscard'),
          child: _druckbar(
            key: const ValueKey('aufnahme-verwerfen'),
            tun: _verwirfAufnahme,
            bau: (fokus) => Container(
              width: Masse.eingabeHoehe, height: Masse.eingabeHoehe, alignment: Alignment.center,
              decoration: _deko(
                  color: p.surf2,
                  borderRadius: BorderRadius.circular(Masse.eingabeRund),
                  border: Border.all(color: fokus ? p.accHover : p.line)),
              child: ExcludeSemantics(
                  child: _symbol('×', 'xmark', TextStyle(color: p.muted, fontSize: 20, height: 1))),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Semantics(
          button: true,
          toggled: _spracheEinmal,
          enabled: true,
          label: t('onceToggle'),
          child: _druckbar(
            key: const ValueKey('sprache-einmal'),
            tun: () => setState(() => _spracheEinmal = !_spracheEinmal),
            bau: (fokus) => Container(
              width: Masse.eingabeHoehe, height: Masse.eingabeHoehe, alignment: Alignment.center,
              decoration: _deko(
                  color: _spracheEinmal ? p.tint : p.surf2,
                  borderRadius: BorderRadius.circular(Masse.eingabeRund),
                  border: Border.all(color: fokus ? p.accHover : _spracheEinmal ? p.tintLine : p.line)),
              child: ExcludeSemantics(
                  child: Text('1×',
                      style: mono(
                          size: 11,
                          weight: FontWeight.w600,
                          color: _spracheEinmal ? p.tintInk : p.muted))),
            ),
          ),
        ),
        const SizedBox(width: Masse.nah),
        Expanded(
          child: Container(
            height: Masse.eingabeHoehe,
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: _deko(
                color: p.surf2,
                borderRadius: BorderRadius.circular(Masse.eingabeRund),
                border: Border.all(color: p.tintLine)),
            // SCHRUMPFT statt ueberzulaufen: bei doppelter Schrift bleiben
            // zwischen den Knoepfen auf 360 Punkten keine 80 uebrig.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(
                    width: 9, height: 9,
                    decoration: _deko(color: p.accent, shape: BoxShape.circle)),
                const SizedBox(width: 8),
                Text(_aufnahmeDauer(),
                    semanticsLabel: '${t('n_anhang.nimmtAuf')} ${_aufnahmeDauer()}',
                    style: mono(size: 13, color: p.ink)),
              ]),
            ),
          ),
        ),
        const SizedBox(width: Masse.nah),
        Semantics(
          button: true,
          label: t('voiceSend'),
          // Steht genau da, wo eben noch die Aufnahme war.
          child: _Bedienbar(imFenster: _imFenster, onTap: () => _schickeAufnahme(cid), bau: (_, fokus) => _NichtSofort(
            key: const ValueKey('mikro-laeuft'),
            onTap: () => _schickeAufnahme(cid),
            child: _sendeFlaeche(bereit: true, fokus: fokus),
          )),
        ),
      ];
}

extension on String {
  String ifLeer(String sonst) => isEmpty ? sonst : this;
}

/// Dreieck oder zwei Balken.
class _SpielZeichen extends CustomPainter {
  const _SpielZeichen({required this.pause, required this.farbe});
  final bool pause;
  final Color farbe;

  @override
  void paint(Canvas canvas, Size size) {
    final stift = Paint()..color = farbe;
    if (pause) {
      final b = size.width / 3;
      canvas
        ..drawRect(Rect.fromLTWH(0, 0, b, size.height), stift)
        ..drawRect(Rect.fromLTWH(size.width - b, 0, b, size.height), stift);
    } else {
      canvas.drawPath(
          Path()
            ..moveTo(1, 0)
            ..lineTo(size.width, size.height / 2)
            ..lineTo(1, size.height)
            ..close(),
          stift);
    }
  }

  @override
  bool shouldRepaint(_SpielZeichen alt) => alt.pause != pause || alt.farbe != farbe;
}
