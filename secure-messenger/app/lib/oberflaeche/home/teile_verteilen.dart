// teile_verteilen.dart — die Teile der zwoelf Woerter an Vertraute geben und
// beim Wiederherstellen erkennen, was davon da ist.
//
// Teil von home.dart (part). Erzeugt werden sie in wiederherstellung.dart
// (_erzeugeTeile), dort steht auch die frische Anmeldung davor.
//
// WARUM MIT NACHFRAGE UND NAMEN: bis 22.12.2026 ging ein Teil mit einem Tipp
// hinaus, ohne dass danach irgendwo stand, an wen. Wer sich vertat, gab zwei
// Teile derselben Person, und wer nach dem ersten aufhoerte, glaubte sich
// abgesichert, obwohl damit niemand helfen kann.
part of '../home.dart';

/// Die Teile in einem eingefuegten Text. [kaputt]: wie viele Stuecke wie ein
/// Teil anfangen, sich aber nicht lesen lassen.
({List<Teil> gut, int kaputt}) teileImText(String text) {
  final gut = <Teil>[];
  var kaputt = 0;
  final stuecke = text.split(RegExp(r'(?=BITDM-TEIL)', caseSensitive: false));
  for (final s in stuecke) {
    if (!s.toUpperCase().startsWith('BITDM-TEIL')) continue;
    Teil? teil;
    try {
      teil = Teil.ausText(s);
    } on TeilgeheimnisException {
      // DIE GANZE NACHRICHT EINGEFUEGT: hinter dem Teil steht dann noch der
      // Satz der naechsten. Der Teil selbst ist ein Stueck ohne Leerzeichen.
      try {
        teil = Teil.ausText(RegExp(r'^[A-Za-z0-9\-]+').stringMatch(s) ?? '');
      } on TeilgeheimnisException {
        kaputt++;
      }
    }
    if (teil != null && !gut.contains(teil)) gut.add(teil);
  }
  return (gut: gut, kaputt: kaputt);
}

/// Wer einen Teil bekam, und in welcher Nachricht.
typedef _TeilWeg = ({String an, String? nachricht});

extension _TeileVerteilen on _HomeState {
  /// Ob im Eingabefeld Teile stehen statt der zwoelf Woerter.
  bool get _teileImFeld => phraseCtl.text.toUpperCase().contains('BITDM-TEIL');

  /// "2 / 3 Teile" neben dem Eingabefeld.
  String get _teileZaehler {
    final gut = teileImText(phraseCtl.text).gut;
    return t('n_notfall.teileZaehler')
        .replaceFirst('{n}', '${gut.length}')
        .replaceFirst('{k}', gut.isEmpty ? '?' : '${gut.first.schwelle}');
  }

  /// Warum die Teile im Feld die Woerter noch nicht ergeben — mit dem, was
  /// schon da ist, und dem, was fehlt.
  String _teileFehler() {
    final (:gut, :kaputt) = teileImText(phraseCtl.text);
    final erkannt = gut.isEmpty
        ? null
        : t('n_notfall.teileFehlen')
            .replaceFirst('{liste}', ([for (final x in gut) x.x]..sort()).join(', '))
            .replaceFirst('{m}', '${math.max(0, gut.first.schwelle - gut.length)}');
    if (kaputt > 0) return [t('n_notfall.teilKaputt'), ?erkannt].join(' ');
    final eineZerlegung = {for (final x in gut) x.gruppenId.join('.')}.length == 1;
    if (!eineZerlegung) return t('n_notfall.teileFremd');
    if (gut.length < gut.first.schwelle) return erkannt!;
    return t('n_notfall.teileFremd');
  }

  /// Zeigt die [teile] zum Verteilen. Wer schliesst, bevor es [k] sind, wird
  /// einmal gefragt, ob er weitermachen will.
  Future<void> _verteileTeile(List<Teil> teile, int k) async {
    // Nummer -> ALLE, die ihn bekamen. Bis 25.12.2026 stand hier nur der letzte:
    // wer Teil 1 erst an Ben und dann an Cleo gab, bekam bei Teil 2 an Ben keine
    // Warnung mehr. Nur fuer dieses Blatt: aufgeschrieben wird nirgends, wer
    // einen Teil hat. Das waere eine Liste der Leute, die man fragen muss.
    final gesendet = <int, List<_TeilWeg>>{};
    final kopiert = <int>{};
    int verteilt() => {...gesendet.keys, ...kopiert}.length;

    while (true) {
      await zeigeBlatt<void>(
        context: context,
        isScrollControlled: true,
        builder: (ctx) => StatefulBuilder(
          // Kopieren und Senden dauern. Ist das Blatt bis dahin zu, wird nur
          // noch gemerkt und nichts mehr gezeichnet.
          builder: (ctx, neu) => ListenableBuilder(
            // "Wartet" wird zu "Gesendet", sobald der Teil hinausging.
            listenable: st,
            builder: (_, _) => _teileBlatt(teile, k, gesendet, kopiert, verteilt(), (tun) {
              tun();
              if (ctx.mounted) neu(() {});
            }),
          ),
        ),
      );
      // Gesperrt oder geloescht: dann hat es niemand geschlossen.
      if (!mounted || st.gesperrt || !st.hatIdentitaet) return;
      if (verteilt() == 0 || verteilt() >= k) return;
      final weiter = await showDialog<bool>(
        context: context,
        builder: (ctx) => Rueckfrage(
          key: const ValueKey('teile-zu-wenige'),
          title: Text(t('n_notfall.teileZuWenigTitel')),
          content: SingleChildScrollView(
            child: Text(
                t('n_notfall.teileZuWenigText')
                    .replaceFirst('{n}', '${verteilt()}')
                    .replaceFirst('{k}', '$k'),
                style: mono(size: 12.5, color: p.muted, height: 1.5)),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(t('n_notfall.teileSchliessen'))),
            TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(t('n_notfall.teileWeiter'))),
          ],
        ),
      );
      if (weiter != true || !mounted) return;
    }
  }

  /// Was neben einem verschickten Teil steht. OHNE NETZ LIEGT ER NOCH HIER, und
  /// bis 25.12.2026 stand trotzdem "Gesendet an …" da.
  String _teilStand(_TeilWeg g) {
    return t(_teilWartet(g) ? 'n_notfall.teilWartet' : 'n_notfall.teilBei')
        .replaceFirst('{name}', kontaktEinzeilig(g.an));
  }

  bool _teilWartet(_TeilWeg g) =>
      st.verbindung != ConnectionState.online &&
      st.verlaufVon(g.an).any((m) => m.id == g.nachricht && !m.status.istDraussen);

  Widget _teileBlatt(List<Teil> teile, int k, Map<int, List<_TeilWeg>> gesendet,
      Set<int> kopiert, int verteilt, void Function(void Function()) neu) {
    final n = teile.length;
    final kontakte = st.schreibbareKontakte.where((x) => !st.istNotizen(x.id)).length;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t('trustSheetTitle').replaceFirst('{k}', '$k').replaceFirst('{n}', '$n'),
              style: mono(size: 14, weight: FontWeight.w600, color: p.ink, height: 1.4)),
          const SizedBox(height: 6),
          Text(t('trustWarn').replaceFirst('{k}', '$k'),
              style: mono(size: 11.5, color: p.tintInk, height: 1.5)),
          const SizedBox(height: 10),
          Text(
              t('n_notfall.teileStand')
                  .replaceFirst('{n}', '$verteilt')
                  .replaceFirst('{von}', '$n')
                  .replaceFirst('{k}', '$k'),
              key: const ValueKey('teile-stand'),
              style: mono(
                  size: 12,
                  weight: FontWeight.w600,
                  color: verteilt >= k ? p.accLight : p.ink,
                  height: 1.5)),
          if (kontakte < k) ...[
            const SizedBox(height: 8),
            _hinweisKasten(t('n_notfall.teileKontakte').replaceFirst('{c}', '$kontakte')),
          ],
          const SizedBox(height: 12),
          for (var i = 0; i < n; i++)
            Container(
              key: ValueKey('teil-$i'),
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: _deko(
                  color: p.surf2, borderRadius: BorderRadius.circular(8), border: Border.all(color: p.line)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${t('trustPart')} ${i + 1} / $n',
                    style: mono(size: 10, weight: FontWeight.w600, color: p.dim, spacing: 1)),
                for (final stand in [
                  for (final g in gesendet[i] ?? const <_TeilWeg>[]) _teilStand(g),
                  if (gesendet[i] == null && kopiert.contains(i)) t('n_notfall.teilKopiert'),
                ]) ...[
                  const SizedBox(height: 3),
                  Text(stand,
                      style: mono(size: 11.5, weight: FontWeight.w600, color: p.accLight, height: 1.4)),
                ],
                const SizedBox(height: 4),
                SelectableText(teile[i].alsText(), style: mono(size: 11, color: p.ink, height: 1.5)),
                const SizedBox(height: 8),
                _knopfPaar(
                  outlineBtn(t('copy'), () async {
                    // Derselbe Weg wie fuer die ganzen Woerter (als sensibel
                    // markiert, aus dem Verlauf heraus), nur mit der
                    // kuerzeren Frist, die hier schon immer galt.
                    final ok = await GeheimeAblage.kopiere(teile[i].alsText(), frist: ablageFrist);
                    _hinweis(t(ok ? 'copiedSecret' : 'copySecretFailed'));
                    if (ok && mounted) neu(() => kopiert.add(i));
                  }, padding: const EdgeInsets.all(8)),
                  outlineBtn(t('trustSend'), () async {
                    final ziel = await _sendeTeil(teile[i], i, k, gesendet);
                    if (ziel == null || !mounted) return;
                    // Noch einmal an dieselbe Person: es zaehlt die neue Nachricht.
                    neu(() => (gesendet[i] ??= [])
                      ..removeWhere((g) => g.an == ziel.an)
                      ..add(ziel));
                  }, accent: false, padding: const EdgeInsets.all(8)),
                ),
              ]),
            ),
        ]),
      ),
    );
  }

  /// Schickt einen Teil verschluesselt an einen Kontakt, nach einer Nachfrage
  /// mit Namen. Gibt den Kontakt und die Nachricht zurueck, oder null, wenn
  /// nichts hinausging.
  Future<_TeilWeg?> _sendeTeil(
      Teil teil, int i, int k, Map<int, List<_TeilWeg>> gesendet) async {
    final kandidaten = st.schreibbareKontakte.where((x) => !st.istNotizen(x.id)).toList();
    if (kandidaten.isEmpty) {
      _hinweis(t('trustNoContacts'));
      return null;
    }
    String? schon(String id) {
      final nummern = [
        for (final e in gesendet.entries)
          if (e.key != i && e.value.any((g) => g.an == id)) '${e.key + 1}',
      ];
      return nummern.isEmpty ? null : nummern.join(', ');
    }

    final ziel = await showDialog<String>(
      context: context,
      builder: (ctx) => Auswahl(
        title: Text(t('trustSend')),
        children: [
          for (final x in kandidaten)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, x.id),
              child: Text(
                  schon(x.id) == null
                      ? kontaktEinzeilig(x.id)
                      : '${kontaktEinzeilig(x.id)} · ${t('trustPart')} ${schon(x.id)}',
                  style: mono(size: 13, color: p.ink, height: 1.4)),
            ),
        ],
      ),
    );
    if (ziel == null || !mounted) return null;
    final name = kontaktEinzeilig(ziel);
    final ja = await showDialog<bool>(
      context: context,
      builder: (ctx) => Rueckfrage(
        key: const ValueKey('teil-frage'),
        title: Text(t('n_notfall.teilFrage')
            .replaceFirst('{i}', '${i + 1}')
            .replaceFirst('{name}', name)),
        content: SingleChildScrollView(
          child: Text(
              t(schon(ziel) == null ? 'n_notfall.teilFrageText' : 'n_notfall.teilSchon')
                  .replaceFirst('{name}', name)
                  .replaceFirst('{j}', schon(ziel) ?? '')
                  .replaceFirst('{k}', '$k'),
              style: mono(size: 12.5, color: p.muted, height: 1.5)),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('cancel'))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(t('n_notfall.teilSenden'))),
        ],
      ),
    );
    if (ja != true || !mounted) return null;
    // GEHEIM: nach der Zustellung aus dem eigenen Verlauf geschwaerzt und
    // nicht an die eigenen Zweitgeraete gespiegelt — sonst laegen alle Teile
    // hier im Klartext, und die frische Anmeldung vor "Teile erzeugen" waere
    // mit einem Blick in den Verlauf umgangen.
    final ging = await st.senden(ziel, '${t('trustMsg')}\n\n${teil.alsText()}', geheim: true);
    if (!ging) {
      _hinweis(t('n_pcstart.teilNicht'));
      return null;
    }
    final weg = (
      an: ziel,
      nachricht: st.verlaufVon(ziel).where((m) => m.isMine).lastOrNull?.id,
    );
    final wartet = _teilWartet(weg);
    _hinweis(t(wartet ? 'n_notfall.teilWartetSatz' : 'trustSent'),
        dauer: Duration(seconds: wartet ? 5 : 2));
    return weg;
  }
}
