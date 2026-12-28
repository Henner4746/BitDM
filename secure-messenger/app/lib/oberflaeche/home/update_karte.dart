// update_karte.dart — was von einer neuen Fassung zu sehen ist: die Karte ueber der Chatliste,
// die Zeilen unter "Ueber BitDM" und die Rueckfrage unter Android.
//
// Teil von home.dart (part). Was wann geschieht, steht in core/update/update_ablauf.dart; welche
// Karte dran ist, sagt app_state_update.dart.
part of '../home.dart';

extension _UpdateKarten on _HomeState {
  /// Eine ruhige Karte ueber der Chatliste.
  ///
  /// KEIN ALARM UND KEINE SPERRE: BitDM bleibt voll benutzbar. Beim blossen Hinweis nimmt
  /// "Spaeter" sie fuer genau diese Fassung weg, wie bisher; liegt etwas bereit, bis zum
  /// naechsten Start.
  Widget updateKarte(UpdateKarte k) {
    final (knopf, weg) = (_updateKnopf(k), _updateWeg(k));
    final key = ValueKey(k == UpdateKarte.hinweis ? 'update-hinweis' : 'update-${k.name}');
    if (_m3 != null) {
      return _m3Zettel(
          key,
          switch (k) {
            UpdateKarte.misslungen || UpdateKarte.verworfen => 'exclamationmark.triangle.fill',
            UpdateKarte.fertig => 'checkmark',
            _ => 'arrow.clockwise',
          },
          _updateText(k),
          knoepfe: [
            if (knopf != null) M3Knopf(gross(knopf.$1), knopf.$2, ansage: knopf.$1),
            M3Knopf(gross(weg.$1), weg.$2, ansage: weg.$1, art: M3Art.text),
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
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _updateText(k),
        const SizedBox(height: 8),
        if (knopf != null)
          _knopfPaar(
              outlineBtn(knopf.$1, knopf.$2, padding: const EdgeInsets.all(8)),
              outlineBtn(weg.$1, weg.$2, accent: false, padding: const EdgeInsets.all(8)))
        else
          outlineBtn(weg.$1, weg.$2, accent: false, padding: const EdgeInsets.all(8)),
      ]),
    );
  }

  Widget _updateText(UpdateKarte k) {
    final u = st.update;
    final zeilen = [
      switch (k) {
        UpdateKarte.hinweis => t('updateAvail'),
        UpdateKarte.angeboten => t('n_update.verfuegbar'),
        UpdateKarte.laedt => t('n_update.laedt'),
        UpdateKarte.bereit => t(switch (u?.art) {
            UpdateArt.androidPaket => 'n_update.androidBereit',
            UpdateArt.macPaket => 'n_update.macBereit',
            _ => 'n_update.bereit',
          }),
        UpdateKarte.misslungen => t('n_update.misslungen'),
        UpdateKarte.verworfen => t('n_update.verworfen'),
        UpdateKarte.fertig => t('n_update.fertig'),
      },
      if (k == UpdateKarte.bereit && u?.art == UpdateArt.macPaket) t('n_update.macSchritte'),
      if (k == UpdateKarte.angeboten && u?.mangel != null)
        t('n_update.mangel_${u!.mangel!.name}'),
    ];
    final neu = k == UpdateKarte.fertig ? appFassung : st.neuesteFassung ?? '';
    return Text(
        zeilen
            .join(k == UpdateKarte.bereit ? '\n\n' : ' ')
            .replaceAll('{neu}', neu)
            .replaceAll('{alt}', appFassung)
            .replaceAll('{p}', '${u?.prozent ?? 0}'),
        style: mono(size: 12, color: p.ink, height: 1.4));
  }

  /// Der Knopf, der etwas tut. Null, wo es nur zu lesen gibt.
  ///
  /// BEI [UpdateKarte.verworfen] KEIN WEG ZUR WEBSEITE: stimmt die Unterschrift nicht, ist
  /// vielleicht mehr als ein Server betroffen, und BitDM schickt niemanden dorthin.
  (String, VoidCallback)? _updateKnopf(UpdateKarte k) => switch (k) {
        // IM BROWSER GIBT ES NICHTS ZU INSTALLIEREN: "Neu laden" holt die Seite, und der Server
        // liefert die neue Fassung aus.
        UpdateKarte.hinweis => kIsWeb
            ? (t('updateReload'), browserNeuLaden)
            : (t('updateSite'), () => _oeffneLink('https://bitdm.net')),
        UpdateKarte.misslungen =>
          (t('updateSite'), () => _oeffneLink('https://bitdm.net')),
        UpdateKarte.angeboten => (t('n_update.laden'), () => unawaited(_ladeUpdate())),
        UpdateKarte.bereit => (
            t(switch (st.update?.art) {
              UpdateArt.androidPaket => 'n_update.installieren',
              UpdateArt.macPaket => 'n_update.macOeffnen',
              _ => 'n_update.neuStarten',
            }),
            () => unawaited(_neuStarten())
          ),
        UpdateKarte.laedt || UpdateKarte.verworfen || UpdateKarte.fertig => null,
      };

  /// Der Knopf, der die Karte wegnimmt.
  (String, VoidCallback) _updateWeg(UpdateKarte k) => switch (k) {
        UpdateKarte.hinweis => (t('updateLater'), () => unawaited(st.updateSpaeter())),
        UpdateKarte.laedt => (t('cancel'), () => st.update?.brichAb()),
        UpdateKarte.verworfen => (t('close'), () => st.update?.spaeter()),
        UpdateKarte.fertig => (t('close'), st.updateGesehen),
        _ => (t('updateLater'), () => st.update?.spaeter()),
      };

  /// Unter "Ueber BitDM": wie es steht, auch nach "Spaeter", und der Schalter, wo er etwas
  /// bewirkt.
  List<Widget> _updateTeile() {
    final u = st.update;
    if (u == null) return const [];
    if (!u.artBekannt) unawaited(u.frageArt());
    final k = switch (u.lage) {
      UpdateLage.nichts || UpdateLage.richtetEin => null,
      UpdateLage.hinweis => UpdateKarte.hinweis,
      UpdateLage.angeboten => UpdateKarte.angeboten,
      UpdateLage.laedt => UpdateKarte.laedt,
      UpdateLage.bereit => UpdateKarte.bereit,
      UpdateLage.misslungen => UpdateKarte.misslungen,
      UpdateLage.verworfen => UpdateKarte.verworfen,
    };
    final knopf = k == null ? null : _updateKnopf(k);
    return [
      KeyedSubtree(
        key: const ValueKey('update-stand'),
        child: settingCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (k == null)
              Text(t('n_update.nichts'), style: mono(size: 12, color: p.muted, height: 1.4))
            else
              _updateText(k),
            if (knopf != null) ...[
              const SizedBox(height: 8),
              outlineBtn(knopf.$1, knopf.$2, padding: const EdgeInsets.all(8)),
            ],
          ]),
        ),
      ),
      if (u.art.vonSelbst) ...[
        const SizedBox(height: 3),
        KeyedSubtree(
          key: const ValueKey('update-schalter'),
          child: toggleRow(
              t('n_update.schalter'),
              t('n_update.schalterSub'),
              st.einstellungen.updateVonSelbst,
              () => unawaited(st.setzeEinstellungen(st.einstellungen
                  .copyWith(updateVonSelbst: !st.einstellungen.updateVonSelbst)))),
        ),
      ],
    ];
  }

  Future<void> _ladeUpdate() async {
    final u = st.update;
    if (u == null) return;
    // NUR UNTER ANDROID MIT RUECKFRAGE: F-Droid verlangt vor dem Nachladen eine ausdrueckliche
    // Zustimmung, die auch sagt, dass niemand dort die Datei prueft.
    await u.laden(frage: u.art == UpdateArt.androidPaket ? _frageNachAndroid : null);
  }

  Future<bool> _frageNachAndroid(UpdateDatei datei) async {
    if (!mounted) return false;
    final neu = st.neuesteFassung ?? '';
    final ja = await showDialog<bool>(
      context: context,
      builder: (ctx) => Rueckfrage(
        key: const ValueKey('update-frage'),
        title: Text(t('n_update.androidTitel').replaceFirst('{neu}', neu)),
        scrollable: true,
        content: Text(
            t('n_update.androidFrage')
                .replaceFirst('{groesse}', groesseText(datei.groesse, lang)),
            style: mono(size: 12, color: p.ink, height: 1.5)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('cancel'))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t('n_update.laden'))),
        ],
      ),
    );
    return ja ?? false;
  }

  /// "Neu starten". WAEHRENDDESSEN STEHT NUR DER RING DA, wie beim Anlegen und Loeschen: es
  /// dauert ein paar Sekunden, und in der Zeit soll niemand eine Nachricht anfangen, die der
  /// Neustart abschneidet.
  Future<void> _neuStarten() async {
    final hindernis = st.updateHindernis;
    if (hindernis != null) {
      _hinweisLang(t('n_update.besetzt')
          .replaceFirst('{grund}', t('n_update.grund_${hindernis.name}')));
      return;
    }
    _sichereEntwurf();
    final vorher = screen;
    setState(() {
      _richtetEin = true;
      screen = 'creating';
    });
    await st.richteUpdateEin();
    // HIER NUR, WENN ES NICHT GING oder Android jetzt fragt. Sonst endet BitDM darin.
    if (!mounted) return;
    setState(() {
      _richtetEin = false;
      if (screen == 'creating') screen = vorher;
    });
  }
}
