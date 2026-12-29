// geplant.dart — spaeter senden: Zeitpunkt waehlen, und die Liste dessen, was
// in einem Chat noch wartet.
//
// EHRLICH GESAGT, WANN: geplant wird auf diesem Geraet, nicht beim Relay.
// Zur gewaehlten Zeit geht die Nachricht hinaus, sobald BitDM danach
// Verbindung hat — das steht nach dem Planen und ueber der Liste.
//
// Teil von home.dart (part).
part of '../home.dart';

extension _Geplant on _HomeState {
  /// Fragt nach Tag und Uhrzeit, vorbelegt mit [start]. null: abgebrochen,
  /// oder die Zeit ist schon vorbei (dann steht es da).
  Future<DateTime?> _frageZeitpunkt({DateTime? start}) async {
    _vergissPlanFehler();
    final jetzt = DateTime.now();
    final vorher = start == null || start.isBefore(jetzt)
        ? jetzt.add(const Duration(hours: 1))
        : start.toLocal();
    if (_apple != null) {
      final um = await _appleZeitpunkt(vorher);
      if (um == null || !mounted) return null;
      if (um.isAfter(DateTime.now())) return um;
      st.setzeFehler('geplantVorbei');
      return null;
    }
    final tag = await showDatePicker(
        context: context,
        initialDate: vorher,
        firstDate: jetzt,
        lastDate: jetzt.add(const Duration(days: 365)),
        helpText: t('scheduleTitle'),
        builder: _m3 == null ? null : (_, kalender) => _m3Waehler(kalender!));
    if (tag == null || !mounted) return null;
    final zeit = await _frageUhrzeit(TimeOfDay.fromDateTime(vorher));
    if (zeit == null || !mounted) return null;
    final um = DateTime(tag.year, tag.month, tag.day, zeit.hour, zeit.minute);
    if (!um.isAfter(DateTime.now())) {
      st.setzeFehler('geplantVorbei');
      return null;
    }
    return um;
  }

  /// Fragt nach einer Uhrzeit. JEDE UHRZEIT WIRD HIERUEBER ERFRAGT, damit sie
  /// ueberall gleich aussieht.
  ///
  /// AUF DEUTSCH IMMER 24 STUNDEN, auch wenn das System eine 12-Stunden-Uhr meldet:
  /// eine getippte 19 nahm "Spaeter senden" dann nicht an. Und mit eigenen
  /// Woertern: sie richten sich nach der Sprache in BitDM, nicht nach dem System.
  Future<TimeOfDay?> _frageUhrzeit(TimeOfDay start, {String? titel}) => showTimePicker(
      context: context,
      initialTime: start,
      helpText: titel,
      cancelText: t('cancel'),
      confirmText: t('n_meldungen.uhrFertig'),
      hourLabelText: t('n_meldungen.uhrStunde'),
      minuteLabelText: t('n_meldungen.uhrMinute'),
      errorInvalidText: t('n_meldungen.uhrFehler'),
      builder: (ctx, uhr) {
        final mq = MediaQuery.of(ctx);
        return MediaQuery(
            data: mq.copyWith(
                alwaysUse24HourFormat: lang == 'de' || mq.alwaysUse24HourFormat),
            child: _m3 == null ? uhr! : _m3Uhr(ctx, uhr!));
      });

  /// WANN GEPLANTES WIRKLICH HINAUSGEHT: das haengt am Geraet und an der
  /// Sperre, und niemand kaeme von selbst darauf.
  ///
  /// Mit "Nur in der Naehe" weckt auch Android nicht (AppState._plan). Und iOS weckt nie: dort
  /// stand bis 25.12.2026 "auch wenn BitDM zu ist".
  String get _wannGeplantes => t(st.verbindungImHintergrund ||
          st.einstellungen.nurNahbereich ||
          _aufIphone
      ? 'n_zustellung.geplantRechner'
      : st.faktoren.isEmpty
          ? 'n_zustellung.geplantAndroid'
          : 'n_zustellung.geplantGesperrt');

  void _sageGeplant(DateTime um) => _hinweis(
      '${t('n_zeit.geplantFuer').replaceFirst('{zeit}', zeitVon(um.toUtc()))} '
      '$_wannGeplantes',
      dauer: const Duration(seconds: 7));

  /// Ueber dem Schreibfeld, solange hier etwas wartet. Im Verlauf steht es
  /// zwar auch, aber dort, wo es geschrieben wurde — nach ein paar Tagen
  /// findet es niemand mehr.
  Widget geplantLeiste(String cid) {
    final n = st.geplante[cid]?.where(AppState.nochGeplant).length ?? 0;
    if (n == 0) return const SizedBox.shrink();
    // Jetzt gelesen, wie in [keineVerbindungZeile].
    final farbe = _aufLeiste ? p.accLight : null;
    return Semantics(
      key: const ValueKey('geplant'),
      button: true,
      child: Builder(builder: (ort) {
        _geplantOrt = ort;
        return InkWell(
        key: const ValueKey('geplant-leiste'),
        onTap: () => _geplantBlatt(cid),
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 44),
          alignment: AlignmentDirectional.centerStart,
          padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 6),
          child: Text(
              n == 1
                  ? t('n_zeit.geplantEine')
                  : t('n_zeit.geplantViele').replaceFirst('{n}', '$n'),
              style: mono(size: 12, weight: FontWeight.w600, color: farbe ?? p.accLight)),
        ),
        );
      }),
    );
  }

  void _geplantBlatt(String cid) {
    _tastaturBleibtZu();
    zeigeBlatt<void>(
      context: context,
      backgroundColor: p.surf,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
      builder: (ctx) => SafeArea(
        // Haengt am Stand der App: geht eine hinaus, waehrend das Blatt offen
        // ist, verschwindet sie hier.
        child: ListenableBuilder(
          listenable: st,
          builder: (ctx, _) {
            final liste = [
              ...?st.geplante[cid]?.where(AppState.nochGeplant),
            ];
            // ERST DAS BLATT ZU: was danach zu sagen ist, steht unten am Rand,
            // und das Blatt laege darueber.
            Widget knopf(String art, Message m, String text, VoidCallback tun) => TextButton(
                key: ValueKey('geplant-$art-${m.id}'),
                onPressed: () {
                  Navigator.pop(ctx);
                  tun();
                },
                child: Text(text, style: mono(size: 12, weight: FontWeight.w600, color: p.accLight)));
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(t('n_zeit.geplantTitel'),
                    style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
                const SizedBox(height: 4),
                Text(_wannGeplantes,
                    style: mono(size: 11.5, color: p.muted, height: 1.5)),
                const SizedBox(height: 8),
                if (liste.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(t('n_zeit.geplantKeine'), style: mono(size: 12.5, color: p.dim)),
                  ),
                for (final m in liste) ...[
                  Container(height: 1, color: p.lineSoft),
                  const SizedBox(height: 8),
                  Text(zeitVon(m.geplantFuer!),
                      style: mono(size: 11.5, weight: FontWeight.w600, color: p.accLight)),
                  const SizedBox(height: 2),
                  EmojiText(auszug(m), maxLines: 3, overflow: TextOverflow.ellipsis,
                      style: mono(size: 13, color: p.ink, height: 1.4)),
                  Wrap(children: [
                    knopf('jetzt', m, t('n_zeit.jetztSenden'), () => _verschiebe(cid, m, null)),
                    knopf('zeit', m, t('n_zeit.zeitAendern'), () async {
                      final um = await _frageZeitpunkt(start: m.geplantFuer);
                      if (um != null) await _verschiebe(cid, m, um);
                    }),
                    knopf('text', m, t('n_zeit.textAendern'), () => _bearbeite(m)),
                    knopf('weg', m, t('delete'), () => _bestaetigeFuerMich(cid, m)),
                  ]),
                ],
              ]),
            );
          },
        ),
      ),
    );
  }

  Future<void> _verschiebe(String cid, Message m, DateTime? um) async {
    var ging = false;
    try {
      ging = await st.verschiebeGeplante(cid, m.id, um);
    } on MessengerException {
      // Etwa: den Chat gibt es inzwischen nicht mehr.
    }
    if (!ging) return _sageZuSpaet(cid, m.id);
    if (um != null) _sageGeplant(um);
  }

  /// "SCHON GESENDET" NUR, WENN ES STIMMT. Hat der Versand begonnen und ist
  /// nichts bestaetigt, weiss es niemand.
  Future<void> _sageZuSpaet(String cid, String id) async {
    final hinaus = await st.geplanteIstHinaus(cid, id);
    if (!mounted) return;
    _hinweis(t(switch (hinaus) {
      true => 'n_zeit.geplantZuSpaet',
      false => 'n_zeit.geplantUnterwegs',
      null => 'n_verlauf.nachrichtWeg',
    }));
  }

  /// Holt [m] zum Bearbeiten ins Schreibfeld. Was dort angefangen war, ist
  /// gemerkt und kommt danach wieder ([_verwirfBezug], [_entwurfAngenommen]).
  void _bearbeite(Message m) {
    _sichereEntwurf();
    setState(() {
      _antwortZiel = null;
      _bearbeitungsZiel = m;
      draftCtl.text = m.text;
    });
    _fokusInsFeld();
  }

  /// "Chat leeren", mit Rueckfrage: das laesst sich nicht zuruecknehmen.
  Future<void> _leereChat(String id) async {
    final ja = await showDialog<bool>(
      context: context,
      builder: (ctx) => Rueckfrage(
        warnend: true,
        key: const ValueKey('leeren-frage'),
        backgroundColor: p.surf,
        scrollable: true,
        title: Text(t('n_zeit.leerenFrage'),
            style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
        content: Text(t(st.istNotizen(id) ? 'n_zeit.leerenNotizen' : 'n_zeit.leerenText'),
            style: mono(size: 12.5, color: p.muted, height: 1.5)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('cancel'))),
          TextButton(
              key: const ValueKey('leeren-ja'),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(t('n_zeit.leerenJa'))),
        ],
      ),
    );
    if (ja != true) return;
    await st.leereChat(id);
    if (!mounted || chat != id) return;
    // Worauf geantwortet oder was bearbeitet wurde, gibt es nicht mehr.
    setState(_verwirfBezug);
  }
}
