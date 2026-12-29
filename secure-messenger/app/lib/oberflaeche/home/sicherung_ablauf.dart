// sicherung_ablauf.dart — Sicherung erstellen und einspielen, dazu die zwei
// Karten ueber der Chatliste: das Angebot nach dem Wiederherstellen und die
// Erinnerung nach einer Woche ohne Sicherung.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState bzw.
// in AppState (sicherungAnbieten, sicherungErinnerungFaellig).
//
// EIN WEG, ZWEI EINGAENGE. Erstellen und Einspielen standen bis Dezember 2026
// als Closures in den Einstellungen; jetzt rufen auch die Karten sie auf, und
// es soll nicht zwei Fassungen desselben Dialogs geben, von denen eine den
// Fehler sagt und die andere nicht (QA-Bericht vom 18.11.2026, T1-BAK-001).
part of '../home.dart';

extension _SicherungAblauf on _HomeState {
  /// Sagt, was herauskam. EINE MELDUNG ERSETZT DIE VORIGE: sonst stand nach
  /// einem geglueckten zweiten Versuch noch "nicht gespeichert" da, und das
  /// "Gespeichert" kam erst, wenn der alte Satz abgelaufen war.
  void _sicherungMelden(String text) => _hinweis(text, dauer: const Duration(seconds: 4));

  /// Der rote Satz unter den Knoepfen gilt dem VORIGEN Versuch.
  void _vergissSicherungsfehler() {
    if (st.letzterFehler == 'sicherungPasstNicht') st.vergissFehler();
  }

  /// Fragt "mit oder ohne Dateien", erstellt die Sicherung und sagt, wo sie
  /// liegt — oder dass es nicht ging.
  Future<void> _sicherungErstellen() async {
    // Mit oder ohne die Dateien selbst — ohne ist klein und verschickbar,
    // mit ist vollstaendig (bis 100 MB).
    final mit = await showDialog<bool>(
      context: context,
      builder: (ctx) => Rueckfrage(
        title: Text(t('backup')),
        content: SingleChildScrollView(child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t('backupFilesAsk'), style: mono(size: 12, color: p.muted, height: 1.5)),
              const SizedBox(height: 10),
              Text(t('n_zustellung.sicherungOhne'),
                  style: mono(size: 12, color: p.muted, height: 1.5)),
            ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('backupNoFiles'))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t('backupWithFiles'))),
        ],
      ),
    );
    if (mit == null) return;
    _vergissSicherungsfehler();
    // EIN FEHLER WIRD GESAGT. Bis 22.11.2026 flog er hier still hinaus: der
    // Dialog war zu, eine Datei gab es nicht, und niemand erfuhr warum
    // (QA-Bericht vom 18.11.2026, T1-BAK-001).
    final ({String wo, bool geprueft})? wo;
    try {
      wo = await st.sichere(mitDateien: mit);
    } catch (_) {
      _sicherungMelden(t('backupFailed'));
      return;
    }
    if (wo == null) return;
    final satz = wo.geprueft
        ? '${t('backupSaved')} ${wo.wo}'
        : t('n_rest.sicherungOffen').replaceAll('{name}', wo.wo);
    final ohne = mit ? st.sicherungOhne : const <AnhangEintrag>[];
    if (ohne.isEmpty) return _sicherungMelden(satz);
    if (mounted) await _sagWasFehlt(satz, ohne);
  }

  /// EIN FENSTER UND KEIN STREIFEN: vier Sekunden am unteren Rand uebersieht man,
  /// und dann fehlt nach einem Umzug gerade die groesste Datei.
  Future<void> _sagWasFehlt(String satz, List<AnhangEintrag> ohne) => showDialog<void>(
        context: context,
        builder: (ctx) => Rueckfrage(
          key: const ValueKey('sicherung-ohne'),
          title: Text(t('sicherung.ohneTitel')),
          scrollable: true,
          content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(satz, style: mono(size: 12, color: p.ink, height: 1.5)),
                const SizedBox(height: 10),
                Text(t('sicherung.ohneText'),
                    style: mono(size: 12, color: p.muted, height: 1.5)),
                const SizedBox(height: 10),
                // Die groessten zuerst: sie liegen am Ende der Auswahl.
                for (final a in ohne.reversed.take(8))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('• ${a.name} · ${groesseText(a.groesse, lang)}',
                        style: mono(size: 12, color: p.ink, height: 1.4)),
                  ),
                if (ohne.length > 8)
                  Text(t('sicherung.ohneMehr').replaceFirst('{n}', '${ohne.length - 8}'),
                      style: mono(size: 12, color: p.muted, height: 1.4)),
              ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('close'))),
          ],
        ),
      );

  /// Laesst eine Sicherung waehlen und spielt sie ein. Passt sie nicht zu
  /// diesen Woertern, steht das unter dem Knopf (`sicherungPasstNicht`);
  /// jeder andere Fehler kommt als Meldung, statt still zu verschwinden.
  Future<void> _sicherungEinspielen() async {
    _vergissSicherungsfehler();
    final int? n;
    try {
      n = await st.spieleSicherungEin();
    } catch (_) {
      _sicherungMelden(t('sicherung.einspielenFehler'));
      return;
    }
    if (n == null) return;
    _sicherungMelden('${t('backupRestored')} $n');
    // JETZT SIND WIEDER LEUTE DA, DIE SCHREIBEN KOENNEN. Auf dem neuen Geraet
    // darf BitDM noch nicht melden, und gefragt wurde sonst erst bei der
    // naechsten eigenen Anfrage — also nach einem Umzug womoeglich nie.
    if (st.aktiveKontakte.any((k) => !st.istNotizen(k.id)) || st.gruppen.isNotEmpty) {
      await _frageHinweise('Umzug');
    }
  }

  /// Steht da, solange eine Sicherung eingespielt wird.
  Widget _sicherungLaeuft() => Semantics(
        key: const ValueKey('sicherung-laeuft'),
        liveRegion: true,
        child: Text(t('sicherung.laeuftEin'),
            style: mono(size: 11.5, color: p.ink, height: 1.4)),
      );

  /// Eine ruhige Karte ueber der Chatliste — derselbe Aufbau wie die Karte
  /// "neue Fassung" (updateKarte), damit sie nicht lauter ist als die.
  Widget _sicherungKarte(Key key, String text, String ja, VoidCallback? aufJa,
      VoidCallback? aufNichtJetzt, {Widget? darunter}) {
    if (_m3 != null) {
      return _m3Zettel(
          key,
          'square.and.arrow.down',
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(text, style: M3Schrift.textMittel(p.ink)),
            if (darunter != null) ...[const SizedBox(height: 6), darunter],
          ]),
          knoepfe: [
            M3Knopf(gross(ja), aufJa, ansage: ja),
            M3Knopf(gross(t('sicherung.nichtJetzt')), aufNichtJetzt,
                ansage: t('sicherung.nichtJetzt'), art: M3Art.text),
          ]);
    }
    return Container(
      key: key,
      margin: const EdgeInsets.fromLTRB(17, 8, 17, 0),
      padding: const EdgeInsets.all(11),
      decoration: _deko(
          color: p.surf2,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: p.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(text, style: mono(size: 12, color: p.ink, height: 1.4)),
        if (darunter != null) ...[const SizedBox(height: 6), darunter],
        const SizedBox(height: 8),
        _knopfPaar(
            outlineBtn(ja, aufJa, padding: const EdgeInsets.all(8)),
            outlineBtn(t('sicherung.nichtJetzt'), aufNichtJetzt,
                accent: false, padding: const EdgeInsets.all(8))),
      ]),
    );
  }

  /// GLEICH NACH DEM WIEDERHERSTELLEN: die Woerter bringen die Identitaet
  /// zurueck, Kontakte, Gruppen und Verlauf nur eine Sicherung. Vorher stand
  /// das Einspielen allein in den Einstellungen, und dort sucht nach einem
  /// Umzug niemand (Erstnutzer-Bewertung vom 20.12.2026).
  Widget sicherungAngebotKarte() => _sicherungKarte(
        const ValueKey('sicherung-angebot'),
        t('sicherung.angebotText'),
        t('sicherung.angebotEinspielen'),
        st.sicherungLaeuftEin ? null : () => unawaited(_sicherungEinspielen()),
        st.sicherungLaeuftEin ? null : st.sicherungAngebotWeg,
        darunter: st.sicherungLaeuftEin
            ? _sicherungLaeuft()
            : st.letzterFehler == 'sicherungPasstNicht'
            ? Text(t('backupWrong'),
                style: mono(size: 11.5, color: p.tintInk, height: 1.4))
            : null,
      );

  /// EINMAL NACH EINER WOCHE OHNE SICHERUNG (AppPreferences.sicherungFaellig).
  /// "Nicht jetzt" nimmt sie bis zur naechsten Sicherung weg; abschalten
  /// laesst sie sich in den Einstellungen.
  Widget sicherungErinnerungKarte() => _sicherungKarte(
        const ValueKey('sicherung-erinnerung'),
        t('sicherung.erinnerungText'),
        t('sicherung.erinnerungSichern'),
        st.sicherungLaeuftEin ? null : () => unawaited(_sicherungErstellen()),
        () => unawaited(st.sicherungErinnerungWeg()),
      );
}
