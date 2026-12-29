// teilen.dart — was aus einer anderen App an BitDM geteilt wurde: Wahl des
// Chats, Text ins Eingabefeld, Bilder bereitlegen, auf Knopfdruck senden.
//
// Teil von home.dart (part). Der Zustand liegt in [TeilenAblauf]
// (core/teilen.dart), das Feld dafuer ist _HomeState._teilen.
//
// GESENDET WIRD NUR AUF KNOPFDRUCK. Die Wahl des Chats schreibt den Text ins
// Eingabefeld und legt die Bilder ueber die Schreibzeile; hinaus geht davon
// nichts, bis jemand auf "Senden" bzw. "Bild senden" tippt. Und das erst,
// wenn die App entsperrt ist — vorher steht auf dem Sperrbildschirm nur, dass
// etwas wartet.
part of '../home.dart';

extension _Teilen on _HomeState {
  /// Ob gerade nach dem Chat gefragt wird.
  ///
  /// Auf den Reitern, im Chat und auf "Kontakt hinzufuegen": mitten im
  /// Anlegen, auf den zwoelf Woertern oder im Wiederherstellen waere die
  /// Frage ein Weg, sich aus einem Ablauf herauszutippen, der nur einmal
  /// kommt. Das Geteilte wartet dann, bis man dort angekommen ist. Waehrend
  /// Bilder hinausgehen ebenfalls nicht (siehe [TeilenAblauf.ordneZu]).
  ///
  /// "KONTAKT HINZUFUEGEN" GEHOERT DAZU: Bis zur Android-Probe vom 21.12.2026
  /// fehlte es. Wer dort zuletzt war (etwa ueber einen Einladungslink) und
  /// dann etwas teilte, sah BitDM nach vorn kommen, und nichts geschah.
  bool get _teilenSichtbar =>
      _teilen.wartend != null &&
      !_teilen.sendet &&
      st.bereit &&
      st.hatIdentitaet &&
      !st.gesperrt &&
      enroll == null &&
      (reiter.contains(screen) || screen == 'chat' || screen == 'add');

  /// Wohin geteilt werden kann: aktive Gruppen, dann Kontakte (auch die
  /// Notizen). Angeheftete jeweils zuerst, wie in der Chatliste.
  List<({String id, bool gruppe})> _teilenZiele() {
    final gruppen = st.gruppen.where((g) => g.aktiv).toList();
    final kontakte = st.schreibbareKontakte;
    return [
      for (final g in gruppen.where((g) => g.angeheftet)) (id: g.id, gruppe: true),
      for (final k in kontakte.where((k) => k.angeheftet)) (id: k.id, gruppe: false),
      for (final g in gruppen.where((g) => !g.angeheftet)) (id: g.id, gruppe: true),
      for (final k in kontakte.where((k) => !k.angeheftet)) (id: k.id, gruppe: false),
    ];
  }

  String _bilderText(int n, String eins, String mehr) =>
      n == 1 ? t(eins) : t(mehr).replaceFirst('{n}', '$n');

  /// Dasselbe fuer Bilder oder fuer Dateien, je nachdem, was es ist.
  String _teileText(List<GeteiltesBild> teile, String wofuer) {
    final nurBilder = teile.every((b) => b.istBild);
    return switch ((wofuer, nurBilder)) {
      ('da', true) => _bilderText(teile.length, 'teilen_nach_bitdm.einBild', 'teilen_nach_bitdm.bilder'),
      ('da', false) => _bilderText(teile.length, 'n_rest.eineDatei', 'n_rest.dateien'),
      ('bereit', true) => _bilderText(teile.length, 'teilen_nach_bitdm.bereitEins', 'teilen_nach_bitdm.bereitMehr'),
      ('bereit', false) => _bilderText(teile.length, 'n_rest.dateiBereit', 'n_rest.dateienBereit'),
      (_, true) => _bilderText(teile.length, 'teilen_nach_bitdm.sendenEins', 'teilen_nach_bitdm.sendenMehr'),
      (_, false) => _bilderText(teile.length, 'n_rest.dateiSenden', 'n_rest.dateienSenden'),
    };
  }

  /// Ein kleines Vorschaubild der Kopie. Gezeigt wird nur hier, auf diesem
  /// Geraet; was hinausgeht, ist die bereinigte Fassung.
  Widget _geteiltVorschau(GeteiltesBild b, double kante) => !b.vorschauMoeglich
      ? SizedBox(width: kante, height: kante, child: Center(child: endungsKaestchen(b.name)))
      : ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: Image(
          image: ResizeImage(GeprueftesDateibild(b.datei), width: (kante * 2).round()),
          width: kante,
          height: kante,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => SizedBox(
              width: kante, height: kante, child: Center(child: endungsKaestchen(b.name))),
        ),
      );

  /// Die Frage "an wen?" als Blatt ueber dem Bildschirm.
  ///
  /// KEIN ABBRUCH DURCH DANEBENTIPPEN: ein verrutschter Daumen haette das
  /// Geteilte verworfen. Abbrechen geht ueber den Knopf und die
  /// Zurueck-Geste ([_zurueckZiel], '#teilen').
  Widget teilenAuswahl() {
    final g = _teilen.wartend!;
    final ziele = _teilenZiele();
    final text = g.text;
    return scrim(
      titel: t('teilen_nach_bitdm.titel'),
      sheetCard(children: [
        Center(child: Container(width: 36, height: 3, decoration: _deko(color: p.line, borderRadius: BorderRadius.circular(99)))),
        const SizedBox(height: 11),
        h2(t('teilen_nach_bitdm.titel'), size: 20),
        const SizedBox(height: 11),
        if (g.kommtNoch)
          Semantics(
            liveRegion: true,
            child: Row(key: const ValueKey('teilen-kommt-noch'), children: [
              SizedBox(
                  width: 16, height: 16,
                  child: CircularProgressIndicator(strokeWidth: 1.5, color: p.accent)),
              const SizedBox(width: 11),
              Expanded(child: Text(t('n_rest.kommtNoch'),
                  style: mono(size: 12, color: p.ink, height: 1.5))),
            ]),
          ),
        if (text != null && _m3 != null)
          _m3GeteilterText(text)
        else if (text != null)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: _deko(color: p.surf2, borderRadius: BorderRadius.circular(8)),
            child: Text(text,
                key: const ValueKey('teilen-text'),
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: mono(size: 12, color: p.ink, height: 1.45)),
          ),
        if (g.bilder.isNotEmpty) ...[
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final b in g.bilder) _geteiltVorschau(b, 48),
          ]),
          const SizedBox(height: 6),
          Text(_teileText(g.bilder, 'da'), style: mono(size: 11, color: p.muted)),
          // Bei Dateien der Name: ein Kaestchen "PDF" sagt nicht, welche.
          for (final b in g.bilder.where((b) => !b.istBild))
            Text('${b.name} · ${groesseText(b.groesse, lang)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: mono(size: 11.5, color: p.ink, height: 1.5)),
          const SizedBox(height: 8),
        ],
        if (g.gekuerzt)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _hinweisKasten(t('teilen_nach_bitdm.gekuerzt'), warnend: false),
          ),
        for (final (n, text) in [
          (g.zuGross, t('n_rest.zuGross')
              .replaceFirst('{grenze}', '${Geteiltes.hoechstGroesse ~/ (1024 * 1024 * 1024)} GB')),
          (g.keinPlatz, t('n_rest.keinPlatz')),
          (
            g.uebersprungen,
            t(g.uebersprungen == 1
                ? 'teilen_nach_bitdm.uebersprungenEins'
                : 'teilen_nach_bitdm.uebersprungen')
          ),
        ])
          if (n > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _hinweisKasten(text.replaceFirst('{n}', '$n'), warnend: false),
            ),
        if (g.kommtNoch)
          const SizedBox.shrink()
        else if (g.leer)
          Text(t('teilen_nach_bitdm.leer'), style: mono(size: 12, color: p.muted, height: 1.5))
        else if (ziele.isEmpty)
          Text(t('teilen_nach_bitdm.keinChat'), style: mono(size: 12, color: p.muted, height: 1.5))
        else ...[
          Text(t('teilen_nach_bitdm.frage'), style: mono(size: 11.5, color: p.dim, height: 1.5)),
          const SizedBox(height: 6),
          for (final z in ziele) _teilenZeile(z.id, z.gruppe),
        ],
        const SizedBox(height: 12),
        outlineBtn(t('cancel'), () => unawaited(_teilen.verwirfWartendes()),
            accent: false),
      ]),
    );
  }

  Widget _teilenZeile(String id, bool gruppe) {
    final g = gruppe ? st.gruppeZu(id) : null;
    // Wie in der Chatliste: der Spitzname, darunter die Kurz-ID
    // (spitznamen.dart).
    final titel = g?.name ?? (st.istNotizen(id) ? t('notes') : kontaktTitel(id));
    if (_m3 != null) return _m3TeilenZeile(id, g, titel);
    return InkWell(
      key: ValueKey('teilen-ziel-$id'),
      onTap: () => _teileNach(id),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(children: [
          if (g != null)
            Container(
              width: 32, height: 32, alignment: Alignment.center,
              decoration: _deko(color: p.tint, borderRadius: BorderRadius.circular(8), border: Border.all(color: p.tintLine)),
              child: Text('${g.mitglieder.length}', style: doto(size: 13, weight: FontWeight.w600, color: p.tintInk)),
            )
          else
            _personBild(id, 32, 8),
          const SizedBox(width: 11),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(titel, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: doto(size: 14, weight: FontWeight.w600, color: p.ink, spacing: 0.8)),
              if (g != null)
                Text(t('teilen_nach_bitdm.gruppe'), style: mono(size: 10.5, color: p.dim))
              else if (!st.istNotizen(id))
                ...kurzIdUnterName(id),
            ]),
          ),
        ]),
      ),
    );
  }

  /// Der Chat ist gewaehlt: Text ins Eingabefeld, Bilder bereitlegen, Chat
  /// oeffnen. Gesendet wird hier nichts.
  Future<void> _teileNach(String id) async {
    final text = _teilen.ordneZu(id);
    // ERST DER CHAT, DANN DER TEXT. Jeder Chat hat seinen eigenen Entwurf
    // (_wechsleEntwurf in unterhaltung.dart): der Wechsel legt, was im Feld
    // steht, beim alten Chat ab und holt den Entwurf des Ziels. Stuende der
    // geteilte Text schon vorher im Feld, landete er beim falschen Chat.
    // [oeffneChat] setzt den Chat, bevor es zum ersten Mal wartet.
    final offen = oeffneChat(id);
    if (text != null) {
      // ANHAENGEN, NICHT ERSETZEN: was im Entwurf dieses Chats schon stand,
      // hat jemand getippt, und das soll das Teilen nicht kosten.
      final vorher = draftCtl.text;
      final neu = vorher.trim().isEmpty ? text : '$vorher\n$text';
      draftCtl.value = TextEditingValue(
          text: neu, selection: TextSelection.collapsed(offset: neu.length));
    }
    await offen;
  }

  /// Die Leiste ueber der Schreibzeile mit den bereitliegenden Bildern.
  Widget geteilteLeiste(String cid) {
    final bilder = _teilen.vorbereitetFuer(cid);
    if (bilder.isEmpty) return const SizedBox.shrink();
    // Einer nach dem anderen: laeuft schon ein Anhang, wartet der Knopf.
    final frei = !_teilen.sendet && st.versandFrei;
    return Container(
      key: const ValueKey('teilen-leiste'),
      width: double.infinity,
      margin: _leistenRand(),
      padding: const EdgeInsets.fromLTRB(10, 8, 4, 10),
      decoration: _leistenDeko(
          color: p.surf2,
          borderRadius: BorderRadius.circular(8),
          border: Border(left: BorderSide(color: p.accent, width: 3))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          for (final b in bilder.take(4))
            Padding(padding: const EdgeInsets.only(right: 6), child: _geteiltVorschau(b, 36)),
          if (bilder.length > 4)
            Text('+${bilder.length - 4}', style: mono(size: 11, color: p.muted)),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
                _teileText(bilder, 'bereit'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: mono(size: 11.5, color: p.ink)),
          ),
          Semantics(
            button: true,
            label: t('teilen_nach_bitdm.verwerfen'),
            child: Masse.trefferflaeche(
              onTap: frei ? () => unawaited(_teilen.verwirfVorbereitete()) : null,
              child: Padding(
                key: const ValueKey('teilen-verwerfen'),
                padding: const EdgeInsets.all(8),
                child: _symbol('×', 'xmark', TextStyle(color: frei ? p.muted : p.dim, fontSize: 16, height: 1)),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: Text(t(bilder.every((b) => b.istBild)
                  ? 'teilen_nach_bitdm.metaHinweis'
                  : 'n_rest.metaDateien'),
              style: mono(size: 10.5, color: p.dim, height: 1.45)),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: KeyedSubtree(
            key: const ValueKey('teilen-senden'),
            child: outlineBtn(
                _teileText(bilder, 'senden'),
                frei ? () => unawaited(_sendeGeteilte(cid)) : null,
                padding: const EdgeInsets.symmetric(vertical: 10)),
          ),
        ),
      ]),
    );
  }

  /// Schickt die bereitliegenden Bilder — ueber [AppState.anhangSenden], also
  /// mit Entfernen der Metadaten und der Rueckfrage, wenn das nicht geht.
  ///
  /// Scheitert eines (Netz, Speicher voll), bleiben es und der Rest liegen;
  /// der Grund steht wie bei jedem Anhang ueber der Schreibzeile.
  Future<void> _sendeGeteilte(String cid) async {
    await st.amStueck(() => _teilen.sendeVorbereitete(cid, (b) async {
      // Doch gesperrt (etwa waehrend der Rueckfrage weggelegt): erst nach dem
      // Entsperren weiter, statt an der geschlossenen Datenbank zu scheitern.
      if (!await st.wartBisOffen()) return false;
      st.vergissFehler();
      _selbstGeschrieben = true;
      // WIE BEI DEN FOTOS (fotos.dart): ein "Nein" auf die Rueckfrage laesst
      // nur dieses Bild weg. Abbrechen auf der Karte und Fehler halten es und
      // den Rest zurueck — vorher galt ein Abbrechen als erledigt (es setzt
      // keinen Fehler), und das naechste Bild ging gleich hinterher.
      final aus = await st.anhangSenden(cid, b.datei, name: b.name, groesse: b.groesse);
      return aus == AnhangAusgang.gesendet || aus == AnhangAusgang.abgelehnt;
    }));
  }
}
