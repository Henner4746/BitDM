// retro_rahmen.dart: das Thema "Retro": wie eine Seite aufgebaut ist. Schreibtisch, Fenster mit
// Titelleiste, die Leiste mit den Reitern unten.
//
// Teil von home.dart (part). Nur mit [_RetroBausteine._retro].
//
// JEDE SEITE IST EIN FENSTER. Ihr Titel und der Weg zurueck stehen in der Titelleiste; im Inhalt
// fallen beide weg ([_RetroBausteine._retroTitel]), solange [_HomeState._schirmDarin] gesetzt ist.
//
// EIN FENSTER GEHT AUF UND ZU, ohne Bewegung dazwischen. So war es, und so kann auch niemandem
// schwindlig werden.
part of '../home.dart';

extension _RetroRahmen on _HomeState {
  /// Wie breit die Chatliste neben dem Chat steht.
  static const _retroListenbreite = 340.0;

  /// Am Rechner ist die Titelleiste niedriger: dort trifft eine Maus.
  double get _retroLeistenhoehe => _amRechner ? 38 : 48;

  /// So gross sind die Knoepfe darin zu sehen.
  double get _retroLeistenknopf => _amRechner ? 26 : 32;

  bool get _retroNiedrig => MediaQuery.sizeOf(context).height < 480;

  Widget _retroGeruest() {
    if (!_appleImInneren) return _retroBuehne();
    final mq = MediaQuery.of(context);
    // UEBER DER TASTATUR ZAEHLT JEDE ZEILE: dort steht die Leiste nicht.
    final tippt = mq.viewInsets.bottom > 0;
    final unten = _zweiSpalten || reiter.contains(screen);
    final rand = mq.size.width >= 600 && !_retroNiedrig ? 8.0 : 3.0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (st.fernloeschung.faellig != null) fernBanner(),
      Expanded(
        child: FocusTraversalGroup(
          child: SafeArea(
            top: false,
            left: false,
            right: false,
            bottom: !unten && screen != 'chat',
            child: Padding(padding: EdgeInsets.all(rand), child: _retroSeite(rand)),
          ),
        ),
      ),
      if (unten && !tippt)
        KeyedSubtree(key: _navSchluessel, child: FocusTraversalGroup(child: _retroLeiste())),
    ]);
  }

  Widget _retroSeite(double rand) {
    if (!_zweiSpalten) {
      final Widget seite = screen == 'chat' ? _retroChatFenster() : _retroFenster(screen);
      if (!reiter.contains(screen)) return KeyedSubtree(key: ValueKey('bild-$screen'), child: seite);
      return GestureDetector(
        key: const ValueKey('bild-reiter'),
        excludeFromSemantics: true,
        onHorizontalDragEnd: (d) {
          final v = d.primaryVelocity ?? 0;
          if (v < -200) _wischeZuReiter(1);
          if (v > 200) _wischeZuReiter(-1);
        },
        child: seite,
      );
    }
    // NUR DIE EINSTELLUNGEN UND "MEINE ID" stehen neben der Liste; wer jemanden hinzufuegt oder
    // etwas nachliest, hat dafuer ein Fenster allein.
    if (!_amSchreibtisch) {
      return Center(
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 640), child: _retroFenster(screen)));
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
          width: _retroListenbreite,
          child: FocusTraversalGroup(child: _retroFenster('chats', aktiv: screen == 'chats'))),
      SizedBox(width: rand),
      Expanded(
        child: FocusTraversalGroup(
          child: switch (screen) {
            'chat' => _retroChatFenster(),
            'chats' => _retroNichtsGewaehlt(),
            final s => Center(
                child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: 702 + RetroRollen.rand), child: _retroFenster(s))),
          },
        ),
      ),
    ]);
  }

  static String _retroSeitenbild(String id) => switch (id) {
        'chats' => 'bubble.left.and.bubble.right',
        'id' => 'qrcode',
        'add' => 'person.crop.circle',
        'test' => 'network',
        'hilfe' => 'questionmark',
        'set-konto' => 'person.crop.circle',
        'set-sperre' => 'lock.fill',
        'set-privat' => 'hand.raised',
        'set-sicherung' => 'archivebox',
        'set-notfall' => 'exclamationmark.octagon.fill',
        'set-meldungen' => 'bell',
        'set-chats' => 'bubble.left.and.bubble.right',
        'set-verbindung' => 'network',
        'set-aussehen' => 'eye',
        'set-ueber' => 'note.text',
        _ => 'gearshape',
      };

  /// Das Fenster einer Seite. Titel, Bild und Weg zurueck in der Leiste, dahinter das Fragezeichen
  /// zu ihrer Antwort in der Hilfe.
  Widget _retroFenster(String id, {bool aktiv = true}) {
    final archiv = id == 'chats' && _zeigeArchiv;
    final titel = t(archiv
        ? 'archived'
        : switch (id) {
            'chats' => 'chats',
            'id' => 'myId',
            'add' => 'addTitle',
            'test' => 'connTest',
            'hilfe' => 'hilfe.titel',
            _ => einstTitel(id),
          });
    final hilfe = _retroMehrName(id);
    return RetroFenster(
      leiste: FocusTraversalGroup(
        child: RetroTitelleiste(
          titel: gross(titel),
          ansage: titel,
          aktiv: aktiv,
          // Ohne Knoepfe darf sie quer niedriger sein.
          hoehe: _retroNiedrig && id == 'chats' && !archiv ? 32 : _retroLeistenhoehe,
          zeichen: _retroSeitenbild(id),
          links: archiv
              ? _retroZurueck(() => setState(() => _zeigeArchiv = false), name: t('backToChats'))
              : reiter.contains(id)
                  ? null
                  : _retroZurueck(_gehZurueck),
          rechts: [
            if (hilfe != null) _retroMehrKnopf(hilfe),
            if (id == 'hilfe' && !_hilfeSucht) _hilfeLupe,
          ],
        ),
      ),
      child: FocusTraversalGroup(
        child: KeyedSubtree(
          key: ValueKey('bild-$id'),
          child: _mitSchirm(
              id,
              () => switch (id) {
                    // Dreht jemand das Geraet, zieht die Liste um, samt dem, was im Suchfeld steht.
                    'chats' => _m3Fest('retro-liste', chatsScreen()),
                    'id' => idScreen(),
                    'add' => addScreen(),
                    'test' => testScreen(),
                    'hilfe' => hilfeScreen(),
                    final s when s != 'set' && istEinstellung(s) => einstSeiteScreen(s),
                    _ => settingsScreen(),
                  }),
        ),
      ),
    );
  }

  Widget _retroZurueck(VoidCallback tun, {String? name}) => RetroBildknopf(
      'chevron.left', name ?? t('barrierefreiheit_semantik.zurueck'), tun,
      groesse: _retroLeistenknopf, kasten: _retroLeistenhoehe);

  /// Zu welcher Antwort der Hilfe das Fragezeichen der Seite [id] fuehrt (mehr_dazu.dart).
  static String? _retroMehrName(String? id) => switch (id) {
        'add' => 'finden',
        final s? when s.startsWith('set-') => mehrDazuSeiten[s.substring(4)],
        _ => null,
      };

  Widget _retroMehrKnopf(String name) => KeyedSubtree(
      key: ValueKey('mehr-dazu-$name'),
      child: RetroBildknopf('fragezeichen', _mehrDazuName(name), () => _zeigeHilfe(name),
          groesse: _retroLeistenknopf, kasten: _retroLeistenhoehe));

  // ---- Die Leiste unten ----

  Widget _retroLeiste() => LayoutBuilder(builder: (_, platz) => _retroLeisteFuer(platz.maxWidth));

  Widget _retroLeisteFuer(double breite) {
    final f = _retroFest;
    // AM BREITEN SCHIRM NUR SO BREIT WIE NOETIG, links beisammen.
    final breit = breite >= 700;
    final aktiv = switch (schirmArt(screen)) {
      'chat' || 'add' => 'chats',
      'test' || 'hilfe' => 'set',
      final s => s,
    };
    final neu = _neuesInChats;
    final knoepfe = [
      for (final (id, name) in [('chats', t('navChats')), ('id', t('navId')), ('set', t('navSet'))])
        _reiterAnsage(
          name,
          gewaehlt: aktiv == id,
          neu: id == 'chats' ? neu : 0,
          knopf: _retroReiter(id, name, neu: id == 'chats' ? neu : 0, an: aktiv == id, schmal: !breit),
        ),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
          color: f.flaeche, border: Border(top: BorderSide(color: f.licht, width: 2))),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(3, 2, 3, 3),
          child: Row(children: [
            for (final (i, k) in knoepfe.indexed) ...[
              if (i > 0) const SizedBox(width: 3),
              if (breit)
                SizedBox(width: 190, child: k)
              else
                Expanded(child: k),
            ],
            if (_retroNiedrig && breit) ...[
              const Spacer(),
              SizedBox(width: 170, child: _retroVerbindung()),
            ],
          ]),
        ),
      ),
    );
  }

  static const _reiterBild = {'chats': 'bubble.left.and.bubble.right', 'id': 'qrcode', 'set': 'gearshape'};

  Widget _retroReiter(String id, String name, {required int neu, required bool an, required bool schmal}) {
    final f = _retroFest;
    return RetroTaste(
      key: ValueKey('reiter-$id'),
      onTap: () => go(id),
      bau: (druck, fokus) {
        final tief = an || druck;
        final wort = FittedBox(
          fit: BoxFit.scaleDown,
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(gross(name),
                  maxLines: 1, style: RetroSchrift.genau(schmal ? 12.5 : 14, fett: an, farbe: f.tinte, hoehe: 1.2)),
              if (neu > 0 && !schmal) ...[const SizedBox(width: 7), _retroReiterZahl(neu)],
            ]),
          ),
        );
        final bild = Stack(clipBehavior: Clip.none, children: [
          RetroZeichen(_reiterBild[id]!, groesse: 24),
          if (neu > 0 && schmal) PositionedDirectional(start: 18, top: -3, child: _retroReiterZahl(neu)),
        ]);
        return ExcludeSemantics(
          child: RetroFokus(
            an: fokus,
            innen: 4,
            child: Container(
              width: double.infinity,
              constraints: BoxConstraints(minHeight: _retroNiedrig ? 48 : schmal ? 54 : 48),
              padding: EdgeInsets.fromLTRB(tief ? 6 : 4, tief ? 5 : 3, 4, tief ? 3 : 5),
              alignment: Alignment.center,
              decoration: tief
                  ? RetroKasten(f, RetroArt.versenkt, color: f.flaecheHell)
                  : RetroKasten(f, RetroArt.erhaben, color: f.flaeche),
              child: schmal && !_retroNiedrig
                  ? Column(mainAxisSize: MainAxisSize.min, children: [bild, const SizedBox(height: 2), wort])
                  : Row(mainAxisSize: MainAxisSize.min, children: [
                      bild,
                      const SizedBox(width: 9),
                      Flexible(child: wort),
                    ]),
            ),
          ),
        );
      },
    );
  }

  Widget _retroReiterZahl(int n) => Container(
        key: const ValueKey('reiter-zahl'),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
        color: _retro!.wahl,
        child: Text(n > 99 ? '99+' : '$n',
            textScaler: TextScaler.noScaling,
            style: RetroSchrift.genau(11, fett: true, farbe: _retro!.aufWahl, hoehe: 1.2)),
      );

  // ---- Leer und Buehne ----

  /// Rechts, bis jemand einen Chat waehlt: der leere Schreibtisch mit einem kleinen Fenster.
  Widget _retroNichtsGewaehlt() => Center(
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: RetroFenster(
              fuellt: false,
              leiste: const RetroTitelleiste(titel: 'BitDM', zeichen: 'bitdm', hoehe: 34),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(children: [
                  const RetroZeichen('bubble.left.and.bubble.right', groesse: 48),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(t(contacts.isEmpty && st.gruppen.isEmpty ? 'noChats' : 'chooseChat'),
                        style: RetroSchrift.genau(15, farbe: p.ink)),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );

  /// Alles, bevor BitDM offen ist: Einrichten, die zwoelf Woerter, der Sperrbildschirm. Ein Fenster
  /// auf dem Schreibtisch, am Telefon fast so gross wie der Schirm.
  Widget _retroBuehne() {
    final mq = MediaQuery.of(context);
    final eng = mq.size.width < 600 || mq.size.height < 600;
    final sperre = st.bereit && st.gesperrt && !_sperrHilfe;
    final fenster = RetroFenster(
      fuellt: !sperre && (eng || !_einstiegBreit),
      leiste: _sperreKnapp
          ? null
          : RetroTitelleiste(titel: 'BitDM', zeichen: 'bitdm', hoehe: mq.size.height < 480 ? 32 : 38),
      child: buildScreen(),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (st.fernloeschung.faellig != null && st.hatIdentitaet && !st.gesperrt) fernBanner(),
      Expanded(
        child: SafeArea(
          top: false,
          left: false,
          right: false,
          child: Padding(
            padding: EdgeInsets.all(eng ? (sperre && mq.size.height >= 600 ? 12 : 3) : 24),
            child: Center(
              child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: sperre ? 440 : 560), child: fenster),
            ),
          ),
        ),
      ),
    ]);
  }
}
