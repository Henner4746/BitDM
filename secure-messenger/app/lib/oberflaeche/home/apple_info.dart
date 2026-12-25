// apple_info.dart — das Thema "Liquid Glass": die Blaetter ueber einen Kontakt und ueber
// eine Gruppe, aufgebaut wie die Info in Nachrichten.
//
// Teil von home.dart (part). WAS die Knoepfe tun, steht weiter in verschluesselung.dart,
// schluessel_pruefung.dart, spitznamen.dart und gruppen.dart.
part of '../home.dart';

extension _AppleInfo on _HomeState {
  // ---- Bausteine ----

  /// Der Inhalt eines Blatts: er rollt, laeuft oben und unten weich aus, und oben rechts
  /// steht immer der Knopf zum Schliessen. Auf dem iPhone ein Blatt ueber die ganze Hoehe, und
  /// [titel] steht klein in der Mitte, sobald der grosse Name weggerollt ist.
  Widget _appleBlattInhalt({required String titel, required List<Widget> kinder, required VoidCallback zu}) => _AppleBlatt(
        child: appleHand
            ? HandBogen(
                titel: titel,
                titelAb: 118,
                schliessen: t('close'),
                zu: zu,
                zuKey: const ValueKey('blatt-schliessen'),
                laufKey: const ValueKey('blatt-lauf'),
                kinder: kinder)
            : Stack(children: [
          ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (r) => ui.Gradient.linear(
                r.topCenter, r.bottomCenter,
                const [Color(0x00000000), Color(0xFF000000), Color(0xFF000000), Color(0x00000000)],
                [0, 18 / math.max(1, r.height), 1 - 26 / math.max(1, r.height), 1]),
            child: SingleChildScrollView(
              key: const ValueKey('blatt-lauf'),
              padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: kinder),
            ),
          ),
          Positioned(
            top: 12,
            right: 12,
            child: _appleZeichenKnopf('xmark', t('close'), zu,
                key: const ValueKey('blatt-schliessen'), flaeche: 28, groesse: 11, grund: true),
          ),
        ]),
      );

  /// Oben in der Mitte: das Bild gross, der Name, und was darunter gehoert.
  Widget _appleInfoKopf(Widget bild, String titel, {bool titelIstId = false, List<Widget> unter = const []}) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(28, 0, 28, 20),
        child: Column(children: [
          ExcludeSemantics(child: bild),
          const SizedBox(height: 10),
          Semantics(
            container: true,
            header: true,
            child: Text(titel,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: _alsKennung(systemschrift(17, gewicht: FontWeight.w700, farbe: p.ink, hoehe: 1.2),
                    wenn: titelIstId)),
          ),
          ...unter,
        ]),
      );

  /// Eine Gruppe von Zeilen auf einer Flaeche, mit [titel] darueber und [fuss] darunter.
  Widget _appleInfoGruppe({String? titel, required List<Widget> zeilen, String? fuss}) => Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (titel != null) _appleUeberschrift(titel),
          ..._gruppiert(zeilen),
          if (fuss != null) _appleFuss(fuss),
        ]),
      );

  /// Der Satz unter einem Kasten, eingerueckt wie die Schrift darin.
  Widget _appleFuss(String s) => Padding(
      padding: EdgeInsets.fromLTRB(mass(12, 16), mass(6, 8), 12, 0),
      child: Text(s, style: systemschrift(11, farbe: p.muted, hoehe: 1.32)));

  /// Eine Zeile darin: [text] links, [wert] oder [rechts] am Ende, [unter] darunter.
  Widget _appleInfoZeile(String text,
      {String? wert, Widget? rechts, Widget? unter, VoidCallback? tun, String? zeichen, bool warnend = false, Key? key, Key? textKey}) {
    final f = _apple!;
    final farbe = warnend ? f.rotText : p.ink;
    // BEI GROSSER SCHRIFT STEHT DER KNOPF DARUNTER, wie in Apples Einstellungen.
    final drunter = appleHand && rechts != null && _grosseSchrift;
    final zeile = Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      if (zeichen != null) ...[
        SizedBox(width: mass(22, 28), child: Center(child: Zeichen(zeichen, groesse: 13, farbe: farbe))),
        const SizedBox(width: 8),
      ],
      Flexible(
          // UNTER DEM FINGER NIMMT DER NAME, WAS UEBRIG BLEIBT: halb und halb brach
          // "Lesebestätigungen" vor einem kurzen "An" mitten im Wort um.
          fit: wert == null || appleHand ? FlexFit.tight : FlexFit.loose,
          child: Text(text, key: textKey, style: _zeilenTitel.copyWith(color: farbe))),
      if (wert != null) ...[
        const SizedBox(width: 12),
        if (appleHand)
          ConstrainedBox(
              constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.45),
              child: Text(wert, textAlign: TextAlign.end, style: _zeilenTitel.copyWith(color: p.muted)))
        else
          Flexible(
              child: Text(wert, textAlign: TextAlign.end, style: _zeilenTitel.copyWith(color: p.muted))),
      ],
      if (rechts != null && !drunter) ...[const SizedBox(width: 12), rechts],
    ]);
    return KeyedSubtree(
      key: key,
      child: settingCard(
        onTap: tun,
        child: unter == null && !drunter
            ? zeile
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                zeile,
                if (drunter) ...[
                  const SizedBox(height: 8),
                  Align(alignment: Alignment.centerLeft, child: rechts),
                ],
                if (unter != null) ...[const SizedBox(height: 8), unter],
              ]),
      ),
    );
  }

  // ---- Kontakt ----

  /// Das Blatt hinter dem Namen im Chatkopf ([encSheet] in den anderen Themen).
  Widget _appleChatInfo() {
    final cid = chat ?? c1;
    final name = st.spitznameVon(cid);
    void zu() => setState(() => sheet = false);
    final nummer = pruefnummer;
    // Unter dem Finger bringt das Blatt seine Tafel selbst mit.
    Widget tafel(Widget kind) => appleHand
        ? kind
        : Padding(
            padding: EdgeInsets.symmetric(vertical: _blattRand(context)),
            child: GlasTafel(child: kind));
    return scrim(
      titel: t('barrierefreiheit_semantik.chatInfo'),
      onTapOutside: zu,
      bogen: true,
      tafel(
          _appleBlattInhalt(titel: kontaktTitel(cid), zu: zu, kinder: [
            _appleInfoKopf(_appleBild(cid, mass(72, 92)), kontaktTitel(cid), titelIstId: name == null, unter: [
              if (name != null) ...[
                const SizedBox(height: 2),
                Text(kurzId(cid), style: systemschrift(11, farbe: p.muted, fest: true)),
              ],
              if (st.istGeprueft(cid)) ...[
                const SizedBox(height: 6),
                Row(key: const ValueKey('blatt-geprueft-kopf'), mainAxisSize: MainAxisSize.min, children: [
                  Zeichen('checkmark.seal.fill', groesse: 12, farbe: _apple!.akzentText),
                  const SizedBox(width: 5),
                  Text(gross(t('schluessel_pruefung.abzeichen')),
                      style: systemschrift(12, gewicht: FontWeight.w500, farbe: _apple!.akzentText)),
                ]),
              ],
            ]),
            KeyedSubtree(
              key: const ValueKey('spitzname-bereich'),
              child: _appleInfoGruppe(
                titel: t('spitznamen.titel'),
                fuss: spitznamenHinweis(cid),
                zeilen: [
                  _appleInfoZeile(name ?? t('spitznamen.keiner'),
                      textKey: const ValueKey('spitzname-anzeige'),
                      rechts: smallBtn(t(name == null ? 'spitznamen.geben' : 'spitznamen.aendern'),
                          () => _spitznamenDialog(cid))),
                ],
              ),
            ),
            _appleInfoGruppe(titel: t('n_apple.nachrichten'), zeilen: [
              // JE UNTERHALTUNG, wie bei Signal. "Standard" folgt den Einstellungen und
              // sagt gleich, was dort steht.
              _appleInfoZeile(t('selfDestruct'),
                  unter: _appleSegmente(
                    const ['std', 'off', '1h', '24h', '7d'],
                    [
                      t('n_apple.standardMit')
                          .replaceFirst('{frist}', _klein(fristText(st.einstellungen.messageLifetime))),
                      t('off'), t('h1'), t('h24'), t('d7'),
                    ],
                    _chatFristSchluessel(cid),
                    (v) => st.setzeChatFrist(cid, v == 'std' ? null : (_fristen[v] ?? Duration.zero)),
                    nachText: true,
                  )),
              const SizedBox(height: 3),
              _appleInfoZeile(t('readReceipts'), wert: t(st.einstellungen.readReceipts ? 'on' : 'off')),
              // Nur, wenn der Funk ueberhaupt an ist (siehe [encSheet]).
              if (st.einstellungen.naheAn) ...[
                const SizedBox(height: 3),
                toggleRow(t('presence'), t('presenceSub'), _zeigtAnwesenheit(cid),
                    () => _legeAnwesenheitUm(cid)),
              ],
            ]),
            _appleInfoGruppe(
              titel: t('encryption'),
              fuss: t('schluessel_pruefung.protokollDetail'),
              zeilen: [_appleInfoZeile(t('protocol'), wert: t('schluessel_pruefung.protokoll'))],
            ),
            _appleInfoGruppe(titel: t('safetyNumber'), fuss: t('schluessel_pruefung.hinweis'), zeilen: [
              settingCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (pruefnummerFehler != null)
                    Text(t(pruefnummerFehler!), style: systemschrift(12, farbe: p.muted, hoehe: 1.32))
                  else if (nummer == null)
                    Text('…', style: systemschrift(13, farbe: p.muted))
                  else
                    _applePruefnummer(nummer.groups),
                  ..._pruefBereich(cid),
                ]),
              ),
            ]),
            _appleInfoGruppe(titel: t('keyArt'), zeilen: [
              settingCard(
                child: Row(children: [
                  SchluesselbildAnsicht(
                      schluessel: cid,
                      farbe: p.accLight,
                      leer: _apple!.trenner,
                      punkt: 7,
                      beschriftung: t('keyArtLabel')),
                  const SizedBox(width: 14),
                  Expanded(
                      child: Text(t('keyArtPeer'), style: systemschrift(11, farbe: p.muted, hoehe: 1.32))),
                ]),
              ),
            ]),
            _appleInfoGruppe(zeilen: [
              _appleInfoZeile(t('melden.knopf'), key: const ValueKey('chat-melden'),
                  zeichen: 'exclamationmark.bubble', tun: () {
                zu();
                unawaited(meldeBlatt(cid));
              }),
              const SizedBox(height: 3),
              _appleInfoZeile(t('removeContact'),
                  zeichen: 'trash', warnend: true, tun: _entferneOffenenKontakt),
              const SizedBox(height: 3),
              if (st.istBlockiert(cid))
                _appleInfoZeile(t('blockieren.aufheben'),
                    zeichen: 'hand.raised.slash', tun: () => unawaited(_hebeBlockierungAuf(cid)))
              else
                _appleInfoZeile(t('blockieren.knopf'),
                    zeichen: 'hand.raised', warnend: true, tun: () => _blockiereMitRueckfrage(cid)),
            ]),
          ])),
    );
  }

  String _klein(String s) => s.isEmpty ? s : s.characters.first.toLowerCase() + s.characters.skip(1).string;

  /// Die sechzig Ziffern in zwei Reihen. AM STUECK vorgelesen, nicht zwoelf Halte.
  Widget _applePruefnummer(List<String> gruppen) => Semantics(
        container: true,
        label: gruppen.join(' '),
        excludeSemantics: true,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var i = 0; i < gruppen.length; i += 6)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text(gruppen.skip(i).take(6).join('  '),
                    style: _abschreibStil(size: 16).copyWith(height: 1.3)),
              ),
          ]),
        ),
      );

  // ---- Gruppe ----

  /// Das Blatt einer Gruppe, mit denselben Knoepfen wie [gruppenBlatt].
  Widget _appleGruppenInfo(BuildContext ctx, Gruppe g,
      {required bool admin,
      required List<String> ausgetreten,
      required bool voll,
      required Map<String, Object?> wartende}) {
    void danach(Future<void> Function() tun) {
      Navigator.pop(ctx);
      unawaited(tun());
    }

    Widget mitglied(String m, {Widget? rechts, String? zusatz, Key? zusatzKey}) {
      final ich = st.istNotizen(m);
      return settingCard(
        child: Row(children: [
          Expanded(
            child: _mitgliedAntippbar(m, Row(children: [
              _appleBild(m, mass(28, 36)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(ich ? t('groupYou') : kontaktTitel(m),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _alsKennung(_zeilenTitel, wenn: !ich && st.spitznameVon(m) == null)),
                  if (!ich) ...kurzIdUnterName(m, size: 10),
                  if (zusatz != null)
                    Text(zusatz, key: zusatzKey, style: systemschrift(11, farbe: p.muted, hoehe: 1.3)),
                ]),
              ),
              if (m == g.admin)
                Text(t('groupAdmin'), style: systemschrift(12, farbe: p.muted)),
            ])),
          ),
          if (rechts != null) ...[const SizedBox(width: 10), rechts],
        ]),
      );
    }

    return _appleBlattInhalt(titel: g.name, zu: () => Navigator.pop(ctx), kinder: [
      _appleInfoKopf(_appleGruppenbild(g, mass(72, 92)), g.name, unter: [
        const SizedBox(height: 2),
        Text('${g.mitglieder.length} / ${Gruppe.maxMitglieder} ${t('groupMembers')}',
            style: systemschrift(11, farbe: p.muted)),
      ]),
      _appleInfoGruppe(
        titel: gross(t('groupMembers')),
        fuss: wartende.isEmpty ? null : t('n_gruppen.wartetErklaerung'),
        zeilen: [
          for (final m in g.mitglieder)
            mitglied(m,
                zusatz: wartende.containsKey(m) ? t('n_gruppen.wartet') : null,
                zusatzKey: ValueKey('gruppe-wartet-$m'),
                rechts: admin && m != st.meineAdresse
                    ? KeyedSubtree(
                        key: ValueKey('gruppe-entfernen-$m'),
                        child: smallBtn(t('gruppen_verwaltung.entfernen'),
                            () => _entferneNachRueckfrage(g.id, m)))
                    : null),
        ],
      ),
      if (ausgetreten.isNotEmpty)
        _appleInfoGruppe(titel: t('gruppen_verwaltung.ausgetreten'), zeilen: [
          for (final a in ausgetreten)
            KeyedSubtree(
              key: ValueKey('ausgetreten-$a'),
              child: st.aktiveKontakte.any((k) => k.id == a)
                  ? mitglied(a,
                      rechts: _appleKapsel(t('gruppen_verwaltung.wiederAufnehmen'),
                          voll ? null : () => _nimmWiederAufNachRueckfrage(g.id, a),
                          key: ValueKey('gruppe-wieder-$a'), klein: true))
                  : mitglied(a, zusatz: t('gruppen_verwaltung.keinKontakt')),
            ),
        ]),
      if (admin)
        _appleInfoGruppe(fuss: voll ? t('gruppen_verwaltung.verteilerHinweis') : null, zeilen: [
          if (voll)
            _appleInfoZeile(t('listCreate'),
                zeichen: 'megaphone', tun: () => danach(() => _legeVerteilerAnDialog(vorauswahl: g.mitglieder)))
          else
            _appleInfoZeile(t('groupAdd'),
                zeichen: 'person.badge.plus', tun: () => danach(() => _fuegeMitgliederHinzuDialog(g.id))),
          _appleInfoZeile(t('groupRename'),
              zeichen: 'pencil', tun: () => danach(() => _benenneGruppeDialog(g.id))),
        ]),
      ..._gruppiert(_gruppenEinstellungen(g)),
      const SizedBox(height: 20),
      _appleInfoGruppe(zeilen: [
        if (g.aktiv)
          _appleInfoZeile(t('groupLeave'),
              zeichen: 'rectangle.portrait.and.arrow.right',
              warnend: true,
              tun: () => danach(() => _verlasseGruppeNachRueckfrage(g.id)))
        else
          _appleInfoZeile(t('n_gruppen.loeschen'),
              zeichen: 'trash', warnend: true, tun: () => danach(() => _loescheGruppeNachRueckfrage(g.id))),
      ]),
    ]);
  }

  // ---- Umfrage ----

  /// Die Antworten als EINE Gruppe mit Linien dazwischen, die letzte Zeile legt eine
  /// neue an. Darunter der Schalter.
  List<Widget> _appleUmfrageFelder(List<TextEditingController> optionen, FocusNode neues,
      VoidCallback dazu, bool mehrfach, VoidCallback um) {
    final f = _apple!;
    return [
      const SizedBox(height: 4),
      ..._gruppiert([
        for (final (i, o) in optionen.indexed)
          settingCard(
            child: Builder(
              builder: (ctx) => mitFeldnamen(ctx, '${t('pollOption')} ${i + 1}', TextField(
                autofillHints: ausfuellen,
                controller: o,
                focusNode: i > 1 && i == optionen.length - 1 ? neues : null,
                maxLength: Umfrage.maxOption,
                textCapitalization: TextCapitalization.sentences,
                enableIMEPersonalizedLearning: false,
                textInputAction:
                    i == optionen.length - 1 ? TextInputAction.done : TextInputAction.next,
                style: systemschrift(13, farbe: p.ink),
                decoration: InputDecoration(
                  isCollapsed: true,
                  contentPadding: EdgeInsets.zero,
                  filled: false,
                  border: InputBorder.none,
                  counterText: '',
                  hint: ExcludeSemantics(
                      child: Text('${t('pollOption')} ${i + 1}',
                          style: systemschrift(13, farbe: p.muted))),
                ),
              )),
            ),
          ),
        if (optionen.length < Umfrage.maxOptionen)
          settingCard(
            onTap: dazu,
            child: Row(children: [
              Zeichen('plus.circle.fill', groesse: 14, farbe: f.akzentText),
              const SizedBox(width: 8),
              Text(t('pollOption'), style: systemschrift(13, farbe: f.akzentText)),
            ]),
          ),
      ]),
      const SizedBox(height: 12),
      ..._gruppiert([_appleSchalterZeile(t('pollMulti'), mehrfach, um)]),
      const SizedBox(height: 4),
    ];
  }

  /// Eine Zeile mit Schalter, ohne einen Satz darunter ([toggleRow]).
  Widget _appleSchalterZeile(String text, bool an, VoidCallback um, {Key? key}) => Semantics(
        key: key,
        container: true,
        toggled: an,
        enabled: true,
        child: settingCard(
          onTap: um,
          knopf: false,
          child: Row(children: [
            Expanded(child: Text(text, style: _zeilenTitel)),
            const SizedBox(width: 12),
            _appleSchalter(an),
          ]),
        ),
      );

  // ---- Meine ID ----

  /// Eine Karte in der Mitte: der Code auf Weiss, darunter die ID und was man mit ihr
  /// tut. Alles andere kommt in eigene Gruppen darunter.
  Widget _appleMeineId() {
    final f = _apple!;
    final bloecke = meineAdresseAnzeige.split('-');
    // Drei gleich lange Zeilen: so passt sie unter den Code, und man vergleicht sie
    // Block fuer Block.
    final je = (bloecke.length / 3).ceil();
    return SingleChildScrollView(
      padding: _seitenRand(const EdgeInsets.fromLTRB(22, 17, 22, 22)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (appleHand) h2(t('myId')) else Center(child: h2(t('myId'))),
        const SizedBox(height: 4),
        Text(t('myIdSub'),
            textAlign: appleHand ? TextAlign.start : TextAlign.center, style: systemschrift(12, farbe: p.muted, hoehe: 1.32)),
        const SizedBox(height: 18),
        Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 400),
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
            decoration: ShapeDecoration(
                color: f.gruppe,
                shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(26))),
            child: Column(children: [
              // HELLE KARTE, DUNKLE MODULE, auch im Dunkeln (siehe [idScreen]).
              Container(
                padding: const EdgeInsets.all(12),
                decoration: ShapeDecoration(
                    color: Colors.white,
                    shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16)),
                    shadows: const [
                      BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, 2))
                    ]),
                child: QrBild(
                  st.meineAdresse,
                  vordergrund: Colors.black,
                  hintergrund: Colors.white,
                  kante: 200,
                  ansage: t('n_vorlesen.qrMeineId'),
                ),
              ),
              const SizedBox(height: 16),
              Semantics(
                container: true,
                label: adresseFormatiert(st.meineAdresse),
                excludeSemantics: true,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    [
                      for (var i = 0; i < bloecke.length; i += je) bloecke.skip(i).take(je).join('-'),
                    ].join('\n'),
                    key: const ValueKey('meine-id-text'),
                    textAlign: TextAlign.center,
                    style: systemschrift(14, gewicht: FontWeight.w500, farbe: p.ink, hoehe: 1.5, fest: true),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
                AppleKapsel(t(copied ? 'copied' : 'copy'), copyId,
                    haupt: true, hoehe: 32, zeichen: copied ? 'checkmark' : 'doc.on.doc'),
                AppleKapsel(t('freund_einladen.knopf'), freundEinladen,
                    key: const ValueKey('freund-einladen'), hoehe: 32, zeichen: 'square.and.arrow.up'),
              ]),
              const SizedBox(height: 14),
              Text(t('n_einladen.nurFuerNutzer'),
                  textAlign: TextAlign.center, style: systemschrift(11, farbe: p.muted, hoehe: 1.32)),
            ]),
          ),
        ),
        const SizedBox(height: 24),
        _appleInfoGruppe(titel: t('keyArt'), zeilen: [
          settingCard(
            child: Row(children: [
              SchluesselbildAnsicht(
                  schluessel: st.meineAdresse,
                  farbe: p.accLight,
                  leer: p.line,
                  punkt: 7,
                  beschriftung: t('keyArtLabel')),
              const SizedBox(width: 14),
              Expanded(child: Text(t('keyArtSelf'), style: systemschrift(12, farbe: p.muted, hoehe: 1.32))),
            ]),
          ),
        ]),
        if (st.geraeteZahl != null || st.hatGeraeteliste) ...[
          GeraeteKachel(st: st, stil: _geraeteStil),
          const SizedBox(height: 16),
        ],
        Text(t('idNote'), style: systemschrift(11, farbe: p.muted, hoehe: 1.4)),
      ]),
    );
  }

  // ---- Willkommen und Sperre ----

  /// Der erste Bildschirm, aufgebaut wie Apples Willkommensfenster: das Zeichen der App,
  /// ein Titel, drei Zeilen, ein Knopf, alles Weitere leiser darunter.
  Widget _appleWillkommen() {
    final f = _apple!;
    final hinweise = [
      ..._einladungWartet('einladungslink_app.wartetEinrichtung'),
      if (st.abgemeldetHinweis) ...[
        const SizedBox(height: 10),
        _hinweisKasten(abgemeldetText(st, t)),
      ] else if (st.alteDaten) ...[
        const SizedBox(height: 10),
        KeyedSubtree(
            key: const ValueKey('alte-daten-hinweis'), child: _hinweisKasten(t('n_sicher.alteDaten'))),
      ],
      if (wiped) ...[const SizedBox(height: 10), _hinweisKasten(t('wiped'), warnend: false)],
      if (_anlegenGescheitert) ...[
        const SizedBox(height: 10),
        _RolltInsBild(child: _hinweisKasten(t('createFailed'))),
      ],
    ];
    if (appleHand) return _handWillkommen(hinweise);
    Text leise(String s, {Key? key}) => Text(s,
        key: key, textAlign: TextAlign.center, style: systemschrift(11, farbe: p.muted, hoehe: 1.35));
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 32, 22, 24),
      child: Column(children: [
        const ExcludeSemantics(child: Zeichen.derApp(groesse: 72)),
        const SizedBox(height: 14),
        Semantics(
          container: true,
          header: true,
          child: Text('${t('h1a')}\n${t('h1b')}',
              textAlign: TextAlign.center,
              style: systemschrift(26, gewicht: FontWeight.w700, farbe: p.ink, hoehe: 1.15)),
        ),
        const SizedBox(height: 10),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Text(t('intro'),
              textAlign: TextAlign.center, style: systemschrift(13, farbe: p.muted, hoehe: 1.35)),
        ),
        const SizedBox(height: 22),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _buehneKnopf + 40),
          child: Column(children: [
            for (final (zeichen, text) in [
              ('person.crop.circle.badge.xmark', t('b1')),
              ('key.fill', t('b2')),
              ('arrow.clockwise', t('b3')),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(children: [
                  SizedBox(
                      width: 34,
                      child: Center(child: Zeichen(zeichen, groesse: 19, farbe: f.akzentText))),
                  const SizedBox(width: 10),
                  Expanded(child: Text(text, style: systemschrift(13, farbe: p.ink, hoehe: 1.3))),
                ]),
              ),
          ]),
        ),
        ...hinweise,
        const SizedBox(height: 14),
        _appleBuehnenKnopf(t('create'), doCreate, haupt: true),
        const SizedBox(height: 6),
        leise(t('createNote')),
        const SizedBox(height: 14),
        _appleTextKnopf(t('restoreLink'), _zurWiederherstellung),
        const SizedBox(height: 4),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: leise(t('n_geraete.startMitbenutzen').replaceFirst('{knopf}', t('restoreLink')),
              key: const ValueKey('start-mitbenutzen')),
        ),
        const SizedBox(height: 16),
        // EIN SCHALTER WIE UEBERALL, kein leeres Kaestchen wie auf einer Webseite.
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _buehneKnopf),
          child: Column(children: [
            ..._gruppiert(_appleStartZeilen()),
            if (st.torBeimStart) ...[
              const SizedBox(height: 6),
              leise(t('n_sicher.torBeimStart'), key: const ValueKey('tor-beim-start-text')),
            ],
          ]),
        ),
      ]),
    );
  }

  /// Was auf dem ersten Bildschirm noch zu waehlen ist, als eine Gruppe.
  List<Widget> _appleStartZeilen() => [
        _appleSchalterZeile(t('torTitle'), st.torBeimStart,
            () => st.waehleTorBeimStart(!st.torBeimStart),
            key: const ValueKey('tor-beim-start')),
        if (_einladungen.wartend == null)
          KeyedSubtree(
            key: const ValueKey('onboard-einladung'),
            child: settingCard(
              onTap: _nimmEinladungAusAblage,
              child: Row(children: [
                Expanded(child: Text(t('n_einladen.habeEinladung'), style: _zeilenTitel)),
                const SizedBox(width: 12),
                _weiterPfeil,
              ]),
            ),
          ),
      ];

  /// Die Sperre, und jeder andere Halt vor dem Anfang: dieselbe Tafel wie
  /// [_appleWillkommen], mit dem Schloss am Zeichen der App.
  Widget _appleTafel(
          {Key? key, required String titel, required List<String> text, Key? textKey, required List<Widget> kinder}) =>
      SingleChildScrollView(
        key: key,
        padding: const EdgeInsets.fromLTRB(22, 32, 22, 24),
        child: Column(children: [
          _appleSchlossZeichen(72),
          const SizedBox(height: 14),
          h2(titel),
          for (final (i, s) in text.indexed) ...[
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Text(s,
                  key: i == 0 ? textKey : null,
                  textAlign: TextAlign.center,
                  style: systemschrift(12, farbe: p.muted, hoehe: 1.4)),
            ),
          ],
          const SizedBox(height: 22),
          ...kinder,
        ]),
      );

  /// Das Zeichen der App mit einem Schloss daran.
  Widget _appleSchlossZeichen(double groesse) => ExcludeSemantics(
        child: Stack(clipBehavior: Clip.none, children: [
          Zeichen.derApp(groesse: groesse),
          Positioned(
            right: -4,
            bottom: -2,
            child: Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: ShapeDecoration(
                  color: _apple!.blase,
                  shape: CircleBorder(
                      side: BorderSide(
                          color: appleHand ? _apple!.seitengrund : _apple!.grund, width: 2))),
              child: Zeichen('lock.fill', groesse: 12, farbe: _apple!.aufAkzent),
            ),
          ),
        ]),
      );

  /// Das Passwortfeld auf der Sperre, so breit wie der Knopf darunter.
  List<Widget> _appleSperrFeld() => [
        SizedBox(
          width: _buehneKnopf,
          child: _geheimFeld(pwCtl, t('pwHint'),
              feldKey: const ValueKey('sperre-passwort'),
              fokus: _pwFokus,
              beiFertig: _entsperreMitFeld, beiAenderung: () {
            if (lockFehler != null) setState(() => lockFehler = null);
          }),
        ),
        const SizedBox(height: 6),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _buehneKnopf),
          child: Text(t('pwUnlockHint'),
              textAlign: TextAlign.center,
              style: systemschrift(11, farbe: p.muted, hoehe: 1.35)),
        ),
        const SizedBox(height: 14),
        _appleBuehnenKnopf(t(_oeffnetGerade ? 'n_sperre.laeuft' : 'unlock'),
            _oeffnetGerade ? null : _entsperreMitFeld, haupt: true),
        const SizedBox(height: 4),
      ];

  /// Ein Knopf auf der Buehne. Alle gleich breit, auf jeder Tafel.
  Widget _appleBuehnenKnopf(String text, VoidCallback? tun, {bool haupt = false}) => Center(
        child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: mass(_buehneKnopf, 420)),
            child: _appleKapsel(text, tun, haupt: haupt, breit: true)),
      );

  /// Der leisere Weg: nur Schrift in der Akzentfarbe.
  Widget _appleTextKnopf(String text, VoidCallback? tun, {Key? key}) {
    final f = _apple!;
    return _knopfAnsage(text, tun != null, AppleDruck(
      key: key,
      onTap: tun,
      bau: (ueber, druck, fokus) => ExcludeSemantics(
        child: AppleRing(
          an: fokus,
          farbe: f.akzent,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: ShapeDecoration(
                color: druck ? f.fuell : ueber ? f.fuellHauch : null, shape: const StadiumBorder()),
            child: Text(text,
                textAlign: TextAlign.center,
                style: systemschrift(13, gewicht: FontWeight.w500, farbe: f.akzentText, hoehe: 1.2)),
          ),
        ),
      ),
    ));
  }
}

/// Sagt Ueberschriften in einem Blatt, dass darunter Gruppen mit eigener Flaeche stehen.
class _AppleBlatt extends InheritedWidget {
  const _AppleBlatt({required super.child});

  static bool umgibt(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_AppleBlatt>() != null;

  @override
  bool updateShouldNotify(_AppleBlatt alt) => false;
}

/// So viel Luft bleibt ueber und unter einem Blatt: mehr als Kopf und Schreibzeile hoch
/// sind, damit es nicht halb darauf liegt. Im niedrigen Fenster geht der Inhalt vor.
double _blattRand(BuildContext context) => MediaQuery.sizeOf(context).height >= 600 ? 68 : 24;
