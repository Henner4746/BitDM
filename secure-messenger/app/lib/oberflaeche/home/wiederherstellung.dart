// wiederherstellung.dart — Wiederherstellen mit den zwoelf Woertern, Teilgeheimnisse.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
// SICHERHEITSRELEVANT: wer die Sperre prueft, liest home.dart, sperre.dart
// und zugriff.dart und sucht in den uebrigen Teilen nach frischBestaetigt.
part of '../home.dart';

extension _Wiederherstellung on _HomeState {
  /// Fragt nach k von n, zerlegt die Woerter und zeigt die Teile.
  Future<void> _erzeugeTeile() async {
    // Die Teile SIND die zwoelf Woerter, nur zerlegt — also erst ausweisen.
    if (!await frischBestaetigt()) return;
    if (!mounted) return;
    var wahl = '3/5';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, neu) => AlertDialog(
          title: Text(t('trustTitle')),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('trustHow'), style: mono(size: 12, color: p.muted, height: 1.5)),
            const SizedBox(height: 12),
            segmented(['2/3', '3/5', '4/7'], ['2 / 3', '3 / 5', '4 / 7'], wahl, (v) => neu(() => wahl = v)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t('cancel'))),
            TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t('actCreate'))),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final k = int.parse(wahl.split('/')[0]);
    final n = int.parse(wahl.split('/')[1]);
    final List<Teil> teile;
    try {
      teile = teileWoerter(await st.phraseAusEinstellungen(), schwelle: k, anzahl: n);
    } catch (e) {
      _hinweis('$e');
      return;
    }
    if (!mounted) return;
    // Die Teile sind die Woerter in Stuecken: Screenshot-Schutz, solange das
    // Blatt offen ist — auch wenn er in den Einstellungen aus ist.
    await st.geheimnisSichtbar(true);
    if (!mounted) {
      await st.geheimnisSichtbar(false);
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('trustSheetTitle').replaceFirst('{k}', '$k').replaceFirst('{n}', '$n'),
                style: mono(size: 14, weight: FontWeight.w600, color: p.ink, height: 1.4)),
            const SizedBox(height: 6),
            Text(t('trustWarn').replaceFirst('{k}', '$k'),
                style: mono(size: 11.5, color: p.tintInk, height: 1.5)),
            const SizedBox(height: 12),
            for (var i = 0; i < teile.length; i++)
              Container(
                key: ValueKey('teil-$i'),
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                    color: p.surf2, borderRadius: BorderRadius.circular(8), border: Border.all(color: p.line)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${t('trustPart')} ${i + 1} / $n',
                      style: mono(size: 10, weight: FontWeight.w600, color: p.dim, spacing: 1)),
                  const SizedBox(height: 4),
                  SelectableText(teile[i].alsText(), style: mono(size: 11, color: p.ink, height: 1.5)),
                  const SizedBox(height: 8),
                  Row(children: [
                    Expanded(child: outlineBtn(t('copy'), () async {
                      // Derselbe Weg wie fuer die ganzen Woerter (als sensibel
                      // markiert, aus dem Verlauf heraus), nur mit der
                      // kuerzeren Frist, die hier schon immer galt.
                      final ok = await GeheimeAblage.kopiere(teile[i].alsText(),
                          frist: ablageFrist);
                      _hinweis(t(ok ? 'copiedSecret' : 'copySecretFailed'));
                    }, padding: const EdgeInsets.all(8))),
                    const SizedBox(width: 8),
                    Expanded(child: outlineBtn(t('trustSend'), () => _sendeTeil(teile[i]),
                        accent: false, padding: const EdgeInsets.all(8))),
                  ]),
                ]),
              ),
          ]),
        ),
      ),
    ).whenComplete(() => st.geheimnisSichtbar(false));
  }

  /// Schickt einen Teil verschluesselt an einen Kontakt.
  Future<void> _sendeTeil(Teil teil) async {
    final kandidaten = st.aktiveKontakte.where((k) => !st.istNotizen(k.id)).toList();
    if (kandidaten.isEmpty) {
      _hinweis(t('trustNoContacts'));
      return;
    }
    final ziel = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(t('trustSend')),
        children: [
          for (final k in kandidaten)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, k.id),
              child: Text(kontaktEinzeilig(k.id), style: mono(size: 13, color: p.ink, height: 1.4)),
            ),
        ],
      ),
    );
    if (ziel == null) return;
    // GEHEIM: nach der Zustellung aus dem eigenen Verlauf geschwaerzt und
    // nicht an die eigenen Zweitgeraete gespiegelt — sonst laegen alle Teile
    // hier im Klartext, und die frische Anmeldung vor "Teile erzeugen" waere
    // mit einem Blick in den Verlauf umgangen.
    final ging = await st.senden(ziel, '${t('trustMsg')}\n\n${teil.alsText()}', geheim: true);
    _hinweis(t(ging ? 'trustSent' : 'n_pcstart.teilNicht'));
  }

  /// Die eingegebenen Woerter, klein und ohne Leerraum.
  List<String> get _phraseWoerter => phraseCtl.text
      .toLowerCase()
      .split(RegExp(r'[^a-z]+'))
      .where((w) => w.isNotEmpty)
      .toList();

  /// Welche davon nicht in der BIP39-Liste stehen.
  Set<int> get _unbekannteWoerter {
    final aus = <int>{};
    final woerter = _phraseWoerter;
    for (var i = 0; i < woerter.length; i++) {
      if (!bip39EnglishWordlist.contains(woerter[i])) aus.add(i);
    }
    return aus;
  }

  Future<void> _stelleWieder() async {
    // EIN DOPPELKLICK STELLT EINMAL WIEDER HER — wie bei [doCreate].
    if (screen != 'restore') return;
    final woerter = _woerterAusEingabe();
    if (woerter == null) return;
    return _fuehreWiederherstellungAus(woerter);
  }

  /// Die zwoelf Woerter aus dem Eingabefeld — oder null, wenn sie so nicht
  /// taugen. Warum nicht, steht dann in [restoreFehler].
  ///
  /// Fuer beide Stellen, an denen man sie eintippt: hier beim
  /// Wiederherstellen und am Sperrbildschirm (home/sperre.dart).
  List<String>? _woerterAusEingabe() {
    final woerter = _phraseWoerter;
    setState(() => restoreFehler = null);

    // TEILE VON VERTRAUENSKONTAKTEN statt der Woerter: stehen sie im Feld,
    // werden daraus die zwoelf Woerter, und danach geht es genau so weiter,
    // als haette jemand sie getippt — mit derselben Pruefsumme am Ende.
    if (phraseCtl.text.toUpperCase().contains('BITDM-TEIL')) {
      try {
        final teile = phraseCtl.text
            .split(RegExp(r'(?=BITDM-TEIL)', caseSensitive: false))
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .map(Teil.ausText)
            .toList();
        return woerterAusTeilen(teile);
      } catch (e) {
        setState(() => restoreFehler = '${t('restorePartsBad')} $e');
        return null;
      }
    }

    if (woerter.length != kRecoveryPhraseWords) {
      setState(() => restoreFehler = t('restoreCount')
          .replaceFirst('{n}', '${woerter.length}')
          .replaceFirst('{soll}', '$kRecoveryPhraseWords'));
      return null;
    }
    if (_unbekannteWoerter.isNotEmpty) {
      setState(() => restoreFehler = t('restoreUnknownWord'));
      return null;
    }

    return woerter;
  }

  /// "Woerter neu eingeben" auf der Karte ueber der Chatliste.
  ///
  /// HIER WIRD NOCH NICHTS GELOESCHT. Bis 22.12.2026 warf dieser Knopf die
  /// Identitaet sofort weg. Wer dann DIESELBEN Woerter eingab (sie stimmten ja,
  /// der Relay kannte sie nur nicht), kam mit neuem Geraeteschluessel zurueck,
  /// und die Geraeteliste enthielt schon ein Geraet: das eigene von eben. Es
  /// stand als fremdes Geraet da, dessen Einladung man braeuchte. Abmelden
  /// laesst es sich vorher auch nicht: der Relay nimmt keine leere
  /// Geraeteliste an. Also erst vergleichen, dann loeschen
  /// ([_machPlatzFuerWoerter]).
  ///
  /// DIE WOERTER STEHEN SCHON IM FELD: gesucht wird meist EIN falsches Wort.
  /// Darum vorher die frische Anmeldung, wie bei "Woerter zeigen".
  Future<void> _woerterNochmalEingeben() async {
    if (!await frischBestaetigt()) return;
    var woerter = const <String>[];
    try {
      woerter = await st.phraseAusEinstellungen();
    } on Object {
      // Dann eben ein leeres Feld.
    }
    if (!mounted || st.gesperrt || !st.hatIdentitaet) return;
    setState(() {
      phraseCtl.text = woerter.join(' ');
      restoreFehler = null;
      screen = 'restore';
    });
  }

  /// Zurueck vom Eingeben der Woerter: zum Anfang, oder in die Chatliste, wenn
  /// es schon eine Identitaet gibt. Dann stehen im Feld die ECHTEN Woerter;
  /// sie bleiben nicht liegen.
  void _verlasseWiederherstellung() {
    if (st.hatIdentitaet) phraseCtl.clear();
    setState(() {
      screen = st.hatIdentitaet ? 'chats' : 'onboard';
      restoreFehler = null;
    });
  }

  /// Macht Platz fuer [woerter], wenn hier schon eine Identitaet ist
  /// ([_woerterNochmalEingeben]). `false`: es gibt nichts wiederherzustellen,
  /// und der naechste Bildschirm steht schon fest.
  Future<bool> _machPlatzFuerWoerter(List<String> woerter) async {
    // ERST PRUEFEN: ein Tippfehler darf nichts loeschen.
    if (!st.core.isValidRecoveryPhrase(woerter)) {
      if (!mounted) return false;
      setState(() {
        screen = 'restore';
        restoreFehler = t('restoreChecksum');
      });
      return false;
    }
    // DIESELBEN WOERTER: es ist alles schon da. Die Karte ist beantwortet,
    // und dieses Geraet bleibt, was es ist.
    if (listEquals(woerter, await st.phraseAusEinstellungen())) {
      if (!mounted) return false;
      st.wiederhergestelltStimmt();
      _verlasseWiederherstellung();
      return false;
    }
    if (!mounted) return false;
    // ANDERE WOERTER, UND HIER IST SCHON ETWAS: dann fragen. Meist ist die
    // Identitaet eine Minute alt und leer, dann waere die Frage nur im Weg.
    // AUCH DIE NOTIZEN ZAEHLEN: es gibt sie erst, wenn jemand sie geoeffnet
    // hat.
    final mitWallet = await _hatWallet();
    if (!mounted) return false;
    final etwasDa =
        mitWallet || st.gruppen.isNotEmpty || st.kontakte.isNotEmpty;
    if (etwasDa && !await _frageErsetzen(mitWallet: mitWallet)) {
      if (mounted) setState(() => screen = 'restore');
      return false;
    }
    await st.allesLoeschen(abmelden: true);
    return mounted;
  }

  /// Ob hier eine Wallet liegt, die [AppState.allesLoeschen] mitnimmt.
  ///
  /// Auch eine, die sich nicht oeffnen liess ([AppState.wallet] ist dann
  /// null). Gibt die Ablage keine Antwort, gilt sie als da: einmal zu oft
  /// gefragt kostet nichts, ihr Geld schon.
  Future<bool> _hatWallet() async {
    if (st.wallet != null) return true;
    if (!st.walletMoeglich) return false;
    try {
      return await st.walletAblage.lies().timeout(const Duration(seconds: 2)) !=
          null;
    } on Object {
      return true;
    }
  }

  /// [mitWallet]: dann steht auch da, dass ihr Geld ohne ihre eigenen Woerter
  /// weg ist. Die zwoelf Woerter von BitDM bringen sie nicht zurueck.
  Future<bool> _frageErsetzen({required bool mitWallet}) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          key: const ValueKey('identitaet-ersetzen'),
          title: Text(t('n_einstieg.ersetzenTitel')),
          content: SingleChildScrollView(
            child: Text([
              t('n_einstieg.ersetzenText'),
              if (mitWallet) t('n_einstieg.ersetzenWallet'),
            ].join('\n\n')),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(t('cancel'))),
            TextButton(
                key: const ValueKey('identitaet-ersetzen-ja'),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(t('n_einstieg.ersetzenJa'))),
          ],
        ),
      ) ??
      false;

  /// Der letzte Schritt beider Wege, aus den Woertern und aus den Teilen.
  ///
  /// AUS 'creating' FUEHRT IMMER EIN WEG HERAUS. Bis 21.12.2026 blieb die
  /// Ansicht dort stehen, sobald das Wiederherstellen warf statt false zu
  /// melden.
  Future<void> _fuehreWiederherstellungAus(List<String> woerter) async {
    setState(() => screen = 'creating');
    String? fehler;
    // Ob hier (noch) die vorige Identitaet liegt.
    var alteDa = st.hatIdentitaet;
    try {
      if (alteDa && !await _machPlatzFuerWoerter(woerter)) return;
      alteDa = false;
      // Die Woerter stehen alle in der Liste, aber die Pruefsumme stimmt
      // nicht: es sind die richtigen Woerter in der falschen Reihenfolge,
      // oder eines ist ein anderes aus derselben Liste. Das muss anders
      // klingen als "ein Wort kenne ich nicht".
      bool ok;
      try {
        ok = await st.identitaetWiederherstellen(woerter);
      } on AlteDatenException {
        // Hier liegen Nachrichten, zu denen diese Woerter nicht gehoeren:
        // vertippt, oder eine andere Identitaet. Nie ungefragt loeschen.
        if (!mounted) return;
        final weiter = await _frageFremdeDaten();
        if (!mounted) return;
        if (!weiter) {
          setState(() {
            screen = 'restore';
            restoreFehler = t('n_sicher.fremdeDatenPruefen');
          });
          return;
        }
        ok = await st.identitaetWiederherstellen(woerter, alteDatenVerwerfen: true);
      }
      if (!ok) fehler = 'restoreChecksum';
    } on Object {
      // An den Woertern lag es nicht. Ist die Identitaet trotzdem da,
      // scheiterte nur etwas danach, und es geht weiter.
      if (alteDa || !st.hatIdentitaet) fehler = 'restoreFailed';
    }
    if (!mounted) return;
    if (fehler == null) {
      phraseCtl.clear();
    } else if (phraseCtl.text.isEmpty) {
      // Das Loeschen in [_machPlatzFuerWoerter] hat das Feld geleert. Noch
      // einmal tippen soll niemand muessen, nur weil es danach klemmte.
      phraseCtl.text = woerter.join(' ');
    }
    // DANN DER SCHUTZ, WIE NACH DEM ANLEGEN. Bis 22.12.2026 ging es gleich in
    // die Chatliste, und wer umzog, wurde nie gefragt. Im Browser schuetzt
    // ohne Passwort gar nichts vor dem, der ihn als Naechster oeffnet.
    // Ueberspringen geht wie dort; danach zur Chatliste ([go]).
    final zumSchutz = fehler == null && st.faktoren.isEmpty;
    setState(() {
      _schutzNachUmzug = zumSchutz;
      screen = fehler != null ? 'restore' : zumSchutz ? 'secure' : 'chats';
      restoreFehler = fehler == null ? null : t(fehler);
    });
  }

  Widget wiederherstellenScreen() {
    // OBEN NUR DER ERSTE ABSATZ. Alle drei vor dem Feld schoben es auf einem
    // kleinen Telefon aus dem Bild: man las eine Seite Text und sah nirgends,
    // wo die Woerter hinsollen. Der zweite ("Alte Nachrichten kommen nicht
    // mit") steht vor dem Knopf, der dritte (andere Geraete) darunter.
    final absaetze = t('restoreIntro').split('\n\n');
    // LIEGEN DIE NACHRICHTEN NOCH HIER, stimmt das Gegenteil von "Alte
    // Nachrichten kommen nicht mit" — dann stehen dieser Satz und der letzte
    // ganz unten nicht da. Bis 22.12.2026 stand beides untereinander.
    final liegtNochHier = st.alteDaten || st.schluesselspeicherZu;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 17, 22, 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          // EINE GLYPHE FUER ALLE ZURUECK-KNOEPFE, auf jeder Plattform. Dieser
          // hier war der einzige mit '<', 'add', 'test' und 'nahHilfe' hatten
          // schon '‹' — und die beiden sehen deutlich verschieden aus. Das ist
          // eine Vereinheitlichung und keine Desktop-Sache: sie aendert das
          // Zeichen auch auf dem Telefon, und das ist gewollt (30.07.2026).
          // Nicht auf `go` umgestellt — hier muss zusaetzlich `restoreFehler`
          // weg.
          iconBtn('‹', _verlasseWiederherstellung),
          const SizedBox(width: 11),
          Expanded(child: h2(t('restoreTitle'), size: 24)),
        ]),
        const SizedBox(height: 12),
        Text(absaetze.first,
            style: mono(size: 12.5, weight: FontWeight.w300, color: p.muted, height: 1.6)),
        if (liegtNochHier) ...[
          const SizedBox(height: 12),
          _hinweisKasten(t('n_sicher.alteDatenWoerter'), warnend: false),
        ],
        const SizedBox(height: 14),
        ..._phrasenEingabe(_stelleWieder),

        const SizedBox(height: 14),
        if (!liegtNochHier) ...[
          Text(absaetze[1],
              style: mono(size: 12.5, weight: FontWeight.w300, color: p.muted, height: 1.6)),
          const SizedBox(height: 14),
        ],
        _knopfBreite(outlineBtn(t('restoreDo'), _stelleWieder,
            padding: const EdgeInsets.all(14), fontSize: 13)),
        const SizedBox(height: 14),

        Text(t('restoreParts'),
            style: mono(size: 11, color: p.dim, height: 1.5)),
        const SizedBox(height: 12),
        Text(absaetze.skip(2).join('\n\n'),
            style: mono(size: 12.5, weight: FontWeight.w300, color: p.muted, height: 1.6)),
        if (!liegtNochHier) const SizedBox(height: 12),

        // WAS DIE WIEDERHERSTELLUNG NICHT ZURUECKBRINGT. Das gehoert VOR die
        // Handlung, nicht danach: wer hier erwartet, seine Unterhaltungen
        // wiederzusehen, wird sonst zweimal enttaeuscht.
        if (!liegtNochHier)
          Text(t('restoreNote'), style: mono(size: 11, color: p.dim, height: 1.55)),
      ]),
    );
  }

  /// Das Feld fuer die zwoelf Woerter mit Einfuegen, Zaehler, den Woertern
  /// einzeln und der Meldung darunter. Fuer das Wiederherstellen und fuer den
  /// Sperrbildschirm (home/sperre.dart). [fertig] liegt auf Strg+Eingabe.
  List<Widget> _phrasenEingabe(VoidCallback fertig) {
    final woerter = _phraseWoerter;
    final unbekannt = _unbekannteWoerter;
    final vollstaendig = woerter.length == kRecoveryPhraseWords;
    return [
        // DER RAHMEN ZEIGT DEN FOKUS — IM FENSTER. Der Kasten zeichnet den
        // Rahmen, das Feld darin weiss nichts davon; beim Hineinklicken oder
        // Hineintabben aenderte sich bisher nichts Sichtbares, und auf einem
        // leeren Feld war damit nicht zu erkennen, dass es am Zug ist. Auf dem
        // Telefon bleibt er still: dort ist Tippen ins Feld der Normalfall, der
        // Rahmen wuerde bei jeder Benutzung wechseln, und jeder Wechsel kostet
        // einen Neubau des ganzen _HomeState (siehe initState).
        //
        // DEN FOKUS BEIM OEFFNEN bekommt dieses Feld im Fenster von
        // [_sorgeFuerFokus] — nicht ueber `autofocus`, siehe die Begruendung
        // dort. Auf dem Telefon geschieht das absichtlich nicht: dort wuerde
        // die Tastatur ungefragt aufklappen und den halben Bildschirm nehmen.
        // STRG+EINGABE STELLT WIEDER HER, Eingabe allein nicht: das Feld hat
        // vier Zeilen, dort ist die Eingabetaste der Zeilenumbruch. Strg+
        // Eingabe ist am Schreibtisch die uebliche Abkuerzung fuer "fertig" in
        // einem mehrzeiligen Feld — ohne sie war der wichtigste Bildschirm der
        // App ohne Maus nicht zu bedienen.
        _mitStrgEingabe(
          fertig,
          Container(
          decoration: BoxDecoration(
              color: p.surf2,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                  color: _imFenster && _phraseFokus.hasFocus
                      ? p.accent
                      : p.line)),
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: phraseCtl,
            focusNode: _phraseFokus,
            maxLines: 4,
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: TextCapitalization.none,
            onChanged: (_) => setState(() => restoreFehler = null),
            style: mono(size: 14, color: p.ink, height: 1.6),
            cursorColor: p.accent,
            decoration: InputDecoration.collapsed(
                hintText: t('restoreHint'),
                hintStyle: mono(size: 13, color: p.dim, height: 1.6)),
          ),
        ),
        ),
        const SizedBox(height: 6),
        // Bei grosser Schrift bricht der Zaehler um, statt ueberzulaufen.
        SizedBox(width: double.infinity, child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
          smallBtn(t('paste'), () async {
            final d = await Clipboard.getData(Clipboard.kTextPlain);
            final txt = d?.text?.trim();
            if (txt == null || txt.isEmpty || !mounted) return;
            setState(() { phraseCtl.text = txt; restoreFehler = null; });
          }),
          Text('${woerter.length} / $kRecoveryPhraseWords',
              style: mono(
                  size: 11,
                  weight: FontWeight.w600,
                  color: vollstaendig && unbekannt.isEmpty ? p.accLight : p.dim)),
        ])),
        const SizedBox(height: 14),

        // Die Woerter einzeln, damit sichtbar wird, WELCHES nicht stimmt.
        if (woerter.isNotEmpty)
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (var i = 0; i < woerter.length; i++)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                    color: unbekannt.contains(i) ? p.tint : p.surf,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                        color: unbekannt.contains(i) ? p.accent : p.line)),
                child: Text('${i + 1} ${woerter[i]}',
                    style: mono(
                        size: 11.5,
                        color: unbekannt.contains(i) ? p.tintInk : p.muted)),
              ),
          ]),

        if (restoreFehler != null) ...[
          const SizedBox(height: 14),
          _hinweisKasten(restoreFehler!),
        ],
    ];
  }
}
