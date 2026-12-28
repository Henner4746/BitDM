// m3_wallet.dart — das Thema "Material": die Wallet und die Zahlungen.
//
// Teil von home.dart (part). NUR DAS AUSSEHEN. Was die Knoepfe tun, was vor dem Senden gefragt wird
// und warum die Felder in eigenen Widgets leben, steht in wallet.dart, wallet_teile.dart und
// wallet_zahlung.dart.
part of '../home.dart';

extension _M3Wallet on _HomeState {
  // ---- Eine Seite fuer sich ----

  /// Eine Seite mit eigenem Weg im Navigator. FLUTTERS EIGENER KOPF: gross, und klein, sobald man
  /// rollt (AppBarMediumTokens).
  Widget _m3Unterseite(BuildContext ctx, {required Key key, required String titel, required Widget kind}) {
    final f = _m3!, s = f.s;
    final rand = math.max(16.0, (MediaQuery.sizeOf(ctx).width - 640) / 2);
    // AUF BREITEN SCHIRMEN STEHT DER TITEL UEBER DEM INHALT, wie auf den anderen Seiten: ganz links
    // im Kopf gehoerte er zu nichts.
    final breit = rand > 16;
    final zurueck = Center(child: _m3Zurueck(() => unawaited(Navigator.maybePop(ctx))));
    return Scaffold(
      key: key,
      backgroundColor: f.grund,
      body: _escapeAusFeld(CustomScrollView(
        slivers: [
          if (breit)
            SliverAppBar(
                pinned: true,
                automaticallyImplyLeading: false,
                leading: zurueck,
                toolbarHeight: 64,
                backgroundColor: f.grund,
                surfaceTintColor: Colors.transparent)
          else
          SliverAppBar.medium(
            automaticallyImplyLeading: false,
            leading: zurueck,
            backgroundColor: f.grund,
            surfaceTintColor: Colors.transparent,
            foregroundColor: s.onSurface,
            title: Text(titel),
          ),
          SliverSafeArea(
            top: false,
            sliver: SliverPadding(
              padding: EdgeInsets.fromLTRB(rand, 8, rand, 28),
              sliver: SliverToBoxAdapter(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (breit)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Semantics(
                          container: true,
                          header: true,
                          child: Text(titel, style: M3Schrift.kopfMittel(s.onSurface))),
                    ),
                  kind,
                ]),
              ),
            ),
          ),
        ],
      )),
    );
  }

  /// Ein Feld im Formular, mit seinem Namen darin.
  Widget _m3WalletFeld(BuildContext ctx, String name, TextEditingController feld,
          {Key? key,
          String? platzhalter,
          int zeilen = 1,
          bool an = true,
          bool lernt = true,
          ValueChanged<String>? beiAenderung,
          TextInputType? art}) =>
      Feldname(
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
          style: M3Schrift.textGross(_m3!.s.onSurface),
          decoration: InputDecoration(
              // MEHRZEILIG STEHT ER ALS HINWEIS DARIN: als Name wird er nach einer Zeile abgeschnitten.
              labelText: zeilen > 1 ? null : name,
              hintText: zeilen > 1 ? name : platzhalter,
              hintMaxLines: 3,
              contentPadding: zeilen > 1 ? const EdgeInsets.all(16) : null,
              floatingLabelBehavior: platzhalter == null ? null : FloatingLabelBehavior.always),
        ),
      );

  /// Was nicht ging, unter dem Feld, um das es geht.
  Widget _m3WalletMeldung(String text, Key key) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
        child: Semantics(
            liveRegion: true, child: Text(text, key: key, style: M3Schrift.textMittel(_m3!.warnText))),
      );

  /// Was mit der ganzen Seite gerade nicht stimmt.
  Widget _m3FehlerKasten(String text, Key key) {
    final s = _m3!.s;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: s.errorContainer, borderRadius: BorderRadius.circular(M3Ecke.gross)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ExcludeSemantics(
            child: M3Zeichen('exclamationmark.triangle.fill', kasten: 20, farbe: s.onErrorContainer)),
        const SizedBox(width: 12),
        Expanded(child: Text(text, key: key, style: M3Schrift.textMittel(s.onErrorContainer))),
      ]),
    );
  }

  /// Eine Karte auf der Seite, in der mehreres zusammengehoert.
  Widget _m3Karte(List<Widget> kinder) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: _m3!.karte, borderRadius: BorderRadius.circular(M3Ecke.sehrGross)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: kinder),
      );

  Widget _m3NetzMarke(BitcoinNetz n, {Color? grund, Color? auf}) {
    final s = _m3!.s;
    final (g, a) = n.echtesGeld ? (s.tertiaryContainer, s.onTertiaryContainer) : (s.secondaryContainer, s.onSecondaryContainer);
    return Container(
      key: ValueKey('wallet-netz-${n.code}'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: ShapeDecoration(color: grund ?? g, shape: const StadiumBorder()),
      child: Text(gross(n.echtesGeld ? 'Mainnet' : t('payTestnet').replaceFirst('{n}', n.code)),
          style: M3Schrift.wortMittel(auf ?? a)),
    );
  }

  // ---- Die Wallet ----

  Widget _m3WalletAnsicht(BuildContext ctx) {
    final f = _m3!, r = f.s;
    final w = st.wallet!, s = st.walletStand, ohneNetz = st.walletOhneNetz;
    final fehler = ohneNetz != null
        ? t(ohneNetz.text)
        : st.walletFehler == null
            ? null
            : _walletFehlerText(st.walletFehler!);
    final unterwegs = s == null ? 0 : s.unbestaetigt - s.wechselUnterwegs;
    final auf = r.onPrimaryContainer;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.fromLTRB(24, 20, 16, 12),
        decoration: BoxDecoration(color: r.primaryContainer, borderRadius: BorderRadius.circular(M3Ecke.sehrGross)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _m3NetzMarke(w.netz, grund: auf.withValues(alpha: .12), auf: auf),
          const SizedBox(height: 20),
          Text(gross(t('walletBalance')), style: M3Schrift.textMittel(auf)),
          // "…" heisst "wird geladen": ohne Netz und nach einem Fehler kommt nichts.
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
                s == null
                    ? (ohneNetz == null && st.walletFehler == null ? '…' : '–')
                    : '${zahl(btcText(s.bestaetigt + s.wechselUnterwegs))} BTC',
                key: const ValueKey('wallet-guthaben'),
                style: M3Schrift.anzeigeKlein(auf).copyWith(fontWeight: FontWeight.w500)),
          ),
          if (unterwegs != 0)
            Text('+ ${zahl(btcText(unterwegs))} BTC ${t('walletPending')}', style: M3Schrift.textMittel(auf)),
          const SizedBox(height: 12),
          Transform.translate(
            // Der Rand des Knopfs steht ueber, damit sein Zeichen unter der Zahl beginnt.
            offset: Offset(Directionality.of(ctx) == TextDirection.rtl ? 12 : -12, 0),
            child: M3Knopf(t(st.walletLaedt ? 'walletLoading' : 'walletRefresh'),
                st.walletLaedt ? null : () => unawaited(st.aktualisiereWallet()),
                key: const ValueKey('wallet-aktualisieren'),
                art: M3Art.text,
                auf: auf,
                zeichen: 'arrow.clockwise',
                laeuft: st.walletLaedt),
          ),
        ]),
      ),
      if (fehler != null) ...[
        const SizedBox(height: 12),
        _m3FehlerKasten(fehler, const ValueKey('wallet-netz-hinweis')),
      ],
      _walletUnklare(ctx),
      const SizedBox(height: 24),
      if (s != null) ...[
        _m3Ueberschrift(t('walletReceive')),
        _m3Karte([
          Center(
            child: _m3QrKarte(
                QrBild('bitcoin:${s.empfangsAdresse}',
                    vordergrund: Colors.black,
                    hintergrund: Colors.white,
                    kante: 176,
                    ansage: t('n_vorlesen.qrWallet')),
                rand: 12),
          ),
          const SizedBox(height: 16),
          Text(_Zahlung._inGruppen(s.empfangsAdresse),
              key: const ValueKey('wallet-empfangsadresse'), textAlign: TextAlign.center, style: _m3IdStil),
          const SizedBox(height: 8),
          Center(
            child: M3Knopf(t('payCopy'), () {
              unawaited(Clipboard.setData(ClipboardData(text: s.empfangsAdresse)));
              _hinweis(t('payCopied'));
            }, art: M3Art.getoent, zeichen: 'doc.on.doc'),
          ),
        ]),
        const SizedBox(height: 24),
        // MIT SCHLUESSEL: kommt darueber eine Zeile dazu, bleibt der getippte Text stehen.
        _WalletSenden(key: const ValueKey('wallet-senden'), h: this, netz: w.netz),
        const SizedBox(height: 24),
        _m3InfoGruppe(titel: t('walletHistory'), zeilen: [
          if (s.verlauf.isEmpty)
            _m3InfoZeile(t('walletNoHistory'), zeichen: 'clock', farbe: f.karte)
          else
            for (final b in s.verlauf.take(30))
              _m3InfoZeile('${b.saldo >= 0 ? '+' : ''}${zahl(btcText(b.saldo))} BTC',
                  farbe: f.karte,
                  zeichen: b.saldo >= 0 ? 'square.and.arrow.down' : 'arrow.up',
                  unter: '${b.txid.substring(0, 10)}…',
                  wert: b.bestaetigt ? (b.zeit == null ? '' : zeitVon(b.zeit!)) : t('walletUnconfirmed')),
        ]),
      ],
      _m3InfoGruppe(zeilen: [
        _m3InfoZeile(t('walletServer'),
            farbe: f.karte,
            zeichen: 'safari',
            unter: Uri.parse(w.daten.esplora).host,
            rechts: M3Knopf(t('n_wallet.serverAendern'),
                () => unawaited(showDialog<void>(
                    context: ctx, builder: (c) => _WalletServer(h: this, wallet: w))),
                key: const ValueKey('wallet-server-aendern'), art: M3Art.text)),
        // WIE DIE WOERTER DER IDENTITAET: nur nach frischer Anmeldung. Diese Woerter SIND das Geld.
        _m3InfoZeile(gross(t('walletShowWords')), farbe: f.karte, zeichen: 'key', tun: () async {
          if (!await frischBestaetigt()) return;
          if (!ctx.mounted) return;
          await _zeigeWalletWoerter(ctx, w.daten.woerter);
        }),
        _m3InfoZeile(gross(t('walletDelete')),
            farbe: f.karte, zeichen: 'trash', warnend: true, tun: () => unawaited(_loescheWalletNachFrage(ctx))),
      ]),
    ]);
  }

  /// Das Formular "An Adresse senden".
  Widget _m3WalletSenden(
    BuildContext ctx, {
    required BitcoinNetz netz,
    required TextEditingController ziel,
    required TextEditingController betrag,
    required bool alles,
    required VoidCallback umAlles,
    required String? fehler,
    required VoidCallback weiter,
  }) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _m3Ueberschrift(t('walletSendTo')),
        _m3Karte([
          _m3WalletFeld(ctx, t('walletSendTo'), ziel,
              key: const ValueKey('wallet-senden-ziel'), platzhalter: netz.echtesGeld ? 'bc1…' : '${netz.hrp}1…'),
          const SizedBox(height: 12),
          _m3WalletFeld(ctx, t('wpAmount'), betrag,
              key: const ValueKey('wallet-senden-betrag'),
              an: !alles,
              art: const TextInputType.numberWithOptions(decimal: true)),
          _m3Haken(t('walletSendAll'), alles, umAlles),
          if (fehler != null) ...[
            _m3WalletMeldung(fehler, const ValueKey('wallet-senden-fehler')),
            const SizedBox(height: 12),
          ],
          M3Knopf(gross(t('walletPrepare')), weiter, ansage: t('walletPrepare'), klein: false, breit: true),
        ]),
      ]);

  /// Ein Haekchen mit seinem Satz: Googles Zeile, die ganze Breite laesst sich antippen.
  Widget _m3Haken(String text, bool an, VoidCallback um, {Key? key}) => Material(
        type: MaterialType.transparency,
        child: CheckboxListTile(
          key: key,
          contentPadding: EdgeInsets.zero,
          horizontalTitleGap: 8,
          controlAffinity: ListTileControlAffinity.leading,
          value: an,
          onChanged: (_) {
            AppleHaptik.auswahl();
            um();
          },
          title: Text(text, style: M3Schrift.textMittel(_m3!.s.onSurface)),
        ),
      );

  /// Neue Wallet anlegen oder eine einspielen.
  Widget _m3WalletAnlegen(
    BuildContext ctx, {
    required List<BitcoinNetz> netze,
    required BitcoinNetz netz,
    required ValueChanged<BitcoinNetz> waehle,
    required bool mainnetOk,
    required VoidCallback umMainnet,
    required TextEditingController server,
    required ValueChanged<String> serverGetippt,
    required GlobalKey amServer,
    required String? serverFehler,
    required TextEditingController woerter,
    required String? fehler,
    required VoidCallback? anlegen,
    required VoidCallback? einspielen,
  }) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _m3Hinweis(t('walletIntro'), warnend: true),
      _mehrDazuImFenster(ctx, 'wallet'),
      const SizedBox(height: 16),
      _m3Ueberschrift(t('walletNet')),
      _m3Karte([
        Wrap(spacing: 8, runSpacing: _m3ReihenLuft, children: [
          for (final n in netze)
            _m3Wahlchip(n.echtesGeld ? 'Mainnet' : n.code,
                key: ValueKey('wallet-wahl-${n.code}'), an: netz == n, waehle: () => waehle(n)),
        ]),
        if (netz.echtesGeld)
          _m3Haken(t('walletMainnetOk'), mainnetOk, umMainnet, key: const ValueKey('wallet-mainnet-ok')),
        const SizedBox(height: 12),
        KeyedSubtree(
            key: amServer,
            child: _m3WalletFeld(ctx, t('walletServer'), server,
                key: const ValueKey('wallet-server'), beiAenderung: serverGetippt)),
        if (serverFehler != null) _m3WalletMeldung(serverFehler, const ValueKey('wallet-server-taugt-nicht')),
        const SizedBox(height: 16),
        M3Knopf(gross(t('walletCreate')), anlegen, ansage: t('walletCreate'), klein: false, breit: true),
      ]),
      const SizedBox(height: 24),
      _m3Ueberschrift(t('walletRestore')),
      _m3Karte([
        _m3WalletFeld(ctx, t('walletRestoreHint'), woerter,
            key: const ValueKey('wallet-einspielen-woerter'), zeilen: 2, lernt: false),
        if (fehler != null) _m3WalletMeldung(fehler, const ValueKey('wallet-fehler')),
        const SizedBox(height: 16),
        M3Knopf(gross(t('walletRestore')), einspielen,
            ansage: t('walletRestore'), art: M3Art.getoent, klein: false, breit: true),
      ]),
    ]);
  }

  // ---- Die Rueckfrage ----

  /// Wie es um die Zahlung steht, gross genug, um es nicht zu uebersehen.
  Widget _m3Zahlstand(String titel, String text, {required String zeichen, bool warnend = false, bool laeuft = false}) {
    final s = _m3!.s;
    final (grund, auf) =
        warnend ? (s.errorContainer, s.onErrorContainer) : (s.primaryContainer, s.onPrimaryContainer);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: grund, borderRadius: BorderRadius.circular(M3Ecke.gross)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ExcludeSemantics(child: laeuft ? M3Ladeanzeige(groesse: 24, farbe: auf) : M3Zeichen(zeichen, farbe: auf)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(titel, style: M3Schrift.titelMittel(auf)),
            Text(text, style: M3Schrift.textMittel(auf)),
          ]),
        ),
      ]),
    );
  }

  /// Eine Adresse GANZ, in Vierergruppen, zum Vergleichen.
  Widget _m3Adressfeld(String adresse, Key key, {bool klein = false}) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: _m3!.s.surfaceContainerHighest, borderRadius: BorderRadius.circular(M3Ecke.gross)),
        child: Text(_Zahlung._inGruppen(adresse),
            key: key, style: klein ? M3Schrift.textMittel(_m3!.s.onSurface) : _m3IdStil),
      );

  /// Betrag, Gebuehr oder Summe. UNTEREINANDER: im Fenster braeche "Gesamt aus deiner Wallet" neben
  /// dem Betrag in drei Zeilen.
  Widget _m3Betragszeile(String name, String wert, {Key? key}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(name, style: M3Schrift.textKlein(_m3!.s.onSurfaceVariant)),
          Text(wert, key: key, style: M3Schrift.titelMittel(_m3!.s.onSurface)),
        ]),
      );
}
