// chatsuche.dart — das Suchfeld ueber der Chatliste und was es findet.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
//
// CHATS UND NACHRICHTEN. Bis Dezember 2026 fand die Suche nur Text in
// Nachrichten: wer "Mama" tippte, bekam "Nichts gefunden", obwohl der Kontakt
// eine Zeile darueber stand (Nachtlauf 22.12.2026, t04).
part of '../home.dart';

extension _Chatsuche on _HomeState {
  bool get _sucht => st.suchText.trim().isNotEmpty;

  /// Leert Feld und Treffer. Danach steht wieder die gewoehnliche Liste da.
  void _sucheLeeren() {
    suchCtl.clear();
    if (st.suchText.isNotEmpty) unawaited(st.suche(''));
  }

  /// Nach dem Oeffnen eines Treffers: am Handy steht danach wieder die Liste
  /// da.
  ///
  /// AM SCHREIBTISCH BLEIBEN DIE TREFFER STEHEN. Die Liste ist dort neben dem
  /// Chat zu sehen und waere unter dem Mauszeiger umgesprungen: der zweite
  /// Klick eines Doppelklicks oeffnete dann einen fremden Chat und bestaetigte
  /// ihn als gelesen. Esc oder das Kreuz leert die Suche.
  void _sucheVerlassen() {
    if (!_amSchreibtisch) _sucheLeeren();
  }

  Widget suchFeld() => Container(
        margin: const EdgeInsets.fromLTRB(17, 8, 17, 4),
        decoration: _deko(color: p.surf2, borderRadius: BorderRadius.circular(8), border: Border.all(color: p.line)),
        child: Row(children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              // EIN EIGENER HALT, nicht Teil der Seite (Nachttest t12).
              child: Feldname(t('search'), TextField(
                autofillHints: ausfuellen,
                key: const ValueKey('suchfeld'),
                focusNode: _suchFokus,
                controller: suchCtl,
                enableIMEPersonalizedLearning: false,
                onChanged: st.suche,
                style: mono(size: 13, color: p.ink),
                cursorColor: p.accent,
                decoration: InputDecoration.collapsed(
                    hintText: t('search'), hintStyle: mono(size: 13, color: p.dim)),
              )),
            ),
          ),
          if (st.suchText.isNotEmpty)
            _knopfAnsage(t('n_liste.sucheLeeren'), true, _Bedienbar(
              imFenster: _imFenster,
              onTap: _sucheLeeren,
              bau: (ueber, fokus) => GestureDetector(
                key: const ValueKey('suche-leeren'),
                onTap: _sucheLeeren,
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  child: ExcludeSemantics(
                      child: _symbol('×', 'xmark', TextStyle(
                              color: ueber || fokus ? p.accLight : p.muted,
                              fontSize: 18, height: 1))),
                ),
              ),
            )),
        ]),
      );

  /// Was die Suche gefunden hat: erst Menschen, Gruppen und Listen, darunter
  /// die Nachrichten.
  ///
  /// AUCH ARCHIVIERTES. Wer sucht, will finden — und wer einen Chat ins Archiv
  /// gelegt hat, sucht ihn genau deshalb.
  Widget suchErgebnis() =>
      ListView(padding: const EdgeInsets.symmetric(vertical: 6), children: _suchKinder());

  List<Widget> _suchKinder() {
    final wort = Suchwort(st.suchText);
    final notizen = t('notes');
    bool trifft(String id, String? name) =>
        (name != null && wort.stecktIn(name)) || wort.passtZurId(id);
    final chats = _chatFolge((id, gruppe, _) => gruppe
        ? wort.stecktIn(st.gruppeZu(id)!.name)
        : st.istNotizen(id)
            ? wort.stecktIn(notizen)
            : trifft(id, st.spitznameVon(id)));
    final anfragen = st.offeneAnfragen.where((k) => trifft(k.id, k.displayName));
    final gestellt = st.eigeneAnfragen.where((k) => trifft(k.id, k.displayName));
    final listen = st.verteiler.where((v) => wort.stecktIn(v.name));
    final oben = [
      for (final k in anfragen) pendingCard(k),
      for (final v in listen) verteilerZeile(v),
      for (final id in chats) _chatZeile(id),
      // Wie in der Liste unter den Chats, aber einzeln: wer sucht, sucht einen.
      for (final k in gestellt) wartendeAnfrage(k),
    ];
    final nachrichten = st.suchTreffer;
    return [
      if (oben.isEmpty && nachrichten.isEmpty) _suchHinweis(t('noResults')),
      if (oben.isNotEmpty) _trefferTitel(t('n_liste.treffer_chats')),
      ...oben,
      if (nachrichten.isNotEmpty) _trefferTitel(t('n_liste.treffer_nachrichten')),
      for (final m in nachrichten) nachrichtTreffer(m),
    ];
  }

  /// Die markierten Nachrichten (Filter ★).
  Widget sternListe() =>
      ListView(padding: const EdgeInsets.symmetric(vertical: 6), children: _sternKinder());

  List<Widget> _sternKinder() => [
        if (st.sterne.isEmpty) _suchHinweis(t('starEmpty')),
        for (final m in st.sterne) nachrichtTreffer(m),
      ];

  Widget _suchHinweis(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 16, 22, 16),
        child: Text(text, style: mono(size: 12, color: p.dim, height: 1.5)),
      );

  Widget _trefferTitel(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 10, 22, 0),
        child: label6(text),
      );

  /// Oeffnet die Unterhaltung einer gefundenen Nachricht, bei der Nachricht.
  Future<void> _oeffneTreffer(Message m) async {
    _sucheVerlassen();
    setState(() { screen = 'chat'; chat = m.chatId; sheet = false; });
    _schreibmarkeInDenChat();
    await st.oeffneChatBeiNachricht(m.chatId, m.id);
  }

  /// Eine Nachricht als Trefferzeile — fuer die Suche und fuer die Sterne.
  Widget nachrichtTreffer(Message m) => _apple != null
      ? _appleChatZeile(
          key: ValueKey('treffer-${m.chatId}-${m.id}'),
          id: 'treffer-${m.id}',
          ansage: '${st.gruppeZu(m.chatId)?.name ?? _ansageName(m.chatId)}, ${auszug(m)}, '
              '${listenZeit(m.timestamp, jetzt: DateTime.now(), t: t)}',
          bild: st.gruppeZu(m.chatId) == null
              ? _appleBild(m.chatId, mass(32, 56))
              : _appleGruppenbild(st.gruppeZu(m.chatId)!, mass(32, 56)),
          titel: st.gruppeZu(m.chatId)?.name ??
              (st.istNotizen(m.chatId) ? t('notes') : kontaktTitel(m.chatId)),
          titelIstId: st.gruppeZu(m.chatId) == null &&
              !st.istNotizen(m.chatId) &&
              st.spitznameVon(m.chatId) == null,
          vorschau: auszug(m),
          zeit: listenZeit(m.timestamp, jetzt: DateTime.now(), t: t),
          onTap: () => unawaited(_oeffneTreffer(m)),
        )
      : InkWell(
        key: ValueKey('treffer-${m.chatId}-${m.id}'),
        onTap: () => unawaited(_oeffneTreffer(m)),
        child: Semantics(button: true, child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
          child: Row(children: [
            // WIE IN DER CHATLISTE: eine Gruppe mit Namen und Mitgliederzahl,
            // die Notizen als Notizen. Vorher stand hier fuer jede
            // Unterhaltung die rohe Kennung, bei Gruppen also "G-XL…" statt
            // des Namens — und der Text roh, mit Sternchen und dem Spoiler
            // im Klartext (Emulatorlauf 25.09.2026).
            if (st.gruppeZu(m.chatId) case final g?)
              Container(
                width: 32, height: 32, alignment: Alignment.center,
                decoration: _deko(color: p.tint, borderRadius: BorderRadius.circular(8), border: Border.all(color: p.tintLine)),
                child: Text('${g.mitglieder.length}', style: doto(size: 13, weight: FontWeight.w600, color: p.tintInk)),
              )
            else
              Identicon(m.chatId, 32, avp, 8),
            const SizedBox(width: 11),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                    st.gruppeZu(m.chatId)?.name ??
                        (st.istNotizen(m.chatId) ? t('notes') : kontaktEinzeilig(m.chatId)),
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: doto(size: 13, weight: FontWeight.w600, color: p.ink, spacing: 0.8)),
                const SizedBox(height: 2),
                EmojiText(auszug(m), maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: mono(size: 12, color: p.muted)),
              ]),
            ),
            const SizedBox(width: 8),
            Text(listenZeit(m.timestamp, jetzt: DateTime.now(), t: t),
                style: mono(size: 10.5, color: p.dim)),
          ]),
        )),
      );
}
