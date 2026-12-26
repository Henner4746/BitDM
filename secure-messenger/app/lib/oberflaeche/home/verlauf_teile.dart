// verlauf_teile.dart — woraus die Liste der Nachrichten besteht: Tageszeilen,
// die Linie "Neue Nachrichten", graue Hinweise, Blasen und der Knopf nach
// unten.
//
// Teil von home.dart (part). Wie die Liste laeuft, haelt und springt, steht in
// verlaufsliste.dart; hier steht nur, was darin vorkommt.
part of '../home.dart';

extension _VerlaufTeile on _HomeState {
  /// Der Verlauf von [cid]. [kopf] steht ueber der aeltesten Nachricht.
  ///
  /// [rand] und [knopf] nur, wo die Liste unter Leisten durchlaeuft
  /// (apple_chat.dart).
  Widget verlaufsFlaeche(String cid, List<Message> list, Widget kopf,
      {EdgeInsets rand = const EdgeInsets.all(17),
      Widget Function(int neue, VoidCallback nachUnten)? knopf}) {
    final sprung = st.sprung;
    return NachrichtenReihe(child: Verlaufsliste(
      // JE UNTERHALTUNG EINE EIGENE: beim Wechsel faengt sie unten an und
      // weiss nichts mehr von der vorigen.
      key: ValueKey('verlauf-$cid'),
      eintraege: _verlaufseintraege(cid, list),
      kopf: kopf,
      knopf: knopf ?? _nachUntenKnopf,
      rand: rand,
      leuchtfarbe: p.tintLine,
      mitlaufen: st.einstellungen.autoScroll,
      eigene: _selbstGeschrieben,
      eigeneGezeigt: () => _selbstGeschrieben = false,
      ansEnde: _ansEndeNr,
      hatAeltere: st.hatAeltere(cid),
      holeAeltere: () => unawaited(st.ladeAeltere(cid)),
      sprung: sprung == null || sprung.chatId != cid
          ? null
          : (nachrichtId: sprung.nachrichtId, nr: sprung.nr),
      zumNeuen: sprung?.zumNeuen ?? false,
      sprungGenommen: st.sprungGenommen,
    ));
  }

  List<Verlaufseintrag> _verlaufseintraege(String cid, List<Message> list) {
    // GRAUE ZEILEN IN GRUPPEN: wer dazukam, ging, entfernt wurde.
    final hinweise = gruppenHinweiseFuer(cid, list);
    final offen = _zustellhinweiseIn(cid, list);
    final neuAb = st.neuAb[cid];
    final heute = _tagVon(DateTime.now());
    // Der Tag der letzten Tageszeile.
    DateTime? tag;

    /// Die Tageszeile vor [zeit], falls dort ein neuer Tag anfaengt.
    ///
    /// DIE TAGE LAUFEN NUR VORWAERTS. Sortiert ist nach dem Eintreffen, und
    /// eine Nachricht, die einen Tag beim Relay lag, stuende sonst unter
    /// einem zweiten "Gestern" mitten in heute. Und eine Uhr, die vorgeht,
    /// macht hier keinen neuen Tag auf. Was nicht zur Zeile darueber passt,
    /// traegt sein Datum selbst ([_zeitImTag]).
    Widget? neuerTag(DateTime zeit) {
      final d = _tagVon(zeit);
      final bisher = tag;
      if (d.isAfter(heute) || (bisher != null && !d.isAfter(bisher))) return null;
      tag = d;
      return _tageszeile(d, heute);
    }

    List<Widget> grau(List<GruppenHinweis> zeilen) => [
          for (final h in zeilen) ...[
            ?neuerTag(h.zeit),
            gruppenHinweisZeile(h, zeit: _zeitImTag(h.zeit, tag)),
          ],
        ];

    final eintraege = <Verlaufseintrag>[];
    for (var i = 0; i < list.length; i++) {
      final m = list[i];
      final letzte = i == list.length - 1;
      final davor = [
        ...grau(hinweise[i]),
        // Eine geplante traegt die Zeit, zu der sie hinausgeht; sie steht aber
        // da, wo sie geschrieben wurde.
        if (m.geplantFuer == null) ?neuerTag(m.timestamp),
        if (m.id == neuAb && !m.isMine) _neueLinie(),
      ];
      final zeit = _zeitImTag(m.timestamp, tag);
      final danach = [
        if (letzte) ...grau(hinweise[list.length]),
        // Ganz unten, weil es die neueste "Nachricht" ist.
        if (letzte && st.schwebenderChat == cid)
          KeyedSubtree(key: const ValueKey('versand-karte'), child: schwebenderAnhang()),
      ];
      eintraege.add(Verlaufseintrag(
        // Eine Kennung ist nur zusammen mit dem Absender eindeutig.
        schluessel: '${m.senderId}/${m.id}',
        nachrichtId: m.id,
        fremd: !m.isMine,
        // IMMER DIESELBE HUELLE, auch ohne Tageszeile: verschwindet die Linie
        // "Neue Nachrichten", baute Flutter die Blase sonst neu, und ein
        // aufgedeckter Spoiler ginge wieder zu.
        baue: (_) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ...davor,
          KeyedSubtree(
              key: const ValueKey('blase'), child: msgBubble(cid, m, i, zeit: zeit)),
          if (offen[m.id] case final h?) _zustellhinweisZeile(m.id, h),
          ...danach,
          ..._neuAnsage(cid, m),
        ]),
      ));
    }
    if (list.isEmpty) {
      final rest = [
        ...grau(hinweise.last),
        if (st.schwebenderChat == cid)
          KeyedSubtree(key: const ValueKey('versand-karte'), child: schwebenderAnhang()),
      ];
      if (rest.isNotEmpty) {
        eintraege.add(Verlaufseintrag(
            schluessel: '~leer',
            baue: (_) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch, children: rest)));
      }
    }
    return eintraege;
  }

  /// Der Kalendertag in Ortszeit, als Mitternacht UTC — damit Tage sich
  /// vergleichen lassen, ohne dass die Sommerzeit dazwischenkommt.
  static DateTime _tagVon(DateTime zeit) {
    final l = zeit.toLocal();
    return DateTime.utc(l.year, l.month, l.day);
  }

  /// Die Uhrzeit — oder mit Datum, wenn [zeit] nicht an dem Tag liegt, der als
  /// letzter darueber steht.
  String _zeitImTag(DateTime zeit, DateTime? tag) {
    final l = zeit.toLocal();
    final hm = '${l.hour.toString().padLeft(2, '0')}:'
        '${l.minute.toString().padLeft(2, '0')}';
    if (tag == null || _tagVon(zeit) == tag) return hm;
    return '${l.day.toString().padLeft(2, '0')}.'
        '${l.month.toString().padLeft(2, '0')}. $hm';
  }

  /// "Heute", "Gestern" oder der ganze Tag — mit Jahr, sobald es ein anderes
  /// ist als das laufende.
  String _tagesname(DateTime tag, DateTime heute) {
    final vor = heute.difference(tag).inDays;
    if (vor == 0) return t('n_verlauf.heute');
    if (vor == 1) return t('n_verlauf.gestern');
    return t(tag.year == heute.year ? 'n_verlauf.tag' : 'n_verlauf.tagMitJahr')
        .replaceFirst('{w}', t('n_verlauf.wochentage').split('|')[tag.weekday - 1])
        .replaceFirst('{t}', '${tag.day}')
        .replaceFirst('{m}', t('n_verlauf.monate').split('|')[tag.month - 1])
        .replaceFirst('{j}', '${tag.year}');
  }

  Widget _tageszeile(DateTime tag, DateTime heute) => Padding(
        key: ValueKey('tag-${tag.toIso8601String().substring(0, 10)}'),
        padding: const EdgeInsets.only(top: 6, bottom: 12),
        child: Center(
          child: Semantics(
            container: true,
            header: true,
            child: Text(_tagesname(tag, heute),
                textAlign: TextAlign.center,
                style: mono(size: 11, weight: FontWeight.w600, color: p.muted, height: 1.4)),
          ),
        ),
      );

  /// Die Linie vor der ersten Nachricht, die beim Oeffnen neu war.
  Widget _neueLinie() => Padding(
        key: const ValueKey('neue-linie'),
        padding: const EdgeInsets.only(top: 4, bottom: 12),
        // Die Worte nehmen, was sie brauchen, die Striche den Rest. Als
        // Flexible bekam der Text einen festen Anteil, und was er davon nicht
        // brauchte, blieb rechts als Luecke stehen.
        child: LayoutBuilder(
          builder: (_, platz) => Row(children: [
            Expanded(child: Container(height: 1, color: p.tintLine)),
            Container(
              constraints: BoxConstraints(maxWidth: platz.maxWidth * 0.8),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Semantics(
                container: true,
                header: true,
                child: Text(t('n_verlauf.neue'),
                    textAlign: TextAlign.center,
                    style: mono(size: 11, weight: FontWeight.w600, color: p.accLight, height: 1.4)),
              ),
            ),
            Expanded(child: Container(height: 1, color: p.tintLine)),
          ]),
        ),
      );

  /// Der Knopf "nach unten", mit der Zahl der neuen Nachrichten.
  Widget _nachUntenKnopf(int neue, VoidCallback nachUnten) => Semantics(
        container: true,
        button: true,
        // Wer weiter oben liest, hoert hier, dass unten etwas Neues steht.
        liveRegion: neue > 0,
        label: neue == 0
            ? t('n_verlauf.nachUnten')
            : t(neue == 1 ? 'n_verlauf.nachUntenEine' : 'n_verlauf.nachUntenNeue')
                .replaceFirst('{n}', '$neue'),
        onTap: nachUnten,
        excludeSemantics: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            key: const ValueKey('nach-unten'),
            behavior: HitTestBehavior.opaque,
            onTap: nachUnten,
            child: Padding(
              // Damit die Trefferflaeche 48 Punkte gross ist.
              padding: const EdgeInsets.all(4),
              child: Container(
                height: 40,
                constraints: const BoxConstraints(minWidth: 40),
                padding: EdgeInsets.symmetric(horizontal: neue == 0 ? 0 : 13),
                decoration: _deko(
                    color: neue == 0 ? p.surf2 : p.accent,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: neue == 0 ? p.line : p.accent)),
                child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (neue > 0) ...[
                        Text(neue > 99 ? '99+' : '$neue',
                            key: const ValueKey('nach-unten-zahl'),
                            style: mono(size: 12, weight: FontWeight.w700, color: p.onAcc, height: 1)),
                        const SizedBox(width: 8),
                      ],
                      // Gezeichnet statt gesetzt: einen Pfeil nach unten hat
                      // nicht jede Schrift.
                      CustomPaint(
                          size: const Size(12, 7),
                          painter: _WinkelNachUnten(neue == 0 ? p.ink : p.onAcc)),
                    ]),
              ),
            ),
          ),
        ),
      );
}

class _WinkelNachUnten extends CustomPainter {
  const _WinkelNachUnten(this.farbe);

  final Color farbe;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(size.width / 2, size.height)
        ..lineTo(size.width, 0),
      Paint()
        ..color = farbe
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round);

  @override
  bool shouldRepaint(_WinkelNachUnten alt) => alt.farbe != farbe;
}
