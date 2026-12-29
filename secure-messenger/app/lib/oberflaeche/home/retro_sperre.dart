// retro_sperre.dart: das Thema "Retro": der Sperrbildschirm, ein kleines Fenster auf dem
// Schreibtisch.
//
// Teil von home.dart (part). NUR DAS AUSSEHEN. Was entsperrt, was ein Fehler ist und was man dabei
// fuehlt, steht unveraendert in sperre.dart.
//
// ER VERRAET NICHTS. Er sieht mit und ohne Panik-Wort gleich aus und haengt nur an dem, was er in
// jedem Thema zeigt (test/oberflaeche/retro_panik_test.dart). Keine eigene Bewegung, die laenger
// oder kuerzer dauern koennte.
part of '../home.dart';

extension _RetroSperre on _HomeState {
  Widget _retroGesperrt({
    required List<Widget> hinweise,
    required bool bio,
    required bool pin,
    required bool pw,
    required bool stick,
  }) {
    final f = _retro!;
    final keiner = !bio && !pin && !pw && !stick;
    final arten = [
      if (bio) (t('unlockBio'), _entsperreMitBiometrie, 'person.crop.circle'),
      if (pin) (t('unlockDevPin'), _entsperreMitGeraetePin, 'lock.fill'),
      if (pw && !_sperreNurPasswort) (t('unlockPw'), _fragePasswort, 'key'),
      if (stick) (t('unlockStick'), _entsperreMitStick, 'key'),
    ];
    final mq = MediaQuery.of(context);
    final tippt = mq.viewInsets.bottom > 0;
    // KLEINER SCHIRM, GROSSE SCHRIFT ODER TASTATUR: dann geht das Feld vor.
    final hoch = mq.size.height - mq.viewInsets.bottom;
    final eng = hoch / (mq.textScaler.scale(14) / 14) < 480;
    final saetze = [t('lockedSub'), if (_imFenster) t('n_sperre.empfangGesperrt')].where((x) => x.isNotEmpty);
    final erklaerung = saetze.isEmpty
        ? null
        : Text(saetze.join('\n\n'),
            key: const ValueKey('sperre-erklaerung'),
            style: RetroSchrift.genau(14.5, farbe: f.leise, hoehe: 1.4));
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16, tippt ? 10 : 18, 16, tippt ? 8 : 16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (hoch > 300) ...[
          Row(children: [
            const RetroZeichen('lock.fill', groesse: 48),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Semantics(
                  container: true,
                  header: true,
                  child: Text(gross(t('locked')),
                      semanticsLabel: t('locked'),
                      style: RetroSchrift.genau(20, fett: true, farbe: f.tinte, hoehe: 1.2)),
                ),
                if (!eng && erklaerung != null) ...[const SizedBox(height: 4), erklaerung],
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          const RetroRille(),
          const SizedBox(height: 16),
        ],
        ...hinweise,
        if (lockFehler case final fehler?) ...[
          _angesagt(_hinweisKasten(fehler)),
          const SizedBox(height: 14),
        ],
        for (final (i, (name, tun, zeichen)) in arten.indexed) ...[
          if (i > 0) const SizedBox(height: 6),
          RetroKnopf(gross(name), tun, ansage: name, haupt: i == 0, breit: true, zeichen: zeichen),
        ],
        if (stick) ...[
          const SizedBox(height: 8),
          IgnorePointer(
            ignoring: stickSchritt != null,
            child: segmented(
                [for (final w in const [StickWeg.usb, StickWeg.nfc]) w.name],
                [t('stickUsb'), t('stickNfc')],
                stickWeg.name,
                (k) => setState(() => stickWeg = StickWeg.values.byName(k))),
          ),
        ],
        if (_sperreNurPasswort)
          // MIT SCHLUESSEL, wie in den anderen Themen: die Meldung darueber kommt und geht.
          KeyedSubtree(
              key: const ValueKey('sperr-feld'),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _sperrFeld())),
        if (keiner) _hinweisKasten(t('lockedNoFactor')),
        const SizedBox(height: 6),
        KeyedSubtree(
          key: const ValueKey('sperre-anders'),
          child: RetroKnopf(gross(t(keiner ? 'n_sperre.woerterKnopf' : 'n_sperre.anders')), _oeffneSperrHilfe,
              ansage: t(keiner ? 'n_sperre.woerterKnopf' : 'n_sperre.anders'), breit: true),
        ),
        if (eng && erklaerung != null) ...[const SizedBox(height: 14), erklaerung],
      ]),
    );
  }
}
