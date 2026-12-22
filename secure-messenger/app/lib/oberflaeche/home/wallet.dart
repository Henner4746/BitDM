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
  void oeffneWallet() {
    unawaited(st.ladeWallet().then((_) {
      if (st.wallet != null && st.walletStand == null) unawaited(st.aktualisiereWallet());
    }));
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (ctx) => ListenableBuilder(
        listenable: st,
        builder: (ctx, _) => Scaffold(
          key: const ValueKey('wallet-seite'),
          backgroundColor: p.bg,
          appBar: AppBar(
            backgroundColor: p.bg,
            foregroundColor: p.ink,
            title: Text(t('wallet'), style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
          ),
          body: _escapeAusFeld(SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              child: !st.walletMoeglich
                  ? Text(t('walletWeb'), style: mono(size: 12.5, color: p.muted))
                  : (st.wallet != null
                      ? _walletAnsicht(ctx)
                      : (st.walletUnlesbar ? _walletUnlesbar(ctx) : _walletAnlegen(ctx))),
            ),
          )),
        ),
      ),
    ));
  }

  Widget _netzMarke(BitcoinNetz n) => Container(
        key: ValueKey('wallet-netz-${n.code}'),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
            color: n.echtesGeld ? p.tint : p.surf2,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: n.echtesGeld ? p.tintLine : p.line)),
        child: Text(n.echtesGeld ? 'MAINNET' : t('payTestnet').replaceFirst('{n}', n.code).toUpperCase(),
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

  Widget _walletAnlegen(BuildContext ctx) {
    var netz = BitcoinNetz.signet;
    var mainnetOk = false;
    final woerter = TextEditingController();
    final server = TextEditingController(text: netz.esploraVorgabe);
    String? fehler;
    return StatefulBuilder(builder: (ctx, neu) {
      final darf = !netz.echtesGeld || mainnetOk;
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t('walletIntro'), style: mono(size: 12, color: p.muted, height: 1.55)),
        const SizedBox(height: 16),
        Text(t('walletNet').toUpperCase(), style: mono(size: 9.5, weight: FontWeight.w600, color: p.dim, spacing: 1.1)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final n in [BitcoinNetz.signet, BitcoinNetz.testnet, BitcoinNetz.regtest, BitcoinNetz.mainnet])
            ChoiceChip(
              key: ValueKey('wallet-wahl-${n.code}'),
              label: Text(n.echtesGeld ? 'Mainnet' : n.code, style: mono(size: 12, color: p.ink)),
              selected: netz == n,
              onSelected: (_) => neu(() {
                netz = n;
                server.text = n.esploraVorgabe;
                mainnetOk = false;
              }),
            ),
        ]),
        if (netz.echtesGeld)
          Row(children: [
            Checkbox(
                key: const ValueKey('wallet-mainnet-ok'),
                value: mainnetOk,
                onChanged: (v) => neu(() => mainnetOk = v ?? false)),
            Expanded(child: Text(t('walletMainnetOk'), style: mono(size: 11, color: p.tintInk, height: 1.4))),
          ]),
        const SizedBox(height: 10),
        TextField(
          controller: server,
          style: mono(size: 12, color: p.ink),
          decoration: InputDecoration(labelText: t('walletServer'), labelStyle: mono(size: 11, color: p.dim)),
        ),
        const SizedBox(height: 16),
        outlineBtn(t('walletCreate'), darf
            ? () async {
                if (!esploraUrlTaugt(server.text)) {
                  neu(() => fehler = 'walletServerHttps');
                  return;
                }
                final w = await st.legeWalletAn(netz, esplora: server.text.trim());
                if (!ctx.mounted) return;
                await _zeigeWalletWoerter(ctx, w);
                unawaited(st.aktualisiereWallet());
              }
            : null),
        const SizedBox(height: 18),
        TextField(
          key: const ValueKey('wallet-einspielen-woerter'),
          controller: woerter,
          minLines: 2,
          maxLines: 3,
          autocorrect: false,
          enableSuggestions: false,
          enableIMEPersonalizedLearning: false,
          style: mono(size: 12, color: p.ink),
          decoration: InputDecoration(hintText: t('walletRestoreHint'), hintStyle: mono(size: 12, color: p.dim)),
        ),
        if (fehler != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(t(fehler!), key: const ValueKey('wallet-fehler'),
                style: mono(size: 11.5, color: p.tintInk, height: 1.4)),
          ),
        const SizedBox(height: 8),
        outlineBtn(t('walletRestore'), darf
            ? () async {
                if (!esploraUrlTaugt(server.text)) {
                  neu(() => fehler = 'walletServerHttps');
                  return;
                }
                final f = await st.spieleWalletEin(woerter.text, netz, esplora: server.text.trim());
                woerter.clear();
                neu(() => fehler = f);
                if (f == null) unawaited(st.aktualisiereWallet());
              }
            : null),
      ]);
    });
  }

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
        builder: (c) => AlertDialog(
          backgroundColor: p.surf,
          title: Text(t('walletWordsTitle'), style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t('walletWordsText'), style: mono(size: 11.5, color: p.tintInk, height: 1.5)),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (var i = 0; i < woerter.length; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                    decoration: BoxDecoration(border: Border.all(color: p.line), borderRadius: BorderRadius.circular(4)),
                    child: Text('${i + 1}. ${woerter[i]}', style: mono(size: 13, color: p.ink)),
                  ),
              ]),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: Text(t('walletWordsDone'))),
          ],
        ),
      );

  Widget _walletAnsicht(BuildContext ctx) {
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
      Text(t('walletBalance').toUpperCase(), style: mono(size: 9.5, weight: FontWeight.w600, color: p.dim, spacing: 1.1)),
      // "…" heisst "wird geladen" — ohne Netz kommt nichts.
      Text(s == null ? (ohneNetz == null ? '…' : '–') : '${btcText(s.bestaetigt)} BTC',
          key: const ValueKey('wallet-guthaben'),
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: p.ink)),
      if (s != null && s.unbestaetigt != 0)
        Text('+ ${btcText(s.unbestaetigt)} BTC ${t('walletPending')}', style: mono(size: 11.5, color: p.muted)),
      if (ohneNetz != null || st.walletFehler != null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
              ohneNetz != null
                  ? t(ohneNetz.text)
                  : t('wpErrNetz').replaceFirst('{e}', st.walletFehler!),
              key: const ValueKey('wallet-netz-hinweis'),
              style: mono(size: 11, color: p.tintInk, height: 1.4)),
        ),
      const SizedBox(height: 18),
      if (s != null) ...[
        Text(t('walletReceive').toUpperCase(), style: mono(size: 9.5, weight: FontWeight.w600, color: p.dim, spacing: 1.1)),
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
        _walletSenden(ctx, w, s),
        const SizedBox(height: 18),
        Text(t('walletHistory').toUpperCase(), style: mono(size: 9.5, weight: FontWeight.w600, color: p.dim, spacing: 1.1)),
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
                Text('${b.saldo >= 0 ? '+' : ''}${btcText(b.saldo)} BTC',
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

  Widget _walletLoeschenKnopf(BuildContext ctx) => outlineBtn(t('walletDelete'), () async {
        final ja = await showDialog<bool>(
          context: ctx,
          builder: (c) => AlertDialog(
            backgroundColor: p.surf,
            content: Text(t('walletDeleteAsk'), style: mono(size: 12.5, color: p.ink, height: 1.5)),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('cancel'))),
              TextButton(onPressed: () => Navigator.pop(c, true), child: Text(t('walletDelete'))),
            ],
          ),
        );
        if (ja != true) return;
        try {
          await st.loescheWallet();
        } on Object {
          // Der Schluesselspeicher antwortet nicht: dann ist sie noch da.
          _hinweis(t('n_sicher.walletNichtGeloescht'));
        }
      });

  Widget _walletSenden(BuildContext ctx, Wallet w, WalletStand s) {
    final ziel = TextEditingController();
    final betrag = TextEditingController();
    var alles = false;
    String? fehler;
    return StatefulBuilder(builder: (ctx, neu) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t('walletSendTo').toUpperCase(), style: mono(size: 9.5, weight: FontWeight.w600, color: p.dim, spacing: 1.1)),
          TextField(
            key: const ValueKey('wallet-senden-ziel'),
            controller: ziel,
            autocorrect: false,
            enableSuggestions: false,
            style: mono(size: 12, color: p.ink),
            decoration: InputDecoration(hintText: w.netz.echtesGeld ? 'bc1…' : '${w.netz.hrp}1…', hintStyle: mono(size: 12, color: p.dim)),
          ),
          Row(children: [
            Expanded(
              child: TextField(
                key: const ValueKey('wallet-senden-betrag'),
                controller: betrag,
                enabled: !alles,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: mono(size: 12, color: p.ink),
                decoration: InputDecoration(hintText: t('wpAmount'), hintStyle: mono(size: 12, color: p.dim)),
              ),
            ),
            Checkbox(value: alles, onChanged: (v) => neu(() => alles = v ?? false)),
            Text(t('walletSendAll'), style: mono(size: 11.5, color: p.muted)),
          ]),
          if (fehler != null)
            Text(fehler!, key: const ValueKey('wallet-senden-fehler'), style: mono(size: 11, color: p.tintInk)),
          const SizedBox(height: 8),
          outlineBtn(t('walletPrepare'), () async {
            final adr = ziel.text.trim();
            if (skriptFuer(adr, w.netz) == null) return neu(() => fehler = t('walletAddrBad'));
            final sat = alles ? null : satAusBtc(betrag.text);
            if (!alles && sat == null) return neu(() => fehler = t('payErr_betrag'));
            neu(() => fehler = null);
            final txid = await _walletRueckfrage(ctx, ziel: adr, sat: sat);
            if (txid != null) {
              ziel.clear();
              betrag.clear();
            }
          }),
        ]));
  }

  /// Die Rueckfrage vor dem Senden: Ziel GANZ, Betrag, Gebuehr waehlbar, Summe.
  /// Liefert die txid, wenn gesendet wurde. Mit [chatId] geht danach ein
  /// Beleg in den Chat (Stufe 4).
  Future<String?> _walletRueckfrage(BuildContext ctx,
      {required String ziel, required int? sat, String? chatId, String? anfrageId, String? von}) async {
    final w = st.wallet!;
    if (st.walletStand == null) await st.aktualisiereWallet();
    ({double schnell, double normal, double langsam}) saetze;
    try {
      saetze = await w.gebuehren();
    } on WalletOhneNetz catch (e) {
      _hinweis(t(e.text));
      return null;
    } on Object catch (e) {
      _hinweis(t('wpErrNetz').replaceFirst('{e}', '$e'));
      return null;
    }
    if (!ctx.mounted) return null;
    var satz = saetze.normal;
    String? txid;
    // EINMAL JE SATZ bauen und signieren, nicht bei jedem Zeichnen des
    // Dialogs (Review von PR #51: mit vielen Muenzen stockte die Wahl).
    final gebaut = <double, (GebauteZahlung?, String?)>{};
    (GebauteZahlung?, String?) baue(double s) => gebaut.putIfAbsent(s, () {
          try {
            return (w.baue(ziel: ziel, betrag: sat, satProVbyte: s), null);
          } on BauFehlerException catch (e) {
            return (null, t('wpErr_${e.fehler.name}'));
          } on ArgumentError {
            return (null, t('walletAddrBad'));
          }
        });
    await showDialog<void>(
      context: ctx,
      builder: (c) => StatefulBuilder(builder: (c, neu) {
        final (z, fehler) = baue(satz);
        Widget zeile(String a, String b, {Key? key}) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(children: [
                Expanded(child: Text(a, style: mono(size: 11.5, color: p.muted))),
                Text(b, key: key, style: mono(size: 12.5, weight: FontWeight.w600, color: p.ink)),
              ]),
            );
        return AlertDialog(
          backgroundColor: p.surf,
          title: Text(t('wpTitle'), style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              _netzMarke(w.netz),
              const SizedBox(height: 10),
              if (von != null) ...[
                Text('${t('payAskFrom')}: ${[?st.spitznameVon(von), adresseFormatiert(von)].join(' · ')}', style: mono(size: 10.5, color: p.muted, height: 1.4)),
                const SizedBox(height: 8),
              ],
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: p.surf2, borderRadius: BorderRadius.circular(6), border: Border.all(color: p.line)),
                child: Text(_Zahlung._inGruppen(ziel),
                    key: const ValueKey('wallet-frage-ziel'),
                    style: mono(size: 15, weight: FontWeight.w500, color: p.ink, height: 1.55)),
              ),
              const SizedBox(height: 10),
              Wrap(spacing: 6, children: [
                for (final (name, v) in [(t('wpSlow'), saetze.langsam), (t('wpNormal'), saetze.normal), (t('wpFast'), saetze.schnell)])
                  ChoiceChip(
                    label: Text('$name ${v.toStringAsFixed(v < 10 ? 1 : 0)} sat/vB', style: mono(size: 11, color: p.ink)),
                    selected: satz == v,
                    onSelected: (_) => neu(() => satz = v),
                  ),
              ]),
              const SizedBox(height: 10),
              if (z != null) ...[
                zeile(t('payAskAmount'), '${btcText(z.betrag)} BTC', key: const ValueKey('wallet-frage-betrag')),
                zeile(t('wpFee'), '${btcText(z.gebuehr)} BTC (${z.vbytes} vB)'),
                zeile(t('wpTotal'), '${btcText(z.betrag + z.gebuehr)} BTC', key: const ValueKey('wallet-frage-gesamt')),
              ],
              if (fehler != null)
                Text(fehler, key: const ValueKey('wallet-frage-fehler'), style: mono(size: 11.5, color: p.tintInk, height: 1.4)),
              const SizedBox(height: 8),
              if (chatId != null) Text(t('wpReceipt'), style: mono(size: 10.5, color: p.muted, height: 1.45)),
              Text(t('wpInfo'), style: mono(size: 10.5, color: p.tintInk, height: 1.45)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: Text(t('cancel'))),
            TextButton(
              key: const ValueKey('wallet-jetzt-senden'),
              onPressed: z == null
                  ? null
                  : () async {
                      Navigator.pop(c);
                      try {
                        txid = await st.sendeAusWallet(z,
                            chatId: chatId, zielAdresse: ziel, anfrageId: anfrageId);
                        _hinweis(t('wpSentOk').replaceFirst('{t}', '${txid!.substring(0, 12)}…'));
                      } on WalletOhneNetz catch (e) {
                        _hinweis(t(e.text));
                      } on Object catch (e) {
                        _hinweis(t('wpErrNetz').replaceFirst('{e}', '$e'));
                      }
                    },
              child: Text(t('wpSend')),
            ),
          ],
        );
      }),
    );
    return txid;
  }

  /// Stufe 4: eine Zahlungsanfrage im Chat mit der eingebauten Wallet zahlen.
  Future<void> _zahleMitWallet(String cid, Message m, Zahlungsanfrage z) async {
    // OHNE BETRAG IN DER ANFRAGE wird gefragt — nie "alles": sonst ginge auf
    // eine Anfrage ohne Betrag hin die ganze Wallet hinaus.
    var sat = z.betrag == null ? null : satAusBtc(z.betrag!);
    if (sat == null) {
      final feld = TextEditingController();
      sat = await showDialog<int>(
        context: context,
        builder: (c) => AlertDialog(
          backgroundColor: p.surf,
          content: TextField(
            key: const ValueKey('wallet-betrag-frage'),
            controller: feld,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: mono(size: 13, color: p.ink),
            decoration: InputDecoration(hintText: t('wpAmount'), hintStyle: mono(size: 12, color: p.dim)),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: Text(t('cancel'))),
            TextButton(
                key: const ValueKey('wallet-betrag-weiter'),
                onPressed: () => Navigator.pop(c, satAusBtc(feld.text)),
                child: Text(t('walletPrepare'))),
          ],
        ),
      );
      _entsorgeNachDemSchliessen([feld]);
      if (sat == null || !mounted) return;
    }
    await _walletRueckfrage(context,
        ziel: z.ziel,
        sat: sat,
        chatId: cid,
        anfrageId: m.id,
        von: m.senderId);
  }
}
