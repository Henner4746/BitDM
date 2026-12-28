// unterhaltung.dart — Chatbildschirm: Eingabe, Senden, Planen, Bildlauf.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
part of '../home.dart';

extension _Unterhaltung on _HomeState {
  /// Eine Zeile aus Stuecken mit " · " dazwischen. PASST SIE NICHT, faellt das letzte Stueck ganz
  /// weg: neben dem Haken "geprueft" stand am Telefon sonst "VERSCHLUESSELT · …".
  Widget _soVielPasst(Key key, String zeile, TextStyle stil) => LayoutBuilder(key: key, builder: (ctx, platz) {
        var teile = zeile.split(' · ');
        final maler = TextPainter(
            textDirection: Directionality.of(ctx), textScaler: MediaQuery.textScalerOf(ctx), maxLines: 1);
        bool passt() {
          maler
            ..text = TextSpan(text: teile.join(' · '), style: DefaultTextStyle.of(ctx).style.merge(stil))
            ..layout();
          return maler.width <= platz.maxWidth;
        }

        while (teile.length > 1 && !passt()) {
          teile = teile.sublist(0, teile.length - 1);
        }
        maler.dispose();
        return Text(teile.join(' · '),
            maxLines: 1, overflow: TextOverflow.ellipsis, semanticsLabel: zeile, style: stil);
      });

  /// Tauscht beim Wechsel der Unterhaltung den Entwurf aus.
  ///
  /// EIN FELD FUER ALLE CHATS. Bis 20.12.2026 blieb der halbe Satz beim
  /// Wechsel einfach stehen — und landete im FALSCHEN Chat, bereit zum
  /// Abschicken an jemand anderen. Jetzt merkt sich jeder Chat seinen Text
  /// und worauf er antwortet, wie bei Signal und WhatsApp.
  ///
  /// SEIT 22.12.2026 AUCH IN DER VERSCHLUESSELTEN ABLAGE (AppState.entwuerfe,
  /// [_sichereEntwurf]): bis dahin lag er nur im Speicher, und mit der App war
  /// auch der halbe Absatz weg (Testlauf t04).
  ///
  /// Eine laufende BEARBEITUNG endet beim Wechsel, wie mit dem Kreuz: ihr Text
  /// gehoert zur alten Nachricht und waere als Entwurf eine neue.
  ///
  /// [neu] null heisst: diesen Chat gibt es nicht mehr (Kontakt entfernt,
  /// Identitaet geloescht). Dann geht sein Entwurf mit.
  void _wechsleEntwurf(String? alt, String? neu) {
    if (alt != null) neu == null ? st.merkeEntwurf(alt, null) : _sichereEntwurf();
    _entwurfTakt?.cancel();
    _bezugOffen = null;
    final e = neu == null ? null : _entwuerfe[neu];
    // Den Bezug ueber die Kennung zurueckholen, nicht als gemerkte Nachricht:
    // ist sie inzwischen weg, faellt er still weg, statt auf etwas zu zeigen,
    // das es nicht mehr gibt.
    final bezug = e?.antwortAuf;
    _antwortZiel = bezug == null || neu == null
        ? null
        : st.verlaufVon(neu).where((m) => m.id == bezug && !m.widerrufen).firstOrNull;
    _bearbeitungsZiel = null;
    if (bezug != null && _antwortZiel == null && neu != null) {
      _bezugOffen = (chat: neu, id: bezug, bearbeitung: false);
      unawaited(_holeBezug());
    }
    final text = e?.text ?? '';
    draftCtl.value = TextEditingValue(
        text: text, selection: TextSelection.collapsed(offset: text.length));
    // Damit die Leisten ueber dem Feld (Befehle, Erwaehnungen) beim naechsten
    // Tastendruck sicher neu gezeichnet werden.
    _warBefehl = true;
  }

  /// Holt [_bezugOffen] aus der Ablage: nach einem Neustart, wenn der Entwurf
  /// vor dem Verlauf da ist, und nach dem Entsperren.
  Future<void> _holeBezug() async {
    final b = _bezugOffen;
    if (b == null) return;
    var da = const <Message>[];
    try {
      da = await st.core.getEinzelne(b.chat, {b.id});
    } on MessengerException {
      // Schon wieder zu: dann beim naechsten Entsperren.
      if (st.gesperrt) return;
    }
    if (!mounted || _bezugOffen != b) return;
    _bezugOffen = null;
    final m = da.where((m) => m.id == b.id && !m.widerrufen).firstOrNull;
    if (m == null || chat != b.chat) return;
    if (_antwortZiel != null || _bearbeitungsZiel != null) return;
    setState(() => b.bearbeitung ? _bearbeitungsZiel = m : _antwortZiel = m);
  }

  /// Schreibt fest, was in der offenen Unterhaltung angefangen ist: beim
  /// Wechseln und Weglegen, und waehrend des Tippens in jeder Pause.
  ///
  /// EINE BEARBEITUNG IST KEIN ENTWURF: ihr Text gehoert zur alten Nachricht.
  /// Was davor im Feld stand, bleibt gemerkt.
  void _sichereEntwurf() {
    _entwurfTakt?.cancel();
    final cid = chat;
    // Solange der Bezug noch kommt, waere es ein Entwurf ohne ihn.
    if (cid == null || _bearbeitungsZiel != null || _bezugOffen != null) return;
    st.merkeEntwurf(cid, (text: draftCtl.text, antwortAuf: _antwortZiel?.id));
  }

  /// Nicht bei jedem Buchstaben: jede Aenderung ist ein Schreiben in die
  /// Datenbank, und im Browser legt das die ganze Datei neu ab.
  void _planeEntwurf() {
    _entwurfTakt?.cancel();
    _entwurfTakt = Timer(
        const Duration(milliseconds: kIsWeb ? 4000 : 1500), _sichereEntwurf);
  }

  /// Setzt an der Schreibmarke einen Zeilenumbruch ein (Umschalt+Eingabe) —
  /// in der Schreibzeile oder in [feld].
  void _neueZeile([TextEditingController? feld]) {
    final ctl = feld ?? draftCtl;
    final v = ctl.value;
    final sel = v.selection.isValid
        ? v.selection
        : TextSelection.collapsed(offset: v.text.length);
    ctl.value = TextEditingValue(
      text: v.text.replaceRange(sel.start, sel.end, '\n'),
      selection: TextSelection.collapsed(offset: sel.start + 1),
    );
  }

  /// Ob gerade eine Schreibzeile dasteht. `context` allein sagt das nicht: der
  /// Knoten behaelt den alten, auch wenn das Feld laengst weg ist.
  bool get _schreibzeileDa => _entwurfFokus.context?.mounted ?? false;

  /// Holt die Schreibmarke ins Feld (zurueck) — nach dem Senden, nach einem
  /// Befehl, beim Antworten und Bearbeiten.
  ///
  /// NACH DEM BAU: das Blatt, aus dem der Aufruf oft kommt, gibt seinen Fokus
  /// erst beim Schliessen ab, und eine neue Leiste ueber dem Feld steht noch
  /// nicht.
  void _fokusInsFeld() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || screen != 'chat' || !_schreibzeileDa) return;
      if (_entwurfFokus.hasFocus) {
        // Schon da, aber die Tastatur ist womoeglich zu (Zurueck-Taste).
        if (!_amRechner) {
          unawaited(SystemChannels.textInput.invokeMethod<void>('TextInput.show'));
        }
        return;
      }
      _entwurfFokus.requestFocus();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// Nimmt den Text aus dem Feld, wenn er WIRKLICH angenommen ist.
  ///
  /// [roh] ist, was beim Abschicken dastand. Hat jemand inzwischen
  /// weitergetippt, bleibt das Neue stehen; hat er den Chat gewechselt, liegt
  /// der Text als Entwurf bei [cid] und geht dort weg.
  ///
  /// [bezugBleibt]: es war ein Befehl. Der sagt nichts, die angefangene
  /// Antwort gilt also weiter dem naechsten Satz (Testlauf t05, Fund 5).
  void _entwurfAngenommen(String cid, String roh, {bool bezugBleibt = false}) {
    if (chat != cid) {
      if (_entwuerfe[cid]?.text == roh) st.merkeEntwurf(cid, null);
      return;
    }
    final jetzt = draftCtl.text;
    var rest = jetzt.startsWith(roh) ? jetzt.substring(roh.length) : jetzt;
    if (rest.isEmpty && _bearbeitungsZiel != null) rest = _entwuerfe[cid]?.text ?? '';
    draftCtl.value = TextEditingValue(
        text: rest, selection: TextSelection.collapsed(offset: rest.length));
    setState(() {
      if (bezugBleibt) return;
      _antwortZiel = null;
      _bearbeitungsZiel = null;
      _bezugOffen = null;
    });
    // SOFORT, nicht erst nach der Pause: sonst stuende die gesendete
    // Nachricht nach einem Absturz noch einmal im Feld.
    _sichereEntwurf();
  }

  Future<void> send() async {
    final d = draftCtl.text.trim();
    if (chat == null) return;
    if (d.isEmpty) {
      // Eine leere Bearbeitung tat bisher nichts und sagte nichts.
      if (_bearbeitungsZiel != null) {
        _hinweis(t('n_verlauf.leerBearbeitet'), dauer: const Duration(seconds: 4));
      }
      return;
    }
    await _schicke(d);
  }

  /// Schickt, was im Feld steht: eine Nachricht (mit [um] geplant), eine
  /// Bearbeitung oder einen Befehl.
  ///
  /// ERST SENDEN, DANN LEEREN. Umgekehrt war der Text weg, wenn das Senden
  /// scheiterte — bei "zu lang" 4097 Zeichen auf einmal, und bei einer
  /// Ablage, die ein zweites Fenster weitergeschrieben hatte, ohne jede
  /// Meldung (Testlauf vom 22.12.2026).
  ///
  /// Rueckgabe: ob es angenommen ist.
  Future<bool> _schicke(String d, {DateTime? um}) async {
    final cid = chat;
    if (cid == null || _sendetGerade) return false;
    final roh = draftCtl.text;
    final bearbeitet = _bearbeitungsZiel;
    final antwort = _antwortZiel;
    _sendetGerade = true;
    var ging = false;
    var befehl = false;
    try {
      if (um == null && bearbeitet == null && _istBefehl(d)) {
        befehl = true;
        ging = await _fuehreBefehlAus(d);
      } else {
        _vergissPlanFehler();
        if (bearbeitet != null) {
          ging = await st.bearbeite(cid, bearbeitet.id, d);
        } else {
          // VOR dem Senden setzen, nicht danach: `senden` meldet die Aenderung
          // selbst, der Neubau laeuft also noch waehrend dieses `await`.
          // Danach waere die Marke zu spaet.
          _selbstGeschrieben = true;
          ging = await st.senden(cid, _ausgeschrieben(d), antwortAuf: antwort?.id, um: um);
        }
      }
    } catch (_) {
      // WAS AUCH IMMER ES WAR: der Text bleibt stehen, und es steht da. Der
      // technische Grund liegt in AppState.letzteTechnischeMeldung.
      ging = false;
      st.setzeFehler('nichtGesendet');
    } finally {
      _sendetGerade = false;
      if (!ging) _selbstGeschrieben = false;
    }
    if (!mounted) return ging;
    if (ging) {
      _entwurfAngenommen(cid, roh, bezugBleibt: befehl);
      // Eine Meldung von vorhin gilt nicht mehr, wenn es jetzt ging.
      if (st.letzterFehler == 'zuLang' || _schreibMeldungen.contains(st.letzterFehler)) {
        st.vergissFehler();
      }
    }
    // Am Handy bleibt der Fokus von selbst, dort tippt niemand daneben.
    if (_amRechner) _fokusInsFeld();
    return ging;
  }

  /// Meldungen zu einem einzelnen Versuch. Wer weiterschreibt, hat sie
  /// gelesen; blieben sie stehen, hielte man die naechste Nachricht fuer
  /// gescheitert.
  static const _schreibMeldungen = {
    'nichtGesendet', 'nichtMehrMoeglich', 'nachrichtWeg', 'nichtNochmal',
    'gruppeVoll', 'speicherVoll', //
  };

  /// Was die Schreibzeile selbst zu melden hat. Null: dann gilt
  /// [chatFehlerText].
  String? _schreibFehlerText() {
    final f = st.letzterFehler;
    if (f == 'nichtGesendet') return t('n_verlauf.nichtGesendet');
    if (f == 'nachrichtWeg') return t('n_verlauf.nachrichtWeg');
    if (f == 'nichtNochmal') return t('n_verlauf.nichtNochmal');
    if (f != 'zuLang') return null;
    final n = zuVieleZeichen(draftCtl.text);
    // Ohne Text im Feld kam es von anderswo (Weiterleiten, Umfrage).
    return n == 0 ? null : t('n_verlauf.zuLang').replaceFirst('{n}', '$n');
  }

  /// Um wie viele Zeichen [text] zu lang ist; 0 heisst, er passt.
  ///
  /// DIE GRENZE ZAEHLT BYTES, nicht Zeichen: ein Umlaut braucht zwei, ein
  /// Emoji vier und mehr. "Bis zu 4096 Zeichen" stimmte deshalb nur fuer
  /// englischen Text. Gerechnet wird von hinten, denn dort wird gekuerzt.
  int zuVieleZeichen(String text) {
    final sauber = text.trim();
    var zuViel = utf8.encode(sauber).length - kMaxTextBytes;
    if (zuViel <= 0) return 0;
    var n = 0;
    for (final z in sauber.characters.toList().reversed) {
      if (zuViel <= 0) break;
      zuViel -= utf8.encode(z).length;
      n++;
    }
    return n;
  }

  /// "Die Zeit ist schon vorbei" gilt fuer EINEN Versuch. Stehen blieb sie
  /// sonst auch dann noch, als der naechste Versuch laengst geplant war
  /// (Emulatorlauf 25.09.2026).
  void _vergissPlanFehler() {
    if (st.letzterFehler == 'geplantVorbei') st.vergissFehler();
  }

  /// Fragt nach Tag und Uhrzeit und plant die Nachricht im Eingabefeld.
  Future<void> _planeSenden() async {
    final d = draftCtl.text.trim();
    if (d.isEmpty || chat == null || _bearbeitungsZiel != null) return;
    // Sonst ging "/timer 1h" zur geplanten Zeit als Text hinaus.
    if (_istBefehl(d)) {
      _hinweis(t('n_verlauf.befehlPlanen'));
      return;
    }
    final um = await _frageZeitpunkt();
    if (um == null || !mounted) return;
    if (await _schicke(d, um: um)) _sageGeplant(um);
  }

  /// Ein kurzer Auszug einer Nachricht — fuer Zitat, Antwortleiste und Liste.
  String auszug(Message m) {
    // Die Chatliste steht nach einem Neuladen vor dem ersten Chat da.
    emojiImBrowserLaden();
    if (m.widerrufen) return t('deletedMsg');
    if (m.kind == MessageKind.anhang && sprachName.hasMatch(m.text)) {
      return t('voice');
    }
    if (m.kind == MessageKind.anhang) return '${t('attachment')}: ${m.text}';
    if (m.kind == MessageKind.umfrage) {
      return '${t('poll')}: ${Umfrage.lies(m.text)?.frage ?? ''}';
    }
    if (m.kind == MessageKind.zahlung) {
      final z = Zahlungsanfrage.lies(m.text);
      return [t('payReq'), ?z?.waehrung.anzeigename, zahl(z?.betragText ?? '')]
          .where((x) => x.isNotEmpty).join(' · ');
    }
    if (m.kind == MessageKind.zahlungsbeleg) {
      return [t('paySent'), zahl(Zahlungsbeleg.lies(m.text)?.betragText ?? '')]
          .where((x) => x.isNotEmpty).join(' · ');
    }
    return Formatierung.schlicht(m.text);
  }

  // ═══════════════════════════════════════════════ Befehle der Schreibzeile
  //
  // "/timer 1h", "/verify", "/poll", "/theme aurora", "/shrug". Wie in einem
  // Terminal — und nur die bekannten: alles andere mit "/" am Anfang geht als
  // gewoehnliche Nachricht hinaus, wer "/s" schreibt, meint Ironie.

  /// Die Zeile, die zeigt, worauf die naechste Nachricht antwortet oder dass
  /// gerade bearbeitet wird. Das Kreuz bricht ab.
  Widget eingabeBezug() {
    final ziel = _bearbeitungsZiel ?? _antwortZiel;
    if (ziel == null) return const SizedBox.shrink();
    final bearbeitung = _bearbeitungsZiel != null;
    final titel = [
      gross(bearbeitung ? t('editing') : t('replyTo')),
      // In einer Gruppe auch, wem (gruppen_mitglied.dart).
      if (!bearbeitung) ?zitatVon(chat ?? '', ziel),
    ].join(' · ');
    // QUER MIT TASTATUR UND GROSSER SCHRIFT ist nur fuer eine Zeile Platz: zwei waeren beide
    // halb zu sehen.
    final knapp = _apple == null || _m3 != null
        ? _wenigHoehe
        : _handEng && MediaQuery.textScalerOf(context).scale(10) > 11;
    return Container(
      margin: _leistenRand(),
      padding: _apple == null
          ? EdgeInsets.fromLTRB(10, knapp ? 0 : 6, 4, knapp ? 0 : 6)
          : EdgeInsets.fromLTRB(15, knapp ? 0 : 6, 6, knapp ? 0 : 6),
      decoration: _leistenDeko(
          color: p.surf2,
          borderRadius: BorderRadius.circular(8),
          border: Border(left: BorderSide(color: p.accent, width: 3))),
      child: Row(children: [
        Expanded(
          child: knapp
              ? _inLeiste(1.5, EmojiText('$titel: ${auszug(ziel)}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: mono(size: 12, color: p.ink)))
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(titel,
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: mono(size: 9.5, weight: FontWeight.w600, color: p.accLight, spacing: 1)),
            const SizedBox(height: 2),
            EmojiText(auszug(ziel), maxLines: 1, overflow: TextOverflow.ellipsis,
                style: mono(size: 12, color: p.muted)),
          ]),
        ),
        Semantics(
          container: true,
          button: true,
          label: t('cancel'),
          child: _Bedienbar(imFenster: _imFenster, onTap: _verwirfBezug, bau: (ueber, fokus) => Masse.trefferflaeche(
            onTap: _verwirfBezug,
            child: Padding(
              padding: const EdgeInsets.all(8),
              // Der Name steht oben; das Zeichen wuerde als "mal" mitgelesen.
              child: ExcludeSemantics(
                  child: _symbol('×', 'xmark',
                      TextStyle(color: ueber || fokus ? p.accHover : p.muted, fontSize: 16, height: 1))),
            ),
          )),
        ),
      ]),
    );
  }

  /// Bricht Antwort oder Bearbeiten ab: das Kreuz und die Zurueck-Geste. Der
  /// Text einer Bearbeitung geht mit — als Entwurf waere er eine neue
  /// Nachricht —, und was davor angefangen war, steht wieder da. Eine
  /// angefangene Antwort behaelt ihren Text.
  /// Was in der Leiste steht, haengt an der Nachricht von vorhin. Ist sie seitdem
  /// geloescht oder abgelaufen, gibt es nichts mehr, worauf man antwortet; ist sie
  /// geaendert, steht der neue Text da.
  void _bezugWieErJetztIst() {
    if (_antwortZiel case final ziel?) {
      final m = st.jetzt(ziel);
      _antwortZiel = m.widerrufen || m.abgelaufen(DateTime.now().toUtc()) ? null : m;
    }
    if (_bearbeitungsZiel case final ziel?) _bearbeitungsZiel = st.jetzt(ziel);
  }

  void _verwirfBezug() => setState(() {
        if (_bearbeitungsZiel != null) draftCtl.text = _entwuerfe[chat]?.text ?? '';
        _antwortZiel = null;
        _bearbeitungsZiel = null;
      });

  /// Die Leiste unter der Kopfzeile: die angeheftete Nachricht. Antippen
  /// springt zu ihr; bei mehreren zeigt die Leiste danach die naechste, so
  /// kommt man mit jedem Tipp eine weiter.
  Widget angeheftetLeiste(String cid) {
    final liste = st.angeheftete(cid);
    if (liste.isEmpty) return const SizedBox.shrink();
    final i = _angeheftetStelle % liste.length;
    void weiter() {
      setState(() => _angeheftetStelle++);
      unawaited(st.oeffneChatBeiNachricht(cid, liste[i].id));
    }

    return Semantics(
      button: true,
      label: t('pinnedTitle'),
      child: _Bedienbar(imFenster: _imFenster, onTap: weiter, bau: (_, fokus) => GestureDetector(
        key: const ValueKey('angeheftet-leiste'),
        onTap: weiter,
        child: Container(
          width: double.infinity,
          padding: _apple == null ? const EdgeInsets.fromLTRB(17, 7, 17, 7) : const EdgeInsets.fromLTRB(12, 7, 12, 7),
          decoration: _leistenDeko(
              color: p.surf2, border: Border(bottom: BorderSide(color: fokus ? p.accHover : p.lineSoft))),
          child: Row(children: [
            marke(t('pinnedTag')),
            const SizedBox(width: 8),
            Expanded(
              child: EmojiText(auszug(liste[i]), maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: mono(size: 12, color: p.muted)),
            ),
            if (liste.length > 1)
              Text('${i + 1}/${liste.length}', style: mono(size: 10.5, color: p.dim)),
          ]),
        ),
      )),
    );
  }

  // ═══════════════════════════════════════════ Selbstloeschen im Chatkopf
  //
  // BIS 20.12.2026 NUR UEBER "/timer" ODER DAS SCHLOSS-BLATT. Wer weder den
  // Befehl kannte noch auf das "i" tippte, fand die Frist nicht — und sah
  // auch nicht, ob gerade eine galt. Jetzt steht eine Uhr im Kopf: leer, wenn
  // nichts verfaellt, gefaerbt mit der Frist, wenn doch. Antippen waehlt.

  /// Nur wo man schreiben kann: nicht bei Blockierten, nicht in einer Gruppe,
  /// aus der man ausgetreten ist. IN DEN NOTIZEN SCHON: dort verfiel zwar alles
  /// nach der Vorgabe, aber der Knopf fehlte, und "/timer" wirkte trotzdem
  /// (Testlauf t05, Fund 7).
  bool _fristWaehlbar(String cid) =>
      !st.istBlockiert(cid) &&
      !(Gruppe.istGruppenId(cid) && !(st.gruppeZu(cid)?.aktiv ?? false));

  /// Was fuer diesen Chat eingestellt ist — 'std' folgt den Einstellungen.
  /// Wie [_chatFristSchluessel], aber auch fuer Gruppen.
  String _fristWahl(String cid) {
    final s = Gruppe.istGruppenId(cid)
        ? st.gruppeZu(cid)?.fristSekunden
        : st.kontakte.where((k) => k.id == cid).firstOrNull?.fristSekunden;
    // Fuer die Notizen gilt die Vorgabe nicht (AppState.fristFuer).
    if (s == null) return st.istNotizen(cid) ? 'off' : 'std';
    if (s == 0) return 'off';
    if (s <= 3600) return '1h';
    if (s <= 86400) return '24h';
    return '7d';
  }

  Widget _fristKnopf(String cid) {
    final frist = st.fristFuer(cid);
    final an = frist != null;
    // Ausgeblendet wird nur das Zeichen darin: Antippen und Fokus gehoeren in denselben
    // Knoten wie der Name ([_knopfAnsage]).
    return _knopfAnsage('${t('selfDestruct')}: ${fristText(frist)}', true, _Bedienbar(imFenster: _imFenster, onTap: () => _waehleFrist(cid), bau: (ueber, fokus) => _tippflaeche(
        key: const ValueKey('frist-knopf'),
        onTap: () => _waehleFrist(cid),
        child: ExcludeSemantics(child: Container(
          height: 30,
          constraints: const BoxConstraints(minWidth: 30),
          padding: EdgeInsets.symmetric(horizontal: an ? 8 : 0),
          alignment: Alignment.center,
          decoration: _deko(
              color: an ? p.tint : fokus ? p.wash : null,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: ueber || fokus ? p.accHover : an ? p.tintLine : p.line)),
          // Dasselbe Zeichen wie "wird gesendet" an einer Blase: es ist in
          // der Schrift der App gezeichnet und braucht keinen Emoji-Satz.
          // Der Kasten ist 30 hoch und steht neben dem Namen: doppelte Schrift
          // passt weder hinein noch daneben.
          child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.4, child:
              Row(mainAxisSize: MainAxisSize.min, children: [
            Text('◷', style: TextStyle(color: an ? p.tintInk : p.muted, fontSize: 14, height: 1)),
            if (an) ...[
              const SizedBox(width: 5),
              Text(fristText(frist),
                  style: mono(size: 10.5, weight: FontWeight.w600, color: p.tintInk)),
            ],
          ])),
        )),
      )),
    );
  }

  /// Stellt die Frist um — fuer die Uhr, das Infoblatt, das Gruppenblatt und
  /// "/timer". false: es ging nicht (etwa: den Chat gibt es nicht mehr), und
  /// das steht dann da. Sonst saehe es aus, als waere sie gesetzt.
  Future<bool> _stelleFristUm(String cid, Duration? frist) async {
    try {
      await st.setzeChatFrist(cid, frist);
      return true;
    } catch (_) {
      _hinweis(t('chat_bedienung.frist_fehler'));
      return false;
    }
  }

  /// Die Auswahl hinter der Uhr: dieselben fuenf Werte wie im Schloss-Blatt
  /// und bei "/timer".
  void _waehleFrist(String cid) {
    final jetzt = _fristWahl(cid);
    final werte = <String, String>{
      // "Standard" sagt dazu, was der Standard GERADE ist — sonst muesste man
      // dafuer in die Einstellungen.
      if (!st.istNotizen(cid))
        'std': '${t('chatFristStd')} (${fristText(st.einstellungen.messageLifetime)})',
      'off': t('off'),
      '1h': t('h1'),
      '24h': t('h24'),
      '7d': t('d7'),
    };
    _tastaturBleibtZu();
    zeigeBlatt<void>(
      context: context,
      backgroundColor: p.surf,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                  child: Text(t('selfDestruct'),
                      style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Text(t('chat_bedienung.frist_erklaerung'),
                      style: mono(size: 11.5, color: p.muted, height: 1.5)),
                ),
                for (final MapEntry(key: k, value: text) in werte.entries)
                  Semantics(
                    button: true,
                    selected: k == jetzt,
                    value: _gewaehltAmMac(k == jetzt),
                    child: InkWell(
                      key: ValueKey('frist-$k'),
                      onTap: () async {
                        Navigator.pop(ctx);
                        await _stelleFristUm(
                            cid, k == 'std' ? null : (_fristen[k] ?? Duration.zero));
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                        child: Row(children: [
                          Expanded(
                            child: Text(text,
                                style: mono(
                                    size: 13.5,
                                    weight: k == jetzt ? FontWeight.w600 : FontWeight.w400,
                                    color: k == jetzt ? p.accLight : p.ink)),
                          ),
                          if (k == jetzt) _symbol('✓', 'checkmark', mono(size: 13.5, color: p.accLight)),
                        ]),
                      ),
                    ),
                  ),
                const SizedBox(height: 6),
              ]),
        ),
      ),
    );
  }

  /// Was ganz oben im Verlauf steht: wie diese Unterhaltung geschuetzt ist.
  Widget _chatHinweise(String cid) {
    final hints = <String>[];
    // NICHT IM BROWSER: dort gibt es keinen Screenshot-Schutz (der Kanal
    // bitdm/fenster fehlt, und eine Webseite kann das Abfotografieren
    // grundsaetzlich nicht verhindern). "Screenshot-Schutz aktiv" stand dort
    // bis 25.09.2026 trotzdem ueber jedem Chat.
    // UND NUR, WENN DIE PLATTFORM "GESETZT" GEMELDET HAT — nicht schon, weil
    // der Schalter an ist. Am Rechner ohne Gegenseite stand der Hinweis sonst
    // ueber jedem Chat und versprach etwas, das nicht galt.
    if (st.screenshotSchutzAktiv && !kIsWeb) hints.add(t("hintShot"));
    hints.add(t("hintEnc"));
    // ZUERST in der Zeile, weil es das Wichtigste ist: was hier geschrieben
    // wird, geht gerade nirgendwo hin. Wer das nicht sieht, haelt eine
    // liegengebliebene Nachricht fuer zugestellt.
    if (st.einstellungen.nurNahbereich) hints.insert(0, t("nearOnlyWaiting"));
    if (st.fristFuer(cid) != null) {
      hints.add(t("hintEph") + fristText(st.fristFuer(cid)));
    }
    return Center(child: Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(hints.join(' · '), textAlign: TextAlign.center, style: mono(size: 10.5, color: p.dim, height: 1.5))));
  }

  Future<void> _erneuereSitzung(String wer) async {
    if (st.erneuertGerade) return;
    final ging = await st.erneuereVerschluesselung(wer);
    _hinweis(t(ging ? 'n_zustellung.erneuert' : 'n_zustellung.erneuernGehtNicht'),
        dauer: const Duration(seconds: 4));
  }

  /// Alles, was zwischen Verlauf und Schreibzeile stehen kann, von oben nach unten.
  List<Widget> _chatLeisten(String cid) => [
        // WAS NICHT RAUSGING, MUSS DASTEHEN. "zuLang" wurde bisher gesetzt und
        // nirgends gezeigt: die Nachricht verschwand aus dem Eingabefeld und kam
        // nie an, ohne dass irgendwo etwas stand.
        befehlsLeiste(),
        erwaehnungsLeiste(),
        // Aus einer anderen App geteilte Bilder, die auf "Senden" warten
        // (home/teilen.dart).
        geteilteLeiste(cid),
        // DER BROWSER SPEICHERT NICHTS MEHR, also geht auch nichts hinaus.
        if (st.speicherKlemmt)
          Padding(
            key: const ValueKey('speicher-voll-chat'),
            padding: _leistenRand(),
            child: Semantics(
                container: true,
                liveRegion: true,
                child: _hinweisKasten(t('n_browser.speicherVoll'))),
          ),
        // Was noch nicht hinaus ist (home/anhang_mehr.dart).
        offeneVersandKarten(cid),
        geplantLeiste(cid),
        keineVerbindungZeile(cid),
        // Gehoert zum Feld: ein Klick auf das Kreuz nimmt ihm nicht den Fokus.
        TextFieldTapRegion(child: eingabeBezug()),
        // DIE GEGENSTELLE HAT NUR EINE APP VOR 2.0.0. Ruhig, nicht als Fehler:
        // hier ist nichts schiefgegangen, und nichts geht verloren — die
        // Nachrichten warten im Nachversand. Ohne diesen Kasten standen sie
        // stumm auf "wird gesendet", und niemand erfuhr, warum.
        if (Gruppe.istGruppenId(cid)) wartendeHinweis(cid),
        ..._nichtAmServerHinweis(cid),
        if (st.brauchtNeuereApp(cid))
          Padding(
            key: const ValueKey('hinweis-neuere-app'),
            padding: _leistenRand(),
            child: _hinweisKasten(t('peerNeedsUpdate'), warnend: false),
          ),
        // NICHTS ZU LESEN, in beide Richtungen (core/sitzung_gestoert.dart).
        if (st.gestoertIn(cid) case final wer?)
          Padding(
            key: const ValueKey('sitzung-gestoert'),
            padding: _leistenRand(),
            child: webHinweis(
                t('n_zustellung.gestoert').replaceFirst('{name}', kontaktTitel(wer)),
                knopf: t(st.erneuertGerade
                    ? 'n_zustellung.erneuertGerade'
                    : 'n_zustellung.erneuern'),
                beiKnopf: () => unawaited(_erneuereSitzung(wer))),
          ),
        // ZWEI FASSUNGEN DERSELBEN GERAETELISTE (docs/GERAETEABMELDUNG.md
        // §12.3 Regel 5). Warnend: das erzeugt kein ehrlicher Server.
        if (st.geraetelisteWiderspruch(cid))
          Padding(
            key: const ValueKey('hinweis-geraeteliste-widerspruch'),
            padding: _leistenRand(),
            child: _hinweisKasten(t('geraetelisteWiderspruch')),
          ),
        if (chatFehlerText() != null)
          Container(
            // MIT SCHLUESSEL. Ohne ihn hielt Flutter die Eingabezeile darunter
            // fuer diesen Kasten, sobald er verschwand, und baute das Feld neu:
            // der erste Buchstabe nach einer Meldung nahm den Fokus weg, und der
            // Rest des Satzes ging ins Leere.
            key: const ValueKey('chat-fehler'),
            width: double.infinity,
            margin: _leistenRand(),
            padding: const EdgeInsets.all(10),
            decoration: _leistenDeko(
                color: p.tint,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: p.tintLine)),
            // Eigens angesagt. Sonst ging der Satz im Vorlesebaum in dem der
            // ganzen Seite auf.
            child: Semantics(
              container: true,
              liveRegion: true,
              child: Text(_schreibFehlerText() ?? chatFehlerText()!,
                  style: mono(size: 11.5, color: p.tintInk, height: 1.5)),
            ),
          ),
      ];

  /// Das Schreibfeld selbst, ohne Kasten. MIT EINEM SCHLUESSEL FUER DIE GANZE APP:
  /// "/theme" kann es mitten im Satz in eine andere Oberflaeche stellen, und die
  /// Tastatur haengt an ihm.
  Widget _schreibFeld(String cid) => KeyedSubtree(
        key: _feldSchluessel,
        child: CallbackShortcuts(
          // AM RECHNER schickt die blanke Eingabe, UMSCHALT+EINGABE
          // MACHT EINE NEUE ZEILE. Bis 22.11.2026 war das Feld einzeilig:
          // ein Zeilenumbruch liess sich nicht tippen, eingefuegte
          // Umbrueche verschwanden, und Umschalt+Eingabe schickte ab
          // (QA-Bericht vom 18.11.2026).
          bindings: {
            const SingleActivator(LogicalKeyboardKey.enter, shift: true):
                _neueZeile,
            const SingleActivator(LogicalKeyboardKey.numpadEnter, shift: true):
                _neueZeile,
            ..._befehlsTasten(),
          },
          // EIN EIGENER KNOTEN FUER DIE VORLESEHILFE. Ohne ihn ging das
          // Feld im schmalen Browser in dem der ganzen Seite auf und lag
          // damit ueber dem ganzen Chat (Zweiertest vom 22.12.2026).
          child: Feldname(t('message'), TextField(
          autofillHints: ausfuellen,
          key: const ValueKey('schreibfeld'),
          controller: draftCtl,
          focusNode: _entwurfFokus,
          minLines: 1,
          maxLines: _feldZeilen,
          // AM HANDY MACHT DIE EINGABETASTE EINE NEUE ZEILE, wie bei
          // WhatsApp und Signal; gesendet wird mit dem Knopf. Bis
          // 22.12.2026 schickte sie ab, und eine neue Zeile liess sich
          // dort gar nicht tippen (t04, Fund 12).
          keyboardType: mehrzeilig(amRechner: _amRechner),
          // INKOGNITO-TASTATUR, wie bei Signal und Threema — hier immer:
          // die Tastatur soll aus verschluesselten Unterhaltungen keine
          // Woerter lernen und sie spaeter anderswo vorschlagen. Das
          // Woerterbuch der Tastatur ist eine Kopie, die niemand
          // verschluesselt.
          enableIMEPersonalizedLearning: false,
          // AUF DEM iPHONE BEGINNT EIN SATZ GROSS, wie in jeder App dort. Anderswo bleibt es,
          // wie die Leute es kennen.
          textCapitalization:
              _aufIphone ? TextCapitalization.sentences : TextCapitalization.none,
          onChanged: (text) {
            _planeEntwurf();
            // Der Hinweis zaehlt mit, bis es passt.
            if (st.letzterFehler == 'zuLang') {
              if (zuVieleZeichen(text) == 0) {
                st.vergissFehler();
              } else {
                setState(() {});
              }
            }
            if (_schreibMeldungen.contains(st.letzterFehler)) st.vergissFehler();
            // Ein Befehl ist kein Tippen fuer die Gegenseite: wer
            // "/timer" schreibt, schreibt niemandem.
            st.eingabeGeaendert(cid, text.startsWith('/') ? '' : text);
            // Neu zeichnen, solange ein Befehl dasteht — und EINMAL
            // danach, damit die Leiste auch wieder verschwindet.
            // "/" am Anfang oder ein "@" in einer Gruppe: die Leisten
            // darueber haengen am Text.
            _befehlStelle = null;
            if (!text.startsWith('/')) _befehleZu = false;
            final befehl = text.startsWith('/') ||
                (text.contains('@') && st.gruppeZu(cid) != null);
            if (befehl || _warBefehl) setState(() {});
            _warBefehl = befehl;
          },
          style: mono(size: 14, color: p.ink),
          cursorColor: p.accent,
          cursorWidth: _apple == null ? 2 : 1.5,
          textInputAction: _amRechner
              ? eingabeAktion(TextInputAction.send)
              : TextInputAction.newline,
          // Leer mit Absicht: ohne sie gibt das Feld beim Abschicken den
          // Fokus ab, und der naechste Satz ging ins Leere.
          onEditingComplete: () {},
          onSubmitted: (_) => send(),
          decoration: _apple == null
              ? InputDecoration.collapsed(
                  hintText: t('message'),
                  // Umgebrochen stand bei grosser Schrift "Nachrich / t" da.
                  hintMaxLines: 1,
                  hintStyle: mono(size: 14, color: p.dim))
              : InputDecoration(
                  isCollapsed: true,
                  contentPadding: EdgeInsets.zero,
                  filled: false,
                  border: InputBorder.none,
                  // Neben der Schreibmarke, nicht darunter.
                  hint: Padding(
                      padding: const EdgeInsets.only(left: 2),
                      child: Text(t('message'), maxLines: 1, style: mono(size: 14, color: p.dim)))),
          )),
        ),
      );

  /// Das Infoblatt des Chats, bei einer Gruppe das der Gruppe.
  void _zeigeInfos(String cid) {
    if (Gruppe.istGruppenId(cid)) return gruppenBlatt(cid);
    setState(() => sheet = true);
    _ladePruefnummer(cid);
  }

  // ---- CHAT ----
  /// In "Liquid Glass" baut ihn apple_chat.dart, in "Material" m3_chat.dart.
  Widget chatScreen() {
    emojiImBrowserLaden();
    if (_m3 != null) return _m3ChatScreen();
    if (_retro != null) return _retroChatScreen();
    final cid = chat ?? c1;
    // Im Querformat mit offener Tastatur EINE Zeile statt drei, sonst fuellen
    // Kopf und Eingabezeile alles (Nachttest t12-9).
    final niedrig = _wenigHoehe;
    // WIRD ES ENG, weicht zuerst "… geplante Nachrichten", dann der Kopf, zuletzt das Feld. Bis
    // 25.12.2026 lag das Feld quer mit Antwort und grosser Schrift hinter der Tastatur.
    final leisten = _chatLeisten(cid);
    final raenge = [for (final l in leisten) _leistenRang(l)];
    final zeile = (niedrig ? 9.0 : 23.0) +
        MediaQuery.paddingOf(context).bottom +
        math.max(Masse.eingabeHoehe, _zeilenhoehe(double.infinity));
    return CustomMultiChildLayout(delegate: ChatSeite(), children: [
      LayoutId(id: ChatTeil.kopf, child: GanzOderGar(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Padding(
        // Die Tippflaechen der Knoepfe bringen links und rechts ihren Rand
        // selbst mit.
        padding: EdgeInsets.fromLTRB(_zweiSpalten ? 17 : 8, niedrig ? 0 : 8,
            st.istNotizen(cid) ? 17 : 8, niedrig ? 0 : 8),
        child: Row(children: [
          // KEIN ZURUECK BEI ZWEI SPALTEN. Die Liste steht dann links und ist
          // nie verlassen worden — ein Pfeil, der "zurueck zur Liste" heisst,
          // zeigt dort auf etwas, das schon sichtbar ist.
          if (!_zweiSpalten) ...[
            iconBtn('‹', () => go('chats')),
            if (_apple == null) const SizedBox(width: 2),
          ],
          Expanded(
            child: Semantics(container: true, button: !st.istNotizen(cid), child: GestureDetector(
              // AUCH DIE LEERE FLAECHE NEBEN DEM NAMEN. Ohne das zaehlten nur
              // Bild und Buchstaben, und ein Tipp daneben tat nichts (T07).
              behavior: HitTestBehavior.opaque,
              // Die Notizen haben kein Gegenueber — keine Pruefnummer, kein
              // Kontakt zum Entfernen. Das Blatt waere leer oder falsch.
              onTap: st.istNotizen(cid) ? null : () => _zeigeInfos(cid),
              child: Row(children: [
                // Eine Gruppe hat hier dasselbe Zeichen wie in der Liste.
                if (st.gruppeZu(cid) case final g?)
                  gruppenZeichen(g, niedrig ? 24 : 32)
                else
                  Identicon(cid, niedrig ? 24 : 32, avp, 8),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    // DIESELBE SCHREIBWEISE WIE UEBERALL SONST.
                    //
                    // Hier stand `shortId(cid)` — die ROHE Kennung, ohne
                    // `adresseFormatiert`. Die Liste zeigte dieselbe Adresse
                    // als "BITD...2L-X", diese Kopfzeile als "bitd...q2lx":
                    // andere Gruppierung, andere Schreibweise, dasselbe
                    // Gegenueber. Wer zwei Geraete vergleichen will — und
                    // genau das tut man bei einer Adresse, die der Schluessel
                    // IST —, muss die beiden erst ineinander umrechnen.
                    Text(st.gruppeZu(cid)?.name ?? (st.istNotizen(cid) ? t('notes') : kontaktTitel(cid)), maxLines: 1, overflow: TextOverflow.ellipsis, style: doto(size: 14, weight: FontWeight.w600, color: p.ink, spacing: 0.8)),
                    // Mit Spitznamen steht die Kurz-ID als eigene Zeile
                    // darunter, damit die Adresse sichtbar bleibt.
                    if (!niedrig && !Gruppe.istGruppenId(cid) && !st.istNotizen(cid))
                      ...kurzIdUnterName(cid, size: 10),
                    // "TIPPT ..." an der Stelle der Unterzeile, nicht als
                    // eigene Zeile: sonst sprang die ganze Unterhaltung um eine
                    // Zeile, jedes Mal, wenn die Gegenseite zu tippen anfaengt.
                    // Eine Zeile wie die beiden darueber: an einem schmalen
                    // Telefon stand hier sonst "VERSCHLUE / SSELT".
                    // In einer Gruppe steht zuerst, wie viele mitlesen. Bei
                    // den Notizen gibt es keine Details zum Antippen.
                    if (!niedrig) _soVielPasst(const ValueKey('kopf-unterzeile'), st.tipptGerade(cid)
                            ? gross(t('typing'))
                            : gross([
                                // Bei einer Gruppe ohne "verschluesselt": mit
                                // der Zahl davor war "Details" abgeschnitten,
                                // und dass man hier tippen kann, sagt nur das.
                                if (st.gruppeZu(cid) case final g?) ...[
                                  _mitgliederZahl(g.mitglieder.length),
                                  t('encDetails').split(' · ').last,
                                ] else
                                  t(st.istNotizen(cid) ? 'n_zeit.notizKopf' : 'encDetails'),
                              ].join(' · ')),
                        mono(size: 10, color: st.tipptGerade(cid) ? p.accLight : p.dim, spacing: 1)),
                  ]),
                ),
              ]),
            )),
          ),
          // GEPRUEFT steht dort, wo man auf das Gegenueber schaut, nicht nur
          // im Blatt dahinter (schluessel_pruefung.dart).
          if (!Gruppe.istGruppenId(cid) && st.istGeprueft(cid)) ...[
            // Schmal oder bei grosser Schrift nur der Haken: das ganze Wort
            // liess dem Namen daneben bei 360 Pixeln vier Zeichen.
            _gepruefAbzeichen(
                key: const ValueKey('kopf-geprueft'),
                kurz: MediaQuery.textScalerOf(context).scale(20) * 20 >
                    MediaQuery.sizeOf(context).width),
            const SizedBox(width: 8),
          ],
          if (_fristWaehlbar(cid)) _fristKnopf(cid),
          // Vorgelesen wurde hier nur der Buchstabe "i".
          if (!st.istNotizen(cid)) _knopfAnsage(
              t(Gruppe.istGruppenId(cid)
                  ? 'barrierefreiheit_semantik.gruppenInfo'
                  : 'barrierefreiheit_semantik.chatInfo'),
              true,
              _Bedienbar(key: const ValueKey('info-knopf'), imFenster: _imFenster, onTap: () => _zeigeInfos(cid), bau: (ueber, fokus) => Masse.trefferflaeche(
            onTap: () => _zeigeInfos(cid),
            child: ExcludeSemantics(child: Container(
              width: 30, height: 30, alignment: Alignment.center,
              decoration: _deko(
                  color: fokus ? p.wash : null,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: ueber || fokus ? p.accHover : p.line)),
              child: Text('i',
                  textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.4),
                  style: TextStyle(color: p.accLight, fontSize: 12)),
            )),
          ))),
        ]),
      ),
      Container(height: 1, color: p.lineSoft),
      ]))),
      LayoutId(id: ChatTeil.angeheftet, child: GanzOderGar(child: angeheftetLeiste(cid))),
      LayoutId(id: ChatTeil.verlauf, child: verlaufsFlaeche(cid, st.verlaufVon(cid), _chatHinweise(cid))),
      LayoutId(id: ChatTeil.fuss, child: LeistenSaeule(zeile: zeile, rang: raenge, children: [
      for (final (i, leiste) in leisten.indexed)
        // DERSELBE SCHLUESSEL, ABER EINGEPACKT: der blanke stuende sonst zweimal im Baum.
        KeyedSubtree(
            key: ValueKey(('leiste', leiste.key ?? i)),
            child: niedrig && leiste.key == const ValueKey('geplant')
                ? const SizedBox.shrink()
                : raenge[i] <= 0 && leiste is! SizedBox
                    ? SingleChildScrollView(primary: false, child: leiste)
                    : GanzOderGar(child: leiste)),
      if (Gruppe.istGruppenId(cid) && !(st.gruppeZu(cid)?.aktiv ?? false))
        nichtMehrDabei(cid)
      else if (st.istBlockiert(cid))
        blockiertZeile(cid)
      else
      Container(
        // MIT SCHLUESSEL. Verschwand der Fehlerkasten darueber, hielt Flutter
        // sonst diesen Kasten fuer jenen (beides Container) und baute das
        // Feld neu: nach "zu lang" kam nur der erste Buchstabe an, dann war
        // der Fokus weg (t04, 22.12.2026).
        key: const ValueKey('eingabezeile'),
        padding: EdgeInsets.fromLTRB(Masse.block, niedrig ? 4 : 10, Masse.block, niedrig ? 4 : 12),
        decoration: _deko(border: Border(top: BorderSide(color: p.lineSoft))),
        // DER ABSTAND GEHOERT NACH INNEN, nicht um das Container herum: so
        // laeuft die Trennlinie und der Hintergrund bis an den Rand durch, und
        // nur der Inhalt bleibt ueber der Systemleiste. Genauso macht es die
        // Reiterleiste in buildNav().
        //
        // Bei offener Tastatur ist padding.bottom von sich aus 0 — Flutter
        // zieht die Tastaturhoehe ab. Es entsteht also kein doppelter Abstand.
        child: SafeArea(
          top: false,
          // Knoepfe dieser Zeile gehoeren zum Feld: am Rechner nahm ihm ein
          // Klick auf "Senden" sonst den Fokus.
          child: TextFieldTapRegion(child: LayoutBuilder(builder: (_, platz) => Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          // Waehrend einer Aufnahme eine eigene Zeile (home/sprach_blase.dart).
          if (nimmtAuf(cid)) ...aufnahmeZeile(cid) else ...[
          // DIESER KNOPF WAR EIN BILD. Bis zum 26.07.2026 stand hier ein
          // Container ohne GestureDetector: er sah aus wie ein Knopf, liess
          // sich druecken und tat nichts. Jetzt haengt die Dateiauswahl daran.
          //
          // Waehrend ein Versand laeuft, bleibt er offen (seit 22.12.2026):
          // was dazukommt, stellt sich an (AppState.versende). Vorher war er
          // in JEDER Unterhaltung gesperrt, solange irgendwo ein Video
          // hochlud.
          //
          // Fuer die Vorlesefunktion hiess er nur "plus"; jetzt sagt er, was
          // hinter ihm liegt.
          _knopfAnsage(t('barrierefreiheit_semantik.mehrAnhaengen'), true, _Bedienbar(key: const ValueKey('plus-knopf'),
              imFenster: _imFenster, onTap: () => plusMenue(cid), bau: (ueber, fokus) => Masse.trefferflaeche(
            // DATEI ODER UMFRAGE. Ein Menue statt zweier Knoepfe: die
            // Eingabezeile ist am Telefon schon voll.
            onTap: () => plusMenue(cid),
            // So hoch wie die Trefferflaeche: sonst stuende das Plus mittig in
            // ihr und damit hoeher als Feld und Senden (siehe Masse).
            child: ExcludeSemantics(child: Container(
              width: Masse.eingabeHoehe, height: Masse.eingabeHoehe, alignment: Alignment.center,
              decoration: _deko(
                  color: p.surf2,
                  borderRadius: BorderRadius.circular(Masse.eingabeRund),
                  border: Border.all(color: ueber || fokus ? p.accHover : p.line)),
              child: _imKreis(Text('+',
                  style: TextStyle(
                      color: p.muted,
                      fontSize: 22,
                      fontWeight: FontWeight.w300,
                      height: 1))),
            )),
          ))),
          const SizedBox(width: Masse.nah),
          Expanded(
            child: Container(
              // Mindesthoehe statt fester Hoehe, mittig: eine Zeile steht in
              // der Mitte, und das Feld fluchtet mit den Knoepfen daneben.
              constraints: const BoxConstraints(minHeight: Masse.eingabeHoehe),
              alignment: Alignment.centerLeft,
              decoration: _deko(color: p.surf2, borderRadius: BorderRadius.circular(Masse.eingabeRund), border: Border.all(color: p.line)),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: _schreibFeld(cid),
            ),
          ),
          const SizedBox(width: Masse.nah),
          // Aufnahme oder Senden, ein Platz fuer beides (eingabe_senden.dart).
          sendePlatz(cid, mitWort: _sendeWortPasst(platz.maxWidth)),
          ],
          ]))),
        ),
      ),
      ])),
    ]);
  }

  String? chatFehlerText() {
    final f = st.letzterFehler;
    if (f == null) return null;
    // Ein Fehler beim Senden in einer ANDEREN Unterhaltung steht dort.
    if (!st.fehlerGehoertZu(chat ?? c1)) return null;
    final anhang = anhangFehlerText(f);
    if (anhang != null) return anhang;
    if (f == 'zuLang') return t('tooLong');
    if (f == 'nichtMehrMoeglich') return t('notPossible');
    if (f == 'geplantVorbei') return t('schedulePast');
    if (f == 'mikrofonNein') return t('micDenied');
    if (f == 'mikrofonDauerhaft') return t('micDeniedForever');
    if (f == 'aufnahmeFehler') return t('micFailed');
    if (f == 'lagerVoll') return t('attachFull') + stapelRestText(f);
    if (f == 'tagesmenge') return t('attachQuota') + stapelRestText(f);
    if (f == 'anhangKaputt') return t('attachBroken');
    if (f == 'anhangNetz' || f == 'anhangFehler') return t('attachNet') + stapelRestText(f);
    if (f == 'anhangWeb') return t('attachWeb');
    if (f == 'anhangLaeuft') return t('attachBusy');
    if (f == 'anhangKeineApp') return t('attachNoApp');
    if (f == 'anhangUnlesbar') return t('attachUnreadable');
    if (f == 'anhangFehlt') return t('attachMissing');
    if (f == 'relay.anhangFehlt' || f == 'relay.lagerFehlt') return t(f);
    if (f == 'nurNahbereich') return t('nearOnlyNoAttach');
    if (f.startsWith('anhangZuGross:')) return t('attachTooBig');
    if (f == 'metaNichtEntfernt') return t('metaNotRemoved');
    if (f == 'gruppeVoll') return t('groupFull');
    // Schluessel, die anderswo gesetzt werden, aber hier landen koennen —
    // roh stand dann "phraseUngueltig" ueber der Eingabezeile.
    if (f == 'phraseUngueltig') return t('phraseInvalid');
    if (f == 'adresseUngueltig') return t('badAddress');
    if (f == 'eigeneId') return t('n_einstieg.eigeneId');
    if (f == 'anfrageGingNicht') return t('n_einstieg.anfrageGingNicht');
    if (f == 'pushFremd') return t('pushForeign');
    // Steht dort, wo die Sicherung gewaehlt wurde (Einstellungen, Karte in der
    // Chatliste). Hier stand der Satz sonst in JEDEM Chat ueber der Eingabe.
    if (f == 'sicherungPasstNicht') return null;
    // WAS HIER NICHT AUFGEZAEHLT IST, WIRD TROTZDEM GEZEIGT.
    //
    // Vorher stand hier `return null` — jeder Fehler ohne eigenen Satz
    // verschwand also spurlos. Das ist die schlechteste aller Auskuenfte: der
    // Nutzer sieht, dass nichts ankommt, und die App schweigt dazu.
    //
    // Ein unuebersetzter technischer Text ist haesslich, aber er laesst sich
    // abfotografieren und weitergeben. Genau das brauchte ich am 29.07.2026
    // und hatte es nicht.
    return f;
  }
}
