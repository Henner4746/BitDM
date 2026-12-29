// apple_chat.dart — das Thema "Liquid Glass": die Unterhaltung.
//
// Teil von home.dart (part). Kopf und Schreibzeile schweben als Glas ueber dem
// Verlauf (apple_rahmen.dart); Blasen, Zeiten und Reaktionen stehen wie in Apples
// Nachrichten. Was in einer Blase steht, baut weiter nachricht.dart.
part of '../home.dart';

extension _AppleChat on _HomeState {
  // ---- Verlauf ----

  Widget _appleVerlauf(_Verdeckt platz) {
    final cid = chat ?? c1;
    final mq = MediaQuery.of(context);
    return MediaQuery(
      data: mq.copyWith(padding: EdgeInsets.only(top: platz.kopf, bottom: platz.fuss)),
      child: verlaufsFlaeche(
        cid,
        st.verlaufVon(cid),
        _chatHinweise(cid),
        rand: EdgeInsets.fromLTRB(
            appleHand ? _handRand.links : _appleLinks + 16,
            platz.kopf + mass(_appleLuft, 8),
            appleHand ? _handRand.rechts : 16,
            platz.fuss + mass(_appleLuft, 12)),
        knopf: (neue, tun) =>
            _MeldetNachUnten(stand: _nachUntenStand, neue: neue, tun: tun),
      ),
    );
  }

  /// Der Knopf "nach unten". Er steht auf dem Glas, die Liste darunter; was er
  /// zeigt, meldet sie ueber [_nachUntenStand].
  ///
  /// AUF DEM iPHONE LIEGT ER FAST IMMER AUF EINER NACHRICHT, der Schirm ist schmal. Dort kommt
  /// er deshalb nur, solange jemand nach unten rollt ([_pfeilRollt]) oder Neues wartet, rechts
  /// ueber dem Mikrofon.
  Widget _appleNachUnten() => ValueListenableBuilder(
        valueListenable: _nachUntenStand,
        builder: (_, stand, _) => !appleHand
            ? (stand == null
                ? const SizedBox.shrink()
                : _vorgelesen(3, _nachUntenKnopf(stand.neue, stand.tun)))
            : ValueListenableBuilder(
                valueListenable: _pfeilRollt,
                builder: (_, rollt, _) => _KommtUndGeht(
                  an: stand != null && (rollt || stand.neue > 0),
                  stand: stand,
                  bau: (s, weg) => _vorgelesen(3, _nachUntenKnopf(s!.neue, s.tun, weg: weg)),
                ),
              ),
      );

  /// iPhone: Der Verlauf rollt. Er steht auf dem Kopf (`reverse`): kleiner heisst nach unten.
  void _verlaufRollt(double weg) {
    if (weg > -1) return;
    _pfeilRollt.value = true;
    _pfeilZeit?.cancel();
    _pfeilZeit = Timer(const Duration(seconds: 2), () => _pfeilRollt.value = false);
  }

  Widget _nachUntenKnopf(int neue, VoidCallback tun, {bool weg = false}) {
    final f = _apple!;
    final name = neue == 0
        ? t('n_verlauf.nachUnten')
        : t(neue == 1 ? 'n_verlauf.nachUntenEine' : 'n_verlauf.nachUntenNeue')
            .replaceFirst('{n}', '$neue');
    if (neue == 0) {
      return _appleRundknopf('chevron.down', name, tun,
          key: const ValueKey('nach-unten'), imTitel: false, zeichenGroesse: mass(14, 12),
          groesse: mass(_appleKnopf, 36), blende: true, weg: weg);
    }
    return Semantics(
      liveRegion: true,
      child: _knopfAnsage(name, true, AppleDruck(
        key: const ValueKey('nach-unten'),
        onTap: tun,
        bau: (_, _, _) => _handFlaeche(ExcludeSemantics(
          child: _glasForm(
            SizedBox(
              height: mass(_appleKnopf, 36),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 13),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(neue > 99 ? '99+' : '$neue',
                      key: const ValueKey('nach-unten-zahl'),
                      style: systemschrift(13, gewicht: FontWeight.w600, farbe: f.aufTon)),
                  const SizedBox(width: 7),
                  Zeichen('chevron.down', groesse: 12, gewicht: Gewicht.fett, farbe: f.aufTon),
                ]),
              ),
            ),
            ton: f.blase,
          ),
        )),
      )),
    );
  }

  // ---- Kopf ----

  /// Unter dem Namen im Chatkopf: wie es um den Chat steht, und bei einem Spitznamen die
  /// kurze ID. AUF DEM IPHONE GANZ ODER GAR NICHT: von "BITD…2L-X" blieb auf dem kleinen
  /// "BITD…", und das sagt nichts.
  Widget _appleUnterzeile(String text, String? id, TextStyle stil) {
    if (!appleHand || id == null) {
      return Text.rich(
          TextSpan(text: text, children: [
            if (id != null) TextSpan(text: '  $id', style: _alsKennung(const TextStyle())),
          ]),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: stil);
    }
    return Builder(
      builder: (ctx) => ClipRect(
        child: SizedBox(
          height: MediaQuery.textScalerOf(ctx).scale(stil.fontSize!) * 1.2,
          // Was nicht mehr danebenpasst, rutscht in die zweite Reihe, und die ist nicht zu
          // sehen.
          child: Wrap(spacing: 7, runSpacing: 4, children: [
            Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: stil),
            Text(id, maxLines: 1, style: _alsKennung(stil)),
          ]),
        ),
      ),
    );
  }

  /// Schrift in einer Leiste waechst auf dem iPhone nur begrenzt mit, wie bei Apple: sonst
  /// passt neben den Knoepfen kein Name mehr. Am Mac aendert das nichts.
  Widget _inLeiste(double hoechstens, Widget kind) => appleHand
      ? MediaQuery.withClampedTextScaling(maxScaleFactor: hoechstens, child: kind)
      : kind;

  Widget _appleChatKopf() {
    final f = _apple!;
    final cid = chat ?? c1;
    final g = st.gruppeZu(cid);
    final notizen = st.istNotizen(cid);
    void auf() => g != null || Gruppe.istGruppenId(cid)
        ? gruppenBlatt(cid)
        : (() {
            setState(() => sheet = true);
            _ladePruefnummer(cid);
          })();
    final tippt = st.tipptGerade(cid);
    final frist = st.fristFuer(cid);
    final schmal = !_appleMitSeite;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
      Padding(
        padding: appleHand
            ? EdgeInsets.fromLTRB(_handRand.links, _handRand.oben, _handRand.rechts, 8)
            : EdgeInsets.fromLTRB(schmal ? _appleAmpel : 12, (_appleOben - _appleKnopf) / 2, 12,
                (_appleOben - _appleKnopf) / 2),
        child: Row(children: [
          if (!_zweiSpalten) ...[
            _appleRundknopf('chevron.left', t('barrierefreiheit_semantik.zurueck'), () => go('chats')),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Semantics(
              container: true,
              button: !notizen,
              child: AppleDruck(
                onTap: notizen ? null : auf,
                bau: (ueber, druck, fokus) => _glasForm(
                  griff: true,
                  // MINDESTENS so hoch: bei "Sehr gross" passen Name und Unterzeile nicht
                  // in 36 Punkt.
                  ConstrainedBox(
                    constraints: BoxConstraints(minHeight: _appleKnopf),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(mass(4, 5), 2, mass(15, 16), 2),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        if (g != null) _appleGruppenbild(g, mass(28, 34)) else _appleBild(cid, mass(28, 34)),
                        const SizedBox(width: 8),
                        Flexible(
                          child: _inLeiste(1.35, Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(mainAxisSize: MainAxisSize.min, children: [
                                  Flexible(
                                    child: Text(g?.name ?? (notizen ? t('notes') : kontaktTitel(cid)),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: _alsKennung(
                                            systemschrift(mass(13, 16), genau: true, gewicht: FontWeight.w600, farbe: f.glasText, hoehe: 1.2),
                                            wenn: g == null && !notizen && st.spitznameVon(cid) == null)),
                                  ),
                                  if (g == null && !notizen && st.istGeprueft(cid)) ...[
                                    const SizedBox(width: 4),
                                    Semantics(
                                      key: const ValueKey('kopf-geprueft'),
                                      label: t('schluessel_pruefung.abzeichen'),
                                      child: Zeichen('checkmark.seal.fill', groesse: 11, farbe: f.glasText),
                                    ),
                                  ],
                                ]),
                                _appleUnterzeile(
                                    tippt
                                        ? gross(t('typing'))
                                        : g != null
                                            ? _mitgliederZahl(g.mitglieder.length)
                                            : t(notizen ? 'n_zeit.notizKopf' : 'encDetails')
                                                .split(' · ')
                                                .first,
                                    !tippt && g == null && !notizen && st.spitznameVon(cid) != null
                                        ? kurzId(cid)
                                        : null,
                                    systemschrift(mass(10, 11.5),
                                        genau: true,
                                        gewicht: FontWeight.w500,
                                        farbe: tippt ? f.glasText : f.glasText2,
                                        hoehe: 1.2)),
                              ])),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
            )),
          ),
          SizedBox(width: mass(12, 8)),
          if (_fristWaehlbar(cid) || !notizen)
            _glasForm(
              griff: true,
              SizedBox(
                height: _appleKnopf,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (_fristWaehlbar(cid))
                      _knopfAnsage(
                        '${t('selfDestruct')}: ${fristText(frist)}',
                        true,
                        AppleDruck(
                          key: const ValueKey('frist-knopf'),
                          onTap: () => _waehleFrist(cid),
                          bau: (ueber, druck, fokus) => ExcludeSemantics(child: Container(
                            height: mass(30, 38),
                            constraints: BoxConstraints(minWidth: mass(34, 42)),
                            alignment: Alignment.center,
                            padding: EdgeInsets.symmetric(horizontal: frist == null ? 0 : 9),
                            decoration: ShapeDecoration(
                                // GILT EINE FRIST, ist der Knopf gefuellt: Schrift in der
                                // Akzentfarbe waere vor einem Foto nicht zu lesen.
                                color: frist != null
                                    ? f.blase
                                    : druck
                                        ? f.fuell
                                        : ueber || fokus
                                            ? f.fuellHauch
                                            : null,
                                shape: const StadiumBorder()),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Zeichen('timer',
                                  groesse: 15,
                                  gewicht: Gewicht.mittel,
                                  farbe: frist == null ? f.glasText : f.aufAkzent),
                              if (frist != null) ...[
                                const SizedBox(width: 5),
                                Text(fristText(frist),
                                    style: systemschrift(12, gewicht: FontWeight.w600, farbe: f.aufAkzent)),
                              ],
                            ]),
                          )),
                        ),
                      ),
                    if (!notizen)
                      _appleZeichenKnopf(
                          'info.circle',
                          t(Gruppe.istGruppenId(cid)
                              ? 'barrierefreiheit_semantik.gruppenInfo'
                              : 'barrierefreiheit_semantik.chatInfo'),
                          auf,
                          flaeche: mass(34, 34.5),
                          groesse: 15,
                          farbe: f.glasText),
                  ]),
                ),
              ),
            ),
        ]),
      ),
      ..._appleFernBalken(),
      if (st.angeheftete(cid).isNotEmpty)
        Padding(
          padding: EdgeInsets.fromLTRB(
              appleHand ? _handRand.links : 12, 0, appleHand ? _handRand.rechts : 12, 6),
          child: _glasForm(_mitPalette(f.palInLeisten, () => angeheftetLeiste(cid)), rundung: 18),
        ),
    ]);
  }

  // ---- Fuss ----

  /// Wie leicht eine Leiste weicht ([LeistenSaeule]). Zuletzt die Vorschlaege zu dem, was man
  /// gerade tippt.
  int _leistenRang(Widget l) => switch (l.key) {
        ValueKey(value: 'befehls-leiste' || 'erwaehnungs-leiste') => -1,
        ValueKey(value: 'netz-zeile') => 1,
        ValueKey(value: 'geplant') => 2,
        _ => 0,
      };

  /// Ob eine dasteht, die nicht weichen soll.
  bool _leistenDa(String cid) => _chatLeisten(cid).any((l) =>
      _leistenRang(l) <= 0 && l is! SizedBox && !(l is TextFieldTapRegion && l.child is SizedBox));

  /// Alles unter dem Verlauf: die Leisten, die gerade etwas zu sagen haben, jede als
  /// eigene Tafel, und die Schreibzeile.
  Widget _appleChatFuss() {
    final cid = chat ?? c1;
    final raus = Gruppe.istGruppenId(cid) && !(st.gruppeZu(cid)?.aktiv ?? false);
    final leisten = _mitPalette(_apple!.palInLeisten, () => _chatLeisten(cid));
    // WIRD ES ENG, gehen zuerst "… geplante Nachrichten" und "Keine Verbindung": beides steht auch
    // im Verlauf und in der Liste.
    final raenge = [for (final l in leisten) _leistenRang(l)];
    return Padding(
      // DIE SCHREIBZEILE WANDERT MIT DER TASTATUR: Flutter meldet deren Weg Bild fuer Bild.
      padding: appleHand
          ? EdgeInsets.fromLTRB(_handRand.links, 4, _handRand.rechts,
              math.max(_handTastatur + 8, _handUnten(_handRand.quer ? 24 : 28)))
          : const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: NotificationListener<ScrollNotification>(
        // Was hier rollt, ist nicht der Verlauf.
        onNotification: (_) => true,
        child: LeistenSaeule(zeile: _einZeilig, rang: raenge, children: [
          for (final (i, leiste) in leisten.indexed)
            _NurMitInhalt(
                key: leiste.key ?? ValueKey('leiste-$i'),
                abstand: 8,
                child: _glasForm(
                    raenge[i] <= 0 && leiste is! SizedBox
                        ? SingleChildScrollView(primary: false, child: leiste)
                        : GanzOderGar(child: leiste),
                    rundung: 18)),
          if (raus || st.istBlockiert(cid))
            _glasForm(
                _mitPalette(_apple!.palInLeisten,
                    () => raus ? nichtMehrDabei(cid) : blockiertZeile(cid)),
                rundung: 18)
          else
            _appleSchreibzeile(cid),
        ]),
      ),
    );
  }

  /// So hoch ist eine Zeile im Schreibfeld, hoechstens [groesstens]-mal so gross wie gezeichnet.
  double _zeilenhoehe(double groesstens) {
    final z = TextPainter(
        text: TextSpan(text: 'Xg', style: mono(size: 14)),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: groesstens))
      ..layout();
    final hoehe = z.height;
    z.dispose();
    return hoehe;
  }

  /// So hoch ist das Schreibfeld mit einer Zeile, auch mit grosser Schrift ([_appleSchreibzeile]).
  double get _einZeilig => appleHand
      ? math.max(_appleKnopf, 21 + _zeilenhoehe(1.8))
      : math.max(_appleKnopf, 15 + _zeilenhoehe(double.infinity));

  Widget _appleSchreibzeile(String cid) {
    return KeyedSubtree(
      key: const ValueKey('eingabezeile'),
      child: TextFieldTapRegion(
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          if (nimmtAuf(cid)) ..._appleAufnahme(cid) else ...[
            Builder(
              builder: (ctx) => _appleRundknopf('plus', t('barrierefreiheit_semantik.mehrAnhaengen'), () {
                final knopf = ctx.findRenderObject()! as RenderBox;
                plusMenue(cid, ueber: knopf.localToGlobal(Offset.zero));
              }, imTitel: false),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _glasForm(
                Container(
                  // UEBER DIE HOEHE UND NICHT UEBER `maxLines`: mit einer Zeile waere es ein
                  // einzeiliges Feld, und Flutter naehme die Umbrueche aus dem Text.
                  constraints: BoxConstraints(
                      minHeight: _appleKnopf,
                      maxHeight: _handEng ? _einZeilig : double.infinity),
                  alignment: Alignment.centerLeft,
                  padding: appleHand
                      ? const EdgeInsets.fromLTRB(16, 10, 16, 11)
                      : const EdgeInsets.fromLTRB(15, 7, 15, 8),
                  child: _inLeiste(1.8, _mitPalette(_apple!.palAufGlas, () => _schreibFeld(cid))),
                ),
                rundung: _appleKnopf / 2,
              ),
            ),
            const SizedBox(width: 8),
            _appleSendePlatz(cid),
          ],
        ]),
      ),
    );
  }

  /// Aufnahme oder Senden, ein Platz fuer beides — dieselben Regeln wie [sendePlatz].
  Widget _appleSendePlatz(String cid) => ValueListenableBuilder<TextEditingValue>(
        valueListenable: draftCtl,
        builder: (context, wert, _) {
          final f = _apple!;
          final leer = wert.text.trim().isEmpty;
          final bilder = _bearbeitungsZiel == null && _teilen.vorbereitetFuer(cid).isNotEmpty;
          if (leer && !bilder && st.spracheMoeglich && _bearbeitungsZiel == null) {
            return _appleErstBeimLoslassen('mic', t('voice'), () {
              // VOR DER AUFNAHME: danach hoerte man den Stoss darin.
              AppleHaptik.stoss();
              unawaited(_starteAufnahme(cid));
            }, key: const ValueKey('mikro-bereit'));
          }
          final bereit = !leer || bilder;
          return Tooltip(
            message: t(appleHand ? 'chat_bedienung.planen_halten' : 'chat_bedienung.planen_pc'),
            child: OhneBrowserMenue(
              child: GestureDetector(
                key: const ValueKey('senden-knopf'),
                excludeFromSemantics: true,
                onLongPress: () {
                  AppleHaptik.gehalten();
                  _planeSenden();
                },
                onSecondaryTap: _planeSenden,
                child: _appleRundknopf(
                  _bearbeitungsZiel == null ? 'arrow.up' : 'checkmark',
                  t('send'),
                  () {
                    if (draftCtl.text.trim().isNotEmpty) {
                      AppleHaptik.stoss();
                      unawaited(send());
                    } else if (bilder && !_teilen.sendet && st.versandFrei) {
                      AppleHaptik.stoss();
                      unawaited(_sendeGeteilte(cid));
                    }
                  },
                  imTitel: false,
                  // OHNE TEXT GRAU: man sieht der Zeile an, ob es etwas zu senden gibt.
                  ton: bereit ? f.blase : null,
                  farbe: bereit ? f.aufTon : f.glasText2,
                ),
              ),
            ),
          );
        },
      );

  /// Die Schreibzeile, solange aufgenommen wird ([aufnahmeZeile]).
  List<Widget> _appleAufnahme(String cid) {
    final f = _apple!;
    return [
      _appleRundknopf('trash', t('voiceDiscard'), _verwirfAufnahme,
          key: const ValueKey('aufnahme-verwerfen'), imTitel: false),
      const SizedBox(width: 8),
      Expanded(
        child: _glasForm(
          SizedBox(
            height: _appleKnopf,
            child: Padding(
              padding: const EdgeInsets.only(left: 14, right: 5),
              child: Row(children: [
                AtmenderPunkt(farbe: f.rot, aktiv: true, groesse: 8),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(_aufnahmeDauer(),
                      semanticsLabel: '${t('n_anhang.nimmtAuf')} ${_aufnahmeDauer()}',
                      style: systemschrift(13, farbe: f.glasText)
                          .copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                ),
                Semantics(
                  button: true,
                  toggled: _spracheEinmal,
                  enabled: true,
                  label: t('onceToggle'),
                  child: AppleDruck(
                    key: const ValueKey('sprache-einmal'),
                    onTap: () => setState(() => _spracheEinmal = !_spracheEinmal),
                    bau: (ueber, druck, fokus) => ExcludeSemantics(
                      child: Container(
                        height: mass(26, 34),
                        padding: EdgeInsets.symmetric(horizontal: mass(10, 13)),
                        alignment: Alignment.center,
                        decoration: ShapeDecoration(
                            color: _spracheEinmal ? f.blase : f.fuell, shape: const StadiumBorder()),
                        child: Text('1×',
                            style: systemschrift(12,
                                gewicht: FontWeight.w600, farbe: _spracheEinmal ? f.aufAkzent : f.text)),
                      ),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
      const SizedBox(width: 8),
      _appleErstBeimLoslassen('arrow.up', t('voiceSend'), () => _schickeAufnahme(cid),
          key: const ValueKey('mikro-laeuft'), ton: f.blase, farbe: f.aufTon),
    ];
  }

  /// Aufnehmen und die Aufnahme senden ([_NichtSofort]). DER NAME UND DIE AKTION STEHEN
  /// AUF EINEM KNOTEN: der Knopf darunter nimmt keinen Druck an, und ohne das hier hing
  /// die Aktion fuer die Vorlesefunktion namenlos am ganzen Fenster.
  Widget _appleErstBeimLoslassen(String zeichen, String name, VoidCallback tun,
          {required Key key, Color? ton, Color? farbe}) =>
      Semantics(
        container: true,
        button: true,
        label: name,
        onTap: tun,
        excludeSemantics: true,
        child: _NichtSofort(
          key: key,
          onTap: tun,
          child: IgnorePointer(
            child: _appleRundknopf(zeichen, name, tun, imTitel: false, ton: ton, farbe: farbe),
          ),
        ),
      );

  // ---- Blasen ----

  /// Ob [a] und [b] ein Zug sind: derselbe Mensch, kurz hintereinander, nichts
  /// dazwischen. Dann ruecken sie zusammen, und nur die letzte traegt Zeit und Zipfel.
  bool _einZug(Message? a, Message? b) =>
      a != null &&
      b != null &&
      a.senderId == b.senderId &&
      b.timestamp.difference(a.timestamp).abs() < const Duration(minutes: 5) &&
      a.timestamp.toLocal().day == b.timestamp.toLocal().day;

  Widget _appleBlase(String cid, Message m, int i, String zeit) {
    final f = _apple!;
    final me = m.isMine;
    final alle = st.verlaufVon(cid);
    final davor = i > 0 && i <= alle.length ? alle[i - 1] : null;
    final danach = i + 1 < alle.length ? alle[i + 1] : null;
    final letzteImZug = !_einZug(m, danach);
    final ersteImZug = !_einZug(davor, m);
    final nichtDa = _nichtDa(cid, m);
    final gruppe = Gruppe.istGruppenId(cid);
    final reaktionen = st.reaktionenZu(cid, m.id);
    final bezug = st.bezugVon(m);
    final a = m.kind == MessageKind.anhang && !m.widerrufen ? st.anhangZu(cid, m.id) : null;
    // EIN FOTO STEHT FUER SICH, ohne Blase darum.
    final foto = a != null &&
        !a.einmal &&
        m.antwortAuf == null &&
        a.zustand == AnhangZustand.da &&
        a.pfad != null &&
        istBildName(a.name) &&
        a.groesse <= AppState.vorschauGrenze &&
        m.status != MessageStatus.sending;
    final fest = const {MessageKind.umfrage, MessageKind.zahlung, MessageKind.zahlungsbeleg}
            .contains(m.kind) &&
        !m.widerrufen;
    final farbe = me ? f.blase : f.fremd;
    // Wie weit links von der Blase die Seitenleiste aufhoert; dahinter geht der Inhalt
    // als Spiegelbild weiter ([AppleSpiegel]).
    final spiegel = me || !_appleMitSeite || f.deckend ? null : gruppe ? 50.0 : 16.0;

    final Widget inhalt = foto
        ? _appleFoto(cid, m, a, spiegel)
        : _mitPalette(me ? f.palInBlase : p, () {
            final spalte = Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment:
                  bezug != null || m.antwortAuf != null ? CrossAxisAlignment.stretch : CrossAxisAlignment.start,
              children: [
                ..._blasenInhalt(cid, m, bezug),
                if (nichtDa) ..._blasenNichtDa(cid, m),
              ],
            );
            return CustomPaint(
              painter: _AppleBlasenform(farbe, rechts: me, zipfel: letzteImZug, spiegel: spiegel),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                    mass(12, 14), mass(7, 9), mass(12, 14), mass(8, 10)),
                child: fest
                    ? SizedBox(
                        width: appleHand ? math.min(290, _appleBlasenbreite - 28) : 270, child: spalte)
                    : m.antwortAuf != null && !m.widerrufen
                        ? IntrinsicWidth(child: spalte)
                        : spalte,
              ),
            );
          });

    // DIE ZEIT STEHT UNTER DEM ZUG, nicht in jeder Blase. Was eine einzelne betrifft
    // (bearbeitet, Stern, Restzeit, noch nicht hinaus), steht immer da.
    final eigenes = m.sternAm != null ||
        m.bearbeitet ||
        m.verfaelltAm != null ||
        m.ueberNaehe ||
        nichtDa ||
        AppState.nochGeplant(m) ||
        (me && m.status == MessageStatus.sending);
    final zeigeFuss = (letzteImZug || eigenes) && !_istGescheitert(m);
    final blase = WischZumAntworten(
      onAntworten: !m.widerrufen && _kannSchreiben(cid) ? () => _antworteAuf(m) : null,
      pfeilFarbe: f.akzentText,
      beiSchwelle: AppleHaptik.stoss,
      child: NachrichtFokus(
      an: _imFenster && !appleHand,
      farbe: f.akzent,
      rundung: 18,
      onMenue: (stelle) => nachrichtMenue(cid, m, stelle: stelle),
      child: GestureDetector(
        excludeFromSemantics: true,
        onLongPress: appleHand ? null : () => nachrichtMenue(cid, m),
        // Das Menue geht neben dem Finger auf, und das Geraet tippt zurueck, wie bei Apple.
        onLongPressStart: !appleHand
            ? null
            : (d) {
                AppleHaptik.gehalten();
                nachrichtMenue(cid, m, stelle: d.globalPosition);
              },
        onSecondaryTapUp: (d) => nachrichtMenue(cid, m, stelle: d.globalPosition),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: _appleBlasenbreite),
          child: appleHand ? Abzug(kennung: 'nachricht-${m.id}', child: inhalt) : inhalt,
        ),
      )),
    );
    final mitGesicht = gruppe && !me;
    return Padding(
      padding: EdgeInsets.only(bottom: letzteImZug ? 10 : zeigeFuss ? 5 : 2),
      child: Column(crossAxisAlignment: me ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
        if (mitGesicht && ersteImZug)
          Padding(
            padding: const EdgeInsets.only(left: 46, bottom: 2),
            child: _mitgliedName(m),
          ),
        ZeileMitMenueknopf(
          rechts: me,
          knopf: _menueknopf(cid, m),
          blase: _alsNachricht(cid, m, Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (mitGesicht)
                SizedBox(
                    width: 34,
                    child: letzteImZug
                        ? Align(
                            alignment: Alignment.bottomLeft,
                            heightFactor: 1,
                            child: _appleBild(m.senderId, 26))
                        : null),
              Flexible(
                child: _AppleMitReaktion(
                  rechts: me,
                  reaktion: reaktionen.isEmpty ? null : reaktionsLeiste(cid, m, reaktionen),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: me ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                    children: [
                      blase,
                      if (zeigeFuss)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(6, 3, 6, 0),
                          child: _blasenFuss(cid, m, zeit, nichtDa: nichtDa),
                        )
                      else
                        // Vorgelesen wird die Zeit an jeder.
                        Semantics(
                            label: [zeit, if (me) _hakenAnsage(m, nichtDa: nichtDa)].join(', '),
                            child: const SizedBox.shrink()),
                    ],
                  ),
                ),
              ),
            ],
          )),
        ),
        if (_istGescheitert(m)) _gescheitertZeile(cid, m),
      ]),
    );
  }

  /// Hoechstens zwei Drittel der Spalte, wie in Nachrichten.
  double get _appleBlasenbreite =>
      appleHand
          ? ((MediaQuery.sizeOf(context).width - _handRand.links - _handRand.rechts) * 0.8)
              .clamp(220.0, 420.0)
          : ((MediaQuery.sizeOf(context).width - _appleLinks) * 0.62).clamp(220.0, 460.0);

  Widget _mitgliedName(Message m) => ExcludeSemantics(
        child: GestureDetector(
          key: ValueKey('absender-${m.id}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => mitgliedBlatt(m.senderId),
          child: absenderZeile(m.senderId),
        ),
      );

  /// Eine Sprachnachricht: Abspielen, der Balken und die Zeit in einer Zeile.
  Widget _appleSprache(String cid, AnhangEintrag a) {
    // Die Farben der Blase: gebaut wird erst spaeter, bei jedem Ton neu.
    final pal = p;
    // NEBEN EINER BLAUEN BLASE DASSELBE BLAU, nicht das hellere des Systems.
    final knopf = identical(pal, _apple!.palInBlase) ? pal.accent : _apple!.blase;
    final schluessel = (cid, a.messageId);
    final s = st.spieler;
    return ListenableBuilder(
      listenable: s,
      builder: (_, _) => _mitPalette(pal, () {
        final dran = s.istDran(schluessel);
        final spielt = dran && !s.pausiert;
        void los() => unawaited(_spieleSprache(cid, a));
        return SizedBox(
          width: mass(224, 244),
          child: Row(children: [
            _knopfAnsage(
              t(spielt ? 'n_anhang.pause' : 'voicePlay'),
              true,
              AppleDruck(
                onTap: los,
                // [pal] UND NICHT [p]: gebaut wird spaeter, und dann gilt wieder die
                // Palette des Themas. In der eigenen Blase war der Knopf blau auf blau.
                bau: (_, druck, fokus) => AppleRing(
                  an: fokus,
                  farbe: pal.accent,
                  child: Container(
                    key: ValueKey('sprache-spielen-${a.messageId}'),
                    width: mass(30, 38),
                    height: mass(30, 38),
                    alignment: Alignment.center,
                    decoration: ShapeDecoration(
                        color: druck ? knopf.withValues(alpha: 0.75) : knopf,
                        shape: const CircleBorder()),
                    child: Zeichen(spielt ? 'pause.fill' : 'play.fill', groesse: 13, farbe: pal.onAcc),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Semantics(
                  label: t('voice'),
                  child: fortschrittsBalken(dran ? s.anteil : 0, mitZahl: false)),
            ),
            const SizedBox(width: 10),
            FutureBuilder<Duration?>(
              future: st.sprachDauer(a),
              builder: (_, f) {
                final ganz = dran && s.dauer > Duration.zero ? s.dauer : f.data;
                return Text(
                    dran
                        ? dauerText(s.stand)
                        : ganz != null
                            ? dauerText(ganz)
                            : groesseText(a.groesse, lang),
                    key: ValueKey('sprache-zeit-${a.messageId}'),
                    semanticsLabel: ganz == null ? null : _dauerAnsage(ganz),
                    style: systemschrift(12, farbe: pal.ink)
                        .copyWith(fontFeatures: const [FontFeature.tabularFigures()]));
              },
            ),
            // DAS TEMPO ERST, WENN ES ETWAS ZU HOEREN GIBT — oder wenn es verstellt ist.
            if (dran || s.tempo != 1) ...[
              const SizedBox(width: 6),
              _knopfAnsage(
                t('n_anhang.tempo').replaceFirst('{x}', _tempoText(s.tempo)),
                true,
                AppleDruck(
                  onTap: () => unawaited(s.naechstesTempo()),
                  bau: (ueber, _, _) => ExcludeSemantics(
                    child: Container(
                      key: ValueKey('sprache-tempo-${a.messageId}'),
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: ShapeDecoration(color: ueber ? pal.tint : pal.surf2, shape: const StadiumBorder()),
                      child: Text(_tempoText(s.tempo),
                          style: systemschrift(11, gewicht: FontWeight.w600, farbe: pal.ink)),
                    ),
                  ),
                ),
              ),
            ],
          ]),
        );
      }),
    );
  }

  Widget _appleFoto(String cid, Message m, AnhangEintrag a, double? spiegel) {
    final f = _apple!;
    final breit = appleHand ? math.min(300.0, _appleBlasenbreite) : 300.0, hoch = appleHand ? breit * 0.7 : 210.0;
    return FutureBuilder<Uint8List?>(
      future: st.anhangVorschau(cid, a),
      builder: (_, s) {
        // Mit Grund: weiss auf weiss stuende der Satz auf dem iPhone sonst in einer Luecke.
        Widget geht() => Container(
            color: f.fremd,
            alignment: Alignment.center,
            padding: const EdgeInsets.all(14),
            child: Text(t('imageUnreadable'),
                textAlign: TextAlign.center, style: systemschrift(11, farbe: f.text2)));
        final fertig = s.connectionState == flutter.ConnectionState.done;
        final b = s.data;
        return Stack(clipBehavior: Clip.none, children: [
          if (spiegel != null && b != null)
            Positioned(
              left: -2 * spiegel - breit - AppleSpiegel.auslauf,
              top: -AppleSpiegel.auslauf,
              width: breit + 2 * AppleSpiegel.auslauf,
              height: hoch + 2 * AppleSpiegel.auslauf,
              child: AppleSpiegel(b,
                  foto: Size(breit, hoch), grund: f.grund, dunkel: f.dunkel),
            ),
          _knopfAnsage(t('barrierefreiheit_semantik.bildOeffnen'), true, GestureDetector(
            key: ValueKey('bild-${m.id}'),
            onTap: () => zeigeBild(cid, a),
            child: ClipRSuperellipse(
              borderRadius: BorderRadius.circular(mass(18, 20)),
              child: Container(
                width: breit,
                height: hoch,
                color: f.gruppe,
                alignment: Alignment.center,
                child: !fertig
                    ? null
                    : b == null
                        ? geht()
                        : Image(
                            image: ResizeImage(GeprueftesSpeicherbild(b), width: 900),
                            width: breit, height: hoch, fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => geht()),
              ),
            ),
          )),
        ]);
      },
    );
  }
}

/// Eine Blase und die Reaktionen auf ihrer oberen Ecke.
///
/// DER PLATZ DAFUER GEHOERT DAZU, nach oben und zur Seite: ausserhalb nimmt Flutter keinen
/// Klick an. Haengen an einem kurzen "Ok" vier davon, sind sie breiter als die Blase; dann
/// bleibt die Blase aussen stehen, und die Reaktionen reichen ueber sie hinaus.
class _AppleMitReaktion extends SlottedMultiChildRenderObjectWidget<bool, RenderBox> {
  const _AppleMitReaktion({required this.rechts, required this.reaktion, required this.child});

  final bool rechts;
  final Widget? reaktion, child;

  @override
  Iterable<bool> get slots => const [false, true];
  @override
  Widget? childForSlot(bool slot) => slot ? reaktion : child;
  @override
  _RenderMitReaktion createRenderObject(BuildContext context) => _RenderMitReaktion(rechts);
  @override
  void updateRenderObject(BuildContext context, _RenderMitReaktion renderObject) =>
      renderObject.rechts = rechts;
}

class _RenderMitReaktion extends RenderBox with SlottedContainerRenderObjectMixin<bool, RenderBox> {
  _RenderMitReaktion(this._rechts);

  /// So weit stehen sie ueber die Blase hinaus, nach oben und zur Seite.
  static const oben = 13.0, seite = 10.0;

  bool _rechts;
  set rechts(bool v) {
    if (v == _rechts) return;
    _rechts = v;
    markNeedsLayout();
  }

  static Offset _ort(RenderBox k) => (k.parentData! as BoxParentData).offset;

  @override
  void performLayout() {
    final blase = childForSlot(false)!, reaktion = childForSlot(true);
    if (reaktion == null) {
      blase.layout(constraints, parentUsesSize: true);
      (blase.parentData! as BoxParentData).offset = Offset.zero;
      size = constraints.constrain(blase.size);
      return;
    }
    final frei = constraints.loosen();
    reaktion.layout(frei, parentUsesSize: true);
    blase.layout(frei.deflate(const EdgeInsets.only(top: oben, left: seite)), parentUsesSize: true);
    size = constraints.constrain(Size(
        math.max(blase.size.width + seite, reaktion.size.width), blase.size.height + oben));
    (blase.parentData! as BoxParentData).offset =
        Offset(_rechts ? size.width - blase.size.width : 0, oben);
    (reaktion.parentData! as BoxParentData).offset =
        Offset(_rechts ? 0 : size.width - reaktion.size.width, 0);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final slot in const [false, true]) {
      if (childForSlot(slot) case final k?) context.paintChild(k, offset + _ort(k));
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final slot in const [true, false]) {
      final k = childForSlot(slot);
      if (k != null &&
          result.addWithPaintOffset(
              offset: _ort(k),
              position: position,
              hitTest: (r, p) => k.hitTest(r, position: p))) {
        return true;
      }
    }
    return false;
  }
}

/// Eine Blase wie in Nachrichten: rund, und die letzte eines Zugs mit Zipfel.
class _AppleBlasenform extends CustomPainter {
  const _AppleBlasenform(this.farbe, {required this.rechts, required this.zipfel, this.spiegel});

  final Color farbe;
  final bool rechts, zipfel;

  /// Gesetzt: dieselbe Blase noch einmal, gespiegelt an einer Linie so weit links von
  /// ihr. Sie liegt unter der Seitenleiste, und deren Glas macht sie weich.
  final double? spiegel;

  @override
  void paint(Canvas canvas, Size size) {
    final stift = Paint()..color = farbe;
    final r = math.min(mass(17, 20), size.height / 2);
    canvas.drawRSuperellipse(
        RSuperellipse.fromRectAndRadius(Offset.zero & size, Radius.circular(r)), stift);
    if (spiegel case final s?) {
      canvas.drawRSuperellipse(
          RSuperellipse.fromRectAndRadius(
              Rect.fromLTWH(-2 * s - size.width, 0, size.width, size.height), Radius.circular(r)),
          stift);
    }
    if (!zipfel) return;
    if (!rechts) {
      canvas
        ..save()
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    final w = size.width, h = size.height;
    // Er waechst aus der unteren Ecke und laeuft in einer Spitze aus.
    canvas.drawPath(
        Path()
          ..moveTo(w - 1.2, h - r * 0.95)
          ..cubicTo(w - 0.6, h - 6, w + 1.4, h - 2.2, w + 5.6, h - 0.3)
          ..cubicTo(w + 0.6, h + 0.6, w - 5.2, h - 0.6, w - 9.4, h - 4.6)
          ..close(),
        stift);
    if (!rechts) canvas.restore();
  }

  @override
  bool shouldRepaint(_AppleBlasenform alt) =>
      alt.farbe != farbe ||
      alt.rechts != rechts ||
      alt.zipfel != zipfel ||
      alt.spiegel != spiegel;
}

/// iPhone: etwas aus Glas, das kommt und wieder geht. Durchsichtig laesst sich Glas nicht
/// machen, sein Kommen und Gehen macht UIKit selbst ([GlasForm.blende]); hier bleibt es nur so
/// lange stehen, bis es weg ist, mit dem Stand, den es zuletzt hatte.
class _KommtUndGeht<T> extends StatefulWidget {
  const _KommtUndGeht({required this.an, required this.stand, required this.bau});

  final bool an;
  final T stand;
  final Widget Function(T stand, bool weg) bau;

  @override
  State<_KommtUndGeht<T>> createState() => _KommtUndGehtState<T>();
}

class _KommtUndGehtState<T> extends State<_KommtUndGeht<T>> {
  T? _zuletzt;
  Timer? _raus;

  @override
  void didUpdateWidget(_KommtUndGeht<T> alt) {
    super.didUpdateWidget(alt);
    if (widget.an) {
      _raus?.cancel();
      _raus = null;
      _zuletzt = null;
    } else if (alt.an) {
      _zuletzt = alt.stand;
      // So lange braucht das Glas zum Gehen (GlasEbene.swift, blende).
      _raus = Timer(const Duration(milliseconds: 260), () => setState(() => _zuletzt = null));
    }
  }

  @override
  void dispose() {
    _raus?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final an = widget.an;
    if (!an && _zuletzt == null) return const SizedBox.shrink();
    // DERSELBE BAUM BEIM GEHEN: anders gebaut waere es ein neues Stueck Glas, und das alte mit
    // seinem Kreis verschwaende auf einen Schlag.
    return IgnorePointer(
      ignoring: !an,
      child: ExcludeSemantics(
          excluding: !an, child: widget.bau(an ? widget.stand : _zuletzt as T, !an)),
    );
  }
}

/// Reicht den Stand des Knopfs "nach unten" von der Liste auf das Glas.
class _MeldetNachUnten extends StatefulWidget {
  const _MeldetNachUnten({required this.stand, required this.neue, required this.tun});

  final ValueNotifier<({int neue, VoidCallback tun})?> stand;
  final int neue;
  final VoidCallback tun;

  @override
  State<_MeldetNachUnten> createState() => _MeldetNachUntenState();
}

class _MeldetNachUntenState extends State<_MeldetNachUnten> {
  void _melde() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.stand.value?.neue != widget.neue) {
          widget.stand.value = (neue: widget.neue, tun: () => widget.tun());
        }
      });

  @override
  void initState() {
    super.initState();
    _melde();
  }

  @override
  void didUpdateWidget(_MeldetNachUnten alt) {
    super.didUpdateWidget(alt);
    _melde();
  }

  @override
  void dispose() {
    final stand = widget.stand;
    // Nicht mitten im Abbau: das Geruest darueber steht gerade.
    scheduleMicrotask(() {
      try {
        stand.value = null;
      } catch (_) {
        // Home ist schon weg.
      }
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// [child], und darunter [abstand] — aber nur, wenn es Platz braucht. Die Leisten
/// ueber der Schreibzeile sind meistens leer.
class _NurMitInhalt extends SingleChildRenderObjectWidget {
  const _NurMitInhalt({super.key, required this.abstand, super.child});
  final double abstand;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderNurMitInhalt(abstand);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderNurMitInhalt).abstand = abstand;
}

class _RenderNurMitInhalt extends RenderShiftedBox {
  _RenderNurMitInhalt(this._abstand) : super(null);

  double _abstand;
  set abstand(double v) {
    if (v == _abstand) return;
    _abstand = v;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final k = child!
      ..layout(constraints.copyWith(maxHeight: math.max(0, constraints.maxHeight - _abstand)),
          parentUsesSize: true);
    size = constraints
        .constrain(Size(k.size.width, k.size.height + (k.size.height > 0 ? _abstand : 0)));
  }
}
