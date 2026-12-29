// erster_kontakt.dart — Schritt 3 des Einstiegs ('erstkontakt'): einladen, scannen, ID eingeben.
//
// WER UEBER EINEN EINLADUNGSLINK KAM, sieht hier gleich diesen Kontakt. Gesendet wird auch hier
// nichts von selbst (core/einladung_eingang.dart).
//
// "Überspringen" und Zurueck fuehren in die Chatliste. Beides ist kein Fehler: dort steht die
// Karte "Erste Schritte" mit denselben Wegen.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState.
part of '../home.dart';

extension _ErsterKontakt on _HomeState {
  void _zumErstenKontakt() {
    if (!mounted) return;
    setState(() => screen = 'erstkontakt');
    // Der Doppeltipp auf "Aufgeschrieben" soll nicht gleich etwas teilen.
    DoppeltippSchutz.geoeffnet(context);
    // Eine wartende Einladung gleich ins erste Bild, nicht erst danach.
    _zeigeWartendeEinladung();
  }

  /// Die ID aus der Einladung, wenn sie stimmt. Eine kaputte gibt es hier nicht: dann stehen
  /// die gewoehnlichen Wege da und darueber, dass der Link nicht stimmt.
  String? get _eingeladenVon {
    final id = _einladungsId;
    return id != null && st.adresseGueltig(id) ? id : null;
  }

  Widget erstkontaktScreen() {
    final id = _eingeladenVon;
    return id == null ? _einladenSchritt() : _eingeladenSchritt(id);
  }

  // ---- Ohne Einladung: selbst einladen ----

  Widget _einladenSchritt() {
    final hoch = MediaQuery.sizeOf(context).height;
    // Ein Vielfaches der 45 Module samt Ruhezone, damit der Code scharf bleibt.
    final kante = hoch < 650 ? 180.0 : hoch < 760 ? 225.0 : 270.0;
    final teilen = _einstiegKnopf(
        t(_teilenDialogDa ? 'n_einladen.linkTeilen' : 'n_einladen.einladungKopieren'),
        _teileEinladung,
        key: const ValueKey('erstkontakt-teilen'), zeichen: 'square.and.arrow.up');
    final scannen = _scannerGehtHier
        ? _einstiegKnopf(t('scan'), () => unawaited(_scanneErstenKontakt()),
            key: const ValueKey('erstkontakt-scannen'), haupt: false, zeichen: 'qrcode')
        : null;
    // AUCH DER WEG FUER ALLE, BEI DENEN KEIN LINK ANKOMMT: auf dem iPhone kennt BitDM vom
    // Home-Bildschirm die Einladung aus Safari nicht, am PC oeffnet ein Link nur die Webseite.
    // Kopiert haben sie ihn; das Feld dort nimmt ihn ([_KontaktNeu._fuegeEin]).
    final eingeben = _einstiegKnopf(
        t(scannen == null ? 'n_einstieg.idOderLink' : 'n_einstieg.idEingeben'),
        _gibErstenKontaktEin,
        key: const ValueKey('erstkontakt-id'), haupt: false, zeichen: 'pencil');
    final weiter = _einstiegLeise(
        t(_erstGeteilt ? 'einstieg.weiter' : 'n_einstieg.ueberspringen'), () => go('chats'),
        key: const ValueKey('erstkontakt-weiter'));
    final hinweis = [
      if (_einladungsId != null) ...[
        _hinweisKasten(t('einladungslink_app.linkKaputt')),
        const SizedBox(height: 14),
      ],
    ];

    // IM FENSTER STEHEN DIE KNOEPFE NEBEN DEM CODE: darunter waere rechts alles leer, und bei
    // 720 Punkt Hoehe laegen sie unter dem Rand.
    if (!_eigeneForm && _einstiegBreit && !_grosseSchrift) {
      return _einstiegSeite(
        nr: 3,
        titel: t('n_einstieg.s3Titel'),
        satz: t('n_einstieg.s3Satz'),
        fussHoehe: 60,
        kinder: [
          ...hinweis,
          Row(children: [
            _einladungsCode(225),
            const SizedBox(width: 24),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                teilen,
                const SizedBox(height: 10),
                if (scannen != null) ...[scannen, const SizedBox(height: 10)],
                eingeben,
              ]),
            ),
          ]),
        ],
        fuss: [weiter],
      );
    }
    return _einstiegSeite(
      nr: 3,
      titel: t('n_einstieg.s3Titel'),
      satz: t('n_einstieg.s3Satz'),
      fussHoehe: 190,
      kinder: [...hinweis, Center(child: _einladungsCode(_m3SchmalesHandy && !_grosseSchrift ? 152 : kante))],
      fuss: [
        teilen,
        const SizedBox(height: 10),
        if (scannen == null)
          eingeben
        else if (_apple == null)
          _knopfPaar(scannen, eingeben)
        else ...[scannen, const SizedBox(height: 8), eingeben],
        weiter,
      ],
    );
  }

  /// Der QR-Code mit dem Einladungslink, wie im Blatt "Freund einladen" (einladen_blatt.dart).
  /// DUNKEL AUF HELL IN JEDEM THEMA: umgekehrt lesen ihn viele Kameras nicht.
  Widget _einladungsCode(double kante) {
    final hell = _eigeneForm ? Colors.white : const Color(0xFFF2F2F2);
    return Semantics(
      image: true,
      label: t('n_einladen.qrAnsage'),
      child: Container(
        padding: EdgeInsets.all(_m3 != null ? 12 : 6),
        decoration: BoxDecoration(
            color: hell,
            borderRadius: BorderRadius.circular(_m3 != null ? M3Ecke.sehrGross : _apple == null ? 8 : 18),
            border: _m3 != null ? null : Border.all(color: p.line)),
        child: QrBild(
          einladungsLink(st.meineAdresse),
          key: const ValueKey('erstkontakt-qr'),
          vordergrund: const Color(0xFF0B0B10),
          hintergrund: hell,
          kante: kante,
        ),
      ),
    );
  }

  /// "Link teilen": der Dialog des Systems, am Rechner die Zwischenablage.
  Future<void> _teileEinladung() async {
    final ergebnis = await teileEinladung(st.meineAdresse, lang, dialog: _teilenDialogDa);
    if (!mounted) return;
    if (ergebnis.meldung case final m?) _hinweis(t(m), dauer: const Duration(seconds: 5));
    if (!ergebnis.ok) return;
    setState(() => _erstGeteilt = true);
    // Wer eingeladen hat, wartet auf eine Antwort.
    await _frageHinweise('Einladung');
  }

  void _gibErstenKontaktEin() {
    _zumHinzufuegen();
    // Zurueck fuehrt wieder hierher ([_Navigation._zurueckZiel]).
    _addVonErstkontakt = true;
  }

  Future<void> _scanneErstenKontakt() async {
    addCtl.clear();
    nameCtl.clear();
    await _scanneQr();
    if (!mounted || screen != 'erstkontakt' || addCtl.text.isEmpty) return;
    go('add');
    _addVonErstkontakt = true;
  }

  // ---- Mit Einladung: dieser Kontakt ----

  Widget _eingeladenSchritt(String id) {
    final erg = reqErgebnis;
    final hinaus = erg != null;
    // DANN IST "CHAT ÖFFNEN" in der Karte der naechste Schritt.
    final angenommen =
        st.kontakte.any((k) => k.id == erg?.id && k.state == ContactState.active);
    return _einstiegSeite(
      nr: 3,
      titel: t('n_einstieg.s3Titel'),
      satz: t('n_einstieg.s3Einladung'),
      fussHoehe: 130,
      kinder: [
        if (!hinaus) ...[
          _eingeladenKarte(id),
          namensFeld(),
        ] else
          _anfrageKarte(erg),
        ..._adressFehler(),
      ],
      fuss: hinaus
          ? [
              _einstiegKnopf(t('einstieg.weiter'), () => go('chats'),
                  key: const ValueKey('erstkontakt-weiter'), haupt: !angenommen)
            ]
          : [
              _einstiegKnopf(t('sendReq'), () => unawaited(sendReq()),
                  key: const ValueKey('erstkontakt-senden')),
              _einstiegLeise(t('n_einstieg.ueberspringen'), () => go('chats'),
                  key: const ValueKey('erstkontakt-weiter')),
            ],
    );
  }

  /// Das Schluesselbild und die ID, zum Vergleichen. Fuer die Vorlesehilfe EINE Angabe und nicht
  /// vierzehn Haeppchen (siehe [_Identitaet.idScreen]).
  Widget _eingeladenKarte(String id) {
    final bild = SchluesselbildAnsicht(
        schluessel: id,
        farbe: p.accLight,
        leer: p.line,
        punkt: 8,
        beschriftung: t('keyArtLabel'));
    final wer = Text(adresseFormatiert(id),
        key: const ValueKey('erstkontakt-wer'),
        style: _abschreibStil(size: 13).copyWith(height: 1.55));
    return settingCard(
      child: _grosseSchrift || _m3SchmalesHandy
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [bild, const SizedBox(height: 10), wer])
          : Row(children: [bild, const SizedBox(width: 14), Expanded(child: wer)]),
    );
  }
}
