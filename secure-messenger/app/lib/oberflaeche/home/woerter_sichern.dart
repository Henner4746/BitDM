// woerter_sichern.dart — was nach dem Einstieg noch aussteht: die Karten ueber den Chats
// ("Sichere deine zwölf Wörter", "App-Passwort einrichten?") und die eine Frage nach dem
// ersten Austausch.
//
// WARUM NICHT IM EINSTIEG: vor dem ersten Kontakt las man von Datenverlust, Vertrauenspersonen
// und Sperren, ohne schon etwas verlieren zu koennen. Jetzt kommt es, wenn es etwas zu verlieren
// gibt, und bleibt, bis es erledigt ist.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Loeschen vergessen wird, regelt [_Notfall._wieFrischInstalliert].
part of '../home.dart';

extension _WoerterSichern on _HomeState {
  // ---- Die Karten ----

  /// HOECHSTENS EINE VON BEIDEN: zwei Aufgaben auf einmal liest niemand, und ohne die Woerter
  /// waere ein vergessenes App-Passwort das Ende.
  List<Widget> _einstiegsKarten() => [
        if (st.einstellungen.woerterPruefen) ...[
          if (!_woerterKarteZu)
            _einstiegKarte(
              key: const ValueKey('woerter-karte'),
              titel: t('n_einstieg.karteWoerter'),
              text: t('n_einstieg.karteWoerterSub'),
              tun: () => unawaited(_zeigeWoerter()),
              // NUR BIS ZUM NAECHSTEN START: solange die Woerter nirgends stehen, haengt alles
              // an diesem einen Geraet.
              zu: () => setState(() => _woerterKarteZu = true),
            ),
        ] else if (_schutzKarteDa)
          _einstiegKarte(
            key: const ValueKey('schutz-karte'),
            titel: t('n_einstieg.karteSchutz'),
            text: t('n_einstieg.karteSchutzSub'),
            tun: () => unawaited(methodAct('pw')),
            zu: st.schutzAngebotWeg,
          ),
      ];

  /// ERST BEIM ZWEITEN START, nicht eine Minute nach dem Einrichten. Im Browser nicht: dort
  /// steht die Karte, die sich nicht wegtippen laesst (listenkarten.dart).
  bool get _schutzKarteDa =>
      !imBrowser &&
      !_ebenEingerichtet &&
      st.einstellungen.schutzAnbieten &&
      st.faktoren.isEmpty;

  /// Eine kleine Karte: die ganze Flaeche oeffnet, das × schliesst.
  Widget _einstiegKarte({
    required Key key,
    required String titel,
    required String text,
    required VoidCallback tun,
    required VoidCallback zu,
  }) =>
      _m3 != null
          ? _m3Zettel(
              key,
              key == const ValueKey('schutz-karte') ? 'lock.fill' : 'key.fill',
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                M3Worte(titel, stil: M3Schrift.titelMittel(p.ink)),
                Text(text, style: M3Schrift.textMittel(p.dim)),
              ]),
              tun: tun,
              hinten: M3Symbolknopf('xmark', t('n_einstieg.karteZu'), zu,
                  key: const ValueKey('karte-zu')))
          : Padding(
        key: key,
        padding: const EdgeInsets.fromLTRB(17, 8, 17, 0),
        child: Container(
          decoration: _apple == null
              ? _deko(
                  color: p.surf2,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: p.line))
              : ShapeDecoration(
                  color: _apple!.fuellHauch,
                  shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(18))),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Semantics(
                container: true,
                button: true,
                child: _Bedienbar(
                  imFenster: _imFenster,
                  onTap: tun,
                  bau: (ueber, fokus) => GestureDetector(
                    onTap: tun,
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 11, 0, 11),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(titel,
                            style: _zeilenTitel.copyWith(
                                fontWeight: FontWeight.w600,
                                decoration:
                                    ueber || fokus ? TextDecoration.underline : null)),
                        const SizedBox(height: 2),
                        Text(text, style: mono(size: 11.5, color: p.muted, height: 1.4)),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
            _knopfAnsage(
              t('n_einstieg.karteZu'),
              true,
              _Bedienbar(
                imFenster: _imFenster,
                onTap: zu,
                bau: (ueber, fokus) => GestureDetector(
                  key: const ValueKey('karte-zu'),
                  onTap: zu,
                  behavior: HitTestBehavior.opaque,
                  child: SizedBox(
                    width: Masse.antippMass,
                    height: Masse.antippMass,
                    child: Center(
                      child: ExcludeSemantics(
                          child: Zeichen('xmark',
                              groesse: 12, farbe: ueber || fokus ? p.accLight : p.muted)),
                    ),
                  ),
                ),
              ),
            ),
          ]),
        ),
      );

  // ---- Die eine Frage ----

  /// Der Kontakt, mit dem schon etwas hin und her ging: eine eigene und eine fremde Nachricht.
  /// Die Notizen zaehlen nicht, Gruppen auch nicht: gemeint ist der erste, den man verlieren
  /// koennte.
  String? get _ersterAustausch {
    for (final k in st.aktiveKontakte) {
      if (st.istNotizen(k.id)) continue;
      final verlauf = st.verlaeufe[k.id];
      if (verlauf != null && verlauf.any((m) => m.isMine) && verlauf.any((m) => !m.isMine)) {
        return k.id;
      }
    }
    return null;
  }

  /// Plant nach dem laufenden Bild die Frage nach den Woertern. Aus build() gerufen.
  ///
  /// NIE MITTEN IM CHAT: gefragt wird, wenn man daraus zurueckkommt. Im breiten Fenster, wo die
  /// Liste danebensteht, beim Wechsel in einen anderen Chat. EINMAL, gespeichert schon beim
  /// Zeigen: wer die App ueber der Frage schliesst, ist gefragt worden. Die Karte bleibt.
  void _planeWoerterFrage() {
    final e = st.einstellungen;
    if (_woerterFrageGeplant || !e.woerterPruefen || e.woerterGefragt) return;
    if (!st.bereit || st.gesperrt || !st.hatIdentitaet) return;
    // LAEUFT EINE FERNLOESCHUNG, zaehlt nur ihr Balken. Ein Dialog darueber verdeckte
    // "Abbrechen", bis 25.12.2026 in den letzten 60 Sekunden.
    if (!st.fernloeschungBekannt || st.fernloeschung.faellig != null) return;
    if (enroll != null || panic || !_homeObenauf) return;
    final wer = _ersterAustausch;
    if (wer == null) return;
    final frei = reiter.contains(screen) ||
        _amSchreibtisch && screen == 'chat' && chat != wer && draftCtl.text.isEmpty;
    if (!frei) return;
    _woerterFrageGeplant = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _woerterFrageGeplant = false;
      if (!mounted || st.gesperrt || !st.hatIdentitaet || !_homeObenauf) return;
      unawaited(_frageNachWoertern());
    });
  }

  Future<void> _frageNachWoertern() async {
    st.merkeWoerterGefragt();
    final jetzt = await showDialog<bool>(
      context: context,
      builder: (ctx) => Rueckfrage(
        key: const ValueKey('woerter-erinnerung'),
        backgroundColor: p.surf,
        title: Text(t('einstieg.erinnerungTitel'), style: doto(size: 17, color: p.ink)),
        content: SizedBox(
          width: 340,
          // Bei grosser Schrift laenger als das Bild; ohne Rollen fehlte das
          // Ende, und damit der Weg zu den Woertern.
          child: SingleChildScrollView(
            child: Text(t('einstieg.erinnerungText'),
                style: mono(size: 12.5, color: p.muted, height: 1.5)),
          ),
        ),
        actions: [
          TextButton(
              key: const ValueKey('erinnerung-nein'),
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(t('einstieg.erinnerungNein'))),
          TextButton(
              key: const ValueKey('erinnerung-jetzt'),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(t('einstieg.erinnerungJetzt'))),
        ],
      ),
    );
    if (jetzt == true && mounted) await _zeigeWoerter();
  }

  // ---- Einstellungen › Identitaet & Geraete ----

  /// "12 Wörter prüfen": die Wortabfrage, die bis 27.12.2026 im Einstieg stand.
  Widget _pruefZeile() => KeyedSubtree(
        key: const ValueKey('woerter-pruefen'),
        child: settingCard(
          onTap: _pruefeWoerterNachtraeglich,
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t('n_einstieg.pruefen'), style: _zeilenTitel),
                Text(t('n_einstieg.pruefenSub'),
                    style: _m3 != null ? _zeilenText : mono(size: 11, color: p.dim)),
              ]),
            ),
            _weiterPfeil,
          ]),
        ),
      );
}
