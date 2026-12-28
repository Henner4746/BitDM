// zahlung.dart — Zahlungsanfragen: anlegen, als Karte zeigen, bezahlen.
//
// Teil von home.dart (part). Geprueft wird in lib/core/zahlung/; hier steht
// nur, was der Mensch sieht und anfasst.
//
// DREI REGELN, an denen hier alles haengt:
//
//  * NIE OHNE KLICK. "Bezahlen" fragt erst nach und zeigt Absender, ganze
//    Adresse und Betrag; erst "Wallet oeffnen" gibt den Link an das System.
//    Eine Nachricht, die beim Ansehen eine Wallet aufspringen laesst, gibt
//    es nicht.
//  * DIE GANZE ADRESSE, NICHT EIN AUSZUG. Betrueger tauschen Adressen gegen
//    solche, die vorn und hinten gleich aussehen. In der Rueckfrage steht
//    sie vollstaendig, in Vierergruppen, gross genug zum Vergleichen.
//  * BITDM BEZAHLT NICHT. Es oeffnet die Wallet des Nutzers; ob und was dort
//    geschieht, erfaehrt BitDM nie.
part of '../home.dart';

extension _Zahlung on _HomeState {
  /// Der Dialog "Zahlung anfordern".
  Future<void> _legeZahlungsanfrageAn(String cid) async {
    final ziel = TextEditingController();
    final betrag = TextEditingController();
    final notiz = TextEditingController();
    var waehrung = Waehrung.bitcoin;
    ZahlungsPruefung? pruefung;
    var gezeigt = false;
    // Gesetzt, wenn die Adresse aus der eigenen Wallet in einem Testnetz kommt
    // — und nur, solange genau die im Feld steht. Sonst galt danach jede echte
    // Adresse als falsch, bis man das Fenster neu oeffnete (t03 Fund 17).
    String? testnetz;
    String? ausWallet;
    var fragt = false;
    var offen = true;

    ZahlungsPruefung pruefe() => Zahlungsanfrage.pruefe(waehrung, ziel.text,
        betragEingabe: betrag.text,
        notizEingabe: notiz.text,
        testnetz: waehrung == Waehrung.bitcoin ? testnetz : null);

    // Die Huelle ist eingabe_dialog.dart: quer mit Tastatur blieb hier von
    // Adresse und Betrag nichts zu sehen, und ein Tipp daneben warf alles weg.
    await _zeigeEingabe(
      voll: true,
      titel: t('payReqNew'),
      gefuellt: () => [ziel, betrag, notiz].any((f) => f.text.trim().isNotEmpty),
      inhalt: (neu) {
        // Beim Einfuegen schaltet die Waehrung von selbst um, wenn die
        // Eingabe eindeutig eine andere ist und dort taugt. Wer eine
        // Lightning-Rechnung in das Bitcoin-Feld legt, will Lightning.
        void geaendert(String _) {
          if (ziel.text.trim() != ausWallet) testnetz = null;
          var p = pruefe();
          if (p.fehler == ZahlungsFehler.falscheWaehrung && p.erkannt != null) {
            waehrung = p.erkannt!;
            p = pruefe();
          }
          neu(() => pruefung = p);
        }

        final fehler = pruefung?.fehler;
        final fehlerText = (!gezeigt && fehler == ZahlungsFehler.leer) || fehler == null
            ? null
            : t('payErr_${fehler.name}')
                .replaceFirst('{w}', pruefung?.erkannt?.anzeigename ?? '');
        InputDecoration feld(String hinweis) => InputDecoration(
            hintText: hinweis, counterText: '', hintStyle: mono(size: 13, color: p.dim));
        return [
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final w in Waehrung.values)
                  if (_m3 != null)
                    _m3Wahlchip(w.anzeigename, key: ValueKey('waehrung-${w.code}'), an: waehrung == w, waehle: () {
                      waehrung = w;
                      neu(() => pruefung = ziel.text.isEmpty ? null : pruefe());
                    })
                  else
                  ChoiceChip(
                    key: ValueKey('waehrung-${w.code}'),
                    label: Semantics(
                        value: _gewaehltAmMac(waehrung == w),
                        child: Text(w.anzeigename, style: mono(size: 12, color: p.ink))),
                    selected: waehrung == w,
                    onSelected: (_) {
                      waehrung = w;
                      neu(() => pruefung = ziel.text.isEmpty ? null : pruefe());
                    },
                  ),
              ]),
              const SizedBox(height: 10),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(
                  child: Feldname(t('payReqTarget_${waehrung.code}'), TextField(
                    autofillHints: ausfuellen,
                    key: const ValueKey('zahlung-ziel'),
                    controller: ziel,
                    maxLines: waehrung == Waehrung.bitcoin ? 1 : 3,
                    minLines: 1,
                    autocorrect: false,
                    enableSuggestions: false,
                    enableIMEPersonalizedLearning: false,
                    style: mono(size: 12.5, color: p.ink),
                    decoration: feld(t('payReqTarget_${waehrung.code}')),
                    onChanged: geaendert,
                  )),
                ),
                TextButton(
                  onPressed: () async {
                    final text = await _ablageText() ?? '';
                    if (text.isEmpty) {
                      _hinweis(t('n_einstieg.ablageNichts'),
                          dauer: const Duration(seconds: 4));
                      return;
                    }
                    ziel.text = text;
                    geaendert(ziel.text);
                  },
                  child: Text(t('payReqPaste')),
                ),
              ]),
              if (waehrung == Waehrung.bitcoin && st.wallet != null)
                Align(alignment: Alignment.centerLeft, child: TextButton(
                  key: const ValueKey('zahlung-aus-wallet'),
                  onPressed: fragt ? null : () async {
                    // JEDES MAL NACHSEHEN, wie beim Oeffnen der Wallet: auf die
                    // gemerkte Adresse kann inzwischen gezahlt worden sein. Die
                    // neue kommt aus derselben Suche, also findet die Wallet sie
                    // auch wieder. Hier wird nie selbst weitergezaehlt.
                    final vorher = ziel.text;
                    neu(() => fragt = true);
                    try {
                      await st.aktualisiereWallet(schnell: true)
                          .timeout(const Duration(seconds: 15));
                    } on TimeoutException {
                      // Dann die letzte bekannte, wie ohne Netz.
                    }
                    if (!offen) return;
                    neu(() => fragt = false);
                    // Inzwischen selbst etwas eingetragen oder umgeschaltet.
                    if (ziel.text != vorher || waehrung != Waehrung.bitcoin) return;
                    final a = st.walletStand?.empfangsAdresse;
                    if (a == null) return;
                    testnetz = st.walletTestnetz;
                    ausWallet = a;
                    ziel.text = a;
                    geaendert(a);
                  },
                  child: Text(fragt ? t('walletLoading') : '+ ${t('payFromWallet')}'),
                )),
              // JEDES FELD HAT DORT SEINEN EIGENEN RUNDEN KASTEN, ohne Abstand stiessen sie
              // aneinander (AP-044).
              if (_eigeneForm) const SizedBox(height: 8),
              if (testnetz != null)
                Text(t('payTestnet').replaceFirst('{n}', testnetz!),
                    style: mono(size: 11, weight: FontWeight.w600, color: p.tintInk)),
              if (waehrung == Waehrung.lightning)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(t('payReqLnAmount'), style: mono(size: 11, color: p.muted)),
                )
              else
                Feldname('${t('payReqAmount')} · ${waehrung.einheit}', TextField(
                  autofillHints: ausfuellen,
                  key: const ValueKey('zahlung-betrag'),
                  controller: betrag,
                  maxLength: 24,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  enableIMEPersonalizedLearning: false,
                  style: mono(size: 13, color: p.ink),
                  decoration: feld('${t('payReqAmount')} · ${waehrung.einheit}'),
                  onChanged: geaendert,
                )),
              if (_eigeneForm && waehrung != Waehrung.lightning) const SizedBox(height: 8),
              Feldname(t('payReqNote'), TextField(
                autofillHints: ausfuellen,
                key: const ValueKey('zahlung-notiz'),
                controller: notiz,
                maxLength: Zahlungsanfrage.maxNotiz,
                enableIMEPersonalizedLearning: false,
                style: mono(size: 13, color: p.ink),
                decoration: feld(t('payReqNote')),
                onChanged: geaendert,
              )),
              const SizedBox(height: 10),
              if (fehlerText != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(fehlerText,
                      key: const ValueKey('zahlung-fehler'),
                      style: mono(size: 11.5, color: p.tintInk, height: 1.45)),
                ),
              Text(t('payReqInfo'), style: mono(size: 10.5, color: p.muted, height: 1.5)),
        ];
      },
      tun: t('send'),
      tunKey: const ValueKey('zahlung-senden'),
      beiTun: (ctx, neu) async {
        final p = pruefe();
        if (!p.ok) {
          gezeigt = true;
          neu(() => pruefung = p);
          return;
        }
        Navigator.pop(ctx);
        _selbstGeschrieben = true;
        await st.sendeZahlungsanfrage(cid, p.anfrage!);
      },
    );
    offen = false;
    _entsorgeNachDemSchliessen([ziel, betrag, notiz]);
  }

  /// Adresse oder Rechnung in Vierergruppen — so laesst sie sich Stueck fuer
  /// Stueck vergleichen, und niemand verrutscht in der Zeile.
  static String _inGruppen(String s) {
    final sb = StringBuffer();
    for (var i = 0; i < s.length; i += 4) {
      if (i > 0) sb.write(' ');
      sb.write(s.substring(i, i + 4 > s.length ? s.length : i + 4));
    }
    return sb.toString();
  }

  /// Wer die Anfrage geschickt hat: in einer Gruppe das Mitglied, sonst die
  /// Gegenstelle des Chats.
  String _zahlungVon(String cid, Message m) => m.isMine ? st.meineAdresse : m.senderId;

  /// Die Karte in der Blase.
  Widget zahlungInhalt(String cid, Message m) {
    final z = Zahlungsanfrage.lies(m.text);
    // Kann nur eine kaputte Zeile sein (geprueft wurde beim Empfang).
    if (z == null) return Text(t('payReq'), style: mono(size: 12, color: p.dim));
    final ablauf = z.rechnung?.ablauf;
    if (ablauf == null) return _zahlungsKarte(cid, m, z);
    return _BisAblauf(ablauf: ablauf, baue: () => _zahlungsKarte(cid, m, z));
  }

  Widget _zahlungsKarte(String cid, Message m, Zahlungsanfrage z) {
    final rechnung = z.rechnung;
    final abgelaufen = rechnung?.abgelaufen(DateTime.now()) ?? false;
    final darf = st.zahlungMoeglich(cid, m);
    final von = _zahlungVon(cid, m);
    final betrag = switch (z.betragText) { final b? => zahl(b), null => null };
    final bezahlt = m.isMine ? null : st.bezahltStand(cid, m.id);
    return Column(
      key: ValueKey('zahlung-${m.id}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(gross('${t('payReq')} · ${z.waehrung.anzeigename}'),
            style: mono(size: 9, weight: FontWeight.w600, color: p.accLight, spacing: 1.1)),
        if (z.testnetz != null) _testnetzMarke(z.testnetz!),
        const SizedBox(height: 4),
        // VON WEM — mit Schluesselbild und Kurz-ID. Der Name, den man selbst
        // vergeben hat, steht davor: er kommt nie von der Gegenseite, also
        // kann ihn auch niemand vortaeuschen.
        Row(mainAxisSize: MainAxisSize.min, children: [
          SchluesselbildAnsicht(schluessel: von, farbe: p.accLight, leer: p.line, punkt: 2.5,
              beschriftung: t('keyArtLabel')),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
                m.isMine ? t('payMine') : '${t('payFrom')} ${kontaktEinzeilig(von)}',
                style: mono(size: 10.5, color: p.muted)),
          ),
        ]),
        const SizedBox(height: 6),
        Text(betrag ?? t('payOpen'),
            key: ValueKey('zahlung-betrag-${m.id}'),
            style: TextStyle(
                fontSize: _pt(betrag == null ? 13 : 16),
                fontWeight: FontWeight.w700,
                color: betrag == null ? p.muted : p.ink,
                height: 1.3)),
        if (z.satText != null)
          Text(z.satText!, style: mono(size: 10.5, color: p.muted)),
        if (z.notiz != null || rechnung?.beschreibung != null) ...[
          const SizedBox(height: 3),
          Text(z.notiz ?? rechnung!.beschreibung!,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: _pt(12.5), color: p.ink, height: 1.4)),
        ],
        const SizedBox(height: 8),
        // DER QR-CODE ENTSTEHT HIER, auf dem Geraet (zxing2, lib/core/qr_bild.dart)
        // — kein Dienst im Netz sieht, wer wem welche Adresse zeigt. Immer
        // schwarz auf weiss mit Rand: dunkle Themen invertiert scannt nicht
        // jede Kamera.
        Opacity(
          opacity: abgelaufen ? 0.35 : 1,
          child: Container(
            padding: const EdgeInsets.all(8),
            color: Colors.white,
            child: QrBild(z.qrInhalt,
                key: ValueKey('zahlung-qr-${m.id}'),
                vordergrund: Colors.black, hintergrund: Colors.white, kante: 168,
                ansage: t('n_vorlesen.qrZahlung')),
          ),
        ),
        const SizedBox(height: 6),
        Text(
            z.waehrung == Waehrung.lightning
                ? '${z.ziel.substring(0, 16)}…${z.ziel.substring(z.ziel.length - 8)}'
                : _inGruppen(z.ziel),
            key: ValueKey('zahlung-ziel-${m.id}'),
            style: mono(size: 11, color: p.ink, height: 1.5)),
        if (rechnung != null) ...[
          const SizedBox(height: 3),
          Text(
              abgelaufen
                  ? t('payExpired')
                  : t('payValidUntil').replaceFirst(
                      '{t}',
                      rechnung.ablauf.toLocal().year == DateTime.now().year
                          ? zeitVon(rechnung.ablauf)
                          : '${zeitVon(rechnung.ablauf)} ${rechnung.ablauf.toLocal().year}'),
              style: mono(size: 10, color: abgelaufen ? p.tintInk : p.dim)),
        ],
        if (bezahlt != null) _bezahltZeile(m, bezahlt),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          anhangKnopf(t('payCopy'), () => _kopiereZiel(z)),
          if (!m.isMine)
            KeyedSubtree(
              key: ValueKey('zahlung-bezahlen-${m.id}'),
              child: anhangKnopf(t('payPay'),
                  darf && !abgelaufen
                      ? () => _wennNichtBezahlt(cid, m, (_) => _bestaetigeZahlung(cid, m, z))
                      : null,
                  betont: bezahlt == null),
            ),
          if (!m.isMine && st.walletKannZahlen(z))
            KeyedSubtree(
              key: ValueKey('zahlung-wallet-${m.id}'),
              child: anhangKnopf(t('payWithWallet'),
                  darf && !abgelaufen
                      ? () => _wennNichtBezahlt(cid, m, (n) => _zahleMitWallet(cid, m, z, n))
                      : null,
                  betont: bezahlt == null),
            ),
        ]),
        if (!m.isMine && !darf && !m.widerrufen)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(t('payNotAccepted'),
                key: ValueKey('zahlung-erst-annehmen-${m.id}'),
                style: mono(size: 10, color: p.tintInk, height: 1.4)),
          ),
      ],
    );
  }

  void _kopiereZiel(Zahlungsanfrage z) {
    unawaited(Clipboard.setData(ClipboardData(text: z.ziel)));
    _hinweis(t('payCopied'));
  }

  /// Die Rueckfrage vor dem Bezahlen: Absender, GANZE Adresse, Betrag.
  Future<void> _bestaetigeZahlung(String cid, Message m, Zahlungsanfrage z) async {
    // Die Karte kann einen Augenblick nachgehen (siehe [_BisAblauf]).
    if (z.rechnung?.abgelaufen(DateTime.now()) ?? false) {
      _hinweis(t('payExpired'));
      return;
    }
    final von = _zahlungVon(cid, m);
    final betrag = switch (z.betragText) { final b? => zahl(b), null => null };
    Widget zeile(String titel, Widget inhalt) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(gross(titel),
                style: mono(size: 9, weight: FontWeight.w600, color: p.dim, spacing: 1.1)),
            const SizedBox(height: 4),
            inhalt,
          ]),
        );
    final ja = await showDialog<bool>(
      context: context,
      builder: (ctx) => Rueckfrage(
        backgroundColor: p.surf,
        title: Text(t('payAskTitle'), style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            zeile(
                t('payAskFrom'),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SchluesselbildAnsicht(schluessel: von, farbe: p.accLight, leer: p.line, punkt: 4,
                      beschriftung: t('keyArtLabel')),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (st.spitznameVon(von) case final name?)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 3),
                          child: Text(name,
                              style: mono(size: 12.5, weight: FontWeight.w600, color: p.ink)),
                        ),
                      Text(adresseFormatiert(von),
                          key: const ValueKey('zahlung-frage-von'),
                          style: _alsKennung(mono(size: 11.5, color: p.ink, height: 1.45))),
                    ]),
                  ),
                ])),
            zeile(
                '${z.waehrung.anzeigename} · '
                '${z.waehrung == Waehrung.lightning ? t('payAskToLn') : t('payAskTo')}',
                _m3 != null
                    ? _m3Adressfeld(z.ziel, const ValueKey('zahlung-frage-ziel'),
                        klein: z.waehrung == Waehrung.lightning)
                    : Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: _deko(
                      color: p.surf2,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: p.line)),
                  // VOLLSTAENDIG, in Vierergruppen und gross. Kein Auszug,
                  // kein "…" — auch bei einer langen Rechnung nicht.
                  child: Text(_inGruppen(z.ziel),
                      key: const ValueKey('zahlung-frage-ziel'),
                      style: mono(
                          size: z.waehrung == Waehrung.lightning ? 12 : 15,
                          weight: FontWeight.w500,
                          color: p.ink,
                          height: 1.55)),
                )),
            zeile(
                t('payAskAmount'),
                Text(
                    betrag == null
                        ? t('payAskAmountOpen')
                        : [betrag, ?z.satText].join(' · '),
                    key: const ValueKey('zahlung-frage-betrag'),
                    style: mono(size: 13, weight: FontWeight.w600, color: p.ink))),
            if (z.notiz != null)
              zeile(t('payAskNote'),
                  Text(z.notiz!, style: TextStyle(fontSize: _pt(13), color: p.ink, height: 1.4))),
            Text(t('payAskInfo'), style: mono(size: 11, color: p.muted, height: 1.5)),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('cancel'))),
          TextButton(
              key: const ValueKey('zahlung-wallet-oeffnen'),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(t('payAskOpen'))),
        ],
      ),
    );
    if (ja != true || !mounted) return;
    if (z.rechnung?.abgelaufen(DateTime.now()) ?? false) {
      _hinweis(t('payExpired'));
      return;
    }
    final link = z.bezahlLink;
    final geoeffnet = await (st.walletAttrappe ?? _oeffneWalletApp)(link);
    if (!geoeffnet && mounted) await _keineWallet(z);
  }

  /// Gibt den Link an das System. Nur [LaunchMode.externalApplication]: die
  /// Wallet soll als eigene App aufgehen, nicht in einer Ansicht in BitDM.
  static Future<bool> _oeffneWalletApp(Uri link) async {
    // AM RECHNER SAGT launchUrl NICHT DIE WAHRHEIT: xdg-open (Linux) und
    // ShellExecute (Windows) nehmen jedes Schema an und melden Erfolg, auch
    // wenn keine App es oeffnet (Nachweislauf 30.11.2026 unter Linux). Also
    // vorher fragen, ob das System einen Zustaendigen kennt.
    if (!kIsWeb && !await _hatZustaendigen(link.scheme)) return false;
    try {
      return await launchUrl(link, mode: LaunchMode.externalApplication);
    } on Object {
      // Android ohne passende App, Linux ohne Zustaendigen fuer das Schema:
      // je nach Plattform false oder eine Ausnahme. Fuer den Nutzer dasselbe.
      return false;
    }
  }

  /// Ob das System eine App fuer [schema] kennt. Android meldet das selbst
  /// ehrlich (false aus launchUrl); hier geht es um Linux und Windows. Im
  /// Zweifel (Werkzeug fehlt) true: dann entscheidet launchUrl.
  static Future<bool> _hatZustaendigen(String schema) async {
    try {
      if (Platform.isLinux) {
        final r = await Process.run(
            'xdg-mime', ['query', 'default', 'x-scheme-handler/$schema']);
        if (r.exitCode != 0) return true;
        return '${r.stdout}'.trim().isNotEmpty;
      }
      if (Platform.isWindows) {
        final r = await Process.run('reg', ['query', 'HKCR\\$schema', '/v', 'URL Protocol']);
        return r.exitCode == 0;
      }
    } on Object {
      return true;
    }
    return true;
  }

  Future<void> _keineWallet(Zahlungsanfrage z) => showDialog<void>(
        context: context,
        builder: (ctx) => Rueckfrage(
          backgroundColor: p.surf,
          title: Text(t('payNoWalletTitle'), style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
          content: Text(t('payNoWallet').replaceFirst('{schema}', z.waehrung.schema),
              key: const ValueKey('zahlung-keine-wallet'),
              style: mono(size: 12.5, color: p.muted, height: 1.5)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('close'))),
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                _kopiereZiel(z);
              },
              child: Text(t('payCopyAddress')),
            ),
          ],
        ),
      );

  Widget _testnetzMarke(String netz) => Padding(
        padding: const EdgeInsets.only(top: 3),
        child: Container(
          key: const ValueKey('zahlung-testnetz'),
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          decoration: _deko(
              color: p.tint, borderRadius: BorderRadius.circular(4), border: Border.all(color: p.tintLine)),
          child: Text(gross(t('payTestnet').replaceFirst('{n}', netz)),
              style: mono(size: 8.5, weight: FontWeight.w600, color: p.tintInk, spacing: 0.8)),
        ),
      );

  /// Der Beleg in der Blase: Betrag, Adresse, txid — und auf Wunsch die
  /// Pruefung mit der EIGENEN Wallet, denn der Beleg selbst beweist nichts.
  Widget belegInhalt(String cid, Message m) {
    final b = Zahlungsbeleg.lies(m.text);
    if (b == null) return Text(t('paySent'), style: mono(size: 12, color: p.dim));
    final geprueft = _belegPruefung[m.id];
    final kannPruefen = st.wallet != null && b.testnetz == st.walletTestnetz;
    return Column(
      key: ValueKey('beleg-${m.id}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(gross('${t('paySent')} · Bitcoin'),
            style: mono(size: 9, weight: FontWeight.w600, color: p.accLight, spacing: 1.1)),
        if (b.testnetz != null) _testnetzMarke(b.testnetz!),
        const SizedBox(height: 6),
        Text(zahl(b.betragText), style: TextStyle(fontSize: _pt(16), fontWeight: FontWeight.w700, color: p.ink, height: 1.3)),
        const SizedBox(height: 4),
        Text(_inGruppen(b.adresse), style: mono(size: 10.5, color: p.ink, height: 1.5)),
        const SizedBox(height: 4),
        Text('txid ${b.txid.substring(0, 16)}…', style: mono(size: 10, color: p.muted)),
        const SizedBox(height: 4),
        Text(geprueft ?? t('payReceiptClaim'),
            key: ValueKey('beleg-stand-${m.id}'),
            style: mono(size: 10.5, color: geprueft == null ? p.dim : p.ink, height: 1.4)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          anhangKnopf(t('payCopyTxid'), () {
            unawaited(Clipboard.setData(ClipboardData(text: b.txid)));
            _hinweis(t('payTxidCopied'));
          }),
          if (!m.isMine && kannPruefen)
            KeyedSubtree(
              key: ValueKey('beleg-pruefen-${m.id}'),
              child: anhangKnopf(t('payReceiptCheck'), () async {
                setState(() => _belegPruefung[m.id] = t('payReceiptChecking'));
                String text;
                try {
                  final r = await st.wallet!.pruefeZahlung(b.txid, b.adresse);
                  final an = '${zahl(btcText(r.anAdresse))} BTC';
                  // AELTER ALS DIE ANFRAGE? Dann belegt die Transaktion eine
                  // fruehere Zahlung an dieselbe Adresse, nicht diese
                  // (Review von PR #51). Ohne Bezug gilt der Beleg selbst.
                  final bezug = st.verlaufVon(cid).where((x) => x.id == b.anfrage).firstOrNull;
                  final seit = (bezug ?? m).timestamp.subtract(const Duration(hours: 2));
                  if (r.bestaetigungen == null) {
                    text = t('payReceiptMissing');
                  } else if (r.zeit != null && r.zeit!.isBefore(seit)) {
                    text = t('payReceiptOld').replaceFirst('{t}', zeitVon(r.zeit!));
                  } else if (r.anAdresse < b.sat) {
                    text = t('payReceiptShort').replaceFirst('{b}', an);
                  } else if (r.bestaetigungen == 0) {
                    text = t('payReceiptMempool').replaceFirst('{b}', an);
                  } else {
                    text = t(r.bestaetigungen == 1 ? 'n_wallet.eineBestaetigung' : 'payReceiptFound')
                        .replaceFirst('{c}', '${r.bestaetigungen}')
                        .replaceFirst('{b}', an);
                  }
                } on WalletOhneNetz catch (e) {
                  text = t(e.text);
                } on Object catch (e) {
                  text = _walletFehlerText(e);
                }
                if (mounted) setState(() => _belegPruefung[m.id] = text);
              }),
            ),
        ]),
      ],
    );
  }
}

/// Zeichnet [baue] neu, sobald [ablauf] vorbei ist. Sonst sah eine Rechnung im
/// offenen Chat weiter gueltig aus, samt QR-Code zum Abfotografieren
/// (Funktionstest vom 25.12.2026).
///
/// DER WECKER LAEUFT NUR, SOLANGE DIE KARTE ZU SEHEN IST: aus der Liste
/// gerollt gibt es sie nicht mehr, und unter einer anderen Seite steht
/// [TickerMode] auf aus.
class _BisAblauf extends StatefulWidget {
  const _BisAblauf({required this.ablauf, required this.baue});

  final DateTime ablauf;
  final Widget Function() baue;

  @override
  State<_BisAblauf> createState() => _BisAblaufState();
}

class _BisAblaufState extends State<_BisAblauf> {
  Timer? _wecker;

  /// Hoechstens eine Minute am Stueck: schlaeft das Geraet, bleibt ein Timer
  /// stehen und kaeme sonst um die ganze Schlafzeit zu spaet.
  void _stelle() {
    _wecker?.cancel();
    _wecker = null;
    if (!TickerMode.valuesOf(context).enabled) return;
    final rest = widget.ablauf.difference(DateTime.now());
    if (rest <= Duration.zero) return;
    const laengstens = Duration(minutes: 1);
    _wecker = Timer(
        rest < laengstens ? rest + const Duration(milliseconds: 20) : laengstens, () {
      if (!widget.ablauf.isAfter(DateTime.now())) setState(() {});
      _stelle();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _stelle();
  }

  @override
  void didUpdateWidget(_BisAblauf alt) {
    super.didUpdateWidget(alt);
    if (alt.ablauf != widget.ablauf) _stelle();
  }

  @override
  void dispose() {
    _wecker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.baue();
}
