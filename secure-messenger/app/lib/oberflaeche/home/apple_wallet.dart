// apple_wallet.dart — das Thema "Liquid Glass" auf dem iPhone: die Wallet, aufgebaut wie die
// Einstellungen: grosser Titel, weisse Gruppen, ein Hauptknopf, Erklaerungen als Fussnote.
//
// Teil von home.dart (part). WAS die Knoepfe tun, steht weiter in wallet.dart und
// wallet_teile.dart; dort steht auch, warum die Felder in eigenen Widgets leben.
part of '../home.dart';

extension _AppleWallet on _HomeState {
  /// Ein Feld als Zeile einer Gruppe, ohne eigenen Kasten.
  Widget _walletFeld(BuildContext ctx, String name, TextEditingController feld,
          {Key? key,
          String? platzhalter,
          int zeilen = 1,
          bool an = true,
          bool lernt = true,
          ValueChanged<String>? beiAenderung,
          TextInputType? art}) =>
      settingCard(
        child: mitFeldnamen(
          ctx,
          name,
          TextField(
            autofillHints: ausfuellen,
            key: key,
            controller: feld,
            onChanged: beiAenderung,
            enabled: an,
            minLines: zeilen,
            maxLines: zeilen == 1 ? 1 : zeilen + 3,
            keyboardType: art,
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: lernt,
            style: systemschrift(13, farbe: an ? p.ink : p.muted),
            decoration: InputDecoration(
              isCollapsed: true,
              contentPadding: EdgeInsets.zero,
              filled: false,
              border: InputBorder.none,
              hintMaxLines: 3,
              hintText: platzhalter ?? name,
              hintStyle: systemschrift(13, farbe: p.muted),
            ),
          ),
        ),
      );

  Widget _walletMeldung(String text, {Key? key}) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Semantics(
            liveRegion: true,
            child: Text(text, key: key, style: systemschrift(12, farbe: _apple!.rotText, hoehe: 1.35))),
      );

  Widget _handWalletAnsicht(BuildContext ctx) {
    final w = st.wallet!, s = st.walletStand, ohneNetz = st.walletOhneNetz;
    final fehler = ohneNetz != null
        ? t(ohneNetz.text)
        : st.walletFehler == null ? null : _walletFehlerText(st.walletFehler!);
    final unterwegs = s == null ? 0 : s.unbestaetigt - s.wechselUnterwegs;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _appleInfoGruppe(zeilen: [
        settingCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('walletBalance'), style: systemschrift(12, farbe: p.muted)),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                  s == null
                      ? (ohneNetz == null && st.walletFehler == null ? '…' : '–')
                      : '${btcText(s.bestaetigt + s.wechselUnterwegs)} BTC',
                  key: const ValueKey('wallet-guthaben'),
                  style: systemschrift(30, genau: true, gewicht: FontWeight.w700, farbe: p.ink)),
            ),
            Text(w.netz.echtesGeld ? 'Mainnet' : t('payTestnet').replaceFirst('{n}', w.netz.code),
                key: ValueKey('wallet-netz-${w.netz.code}'),
                style: systemschrift(12, farbe: p.muted, hoehe: 1.35)),
            if (unterwegs != 0)
              Text('+ ${btcText(unterwegs)} BTC ${t('walletPending')}',
                  style: systemschrift(12, farbe: p.muted)),
            if (fehler != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(fehler,
                    key: const ValueKey('wallet-netz-hinweis'),
                    style: systemschrift(12, farbe: _apple!.rotText, hoehe: 1.35)),
              ),
          ]),
        ),
        _appleInfoZeile(t(st.walletLaedt ? 'walletLoading' : 'walletRefresh'),
            key: const ValueKey('wallet-aktualisieren'),
            zeichen: 'arrow.clockwise',
            tun: st.walletLaedt ? null : () => st.aktualisiereWallet()),
        _appleInfoZeile(t('walletServer'),
            key: const ValueKey('wallet-server-aendern'),
            wert: Uri.parse(w.daten.esplora).host,
            tun: () => showDialog<void>(context: ctx, builder: (_) => _WalletServer(h: this, wallet: w))),
      ]),
      _walletUnklare(ctx),
      if (s != null) ...[
        _appleInfoGruppe(titel: t('walletReceive'), zeilen: [
          settingCard(
            child: Column(children: [
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: ShapeDecoration(
                    color: Colors.white,
                    shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(16))),
                child: QrBild('bitcoin:${s.empfangsAdresse}',
                    vordergrund: Colors.black, hintergrund: Colors.white, kante: 160,
                    ansage: t('n_vorlesen.qrWallet')),
              ),
              const SizedBox(height: 10),
              Text(_Zahlung._inGruppen(s.empfangsAdresse),
                  key: const ValueKey('wallet-empfangsadresse'),
                  textAlign: TextAlign.center,
                  style: systemschrift(12, farbe: p.ink, hoehe: 1.45, fest: true)),
              const SizedBox(height: 10),
              _appleKapsel(t('payCopy'), () {
                unawaited(Clipboard.setData(ClipboardData(text: s.empfangsAdresse)));
                _hinweis(t('payCopied'));
              }, klein: true, zeichen: 'doc.on.doc'),
            ]),
          ),
        ]),
        _WalletSenden(key: const ValueKey('wallet-senden'), h: this, netz: w.netz),
        _appleInfoGruppe(titel: t('walletHistory'), zeilen: [
          if (s.verlauf.isEmpty)
            settingCard(child: Text(t('walletNoHistory'), style: systemschrift(13, farbe: p.muted)))
          else
            for (final b in s.verlauf.take(30))
              _appleInfoZeile('${b.saldo >= 0 ? '+' : ''}${btcText(b.saldo)} BTC',
                  wert: b.bestaetigt
                      ? (b.zeit == null ? '' : zeitVon(b.zeit!))
                      : t('walletUnconfirmed')),
        ]),
      ],
      _appleInfoGruppe(zeilen: [
        _appleInfoZeile(t('walletShowWords'), zeichen: 'key', tun: () async {
          if (!await frischBestaetigt()) return;
          if (!ctx.mounted) return;
          await _zeigeWalletWoerter(ctx, w.daten.woerter);
        }),
        _appleInfoZeile(t('walletDelete'),
            zeichen: 'trash', warnend: true, tun: () => unawaited(_loescheWalletNachFrage(ctx))),
      ]),
    ]);
  }
}
