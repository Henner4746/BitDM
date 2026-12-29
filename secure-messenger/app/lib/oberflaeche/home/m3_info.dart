// m3_info.dart — das Thema "Material": die Blaetter ueber einen Kontakt, eine Gruppe und ein
// Mitglied, und wen man in eine Gruppe oder Liste aufnimmt.
//
// Teil von home.dart (part). NUR DAS AUSSEHEN. Was die Knoepfe tun, steht weiter in
// verschluesselung.dart, schluessel_pruefung.dart, spitznamen.dart, gruppen.dart und
// gruppen_mitglied.dart.
//
// AUFGEBAUT WIE DIE KONTAKTKARTE VON ANDROID: Bild und Name gross in der Mitte, darunter Zeilen in
// Gruppen, was wegnimmt, am Ende und rot.
part of '../home.dart';

extension _M3Info on _HomeState {
  // ---- Bausteine fuer Blaetter ----

  /// Eine Zeile in einem Blatt. DAS BLATT IST SCHON EINE STUFE HELLER als die Seite: mit der Farbe
  /// der Seitenkarten sah man ihre Zeilen kaum.
  Color get _m3BlattKarte =>
      _m3!.dunkel ? _m3!.s.surfaceContainerHigh : _m3!.s.surfaceContainerLowest;

  /// Der Inhalt eines hohen Blatts. [zu]: der Knopf zum Schliessen, wo es keinen Griff hat. ER STEHT
  /// UEBER DEM LAUF, nicht darauf: sonst deckte er beim Rollen die Knoepfe am rechten Rand zu.
  Widget _m3BlattInhalt({VoidCallback? zu, required List<Widget> kinder}) =>
      Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (zu != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: M3Symbolknopf('xmark', t('close'), zu,
                  key: const ValueKey('blatt-schliessen'), grund: _m3!.s.surfaceContainerHighest),
            ),
          ),
        Flexible(
          child: SingleChildScrollView(
            key: const ValueKey('blatt-lauf'),
            padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + _m3Unten),
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: kinder),
          ),
        ),
      ]);

  /// Oben in der Mitte: das Bild gross, der Name, und was darunter gehoert.
  Widget _m3InfoKopf(Widget bild, String titel,
          {bool titelIstId = false, List<Widget> unter = const []}) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: Column(children: [
          ExcludeSemantics(child: bild),
          const SizedBox(height: 16),
          Semantics(
            container: true,
            header: true,
            child: DefaultTextStyle.merge(
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              child: M3Worte(titel,
                  stil: _alsKennung(M3Schrift.kopfKlein(_m3!.s.onSurface), wenn: titelIstId)),
            ),
          ),
          ...unter,
        ]),
      );

  /// Zeilen auf einer Flaeche, mit [titel] darueber und [fuss] darunter.
  Widget _m3InfoGruppe({String? titel, required List<Widget> zeilen, String? fuss, Key? fussKey}) => Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (titel != null) _m3Ueberschrift(titel),
          ..._m3Gruppiert(zeilen),
          if (fuss != null) _m3Fuss(fuss, key: fussKey),
        ]),
      );

  /// Der Satz unter einer Gruppe, eingerueckt wie die Schrift darin.
  Widget _m3Fuss(String s, {Key? key}) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Text(s, key: key, style: M3Schrift.textMittel(_m3!.s.onSurfaceVariant)));

  /// Eine Zeile: [zeichen] oder [vorn] links, [text] mit [unter] darunter, [wert] oder [rechts] am
  /// Ende, [darunter] ueber die ganze Breite.
  Widget _m3InfoZeile(String text,
      {String? unter,
      String? wert,
      String? zeichen,
      Widget? vorn,
      Widget? rechts,
      Widget? darunter,
      VoidCallback? tun,
      bool warnend = false,
      Color? farbe,
      Key? key,
      Key? textKey}) {
    final f = _m3!, s = f.s;
    final schrift = warnend ? f.warnText : s.onSurface;
    // BEI GROSSER SCHRIFT STEHT DER KNOPF DARUNTER: sonst blieb dem Namen eine Silbe je Zeile.
    final knopfDrunter = rechts != null && _grosseSchrift;
    final wertDrunter = wert != null && _grosseSchrift;
    final zeile = Row(children: [
      if (zeichen != null) ...[M3Zeichen(zeichen, farbe: warnend ? schrift : s.onSurfaceVariant), const SizedBox(width: 16)],
      if (vorn != null) ...[vorn, const SizedBox(width: 16)],
      Expanded(
        child: Padding(
            padding: EdgeInsets.symmetric(vertical: (unter ?? '').isEmpty ? 0 : 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              M3Worte(text, textKey: textKey, stil: _zeilenTitel.copyWith(color: schrift)),
              if (unter != null && unter.isNotEmpty)
                Text(unter, style: M3Schrift.textMittel(s.onSurfaceVariant)),
              if (wertDrunter) Text(wert, style: M3Schrift.textMittel(s.onSurfaceVariant)),
            ])),
      ),
      if (wert != null && !wertDrunter) ...[
        const SizedBox(width: 16),
        // SO BREIT WIE ER IST: teilte er sich den Platz mit dem Namen, braeche
        // "Lesebestätigungen" mitten im Wort um.
        ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 128),
            child: Text(wert,
                textAlign: TextAlign.end, style: M3Schrift.textMittel(s.onSurfaceVariant))),
      ],
      if (rechts != null && !knopfDrunter) ...[const SizedBox(width: 8), rechts],
    ]);
    final fertig = _m3Zeile(
        darunter == null && !knopfDrunter
            ? zeile
            : Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  zeile,
                  if (knopfDrunter) rechts,
                  if (darunter != null) ...[const SizedBox(height: 8), darunter],
                ]),
              ),
        tun,
        farbe: farbe ?? _m3BlattKarte);
    return key == null ? fertig : KeyedSubtree(key: key, child: fertig);
  }

  /// Eine Zeile mit Schalter, wie [toggleRow], in der Farbe der Blaetter.
  Widget _m3InfoSchalter(String text, String unter, bool an, VoidCallback um, {Key? key}) => Semantics(
        key: key,
        toggled: an,
        enabled: true,
        container: true,
        child: _m3Zeile(
            Row(children: [
              Expanded(child: settingHead(text, unter)),
              const SizedBox(width: 16),
              M3Schalter(an: an),
            ]), () {
          AppleHaptik.auswahl();
          um();
        }, knopf: false, farbe: _m3BlattKarte),
      );

  /// Zwischen zwei Reihen Chips oder Knoepfe. Sonst haelt sie ihre Tippflaeche von 48 auseinander,
  /// bei grosser Schrift sind sie selbst so hoch.
  double get _m3ReihenLuft => _grosseSchrift ? 8 : 0;

  /// Wie lange Nachrichten bleiben. CHIPS UND KEINE KNOPFGRUPPE: fuenf Worte passen auf keinem
  /// Telefon in eine Reihe, und untereinander naehmen sie das halbe Blatt.
  Widget _m3Fristwahl(String jetzt, ValueChanged<String> waehle, {Key? key}) {
    const arten = ['std', 'off', '1h', '24h', '7d'];
    final namen = [t('chatFristStd'), t('off'), t('h1'), t('h24'), t('d7')];
    return Wrap(key: key, spacing: 8, runSpacing: _m3ReihenLuft, children: [
      for (final (i, a) in arten.indexed)
        M3Chip(namen[i], an: jetzt == a, onTap: () => waehle(a)),
    ]);
  }

  /// Ein kleiner Knopf in einem Blatt, mit Zeichen.
  Widget _m3BlattKnopf(String text, VoidCallback? tun, String zeichen, {Key? key, M3Art art = M3Art.getoent}) =>
      M3Knopf(gross(text), tun, key: key, ansage: text, art: art, zeichen: zeichen);

  /// Zwei oder drei kleine Knoepfe in der Mitte, die umbrechen duerfen.
  Widget _m3Knopfreihe(List<Widget> knoepfe) =>
      Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: _m3ReihenLuft, children: knoepfe);

  // ---- Name fuer dich ----

  /// Der Name (oder dass es keinen gibt), der Knopf dafuer, und wer ihn sieht.
  Widget _m3NamensGruppe(String id) {
    final name = st.spitznameVon(id);
    return KeyedSubtree(
      key: const ValueKey('spitzname-bereich'),
      child: _m3InfoGruppe(
        titel: t('spitznamen.titel'),
        fuss: spitznamenHinweis(id),
        zeilen: [
          _m3InfoZeile(name ?? t('spitznamen.keiner'),
              textKey: const ValueKey('spitzname-anzeige'),
              rechts: _m3BlattKnopf(t(name == null ? 'spitznamen.geben' : 'spitznamen.aendern'),
                  () => _spitznamenDialog(id), 'pencil')),
        ],
      ),
    );
  }

  /// "Geprüft", mit dem Siegel davor.
  Widget _m3GepruefMarke({Key? key}) {
    final s = _m3!.s;
    return Container(
      key: key,
      padding: const EdgeInsetsDirectional.fromSTEB(8, 6, 12, 6),
      decoration: ShapeDecoration(color: s.primaryContainer, shape: const StadiumBorder()),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        ExcludeSemantics(child: M3Zeichen('checkmark.seal.fill', kasten: 20, farbe: s.onPrimaryContainer)),
        const SizedBox(width: 6),
        Flexible(
          child: Text(gross(t('schluessel_pruefung.abzeichen')),
              style: M3Schrift.wortGross(s.onPrimaryContainer)),
        ),
      ]),
    );
  }

  // ---- Kontakt ----

  /// Das Blatt hinter dem Namen im Chatkopf ([_Verschluesselung.encSheet]).
  Widget _m3ChatInfo() {
    final cid = chat ?? c1;
    final name = st.spitznameVon(cid);
    void zu() => setState(() => sheet = false);
    return scrim(
      titel: t('barrierefreiheit_semantik.chatInfo'),
      onTapOutside: zu,
      _m3HohesBlatt(_m3BlattInhalt(zu: zu, kinder: [
        _m3InfoKopf(_m3Bild(cid, 96), kontaktTitel(cid), titelIstId: name == null, unter: [
          if (name != null)
            Text(kurzId(cid), style: _alsKennung(M3Schrift.textMittel(_m3!.s.onSurfaceVariant))),
          if (st.istGeprueft(cid)) ...[
            const SizedBox(height: 12),
            _m3GepruefMarke(key: const ValueKey('blatt-geprueft-kopf')),
          ],
        ]),
        _m3NamensGruppe(cid),
        _m3InfoGruppe(titel: t('n_apple.nachrichten'), zeilen: [
          // JE UNTERHALTUNG, wie bei Signal. "Standard" folgt den Einstellungen und sagt gleich,
          // was dort steht.
          _m3InfoZeile(t('selfDestruct'),
              zeichen: 'timer',
              unter: _chatFristSchluessel(cid) != 'std'
                  ? null
                  : t('n_apple.standardMit')
                      .replaceFirst('{frist}', _klein(fristText(st.einstellungen.messageLifetime))),
              darunter: _m3Fristwahl(
                  _chatFristSchluessel(cid),
                  (v) => unawaited(_stelleFristUm(
                      cid, v == 'std' ? null : (_fristen[v] ?? Duration.zero))))),
          _m3InfoZeile(t('readReceipts'),
              zeichen: 'eye', wert: t(st.einstellungen.readReceipts ? 'on' : 'off')),
          // Nur, wenn der Funk ueberhaupt an ist (siehe [encSheet]).
          if (st.einstellungen.naheAn)
            _m3InfoSchalter(t('presence'), t('presenceSub'), _zeigtAnwesenheit(cid),
                () => unawaited(_legeAnwesenheitUm(cid))),
        ]),
        _m3InfoGruppe(
          titel: t('safetyNumber'),
          fuss: t('schluessel_pruefung.hinweis'),
          zeilen: [_m3Pruefkarte(cid)],
        ),
        _m3InfoGruppe(titel: t('encryption'), zeilen: [
          _m3InfoZeile(t('protocol'), zeichen: 'lock.fill', wert: t('schluessel_pruefung.protokoll')),
          _m3InfoZeile(t('keyArt'),
              unter: t('keyArtPeer'),
              vorn: SchluesselbildAnsicht(
                  schluessel: cid,
                  farbe: p.accLight,
                  leer: p.line,
                  punkt: 5,
                  beschriftung: t('keyArtLabel'))),
        ]),
        _m3InfoGruppe(zeilen: [
          _m3InfoZeile(t('melden.knopf'),
              key: const ValueKey('chat-melden'), zeichen: 'exclamationmark.bubble', tun: () {
            zu();
            unawaited(meldeBlatt(cid));
          }),
          _m3InfoZeile(gross(t('removeContact')), zeichen: 'trash', warnend: true, tun: _entferneOffenenKontakt),
          if (st.istBlockiert(cid))
            _m3InfoZeile(t('blockieren.aufheben'),
                zeichen: 'hand.raised.slash', tun: () => unawaited(_hebeBlockierungAuf(cid)))
          else
            _m3InfoZeile(t('blockieren.knopf'),
                zeichen: 'hand.raised', warnend: true, tun: () => _blockiereMitRueckfrage(cid)),
        ]),
      ])),
    );
  }

  /// Ein Blatt aus [scrim]: oben rund, hoechstens 90 vom Hundert hoch. Der Griff waere hier falsch,
  /// es laesst sich nicht ziehen.
  Widget _m3HohesBlatt(Widget kind) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .9),
        child: Material(
          color: _m3!.s.surfaceContainerLow,
          surfaceTintColor: Colors.transparent,
          clipBehavior: Clip.antiAlias,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(M3Ecke.sehrGross)),
          child: Padding(padding: const EdgeInsets.only(top: 8), child: kind),
        ),
      );

  /// Die sechzig Ziffern, was sie bedeuten, und wie man sie vergleicht.
  Widget _m3Pruefkarte(String id) {
    final s = _m3!.s;
    final n = pruefnummer;
    // NUR FUER DIE GELADENE NUMMER DIESES KONTAKTS (siehe [_pruefBereich]).
    final da = n != null && n.contactId == id && pruefnummerFehler == null;
    final geprueft = st.istGeprueft(id);
    final leise = M3Schrift.textMittel(s.onSurfaceVariant);
    return _m3Zeile(
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (pruefnummerFehler != null)
            Text(t(pruefnummerFehler!), style: leise)
          else if (n == null)
            Text('…', style: leise)
          else
            _m3Ziffern(n.groups),
          if (da || geprueft) ...[
            const SizedBox(height: 12),
            if (geprueft)
              Row(children: [
                ExcludeSemantics(child: M3Zeichen('checkmark.seal.fill', farbe: s.primary)),
                const SizedBox(width: 12),
                Expanded(
                    child: Text(t('schluessel_pruefung.istGeprueft'),
                        key: const ValueKey('blatt-geprueft'),
                        style: M3Schrift.textMittel(s.onSurface))),
              ])
            else
              Text(t('schluessel_pruefung.soPruefen'), style: leise),
            const SizedBox(height: 12),
            // ZURUECKNEHMEN GEHT IMMER, auch ohne geladene Nummer.
            M3Knopf(gross(t(geprueft ? 'schluessel_pruefung.zuruecknehmen' : 'schluessel_pruefung.markieren')),
                () => unawaited(_setzeGeprueft(id, !geprueft)),
                ansage: t(geprueft ? 'schluessel_pruefung.zuruecknehmen' : 'schluessel_pruefung.markieren'),
                art: geprueft ? M3Art.umrandet : M3Art.gefuellt,
                breit: true,
                zeichen: geprueft ? null : 'checkmark'),
          ],
          if (da) ...[
            SizedBox(height: _m3ReihenLuft),
            _m3Knopfreihe([
              _m3BlattKnopf(t(_pruefQrZeigen ? 'schluessel_pruefung.qrVerbergen' : 'schluessel_pruefung.qrZeigen'),
                  () => setState(() => _pruefQrZeigen = !_pruefQrZeigen), 'qrcode'),
              if (_scannerGehtHier)
                _m3BlattKnopf(t('schluessel_pruefung.qrScannen'), () => _scannePruefQr(id), 'camera'),
            ]),
            if (_pruefQrZeigen) ...[
              const SizedBox(height: 12),
              _RolltInsBild(
                key: const ValueKey('pruef-qr-platz'),
                child: Center(
                  child: _m3QrKarte(QrBild(n.qrPayload,
                      key: const ValueKey('pruef-qr'),
                      vordergrund: Colors.black,
                      hintergrund: Colors.white,
                      ansage: t('n_vorlesen.qrPruefnummer'),
                      kante: 200)),
                ),
              ),
              const SizedBox(height: 8),
              Text(t('schluessel_pruefung.qrHinweis'), textAlign: TextAlign.center, style: leise),
            ],
            if (_qrAbgleich case final passt?) ...[
              const SizedBox(height: 12),
              KeyedSubtree(
                key: ValueKey(passt ? 'qr-passt' : 'qr-passt-nicht'),
                child: _hinweisKasten(
                    t(passt ? 'schluessel_pruefung.qrPasst' : 'schluessel_pruefung.qrPasstNicht'),
                    warnend: !passt),
              ),
            ],
          ],
          _mehrDazuImFenster(context, 'pruefnummer'),
        ]),
      ),
      null,
      farbe: _m3BlattKarte,
    );
  }

  /// Zwoelf Gruppen zu fuenf Ziffern, in Spalten, damit man sie Block fuer Block vergleicht. AM
  /// STUECK vorgelesen, nicht zwoelf Halte.
  Widget _m3Ziffern(List<String> gruppen) {
    final stil = M3Schrift.titelGross(_m3!.s.onSurface).copyWith(
        fontSize: 20, letterSpacing: 1.2, fontFeatures: const [FontFeature.tabularFigures()]);
    return Semantics(
      container: true,
      label: gruppen.join(' '),
      excludeSemantics: true,
      child: LayoutBuilder(builder: (_, c) {
        final weite = _breitestes(gruppen, stil) + 12;
        final spalten = c.maxWidth >= weite * 6 ? 6 : c.maxWidth >= weite * 4 ? 4 : c.maxWidth >= weite * 3 ? 3 : 2;
        return Column(children: [
          for (var i = 0; i < gruppen.length; i += spalten)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              // Wie die ID nie gespiegelt: die Folge der Gruppen gehoert zur Nummer.
              child: Row(textDirection: TextDirection.ltr, children: [
                for (final g in gruppen.skip(i).take(spalten))
                  Expanded(child: Text(g, textAlign: TextAlign.center, maxLines: 1, style: stil)),
              ]),
            ),
        ]);
      }),
    );
  }

  /// Ein QR-Code auf seiner Karte. WEISS IN JEDEM THEMA: umgekehrt lesen ihn viele Kameras nicht.
  Widget _m3QrKarte(Widget code, {double rand = 16}) => Container(
        padding: EdgeInsets.all(rand),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(M3Ecke.gross)),
        child: code,
      );

  // ---- Gruppe ----

  /// Das Blatt einer Gruppe, mit denselben Knoepfen wie [_Gruppen.gruppenBlatt].
  Widget _m3GruppenInfo(BuildContext ctx, Gruppe g,
      {required bool admin,
      required List<String> ausgetreten,
      required bool voll,
      required Map<String, Object?> wartende}) {
    final s = _m3!.s;
    void danach(Future<void> Function() tun) {
      Navigator.pop(ctx);
      unawaited(tun());
    }

    Widget person(String m, {Widget? rechts, String? zusatz, Key? zusatzKey}) {
      final ich = st.istNotizen(m), leise = M3Schrift.textMittel(s.onSurfaceVariant);
      final wer = Row(children: [
        ExcludeSemantics(child: _m3Bild(m, 40)),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(ich ? t('groupYou') : kontaktTitel(m),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _alsKennung(_zeilenTitel, wenn: !ich && st.spitznameVon(m) == null)),
            if (m == g.admin)
              Text(t('groupAdmin'), style: leise)
            else if (!ich && st.spitznameVon(m) != null)
              Text(kurzId(m), maxLines: 1, overflow: TextOverflow.ellipsis, style: _alsKennung(leise)),
            if (zusatz != null) Text(zusatz, key: zusatzKey, style: leise),
          ]),
        ),
      ]);
      // MITGLIED UND KNOPF SIND ZWEI ZIELE: die Zeile selbst oeffnet nichts, sonst laege der
      // Knopf in einem Knopf.
      final unten = rechts != null && _grosseSchrift;
      return _m3Zeile(
          unten
              ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_mitgliedAntippbar(m, wer), rechts])
              : Row(children: [
                  Expanded(child: _mitgliedAntippbar(m, wer)),
                  if (rechts != null) ...[const SizedBox(width: 8), rechts],
                ]),
          null,
          farbe: _m3BlattKarte);
    }

    return _m3BlattInhalt(kinder: [
      _m3InfoKopf(_m3Zeichenbild('person.3.fill', g.id.hashCode, 96), g.name, unter: [
        Text('${g.mitglieder.length} / ${Gruppe.maxMitglieder} ${t('groupMembers')}',
            textAlign: TextAlign.center, style: M3Schrift.textMittel(s.onSurfaceVariant)),
        if (admin) ...[
          const SizedBox(height: 12),
          _m3Knopfreihe([
            if (voll)
              _m3BlattKnopf(t('listCreate'),
                  () => danach(() => _legeVerteilerAnDialog(vorauswahl: g.mitglieder)), 'megaphone')
            else
              _m3BlattKnopf(
                  t('groupAdd'), () => danach(() => _fuegeMitgliederHinzuDialog(g.id)), 'person.badge.plus'),
            _m3BlattKnopf(t('groupRename'), () => danach(() => _benenneGruppeDialog(g.id)), 'pencil'),
          ]),
          if (voll)
            _m3Fuss(t('gruppen_verwaltung.verteilerHinweis'), key: const ValueKey('gruppe-verteiler-hinweis')),
        ],
      ]),
      _m3InfoGruppe(
        titel: t('groupMembers'),
        fuss: wartende.isEmpty ? null : t('n_gruppen.wartetErklaerung'),
        fussKey: const ValueKey('gruppe-wartet-erklaerung'),
        zeilen: [
          for (final m in g.mitglieder)
            person(m,
                zusatz: wartende.containsKey(m) ? t('n_gruppen.wartet') : null,
                zusatzKey: ValueKey('gruppe-wartet-$m'),
                // EIN KNOPF MIT WORT: ein "×" neben dem Namen hielten viele fuer "schliessen".
                rechts: admin && m != st.meineAdresse
                    ? M3Knopf(t('gruppen_verwaltung.entfernen'), () => _entferneNachRueckfrage(g.id, m),
                        key: ValueKey('gruppe-entfernen-$m'), art: M3Art.text)
                    : null),
        ],
      ),
      if (ausgetreten.isNotEmpty)
        _m3InfoGruppe(titel: t('gruppen_verwaltung.ausgetreten'), zeilen: [
          for (final a in ausgetreten)
            KeyedSubtree(
              key: ValueKey('ausgetreten-$a'),
              child: st.aktiveKontakte.any((k) => k.id == a)
                  ? person(a,
                      rechts: M3Knopf(t('gruppen_verwaltung.wiederAufnehmen'),
                          voll ? null : () => _nimmWiederAufNachRueckfrage(g.id, a),
                          key: ValueKey('gruppe-wieder-$a'), art: M3Art.text))
                  : person(a, zusatz: t('gruppen_verwaltung.keinKontakt')),
            ),
        ]),
      _m3InfoGruppe(
        titel: t('gruppen_verwaltung.einstellungen'),
        fuss: g.aktiv ? t('gruppen_verwaltung.fristSub') : null,
        zeilen: [
          _m3InfoSchalter(t('pin'), t('gruppen_verwaltung.anheftenSub'), g.angeheftet,
              () => unawaited(st.setzeOrdnung(g.id, angeheftet: !g.angeheftet)),
              key: const ValueKey('gruppe-anheften')),
          _m3InfoSchalter(t('mute'), t('gruppen_verwaltung.stummSub'), g.stumm,
              () => unawaited(st.setzeOrdnung(g.id, stumm: !g.stumm)),
              key: const ValueKey('gruppe-stumm')),
          if (g.aktiv)
            _m3InfoZeile(t('selfDestruct'),
                zeichen: 'timer',
                darunter: _m3Fristwahl(
                    _fristSchluesselVon(g.fristSekunden),
                    (v) => unawaited(_stelleFristUm(
                        g.id, v == 'std' ? null : (_fristen[v] ?? Duration.zero))),
                    key: const ValueKey('gruppe-frist'))),
        ],
      ),
      _m3InfoGruppe(zeilen: [
        if (g.aktiv)
          _m3InfoZeile(gross(t('groupLeave')),
              zeichen: 'rectangle.portrait.and.arrow.right',
              warnend: true,
              tun: () => danach(() => _verlasseGruppeNachRueckfrage(g.id)))
        else
          _m3InfoZeile(gross(t('n_gruppen.loeschen')),
              zeichen: 'trash', warnend: true, tun: () => danach(() => _loescheGruppeNachRueckfrage(g.id))),
      ]),
      _mehrDazuImFenster(ctx, 'gruppe'),
    ]);
  }

  // ---- Mitglied ----

  Widget _m3MitgliedInfo(BuildContext ctx, String id,
      {required String stand, required Contact? kontakt, required bool blockiert}) {
    final s = _m3!.s;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        key: const ValueKey('mitglied-blatt'),
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _m3InfoKopf(_m3Bild(id, 80), kontaktTitel(id), titelIstId: st.spitznameVon(id) == null, unter: [
            const SizedBox(height: 4),
            Text(t(stand),
                key: const ValueKey('mitglied-stand'),
                textAlign: TextAlign.center,
                style: M3Schrift.textMittel(s.onSurfaceVariant)),
            if (kontakt?.state == ContactState.active) ...[
              const SizedBox(height: 8),
              _m3BlattKnopf(t('n_gruppen.zumChat'), () {
                Navigator.of(ctx).popUntil((r) => r.isFirst);
                unawaited(oeffneChat(id));
              }, 'message', art: M3Art.gefuellt),
            ] else if (kontakt == null && !blockiert) ...[
              const SizedBox(height: 8),
              _m3BlattKnopf(t('n_gruppen.alsKontakt'), () => unawaited(_mitgliedAlsKontakt(id)),
                  'person.badge.plus', art: M3Art.gefuellt),
            ],
          ]),
          _m3NamensGruppe(id),
          _m3InfoGruppe(titel: t('n_gruppen.ganzeId'), zeilen: [_m3IdZeile(id)]),
          if (!blockiert)
            _m3InfoGruppe(zeilen: [
              _m3InfoZeile(t('blockieren.knopf'), zeichen: 'hand.raised', warnend: true, tun: () {
                Navigator.pop(ctx);
                unawaited(_blockiereMitRueckfrage(id, nurMitglied: kontakt == null));
              }),
            ]),
        ]),
      ),
    );
  }

  /// Die ganze ID zum Vergleichen, mit dem Knopf zum Kopieren. GANZ, nicht gekuerzt: sie ist der
  /// Schluessel.
  Widget _m3IdZeile(String id) {
    var kopiert = false;
    return _m3Zeile(
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          markierbar(adresseFormatiert(id), key: const ValueKey('mitglied-id'), style: _m3IdStil),
          const SizedBox(height: 4),
          StatefulBuilder(
            builder: (_, neu) => _m3BlattKnopf(t(kopiert ? 'n_gruppen.idKopiert' : 'n_gruppen.idKopieren'), () {
              unawaited(Clipboard.setData(ClipboardData(text: adresseFormatiert(id))));
              neu(() => kopiert = true);
            }, kopiert ? 'checkmark' : 'doc.on.doc'),
          ),
        ]),
      ),
      null,
      farbe: _m3BlattKarte,
    );
  }

  /// Eine ID: gleich breite Ziffern und etwas Luft, damit man sie Block fuer Block vergleicht.
  TextStyle get _m3IdStil => M3Schrift.textGross(_m3!.s.onSurface)
      .copyWith(letterSpacing: .8, fontFeatures: const [FontFeature.tabularFigures()]);

  // ---- Wen aufnehmen? ----

  /// Kontakte zum Ankreuzen, mit ihrem Bild. FLUTTERS EIGENE ZEILE: sie ist Googles.
  List<Widget> _m3KontaktWahl(List<Contact> kandidaten, Set<String> gewaehlt, void Function(String, bool) lege) {
    final s = _m3!.s;
    return [
      for (final k in kandidaten)
        // AUF EINER EIGENEN FLAECHE: die Farbe einer gewaehlten Zeile malt sonst das Fenster, und das
        // schneidet sie beim Rollen nicht ab.
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 1),
          child: Material(
            type: MaterialType.transparency,
            child: CheckboxListTile(
          key: ValueKey('wahl-${k.id}'),
          contentPadding: const EdgeInsetsDirectional.only(start: 8, end: 0),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(M3Ecke.gross)),
          selectedTileColor: s.secondaryContainer.withValues(alpha: .5),
          selected: gewaehlt.contains(k.id),
          value: gewaehlt.contains(k.id),
          onChanged: (v) {
            AppleHaptik.auswahl();
            lege(k.id, v == true);
          },
          secondary: ExcludeSemantics(child: _m3Bild(k.id, 40)),
          title: Text(kontaktTitel(k.id),
              maxLines: _grosseSchrift ? 2 : 1,
              overflow: TextOverflow.ellipsis,
              style: _alsKennung(_zeilenTitel, wenn: st.spitznameVon(k.id) == null)),
          subtitle: st.spitznameVon(k.id) == null
              ? null
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(kurzId(k.id), style: _alsKennung(M3Schrift.textMittel(s.onSurfaceVariant)))),
            ),
          ),
        ),
    ];
  }
}
