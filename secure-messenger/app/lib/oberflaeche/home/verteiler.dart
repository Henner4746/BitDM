// verteiler.dart — Verteilerlisten: schreiben, anlegen, aendern, loeschen.
//
// Teil von home.dart (part).
part of '../home.dart';

extension _Verteilerlisten on _HomeState {
  /// Eine Zeile fuer eine Verteilerliste — Antippen oeffnet das Schreibblatt.
  Widget verteilerZeile(Verteiler v) => _eigeneForm
      ? _appleChatZeile(
          key: ValueKey('verteiler-${v.id}'),
          id: v.id,
          ansage: '${v.name}, ${t('listTag')}, ${_mitgliederZahl(v.mitglieder.length)}',
          bild: _appleZeichenbild('megaphone.fill', v.id.hashCode, mass(40, 56)),
          titel: v.name,
          vorschau: '${t('listTag')} · ${_mitgliederZahl(v.mitglieder.length)}',
          onTap: () => verteilerBlatt(v),
        )
      : _alsKnopf(InkWell(
        key: ValueKey('verteiler-${v.id}'),
        onTap: () => verteilerBlatt(v),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
          child: Row(children: [
            Container(
              width: 40, height: 40, alignment: Alignment.center,
              decoration: _deko(borderRadius: BorderRadius.circular(8), border: Border.all(color: p.tintLine)),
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
      ));

  /// Schreiben an eine Verteilerliste, sie aendern oder loeschen.
  ///
  /// DAS BLATT BLEIBT OFFEN, BIS ES GING. Bis 22.12.2026 schloss es sich in
  /// jedem Fall: war der Text zu lang oder scheiterte die Haelfte, war er weg,
  /// und man erfuhr nur eine Zahl (Testlauf t08, Fund 9 bis 11).
  void verteilerBlatt(Verteiler alt) {
    final text = TextEditingController();
    String? meldung;
    // Wer die Nachricht schon hat. Der naechste Versuch geht nur an die
    // anderen — solange der Text derselbe ist.
    //
    // NICHT "wer sie nicht bekam" (bis 22.12.2026): wer danach ueber "Liste
    // ändern" jemanden dazunahm, sah ihn auf der Liste, und der naechste
    // Versuch liess ihn still aus.
    final bekommen = <String>{};
    var gesendet = '';
    var laeuft = false;
    zeigeBlatt<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, neu) {
        final v = st.verteiler.where((x) => x.id == alt.id).firstOrNull ?? alt;
        final roh = _ausgeschrieben(text.text.trim());
        final zuViel = zuVieleZeichen(roh);
        final offen = {...v.mitglieder}..removeAll(bekommen);
        final bereit = roh.isNotEmpty && zuViel == 0 && !laeuft && offen.isNotEmpty;

        Future<void> schicke() async {
          // Ein zweiter Klick, bevor der Knopf grau ist: siehe eingabe_dialog.dart.
          if (laeuft) return;
          neu(() {
            laeuft = true;
            meldung = null;
          });
          final r = await st.sendeAnVerteiler(v.id, roh, nur: offen);
          bekommen.addAll(offen.difference({...r.gescheitert, ...r.keinKontakt}));
          // Den Grund sagt dieses Blatt; stehen geblieben hinge er sonst ueber
          // dem naechsten Chat.
          if (r.fehlgeschlagen > 0 && st.letzterFehler == 'zuLang') st.vergissFehler();
          final namen = [for (final m in [...r.gescheitert, ...r.keinKontakt]) kontaktEinzeilig(m)];
          if (r.gescheitert.isEmpty && r.gesendet > 0) {
            if (ctx.mounted) _schliesse(ctx);
            _hinweis(namen.isEmpty
                ? t('listSent').replaceFirst('{n}', '${r.gesendet}')
                : '${t('listSent').replaceFirst('{n}', '${r.gesendet}')}. '
                    '${t('n_zeit.listeOhne').replaceFirst('{wer}', namen.join(', '))}');
            return;
          }
          if (!ctx.mounted) return;
          neu(() {
            laeuft = false;
            gesendet = text.text;
            meldung = [
              if (r.gesendet > 0) '${t('listSent').replaceFirst('{n}', '${r.gesendet}')}.',
              if (r.gescheitert.isNotEmpty)
                t('n_zeit.listeGescheitert').replaceFirst(
                    '{wer}', r.gescheitert.map(kontaktEinzeilig).join(', ')),
              if (r.keinKontakt.isNotEmpty)
                t('n_zeit.listeOhne').replaceFirst(
                    '{wer}', r.keinKontakt.map(kontaktEinzeilig).join(', ')),
            ].join(' ');
          });
        }

        return Padding(
          // Oben haelt sonst der Griff den Abstand. In der Mitte des Fensters gibt es keinen.
          padding: EdgeInsets.fromLTRB(20, _apple != null && !appleHand ? 20 : 0, 20,
              20 + MediaQuery.of(ctx).viewInsets.bottom),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (_m3 != null) _m3VerteilerKopf(v) else ...[
                Text(v.name, style: doto(size: 18, weight: FontWeight.w600, color: p.ink)),
                const SizedBox(height: 4),
                Text(t('listExplain'), style: mono(size: 11, color: p.dim, height: 1.5)),
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final m in v.mitglieder) marke(kontaktTitel(m)),
                ]),
                const SizedBox(height: 12),
              ],
              Container(
                constraints: const BoxConstraints(minHeight: Masse.eingabeHoehe),
                alignment: Alignment.centerLeft,
                decoration: _m3 != null
                    ? BoxDecoration(
                        color: _m3!.s.surfaceContainerHighest, borderRadius: BorderRadius.circular(M3Ecke.sehrGross))
                    : _deko(color: p.surf2, borderRadius: BorderRadius.circular(Masse.eingabeRund), border: Border.all(color: p.line)),
                padding: EdgeInsets.symmetric(horizontal: _m3 != null ? 20 : 14, vertical: _m3 != null ? 4 : 2),
                child: Feldname(t('message'), TextField(
                  autofillHints: ausfuellen,
                  key: const ValueKey('verteiler-text'),
                  controller: text,
                  // Was waehrend des Sendens dazukaeme, ginge an niemanden —
                  // oder danach nur an die, bei denen es scheiterte.
                  readOnly: laeuft,
                  minLines: 1, maxLines: 5,
                  enableIMEPersonalizedLearning: false,
                  style: mono(size: 13.5, color: p.ink),
                  onChanged: (jetzt) => neu(() {
                    // Ein anderer Text ist eine neue Nachricht, an alle.
                    if (jetzt == gesendet) return;
                    bekommen.clear();
                    meldung = null;
                  }),
                  decoration: InputDecoration(filled: false, border: InputBorder.none, hintText: t('message'),
                      hintStyle: mono(size: 13.5, color: p.dim)),
                )),
              ),
              // VORHER GESAGT, nicht erst nach fuenfzig vergeblichen Versuchen.
              if (zuViel > 0)
                _eingabeFehler(t('n_verlauf.zuLang').replaceFirst('{n}', '$zuViel'))
              else if (meldung != null)
                _eingabeFehler(meldung!),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: Opacity(
                  // GRAU OHNE TEXT: der Knopf schickte sonst "an 0".
                  opacity: bereit ? 1 : 0.45,
                  child: outlineBtn(t('send'), bereit ? schicke : null,
                      padding: const EdgeInsets.all(12)),
                ),
              ),
              const SizedBox(height: 8),
              _knopfPaar(
                outlineBtn(t('listDelete'), () async {
                  if (!await _listeWirklichLoeschen(ctx, v)) return;
                  if (ctx.mounted) _schliesse(ctx);
                  await st.loescheVerteiler(v.id);
                }, accent: false, padding: const EdgeInsets.all(10)),
                outlineBtn(t('n_zeit.listeAendern'), () async {
                  await _legeVerteilerAnDialog(aendere: v);
                  if (!ctx.mounted) return;
                  neu(() {
                    if (bekommen.isEmpty) return;
                    // Die Namen von vorhin stimmen nicht mehr.
                    final jetzt = st.verteiler.where((x) => x.id == v.id).firstOrNull ?? v;
                    final rest = [
                      for (final m in jetzt.mitglieder)
                        if (!bekommen.contains(m)) kontaktEinzeilig(m),
                    ];
                    meldung = rest.isEmpty
                        ? t('n_bedienung.listeFertig')
                        : t('n_zeit.listeGescheitert').replaceFirst('{wer}', rest.join(', '));
                  });
                }, accent: false, padding: const EdgeInsets.all(10)),
              ),
            ]),
          ),
        );
      }),
    ).whenComplete(() => _entsorgeNachDemSchliessen([text]));
  }

  Future<bool> _listeWirklichLoeschen(BuildContext ctx, Verteiler v) async =>
      await showDialog<bool>(
        context: ctx,
        builder: (c) => Rueckfrage(
          warnend: true,
          backgroundColor: p.surf,
          scrollable: true,
          title: Text(t('n_zeit.listeWegFrage').replaceFirst('{name}', v.name),
              style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
          content: Text(t('n_zeit.listeWegText'),
              style: mono(size: 12.5, color: p.muted, height: 1.5)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('cancel'))),
            TextButton(
                key: const ValueKey('liste-weg'),
                onPressed: () => Navigator.pop(c, true),
                child: Text(t('delete'))),
          ],
        ),
      ) ??
      false;

  /// Eine Verteilerliste anlegen oder [aendere]n. [vorauswahl] kreuzt vorab an
  /// — etwa die Mitglieder einer vollen Gruppe, aus deren Blatt man hierher
  /// kommt; wer davon kein aktiver Kontakt ist, steht ohnehin nicht zur Wahl.
  Future<void> _legeVerteilerAnDialog(
      {Iterable<String> vorauswahl = const [], Verteiler? aendere}) async {
    final name = TextEditingController(text: aendere?.name);
    var versucht = false;
    final kandidaten = st.schreibbareKontakte.where((k) => !st.istNotizen(k.id)).toList();
    final vorher = {...vorauswahl, ...?aendere?.mitglieder};
    final gewaehlt = <String>{
      for (final k in kandidaten)
        if (vorher.contains(k.id)) k.id,
    };
    final anfang = {...gewaehlt};
    // SAGEN STATT ABSCHNEIDEN. AppState.legeVerteilerAn nimmt nur die
    // ersten 50; wer mehr ankreuzte, verlor den Rest, ohne es zu erfahren.
    String? fehlt() => gewaehlt.length > Verteiler.maxMitglieder
        ? t('gruppen_verwaltung.verteilerZuViele')
        : name.text.trim().isEmpty || gewaehlt.isEmpty
            ? t('listInvalid')
            : null;
    Future<void> fertig(BuildContext ctx, StateSetter neu) async {
      if (fehlt() != null) {
        neu(() => versucht = true);
        return;
      }
      Navigator.pop(ctx);
      aendere == null
          ? await st.legeVerteilerAn(name.text, gewaehlt.toList())
          : await st.aendereVerteiler(aendere.id, name.text, gewaehlt.toList());
    }

    await _zeigeEingabe(
      voll: true,
      titel: t(aendere == null ? 'listCreate' : 'n_zeit.listeAendern'),
      gefuellt: () =>
          name.text.trim() != (aendere?.name ?? '') ||
          !setEquals(gewaehlt, anfang),
      felder: () => [name],
      bereit: () => name.text.trim().isNotEmpty && gewaehlt.isNotEmpty,
      fehler: () => versucht ? fehlt() : null,
      stand: () => kandidaten.isEmpty ? null : _wahlStand(gewaehlt, Verteiler.maxMitglieder),
      inhalt: (neu) => [
        Text(t('listExplain'), style: mono(size: 11, color: p.dim, height: 1.5)),
        const SizedBox(height: 4),
        Text(t('gruppen_verwaltung.verteilerGrenze'),
            style: mono(size: 11, color: p.dim, height: 1.5)),
        // Am Rechner gleich tippen, und die Eingabetaste ist der Knopf unten.
        Builder(builder: (ctx) => _eingabeFeld(name, t('listName'),
            key: const ValueKey('verteiler-name'), max: Gruppe.maxName, zuletzt: true,
            zuerst: _amRechner, beiFertig: () => unawaited(fertig(ctx, neu)))),
        const SizedBox(height: 6),
        if (kandidaten.isEmpty)
          Text(t('groupNoContacts'), style: mono(size: 12, color: p.muted)),
        ..._kontaktWahl(kandidaten, gewaehlt, neu, hoechstens: Verteiler.maxMitglieder),
      ],
      tun: t(aendere == null ? 'actCreate' : 'actSave'),
      beiTun: fertig,
    );
    _entsorgeNachDemSchliessen([name]);
  }
}
