// melden.dart — Missbrauch melden: das Meldeblatt an Chat und Anfrage.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
// Das Blatt ist eine eigene Route; beim Sperren schliesst es popUntil mit.
//
// Erstnutzer-Paket "melden" (Dezember 2026), Pflicht fuer die
// winget-Richtlinie 2.12. Erreichbar ueber "Melden" im Blatt einer
// Unterhaltung, im Menue an der Chatliste und an einer offenen Anfrage.
//
// NUR WAS DER MENSCH AUSWAEHLT. BitDM kann keine Nachricht lesen; mit der
// Meldung geht die gemeldete ID, der Grund und genau die Nachrichten, die
// hier angehakt sind — ab Werk keine. Den Text baut lib/core/meldung.dart,
// verschickt wird er vom Mailprogramm, nicht von der App.
part of '../home.dart';

/// Wie viele der letzten Nachrichten das Blatt zum Mitschicken anbietet.
/// Mehr waere eine lange Liste, durch die niemand scrollt — und wer weiter
/// zurueck will, schreibt es in die Mail dazu.
const _meldeAngebotHoechstens = 30;

extension _Melden on _HomeState {
  /// Das Meldeblatt fuer [id]: ein Kontakt oder eine offene Anfrage.
  Future<void> meldeBlatt(String id) async {
    // Was sich mitschicken laesst: die letzten Nachrichten der Unterhaltung,
    // ohne widerrufene (deren Inhalt ist weg). Bei einer Anfrage gibt es
    // keine, dann fehlt der ganze Abschnitt.
    //
    // FRISCH AUS DER DATENBANK, nicht aus [AppState.verlaufVon]: nach einem
    // Kaltstart liegt dort nur, was die Chatliste brauchte, also die letzte
    // Nachricht. Bis 22.12.2026 liess sich dann auch nur sie mitschicken.
    // Doppelt so viele wie angeboten, weil widerrufene wegfallen.
    final geladen = await st.letzteNachrichten(id, _meldeAngebotHoechstens * 2);
    if (!mounted || st.gesperrt) return;
    final alle = geladen
        .where((m) => !m.widerrufen && _meldeInhalt(m).trim().isNotEmpty)
        .toList();
    final angebot = alle.length > _meldeAngebotHoechstens
        ? alle.sublist(alle.length - _meldeAngebotHoechstens)
        : alle;
    // Einmal gelesen: was beim Oeffnen galt, gilt bis zum Schliessen.
    final blockieren = st.meldenUndBlockieren;
    MeldeGrund? grund;
    final gewaehlt = <String>{};
    var auchBlockieren = false;
    var grundFehlt = false;
    final gruende = GlobalKey();

    // 'mail' oder 'kopieren'; null heisst abgebrochen (oder beim Sperren
    // geschlossen).
    final wie = await zeigeBlatt<String>(
      context: context,
      backgroundColor: p.surf,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, neu) {
        void weiter(String w) {
          if (grund == null) {
            neu(() => grundFehlt = true);
            // DORTHIN, WO ETWAS ZU TUN IST. Der Hinweis steht bei den Gruenden,
            // der Knopf ganz unten: mit vielen Nachrichten dazwischen war von
            // beidem nie beides zu sehen, und der Knopf wirkte tot.
            WidgetsBinding.instance.addPostFrameCallback((_) {
              final wo = gruende.currentContext;
              if (wo != null && wo.mounted) {
                unawaited(Scrollable.ensureVisible(wo,
                    duration: const Duration(milliseconds: 250)));
              }
            });
            return;
          }
          Navigator.pop(ctx, w);
        }

        return SafeArea(
          child: ConstrainedBox(
            // Oben bleibt ein Streifen frei: dort tippt man hin, um
            // abzubrechen (wie bei sheetCard).
            constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.85),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: _meldeZeilen([
                    h2(t('melden.titel'), size: 20),
                    const SizedBox(height: 14),
                    label6(t('melden.id')),
                    if (_m3 != null)
                      _m3Zeile(
                          markierbar(adresseFormatiert(id),
                              key: const ValueKey('melden-id'),
                              style: _alsKennung(M3Schrift.textMittel(p.ink))),
                          null)
                    else
                      markierbar(adresseFormatiert(id),
                          key: const ValueKey('melden-id'),
                          style: _alsKennung(mono(size: 11, color: p.ink, height: 1.45))),
                    const SizedBox(height: 16),
                    KeyedSubtree(key: gruende, child: label6(t('melden.grundFrage'))),
                    for (final g in MeldeGrund.values)
                      _meldeGrundZeile(g, grund == g, () => neu(() {
                            grund = g;
                            grundFehlt = false;
                          })),
                    if (grundFehlt)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(t('melden.grundFehlt'),
                              key: const ValueKey('melden-grund-fehlt'),
                              style: mono(size: 11.5, color: p.tintInk)),
                        ),
                      ),
                    if (angebot.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      label6(t('melden.nachrichten')),
                      _hinweisKasten(t('melden.nachrichtenHinweis'),
                          warnend: false),
                      const SizedBox(height: 6),
                      for (final m in angebot)
                        _meldeNachrichtZeile(
                            m,
                            gewaehlt.contains(m.id),
                            () => neu(() {
                                  if (!gewaehlt.remove(m.id)) gewaehlt.add(m.id);
                                })),
                    ],
                    const SizedBox(height: 12),
                    // WAS HINAUSGEHT, IN EINEM SATZ — und er zaehlt mit.
                    Text(_meldeUmfang(gewaehlt.length),
                        key: const ValueKey('melden-umfang'),
                        style: mono(size: 11.5, color: p.ink, height: 1.45)),
                    if (blockieren != null) ...[
                      const SizedBox(height: 10),
                      KeyedSubtree(
                        key: const ValueKey('melden-blockieren'),
                        child: toggleRow(
                            t('melden.blockieren'),
                            t('melden.blockierenSub'),
                            auchBlockieren,
                            () => neu(() => auchBlockieren = !auchBlockieren)),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Text(t('melden.wir'),
                        style: mono(size: 11, color: p.dim, height: 1.5)),
                    const SizedBox(height: 8),
                    Text(t('melden.mailHinweis'),
                        style: mono(size: 11, color: p.dim, height: 1.5)),
                    _mehrDazuImFenster(ctx, 'melden'),
                    const SizedBox(height: 16),
                    KeyedSubtree(
                      key: const ValueKey('melden-senden'),
                      child: outlineBtn(t('melden.senden'), () => weiter('mail'),
                          padding: _meldeKnopf),
                    ),
                    const SizedBox(height: 6),
                    KeyedSubtree(
                      key: const ValueKey('melden-kopieren'),
                      child: outlineBtn(
                          t('melden.kopieren'), () => weiter('kopieren'),
                          accent: false, padding: _meldeKnopf),
                    ),
                    const SizedBox(height: 6),
                    if (_m3 != null)
                      M3Knopf(gross(t('cancel')), () => Navigator.pop(ctx),
                          ansage: t('cancel'), art: M3Art.text, klein: false, breit: true)
                    else
                      outlineBtn(t('cancel'), () => Navigator.pop(ctx),
                          accent: false, padding: _meldeKnopf),
                  ])),
            ),
          ),
        );
      }),
    );
    final g = grund;
    if (wie == null || g == null || !mounted) return;

    final text = meldeText(t: t, id: id, grund: g, nachrichten: [
      for (final m in angebot)
        if (gewaehlt.contains(m.id))
          MeldeNachricht(
              zeit: m.timestamp, vonMir: m.isMine, text: _meldeInhalt(m)),
    ]);

    // ERST BLOCKIEREN, DANN UEBERGEBEN. Geht das Mailprogramm auf, liegt die
    // App im Hintergrund und sperrt sich womoeglich sofort; danach liesse
    // sich nichts mehr eintragen. Der Text steht schon fest.
    var blockFehler = false;
    if (auchBlockieren && blockieren != null) {
      try {
        await blockieren(id);
      } on Object {
        blockFehler = true;
      }
      // ZURUECK ZUR LISTE, wenn genau diese Unterhaltung offen war: das
      // Blockieren hat sie samt Verlauf entfernt (dieselbe Regel wie
      // _blockiereMitRueckfrage in blockieren.dart).
      if (!blockFehler && mounted && chat == id) {
        setState(() {
          sheet = false;
          chat = null;
        });
        go('chats');
      }
    }
    if (!mounted) return;

    final (hinweis, alsDialog) =
        wie == 'mail' ? await _meldePerMail(text) : await _meldeKopieren(text);
    if (!mounted) return;
    final satz =
        blockFehler ? '${t('melden.blockierenFehler')} $hinweis' : hinweis;
    if (alsDialog) {
      await _meldeErgebnis(satz);
    } else {
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(StilleMeldung(satz, dauer: const Duration(seconds: 6)));
    }
  }

  /// Was von [m] in der Meldung steht: bei Text der Text selbst, sonst die
  /// Zeile aus der Chatliste ("Anhang: …", "Umfrage: …"). Dateien gehen nie
  /// mit.
  String _meldeInhalt(Message m) =>
      m.kind == MessageKind.text ? m.text : auszug(m);

  String _meldeUmfang(int n) => switch (n) {
        0 => t('melden.umfang0'),
        1 => t('melden.umfang1'),
        _ => t('melden.umfang').replaceFirst('{n}', '$n'),
      };

  EdgeInsets get _meldeKnopf => EdgeInsets.all(_m3 != null ? 12 : 11);

  /// In "Material" sind Gruende und Nachrichten je eine Gruppe, wie in den Einstellungen.
  List<Widget> _meldeZeilen(List<Widget> kinder) {
    if (_m3 == null) return kinder;
    bool zeile(Widget w) => switch (w.key) {
          ValueKey<String>(:final value) => value.startsWith('melden-grund-') ||
              value.startsWith('melden-nachricht-') ||
              value == 'melden-blockieren',
          _ => false,
        };
    final aus = <Widget>[];
    var gruppe = <Widget>[];
    for (final w in [...kinder, null]) {
      if (w != null && zeile(w)) {
        gruppe.add(w);
        continue;
      }
      if (gruppe.isNotEmpty) aus.add(M3Gruppe(zeilen: gruppe));
      gruppe = [];
      if (w != null) aus.add(w);
    }
    return aus;
  }

  /// Eine Zeile der Gruende: Kreis wie bei einer Umfrage mit Einzelwahl.
  Widget _meldeGrundZeile(MeldeGrund g, bool an, VoidCallback tun) => _m3 != null
      ? KeyedSubtree(
          key: ValueKey('melden-grund-${g.name}'),
          child: Semantics(
            container: true,
            button: true,
            selected: an,
            inMutuallyExclusiveGroup: true,
            child: _m3Zeile(
                Row(children: [
                  wahlZeichen(an, false,
                      ValueKey('melden-grund-${g.name}-${an ? 'an' : 'aus'}')),
                  const SizedBox(width: 16),
                  Expanded(child: Text(t(g.textSchluessel), style: _zeilenTitel)),
                ]),
                tun,
                knopf: false),
          ),
        )
      : Semantics(
        button: true,
        selected: an,
        value: _gewaehltAmMac(an),
        inMutuallyExclusiveGroup: true,
        child: InkWell(
          key: ValueKey('melden-grund-${g.name}'),
          onTap: tun,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 13),
            child: Row(children: [
              wahlZeichen(an, false,
                  ValueKey('melden-grund-${g.name}-${an ? 'an' : 'aus'}')),
              const SizedBox(width: 10),
              Expanded(
                  child: Text(t(g.textSchluessel),
                      style: _zeilenTitel)),
            ]),
          ),
        ),
      );

  /// Eine Nachricht zum Ankreuzen: wer, wann, und der Anfang des Textes.
  Widget _meldeNachrichtZeile(Message m, bool an, VoidCallback tun) => _m3 != null
      ? KeyedSubtree(
          key: ValueKey('melden-nachricht-${m.id}'),
          child: Semantics(
            container: true,
            button: true,
            checked: an,
            child: _m3Zeile(
                Row(children: [
                  wahlZeichen(an, true, ValueKey('melden-wahl-${m.id}-${an ? 'an' : 'aus'}')),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                          '${m.isMine ? t('melden.du') : t('melden.text.gemeldet')} · ${zeitVon(m.timestamp)}',
                          style: M3Schrift.textKlein(p.dim)),
                      Text(_meldeInhalt(m),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: M3Schrift.textMittel(p.ink)),
                    ]),
                  ),
                ]),
                tun,
                knopf: false),
          ),
        )
      : Semantics(
        button: true,
        checked: an,
        child: InkWell(
          key: ValueKey('melden-nachricht-${m.id}'),
          onTap: tun,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: wahlZeichen(an, true,
                    ValueKey('melden-wahl-${m.id}-${an ? 'an' : 'aus'}')),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                      '${m.isMine ? t('melden.du') : t('melden.text.gemeldet')} · ${zeitVon(m.timestamp)}',
                      style: mono(size: 10, color: p.dim)),
                  const SizedBox(height: 2),
                  Text(_meldeInhalt(m),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: mono(size: 12, color: p.ink, height: 1.4)),
                ]),
              ),
            ]),
          ),
        ),
      );

  /// Gibt die Meldung ans Mailprogramm. Liefert den Satz fuer danach und ob
  /// er als Dialog stehen bleiben soll (wenn der Mensch noch etwas tun muss).
  Future<(String, bool)> _meldePerMail(String text) async {
    var link = meldeMailLink(text);
    final zuLang = !meldeLinkPasst(link);
    if (zuLang) {
      // Lieber ganz in der Zwischenablage als abgeschnitten in der Mail. In
      // der Mail steht dann nur, dass der Text einzufuegen ist.
      await Clipboard.setData(ClipboardData(text: text));
      link = meldeMailLink(t('melden.einfuegen'));
    }
    final offen = await (st.mailAttrappe ?? _oeffneMailProgramm)(link);
    if (!offen) {
      if (!zuLang) await Clipboard.setData(ClipboardData(text: text));
      return (t('melden.keinMail'), true);
    }
    return zuLang ? (t('melden.zuLang'), true) : (t('melden.mailOffen'), false);
  }

  Future<(String, bool)> _meldeKopieren(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    return (t('melden.kopiert'), true);
  }

  /// Bleibt stehen, bis der Mensch ihn schliesst — mit der Adresse zum
  /// Abschreiben oder Kopieren.
  Future<void> _meldeErgebnis(String text) => showDialog<void>(
        context: context,
        builder: (ctx) => Rueckfrage(
          backgroundColor: p.surf,
          content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text,
                    key: const ValueKey('melden-ergebnis'),
                    style: mono(size: 12.5, color: p.ink, height: 1.5)),
                const SizedBox(height: 10),
                SelectableText(meldeAdresse,
                    style: mono(
                        size: 12.5, weight: FontWeight.w600, color: p.accLight)),
              ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: Text(t('close'))),
          ],
        ),
      );

  /// Oeffnet das Mailprogramm. Wie bei der Wallet (zahlung.dart): am Rechner
  /// meldet launchUrl Erfolg, auch wenn niemand mailto oeffnet — deshalb erst
  /// fragen, ob das System einen Zustaendigen kennt.
  static Future<bool> _oeffneMailProgramm(Uri link) async {
    if (!kIsWeb && !await _Zahlung._hatZustaendigen(link.scheme)) return false;
    try {
      return await launchUrl(link, mode: LaunchMode.externalApplication);
    } on Object {
      return false;
    }
  }
}
