// m3_sperre.dart — das Thema "Material": der Sperrbildschirm.
//
// Teil von home.dart (part). NUR DAS AUSSEHEN. Was entsperrt, was ein Fehler ist und was man dabei
// fuehlt, steht unveraendert in sperre.dart.
//
// ER VERRAET NICHTS. Er sieht mit und ohne Panik-Wort gleich aus und haengt nur an dem, was er in
// jedem Thema zeigt: welche Arten es gibt, ob gerade geoeffnet wird, und die eine Meldung
// ([_HomeState.lockFehler]). Keine eigene Bewegung, die laenger oder kuerzer dauern koennte
// (test/oberflaeche/m3_panik_test.dart).
part of '../home.dart';

extension _M3Sperre on _HomeState {
  Widget _m3Gesperrt({
    required List<Widget> hinweise,
    required bool bio,
    required bool pin,
    required bool pw,
    required bool stick,
  }) {
    final f = _m3!, s = f.s;
    final keiner = !bio && !pin && !pw && !stick;
    final arten = [
      if (bio) (t('unlockBio'), _entsperreMitBiometrie, 'touchid'),
      if (pin) (t('unlockDevPin'), _entsperreMitGeraetePin, 'lock.fill'),
      if (pw && !_sperreNurPasswort) (t('unlockPw'), _fragePasswort, 'key.fill'),
      if (stick) (t('unlockStick'), _entsperreMitStick, 'key'),
    ];
    final mq = MediaQuery.of(context);
    final tippt = _m3Tastatur > 0;
    // KLEINER SCHIRM, GROSSE SCHRIFT ODER TASTATUR: dann geht das Feld vor, und Zeichen und
    // Erklaerung stehen darunter oder gar nicht.
    final hoch = mq.size.height - _m3Tastatur;
    final eng = hoch / (mq.textScaler.scale(14) / 14) < 480;
    final saetze = [t('lockedSub'), if (_imFenster) t('n_sperre.empfangGesperrt')].where((x) => x.isNotEmpty);
    // GANZ OHNE, wenn es nichts zu erklaeren gibt: dann bleibt auch kein Loch.
    final erklaerung = saetze.isEmpty ? null : Text(saetze.join('\n\n'),
        key: const ValueKey('sperre-erklaerung'),
        textAlign: TextAlign.center,
        style: M3Schrift.textMittel(s.onSurfaceVariant));
    return LayoutBuilder(
      builder: (_, c) => SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: 24, vertical: tippt ? 8 : 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: math.max(0, c.maxHeight - (tippt ? 16 : 48))),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (!tippt && !eng) ...[
                  Center(
                    child: ExcludeSemantics(
                      child: M3Keks(
                          groesse: 104,
                          farbe: s.primaryContainer,
                          child: M3Zeichen('lock.fill', kasten: 44, farbe: s.onPrimaryContainer)),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
                if (hoch > 300)
                  Semantics(
                    container: true,
                    header: true,
                    child: Text(gross(t('locked')),
                        semanticsLabel: t('locked'),
                        textAlign: TextAlign.center,
                        style: M3Schrift.kopfMittel(s.onSurface)),
                  ),
                if (!eng && erklaerung != null) ...[const SizedBox(height: 8), erklaerung],
                const SizedBox(height: 24),
                ...hinweise,
                if (lockFehler case final fehler?) ...[
                  _angesagt(_hinweisKasten(fehler)),
                  const SizedBox(height: 16),
                ],
                for (final (i, (name, tun, zeichen)) in arten.indexed) ...[
                  if (i > 0) const SizedBox(height: 8),
                  M3Knopf(gross(name), tun, ansage: name,
                      art: i == 0 ? M3Art.gefuellt : M3Art.getoent, klein: false, breit: true, zeichen: zeichen),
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
                const SizedBox(height: 8),
                KeyedSubtree(
                  key: const ValueKey('sperre-anders'),
                  child: Center(
                    child: M3Knopf(gross(t(keiner ? 'n_sperre.woerterKnopf' : 'n_sperre.anders')), _oeffneSperrHilfe,
                        art: M3Art.text),
                  ),
                ),
                if (eng && erklaerung != null) ...[const SizedBox(height: 16), erklaerung],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
