// kontaktweg.dart — was zwischen "Anfrage gesendet" und dem ersten Haken
// passiert: die eigene offene Anfrage, der Name beim Hinzufuegen, und der
// Hinweis an Nachrichten, deren Bestaetigung fehlt.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState,
// und was beim Sperren vergessen wird, regelt _raeumeOberflaecheAuf dort.
part of '../home.dart';

extension _Kontaktweg on _HomeState {
  // ---- EIGENE OFFENE ANFRAGE ----

  /// "heute", "gestern", "12.12." oder "12.12.2025" — ohne Uhrzeit: bei etwas,
  /// das Tage wartet, sagt sie nichts.
  String _seitWann(DateTime utc) {
    final l = utc.toLocal();
    final h = DateTime.now();
    final tage = DateTime.utc(h.year, h.month, h.day)
        .difference(DateTime.utc(l.year, l.month, l.day))
        .inDays;
    if (tage <= 0) return t('n_kontaktweg.heute');
    if (tage == 1) return t('n_kontaktweg.gestern');
    final tag = '${l.day.toString().padLeft(2, '0')}.'
        '${l.month.toString().padLeft(2, '0')}.';
    return l.year == h.year ? tag : '$tag${l.year}';
  }

  String _wartetSeit(Contact k) => t('n_kontaktweg.wartetSeit')
      .replaceFirst('{wann}', _seitWann(k.addedAt));

  /// Ab so vielen eigenen offenen Anfragen steht statt ihrer nur eine Zeile.
  static const _anfragenZusammen = 3;

  /// Die eigenen offenen Anfragen in der Chatliste.
  ///
  /// UNTER DEN CHATS (seit 22.12.2026). Vorher standen sie darueber: wer viele
  /// Leute einlud, die noch nicht geantwortet hatten, rollte bei jedem Oeffnen
  /// an ihnen vorbei zu denen, mit denen er wirklich schreibt. Zu tun gibt es
  /// hier nichts — anders als bei Anfragen von anderen, die oben bleiben.
  /// GANZ WEG DUERFEN SIE NICHT: wer jemanden hinzufuegte und dann eine leere
  /// Liste sah, nahm an, es habe nicht geklappt. UND EINE FALSCHE ID STEHT NIE
  /// IN DER SAMMELZEILE: da kommt keine Antwort, und das soll man sehen.
  List<Widget> _eigeneAnfragenZeilen() {
    final falsch = st.eigeneAnfragen.where((k) => st.serverKenntNicht(k.id)).toList();
    final alle = st.eigeneAnfragen.where((k) => !st.serverKenntNicht(k.id)).toList();
    final zusammen = alle.length >= _anfragenZusammen;
    return [
      for (final k in falsch) wartendeAnfrage(k),
      if (zusammen) _anfragenSammelzeile(alle.length),
      if (!zusammen || _eigeneAnfragenOffen)
        for (final k in alle) wartendeAnfrage(k),
    ];
  }

  /// "3 offene Anfragen", antippen klappt sie auf und wieder zu.
  Widget _anfragenSammelzeile(int n) {
    final text = t('n_bedienung.offeneAnfragen').replaceFirst('{n}', '$n');
    void um() => setState(() => _eigeneAnfragenOffen = !_eigeneAnfragenOffen);
    if (_eigeneForm) {
      return _appleListenZeile(
          _eigeneAnfragenOffen ? 'chevron.down' : 'chevron.right', text, um,
          key: const ValueKey('eigene-anfragen'));
    }
    return Semantics(
      container: true,
      button: true,
      expanded: _eigeneAnfragenOffen,
      label: '$text, ${t('n_bedienung.offeneAnfragenWas')}',
      onTap: um,
      child: InkWell(
        key: const ValueKey('eigene-anfragen'),
        onTap: um,
        excludeFromSemantics: true,
        child: ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
            child: Row(children: [
              SizedBox(
                width: 40,
                child: RotatedBox(
                  quarterTurns: _eigeneAnfragenOffen ? 1 : 0,
                  child: Text('›', textAlign: TextAlign.center,
                      style: mono(size: 18, color: p.accLight, height: 1)),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(text, style: mono(size: 13, weight: FontWeight.w600, color: p.ink)),
                  const SizedBox(height: 3),
                  Text(t('n_bedienung.offeneAnfragenWas'),
                      style: mono(size: 11.5, color: p.dim, height: 1.4)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  /// Was unter dem Namen steht. Kennt der Server die ID nicht, ist DAS die
  /// Nachricht, nicht das Datum: vertippt sich jemand, wartete er sonst fuer
  /// immer (t06, Fund 3).
  String _wartetWarum(Contact k) => st.serverKenntNicht(k.id)
      ? _unbekanntText
      : st.anfrageWartetAufPlatz(k)
          ? t('n_kontaktweg.nochNichtGesendet')
          : _wartetSeit(k);

  /// Eine Anfrage, die WIR gestellt haben und die noch offen ist.
  ///
  /// KEIN CHAT DAHINTER: es gibt noch keinen Kontakt, und ein Chat, in dem man
  /// nicht schreiben kann, waere verwirrender als gar keiner. Bis 22.12.2026
  /// war sie deshalb gar nicht antippbar — und damit eine Sackgasse: eine
  /// vertippte oder vergessene Anfrage wurde man nie wieder los (T07). Jetzt
  /// oeffnet sie ein kleines Blatt ([_anfrageBlatt]).
  Widget wartendeAnfrage(Contact k) {
    void auf() => unawaited(_anfrageBlatt(k.id));
    if (_eigeneForm) {
      return _appleChatZeile(
        key: ValueKey('eigene-anfrage-${k.id}'),
        id: k.id,
        ansage: '${kontaktTitel(k.id)}, ${_wartetWarum(k)}',
        bild: Opacity(opacity: 0.5, child: _appleBild(k.id, mass(40, 56))),
        titel: kontaktTitel(k.id),
        titelIstId: st.spitznameVon(k.id) == null,
        vorschau: _wartetWarum(k),
        zeit: t('pending'),
        blass: true,
        onTap: auf,
      );
    }
    return Semantics(
      container: true,
      button: true,
      label: '${kontaktTitel(k.id)}, ${_wartetWarum(k)}',
      child: _Bedienbar(
        imFenster: _imFenster,
        onTap: auf,
        bau: (ueber, fokus) => GestureDetector(
          key: ValueKey('eigene-anfrage-${k.id}'),
          onTap: auf,
          child: ExcludeSemantics(
            child: Container(
              color: ueber || fokus ? p.wash : Colors.transparent,
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
              child: Row(children: [
                Opacity(opacity: 0.45, child: Identicon(k.id, 40, avp, 8)),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(kontaktTitel(k.id),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: doto(size: 15, weight: FontWeight.w600, color: p.muted, spacing: 0.8, height: 1.1)),
                    ...kurzIdUnterName(k.id),
                    const SizedBox(height: 3),
                    // DARF UMBRECHEN: abgeschnitten fehlte gerade das Datum,
                    // und um das geht es.
                    Text(_wartetWarum(k),
                        maxLines: 6,
                        overflow: TextOverflow.ellipsis,
                        style: mono(size: 12, color: p.dim)),
                  ]),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: _deko(borderRadius: BorderRadius.circular(4), border: Border.all(color: p.line)),
                  child: Text(gross(t('pending')), style: mono(size: 10, color: p.dim, spacing: 1.2)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  /// Das Blatt hinter der eigenen Anfrage: an wen, seit wann, und was man
  /// jetzt tun kann.
  Future<void> _anfrageBlatt(String id) async {
    // Was nach dem Schliessen passiert. NICHT im Blatt selbst: der
    // Teilen-Dialog und die Meldung "kopiert" laegen sonst dahinter.
    final tun = await zeigeBlatt<Future<void> Function()>(
      context: context,
      backgroundColor: p.surf,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
      builder: (ctx) => SafeArea(
        child: ListenableBuilder(
          listenable: st,
          builder: (_, _) {
            final k = st.kontakte.where((x) => x.id == id).firstOrNull;
            // Der Eintrag ist auf einem anderen Weg verschwunden.
            if (k == null) return const SizedBox(height: 24);
            // Waehrend das Blatt offen ist, kam die Zusage.
            if (k.state != ContactState.outgoingPending) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                child: Text(t('reqAcceptedNote'),
                    style: mono(size: 12.5, color: p.ink, height: 1.5)),
              );
            }
            if (_m3 != null) return _m3AnfrageInhalt(k, (tun) => Navigator.of(ctx).pop(tun));
            return SingleChildScrollView(
              key: const ValueKey('anfrage-blatt'),
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  label6(t('n_kontaktweg.anfrageTitel')),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Identicon(id, 36, avp, 7),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(kontaktTitel(id),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: doto(size: 15, weight: FontWeight.w600, color: p.ink, spacing: 0.8)),
                        const SizedBox(height: 3),
                        // DIE GANZE ADRESSE: hier faellt auf, dass man die
                        // falsche genommen hat.
                        markierbar(adresseFormatiert(id),
                            style: _alsKennung(mono(size: 10.5, color: p.muted, height: 1.45))),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  Text(st.anfrageWartetAufPlatz(k) ? t('n_kontaktweg.nochNichtGesendet') : _wartetSeit(k),
                      style: mono(size: 12.5, color: p.ink, height: 1.5)),
                  const SizedBox(height: 6),
                  if (st.serverKenntNicht(id))
                    Text(_unbekanntText,
                        style: mono(size: 11.5, color: p.ink, height: 1.5))
                  else
                  // Mit "nur in der Naehe" ging sie noch gar nicht hinaus.
                  Text(
                      t(st.einstellungen.nurNahbereich
                          ? 'reqWaitsNote'
                          : st.anfrageWartetAufPlatz(k)
                              ? 'n_kontaktweg.wartetAufPlatz'
                              : 'n_kontaktweg.anfrageHilfe'),
                      style: mono(size: 11.5, color: p.muted, height: 1.5)),
                  const SizedBox(height: 16),
                  outlineBtn(t('n_kontaktweg.nochEinladen'),
                      () => Navigator.of(ctx).pop(freundEinladen),
                      padding: const EdgeInsets.all(12)),
                  const SizedBox(height: 10),
                  outlineBtn(
                      t(st.spitznameVon(id) == null
                          ? 'spitznamen.geben'
                          : 'spitznamen.aendern'),
                      () => _spitznamenDialog(id),
                      accent: false,
                      padding: const EdgeInsets.all(12)),
                  const SizedBox(height: 10),
                  outlineBtn(t('n_kontaktweg.zurueckziehen'),
                      () => Navigator.of(ctx).pop(() => _zieheAnfrageZurueck(id)),
                      accent: false, padding: const EdgeInsets.all(12)),
                ],
              ),
            );
          },
        ),
      ),
    );
    if (tun == null || !mounted) return;
    await tun();
  }

  /// Nimmt eine eigene offene Anfrage zurueck — nach Rueckfrage.
  ///
  /// NUR HIER. Eine Nachricht "zurueckgezogen" kennt keine App bis 2.2.0, und
  /// dem Blatt gegenueber waere sie auch nichts wert: die Karte drueben laesst
  /// sich weiter annehmen. Dann meldet sich der Mensch wie jeder andere mit
  /// einer Anfrage (RealMessengerCore.removeContact, zweite Ausnahme).
  Future<void> _zieheAnfrageZurueck(String id) async {
    final sicher = await showDialog<bool>(
      context: context,
      builder: (ctx) => Rueckfrage(
        backgroundColor: p.surf,
        title: Text(t('n_kontaktweg.zurueckziehenFrage'),
            style: mono(size: 15, weight: FontWeight.w500, color: p.ink)),
        content: SingleChildScrollView(
          child: Text(t('n_kontaktweg.zurueckziehenText'),
              style: mono(size: 12.5, color: p.muted, height: 1.5)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(t('cancel'), style: mono(size: 12.5, color: p.muted)),
          ),
          TextButton(
            key: const ValueKey('anfrage-zurueckziehen-ja'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(t('n_kontaktweg.zurueckziehenJa'),
                style: mono(size: 12.5, weight: FontWeight.w500, color: p.accLight)),
          ),
        ],
      ),
    );
    if (sicher != true || !mounted) return;
    // IN DER ZWISCHENZEIT ANGENOMMEN? Dann ist es ein Kontakt mit
    // Unterhaltung, und den entfernt nur der eigene Weg mit eigener Rueckfrage.
    if (!st.eigeneAnfragen.any((k) => k.id == id)) return;
    try {
      await st.entferneKontakt(id);
    } on MessengerException {
      // Gibt es nicht mehr: genau das war gewollt.
    }
  }

  // ---- NAME BEIM HINZUFUEGEN ----

  Widget _namensKasten(Widget feld) => _m3 != null
      ? Padding(padding: const EdgeInsets.only(top: 12), child: _m3Feldkasten(feld))
      : Container(
          margin: const EdgeInsets.only(top: 10),
          decoration: _deko(
              color: p.surf2,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: p.line)),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          child: feld);

  /// "Name (freiwillig, siehst nur du)" unter dem Feld fuer die ID.
  ///
  /// ERST, WENN EINE ID DASTEHT. Vorher gibt es niemanden, der einen Namen
  /// braeuchte, und das Formular bleibt bei dem einen Feld, auf das es
  /// ankommt. Horcht am Feld selbst: Tippen baut Home nicht neu.
  ///
  /// EINE ZEILE, die Erklaerung steht als Hinweis im Feld: mit Ueberschrift
  /// und Fussnote rutschte "Anfrage senden" auf einem kleinen Telefon hinter
  /// die Tastatur.
  Widget namensFeld() => ValueListenableBuilder<TextEditingValue>(
        valueListenable: addCtl,
        builder: (_, wert, _) => wert.text.trim().isEmpty
            ? const SizedBox.shrink()
            : _mitStrgEingabe(
                sendReq,
                _namensKasten(
                  Semantics(
                    label: t('n_kontaktweg.nameFeld'),
                    child: TextField(
                      autofillHints: ausfuellen,
                      key: const ValueKey('neuer-name'),
                      controller: nameCtl,
                      maxLines: 1,
                      maxLength: Spitzname.maxLaenge,
                      onSubmitted: _amRechner ? (_) => unawaited(sendReq()) : null,
                      // Wie im Namensdialog: die Tastatur lernt ihn nicht.
                      enableIMEPersonalizedLearning: false,
                      textCapitalization: TextCapitalization.words,
                      style: mono(size: 13, color: p.ink),
                      cursorColor: p.accent,
                      decoration: InputDecoration.collapsed(
                              hintText: t('n_kontaktweg.nameFeld'),
                              hintStyle: mono(size: 13, color: p.dim))
                          .copyWith(counterText: '', hintMaxLines: _m3 != null && _grosseSchrift ? 2 : null),
                    ),
                  ),
                ),
              ),
      );

  /// "Name geben" an der Anfrage eines anderen (chatliste.dart, pendingCard).
  ///
  /// SCHON VOR DEM ANNEHMEN, und freiwillig: jetzt weiss man noch, wer das
  /// ist. Der Name bleibt beim Annehmen stehen und geht mit dem Ablehnen.
  /// Masse wie die Knoepfe daneben, damit die Karte nicht hoeher wird.
  Widget anfrageNameKnopf(String id) {
    void auf() => unawaited(_spitznamenDialog(id));
    final text = t(st.spitznameVon(id) == null
        ? 'spitznamen.geben'
        : 'spitznamen.aendern');
    return _knopfAnsage(
        text,
        true,
        _Bedienbar(
          imFenster: _imFenster,
          onTap: auf,
          bau: (ueber, fokus) => _tippflaeche(
            key: ValueKey('anfrage-name-$id'),
            onTap: auf,
            child: ExcludeSemantics(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: _deko(
                    color: fokus ? p.wash : null,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                        color: ueber || fokus ? p.accHover : p.line)),
                child: Text(gross(text),
                    style: mono(size: 11, color: p.muted, spacing: 1.2)),
              ),
            ),
          ),
        ));
  }

  // ---- NICHT BESTAETIGT ----

  /// Welche Nachrichten dieser Unterhaltung den Hinweis tragen
  /// ([zustellhinweise]). Leer fuer Gruppen und Notizen.
  Map<String, Zustellhinweis> _zustellhinweiseIn(String cid, List<Message> list) =>
      Gruppe.istGruppenId(cid) || st.istNotizen(cid)
          ? const {}
          : zustellhinweise(list, DateTime.now().toUtc());

  Widget _zustellhinweisZeile(String id, Zustellhinweis h) => Align(
        alignment: Alignment.centerRight,
        child: Padding(
          key: ValueKey('zustellhinweis-$id'),
          padding: const EdgeInsets.only(left: 40, bottom: 10),
          child: Text(
              t(switch (h) {
                Zustellhinweis.nochNicht => 'n_kontaktweg.nochNicht',
                Zustellhinweis.uebersprungen => 'n_kontaktweg.uebersprungen',
              }),
              textAlign: TextAlign.right,
              style: mono(size: 10.5, color: p.muted, height: 1.45)),
        ),
      );
}
