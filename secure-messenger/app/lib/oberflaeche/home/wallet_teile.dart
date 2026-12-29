// wallet_teile.dart — was auf der Wallet-Seite Eingaben haelt, und was sie
// ueber den Server sagt.
//
// EIGENE StatefulWidgets, KEINE FELDER IM build: die Seite zeichnet sich bei
// jeder Nachricht neu. Bis 2.2.0 entstanden die Eingabefelder dabei neu, und
// Adresse, Betrag, Server und halb getippte Woerter waren weg (Nachttest vom
// 22.12.2026, t03 Fund 5).
//
// Teil von home.dart (part).
part of '../home.dart';

/// Oeffentliche Esplora-Server zum Antippen. NUR ANGEBOTEN, nie von selbst
/// genommen: jeder sieht die Adressen der Wallet und die IP.
const _bekannteServer = {
  BitcoinNetz.mainnet: ['https://mempool.space/api', 'https://blockstream.info/api'],
  BitcoinNetz.testnet: ['https://mempool.space/testnet4/api'],
  BitcoinNetz.signet: [
    'https://mempool.space/signet/api',
    'https://blockstream.info/signet/api',
  ],
};

extension _WalletTeile on _HomeState {
  /// Was am Server schiefging, als Satz — nie seine rohe Antwort. Die war bei
  /// einer Abweisung eine halbe Webseite.
  String _walletFehlerText(Object e) => switch (e) {
        WalletOhneNetz() => t(e.text),
        EsploraUnerreichbar() => t('n_wallet.unerreichbar')
            .replaceFirst('{s}', Uri.tryParse(st.wallet?.daten.esplora ?? '')?.host ?? ''),
        EsploraFehler(status: 429) => t('n_wallet.zuViele'),
        EsploraFehler(status: final s?) =>
          t('n_wallet.stoerung').replaceFirst('{c}', '$s'),
        TimeoutException() || IOException() => t('n_wallet.keineAntwort'),
        _ => t('n_wallet.unverstaendlich'),
      };

  /// Warum der Server eine Zahlung nicht nimmt.
  String? _ablehnungText(ZahlungAbgelehnt e) {
    final art = ablehnungAus(e.text);
    if (art != Ablehnung.sonst) return t('n_wallet.grund_${art.name}');
    final g = knotenMeldung(e.text);
    return g == null ? null : t('n_wallet.grund_sonst').replaceFirst('{g}', g);
  }

  /// Immer mit Datum: "Bezahlt am 14:32" sagt nicht, ob das heute war.
  String _tagUndZeit(DateTime utc) {
    final l = utc.toLocal();
    String zwei(int n) => n.toString().padLeft(2, '0');
    final jahr = l.year == DateTime.now().year ? '' : '${l.year} ';
    return '${zwei(l.day)}.${zwei(l.month)}.$jahr'
        '${jahr.isEmpty ? ' ' : ''}${zwei(l.hour)}:${zwei(l.minute)}';
  }

  Widget _walletUeberschrift(String s) => Text(gross(s),
      style: mono(size: 9.5, weight: FontWeight.w600, color: p.dim, spacing: 1.1));

  /// Der Server und der Weg zu einem anderen.
  Widget _walletServerZeile(BuildContext ctx, Wallet w) => Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          Text(t('n_wallet.server').replaceFirst('{s}', Uri.parse(w.daten.esplora).host),
              style: mono(size: 11, color: p.muted)),
          TextButton(
            key: const ValueKey('wallet-server-aendern'),
            onPressed: () => showDialog<void>(
                context: ctx, builder: (_) => _WalletServer(h: this, wallet: w)),
            child: Text(t('n_wallet.serverAendern')),
          ),
        ],
      );

  /// Zahlungen, von denen niemand weiss, ob sie ankamen. Oben auf der Seite,
  /// damit niemand sie uebersieht und einfach neu bezahlt.
  Widget _walletUnklare(BuildContext ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final v in st.unklareZahlungen)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Column(
                key: ValueKey('wallet-unklar-${v.txid}'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _hinweisKasten(t('n_wallet.unklarZeile')
                      .replaceFirst('{b}', '${zahl(btcText(v.sat))} BTC')
                      .replaceFirst('{t}', _tagUndZeit(v.zeit))),
                  Wrap(spacing: 8, children: [
                    TextButton(
                      key: ValueKey('wallet-unklar-ansehen-${v.txid}'),
                      onPressed: () => _zeigeUnklare(ctx, v),
                      child: Text(t('n_wallet.ansehen')),
                    ),
                    TextButton(
                      key: ValueKey('wallet-unklar-vergessen-${v.txid}'),
                      onPressed: () => _vergissUnklare(ctx, v),
                      child: Text(t('n_wallet.vergessen')),
                    ),
                  ]),
                ],
              ),
            ),
        ],
      );

  Future<void> _vergissUnklare(BuildContext ctx, WalletVermerk v) async {
    final ja = await showDialog<bool>(
      context: ctx,
      builder: (c) => Rueckfrage(
        warnend: true,
        backgroundColor: p.surf,
        content: Text(t('n_wallet.vergessenFrage'),
            style: mono(size: 12.5, color: p.ink, height: 1.5)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('cancel'))),
          TextButton(
              key: const ValueKey('wallet-unklar-vergessen-ja'),
              onPressed: () => Navigator.pop(c, true),
              child: Text(t('n_wallet.vergessen'))),
        ],
      ),
    );
    if (ja == true) await st.vergissZahlung(v);
  }
}

/// Neue Wallet anlegen oder eine einspielen.
class _WalletAnlegen extends StatefulWidget {
  const _WalletAnlegen({required this.h});
  final _HomeState h;

  @override
  State<_WalletAnlegen> createState() => _WalletAnlegenState();
}

class _WalletAnlegenState extends State<_WalletAnlegen> {
  _HomeState get h => widget.h;
  Pal get p => h.p;
  String t(String k) => h.t(k);

  var _netz = BitcoinNetz.signet;
  var _mainnetOk = false;

  /// Zweimal "Anlegen" ergaebe zwei Wallets, und die zweite ueberschriebe die
  /// erste, waehrend jemand deren Woerter abschreibt.
  var _arbeitet = false;
  String? _fehler;

  /// Steht am Serverfeld, nicht unten bei den Woertern: dort sucht niemand,
  /// was oben nicht stimmt.
  String? _serverFehler;
  final _amServer = GlobalKey();
  final _woerter = TextEditingController();
  late final _server = TextEditingController(text: _netz.esploraVorgabe);

  @override
  void dispose() {
    _woerter.dispose();
    _server.dispose();
    super.dispose();
  }

  Future<void> _tu(Future<String?> Function() arbeit) async {
    if (_arbeitet) return;
    if (!esploraUrlTaugt(_server.text)) {
      setState(() {
        _fehler = null;
        _serverFehler = t('walletServerHttps');
      });
      // Von "Wallet einspielen" aus liegt das Feld auf einem kleinen Telefon oben
      // ausserhalb.
      await WidgetsBinding.instance.endOfFrame;
      final feld = _amServer.currentContext;
      if (feld != null && feld.mounted) {
        await Scrollable.ensureVisible(feld, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtStart);
      }
      return;
    }
    setState(() {
      _arbeitet = true;
      _fehler = _serverFehler = null;
    });
    String? f;
    try {
      f = await arbeit();
    } on Object {
      f = t('n_wallet.nichtGespeichert');
    }
    if (!mounted) return;
    setState(() {
      _arbeitet = false;
      _fehler = f;
    });
  }

  Future<String?> _legeAn() async {
    // VOR DEM ANLEGEN GEHOLT: danach zeigt die Seite die fertige Wallet, und
    // dieses Widget gibt es nicht mehr.
    final seite = Navigator.of(context).context;
    final w = await h.st.legeWalletAn(_netz, esplora: _server.text.trim());
    if (seite.mounted) await h._zeigeWalletWoerter(seite, w);
    unawaited(h.st.aktualisiereWallet());
    return null;
  }

  Future<String?> _spieleEin() async {
    final e = pruefeWalletWoerter(walletWoerterAus(_woerter.text));
    if (e != null) {
      return t('n_wallet.woerter_${e.art.name}')
          .replaceFirst('{n}', '${e.stelle}')
          .replaceFirst('{w}', e.wort);
    }
    final f = await h.st.spieleWalletEin(_woerter.text, _netz, esplora: _server.text.trim());
    if (f != null) return t(f);
    // Erst jetzt: ein Tippfehler darf nicht alle zwoelf kosten.
    if (mounted) _woerter.clear();
    unawaited(h.st.aktualisiereWallet());
    return null;
  }

  void _waehle(BitcoinNetz n) => setState(() {
        _netz = n;
        _server.text = n.esploraVorgabe;
        _mainnetOk = false;
        _serverFehler = null;
      });

  void _serverGetippt(String _) {
    if (_serverFehler != null) setState(() => _serverFehler = null);
  }

  static const _netze = [
    BitcoinNetz.signet, BitcoinNetz.testnet, BitcoinNetz.regtest, BitcoinNetz.mainnet,
  ];

  /// Auf dem iPhone in "Liquid Glass" (apple_wallet.dart).
  Widget _hand(BuildContext context, bool darf) {
    final meldung = _fehler == null
        ? null
        : h._walletMeldung(_fehler!, key: const ValueKey('wallet-fehler'));
    final einspielen = _woerter.text.trim().isNotEmpty;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      h._appleInfoGruppe(titel: t('walletNet'), zeilen: [
        h.settingCard(
          child: h._appleSegmente(
            [for (final n in _netze) n.code],
            const ['Signet', 'Testnet', 'Regtest', 'Mainnet'],
            _netz.code,
            (c) => _waehle(_netze.firstWhere((n) => n.code == c)),
            nachText: true,
            schluessel: [for (final n in _netze) ValueKey('wallet-wahl-${n.code}')],
          ),
        ),
        if (_netz.echtesGeld)
          h._appleSchalterZeile(
              t('walletMainnetOk'), _mainnetOk, () => setState(() => _mainnetOk = !_mainnetOk),
              key: const ValueKey('wallet-mainnet-ok')),
        KeyedSubtree(
            key: _amServer,
            child: h._walletFeld(context, t('walletServer'), _server,
                key: const ValueKey('wallet-server'), beiAenderung: _serverGetippt)),
      ]),
      if (_serverFehler != null)
        h._walletMeldung(_serverFehler!, key: const ValueKey('wallet-server-taugt-nicht')),
      if (!einspielen) ?meldung,
      h._appleKapsel(t('walletCreate'), darf ? () => _tu(_legeAn) : null, haupt: true, breit: true),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t('walletIntro'), style: systemschrift(11, farbe: p.muted, hoehe: 1.35)),
          h._mehrDazuImFenster(context, 'wallet'),
        ]),
      ),
      h._appleInfoGruppe(titel: t('walletRestore'), zeilen: [
        h._walletFeld(context, t('walletRestoreHint'), _woerter,
            key: const ValueKey('wallet-einspielen-woerter'), zeilen: 2, lernt: false),
      ]),
      if (einspielen) ?meldung,
      h._appleKapsel(t('walletRestore'), darf ? () => _tu(_spieleEin) : null, breit: true),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final darf = (!_netz.echtesGeld || _mainnetOk) && !_arbeitet;
    if (h._apple != null && appleHand) return _hand(context, darf);
    if (h._m3 != null) {
      return h._m3WalletAnlegen(context,
          netze: _netze,
          netz: _netz,
          waehle: _waehle,
          mainnetOk: _mainnetOk,
          umMainnet: () => setState(() => _mainnetOk = !_mainnetOk),
          server: _server,
          serverGetippt: _serverGetippt,
          amServer: _amServer,
          serverFehler: _serverFehler,
          woerter: _woerter,
          fehler: _fehler,
          anlegen: darf ? () => unawaited(_tu(_legeAn)) : null,
          einspielen: darf ? () => unawaited(_tu(_spieleEin)) : null);
    }
    // GESPERRT SIEHT AUCH SO AUS, wie bei der Woerterprobe (identitaet.dart).
    Widget knopf(String text, Future<String?> Function() tun) =>
        h.outlineBtn(text, darf ? () => _tu(tun) : null,
            textColor: darf ? null : p.dim, rahmen: darf ? null : p.line);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(t('walletIntro'), style: h.mono(size: 12, color: p.muted, height: 1.55)),
      h._mehrDazuImFenster(context, 'wallet'),
      const SizedBox(height: 16),
      h._walletUeberschrift(t('walletNet')),
      const SizedBox(height: 6),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final n in _netze)
          ChoiceChip(
            key: ValueKey('wallet-wahl-${n.code}'),
            label: Semantics(
                value: h._gewaehltAmMac(_netz == n),
                child: Text(n.echtesGeld ? 'Mainnet' : n.code, style: h.mono(size: 12, color: p.ink))),
            selected: _netz == n,
            onSelected: (_) => _waehle(n),
          ),
      ]),
      if (_netz.echtesGeld)
        Row(children: [
          Checkbox(
              key: const ValueKey('wallet-mainnet-ok'),
              value: _mainnetOk,
              onChanged: (v) => setState(() => _mainnetOk = v ?? false)),
          Expanded(child: Text(t('walletMainnetOk'), style: h.mono(size: 11, color: p.tintInk, height: 1.4))),
        ]),
      const SizedBox(height: 10),
      KeyedSubtree(key: _amServer, child: mitFeldnamen(context, t('walletServer'), TextField(
        autofillHints: ausfuellen,
        key: const ValueKey('wallet-server'),
        controller: _server,
        onChanged: _serverGetippt,
        autocorrect: false,
        enableSuggestions: false,
        style: h.mono(size: 12, color: p.ink),
        decoration: feldName(context, t('walletServer'), h.mono(size: 11, color: p.dim)),
      ))),
      if (_serverFehler != null) _satz(_serverFehler!, const ValueKey('wallet-server-taugt-nicht')),
      const SizedBox(height: 16),
      knopf(t('walletCreate'), _legeAn),
      const SizedBox(height: 18),
      Feldname(t('walletRestoreHint'), TextField(
        autofillHints: ausfuellen,
        key: const ValueKey('wallet-einspielen-woerter'),
        controller: _woerter,
        minLines: 2,
        maxLines: 5,
        autocorrect: false,
        enableSuggestions: false,
        enableIMEPersonalizedLearning: false,
        style: h.mono(size: 12, color: p.ink),
        decoration: InputDecoration(hintText: t('walletRestoreHint'), hintStyle: h.mono(size: 12, color: p.dim)),
      )),
      if (_fehler != null) _satz(_fehler!, const ValueKey('wallet-fehler')),
      const SizedBox(height: 8),
      knopf(t('walletRestore'), _spieleEin),
    ]);
  }

  Widget _satz(String text, Key key) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Semantics(
          liveRegion: true,
          child: Text(text, key: key, style: h.mono(size: 11.5, color: p.tintInk, height: 1.4)),
        ),
      );
}

/// "An Adresse senden" auf der Wallet-Seite.
class _WalletSenden extends StatefulWidget {
  const _WalletSenden({required this.h, required this.netz, super.key});
  final _HomeState h;
  final BitcoinNetz netz;

  @override
  State<_WalletSenden> createState() => _WalletSendenState();
}

class _WalletSendenState extends State<_WalletSenden> {
  _HomeState get h => widget.h;
  Pal get p => h.p;
  String t(String k) => h.t(k);

  final _ziel = TextEditingController();
  final _betrag = TextEditingController();
  var _alles = false;
  String? _fehler;

  @override
  void dispose() {
    _ziel.dispose();
    _betrag.dispose();
    super.dispose();
  }

  Future<void> _weiter() async {
    final adr = _ziel.text.trim();
    if (skriptFuer(adr, widget.netz) == null) {
      return setState(() => _fehler = t('walletAddrBad'));
    }
    final sat = _alles ? null : satAusBtc(_betrag.text);
    if (!_alles && sat == null) return setState(() => _fehler = t('payErr_betrag'));
    setState(() => _fehler = null);
    final raus = await h._walletRueckfrage(context, ziel: adr, sat: sat);
    if (!raus || !mounted) return;
    _ziel.clear();
    _betrag.clear();
    setState(() => _alles = false);
  }

  /// Auf dem iPhone in "Liquid Glass" (apple_wallet.dart).
  Widget _hand(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          h._appleInfoGruppe(titel: t('walletSendTo'), zeilen: [
            h._walletFeld(context, t('walletSendTo'), _ziel,
                key: const ValueKey('wallet-senden-ziel'),
                platzhalter: widget.netz.echtesGeld ? 'bc1…' : '${widget.netz.hrp}1…'),
            h._walletFeld(context, t('wpAmount'), _betrag,
                key: const ValueKey('wallet-senden-betrag'),
                an: !_alles,
                art: const TextInputType.numberWithOptions(decimal: true)),
            h._appleSchalterZeile(
                t('walletSendAll'), _alles, () => setState(() => _alles = !_alles)),
          ]),
          if (_fehler != null)
            h._walletMeldung(_fehler!, key: const ValueKey('wallet-senden-fehler')),
          h._appleKapsel(t('walletPrepare'), () => unawaited(_weiter()), haupt: true, breit: true),
        ]),
      );

  @override
  Widget build(BuildContext context) => h._apple != null && appleHand
      ? _hand(context)
      : h._m3 != null
      ? h._m3WalletSenden(context,
          netz: widget.netz,
          ziel: _ziel,
          betrag: _betrag,
          alles: _alles,
          umAlles: () => setState(() => _alles = !_alles),
          fehler: _fehler,
          weiter: () => unawaited(_weiter()))
      : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        h._walletUeberschrift(t('walletSendTo')),
        Feldname(t('walletSendTo'), TextField(
          autofillHints: ausfuellen,
          key: const ValueKey('wallet-senden-ziel'),
          controller: _ziel,
          autocorrect: false,
          enableSuggestions: false,
          style: h.mono(size: 12, color: p.ink),
          decoration: InputDecoration(
              hintText: widget.netz.echtesGeld ? 'bc1…' : '${widget.netz.hrp}1…',
              hintStyle: h.mono(size: 12, color: p.dim)),
        )),
        Row(children: [
          Expanded(
            child: Feldname(t('wpAmount'), TextField(
              autofillHints: ausfuellen,
              key: const ValueKey('wallet-senden-betrag'),
              controller: _betrag,
              enabled: !_alles,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: h.mono(size: 12, color: p.ink),
              decoration: InputDecoration(hintText: t('wpAmount'), hintStyle: h.mono(size: 12, color: p.dim)),
            )),
          ),
          Checkbox(value: _alles, onChanged: (v) => setState(() => _alles = v ?? false)),
          Text(t('walletSendAll'), style: h.mono(size: 11.5, color: p.muted)),
        ]),
        if (_fehler != null)
          Text(_fehler!, key: const ValueKey('wallet-senden-fehler'), style: h.mono(size: 11, color: p.tintInk)),
        const SizedBox(height: 8),
        h.outlineBtn(t('walletPrepare'), () => unawaited(_weiter())),
      ]);
}

/// Einen anderen Esplora-Server einstellen. Bis 2.2.0 ging das nach dem
/// Anlegen nicht mehr (Fund 19).
class _WalletServer extends StatefulWidget {
  const _WalletServer({required this.h, required this.wallet});
  final _HomeState h;
  final Wallet wallet;

  @override
  State<_WalletServer> createState() => _WalletServerState();
}

class _WalletServerState extends State<_WalletServer> {
  _HomeState get h => widget.h;
  Pal get p => h.p;
  String t(String k) => h.t(k);

  late final _feld = TextEditingController(text: widget.wallet.daten.esplora);
  var _arbeitet = false;
  String? _fehler;

  @override
  void dispose() {
    _feld.dispose();
    super.dispose();
  }

  Future<void> _nimm() async {
    final neu = _feld.text.trim();
    if (!esploraUrlTaugt(neu)) return setState(() => _fehler = t('walletServerHttps'));
    if (neu == widget.wallet.daten.esplora) return Navigator.pop(context);
    setState(() => _arbeitet = true);
    try {
      await h.st.setzeWalletServer(neu);
    } on Object {
      if (!mounted) return;
      return setState(() {
        _arbeitet = false;
        _fehler = t('n_wallet.serverNichtGespeichert');
      });
    }
    unawaited(h.st.aktualisiereWallet());
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Rueckfrage(
        backgroundColor: p.surf,
        title: Text(t('n_wallet.serverAendern'),
            style: h.mono(size: 15, weight: FontWeight.w600, color: p.ink)),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            mitFeldnamen(context, t('walletServer'), TextField(
              autofillHints: ausfuellen,
              key: const ValueKey('wallet-server-feld'),
              controller: _feld,
              autocorrect: false,
              enableSuggestions: false,
              style: h.mono(size: 12, color: p.ink),
              decoration: feldName(context, t('walletServer'), h.mono(size: 11, color: p.dim)),
            )),
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final s in _bekannteServer[widget.wallet.netz] ?? const <String>[])
                ActionChip(
                  key: ValueKey('wallet-server-$s'),
                  label: Text(Uri.parse(s).host, style: h.mono(size: 11.5, color: p.ink)),
                  // Googles Vorschlagschip (AssistChipTokens).
                  backgroundColor: h._m3 == null ? null : Colors.transparent,
                  side: h._m3 == null ? null : BorderSide(color: h._m3!.s.outlineVariant),
                  shape: h._m3 == null
                      ? null
                      : RoundedRectangleBorder(borderRadius: BorderRadius.circular(M3Ecke.klein)),
                  onPressed: () => setState(() {
                    _feld.text = s;
                    _fehler = null;
                  }),
                ),
            ]),
            if (_fehler != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_fehler!, key: const ValueKey('wallet-server-fehler'),
                    style: h.mono(size: 11.5, color: p.tintInk, height: 1.4)),
              ),
            const SizedBox(height: 10),
            Text(t('n_wallet.serverHinweis'), style: h.mono(size: 11, color: p.muted, height: 1.5)),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(t('cancel'))),
          TextButton(
              key: const ValueKey('wallet-server-nehmen'),
              onPressed: _arbeitet ? null : _nimm,
              child: Text(t('n_wallet.serverNehmen'))),
        ],
      );
}
