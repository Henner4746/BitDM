// gruppen_mitglied.dart — wer in einer Gruppe ist und was er getan hat: das
// Blatt eines Mitglieds, wer wie abgestimmt und reagiert hat, wer die Gruppe
// noch nicht bestaetigt hat, und das Loeschen einer verlassenen Gruppe.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
part of '../home.dart';

extension _GruppenMitglied on _HomeState {
  // ---- EIN MITGLIED ----
  //
  // Bis 22.12.2026 war ein Mitglied, das nicht in den Kontakten stand, nur
  // eine Kurz-ID: nicht antippbar, nicht zu benennen, und die ganze ID stand
  // nirgends. In einer Gruppe mit fuenf Fremden sagten fuenf Buchstabensalate
  // etwas, und man konnte sie weder auseinanderhalten noch anschreiben.

  /// Das Blatt eines Mitglieds: ganze ID, Name nur fuer dich, Kontakt,
  /// Blockieren. Hoert auf den Zustand — was man hier tut, steht sofort da.
  void mitgliedBlatt(String adresse) {
    if (st.istNotizen(adresse)) return;
    var kopiert = false;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.surf,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
      builder: (ctx) => ListenableBuilder(listenable: st, builder: (ctx, _) {
        final kontakt = st.kontakte.where((k) => k.id == adresse).firstOrNull;
        final blockiert = st.istBlockiert(adresse);
        final stand = blockiert
            ? 'n_gruppen.blockiert'
            : switch (kontakt?.state) {
                ContactState.active => 'n_gruppen.istKontakt',
                ContactState.outgoingPending => 'n_gruppen.angefragt',
                ContactState.incomingPending => 'n_gruppen.fragtAn',
                _ => 'n_gruppen.keinKontakt',
              };
        return SafeArea(
          child: SingleChildScrollView(
            key: const ValueKey('mitglied-blatt'),
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    Identicon(adresse, 40, avp, 8),
                    const SizedBox(width: 11),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      h2(kontaktTitel(adresse), size: 18),
                      const SizedBox(height: 4),
                      Text(t(stand),
                          key: const ValueKey('mitglied-stand'),
                          style: mono(size: 11.5, color: p.muted, height: 1.5)),
                    ])),
                  ]),
                  const SizedBox(height: 16),
                  spitznamenBereich(adresse),
                  const SizedBox(height: 16),
                  label6(t('n_gruppen.ganzeId')),
                  // GANZ, nicht gekuerzt: sie ist der Schluessel. Nur wer sie
                  // vergleichen kann, weiss, wen er da hinzufuegt.
                  SelectableText(adresseFormatiert(adresse),
                      key: const ValueKey('mitglied-id'),
                      style: mono(size: 12, color: p.ink, height: 1.6)),
                  const SizedBox(height: 8),
                  StatefulBuilder(builder: (ctx, neu) => outlineBtn(
                      t(kopiert ? 'n_gruppen.idKopiert' : 'n_gruppen.idKopieren'), () {
                    Clipboard.setData(ClipboardData(text: adresseFormatiert(adresse)));
                    neu(() => kopiert = true);
                  }, accent: false, padding: const EdgeInsets.all(11))),
                  const SizedBox(height: 8),
                  if (kontakt?.state == ContactState.active)
                    outlineBtn(t('n_gruppen.zumChat'), () {
                      Navigator.of(ctx).popUntil((r) => r.isFirst);
                      oeffneChat(adresse);
                    }, padding: const EdgeInsets.all(11))
                  else if (kontakt == null && !blockiert)
                    outlineBtn(t('n_gruppen.alsKontakt'),
                        () => unawaited(_mitgliedAlsKontakt(adresse)),
                        padding: const EdgeInsets.all(11)),
                  if (!blockiert) ...[
                    const SizedBox(height: 8),
                    outlineBtn(t('blockieren.knopf'), () {
                      Navigator.pop(ctx);
                      unawaited(_blockiereMitRueckfrage(adresse,
                          nurMitglied: kontakt == null));
                    }, accent: false, padding: const EdgeInsets.all(11)),
                  ],
                ]),
          ),
        );
      }),
    );
  }

  /// Macht die Zeile eines Mitglieds antippbar — ausser der eigenen.
  Widget _mitgliedAntippbar(String adresse, Widget zeile) => st.istNotizen(adresse)
      ? zeile
      : Semantics(
          button: true,
          child: GestureDetector(
            key: ValueKey('mitglied-$adresse'),
            behavior: HitTestBehavior.opaque,
            onTap: () => mitgliedBlatt(adresse),
            child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6), child: zeile),
          ),
        );

  /// Stellt die Anfrage. Der Name, den man dem Mitglied gegeben hat, geht mit
  /// an den Kontakt — nur auf diesem Geraet.
  Future<void> _mitgliedAlsKontakt(String adresse) async {
    final r = await st.kontaktHinzufuegen(adresse, name: st.spitznameVon(adresse));
    if (!mounted) return;
    _hinweis(t(switch (r.art) {
      Hinzugefuegt.angenommen ||
      Hinzugefuegt.schonKontakt =>
        'n_gruppen.jetztKontakt',
      Hinzugefuegt.angefragt => 'n_gruppen.anfrageGesendet',
      // Hier hilft keine Verbindung, nur der Schalter.
      Hinzugefuegt.wartet => 'n_gruppen.anfrageNurNah',
      _ => 'n_gruppen.anfrageWartet',
    }));
  }

  /// Was unter "Name fuer dich" steht. Der Name eines Mitglieds, das kein
  /// Kontakt ist, liegt nicht in der Sicherung — dann darf dort nicht stehen,
  /// dass sie ihn mitnimmt.
  String spitznamenHinweis(String adresse) =>
      t(st.kontakte.any((k) => k.id == adresse)
          ? 'spitznamen.hinweis'
          : 'n_gruppen.nameHinweis');

  /// "Lena ansehen" — fuer das Menue an einer Nachricht.
  String mitgliedOeffnenText(String adresse) =>
      t('n_gruppen.mitgliedOeffnen').replaceFirst('{wer}', kontaktTitel(adresse));

  // ---- WER WAS GESAGT HAT ----

  /// [auszug] mit dem Absender davor, wenn [cid] eine Gruppe ist: "Lena: Bis
  /// gleich", "Du: Bis gleich". Ohne ihn war in der Liste nicht zu sehen, wer
  /// schrieb (T08, Fund 14). Im Einzelchat gibt es nur einen, da bleibt es.
  String auszugMitAbsender(String cid, Message m) {
    if (!Gruppe.istGruppenId(cid)) return auszug(m);
    return m.isMine
        ? t('n_gruppen.duSagst').replaceFirst('{text}', auszug(m))
        : t('n_gruppen.werSagt')
            .replaceFirst('{wer}', _hinweisName(m.senderId))
            .replaceFirst('{text}', auszug(m));
  }

  /// Wer ein Zitat geschrieben hat. Nur in Gruppen, sonst null.
  String? zitatVon(String cid, Message? m) => m == null || !Gruppe.istGruppenId(cid)
      ? null
      : m.isMine
          ? t('n_gruppen.du')
          : _hinweisName(m.senderId);

  // ---- WER WIE ABGESTIMMT UND REAGIERT HAT ----
  //
  // Die Daten lagen immer schon hier: jede Stimme und jede Reaktion kommt mit
  // ihrem Absender an. Gezeigt wurde nur die Zahl.

  /// Der Wer-Teil eines Blatts: Bild, Name, rechts [ende].
  Widget _personZeile(String adresse, {Widget? ende, Key? key}) => Padding(
        key: key,
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Identicon(adresse, 22, avp, 5),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(adresse == st.meineAdresse ? t('n_gruppen.du') : kontaktTitel(adresse),
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: mono(size: 12.5, color: p.ink)),
            if (adresse != st.meineAdresse) ...kurzIdUnterName(adresse, size: 10),
          ])),
          ?ende,
        ]),
      );

  void _personenBlatt(String titel, Key key, List<Widget> Function(BuildContext) zeilen) =>
      showModalBottomSheet<void>(
        context: context,
        backgroundColor: p.surf,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
        builder: (ctx) => ListenableBuilder(
          listenable: st,
          builder: (ctx, _) => SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.75),
              child: SingleChildScrollView(
                key: key,
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(titel, style: mono(size: 14, weight: FontWeight.w600, color: p.ink)),
                      const SizedBox(height: 8),
                      ...zeilen(ctx),
                    ]),
              ),
            ),
          ),
        ),
      );

  /// Je Antwort, wer sie gewaehlt hat.
  void stimmenBlatt(String cid, Message m) {
    final u = Umfrage.lies(m.text);
    if (u == null) return;
    _personenBlatt(t('n_gruppen.stimmen'), ValueKey('stimmen-blatt-${m.id}'), (_) {
      final stimmen = st.stimmenZu(cid, m.id);
      return [
        Text(u.frage, style: mono(size: 12, color: p.muted, height: 1.5)),
        for (var i = 0; i < u.optionen.length; i++) ...[
          const SizedBox(height: 12),
          Text(u.optionen[i], style: mono(size: 12.5, weight: FontWeight.w600, color: p.accLight, height: 1.4)),
          if (!stimmen.values.any((a) => a.contains(i)))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Text(t('n_gruppen.keineStimme'), style: mono(size: 11.5, color: p.dim)),
            ),
          for (final e in stimmen.entries)
            if (e.value.contains(i))
              _personZeile(e.key, key: ValueKey('stimme-$i-${e.key}')),
        ],
      ];
    });
  }

  /// Wer womit reagiert hat. Die eigene laesst sich hier zuruecknehmen.
  void reaktionenBlatt(String cid, Message m) =>
      _personenBlatt(t('n_gruppen.reaktionen'), ValueKey('reaktionen-blatt-${m.id}'), (ctx) => [
            for (final e in st.reaktionenZu(cid, m.id).entries)
              _personZeile(e.key,
                  key: ValueKey('reaktion-von-${e.key}'),
                  ende: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (e.key == st.meineAdresse && _kannSchreiben(cid))
                      TextButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          unawaited(st.reagiere(cid, m.id, null));
                        },
                        child: Text(t('n_gruppen.reaktionWeg'),
                            style: mono(size: 11, color: p.accLight)),
                      ),
                    Text(e.value, style: const TextStyle(fontSize: 18)),
                  ])),
          ]);

  // ---- NOCH NICHT BESTAETIGT ----

  /// Der Hinweis ueber der Eingabe, wenn jemand die eigene Gruppe seit zehn
  /// Minuten nicht bestaetigt hat. Antippen oeffnet das Gruppenblatt.
  ///
  /// NUR FUER DEN ADMIN: nur sein Geraet verkuendet die Gruppe und weiss, wer
  /// geantwortet hat.
  Widget wartendeHinweis(String cid) {
    final wer = st.wartendeFuerHinweis(cid);
    if (wer.isEmpty) return const SizedBox.shrink();
    final text = wer.length == 1
        ? t('n_gruppen.wartetChatEins')
        : t('n_gruppen.wartetChatViele').replaceFirst('{n}', '${wer.length}');
    return Padding(
      key: const ValueKey('hinweis-gruppe-wartet'),
      padding: const EdgeInsets.fromLTRB(17, 0, 17, 8),
      child: Container(
        decoration: BoxDecoration(
            color: p.surf2,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: p.line)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Semantics(
              button: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => gruppenBlatt(cid),
                child: Padding(
                  padding: const EdgeInsets.all(Masse.innen),
                  // HOECHSTENS DREI ZEILEN: der Kasten steht ueber der
                  // Eingabe, und bei doppelter Schrift auf 360 x 640 blieb
                  // sonst vom Verlauf nichts mehr uebrig. Alles Weitere sagt
                  // das Blatt dahinter.
                  child: Text('$text ${t('n_gruppen.wartetMehr')}',
                      maxLines: 3, overflow: TextOverflow.ellipsis,
                      style: mono(size: 11.5, color: p.muted, height: 1.5)),
                ),
              ),
            ),
          ),
          Semantics(
            container: true,
            button: true,
            label: t('n_gruppen.ausblenden'),
            child: Masse.trefferflaeche(
              onTap: () => st.hinweisAufWartendeWeg(cid),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: ExcludeSemantics(
                    child: Text('×', style: TextStyle(color: p.muted, fontSize: 16, height: 1))),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  // ---- VERLASSEN UND LOESCHEN ----

  /// Was in der Rueckfrage beim Verlassen steht. DER VERWALTER LIEST, WER
  /// NACH IHM KOMMT (Gruppe.nachfolger): bisher stand da "wenn der Admin dich
  /// wieder hinzufuegt" — und der Admin war er selbst.
  String verlassenText(Gruppe g) {
    if (g.admin != st.meineAdresse) {
      return t('n_gruppen.verlassenText')
          .replaceAll('{wer}', kontaktEinzeilig(g.admin));
    }
    final naechster = Gruppe.nachfolger(g.mitglieder, g.admin);
    return naechster == null
        ? t('n_gruppen.verlassenAllein')
        : t('n_gruppen.verlassenAdmin')
            .replaceAll('{wer}', kontaktEinzeilig(naechster));
  }

  /// Loescht eine Gruppe, in der man nicht mehr ist — nach Rueckfrage, nur auf
  /// diesem Geraet. Bis 22.12.2026 blieb sie fuer immer in der Liste.
  Future<void> _loescheGruppeNachRueckfrage(String gid) async {
    final g = st.gruppeZu(gid);
    if (g == null || g.aktiv) return;
    final ja = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const ValueKey('gruppe-loeschen-frage'),
        backgroundColor: p.surf,
        scrollable: true,
        title: Text(t('n_gruppen.loeschenFrage'),
            style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
        content: Text(
            t('n_gruppen.loeschenText').replaceFirst('{gruppe}', g.name),
            style: mono(size: 12.5, color: p.muted, height: 1.5)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false), child: Text(t('cancel'))),
          TextButton(
              key: const ValueKey('gruppe-loeschen-ja'),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(t('delete'))),
        ],
      ),
    );
    if (ja != true || !mounted) return;
    // Erst aus dem Chat heraus: er zeigte sonst eine Gruppe, die es nicht
    // mehr gibt (dieselbe Regel wie beim Blockieren).
    if (chat == gid) {
      setState(() => chat = null);
      go('chats');
    }
    await st.loescheGruppe(gid);
  }

  /// Die Zeile statt der Eingabe, wenn man nicht mehr dabei ist — mit dem Weg,
  /// die Gruppe loszuwerden.
  Widget nichtMehrDabei(String cid) => Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(17, 14, 17, 14),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: p.lineSoft))),
        child: SafeArea(
          top: false,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(t('groupNotMember'), textAlign: TextAlign.center,
                style: mono(size: 12, color: p.dim)),
            if (st.gruppeZu(cid) != null) ...[
              const SizedBox(height: 10),
              outlineBtn(t('n_gruppen.loeschen'),
                  () => unawaited(_loescheGruppeNachRueckfrage(cid)),
                  accent: false, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11)),
            ],
          ]),
        ),
      );

  // ---- EINGABE NICHT VERLIEREN ----

  /// Umschliesst ein Fenster mit Eingaben: daneben tippen oder "zurueck" fragt
  /// erst, wenn schon etwas dasteht. "Abbrechen" geht weiter ohne Frage, das
  /// ist eine Entscheidung. Bisher war der Name nach einem Tipp daneben weg.
  Widget _fragtVorVerwerfen({required bool Function() leer, required Widget child}) =>
      Builder(builder: (ctx) => PopScope(
            canPop: false,
            onPopInvokedWithResult: (weg, _) async {
              if (weg) return;
              final ja = leer() ||
                  await showDialog<bool>(
                        context: ctx,
                        builder: (frage) => AlertDialog(
                          key: const ValueKey('gruppe-verwerfen-frage'),
                          backgroundColor: p.surf,
                          scrollable: true,
                          title: Text(t('n_gruppen.verwerfenFrage'),
                              style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
                          content: Text(t('n_gruppen.verwerfenText'),
                              style: mono(size: 12.5, color: p.muted, height: 1.5)),
                          actions: [
                            TextButton(
                                onPressed: () => Navigator.pop(frage, false),
                                child: Text(t('n_gruppen.weiter'))),
                            TextButton(
                                onPressed: () => Navigator.pop(frage, true),
                                child: Text(t('n_gruppen.verwerfen'))),
                          ],
                        ),
                      ) ==
                      true;
              if (ja && ctx.mounted) Navigator.pop(ctx);
            },
            child: child,
          ));

  /// Das Zeichen einer Gruppe: die Zahl der Mitglieder im Kasten — in der
  /// Liste und im Kopf des Chats dasselbe (bis 22.12.2026 stand dort ein
  /// Muster, das man fuer eine andere Unterhaltung halten konnte).
  Widget gruppenZeichen(Gruppe g, double groesse) => Container(
        width: groesse, height: groesse, alignment: Alignment.center,
        decoration: BoxDecoration(color: p.tint, borderRadius: BorderRadius.circular(8), border: Border.all(color: p.tintLine)),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('${g.mitglieder.length}', style: doto(size: 15, weight: FontWeight.w600, color: p.tintInk)),
        ),
      );
}
