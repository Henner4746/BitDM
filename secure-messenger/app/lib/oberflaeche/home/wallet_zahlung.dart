// wallet_zahlung.dart — die Rueckfrage vor dem Senden, und was daraus wurde.
//
// DAS FENSTER BLEIBT STEHEN, bis der Server geantwortet hat, und zeigt dann
// das Ergebnis. Bis 2.2.0 ging es mit "Jetzt senden" zu, nichts war zu sehen,
// und eine Ablehnung stand zwei Sekunden am unteren Rand (Nachttest vom
// 22.12.2026, t03 Fund 11).
//
// DREI ERGEBNISSE, STRENG GETRENNT (core/wallet/sendefehler.dart): gesendet;
// sicher nicht gesendet, dann darf man es aendern und noch einmal versuchen;
// und unklar — dann gibt es hier nur DIESELBE Zahlung noch einmal, die nie
// doppelt gelten kann.
//
// Teil von home.dart (part).
part of '../home.dart';

extension _WalletZahlen on _HomeState {
  /// Die Rueckfrage vor dem Senden: Ziel GANZ, Betrag, Gebuehr waehlbar, Summe.
  /// Liefert true, wenn etwas hinausging oder hinausgegangen sein koennte. Mit
  /// [chatId] geht danach ein Beleg in den Chat (Stufe 4).
  Future<bool> _walletRueckfrage(BuildContext ctx,
      {required String ziel,
      required int? sat,
      String? chatId,
      String? anfrageId,
      String? von,
      bool nochmal = false}) async {
    var raus = false;
    await showDialog<void>(
      context: ctx,
      builder: (_) => _WalletZahlung(
          h: this,
          ziel: ziel,
          sat: sat,
          chatId: chatId,
          anfrageId: anfrageId,
          von: von,
          nochmal: nochmal,
          raus: () => raus = true),
    );
    return raus;
  }

  /// Dasselbe Fenster fuer eine Zahlung, von der niemand weiss, ob sie ankam.
  Future<void> _zeigeUnklare(BuildContext ctx, WalletVermerk v) => showDialog<void>(
        context: ctx,
        builder: (_) => _WalletZahlung(
            h: this, ziel: v.ziel, sat: v.sat, vermerk: v, raus: () {}),
      );

  /// Fragt bei einer schon bezahlten Anfrage nach, bevor [weiter] laeuft.
  /// [weiter] bekommt true, wenn der Nutzer ausdruecklich noch einmal zahlt.
  Future<void> _wennNichtBezahlt(
      String cid, Message m, Future<void> Function(bool nochmal) weiter) async {
    final b = st.bezahltStand(cid, m.id);
    if (b == null) return weiter(false);
    // Dieselbe noch einmal geht nur mit der Wallet, zu der sie gehoert — und
    // nicht, wenn eine ANDERE Zahlung die Anfrage schon beglichen hat: dann
    // waere die unklare von vorher eine zweite.
    final v = b.sicher
        ? null
        : st.unklareZahlungen.where((x) => x.txid == b.unklar?.txid).firstOrNull;
    final wahl = await showDialog<String>(
      context: context,
      builder: (c) => Rueckfrage(
        key: const ValueKey('zahlung-schon-bezahlt'),
        backgroundColor: p.surf,
        title: Text(t(b.sicher ? 'n_wallet.nochmalTitel' : 'n_wallet.nochmalUnklarTitel'),
            style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
        content: SingleChildScrollView(
          child: Text(
              t(b.sicher ? 'n_wallet.nochmalText' : 'n_wallet.nochmalUnklar')
                  .replaceFirst('{t}', _tagUndZeit(b.zeit))
                  .replaceFirst('{b}', '${zahl(btcText(b.sat))} BTC'),
              style: mono(size: 12.5, color: p.ink, height: 1.5)),
        ),
        actions: [
          TextButton(
              key: const ValueKey('zahlung-nicht-nochmal'),
              onPressed: () => Navigator.pop(c),
              child: Text(t('n_wallet.nochmalNein'))),
          if (v != null)
            TextButton(
                key: const ValueKey('zahlung-dieselbe'),
                onPressed: () => Navigator.pop(c, 'dieselbe'),
                child: Text(t('n_wallet.selbeNochmal'))),
          TextButton(
              key: const ValueKey('zahlung-trotzdem'),
              onPressed: () => Navigator.pop(c, 'neu'),
              child: Text(t('n_wallet.nochmalJa'), style: TextStyle(color: p.tintInk))),
        ],
      ),
    );
    if (!mounted) return;
    if (wahl == 'dieselbe') return _zeigeUnklare(context, v!);
    if (wahl == 'neu') return weiter(true);
  }

  /// "Bezahlt am …" an der Karte einer Anfrage.
  Widget _bezahltZeile(Message m, Bezahlt b) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(
            '${b.sicher ? '✓ ' : ''}'
            '${t(b.sicher ? 'n_wallet.bezahltAm' : 'n_wallet.vielleichtBezahlt').replaceFirst('{t}', _tagUndZeit(b.zeit))}',
            key: ValueKey('zahlung-bezahlt-${m.id}'),
            style: mono(
                size: 11.5,
                weight: FontWeight.w600,
                color: b.sicher ? p.accLight : p.tintInk,
                height: 1.4)),
      );

  /// Stufe 4: eine Zahlungsanfrage im Chat mit der eingebauten Wallet zahlen.
  Future<void> _zahleMitWallet(String cid, Message m, Zahlungsanfrage z, bool nochmal) async {
    // OHNE BETRAG IN DER ANFRAGE wird gefragt — nie "alles": sonst ginge auf
    // eine Anfrage ohne Betrag hin die ganze Wallet hinaus.
    var sat = z.betrag == null ? null : satAusBtc(z.betrag!);
    if (sat == null) {
      final feld = TextEditingController();
      var ungueltig = false;
      void fertig(BuildContext ctx, StateSetter neu) {
        final wert = satAusBtc(feld.text);
        if (wert == null) {
          neu(() => ungueltig = true);
          return;
        }
        sat = wert;
        Navigator.pop(ctx);
      }

      await _zeigeEingabe(
        titel: t('wpAmount'),
        gefuellt: () => feld.text.trim().isNotEmpty,
        inhalt: (neu) => [
          Builder(
            builder: (ctx) => mitFeldnamen(ctx, t('wpAmount'), TextField(
              autofillHints: ausfuellen,
              key: const ValueKey('wallet-betrag-frage'),
              controller: feld,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              onSubmitted: (_) => fertig(ctx, neu),
              style: mono(size: 13, color: p.ink),
              decoration: feldName(ctx, t('wpAmount'), mono(size: 13, color: p.dim)),
            )),
          ),
          if (ungueltig) _eingabeFehler(t('payErr_betrag')),
        ],
        tun: t('walletPrepare'),
        tunKey: const ValueKey('wallet-betrag-weiter'),
        beiTun: fertig,
      );
      _entsorgeNachDemSchliessen([feld]);
      if (sat == null || !mounted) return;
    }
    await _walletRueckfrage(context,
        ziel: z.ziel,
        sat: sat,
        chatId: cid,
        anfrageId: m.id,
        von: m.senderId,
        nochmal: nochmal);
  }
}

enum _Zahlschritt { laedt, frage, sendet, gesendet, unklar }

class _WalletZahlung extends StatefulWidget {
  const _WalletZahlung({
    required this.h,
    required this.ziel,
    required this.sat,
    required this.raus,
    this.chatId,
    this.anfrageId,
    this.von,
    this.nochmal = false,
    this.vermerk,
  });

  final _HomeState h;
  final String ziel;

  /// null = alles.
  final int? sat;
  final String? chatId;
  final String? anfrageId;
  final String? von;
  final bool nochmal;

  /// Gesetzt: es geht um diese unklare Zahlung, nicht um eine neue.
  final WalletVermerk? vermerk;

  /// Es ging etwas hinaus, oder koennte es sein.
  final VoidCallback raus;

  @override
  State<_WalletZahlung> createState() => _WalletZahlungState();
}

class _WalletZahlungState extends State<_WalletZahlung> {
  _HomeState get h => widget.h;
  AppState get st => h.st;
  Pal get p => h.p;
  String t(String k) => h.t(k);

  late var _schritt =
      widget.vermerk == null ? _Zahlschritt.laedt : _Zahlschritt.unklar;
  late WalletVermerk? _vermerk = widget.vermerk;
  late final _walletNetz = st.wallet?.netz;

  ({double schnell, double normal, double langsam})? _saetze;
  var _satz = 1.0;
  String? _fehler;

  /// Die Anfrage ist inzwischen bezahlt: hier geht nichts mehr hinaus.
  var _zu = false;

  /// Was hinausging, fuer die Anzeige danach.
  GebauteZahlung? _raus;

  // EINMAL JE SATZ bauen und signieren, nicht bei jedem Zeichnen des
  // Dialogs (Review von PR #51: mit vielen Muenzen stockte die Wahl).
  final _gebaut = <double, (GebauteZahlung?, String?)>{};

  @override
  void initState() {
    super.initState();
    // ERST NACH DIESEM BILD: die Abfrage meldet sich bei der ganzen
    // Oberflaeche, und die baut gerade dieses Fenster.
    if (widget.vermerk == null) unawaited(Future.microtask(_lade));
  }

  Future<void> _lade() async {
    if (_fehler != null) setState(() => _fehler = null);
    Object? f;
    try {
      // ERST FRAGEN, WELCHES GELD NOCH DA IST — aus dem Chat heraus war die
      // Wallet-Seite vielleicht seit Stunden nicht offen. Neues Geld fehlte
      // dann, und was dieselbe Wallet auf einem anderen Geraet ausgegeben hat,
      // ginge hier ein zweites Mal hinaus und verdraengte jene Zahlung.
      final alt = st.walletStand?.zeit;
      if (alt == null ||
          st.unklareZahlungen.isNotEmpty ||
          DateTime.now().difference(alt) > const Duration(seconds: 30)) {
        await st.aktualisiereWallet(schnell: true);
      }
      final w = st.wallet;
      if (w == null || st.walletStand == null) {
        f = st.walletOhneNetz ?? st.walletFehler ?? const EsploraUnerreichbar('');
      } else {
        _saetze = await w.gebuehren();
      }
    } on Object catch (e) {
      f = e;
    }
    if (!mounted) return;
    setState(() {
      if (f != null) {
        _fehler = h._walletFehlerText(f);
        return;
      }
      _satz = _saetze!.normal;
      _schritt = _Zahlschritt.frage;
    });
  }

  (GebauteZahlung?, String?) _baue() => _gebaut.putIfAbsent(_satz, () {
        final w = st.wallet;
        if (w == null) return (null, null);
        try {
          return (w.baue(ziel: widget.ziel, betrag: widget.sat, satProVbyte: _satz), null);
        } on BauFehlerException catch (e) {
          return (null, t('wpErr_${e.fehler.name}'));
        } on ArgumentError {
          return (null, t('walletAddrBad'));
        }
      });

  /// Die Abfrage aus [frischBestaetigt] steht gerade offen.
  var _fragtNach = false;

  /// ECHTES GELD NUR NACH FRISCHER ANMELDUNG, wie die Woerter der Wallet: sie
  /// zu schuetzen hilft nichts, wenn sich das Geld ohne verschicken laesst.
  Future<void> _bestaetigeUndSende(GebauteZahlung z) async {
    if (_schritt != _Zahlschritt.frage || _fragtNach) return;
    if (_walletNetz?.echtesGeld ?? true) {
      _fragtNach = true;
      final bool ok;
      String? woran;
      try {
        ok = await h.frischBestaetigt(melde: (s) => woran = s);
      } finally {
        _fragtNach = false;
      }
      // Waehrenddessen gesperrt oder geloescht.
      if (!mounted || st.wallet == null) return;
      if (!ok) {
        setState(() => _fehler = [?woran, t('n_wallet.nichtsGesendet')].join(' '));
        return;
      }
    }
    await _sende(z);
  }

  Future<void> _sende(GebauteZahlung z) async {
    if (_schritt != _Zahlschritt.frage) return;
    setState(() {
      _schritt = _Zahlschritt.sendet;
      _fehler = null;
      _raus = z;
    });
    var danach = _Zahlschritt.frage;
    String? f;
    try {
      await st.sendeAusWallet(z,
          chatId: widget.chatId,
          zielAdresse: widget.ziel,
          anfrageId: widget.anfrageId,
          nochmal: widget.nochmal);
      widget.raus();
      danach = _Zahlschritt.gesendet;
    } on ZahlungUnklar catch (e) {
      widget.raus();
      _vermerk = st.walletVermerke.where((v) => v.txid == e.txid).firstOrNull;
      danach = _Zahlschritt.unklar;
    } on SchonBezahltException catch (e) {
      _zu = true;
      f = t(e.stand.sicher ? 'n_wallet.bezahltAm' : 'n_wallet.vielleichtBezahlt')
          .replaceFirst('{t}', h._tagUndZeit(e.stand.zeit));
    } on ZahlungAbgelehnt catch (e) {
      f = [t('n_wallet.abgelehnt'), ?h._ablehnungText(e)].join(' ');
      // Meist passt dann der Stand nicht mehr: neu holen und neu bauen.
      unawaited(st.aktualisiereWallet(schnell: true).then((_) {
        if (mounted && _schritt == _Zahlschritt.frage) setState(_gebaut.clear);
      }));
    } on ZahlungNichtGesendet catch (e) {
      f = '${t('n_wallet.nichtsGesendet')} ${h._walletFehlerText(e.grund)}';
    } on WalletOhneNetz catch (e) {
      f = '${t('n_wallet.nichtsGesendet')} ${t(e.text)}';
    } on NichtVermerktException {
      f = t('n_wallet.nichtVermerkt');
    } on ZahlungLaeuftException {
      f = t('n_wallet.laeuftSchon');
    }
    if (!mounted) return;
    setState(() {
      _schritt = danach;
      _fehler = f;
    });
  }

  Future<void> _nochmal(WalletVermerk v) async {
    if (_schritt != _Zahlschritt.unklar) return;
    setState(() {
      _schritt = _Zahlschritt.sendet;
      _fehler = null;
    });
    var danach = _Zahlschritt.unklar;
    String? f;
    try {
      await st.sendeNochmal(v);
      danach = _Zahlschritt.gesendet;
    } on ZahlungUnklar {
      f = t('n_wallet.keineAntwort');
    } on ZahlungAbgelehnt catch (e) {
      // NICHT "nichts gesendet": das gilt nur fuer diesen Versuch. Was aus dem
      // ersten wurde, weiss weiter niemand.
      f = [t('n_wallet.selbeAbgelehnt'), ?h._ablehnungText(e)].join(' ');
    } on ZahlungNichtGesendet catch (e) {
      f = h._walletFehlerText(e.grund);
    } on WalletOhneNetz catch (e) {
      f = t(e.text);
    } on ZahlungLaeuftException {
      f = t('n_wallet.laeuftSchon');
    }
    if (!mounted) return;
    setState(() {
      _schritt = danach;
      _fehler = f;
    });
  }

  Widget _zeile(String a, String b, {Key? key}) => h._m3 != null ? h._m3Betragszeile(a, b, key: key) : Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          Expanded(child: Text(a, style: h.mono(size: 11.5, color: p.muted))),
          const SizedBox(width: 8),
          Flexible(
              // In "Liquid Glass" schliessen die Werte rechts ab.
              fit: h._apple == null ? FlexFit.loose : FlexFit.tight,
              child: Text(b,
                  key: key,
                  textAlign: TextAlign.end,
                  style: h.mono(size: 12.5, weight: FontWeight.w600, color: p.ink))),
        ]),
      );

  /// Wie es steht, gross genug, um es nicht zu uebersehen.
  Widget _stand(String titel, String text, {bool warnend = false}) => Semantics(
        liveRegion: true,
        child: h._m3 != null
            ? KeyedSubtree(
                key: ValueKey('wallet-ergebnis-${_schritt.name}'),
                child: h._m3Zahlstand(titel, text,
                    zeichen: warnend ? 'exclamationmark.triangle.fill' : 'checkmark.circle.fill',
                    warnend: warnend,
                    laeuft: _schritt == _Zahlschritt.sendet))
            : Column(
          key: ValueKey('wallet-ergebnis-${_schritt.name}'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titel,
                style: h.mono(
                    size: 14,
                    weight: FontWeight.w700,
                    color: warnend ? p.tintInk : p.accLight)),
            const SizedBox(height: 4),
            Text(text, style: h.mono(size: 11.5, color: p.ink, height: 1.5)),
            const SizedBox(height: 12),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final (z, bauFehler) =
        _schritt == _Zahlschritt.frage ? _baue() : (_raus, null);
    final saetze = _saetze;
    final v = _vermerk;
    final txid = _raus?.txid ?? v?.txid;
    final sat = z?.betrag ?? v?.sat;
    final fertig = _schritt == _Zahlschritt.gesendet || _schritt == _Zahlschritt.unklar;
    return PopScope(
      // Waehrend die Antwort aussteht, bleibt es offen: wer es wegwischte,
      // wuesste nicht, was aus seinem Geld wurde.
      canPop: _schritt != _Zahlschritt.sendet,
      child: Rueckfrage(
        backgroundColor: p.surf,
        // Die Frage "senden?" nur, solange sie noch offen ist.
        title: Text(
            t(_schritt == _Zahlschritt.laedt || _schritt == _Zahlschritt.frage
                ? 'wpTitle'
                : 'wallet'),
            style: h.mono(size: 15, weight: FontWeight.w600, color: p.ink)),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (_schritt == _Zahlschritt.sendet)
              _stand(t('n_wallet.sendet'), t('n_wallet.sendetText')),
            if (_schritt == _Zahlschritt.gesendet)
              _stand(t('n_wallet.gesendet'), t('n_wallet.gesendetText')),
            if (_schritt == _Zahlschritt.unklar)
              _stand(t('n_wallet.unklar'), t('n_wallet.unklarText'), warnend: true),
            // DER FEHLER GANZ OBEN: auf einem kleinen Schirm steht er unter der
            // Adresse schon ausserhalb des Bildes.
            if (_fehler != null || bauFehler != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Semantics(
                  liveRegion: true,
                  child: Text(_fehler ?? bauFehler!,
                      key: const ValueKey('wallet-frage-fehler'),
                      style: h.mono(size: 11.5, color: p.tintInk, height: 1.4)),
                ),
              ),
            if (_walletNetz case final n?) h._netzMarke(n),
            const SizedBox(height: 10),
            if (widget.von != null) ...[
              Text(
                  '${t('payAskFrom')}: ${[?st.spitznameVon(widget.von!), adresseFormatiert(widget.von!)].join(' · ')}',
                  style: h.mono(size: 10.5, color: p.muted, height: 1.4)),
              const SizedBox(height: 8),
            ],
            if (h._m3 != null)
              h._m3Adressfeld(widget.ziel, const ValueKey('wallet-frage-ziel'))
            else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: p.surf2, borderRadius: BorderRadius.circular(6), border: Border.all(color: p.line)),
              child: Text(_Zahlung._inGruppen(widget.ziel),
                  key: const ValueKey('wallet-frage-ziel'),
                  style: h.mono(size: 15, weight: FontWeight.w500, color: p.ink, height: 1.55)),
            ),
            const SizedBox(height: 10),
            if (_schritt == _Zahlschritt.laedt && _fehler == null)
              Text(t('walletLoading'),
                  key: const ValueKey('wallet-frage-laedt'),
                  style: h.mono(size: 11.5, color: p.muted)),
            if (_schritt == _Zahlschritt.frage && saetze != null) ...[
              Wrap(spacing: 6, children: [
                for (final (name, s) in [(t('wpSlow'), saetze.langsam), (t('wpNormal'), saetze.normal), (t('wpFast'), saetze.schnell)])
                  if (h._m3 != null)
                    h._m3Wahlchip('$name ${zahl(s.toStringAsFixed(s < 10 ? 1 : 0))} sat/vB',
                        an: _satz == s, waehle: () => setState(() => _satz = s))
                  else
                  ChoiceChip(
                    label: Semantics(
                        value: h._gewaehltAmMac(_satz == s),
                        child: Text('$name ${zahl(s.toStringAsFixed(s < 10 ? 1 : 0))} sat/vB', style: h.mono(size: 11, color: p.ink))),
                    selected: _satz == s,
                    onSelected: (_) => setState(() => _satz = s),
                  ),
              ]),
              const SizedBox(height: 10),
            ],
            if (sat != null)
              _zeile(t('payAskAmount'), '${zahl(btcText(sat))} BTC', key: const ValueKey('wallet-frage-betrag')),
            if (z != null) ...[
              _zeile(t('wpFee'), '${zahl(btcText(z.gebuehr))} BTC (${z.vbytes} vB)'),
              _zeile(t('wpTotal'), '${zahl(btcText(z.betrag + z.gebuehr))} BTC', key: const ValueKey('wallet-frage-gesamt')),
            ],
            if (fertig && txid != null)
              SelectableText('txid $txid',
                  key: const ValueKey('wallet-frage-txid'),
                  style: h.mono(size: 10.5, color: p.muted, height: 1.45)),
            if (_schritt == _Zahlschritt.frage) ...[
              const SizedBox(height: 8),
              if (widget.chatId != null) Text(t('wpReceipt'), style: h.mono(size: 10.5, color: p.muted, height: 1.45)),
              Text(t('wpInfo'), style: h.mono(size: 10.5, color: p.tintInk, height: 1.45)),
            ],
          ]),
        ),
        actions: switch (_schritt) {
          _Zahlschritt.laedt => [
              TextButton(onPressed: () => Navigator.pop(context), child: Text(t('cancel'))),
              if (_fehler != null)
                TextButton(
                    key: const ValueKey('wallet-frage-versuchen'),
                    onPressed: () => unawaited(_lade()),
                    child: Text(t('n_wallet.versuchen'))),
            ],
          _Zahlschritt.frage => [
              TextButton(onPressed: () => Navigator.pop(context), child: Text(t('cancel'))),
              TextButton(
                key: const ValueKey('wallet-jetzt-senden'),
                onPressed: z == null || _zu ? null : () => unawaited(_bestaetigeUndSende(z)),
                child: Text(t('wpSend')),
              ),
            ],
          _Zahlschritt.sendet => const <Widget>[],
          _Zahlschritt.gesendet || _Zahlschritt.unklar => [
              if (_schritt == _Zahlschritt.unklar && (v?.unklar ?? false))
                TextButton(
                    key: const ValueKey('wallet-dieselbe'),
                    onPressed: () => unawaited(_nochmal(v!)),
                    child: Text(t('n_wallet.selbeNochmal'))),
              TextButton(
                  key: const ValueKey('wallet-ergebnis-zu'),
                  onPressed: () => Navigator.pop(context),
                  child: Text(t('close'))),
            ],
        },
      ),
    );
  }
}
