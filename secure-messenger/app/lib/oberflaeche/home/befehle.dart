// befehle.dart — /-Befehle, Erwaehnungen, Plus-Menue, Umfragen.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
part of '../home.dart';

const _befehle = ['timer', 'verify', 'poll', 'theme', 'shrug', 'wipe'];

extension _Befehle on _HomeState {
  /// Vorschlaege fuer "@" in einer Gruppe: die Mitglieder ausser mir, gesucht
  /// ueber die Kurz-ID ODER den Namen, den man ihnen hier gegeben hat.
  ///
  /// GESCHRIEBEN WIRD IMMER DIE KURZ-ID ([erwaehnung]). Der Name liegt nur auf
  /// diesem Geraet und verlaesst es nie (core/spitzname.dart); die Gegenseite
  /// erkennt sich ohnehin nur an ihrer ID (AppState.erwaehntMich).
  List<({String erwaehnung, String? name})> _passendeErwaehnungen() {
    final g = st.gruppeZu(chat ?? '');
    final text = draftCtl.text;
    final at = text.lastIndexOf('@');
    if (g == null || at < 0) return const [];
    final teil = text.substring(at + 1).toUpperCase();
    if (teil.contains('\n')) return const [];
    // Ein Leerzeichen beendet die Suche nach der ID. Ein Name darf eins haben
    // ("@Anna M"); gesucht wird wie in der Chatliste ("muller" findet Müller).
    final idPasst = !teil.contains(' ');
    final wort = Suchwort(teil);
    return [
      for (final m in g.mitglieder)
        if (m != st.meineAdresse)
          if ((erwaehnung: AppState.erwaehnungVon(m), name: st.spitznameVon(m))
              case final e
              when (idPasst && e.erwaehnung.substring(1).startsWith(teil)) ||
                  (e.name != null && wort.beginntWortIn(e.name!)))
            e,
    ];
  }

  /// Die Leiste mit den Mitgliedern, sobald in einer Gruppe "@" getippt wird.
  Widget erwaehnungsLeiste() {
    final passend = _passendeErwaehnungen();
    if (passend.isEmpty) return const SizedBox.shrink();
    return Container(
      key: const ValueKey('erwaehnungs-leiste'),
      margin: _leistenRand(),
      padding: const EdgeInsets.all(6),
      decoration: _leistenDeko(
          color: p.surf2, borderRadius: BorderRadius.circular(8), border: Border.all(color: p.line)),
      child: Wrap(spacing: 6, runSpacing: 6, children: [
        for (final (erwaehnung: e, name: name) in passend)
          GestureDetector(
            key: ValueKey('erwaehne-$e'),
            onTap: () {
              final text = draftCtl.text;
              final at = text.lastIndexOf('@');
              draftCtl.text = '${text.substring(0, at)}$e ';
              draftCtl.selection = TextSelection.collapsed(offset: draftCtl.text.length);
              setState(() {});
              _fokusInsFeld();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: _deko(borderRadius: BorderRadius.circular(99), border: Border.all(color: p.tintLine)),
              // Mit Namen steht die Kurz-ID dahinter: sie ist es, die gleich
              // in der Nachricht steht.
              child: Text(name == null ? e : '$name · $e',
                  style: mono(size: 11, weight: FontWeight.w600, color: p.accLight)),
            ),
          ),
      ]),
    );
  }

  /// Welche Zeile der Liste die Eingabetaste naehme, oder -1: dann schickt sie
  /// ab wie immer.
  ///
  /// OHNE PFEILTASTE DIE ERSTE, aber nur am Rechner und nur, solange das Wort
  /// noch keiner ist: Pfeil nach unten und Eingabe schickten bis 22.12.2026
  /// den blossen "/" als Nachricht (Testlauf t05, Fund 16).
  int _befehlMarke(List<String> passend) {
    if (passend.isEmpty) return -1;
    if (_befehlStelle case final s?) return s.clamp(0, passend.length - 1);
    final text = draftCtl.text;
    return _amRechner && !text.contains(' ') && !_befehle.contains(_befehlswort(text)) ? 0 : -1;
  }

  void _nimmBefehl(String b) {
    draftCtl.text = '/$b ';
    draftCtl.selection = TextSelection.collapsed(offset: draftCtl.text.length);
    setState(() => _befehlStelle = null);
    _fokusInsFeld();
  }

  /// Die Tasten der Liste, solange sie offen ist. Escape macht nur sie zu,
  /// nicht den ganzen Chat.
  Map<ShortcutActivator, VoidCallback> _befehlsTasten() {
    final passend = _passendeBefehle();
    if (passend.isEmpty) return const {};
    final marke = _befehlMarke(passend);
    void rueck(int um) => setState(() => _befehlStelle =
        ((marke < 0 && um < 0 ? 0 : marke) + um) % passend.length);
    return {
      const SingleActivator(LogicalKeyboardKey.arrowDown): () => rueck(1),
      const SingleActivator(LogicalKeyboardKey.arrowUp): () => rueck(-1),
      const SingleActivator(LogicalKeyboardKey.escape): () =>
          setState(() => _befehleZu = true),
      if (marke >= 0) ...{
        const SingleActivator(LogicalKeyboardKey.enter): () => _nimmBefehl(passend[marke]),
        const SingleActivator(LogicalKeyboardKey.numpadEnter): () => _nimmBefehl(passend[marke]),
      },
    };
  }

  List<String> _passendeBefehle() {
    final text = draftCtl.text;
    if (_befehleZu || !text.startsWith('/') || text.contains('\n')) return const [];
    final wort = text.substring(1).split(' ').first.toLowerCase();
    // Steht der Befehl schon vollstaendig da und ein Argument dahinter, ist die
    // Leiste nur noch im Weg — ausser beim Thema, dort zeigt sie die Namen.
    if (text.contains(' ') && wort != 'theme' && wort != 'timer') return const [];
    return _befehle.where((b) => b.startsWith(wort)).toList();
  }

  /// Die Vorschlaege ueber der Schreibzeile, sobald sie mit "/" beginnt.
  Widget befehlsLeiste() {
    final passend = _passendeBefehle();
    if (passend.isEmpty) return const SizedBox.shrink();
    final marke = _befehlMarke(passend);
    return Container(
      key: const ValueKey('befehls-leiste'),
      margin: _leistenRand(),
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: _leistenDeko(
          color: p.surf2, borderRadius: BorderRadius.circular(8), border: Border.all(color: p.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, b) in passend.indexed)
          Semantics(button: true, selected: i == marke, value: _gewaehltAmMac(i == marke), child: InkWell(
            key: ValueKey('befehl-$b'),
            onTap: () => _nimmBefehl(b),
            child: Container(
              color: i == marke ? p.wash : null,
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              child: Row(children: [
                Text('/$b', style: mono(size: 12.5, weight: FontWeight.w600, color: p.accLight)),
                const SizedBox(width: 10),
                Expanded(child: Text(
                    b == 'theme'
                        ? _themen
                            .map((th) => th.nameIn(lang).toLowerCase().replaceAll(' ', ''))
                            .join(' · ')
                        : t('cmd_$b'),
                    maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: mono(size: 10.5, color: p.dim, height: 1.4))),
              ]),
            ),
          )),
      ]),
    );
  }

  /// Schreibt "/" ins leere Feld — darueber erscheint [befehlsLeiste].
  void _zeigeBefehle() {
    draftCtl.value = const TextEditingValue(
        text: '/', selection: TextSelection.collapsed(offset: 1));
    _warBefehl = true;
    _befehleZu = false;
    _befehlStelle = null;
    setState(() {});
    _fokusInsFeld();
  }

  /// Das erste Wort nach "/", klein — oder leer.
  static String _befehlswort(String eingabe) => !eingabe.startsWith('/')
      ? ''
      : eingabe.substring(1).trim().split(RegExp(r'\s+')).first.toLowerCase();

  /// Ob [eingabe] ein Befehl ist, der etwas TUT. "/shrug" gehoert nicht dazu:
  /// das ist ein Kuerzel fuer Text ([_ausgeschrieben]).
  bool _istBefehl(String eingabe) {
    final wort = _befehlswort(eingabe);
    return wort != 'shrug' && _befehle.contains(wort);
  }

  /// "/shrug na gut" → "na gut ¯\_(ツ)_/¯". Alles andere bleibt, wie es ist.
  ///
  /// VOR DEM SENDEN AUFGELOEST statt als eigener Sendeweg: der kannte weder
  /// die Antwort, auf die sich der Satz bezog, noch das Planen — geplant ging
  /// woertlich "/shrug" hinaus (Testlauf t05, Fund 5).
  String _ausgeschrieben(String eingabe) {
    if (_befehlswort(eingabe) != 'shrug') return eingabe;
    // Der Rest NACH dem Befehlswort, nicht nach einer festen Stelle: bei
    // "/ shrug hi" schnitt `substring(1 + 5)` mitten ins Wort ("g hi").
    final rest = eingabe.substring(1).trimLeft().substring('shrug'.length).trim();
    return rest.isEmpty ? r'¯\_(ツ)_/¯' : '$rest ' r'¯\_(ツ)_/¯';
  }

  /// Fuehrt einen Befehl aus ([_istBefehl]). false: daran stimmte etwas nicht,
  /// der Text bleibt zum Verbessern im Feld stehen.
  Future<bool> _fuehreBefehlAus(String eingabe) async {
    final cid = chat;
    if (cid == null) return false;
    final teile = eingabe.substring(1).trim().split(RegExp(r'\s+'));
    final befehl = teile.first.toLowerCase();
    final arg = teile.length > 1 ? teile[1].toLowerCase() : '';
    switch (befehl) {
      case 'timer':
        const fristen = <String, Duration?>{
          '1h': Duration(hours: 1),
          '24h': Duration(hours: 24),
          '1d': Duration(hours: 24),
          '7d': Duration(days: 7),
          '1w': Duration(days: 7),
          // Duration.zero ist "aus fuer diesen Chat", null "wie in den
          // Einstellungen" — dieselben Werte wie im Verschluesselungsblatt.
          'off': Duration.zero,
          'aus': Duration.zero,
          'std': null,
        };
        if (!fristen.containsKey(arg)) {
          _hinweis(t('cmdTimerBad'));
          return false;
        }
        if (!await _stelleFristUm(cid, fristen[arg])) return false;
        _hinweis('${t('selfDestruct')}: ${fristText(st.fristFuer(cid))}');
        return true;
      case 'verify':
        if (st.gruppeZu(cid) != null || st.istNotizen(cid)) {
          _hinweis(t('cmdVerifyNone'));
          return true;
        }
        setState(() => sheet = true);
        unawaited(_ladePruefnummer(cid));
        return true;
      case 'poll':
        unawaited(_legeUmfrageAn(cid));
        return true;
      case 'theme':
        final ziel = _themen.where((th) =>
            th.id.toLowerCase() == arg ||
            th.name.values.any((n) => n.toLowerCase().replaceAll(' ', '') == arg));
        if (ziel.isEmpty) {
          _hinweis(t('cmdThemeBad'));
          return false;
        }
        await _waehleThema(ziel.first.id);
        return true;
      case 'wipe':
        if (st.gruppeZu(cid) != null || st.istNotizen(cid)) {
          _hinweis(t('n_zeit.wipeNurKontakt'));
          return true;
        }
        final sicher = await showDialog<bool>(
          context: context,
          builder: (ctx) => Rueckfrage(
            warnend: true,
            title: Text(t('wipeAskTitle')),
            content: Text(t('wipeAskText').replaceFirst('{id}', kontaktEinzeilig(cid)),
                style: mono(size: 12, color: p.muted, height: 1.5)),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('cancel'))),
              TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t('wipeSend'))),
            ],
          ),
        );
        if (sicher == true) {
          final ging = await st.sendeLoeschanfrage(cid);
          if (ging) {
            _hinweis(t('wipeSent'));
          } else {
            _hinweisLang(t('n_gruppen.anfrageWartet'));
          }
        }
        return true;
    }
    return false;
  }

  ///
  /// [ueber]: die Ecke des Knopfes, ueber dem es als Menue aufgeht ([_zeigeMenue]).
  void plusMenue(String cid, {Offset? ueber}) {
    // IM QUERFORMAT AUF DEM iPHONE IN ZWEI SPALTEN: untereinander passten sie nicht, und die
    // letzten drei fehlten, ohne dass man es sah.
    final zwei = _apple != null && appleHand && _handRand.quer;
    Widget inhalt(BuildContext ctx) {
        Widget eintrag(String text, VoidCallback? tun, String zeichen, {String? grund}) =>
            _menueZeile(ctx, text, tun, zeichen: zeichen, grund: grund);
        // ABGESCHALTET MIT GRUND statt eines Punkts, der auf Druck nichts tut
        // (so war es am PC bis 17.10.2026).
        final fehlt = st.dateien.auswahlFehlt;
        final anhaengen = [
            const SizedBox(height: 8),
            // FOTOS ZUERST: der haeufigste Anhang (Erstnutzer-Bewertung vom
            // 20.12.2026). Die Kamera nur, wo es sie gibt — sonst gar nicht,
            // statt eines Punkts, der auf Druck nichts tut.
            if (kameraFotoMoeglich())
              eintrag(t('fotos.kamera'), fehlt == null ? () => fotoAufnehmen(cid) : null, 'camera'),
            eintrag(t('fotos.auswaehlen'), fehlt == null ? () => fotosWaehlen(cid) : null, 'photo'),
            eintrag(t('attach'), fehlt == null ? () => anhangWaehlen(cid) : null, 'paperclip'),
            eintrag(t('attachOnce'), fehlt == null ? () => anhangWaehlen(cid, einmal: true) : null, 'eye'),
            // DIE GRENZE VOR DEM SENDEN, nicht erst als Fehler danach.
            if (fehlt == null)
              Padding(
                key: const ValueKey('anhang-grenze'),
                padding: _m3 != null ? const EdgeInsets.fromLTRB(44, 0, 12, 10) : _apple == null ? const EdgeInsets.fromLTRB(56, 0, 20, 10) : EdgeInsets.fromLTRB(mass(35, 50), 0, mass(9, 14), 6),
                child: Text(t('fotos.grenze').replaceFirst('{grenze}', fotoGrenzeText()),
                    style: mono(size: 11, color: p.dim, height: 1.45)),
              ),
            if (fehlt != null)
              Padding(
                key: const ValueKey('anhang-grund'),
                padding: _m3 != null ? const EdgeInsets.fromLTRB(44, 0, 12, 10) : _apple == null ? const EdgeInsets.fromLTRB(56, 0, 20, 10) : EdgeInsets.fromLTRB(mass(35, 50), 0, mass(9, 14), 6),
                child: Text(fehlt == 'anhangWeb' ? t('attachWeb') : t('attachNoPicker'),
                    style: mono(size: 11, color: p.muted, height: 1.45)),
              ),
        ];
        final weiteres = [
            // DER ZWEITE WEG ZUM PLANEN: bei leerem Feld steht am Handy die
            // Aufnahme an der Stelle von Senden (eingabe_senden.dart), und der
            // Hinweis "Halten zum Planen" kam dort nicht mehr.
            if (_bearbeitungsZiel == null)
              // OHNE TEXT GRAU, MIT DEM GRUND DARUNTER. Bis 25.12.2026 sah er benutzbar aus, und
              // erst ein Tippen sagte, dass er gerade nichts tut.
              draftCtl.text.trim().isEmpty
                  ? eintrag(t('n_lesbar.spaeter'), null, 'clock', grund: t('n_einst.spaeterErst'))
                  : eintrag(t('n_lesbar.spaeter'), () => unawaited(_planeSenden()), 'clock'),
            eintrag(t('pollNew'), () => _legeUmfrageAn(cid), 'chart.bar'),
            eintrag(t('payReqNew'), () => _legeZahlungsanfrageAn(cid), 'creditcard'),
            // DIE BEFEHLE WAREN NUR ZU FINDEN, WENN MAN SIE SCHON KANNTE: die
            // Liste erscheint beim Tippen von "/", aber wer tippt ein "/"
            // ohne Grund (Erstnutzer-Bewertung vom 20.12.2026)? Dieser Eintrag
            // schreibt es hinein, und die Liste steht da.
            //
            // NUR BEI LEEREM FELD und ohne laufende Bearbeitung: sonst
            // ueberschriebe er einen halben Satz, und waehrend einer
            // Bearbeitung gelten Befehle ohnehin nicht (send()).
            if (draftCtl.text.trim().isEmpty && _bearbeitungsZiel == null)
              eintrag(t('chat_bedienung.befehle'), _zeigeBefehle, 'terminal'),
            const SizedBox(height: 6),
        ];
        Widget spalte(List<Widget> zeilen) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: zeilen);
        return SafeArea(
          child: SingleChildScrollView(
            child: zwei
                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: spalte(anhaengen)),
                    const SizedBox(width: 8),
                    Expanded(child: spalte([const SizedBox(height: 8), ...weiteres])),
                  ])
                : spalte([...anhaengen, ...weiteres]),
          ),
        );
    }

    if (ueber != null) {
      _zeigeMenue(inhalt, ueber: ueber, breite: zwei ? 560 : 300);
      return;
    }
    zeigeBlatt<void>(
      context: context,
      backgroundColor: p.surf,
      // HOEHER ALS DIE VORGABE, WENN NOETIG. Ohne das darf ein Blatt nur
      // 9/16 des Bildschirms hoch sein, und das Nachrichtenmenue lief im
      // Querformat unten ueber (Widget-Test, 600 px Hoehe: 18 px zu viel).
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
      builder: inhalt,
    );
  }

  Future<void> _legeUmfrageAn(String cid) async {
    final frage = TextEditingController();
    final optionen = [TextEditingController(), TextEditingController()];
    final neues = FocusNode();
    var mehrfach = false;
    String? fehler;
    VoidCallback neueAntwort(StateSetter neu) => () {
          neu(() => optionen.add(TextEditingController()));
          // Gleich hineinschreiben. Mit dem Fokus rollt das Feld auch
          // ins Bild; vorher rutschte es unter den Rand.
          WidgetsBinding.instance.addPostFrameCallback((_) => neues.requestFocus());
        };
    await _zeigeEingabe(
      voll: true,
      titel: t('pollNew'),
      gefuellt: () => [frage, ...optionen].any((f) => f.text.trim().isNotEmpty),
      felder: () => [frage, ...optionen],
      bereit: () =>
          frage.text.trim().isNotEmpty &&
          optionen.where((o) => o.text.trim().isNotEmpty).length >= 2,
      fehler: () => fehler,
      inhalt: (neu) => [
        _eingabeFeld(frage, t('pollQuestion'), max: Umfrage.maxFrage, zuerst: true),
        if (_apple != null)
          ..._appleUmfrageFelder(optionen, neues, neueAntwort(neu), mehrfach,
              () => neu(() => mehrfach = !mehrfach))
        else ...[
        for (final (i, o) in optionen.indexed)
          _eingabeFeld(o, '${t('pollOption')} ${i + 1}',
              max: Umfrage.maxOption,
              // Das zuletzt dazugekommene Feld; die ersten beiden sind schon da.
              fokus: i > 1 && i == optionen.length - 1 ? neues : null,
              zuletzt: i == optionen.length - 1),
        if (optionen.length < Umfrage.maxOptionen)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              onPressed: neueAntwort(neu),
              child: Text('+ ${t('pollOption')}'),
            ),
          ),
        CheckboxListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: mehrfach,
          onChanged: (v) => neu(() => mehrfach = v ?? false),
          title: Text(t('pollMulti'), style: mono(size: 12, color: p.muted)),
        ),
        ],
      ],
      tun: t('send'),
      beiTun: (ctx, neu) async {
        final antworten = [
          for (final o in optionen)
            if (o.text.trim().isNotEmpty) o.text.trim(),
        ];
        final u = Umfrage(frage.text.trim(), antworten, mehrfach: mehrfach);
        if (Umfrage.lies(u.alsText()) == null) {
          neu(() => fehler = t('pollInvalid'));
          return;
        }
        // ERST SENDEN, DANN SCHLIESSEN, wie in der Schreibzeile: scheitert es,
        // steht alles noch da.
        final antwort = chat == cid ? _antwortZiel : null;
        _selbstGeschrieben = true;
        try {
          await st.sendeUmfrage(cid, u, antwortAuf: antwort?.id);
        } catch (_) {
          _selbstGeschrieben = false;
          if (ctx.mounted) neu(() => fehler = t('n_zeit.umfrageNichtGesendet'));
          return;
        }
        if (ctx.mounted) _schliesse(ctx);
        if (mounted && antwort != null && chat == cid) setState(() => _antwortZiel = null);
      },
    );
    _entsorgeNachDemSchliessen([frage, ...optionen, neues]);
  }

  /// Ob ich die Umfrage in [m] beenden kann: meine, und sie laeuft noch.
  bool _umfrageLaeuft(Message m) =>
      m.isMine &&
      m.kind == MessageKind.umfrage &&
      !m.widerrufen &&
      !AppState.nochGeplant(m) &&
      (Umfrage.lies(m.text)?.beendetAm == null);

  /// Mit Rueckfrage: wieder oeffnen laesst sie sich nicht.
  Future<void> _beendeUmfrage(String cid, Message m) async {
    final ja = await showDialog<bool>(
      context: context,
      builder: (ctx) => Rueckfrage(
        backgroundColor: p.surf,
        scrollable: true,
        title: Text(t('n_zeit.umfrageEndeFrage'),
            style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
        content: Text(t('n_zeit.umfrageEndeText'),
            style: mono(size: 12.5, color: p.muted, height: 1.5)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('cancel'))),
          TextButton(
              key: const ValueKey('umfrage-ende-ja'),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(t('n_zeit.umfrageEndeJa'))),
        ],
      ),
    );
    if (ja == true) await st.beendeUmfrage(cid, m.id);
  }

  /// Eine Umfrage in der Blase: Frage, und je Antwort Anzahl und Balken.
  /// Antippen waehlt oder nimmt die Wahl zurueck.
  Widget umfrageInhalt(String cid, Message m) {
    final u = Umfrage.lies(m.text);
    if (u == null) return const SizedBox.shrink();
    final stimmen = st.stimmenZu(cid, m.id);
    final meine = stimmen[st.meineAdresse] ?? const <int>[];
    final zaehler = List<int>.filled(u.optionen.length, 0);
    for (final a in stimmen.values) {
      for (final i in a) {
        if (i >= 0 && i < zaehler.length) zaehler[i]++;
      }
    }
    final gesamt = stimmen.length;
    final zu = u.beendetAm != null;
    // WER RAUS IST, STIMMT NICHT MEHR AB (T08, Fund 8).
    final mitmachen = !zu && _kannSchreiben(cid);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(u.frage, style: TextStyle(fontSize: _pt(13.5), fontWeight: FontWeight.w700, color: p.ink, height: 1.4)),
      const SizedBox(height: 2),
      Text(
          zu
              ? t('n_zeit.umfrageBeendet')
              : (u.mehrfach ? t('pollMulti') : t('pollSingle')),
          style: mono(size: 9.5, color: p.dim)),
      const SizedBox(height: 6),
      for (var i = 0; i < u.optionen.length; i++)
        Semantics(
          container: true,
          button: mitmachen,
          selected: meine.contains(i),
          value: _gewaehltAmMac(meine.contains(i)),
          label: '${u.optionen[i]}, ${zaehler[i]}',
          child: GestureDetector(
            // DIE GANZE ZEILE, nicht nur Text und Kreis. Ohne `opaque` traf
            // nur, was gemalt ist — ein Tipp auf den Balken oder den
            // Zwischenraum ging ins Leere (Emulatorlauf 25.09.2026: die
            // Mitte der Zeile zaehlte nicht).
            behavior: HitTestBehavior.opaque,
            onTap: !mitmachen ? null : () {
              final neu = meine.contains(i)
                  ? (List.of(meine)..remove(i))
                  : (u.mehrfach ? [...meine, i] : [i]);
              st.stimme(cid, m.id, neu);
            },
            child: ExcludeSemantics(child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  wahlZeichen(meine.contains(i), u.mehrfach,
                      ValueKey('wahl-${m.id}-$i-${meine.contains(i) ? 'an' : 'aus'}')),
                  const SizedBox(width: 8),
                  Expanded(child: Text(u.optionen[i], style: TextStyle(fontSize: _pt(13), color: p.ink))),
                  Text('${zaehler[i]}', style: mono(size: 11, color: p.muted)),
                ]),
                const SizedBox(height: 3),
                // Ohne Prozentzeile: die Zahl steht rechts schon da.
                fortschrittsBalken(gesamt == 0 ? 0 : zaehler[i] / gesamt, mitZahl: false),
              ]),
            )),
          ),
        ),
      // Die Namen zu den Zahlen, nur in Gruppen (gruppen_mitglied.dart).
      if (gesamt > 0 && Gruppe.istGruppenId(cid))
        Semantics(
          container: true,
          button: true,
          child: GestureDetector(
            key: ValueKey('wer-stimmte-${m.id}'),
            behavior: HitTestBehavior.opaque,
            onTap: () => stimmenBlatt(cid, m),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 8, 8, 6),
              child: Text(t('n_gruppen.werStimmte'),
                  style: mono(size: 11, weight: FontWeight.w600, color: p.accLight)),
            ),
          ),
        ),
    ]);
  }
}
