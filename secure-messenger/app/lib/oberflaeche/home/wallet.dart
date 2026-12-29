// wallet.dart — die Seite der eingebauten Bitcoin-Wallet und das Bezahlen
// aus dem Chat (Stufe 3 und 4). EXPERIMENTELL, NICHT AUDITIERT.
//
// Teil von home.dart (part). Die Wallet selbst steht in lib/core/wallet/,
// die Anbindung in AppState ("Eingebaute Wallet").
//
// REGELN WIE BEI DER ZAHLUNGSANFRAGE: nichts geht ohne eine Rueckfrage
// hinaus, die Ziel (vollstaendig), Betrag, Gebuehr und Summe zeigt.
part of '../home.dart';

extension _Wallet on _HomeState {
  /// In "Liquid Glass" steht auch diese Seite in einer Spalte.
  double _walletRand(BuildContext ctx) =>
      _apple == null ? 20 : math.max(20, (MediaQuery.sizeOf(ctx).width - 640) / 2);

  void oeffneWallet() {
    unawaited(st.ladeWallet().then((_) {
      // BEI JEDEM OEFFNEN. Bis 2.2.0 nur ohne Stand: Geld, das inzwischen da
      // war, fehlte dann, bis jemand "Aktualisieren" antippte.
      if (st.wallet != null) unawaited(st.aktualisiereWallet(schnell: true));
    }));
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (ctx) => ListenableBuilder(
        listenable: st,
        builder: (ctx, _) => _m3 != null
            ? _m3Unterseite(ctx,
                key: const ValueKey('wallet-seite'), titel: t('wallet'), kind: _walletInhalt(ctx))
            : _apple != null && appleHand
            ? _handUnterseite(ctx,
                key: const ValueKey('wallet-seite'),
                titel: t('wallet'),
                kind: _walletInhalt(ctx))
            : UnterDemTitel(child: Scaffold(
          key: const ValueKey('wallet-seite'),
          backgroundColor: p.bg,
          appBar: AppBar(
            backgroundColor: _retro?.titelA ?? p.bg,
            foregroundColor: _retro?.aufTitel ?? p.ink,
            title: Text(t('wallet'),
                style: mono(size: 15, weight: FontWeight.w600, color: _retro?.aufTitel ?? p.ink)),
          ),
          body: _escapeAusFeld(SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(_walletRand(ctx), 8, _walletRand(ctx), 28),
              child: _walletInhalt(ctx),
            ),
          )),
        )),
      ),
    ));
  }

  Widget _walletInhalt(BuildContext ctx) => !st.walletMoeglich
      ? Text(t('walletWeb'), style: mono(size: 12.5, color: p.muted))
      : st.wallet != null
          ? _walletAnsicht(ctx)
          : st.walletUnlesbar
              ? _walletUnlesbar(ctx)
              : _WalletAnlegen(h: this);

  Widget _netzMarke(BitcoinNetz n) => _m3 != null ? _m3NetzMarke(n) : Container(
        key: ValueKey('wallet-netz-${n.code}'),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: _deko(
            color: n.echtesGeld ? p.tint : p.surf2,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: n.echtesGeld ? p.tintLine : p.line)),
        child: Text(gross(n.echtesGeld ? 'Mainnet' : t('payTestnet').replaceFirst('{n}', n.code)),
            style: mono(size: 9, weight: FontWeight.w600, color: n.echtesGeld ? p.tintInk : p.accLight, spacing: 1)),
      );

  /// Die Ablage der Wallet liess sich nicht lesen (AppState.walletUnlesbar).
  /// KEIN "Neue Wallet anlegen": die neue ueberschriebe die alte.
  Widget _walletUnlesbar(BuildContext ctx) => Column(
        key: const ValueKey('wallet-unlesbar'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _hinweisKasten(t('n_sicher.walletUnlesbar')),
          const SizedBox(height: 16),
          outlineBtn(t('keyStoreRetry'), () async {
            await st.ladeWallet();
            if (st.wallet != null) unawaited(st.aktualisiereWallet());
          }),
          const SizedBox(height: 8),
          _walletLoeschenKnopf(ctx),
        ],
      );

  /// Mit Bildschirmschutz (geheimnisSichtbar), wie die Identitaetswoerter.
  Future<void> _zeigeWalletWoerter(BuildContext ctx, List<String> woerter) async {
    await st.geheimnisSichtbar(true);
    try {
      if (ctx.mounted) await _walletWoerterDialog(ctx, woerter);
    } finally {
      await st.geheimnisSichtbar(false);
    }
  }

  Future<void> _walletWoerterDialog(BuildContext ctx, List<String> woerter) => showDialog<void>(
        context: ctx,
        barrierDismissible: false,
        builder: (c) => Rueckfrage(
          backgroundColor: p.surf,
          title: Text(t('walletWordsTitle'), style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
          // IN MATERIAL STEHT DIE BREITE FEST: ein Fenster fragt seinen Inhalt sonst, wie breit er
          // sein will, und das beantwortet die Liste nicht. Auf breiten Schirmen blieb es leer.
          content: SizedBox(width: _m3 != null ? double.maxFinite : null, child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t('walletWordsText'), style: mono(size: 11.5, color: p.tintInk, height: 1.5)),
              const SizedBox(height: 12),
              if (_m3 != null) _woerterListe(woerter, imDialog: true) else
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (var i = 0; i < woerter.length; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                    decoration: _deko(border: Border.all(color: p.line), borderRadius: BorderRadius.circular(4)),
                    child: Text('${i + 1}. ${woerter[i]}', style: mono(size: 13, color: p.ink)),
                  ),
              ]),
            ]),
          )),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: Text(t('walletWordsDone'))),
          ],
        ),
      );

  Widget _walletAnsicht(BuildContext ctx) {
    if (_apple != null && appleHand) return _handWalletAnsicht(ctx);
    if (_m3 != null) return _m3WalletAnsicht(ctx);
    final w = st.wallet!;
    final s = st.walletStand;
    final ohneNetz = st.walletOhneNetz;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // Wrap: bei grosser Schrift rutscht der Knopf unter die Marke, statt
      // rechts hinauszulaufen.
      SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _netzMarke(w.netz),
            TextButton(
              key: const ValueKey('wallet-aktualisieren'),
              onPressed: st.walletLaedt ? null : () => st.aktualisiereWallet(),
              child: Text(st.walletLaedt ? t('walletLoading') : t('walletRefresh')),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      Text(gross(t('walletBalance')), style: mono(size: 9.5, weight: FontWeight.w600, color: p.dim, spacing: 1.1)),
      // "…" heisst "wird geladen" — ohne Netz kommt nichts.
      // Nach einem Fehler auch nicht mehr.
      Text(s == null
              ? (ohneNetz == null && st.walletFehler == null ? '…' : '–')
              : '${zahl(btcText(s.bestaetigt + s.wechselUnterwegs))} BTC',
          key: const ValueKey('wallet-guthaben'),
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: p.ink)),
      if (s != null && s.unbestaetigt != s.wechselUnterwegs)
        Text('+ ${zahl(btcText(s.unbestaetigt - s.wechselUnterwegs))} BTC ${t('walletPending')}', style: mono(size: 11.5, color: p.muted)),
      if (ohneNetz != null || st.walletFehler != null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
              ohneNetz != null
                  ? t(ohneNetz.text)
                  : _walletFehlerText(st.walletFehler!),
              key: const ValueKey('wallet-netz-hinweis'),
              style: mono(size: 11, color: p.tintInk, height: 1.4)),
        ),
      _walletServerZeile(ctx, w),
      _walletUnklare(ctx),
      const SizedBox(height: 18),
      if (s != null) ...[
        Text(gross(t('walletReceive')), style: mono(size: 9.5, weight: FontWeight.w600, color: p.dim, spacing: 1.1)),
        const SizedBox(height: 6),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            padding: const EdgeInsets.all(6),
            color: Colors.white,
            child: QrBild('bitcoin:${s.empfangsAdresse}',
                vordergrund: Colors.black, hintergrund: Colors.white, kante: 120,
                ansage: t('n_vorlesen.qrWallet')),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_Zahlung._inGruppen(s.empfangsAdresse),
                  key: const ValueKey('wallet-empfangsadresse'),
                  style: mono(size: 12.5, color: p.ink, height: 1.5)),
              TextButton(
                onPressed: () {
                  unawaited(Clipboard.setData(ClipboardData(text: s.empfangsAdresse)));
                  _hinweis(t('payCopied'));
                },
                child: Text(t('payCopy')),
              ),
            ]),
          ),
        ]),
        const SizedBox(height: 18),
        // MIT SCHLUESSEL: kommt darueber eine Zeile dazu, bleibt das Feld
        // dasselbe und der getippte Text stehen.
        _WalletSenden(key: const ValueKey('wallet-senden'), h: this, netz: w.netz),
        const SizedBox(height: 18),
        Text(gross(t('walletHistory')), style: mono(size: 9.5, weight: FontWeight.w600, color: p.dim, spacing: 1.1)),
        const SizedBox(height: 6),
        if (s.verlauf.isEmpty)
          Text(t('walletNoHistory'), style: mono(size: 11.5, color: p.muted))
        else
          for (final b in s.verlauf.take(30))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Expanded(
                  child: Text('${b.txid.substring(0, 10)}…  ${b.bestaetigt ? (b.zeit == null ? '' : zeitVon(b.zeit!)) : t('walletUnconfirmed')}',
                      style: mono(size: 11, color: p.muted)),
                ),
                Text('${b.saldo >= 0 ? '+' : ''}${zahl(btcText(b.saldo))} BTC',
                    style: mono(size: 12, weight: FontWeight.w600, color: b.saldo >= 0 ? p.accLight : p.ink)),
              ]),
            ),
      ],
      const SizedBox(height: 24),
      // WIE DIE WOERTER DER IDENTITAET: nur nach frischer Anmeldung
      // (Review von PR #51). Diese Woerter SIND das Geld.
      outlineBtn(t('walletShowWords'), () async {
        if (!await frischBestaetigt()) return;
        if (!ctx.mounted) return;
        await _zeigeWalletWoerter(ctx, w.daten.woerter);
      }),
      const SizedBox(height: 8),
      _walletLoeschenKnopf(ctx),
    ]);
  }

  Widget _walletLoeschenKnopf(BuildContext ctx) =>
      outlineBtn(t('walletDelete'), () => unawaited(_loescheWalletNachFrage(ctx)));

  Future<void> _loescheWalletNachFrage(BuildContext ctx) async {
    final ja = await showDialog<bool>(
      context: ctx,
      builder: (c) => Rueckfrage(
        warnend: true,
        backgroundColor: p.surf,
        content: Text(t('walletDeleteAsk'), style: mono(size: 12.5, color: p.ink, height: 1.5)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('cancel'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(t('walletDelete'))),
        ],
      ),
    );
    if (ja != true || !await frischBestaetigt()) return;
    // Der Satz vom letzten Versuch gilt nicht mehr.
    Melder.raeume();
    try {
      await st.loescheWallet();
    } on Object {
      // Der Schluesselspeicher antwortet nicht: dann ist sie noch da.
      _hinweisBleibt(t('n_sicher.walletNichtGeloescht'));
    }
  }
}
