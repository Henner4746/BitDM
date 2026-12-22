// gruppen.dart — Gruppen und Verteiler, Zustellung.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
part of '../home.dart';

extension _Gruppen on _HomeState {
  Widget gruppenZeile(Gruppe g) {
    final letzte = st.vorschauen[g.id]?.nachricht;
    final marken = [if (g.angeheftet) t('pinnedTag'), if (g.stumm) t('mutedTag')];
    final zeit = _zeilenZeit(g.id);
    // Mit dem Absender davor: "Lena: Bis gleich" (gruppen_mitglied.dart).
    final unterzeile = letzte != null
        ? auszugMitAbsender(g.id, letzte)
        : g.aktiv
            ? t('groupNew')
            : t(g.verlassen ? 'groupLeft' : 'n_gruppen.duEntfernt');
    // Wie eine Kontaktzeile (contactRow): ein Satz fuer die Vorlesefunktion,
    // mit der Zahl des Ungelesenen. Das InkWell darunter bringt das Antippen
    // und den Langdruck in diesen Knoten.
    return Semantics(
      container: true,
      button: true,
      selected: _offenDaneben(g.id) ? true : null,
      label: _zeilenAnsage(
          g.name,
          screen == 'chat' && chat == g.id ? 0 : st.ungelesenIn(g.id),
          unterzeile,
          zeit,
          marken),
      child: OhneBrowserMenue(child: InkWell(
      onTap: () => oeffneChat(g.id),
      onLongPress: () => unterhaltungMenue(g.id),
      onSecondaryTapUp: (d) => unterhaltungMenue(g.id, stelle: d.globalPosition),
      child: ExcludeSemantics(child: Container(
        color: _offenDaneben(g.id) ? p.surf2 : null,
        foregroundDecoration: _offenStreifen(g.id),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
        child: Row(children: [
          gruppenZeichen(g, 40),
          const SizedBox(width: 11),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(g.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: doto(size: 15, weight: FontWeight.w600, color: g.aktiv ? p.ink : p.dim, spacing: 0.8, height: 1.1)),
              const SizedBox(height: 3),
              Text(unterzeile,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: mono(size: 12, color: p.dim)),
            ]),
          ),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(zeit, style: mono(size: 10.5, color: p.dim)),
            if ((screen == 'chat' && chat == g.id ? 0 : st.ungelesenIn(g.id)) > 0) ...[
              const SizedBox(height: 5),
              ungelesenMarke(st.ungelesenIn(g.id)),
            ],
            if (marken.isNotEmpty) ...[
              const SizedBox(height: 4),
              Row(mainAxisSize: MainAxisSize.min, children: [
                for (final mk in marken) Padding(padding: const EdgeInsets.only(left: 4), child: marke(mk)),
              ]),
            ],
          ]),
        ]),
      )),
      )),
    );
  }

  /// "1 Mitglied", "3 Mitglieder". Bis 2.2.0 stand auch bei einem "1 Mitglieder".
  String _mitgliederZahl(int n) => n == 1
      ? t('n_dialoge.mitgliedEins')
      : t('n_dialoge.mitgliederViele').replaceFirst('{n}', '$n');

  /// Eine Zeile fuer eine Verteilerliste — Antippen oeffnet das Schreibblatt.
  Widget verteilerZeile(Verteiler v) => InkWell(
        key: ValueKey('verteiler-${v.id}'),
        onTap: () => verteilerBlatt(v),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
          child: Row(children: [
            Container(
              width: 40, height: 40, alignment: Alignment.center,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: p.tintLine)),
              // Nur Bild: vorgelesen werden die Texte daneben.
              child: ExcludeSemantics(
                  child: Text('⇉', style: TextStyle(fontSize: 18, color: p.accLight, height: 1))),
            ),
            const SizedBox(width: 11),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(v.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: doto(size: 14, weight: FontWeight.w600, color: p.ink, spacing: 0.8)),
              const SizedBox(height: 3),
              Text('${t('listTag')} · ${_mitgliederZahl(v.mitglieder.length)}',
                  style: mono(size: 11.5, color: p.muted)),
            ])),
          ]),
        ),
      );

  /// Schreiben an eine Verteilerliste — und die Liste loeschen.
  void verteilerBlatt(Verteiler v) {
    final text = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(ctx).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(v.name, style: doto(size: 18, weight: FontWeight.w600, color: p.ink)),
          const SizedBox(height: 4),
          Text(t('listExplain'), style: mono(size: 11, color: p.dim, height: 1.5)),
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final m in v.mitglieder) marke(kontaktTitel(m)),
          ]),
          const SizedBox(height: 12),
          Container(
            constraints: const BoxConstraints(minHeight: Masse.eingabeHoehe),
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(color: p.surf2, borderRadius: BorderRadius.circular(Masse.eingabeRund), border: Border.all(color: p.line)),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
            child: TextField(
              key: const ValueKey('verteiler-text'),
              controller: text,
              minLines: 1, maxLines: 5,
              enableIMEPersonalizedLearning: false,
              style: mono(size: 13.5, color: p.ink),
              decoration: InputDecoration(border: InputBorder.none, hintText: t('message'),
                  hintStyle: mono(size: 13.5, color: p.dim)),
            ),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: outlineBtn(t('listDelete'), () async {
              Navigator.pop(ctx);
              await st.loescheVerteiler(v.id);
            }, accent: false, padding: const EdgeInsets.all(10))),
            const SizedBox(width: 8),
            Expanded(child: outlineBtn(t('send'), () async {
              final r = await st.sendeAnVerteiler(v.id, text.text);
              if (ctx.mounted) Navigator.pop(ctx);
              // Auch die, bei denen es scheiterte — sonst hielt man die Liste
              // fuer erledigt, waehrend die Haelfte nichts bekam.
              _hinweis(r.fehlgeschlagen == 0
                  ? t('listSent').replaceFirst('{n}', '${r.gesendet}')
                  : t('listSentFailed')
                      .replaceFirst('{n}', '${r.gesendet}')
                      .replaceFirst('{f}', '${r.fehlgeschlagen}'));
            }, padding: const EdgeInsets.all(10))),
          ]),
        ]),
      ),
    ).whenComplete(() => _entsorgeNachDemSchliessen([text]));
  }

  /// Eine Verteilerliste anlegen. [vorauswahl] kreuzt vorab an — etwa die
  /// Mitglieder einer vollen Gruppe, aus deren Blatt man hierher kommt; wer
  /// davon kein aktiver Kontakt ist, steht ohnehin nicht zur Wahl.
  Future<void> _legeVerteilerAnDialog({Iterable<String> vorauswahl = const []}) async {
    final name = TextEditingController();
    String? fehler;
    final kandidaten = st.aktiveKontakte.where((k) => !st.istNotizen(k.id)).toList();
    final gewaehlt = <String>{
      for (final k in kandidaten)
        if (vorauswahl.contains(k.id)) k.id,
    };
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, neu) => AlertDialog(
          title: Text(t('listCreate')),
          content: SizedBox(
            width: 320,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t('listExplain'), style: mono(size: 11, color: p.dim, height: 1.5)),
                const SizedBox(height: 4),
                Text(t('gruppen_verwaltung.verteilerGrenze'),
                    style: mono(size: 11, color: p.dim, height: 1.5)),
                TextField(controller: name, maxLength: Gruppe.maxName, enableIMEPersonalizedLearning: false,
                    style: mono(size: 13, color: p.ink),
                    decoration: InputDecoration(hintText: t('listName'), counterText: '', hintStyle: mono(size: 13, color: p.dim))),
                const SizedBox(height: 6),
                if (kandidaten.isEmpty)
                  Text(t('groupNoContacts'), style: mono(size: 12, color: p.muted)),
                for (final k in kandidaten)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: gewaehlt.contains(k.id),
                    onChanged: (v) => neu(() => v == true ? gewaehlt.add(k.id) : gewaehlt.remove(k.id)),
                    title: Text(kontaktTitel(k.id), style: mono(size: 12, color: p.ink)),
                    subtitle: kurzIdUntertitel(k.id),
                  ),
                if (fehler != null) Text(fehler!, style: mono(size: 11.5, color: p.tintInk)),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('cancel'))),
            TextButton(
              onPressed: () async {
                if (name.text.trim().isEmpty || gewaehlt.isEmpty) {
                  neu(() => fehler = t('listInvalid'));
                  return;
                }
                // SAGEN STATT ABSCHNEIDEN. AppState.legeVerteilerAn nimmt
                // nur die ersten 50; wer mehr ankreuzte, verlor den Rest,
                // ohne es zu erfahren.
                if (gewaehlt.length > Verteiler.maxMitglieder) {
                  neu(() => fehler = t('gruppen_verwaltung.verteilerZuViele'));
                  return;
                }
                Navigator.pop(ctx);
                await st.legeVerteilerAn(name.text, gewaehlt.toList());
              },
              child: Text(t('actCreate')),
            ),
          ],
        ),
      ),
    );
    _entsorgeNachDemSchliessen([name]);
  }

  Future<void> _legeGruppeAnDialog() async {
    final name = TextEditingController();
    final gewaehlt = <String>{};
    String? fehler;
    final kandidaten = st.aktiveKontakte.where((k) => !st.istNotizen(k.id)).toList();
    await showDialog<void>(
      context: context,
      builder: (ctx) => _fragtVorVerwerfen(
        leer: () => name.text.trim().isEmpty && gewaehlt.isEmpty,
        child: StatefulBuilder(
        builder: (ctx, neu) => AlertDialog(
          backgroundColor: p.surf,
          title: Text(t('groupCreate'), style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
          content: SizedBox(
            width: 320,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                TextField(controller: name, maxLength: Gruppe.maxName, enableIMEPersonalizedLearning: false,
                    style: mono(size: 13, color: p.ink),
                    decoration: InputDecoration(hintText: t('groupName'), counterText: '', hintStyle: mono(size: 13, color: p.dim))),
                const SizedBox(height: 6),
                if (kandidaten.isEmpty)
                  Text(t('groupNoContacts'), style: mono(size: 12, color: p.muted)),
                for (final k in kandidaten)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: gewaehlt.contains(k.id),
                    onChanged: (v) => neu(() => v == true ? gewaehlt.add(k.id) : gewaehlt.remove(k.id)),
                    title: Text(kontaktTitel(k.id), style: mono(size: 12, color: p.ink)),
                    subtitle: kurzIdUntertitel(k.id),
                  ),
                if (fehler != null) Text(fehler!, style: mono(size: 11.5, color: p.tintInk)),
                // Die Grenze von 20 und der Weg darueber hinaus — HIER, wo
                // man an sie stoesst, und nicht erst in der Fehlermeldung.
                const SizedBox(height: 8),
                Text(t('gruppen_verwaltung.verteilerKurz'),
                    key: const ValueKey('gruppe-neu-verteiler-hinweis'),
                    style: mono(size: 10.5, color: p.dim, height: 1.5)),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('cancel'))),
            TextButton(
              onPressed: () async {
                if (name.text.trim().isEmpty || gewaehlt.isEmpty ||
                    gewaehlt.length + 1 > Gruppe.maxMitglieder) {
                  neu(() => fehler = t('groupInvalid'));
                  return;
                }
                Navigator.pop(ctx);
                final id = await st.legeGruppeAn(name.text, gewaehlt.toList());
                if (mounted) oeffneChat(id);
              },
              child: Text(t('actCreate')),
            ),
          ],
        ),
      )),
    );
    _entsorgeNachDemSchliessen([name]);
  }

  /// Das Blatt einer Gruppe: Mitglieder, und fuer den Admin Hinzufuegen,
  /// Entfernen, Umbenennen und Wiederaufnehmen. Fuer alle Anheften, Stumm,
  /// Frist und Austreten.
  ///
  /// ES HOERT AUF DEN ZUSTAND (ListenableBuilder statt StatefulBuilder):
  /// Entfernen, Wiederaufnehmen, Anheften und die Frist kommen ueber den Kern
  /// zurueck, und das Blatt zeigt sie, sobald sie da sind — nicht erst nach
  /// dem naechsten Oeffnen.
  void gruppenBlatt(String gid) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.surf,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
      builder: (ctx) => ListenableBuilder(listenable: st, builder: (ctx, _) {
        final g = st.gruppeZu(gid);
        if (g == null) return const SizedBox.shrink();
        final admin = g.admin == st.meineAdresse && g.aktiv;
        // NUR DER ADMIN SIEHT DIE AUSGETRETENEN. Nur er kann sie wieder
        // aufnehmen, und nur bei ihm ist die Liste sicher vollstaendig: bei
        // ihm laeuft jeder Austritt durch, bei den anderen kann der neue
        // Stand des Admins vor dem Austritt ankommen.
        final ausgetreten = admin ? st.ausgetreteneIn(gid) : const <String>[];
        final voll = g.mitglieder.length >= Gruppe.maxMitglieder;
        final wartende = st.wartendeIn(gid);
        return SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                h2(g.name, size: 20),
                const SizedBox(height: 4),
                Text('${g.mitglieder.length} / ${Gruppe.maxMitglieder} ${t('groupMembers')}',
                    style: mono(size: 11, color: p.dim)),
                const SizedBox(height: 10),
                for (final m in g.mitglieder)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      Expanded(child: _mitgliedAntippbar(m, Row(children: [
                      Identicon(m, 24, avp, 6),
                      const SizedBox(width: 8),
                      // Mit Spitznamen: der Name, die Kurz-ID darunter.
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(
                              st.istNotizen(m) ? t('groupYou') : kontaktTitel(m),
                              maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: mono(size: 12, color: p.ink)),
                          if (!st.istNotizen(m)) ...kurzIdUnterName(m, size: 10),
                          if (wartende.containsKey(m))
                            Text(t('n_gruppen.wartet'),
                                key: ValueKey('gruppe-wartet-$m'),
                                style: mono(size: 10.5, color: p.muted, height: 1.4)),
                        ]),
                      ),
                      if (m == g.admin) Text(t('groupAdmin'), style: mono(size: 10, color: p.accLight)),
                      ]))),
                      // EIN KNOPF MIT TEXT UND RUECKFRAGE. Hier stand ein "×",
                      // das ohne Frage sofort entfernte — direkt neben dem
                      // Namen, mit dem man die Zeile eigentlich nur lesen
                      // wollte (Erstnutzer-Bewertung vom 20.12.2026).
                      if (admin && m != st.meineAdresse)
                        TextButton(
                          key: ValueKey('gruppe-entfernen-$m'),
                          onPressed: () => _entferneNachRueckfrage(gid, m),
                          child: Text(t('gruppen_verwaltung.entfernen'),
                              style: mono(size: 11, color: p.muted)),
                        ),
                    ]),
                  ),
                if (wartende.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(t('n_gruppen.wartetErklaerung'),
                      key: const ValueKey('gruppe-wartet-erklaerung'),
                      style: mono(size: 11, color: p.dim, height: 1.5)),
                ],
                if (ausgetreten.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  label6(t('gruppen_verwaltung.ausgetreten')),
                  for (final a in ausgetreten)
                    Padding(
                      key: ValueKey('ausgetreten-$a'),
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(children: [
                        Expanded(child: _mitgliedAntippbar(a, Row(children: [
                        Identicon(a, 24, avp, 6),
                        const SizedBox(width: 8),
                        // Wie bei den Mitgliedern: der Spitzname, die
                        // Kurz-ID darunter (spitznamen.dart).
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(kontaktTitel(a),
                                maxLines: 1, overflow: TextOverflow.ellipsis,
                                style: mono(size: 12, color: p.muted)),
                            ...kurzIdUnterName(a, size: 10),
                          ]),
                        ),
                        ]))),
                        // Aufnehmen laesst der Kern nur aktive Kontakte — wer
                        // keiner mehr ist, bekommt keinen Knopf, der dann
                        // nichts taete, sondern einen Satz, warum nicht.
                        if (st.aktiveKontakte.any((k) => k.id == a))
                          TextButton(
                            key: ValueKey('gruppe-wieder-$a'),
                            onPressed: voll ? null : () => _nimmWiederAufNachRueckfrage(gid, a),
                            child: Text(t('gruppen_verwaltung.wiederAufnehmen'),
                                style: mono(size: 11, color: voll ? p.dim : p.accLight)),
                          )
                        else
                          Text(t('gruppen_verwaltung.keinKontakt'),
                              style: mono(size: 10.5, color: p.dim)),
                      ]),
                    ),
                ],
                const SizedBox(height: 10),
                if (admin) ...[
                  // VOLL HEISST NICHT ZU ENDE. Fuer Ankuendigungen an mehr
                  // Leute gibt es die Verteilerliste — bisher stand sie nur
                  // unten in der Chatliste, und wer an die 20 stiess, fand
                  // sie nicht.
                  if (voll) ...[
                    Text(t('gruppen_verwaltung.verteilerHinweis'),
                        key: const ValueKey('gruppe-verteiler-hinweis'),
                        style: mono(size: 11, color: p.muted, height: 1.5)),
                    const SizedBox(height: 8),
                    outlineBtn(t('listCreate'), () async {
                      Navigator.pop(ctx);
                      await _legeVerteilerAnDialog(vorauswahl: g.mitglieder);
                    }, padding: const EdgeInsets.all(10)),
                    const SizedBox(height: 6),
                  ] else ...[
                    outlineBtn(t('groupAdd'), () async {
                      Navigator.pop(ctx);
                      await _fuegeMitgliederHinzuDialog(gid);
                    }, padding: const EdgeInsets.all(10)),
                    const SizedBox(height: 6),
                  ],
                  outlineBtn(t('groupRename'), () async {
                    Navigator.pop(ctx);
                    await _benenneGruppeDialog(gid);
                  }, accent: false, padding: const EdgeInsets.all(10)),
                  const SizedBox(height: 6),
                ],
                ..._gruppenEinstellungen(g),
                if (g.aktiv)
                  outlineBtn(t('groupLeave'), () async {
                    Navigator.pop(ctx);
                    await _verlasseGruppeNachRueckfrage(gid);
                  }, accent: false, padding: const EdgeInsets.all(10))
                else
                  outlineBtn(t('n_gruppen.loeschen'), () async {
                    Navigator.pop(ctx);
                    await _loescheGruppeNachRueckfrage(gid);
                  }, accent: false, padding: const EdgeInsets.all(10)),
              ]),
            ),
          ),
        );
      }),
    );
  }

  /// Anheften, Stumm und Frist einer Gruppe — dasselbe wie im Menue am
  /// langen Druck, aber dort, wo man ohnehin nach der Gruppe sieht. Den
  /// langen Druck findet ein Erstnutzer nicht.
  ///
  /// Stumm gilt nur auf diesem Geraet, Anheften auf allen eigenen
  /// (MessengerCore.setzeOrdnung). Die Frist reist mit jeder eigenen Nachricht mit, darum
  /// nur in einer Gruppe, in der man noch schreiben kann.
  List<Widget> _gruppenEinstellungen(Gruppe g) => [
        const SizedBox(height: 8),
        label6(t('gruppen_verwaltung.einstellungen')),
        KeyedSubtree(
          key: const ValueKey('gruppe-anheften'),
          child: toggleRow(t('pin'), t('gruppen_verwaltung.anheftenSub'), g.angeheftet,
              () => unawaited(st.setzeOrdnung(g.id, angeheftet: !g.angeheftet))),
        ),
        const SizedBox(height: 6),
        KeyedSubtree(
          key: const ValueKey('gruppe-stumm'),
          child: toggleRow(t('mute'), t('gruppen_verwaltung.stummSub'), g.stumm,
              () => unawaited(st.setzeOrdnung(g.id, stumm: !g.stumm))),
        ),
        if (g.aktiv) ...[
          const SizedBox(height: 12),
          label6(t('selfDestruct')),
          KeyedSubtree(
            key: const ValueKey('gruppe-frist'),
            child: segmented(
              ['std', 'off', '1h', '24h', '7d'],
              [t('chatFristStd'), t('off'), t('h1'), t('h24'), t('d7')],
              _fristSchluesselVon(g.fristSekunden),
              (v) => unawaited(st.setzeChatFrist(
                  g.id, v == 'std' ? null : (_fristen[v] ?? Duration.zero))),
            ),
          ),
          const SizedBox(height: 4),
          Text(t('gruppen_verwaltung.fristSub'), style: mono(size: 10.5, color: p.dim)),
        ],
        const SizedBox(height: 14),
      ];

  /// Dieselbe Einteilung wie im Verschluesselungsblatt (_chatFristSchluessel),
  /// nur aus der Gruppe statt aus einem Kontakt gelesen.
  String _fristSchluesselVon(int? s) {
    if (s == null) return 'std';
    if (s == 0) return 'off';
    if (s <= 3600) return '1h';
    if (s <= 86400) return '24h';
    return '7d';
  }

  /// Ein Mitglied entfernen — nach Rueckfrage, mit Name und Folgen.
  Future<void> _entferneNachRueckfrage(String gid, String mitglied) async {
    final g = st.gruppeZu(gid);
    if (g == null) return;
    final ja = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surf,
        title: Text(
            t('gruppen_verwaltung.entfernenFrage')
                .replaceFirst('{wer}', kontaktEinzeilig(mitglied)),
            style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
        content: Text(
            t('gruppen_verwaltung.entfernenText').replaceFirst('{gruppe}', g.name),
            style: mono(size: 12.5, color: p.muted, height: 1.5)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(t('cancel'))),
          TextButton(
              key: const ValueKey('gruppe-entfernen-ja'),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(t('gruppen_verwaltung.entfernen'))),
        ],
      ),
    );
    if (ja != true || !mounted) return;
    await st.entferneAusGruppe(gid, mitglied);
  }

  /// Jemanden, der selbst gegangen ist, wieder aufnehmen — nach Rueckfrage.
  ///
  /// Derselbe Weg wie "Mitglieder hinzufuegen" (AppState.fuegeZuGruppeHinzu):
  /// der Kern traegt die Aufnahmefassung ein, an der das Geraet des
  /// Zurueckgeholten erkennt, dass es wirklich wieder dazugehoert.
  Future<void> _nimmWiederAufNachRueckfrage(String gid, String wer) async {
    final ja = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surf,
        title: Text(
            t('gruppen_verwaltung.wiederFrage')
                .replaceFirst('{wer}', kontaktEinzeilig(wer)),
            style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
        content: Text(t('gruppen_verwaltung.wiederText'),
            style: mono(size: 12.5, color: p.muted, height: 1.5)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(t('cancel'))),
          TextButton(
              key: const ValueKey('gruppe-wieder-ja'),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(t('gruppen_verwaltung.wiederAufnehmen'))),
        ],
      ),
    );
    if (ja != true || !mounted) return;
    await st.fuegeZuGruppeHinzu(gid, [wer]);
  }

  /// Austreten — nach Rueckfrage.
  ///
  /// MIT RUECKFRAGE, weil es sich von hier aus nicht zuruecknehmen laesst:
  /// wieder hinein kommt man nur, wenn der Admin einen erneut hinzufuegt.
  /// Bis 22.11.2026 trat ein einziger Fehlgriff im Gruppenblatt sofort aus
  /// (QA-Bericht vom 18.11.2026).
  Future<void> _verlasseGruppeNachRueckfrage(String gid) async {
    final g = st.gruppeZu(gid);
    if (g == null) return;
    final ja = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surf,
        scrollable: true,
        title: Text(t('groupLeaveAsk'),
            style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
        content: Text(verlassenText(g),
            key: const ValueKey('gruppe-verlassen-text'),
            style: mono(size: 12.5, color: p.muted, height: 1.5)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(t('cancel'))),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(t('groupLeave'))),
        ],
      ),
    );
    if (ja != true || !mounted) return;
    await st.verlasseGruppe(gid);
  }

  Future<void> _fuegeMitgliederHinzuDialog(String gid) async {
    final g = st.gruppeZu(gid);
    if (g == null) return;
    final gewaehlt = <String>{};
    final kandidaten = st.aktiveKontakte
        .where((k) => !st.istNotizen(k.id) && !g.mitglieder.contains(k.id))
        .toList();
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, neu) => AlertDialog(
          backgroundColor: p.surf,
          title: Text(t('groupAdd'), style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
          content: SizedBox(
            width: 320,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (kandidaten.isEmpty)
                  Text(t('groupNoContacts'), style: mono(size: 12, color: p.muted)),
                for (final k in kandidaten)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: gewaehlt.contains(k.id),
                    onChanged: (v) => neu(() => v == true ? gewaehlt.add(k.id) : gewaehlt.remove(k.id)),
                    title: Text(kontaktTitel(k.id), style: mono(size: 12, color: p.ink)),
                    subtitle: kurzIdUntertitel(k.id),
                  ),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('cancel'))),
            TextButton(
              onPressed: () async {
                Navigator.pop(ctx);
                if (gewaehlt.isNotEmpty) await st.fuegeZuGruppeHinzu(gid, gewaehlt.toList());
              },
              child: Text(t('n_gruppen.hinzufuegen')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _benenneGruppeDialog(String gid) async {
    final name = TextEditingController(text: st.gruppeZu(gid)?.name ?? '');
    // EIN LEERER NAME WIRD GESAGT. Bis 22.12.2026 schloss sich das Fenster,
    // und die Gruppe hiess weiter wie vorher — ohne ein Wort.
    var fehlt = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, neu) => AlertDialog(
        backgroundColor: p.surf,
        scrollable: true,
        title: Text(t('groupRename'), style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(controller: name, maxLength: Gruppe.maxName, enableIMEPersonalizedLearning: false,
              style: mono(size: 13, color: p.ink)),
          if (fehlt)
            Semantics(
              liveRegion: true,
              child: Text(t('n_gruppen.nameFehlt'), style: mono(size: 11.5, color: p.tintInk, height: 1.5)),
            ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('cancel'))),
          TextButton(
            onPressed: () async {
              if (name.text.trim().isEmpty) {
                neu(() => fehlt = true);
                return;
              }
              Navigator.pop(ctx);
              await st.benenneGruppe(gid, name.text);
            },
            child: Text(t('actSave')),
          ),
        ],
      )),
    );
    _entsorgeNachDemSchliessen([name]);
  }

  // ═══════════════════════════════════════════════════════ Filter der Liste
  //
  // Alle · Ungelesen · Gruppen · ★. Nur eine Sicht, nichts wird verschoben —
  // und "ungelesen" folgt derselben Regel wie der Punkt an der Zeile, damit
  // Filter und Punkt sich nie widersprechen.

  /// Die Haken an einer eigenen Nachricht. In einer Gruppe lassen sie sich
  /// antippen und zeigen, wer sie schon hat ([_zeigeZustellung]) — bisher
  /// ging das nur ueber das Menue am langen Druck, und das fand niemand.
  /// Im Einzelchat bleiben sie, wie sie sind: dort gibt es nur einen.
  Widget tippbareHaken(String cid, Message m, Widget haken) {
    if (st.gruppeZu(cid) == null) return haken;
    return Semantics(
      button: true,
      label: t('gruppen_verwaltung.hakenAnsage'),
      child: GestureDetector(
        key: ValueKey('haken-${m.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => unawaited(_zeigeZustellung(cid, m)),
        // Etwas Rand zum Treffen, nur seitlich: hoeher darf die Fusszeile
        // der Blase dafuer nicht werden.
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: haken,
        ),
      ),
    );
  }

  /// Wer in der Gruppe eine eigene Nachricht schon hat.
  Future<void> _zeigeZustellung(String gid, Message m) async {
    final g = st.gruppeZu(gid);
    if (g == null) return;
    final haben = await st.zugestelltAn(gid, m.id);
    // WER DAMALS DABEI WAR, nicht wer es heute ist (AppState.empfaengerVon).
    final gingAn = await st.empfaengerVon(gid, m);
    if (!mounted) return;
    final wartende = st.wartendeIn(gid);
    // Nach zwei Wochen hat der Server sie weggeworfen: wer sie bis dahin nicht
    // hat, bekommt sie nicht mehr von selbst ([Message.nichtAngekommen]).
    final zuSpaet = m.nichtAngekommen(st.relayStand);
    final fehlt = gingAn
        .any((x) => g.mitglieder.contains(x) && !haben.contains(x));
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        // Bei 19 Empfaengern oder grosser Schrift ist es hoeher als der
        // Bildschirm.
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('msgInfo'), style: mono(size: 14, weight: FontWeight.w600, color: p.ink)),
            const SizedBox(height: 4),
            Text(t('msgInfoSub'), style: mono(size: 10.5, color: p.dim, height: 1.5)),
            const SizedBox(height: 10),
            if (gingAn.isEmpty)
              Text(t('n_gruppen.niemand'), style: mono(size: 12, color: p.muted, height: 1.5)),
            for (final mitglied in gingAn)
              Padding(
                key: ValueKey('zustellung-$mitglied'),
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  Identicon(mitglied, 22, avp, 5),
                  const SizedBox(width: 10),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(kontaktTitel(mitglied), maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: mono(size: 12.5, color: p.ink)),
                    ...kurzIdUnterName(mitglied, size: 10),
                    if (zuSpaet && !haben.contains(mitglied))
                      Text(t('relay.nichtDa'),
                          style: mono(size: 10.5, color: p.muted, height: 1.4))
                    else if (wartende.containsKey(mitglied) && !haben.contains(mitglied))
                      Text(t('n_gruppen.wartet'),
                          style: mono(size: 10.5, color: p.muted, height: 1.4)),
                  ])),
                  Text(haben.contains(mitglied) ? '✓✓' : zuSpaet ? '!' : '✓',
                      style: TextStyle(fontSize: 12, color: haben.contains(mitglied) ? p.accLight : p.dim)),
                ]),
              ),
            if (!zuSpaet && gingAn.any((x) => wartende.containsKey(x) && !haben.contains(x))) ...[
              const SizedBox(height: 8),
              Text(t('n_gruppen.wartetErklaerung'),
                  key: const ValueKey('zustellung-wartet-erklaerung'),
                  style: mono(size: 11, color: p.dim, height: 1.5)),
            ],
            // Nur an die, die sie nicht haben. Kein Anhang: der ginge neu an
            // alle, auch an die, die ihn laengst haben.
            if (zuSpaet && fehlt && m.kind != MessageKind.anhang && _kannSchreiben(gid)) ...[
              const SizedBox(height: 10),
              outlineBtn(t('relay.nochmal'), () {
                Navigator.of(ctx).pop();
                unawaited(st.nochmalSenden(gid, m));
              }, padding: const EdgeInsets.all(10)),
            ],
          ]),
        ),
      ),
    );
  }
}
