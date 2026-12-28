// sperre.dart — Sperrbildschirm, Entsperren, frische Anmeldung, Geheimnisabfrage, Stick-PIN; dazu der Bildschirm bei verschlossenem Schluesselspeicher.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
// SICHERHEITSRELEVANT: wer die Sperre prueft, liest home.dart, sperre.dart
// und zugriff.dart und sucht in den uebrigen Teilen nach frischBestaetigt.
part of '../home.dart';

extension _Sperre on _HomeState {
  /// Uebersetzt einen Fehler in etwas, mit dem der Nutzer etwas anfangen kann.
  ///
  /// BEIM STICK IST DAS WICHTIGER ALS SONST: er zaehlt Fehlversuche selbst mit
  /// und sperrt sich nach acht endgueltig. Eine Meldung im Stil von "Fehler
  /// 0x31" laesst den Nutzer weiterraten, bis der Stick unbrauchbar ist.
  /// Was an der Einrichtung der Sperre schiefging. BEI VOLLEM GERAET stand hier
  /// der Name des Fehlers samt Pfad der Datei (Android, 25.12.2026).
  String _sperrFehler(Object e) =>
      AppState.istKeinPlatz(e) ? t('n_sperre.keinPlatz') : '$e';

  String _stickMeldung(Object e) => switch (e) {
        _ when AppState.istKeinPlatz(e) => t('n_sperre.keinPlatz'),
        PinFalschException(:final verbleibend) => verbleibend == null
            ? t('stickPinWrong')
            : t('stickPinWrongLeft').replaceFirst('{n}', '$verbleibend'),
        StickPinNoetigException() => t('stickPinNeeded'),
        FachschluesselUngueltig(:final art) => _ungueltigText(art),
        // AM SPERRBILD HILFT EINE NEUE PIN NICHT MEHR: mit der alten hat
        // Android auch den Zugang geloescht. "Richte zuerst eine PIN ein"
        // schickte also umsonst in die Einstellungen (Nachtest r4).
        GeraetKannNicht(grund: 'n_sperre.geraet.keineSperre') when st.gesperrt =>
          _ungueltigText(UnlockFactorKind.deviceCredential),
        GeraetKannNicht(:final grund) => t(grund),
        // NIE DER NAME DES FEHLERS am Sperrbildschirm: fehlt etwa das
        // Schluesselfach, hilft nur ein Neustart oder die zwoelf Woerter.
        _ => switch (stickMeldung(e, t)) {
            final s when s == '$e' && st.gesperrt => t('n_sperre.nichtPruefbar'),
            final s => s,
          },
      };

  /// Warum der Fingerabdruck (oder die Geraetesperre) nicht mehr gilt, und was
  /// jetzt hilft: eine andere Methode, wenn es eine gibt, und die zwoelf
  /// Woerter.
  ///
  /// DIE WOERTER STEHEN IMMER DABEI. Gesperrt ist nicht zu erkennen, ob das
  /// Passwort-Fach daneben ein echtes ist oder das Panik-Wort. "Entsperre
  /// anders" allein schickte jemanden mit Fingerabdruck und Panik-Wort an das
  /// Feld, das alles loescht.
  String _ungueltigText(UnlockFactorKind art) {
    final s = neuEinrichten[art] ?? neuEinrichten[UnlockFactorKind.biometric]!;
    final andere = st.faktoren.any(
        (f) => f.kind != art && !st.ungueltigeFaktoren.contains(f.kind));
    return '${t(s.grund)} ${t(andere ? s.anderer : s.woerter)}';
  }

  /// Der Schluesselspeicher des Systems war beim Start nicht zu lesen
  /// (AppState.schluesselspeicherZu) — unter Linux ein gesperrter oder gar
  /// nicht laufender Schluesselbund.
  ///
  /// NUR "Erneut versuchen", kein Anlegen und kein Wiederherstellen: ob es
  /// eine Identitaet gibt, ist gerade unbekannt. Das Onboarding saehe aus, als
  /// waere sie weg.
  Widget schluesselspeicherScreen() {
    final text = kIsWeb
        ? 'keyStoreOther'
        : switch (defaultTargetPlatform) {
            TargetPlatform.linux => 'keyStoreLinux',
            TargetPlatform.macOS => 'n_apple.schluesselbundMac',
            TargetPlatform.iOS => 'n_apple.schluesselbundIphone',
            _ => 'keyStoreOther',
          };
    return _startHaeltAn(
      key: const ValueKey('schluesselspeicher-zu'),
      titel: t('keyStoreTitle'),
      text: t(text),
      beruhigung: t('keyStoreSafe'),
    );
  }

  /// Ein zweites BitDM auf derselben Datenbank (AppState.schonOffen).
  ///
  /// Normalerweise sieht das niemand: das Startprogramm holt das offene
  /// Fenster nach vorn, statt ein zweites zu bauen. Hier landet man, wenn das
  /// nicht ging — und dann soll dastehen, warum dieses Fenster nichts tut.
  Widget schonOffenScreen() => _startHaeltAn(
        key: const ValueKey('schon-offen'),
        titel: t('n_pcstart.offenTitel'),
        text: t(_amMac ? 'n_apple.offenText' : 'n_pcstart.offenText'),
        beruhigung: t('n_pcstart.offenSicher'),
      );

  /// "Erneut versuchen" — der Knopf und die Eingabetaste (tastatur.dart).
  void _nochmalStarten() {
    _starte();
    // boot() traegt sich sofort als laufend ein; neu zeichnen, damit der Knopf
    // das zeigt.
    setState(() {});
  }

  /// Ueber "Gesperrt".
  Widget _schlossOben() => const SizedBox(height: 40);

  /// Der Start kommt nicht weiter: was los ist, dass nichts verloren ist, und
  /// "Erneut versuchen". Mehr nicht.
  Widget _startHaeltAn({
    required Key key,
    required String titel,
    required String text,
    required String beruhigung,
  }) {
    final laeuft = st.startetGerade;
    if (_apple != null) {
      return _appleTafel(key: key, titel: titel, text: [text], kinder: [
        _hinweisKasten(beruhigung, warnend: false),
        const SizedBox(height: 16),
        _appleBuehnenKnopf(t(laeuft ? 'keyStoreTrying' : 'keyStoreRetry'),
            laeuft ? null : _nochmalStarten, haupt: true),
        if (st.schluesselspeicherAusweg) ..._speicherAusweg(laeuft: laeuft),
      ]);
    }
    return SingleChildScrollView(
      key: key,
      padding: const EdgeInsets.fromLTRB(28, 28, 28, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _schlossOben(),
          h2(titel),
          const SizedBox(height: 8),
          Text(text,
              style: mono(size: 12.5, weight: FontWeight.w300, color: p.muted, height: 1.6)),
          const SizedBox(height: 22),
          _hinweisKasten(beruhigung, warnend: false),
          const SizedBox(height: 14),
          outlineBtn(
              t(laeuft ? 'keyStoreTrying' : 'keyStoreRetry'),
              laeuft ? null : _nochmalStarten,
              padding: const EdgeInsets.all(13),
              weight: FontWeight.w500),
          if (st.schluesselspeicherAusweg) ..._speicherAusweg(laeuft: laeuft),
        ],
      ),
    );
  }

  /// Wartet darauf, dass ein Faktor das Fach oeffnet.
  ///
  /// Angeboten wird nur, was auch eingerichtet ist. Ein Knopf fuer einen
  /// Faktor, den es nicht gibt, waere hier besonders bitter: der Nutzer haelt
  /// einen Stick an das Telefon und wartet auf etwas, das nie kommt.
  ///
  /// Fingerabdruck und PIN fragt die App NICHT selbst ab und bekommt sie nie
  /// zu sehen — sie versucht nur, den Fachschluessel zu lesen, und die Abfrage
  /// zeigt das System.
  Widget gesperrtScreen() {
    if (_sperrHilfe) return _sperrHilfeScreen();
    final bio = st.hatFaktor(UnlockFactorKind.biometric);
    final pin = st.hatFaktor(UnlockFactorKind.deviceCredential);
    final stick = st.hatFaktor(UnlockFactorKind.hardwareKey);
    // Auch dann, wenn es nur das PANIK-WORT gibt (Fingerabdruck plus
    // Panik-Wort): dort wird es eingetippt. Welches der beiden hinter dem
    // Feld steht, sieht man dem Bildschirm nicht an (AppState
    // sperreBietetPasswort).
    final pw = st.sperreBietetPasswort;

    // Der erste Knopf traegt die Betonung. Welcher das ist, haengt davon ab,
    // was eingerichtet ist — ein blasser einziger Knopf saehe aus, als waere
    // er nicht gemeint.
    var ersterHervorgehoben = true;
    Widget knopf(String text, VoidCallback tun) {
      final hervor = ersterHervorgehoben;
      ersterHervorgehoben = false;
      if (_apple != null) {
        return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _appleBuehnenKnopf(text, tun, haupt: hervor));
      }
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: outlineBtn(text, tun,
            accent: hervor,
            padding: const EdgeInsets.all(13),
            weight: hervor ? FontWeight.w500 : FontWeight.w400),
      );
    }

    // KLEINES TELEFON MIT GROSSER SCHRIFT: der Satz zur Sperre fuellte den
    // ganzen Schirm, und zum Passwortfeld musste man bei jedem Entsperren erst
    // hinunterwischen (r10, 22.12.2026). Dort steht er deshalb UNTER dem Feld.
    final sicht = MediaQuery.of(context);
    // Mit 14 gemessen: der eigene Massstab hebt winzige Groessen an.
    final eng = sicht.size.height / (sicht.textScaler.scale(14) / 14) < 480;
    final erklaerung = Text(t("lockedSub"),
        key: const ValueKey('sperre-erklaerung'),
        style: mono(size: 12.5, weight: FontWeight.w300, color: p.muted, height: 1.6));

    if (_m3 != null) {
      return _m3Gesperrt(bio: bio, pin: pin, pw: pw, stick: stick, hinweise: [
        ..._einladungWartet('einladungslink_app.wartetSperre'),
        if (_teilen.wartend != null) ...[
          KeyedSubtree(
            key: const ValueKey('teilen-erst-entsperren'),
            child: _hinweisKasten(t('teilen_nach_bitdm.erstEntsperren'), warnend: false),
          ),
          const SizedBox(height: 14),
        ],
      ]);
    }
    if (_retro != null) {
      return _retroGesperrt(bio: bio, pin: pin, pw: pw, stick: stick, hinweise: [
        ..._einladungWartet('einladungslink_app.wartetSperre'),
        if (_einladungen.wartend != null) const SizedBox(height: 14),
        if (_teilen.wartend != null) ...[
          KeyedSubtree(
            key: const ValueKey('teilen-erst-entsperren'),
            child: _hinweisKasten(t('teilen_nach_bitdm.erstEntsperren'), warnend: false),
          ),
          const SizedBox(height: 14),
        ],
      ]);
    }
    if (_apple != null && appleHand) {
      return _handSperre(bio: bio, pin: pin, pw: pw, stick: stick, hinweise: [
        ..._einladungWartet('einladungslink_app.wartetSperre'),
        if (_einladungen.wartend != null) const SizedBox(height: 14),
        if (_teilen.wartend != null) ...[
          KeyedSubtree(
            key: const ValueKey('teilen-erst-entsperren'),
            child: _hinweisKasten(t('teilen_nach_bitdm.erstEntsperren'), warnend: false),
          ),
          const SizedBox(height: 14),
        ],
      ]);
    }
    if (_apple != null) {
      return _appleTafel(
          titel: t('locked'),
          textKey: const ValueKey('sperre-erklaerung'),
          text: [t('lockedSub'), t('n_sperre.empfangGesperrt')],
          kinder: [
            ..._einladungWartet('einladungslink_app.wartetSperre'),
            if (_einladungen.wartend != null) const SizedBox(height: 14),
            if (_teilen.wartend != null) ...[
              KeyedSubtree(
                key: const ValueKey('teilen-erst-entsperren'),
                child: _hinweisKasten(t('teilen_nach_bitdm.erstEntsperren'), warnend: false),
              ),
              const SizedBox(height: 14),
            ],
            if (lockFehler != null) ...[_angesagt(_hinweisKasten(lockFehler!)), const SizedBox(height: 14)],
            // Am Mac gibt es davon nur Touch ID und das App-Passwort. Im Thema "Glas"
            // steht hier, was eingerichtet ist: fehlte eine Art, waere ausgesperrt,
            // wer nur sie hat.
            if (bio) knopf(t('unlockBio'), _entsperreMitBiometrie),
            if (pin) knopf(t('unlockDevPin'), _entsperreMitGeraetePin),
            if (_sperreNurPasswort)
              KeyedSubtree(
                  key: const ValueKey('sperr-feld'),
                  child: Column(children: _appleSperrFeld()))
            else if (pw)
              knopf(t('unlockPw'), _fragePasswort),
            if (stick) ...[
              knopf(t('unlockStick'), _entsperreMitStick),
              _appleStickWeg(),
            ],
            if (!bio && !pin && !pw && !stick) _hinweisKasten(t('lockedNoFactor')),
            const SizedBox(height: 6),
            _appleTextKnopf(
                t(ersterHervorgehoben && !pw ? 'n_sperre.woerterKnopf' : 'n_sperre.anders'),
                _oeffneSperrHilfe,
                key: const ValueKey('sperre-anders')),
          ]);
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(28, 28, 28, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!eng) _schlossOben(),
          h2(t("locked")),
          if (!eng) ...[const SizedBox(height: 8), erklaerung],
          // AM RECHNER bleibt das Fenster oft stundenlang so stehen, und
          // nichts verriet, dass solange nichts ankommt.
          if (_imFenster) ...[
            const SizedBox(height: 8),
            Text(t('n_sperre.empfangGesperrt'),
                style: mono(size: 12.5, weight: FontWeight.w300, color: p.muted, height: 1.6)),
          ],
          // Ein Einladungslink wartet aufs Entsperren (home/einladungslink.dart).
          ..._einladungWartet('einladungslink_app.wartetSperre'),
          const SizedBox(height: 22),

          // GETEILT, WAEHREND DIE APP ZU WAR. Gefragt wird erst nach dem
          // Entsperren (home/teilen.dart); hier steht nur, dass es wartet —
          // nicht, was es ist.
          if (_teilen.wartend != null) ...[
            KeyedSubtree(
              key: const ValueKey('teilen-erst-entsperren'),
              child: _hinweisKasten(t('teilen_nach_bitdm.erstEntsperren'), warnend: false),
            ),
            const SizedBox(height: 14),
          ],

          if (lockFehler != null) ...[
            _angesagt(_hinweisKasten(lockFehler!)),
            const SizedBox(height: 14),
          ],

          if (bio) knopf(t('unlockBio'), _entsperreMitBiometrie),
          if (pin) knopf(t('unlockDevPin'), _entsperreMitGeraetePin),
          if (_sperreNurPasswort)
            // MIT SCHLUESSEL: die Meldung darueber kommt und geht. Ohne ihn
            // wurde das Feld jedes Mal neu gebaut, und die Eingabe riss ab.
            KeyedSubtree(
                key: const ValueKey('sperr-feld'),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: _sperrFeld()))
          else if (pw)
            knopf(t('unlockPw'), _fragePasswort),
          if (stick) ...[
            knopf(t('unlockStick'), _entsperreMitStick),
            Row(children: [
              Expanded(child: _wegKnopf(StickWeg.usb, t('stickUsb'))),
              const SizedBox(width: 8),
              Expanded(child: _wegKnopf(StickWeg.nfc, t('stickNfc'))),
            ]),
          ],
          if (!bio && !pin && !stick && !pw)
            // Kann nur passieren, wenn die Fachdatei kaputt ist. Ohne diesen
            // Hinweis stuende der Nutzer vor einem Bildschirm ohne Knopf.
            _hinweisKasten(t('lockedNoFactor')),

          // DER AUSWEG, IMMER DA. Bis 22.12.2026 gab es hier nichts fuer
          // jemanden, der sein Passwort vergessen oder am Telefon einen neuen
          // Finger angelegt hat: die Nachrichten lagen auf dem Geraet, die
          // zwoelf Woerter auf dem Zettel, und kein Weg fuehrte zusammen.
          const SizedBox(height: 14),
          KeyedSubtree(
            key: const ValueKey('sperre-anders'),
            child: outlineBtn(
                t(ersterHervorgehoben && !pw ? 'n_sperre.woerterKnopf' : 'n_sperre.anders'),
                _oeffneSperrHilfe,
                accent: ersterHervorgehoben && !pw,
                fontSize: 11,
                padding: const EdgeInsets.all(13),
                weight: FontWeight.w400),
          ),
          if (eng) ...[const SizedBox(height: 18), erklaerung],
        ],
      ),
    );
  }

  /// Ein Handy quer mit offener Tastatur: Platz fuer Feld und Knopf, mehr nicht.
  bool get _sperreKnapp {
    final mq = MediaQuery.of(context);
    return mq.viewInsets.bottom > 0 && mq.size.height - mq.viewInsets.bottom < 260;
  }

  /// Ob am Sperrbildschirm NUR ein Passwort weiterhilft. Dann steht das Feld
  /// gleich da: ein Knopf, der erst ein Fenster mit dem Feld oeffnet, ist am
  /// Rechner bei jedem Entsperren ein Klick zu viel.
  bool get _sperreNurPasswort =>
      st.sperreBietetPasswort &&
      !st.hatFaktor(UnlockFactorKind.biometric) &&
      !st.hatFaktor(UnlockFactorKind.deviceCredential) &&
      !st.hatFaktor(UnlockFactorKind.hardwareKey);

  /// Das Passwortfeld direkt auf dem Sperrbildschirm. Am Rechner und im
  /// Browser ist es vorgewaehlt ([_sorgeFuerFokus]); am Telefon nicht — dort
  /// klappte sonst bei jedem Oeffnen die Tastatur auf.
  List<Widget> _sperrFeld() => [
        _geheimFeld(pwCtl, t('pwHint'),
            feldKey: const ValueKey('sperre-passwort'),
            fokus: _pwFokus,
            // MIT DER TASTATUR ROLLT DER KNOPF MIT INS BILD, nicht nur das Feld: quer
            // lag "Entsperren" sonst dahinter.
            luftUnten: _sperreKnapp ? MediaQuery.textScalerOf(context).scale(13) * 1.6 + 60 : null,
            beiFertig: _entsperreMitFeld,
            beiAenderung: () {
              if (lockFehler != null) setState(() => lockFehler = null);
            }),
        if (!_sperreKnapp && t('pwUnlockHint').isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(t('pwUnlockHint'), style: mono(size: 11, color: p.dim, height: 1.5)),
        ],
        const SizedBox(height: 12),
        KeyedSubtree(
          key: _entsperrKnopf,
          child: outlineBtn(t(_oeffnetGerade ? 'n_sperre.laeuft' : 'unlock'),
              _oeffnetGerade ? null : _entsperreMitFeld,
              padding: const EdgeInsets.all(13), weight: FontWeight.w500),
        ),
      ];

  Future<void> _entsperreMitFeld() async {
    final eingabe = pwCtl.text;
    if (_oeffnetGerade || eingabe.isEmpty) return;
    pwCtl.clear();
    await _versucheEntsperren(() => st.entsperreMitPasswort(eingabe));
    // Danebengetippt: gleich weitertippen koennen, ohne Maus.
    if (mounted && st.gesperrt && _imFenster) _pwFokus.requestFocus();
    await _zeigeEntsperrKnopf();
  }

  /// DIE MELDUNG SCHIEBT ALLES NACH UNTEN: am Handy quer lag "Entsperren" danach
  /// hinter der Tastatur.
  Future<void> _zeigeEntsperrKnopf() async {
    if (!mounted || lockFehler == null || !_sperreKnapp) return;
    await WidgetsBinding.instance.endOfFrame;
    final knopf = _entsperrKnopf.currentContext;
    if (knopf == null || !knopf.mounted) return;
    await Scrollable.ensureVisible(knopf,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
  }

  // ------------------------------------------------------------ Der Ausweg

  void _oeffneSperrHilfe() {
    phraseCtl.clear();
    setState(() {
      _sperrHilfe = true;
      lockFehler = null;
      restoreFehler = null;
    });
  }

  void _schliesseSperrHilfe() {
    if (_oeffnetGerade) return;
    phraseCtl.clear();
    setState(() {
      _sperrHilfe = false;
      lockFehler = null;
      restoreFehler = null;
    });
  }

  /// Der Ausweg am Sperrbildschirm: die zwoelf Woerter, und ganz unten das
  /// Zuruecksetzen.
  ///
  /// KEIN HINTEREINGANG: die Woerter SIND das, was die Entsperr-Methoden
  /// schuetzen (AppState.entsperreMitWoertern). Wer sie hat, holt sich damit
  /// ohnehin auf jedem anderen Geraet die Identitaet.
  Widget _sperrHilfeScreen() {
    return SingleChildScrollView(
      key: const ValueKey('sperr-hilfe'),
      padding: const EdgeInsets.fromLTRB(22, 17, 22, 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          iconBtn('‹', _schliesseSperrHilfe),
          if (_apple == null) const SizedBox(width: 11),
          Expanded(child: h2(t('n_sperre.titel'), size: 24)),
        ]),
        const SizedBox(height: 12),
        Text(t('n_sperre.woerterText'),
            style: mono(size: 12.5, weight: FontWeight.w300, color: p.muted, height: 1.6)),
        const SizedBox(height: 16),
        ..._phrasenEingabe(_oeffneMitWoertern),
        const SizedBox(height: 18),
        outlineBtn(t(_oeffnetGerade ? 'n_sperre.laeuft' : 'n_sperre.woerterKnopf'),
            _oeffnetGerade ? null : _oeffneMitWoertern,
            padding: const EdgeInsets.all(14)),
        const SizedBox(height: 34),
        Container(height: 1, color: p.line),
        const SizedBox(height: 18),
        Text(t('n_sperre.resetTitel'),
            style: mono(size: 13, weight: FontWeight.w600, color: p.ink, height: 1.4)),
        const SizedBox(height: 6),
        Text(t('n_sperre.resetText'), style: mono(size: 12, color: p.muted, height: 1.6)),
        if (lockFehler != null) ...[
          const SizedBox(height: 12),
          _angesagt(_hinweisKasten(lockFehler!)),
        ],
        const SizedBox(height: 12),
        KeyedSubtree(
          key: const ValueKey('sperre-zuruecksetzen'),
          child: outlineBtn(t('n_sperre.resetKnopf'),
              _oeffnetGerade ? null : _setzeGeraetZurueck,
              accent: false,
              padding: const EdgeInsets.all(13),
              weight: FontWeight.w400),
        ),
      ]),
    );
  }

  Future<void> _oeffneMitWoertern() async {
    if (_oeffnetGerade) return;
    final woerter = _woerterAusEingabe();
    if (woerter == null) return;
    setState(() {
      _oeffnetGerade = true;
      lockFehler = null;
    });
    String? fehler;
    try {
      if (!await st.entsperreMitWoertern(woerter)) fehler = 'n_sperre.woerterFehler';
    } on InvalidRecoveryPhraseException {
      fehler = 'restoreChecksum';
    } on UnlockFailedException {
      fehler = 'n_sperre.woerterFremd';
    } on DatabaseUnlockException {
      fehler = 'n_sperre.datenKaputt';
    } on Object {
      fehler = 'n_sperre.woerterFehler';
    }
    if (!mounted) return;
    if (fehler == null) phraseCtl.clear();
    setState(() {
      _oeffnetGerade = false;
      if (fehler == null) _sperrHilfe = false;
      restoreFehler = fehler == null ? null : t(fehler);
    });
    if (_eigeneForm) fehler == null ? AppleHaptik.erfolg() : AppleHaptik.fehler();
    if (fehler == null && !st.gesperrt) {
      // LAEUFT EINE FERNLOESCHUNG, zaehlt nur ihr Balken, siehe
      // [_planeWoerterFrage]. Die Sperre laesst sich danach einrichten.
      if (st.fernloeschung.faellig != null) return st.verwirfNachweis();
      await _bieteNeueSperre(t(st.faktoren.isEmpty
          ? 'n_sperre.neuNachSchaden'
          : 'n_sperre.neuNachWoertern'));
    }
  }

  /// Nach dem Oeffnen: gleich eine Sperre einrichten, die der Nutzer auch
  /// aufbekommt — ein neues Passwort, auf Android auch den Fingerabdruck und
  /// die Geraetesperre, wenn es sie gab.
  ///
  /// [mitPasswort] false: das App-Passwort geht ja, ein neues waere hier nur
  /// eine Frage zu viel.
  Future<void> _bieteNeueSperre(String text, {bool mitPasswort = true}) async {
    final geraet = _nurAufAndroid || _glasHier
        ? [
            for (final e in neuEinrichten.entries)
              if (st.hatFaktor(e.key)) e.value
          ]
        : const <NeuEinrichten>[];
    final wahl = await showDialog<String>(
      context: context,
      builder: (ctx) => Rueckfrage(
        key: const ValueKey('neue-sperre'),
        backgroundColor: p.surf,
        title: Text(t('n_sperre.neuTitel'),
            style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
        content: SingleChildScrollView(
            child: Text(text, style: mono(size: 12.5, color: p.muted, height: 1.5))),
        actions: [
          TextButton(
              key: const ValueKey('neue-sperre-spaeter'),
              onPressed: () => Navigator.pop(ctx),
              child: Text(t('n_sperre.spaeter'))),
          for (final s in geraet)
            TextButton(
                key: ValueKey('neue-sperre-${s.zeile}'),
                onPressed: () => Navigator.pop(ctx, s.zeile),
                child: Text(t(s.knopf))),
          if (mitPasswort)
            TextButton(
                key: const ValueKey('neue-sperre-pw'),
                onPressed: () => Navigator.pop(ctx, 'pw'),
                child: Text(t('n_sperre.neuPasswort'))),
        ],
      ),
    );
    if (!mounted || st.gesperrt) return;
    switch (wahl) {
      case 'pw':
        await _richtePasswortEin(ersetzt: true);
      case 'bio' || 'devpin':
        await _richteNeuEin(zeilenArt[wahl]!);
      default:
        // Der Beleg aus den Woertern bleibt nicht liegen, bis zufaellig
        // jemand anders die Einstellungen oeffnet.
        st.verwirfNachweis();
    }
  }

  /// Der letzte Ausweg: alles auf diesem Geraet loeschen. ZWEI RUECKFRAGEN —
  /// die erste sagt, was weg ist, die zweite, dass es endgueltig ist.
  Future<void> _setzeGeraetZurueck() async {
    Future<bool> frage(String titel, String text, String ja, Key key,
            {bool endgueltig = false}) async =>
        await showDialog<bool>(
          context: context,
          builder: (ctx) => Rueckfrage(
            key: key,
            warnend: endgueltig,
            backgroundColor: p.surf,
            title: Text(titel, style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
            content: SingleChildScrollView(
                child: Text(text, style: mono(size: 12.5, color: p.muted, height: 1.5))),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(t('cancel'))),
              TextButton(
                  key: const ValueKey('zuruecksetzen-ja'),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(ja, style: TextStyle(color: p.tintInk))),
            ],
          ),
        ) ??
        false;

    if (!await frage(t('n_sperre.reset1Titel'), t('n_sperre.reset1Text'),
        t('n_sperre.weiter'), const ValueKey('zuruecksetzen-1'))) {
      return;
    }
    if (!mounted ||
        !await frage(t('n_sperre.reset2Titel'), t('n_sperre.reset2Text'),
            t('n_sperre.reset2Ja'), const ValueKey('zuruecksetzen-2'), endgueltig: true)) {
      return;
    }
    if (!mounted || !st.gesperrt || _oeffnetGerade) return;
    setState(() {
      _oeffnetGerade = true;
      lockFehler = null;
    });
    final sprache = lang;
    try {
      await _loescheInRuhe();
    } on Object {
      if (!mounted) return;
      _oeffnetGerade = false;
      _sperrHilfe = false;
      lang = sprache;
      _setzeMeldetexte();
      _zeigeLoeschenGescheitert();
      return;
    }
    if (!mounted) return;
    _oeffnetGerade = false;
    _sperrHilfe = false;
    phraseCtl.clear();
    // Hier loescht der Nutzer selbst: der Satz danach kommt in seiner Sprache,
    // nicht in der des Geraets ([_wieFrischInstalliert]).
    lang = sprache;
    _setzeMeldetexte();
    _zeigeGeloescht();
    _sagObRestBlieb();
  }

  /// Null: der Titel, den das Thema seinen Dialogen gibt, fett wie bei Apple.
  TextStyle? get _dialogTitel => _eigeneForm ? null : doto(size: 17, color: p.ink);

  Future<void> _entsperreMitBiometrie() =>
      _versucheEntsperren(st.entsperreMitBiometrie, systemFragt: true);

  /// iPhone: BEIM OEFFNEN FRAGT FACE ID EINMAL VON SELBST, wie bei jeder App damit. Nach
  /// "Abbrechen" oder einem fremden Gesicht nur noch auf Tipp, und dann ohne Meldung: den
  /// Dialog hat der Nutzer ja gerade gesehen.
  ///
  /// ERST, WENN HOME DIE SPERRE KENNT ([_warGesperrt]): beim Zurueckkommen geht die Datenbank
  /// womoeglich gerade erst zu.
  void _frageBioVonSelbst() {
    if (!_bioFaellig || !_aufIphone || !_warGesperrt || !st.gesperrt || _oeffnetGerade) return;
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return;
    _bioFaellig = false;
    if (_sperrHilfe ||
        !st.hatFaktor(UnlockFactorKind.biometric) ||
        st.ungueltigeFaktoren.contains(UnlockFactorKind.biometric)) {
      return;
    }
    unawaited(_versucheEntsperren(st.entsperreMitBiometrie, leise: true, systemFragt: true));
  }

  Future<void> _entsperreMitGeraetePin() =>
      _versucheEntsperren(st.entsperreMitGeraetePin, systemFragt: true);

  /// Fragt das App-Passwort ab und versucht damit zu oeffnen.
  Future<void> _fragePasswort() async {
    // Ein neuer Versuch: der Fehler des letzten steht nicht mehr darueber,
    // auch nicht, wenn dieser abgebrochen wird (QA-Bericht vom 18.11.2026).
    setState(() => lockFehler = null);
    pwCtl.clear();
    final ok = await _frageGeheimnis(
        titel: t('unlockPw'), ctl: pwCtl, hinweis: t('pwUnlockHint'));
    if (ok != true || !mounted) return;
    final eingabe = pwCtl.text;
    pwCtl.clear();
    await _versucheEntsperren(() => st.entsperreMitPasswort(eingabe));
  }

  /// Was man beim Entsperren fuehlt.
  ///
  /// ES HAENGT NUR AN DEM, WAS AUF DEM SCHIRM STEHT ([lockFehler]) und nie daran, WAS geschah:
  /// nach dem PANIK-WORT, einer stillen Loeschung und einer Fernloeschung tippt das Geraet
  /// genau wie nach dem richtigen Passwort. Anders waere es ein Hinweis fuer den, der es dabei
  /// in der Hand haelt (test/oberflaeche/apple_haptik_test.dart).
  ///
  /// [imThema] VOR DEM VERSUCH FRAGEN: mit dem Panik-Wort ist auch das gewaehlte Thema geloescht,
  /// und danach bliebe das Geraet stumm.
  void _fuehleEntsperrt({required bool imThema}) {
    if (!imThema) return;
    lockFehler == null ? AppleHaptik.erfolg() : AppleHaptik.fehler();
  }

  /// [systemFragt]: Finger, Gesicht oder die PIN des Geraets. Dort tippt das System selbst.
  Future<void> _versucheEntsperren(Future<bool> Function() tun,
      {bool leise = false, bool systemFragt = false}) async {
    if (_oeffnetGerade) return;
    final imThema = _eigeneForm;
    setState(() {
      lockFehler = null;
      _oeffnetGerade = true;
    });
    var offen = false, abgebrochen = false;
    try {
      final ok = await tun();
      offen = ok;
      // NACH DEM PANIK-PASSWORT KEIN FEHLERTEXT. Die App ist dann geloescht
      // und soll aussehen wie frisch installiert (AppState._entsperreMit);
      // bis 22.11.2026 stand "Entsperren fehlgeschlagen" danach noch auf dem
      // Einrichtungsbildschirm — ein Hinweis fuer den, der zugesehen hat.
      if (!ok && !leise && mounted && st.hatIdentitaet) {
        setState(() => lockFehler = t('unlockFailed'));
      }
    } on EntsperrenAbgebrochen {
      // Er weiss, was er getan hat.
      abgebrochen = true;
    } on UnlockFailedException {
      // ABSICHTLICH OHNE GRUND: falsches Passwort, abgebrochene Anmeldung und
      // beschaedigtes Fach sollen von aussen gleich aussehen. Ein Fehler, der
      // sie unterscheidet, ist ein Hinweis fuer jeden, der Passwoerter
      // durchprobiert. Beim Stick ist es umgekehrt — siehe _stickMeldung.
      if (mounted && !leise) setState(() => lockFehler = t('unlockFailed'));
    } catch (e) {
      if (mounted) setState(() => lockFehler = _stickMeldung(e));
    } finally {
      _oeffnetGerade = false;
      if (mounted) setState(() {});
    }
    if (!systemFragt && !abgebrochen) _fuehleEntsperrt(imThema: imThema);
    if (offen) await _nachEntsperren();
  }

  /// Offen, aber der Fingerabdruck oder die Geraetesperre gilt nicht mehr:
  /// gleich anbieten, sie neu einzurichten. Sonst scheitern sie beim naechsten
  /// Mal wieder.
  Future<void> _nachEntsperren() async {
    if (!mounted || st.gesperrt || st.fernloeschung.faellig != null) return;
    final art = neuEinrichten.keys.where(st.ungueltigeFaktoren.contains).firstOrNull;
    if (art == null) return;
    await _bieteNeueSperre(t(neuEinrichten[art]!.offen),
        mitPasswort: !st.hatFaktor(UnlockFactorKind.passphrase));
  }

  /// Verlangt eine FRISCHE Anmeldung, bevor etwas Folgenreiches passiert: die
  /// Sperre aendern (seit 18.10.2026 auch einen Faktor HINZUFUEGEN, siehe
  /// [methodAct]), die Fernloeschung aufhalten oder umstellen, die zwoelf
  /// Woerter oder ihre Teile zeigen.
  ///
  /// EIN OFFENER BILDSCHIRM IST KEIN AUSWEIS. Wer das entsperrte Telefon
  /// einen Moment in der Hand hat, soll damit weder die Sperre abschalten
  /// noch die Woerter abfotografieren koennen.
  ///
  /// Ohne eingerichteten Faktor gibt es nichts, womit man sich ausweisen
  /// koennte; dann fragt die App nur nach, wenn [frage] gesetzt ist.
  /// Rueckgabe: ob weitergemacht werden darf.
  /// [ja] und [nein]: eigene Woerter fuer die beiden Knoepfe dieser Frage.
  /// [melde]: wer noch ein Fenster offen hat, sagt darin, woran es lag. Der Streifen am
  /// unteren Rand laege dahinter.
  Future<bool> frischBestaetigt(
      {String? frage, String? ja, String? nein, void Function(String)? melde}) async {
    final sag = melde ?? _hinweis;
    if (!st.brauchtFrischeAnmeldung) {
      if (frage == null) return true;
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => Rueckfrage(
          key: const ValueKey('nachfrage'),
          title: Text(t('confirmTitle')),
          content: Text(frage, style: mono(size: 12, color: p.muted, height: 1.5)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(nein ?? t('cancel'))),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(ja ?? t('confirmYes'))),
          ],
        ),
      );
      return ok == true;
    }
    // Nur, was hier auch geht — am Rechner bleibt vom Faktor-Satz nur das
    // Passwort (siehe [_faktorGehtHier]). Und nur, was als Ausweis taugt: ein
    // Faktor, der seit dem letzten Entsperren dazukam, zaehlt erst nach dem
    // naechsten (AppState.kannNachweisen) — sonst stellte sich jeder, der
    // einen anlegen kann, den Ausweis selbst aus.
    final hier = zugriffsZeilen.where(_faktorGehtHier).toList();
    final arten = [
      for (final k in hier)
        if (st.kannNachweisen(zeilenArt[k]!) &&
            !st.ungueltigeFaktoren.contains(zeilenArt[k]!))
          k,
      // DIE ZWOELF WOERTER, wenn der Nutzer mit ihnen hereinkam oder der
      // Fingerabdruck nicht mehr gilt: dann kann er vielleicht gar keinen
      // Faktor vorlegen und kaeme sonst nie an eine neue Sperre.
      if (st.mitWoerternOffen || st.ungueltigeFaktoren.isNotEmpty)
        'n_sperre.nachweisWoerter',
    ];
    if (arten.isEmpty) {
      final nurNeue = hier.any((k) => st.hatFaktor(zeilenArt[k]!));
      sag(t(nurNeue ? 'freshAuthNew' : 'freshAuthNone'));
      return false;
    }
    var wahl = arten.first;
    if (arten.length > 1) {
      final gewaehlt = await showDialog<String>(
        context: context,
        builder: (ctx) => Auswahl(
          title: Text(t('freshAuthTitle')),
          children: [
            for (final k in arten)
              SimpleDialogOption(
                key: ValueKey('frisch-$k'),
                onPressed: () => Navigator.pop(ctx, k),
                child: Text(t(k), style: mono(size: 13, color: p.ink)),
              ),
          ],
        ),
      );
      if (gewaehlt == null || !mounted) return false;
      wahl = gewaehlt;
    }
    if (wahl == 'n_sperre.nachweisWoerter') return _bestaetigeMitWoertern(sag);
    // FALSCH SPUERT MAN, richtig nicht: danach geht es gleich weiter. Nach dem Panik-Wort also
    // auch nichts, wie nach dem richtigen.
    void falsch() {
      if (_eigeneForm && const {UnlockFactorKind.passphrase, UnlockFactorKind.hardwareKey}
          .contains(zeilenArt[wahl])) {
        AppleHaptik.fehler();
      }
      sag(t('unlockFailed'));
    }

    try {
      final bool? ok;
      switch (zeilenArt[wahl]!) {
        case UnlockFactorKind.biometric:
          ok = await st.bestaetigeMitBiometrie();
        case UnlockFactorKind.deviceCredential:
          ok = await st.bestaetigeMitGeraetePin();
        case UnlockFactorKind.passphrase:
          pwCtl.clear();
          final eingegeben = await _frageGeheimnis(
              titel: t('freshAuthTitle'),
              ctl: pwCtl,
              frage: frage,
              hinweis: t('freshAuthPw'),
              tun: ja ?? t('n_notfall.bestaetigen'),
              lassen: nein);
          final pw = pwCtl.text;
          pwCtl.clear();
          if (eingegeben != true || !mounted) return false;
          ok = await st.bestaetigeMitPasswort(pw);
        case UnlockFactorKind.hardwareKey:
          ok = await _mitStickPin(
              (pin) => st.bestaetigeMitStick(weg: stickWeg, pin: pin));
          if (ok == null) return false;
      }
      // NACH DEM PANIK-WORT KEIN WORT: "Entsperren fehlgeschlagen" ueber einer
      // frisch aussehenden App verriete, dass gerade etwas geschah.
      if (ok != true && st.hatIdentitaet) falsch();
      return ok == true;
    } on EntsperrenAbgebrochen {
      return false;
    } on AnmeldungFehlgeschlagen catch (e) {
      if (!e.abgebrochen) sag(t(e.grund));
      return false;
    } on UnlockFailedException {
      falsch();
      return false;
    } catch (e) {
      sag(_stickMeldung(e));
      return false;
    } finally {
      stickPinCtl.clear();
    }
  }

  /// Die frische Anmeldung mit den zwoelf Woertern (siehe [frischBestaetigt]).
  Future<bool> _bestaetigeMitWoertern(void Function(String) sag) async {
    phraseCtl.clear();
    // Wie auf 'phrase': kein Bildschirmfoto, solange sie im Feld stehen.
    await st.geheimnisSichtbar(true);
    try {
      if (!mounted) return false;
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => Rueckfrage(
          key: const ValueKey('nachweis-woerter'),
          backgroundColor: p.surf,
          // Wie in [_frageGeheimnis].
          scrollable: true,
          insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 8),
          title: Text(t('n_sperre.nachweisWoerter'), style: _dialogTitel),
          content: Feldname(t('restoreHint'), TextField(
            autofillHints: ausfuellen,
            controller: phraseCtl,
            maxLines: 4,
            autofocus: true,
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            style: mono(size: 14, color: p.ink, height: 1.5),
            decoration: InputDecoration(
                hintText: t('restoreHint'), hintStyle: mono(size: 13, color: p.dim)),
          )),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(t('cancel'), style: mono(size: 12, color: p.dim))),
            TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(t('n_sperre.weiter'),
                    style: mono(size: 12, color: p.accLight))),
          ],
        ),
      );
      if (ok != true || !mounted) return false;
      final woerter = _woerterAusEingabe();
      if (woerter == null) {
        sag(restoreFehler ?? t('unlockFailed'));
        return false;
      }
      if (await st.bestaetigeMitWoertern(woerter)) return true;
      sag(t('n_sperre.woerterFremd'));
      return false;
    } on InvalidRecoveryPhraseException {
      sag(t('restoreChecksum'));
      return false;
    } catch (_) {
      sag(t('unlockFailed'));
      return false;
    } finally {
      phraseCtl.clear();
      restoreFehler = null;
      await st.geheimnisSichtbar(false);
    }
  }

  /// Entsperrt mit dem Stick, und fragt nach der PIN, wenn er eine verlangt.
  Future<void> _entsperreMitStick() async {
    final imThema = _eigeneForm;
    setState(() => lockFehler = null);
    try {
      final ok = await _mitStickPin(
          (pin) => st.entsperreMitStick(weg: stickWeg, pin: pin));
      if (ok == false && mounted) setState(() => lockFehler = t('unlockFailed'));
      if (ok != null) _fuehleEntsperrt(imThema: imThema);
      if (ok == true) await _nachEntsperren();
    } catch (e) {
      if (mounted) setState(() => lockFehler = _stickMeldung(e));
      _fuehleEntsperrt(imThema: imThema);
    } finally {
      stickPinCtl.clear();
    }
  }

  /// Bedient den Stick und fragt die PIN nach, wenn er sie verlangt — oder
  /// wenn sie falsch war. Rueckgabe: was [tun] meldet, oder null, wenn der
  /// Nutzer die PIN-Abfrage abbricht.
  ///
  /// NIE STILL EIN ZWEITES MAL. Vorher blieb eine falsche PIN im Feld stehen,
  /// und das naechste Antippen von "Mit Schluessel oeffnen" schickte sie
  /// ungefragt wieder — jeder Druck kostete einen der acht Versuche, nach
  /// denen sich der Stick endgueltig sperrt. Jetzt wird nach jedem
  /// Fehlversuch neu gefragt, mit der Zahl der verbleibenden Versuche.
  Future<bool?> _mitStickPin(Future<bool> Function(String? pin) tun) async {
    String? pin;
    while (true) {
      String? meldung;
      try {
        return await tun(pin);
      } on StickPinNoetigException {
        meldung = null;
      } on PinFalschException catch (e) {
        // Bei null Versuchen ist der Stick zu — fragen hilft dann nicht mehr.
        if (e.verbleibend == 0) rethrow;
        meldung = _stickMeldung(e);
      } finally {
        pin = null;
        stickPinCtl.clear();
      }
      if (!mounted) return null;
      final ok = await _frageGeheimnis(
          titel: t('stickPinLabel'),
          ctl: stickPinCtl,
          hinweis: meldung == null
              ? t('stickPinHint')
              : '$meldung\n\n${t('stickPinHint')}',
          ansagen: meldung != null,
          nurZahlen: true);
      pin = stickPinCtl.text;
      stickPinCtl.clear();
      if (ok != true || pin.isEmpty || !mounted) return null;
    }
  }

  /// Fragt ein Geheimnis ab, ohne es irgendwo abzulegen.
  Future<bool?> _frageGeheimnis({
    required String titel,
    required TextEditingController ctl,
    required String hinweis,
    bool nurZahlen = false,
    // In [hinweis] steht, woran der letzte Versuch lag.
    bool ansagen = false,
    // Beim Nachweis mitten in der App ist nichts zu entsperren.
    String? tun,
    // Worum es geht, und ein eigenes Wort statt "Abbrechen".
    String? frage,
    String? lassen,
  }) {
    Widget satz(Color farbe) {
      final text = Text(hinweis, style: mono(size: 11, color: farbe, height: 1.5));
      return ansagen ? _angesagt(text) : text;
    }

    // AUF DEM iPHONE EIN BLATT mit den Knoepfen oben: quer mit Tastatur war das Feld in der
    // Mitte halb abgeschnitten. Hat "Abbrechen" hier ein eigenes Wort, bleibt es bei der
    // Rueckfrage: das X sagte es nicht.
    if (_apple != null && appleHand && lassen == null) {
      return zeigeBogen<bool>(
        context: context,
        builder: (ctx) => HandBogen(
          titel: titel,
          schliessen: t('cancel'),
          zu: () => Navigator.of(ctx).pop(false),
          haken: (
            name: tun ?? t('unlock'),
            tun: () => Navigator.of(ctx).pop(true),
            key: const ValueKey('geheimnis-fertig'),
          ),
          kinder: [
            if (frage != null) ...[
              Text(frage, style: mono(size: 12, color: p.muted, height: 1.5)),
              const SizedBox(height: 14),
            ],
            _nacktesGeheimFeld(ctl, nurZahlen ? '' : t('pwHint'),
                autofokus: true,
                nurZahlen: nurZahlen,
                beiFertig: () => Navigator.of(ctx).pop(true)),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: satz(p.muted),
            ),
          ],
        ),
      );
    }
    return showDialog<bool>(
      context: context,
      builder: (ctx) => Rueckfrage(
        backgroundColor: p.surf,
        // DIE UEBERSCHRIFT ROLLT MIT, und der Rand oben und unten ist schmal:
        // quer mit Tastatur bleiben 160 dp, und Titel und Knoepfe nahmen sie
        // ganz. Das Passwort tippte man blind (22.12.2026).
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 8),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: p.line)),
        title: Text(titel, style: _dialogTitel),
        content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: _apple == null ? CrossAxisAlignment.center : CrossAxisAlignment.start,
            children: [
          if (frage != null) ...[
            Text(frage, style: mono(size: 12, color: p.muted, height: 1.5)),
            const SizedBox(height: 10),
          ],
          // KEINE PUNKTE ALS PLATZHALTER: "••••••" im leeren Feld sah aus wie
          // ein schon eingetragenes Passwort (Erstnutzer, 22.12.2026).
          _nacktesGeheimFeld(ctl, nurZahlen ? '' : t('pwHint'),
              autofokus: true,
              nurZahlen: nurZahlen,
              beiFertig: () => Navigator.of(ctx).pop(true)),
          const SizedBox(height: 10),
          satz(p.dim),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(lassen ?? t('cancel'), style: mono(size: 12, color: p.dim))),
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child:
                  Text(tun ?? t('unlock'), style: mono(size: 12, color: p.accLight))),
        ],
      ),
    );
  }

  // Die PIN DES STICKS (nicht die des Telefons) fragt [_mitStickPin] ab. Sie
  // verlaesst das Telefon nie im Klartext: uebertragen werden die ersten 16
  // Byte ihres SHA-256, und auch die nur verschluesselt.

  // ---- WIEDERHERSTELLEN ----
  //
  // DIESEN BILDSCHIRM GAB ES BIS ZUM 25.07.2026 NICHT — waehrend der
  // Bildschirm mit den zwoelf Woertern sagte, sie seien "der einzige Weg
  // zurueck, wenn dieses Telefon verloren, kaputt oder geloescht ist".
  //
  // Der Kern konnte es die ganze Zeit (restoreIdentity), AppState auch
  // (identitaetWiederherstellen), die Pruefung ebenfalls. Nur der Weg dorthin
  // fehlte. Wer sein Telefon verlor und die Woerter brav aufgeschrieben hatte,
  // stand auf dem neuen vor einer App, die sie nirgends annahm.
  //
  // WARUM JEDES WORT EINZELN GEPRUEFT WIRD
  // "Phrase ungueltig" hilft bei zwoelf Woertern niemandem — man weiss nicht,
  // welches. Hier wird jedes Wort gegen die Liste gehalten und das falsche
  // hervorgehoben. Bei etwas, das ueber den Verlust der Identitaet
  // entscheidet, ist das kein Feinschliff.

  /// Dasselbe in "Liquid Glass" und "Glas": Einstecken oder Auflegen.
  Widget _appleStickWeg() => IgnorePointer(
        ignoring: stickSchritt != null,
        child: _appleSegmente(
            [for (final w in const [StickWeg.usb, StickWeg.nfc]) w.name],
            [t('stickUsb'), t('stickNfc')],
            stickWeg.name,
            (k) => setState(() => stickWeg = StickWeg.values.byName(k))),
      );

  Widget _wegKnopf(StickWeg weg, String beschriftung) {
    final an = stickWeg == weg;
    return GestureDetector(
      onTap: stickSchritt != null ? null : () => setState(() => stickWeg = weg),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        alignment: Alignment.center,
        decoration: _deko(
            color: an ? p.tint : p.surf2,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: an ? p.tintLine : p.line)),
        child: Text(gross(beschriftung),
            style: mono(
                size: 11,
                weight: FontWeight.w500,
                color: an ? p.tintInk : p.dim,
                spacing: 1.2)),
      ),
    );
  }
}
