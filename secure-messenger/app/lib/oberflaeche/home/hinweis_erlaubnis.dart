// hinweis_erlaubnis.dart — die Erlaubnis fuer Hinweise: fragen, und sagen,
// wenn sie fehlt.
//
// Teil von home.dart (part). Die Felder stehen in _HomeState.
//
// GEFRAGT WIRD, WENN KLAR IST, WOFUER: beim Senden einer Anfrage, beim
// Einladen, beim Annehmen — mit einem Satz davor. Bis 22.12.2026 fragte BitDM
// erst, wenn der erste Kontakt fertig war. Wer eine Anfrage verschickt hatte
// und auf die Zusage wartete, konnte also gar nichts erfahren; und wer einmal
// Nein sagte, hoerte davon nie wieder ein Wort.
part of '../home.dart';

extension _HinweisErlaubnis on _HomeState {
  /// Liest nach, ob BitDM melden darf. Beim Start und bei jedem Zurueckkommen:
  /// geaendert wird es in den Einstellungen des Geraets, nicht hier.
  Future<void> _leseHinweise() async {
    final an = await Benachrichtigungen.instanz.darfMelden();
    if (!mounted || an == _hinweiseAn) return;
    setState(() {
      _hinweiseAn = an;
      if (an != false) _hinweisWegFehlt = false;
    });
  }

  void _merkeHinweisStand(int stand) {
    if (st.gesperrt || !st.hatIdentitaet || st.einstellungen.hinweisStand >= stand) {
      return;
    }
    unawaited(st.setzeEinstellungen(st.einstellungen.copyWith(hinweisStand: stand)));
  }

  /// Fragt EINMAL nach der Erlaubnis. [anlass]: 'Anfrage', 'Einladung',
  /// 'Annahme' oder 'Umzug' (eine Sicherung ist eingespielt) — daraus wird der
  /// Satz, der sagt, wofuer.
  ///
  /// ERST DIE EIGENE FRAGE, DANN DIE VON ANDROID: ein Nein dort gilt nach dem
  /// zweiten Mal fuer immer. Ein Nein hier laesst sich zuruecknehmen.
  Future<void> _frageHinweise(String anlass) async {
    if (!mounted || st.einstellungen.hinweisStand > 0 || _hinweisFrageOffen) return;
    if (await Benachrichtigungen.instanz.darfMelden() != false) return;
    if (!mounted || st.gesperrt) return;

    Future<bool>? antwort;
    _hinweisFrageOffen = true;
    final ja = await zeigeBlatt<bool>(
      context: context,
      backgroundColor: p.surf,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          key: const ValueKey('hinweis-frage'),
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                h2(t('n_meldungen.erlaubnisTitel'), size: 20),
                const SizedBox(height: 10),
                Text(t('n_meldungen.erlaubnis$anlass'),
                    style: mono(size: 12.5, color: p.ink, height: 1.5)),
                const SizedBox(height: 8),
                Text(t('n_meldungen.erlaubnisNeutral'),
                    style: mono(size: 11.5, color: p.muted, height: 1.5)),
                const SizedBox(height: 16),
                KeyedSubtree(
                  key: const ValueKey('hinweis-ja'),
                  child: outlineBtn(t('n_meldungen.erlaubnisJa'), () {
                    // GLEICH HIER und nicht erst nach dem Schliessen: der
                    // Browser fragt nur auf einen Druck hin.
                    antwort = Benachrichtigungen.instanz.frageErlaubnis();
                    Navigator.pop(ctx, true);
                  }, padding: const EdgeInsets.all(11)),
                ),
                const SizedBox(height: 8),
                KeyedSubtree(
                  key: const ValueKey('hinweis-nein'),
                  child: outlineBtn(t('n_meldungen.erlaubnisNein'),
                      () => Navigator.pop(ctx, false),
                      accent: false, padding: const EdgeInsets.all(11)),
                ),
              ]),
        ),
      ),
    );
    _hinweisFrageOffen = false;
    if (antwort != null) await antwort;
    // Weggewischt oder beim Sperren geschlossen: beim naechsten Anlass wieder.
    if (ja == null || !mounted) return;
    _merkeHinweisStand(1);
    await _leseHinweise();
  }

  /// Die Seite des Geraets, auf der sich Hinweise erlauben lassen.
  ///
  /// DER MAC HAT KEINEN [Empfangswecker], aber eine Adresse dafuer. Bis
  /// 25.12.2026 hiess es dort "Die Seite ging nicht auf", und versucht hatte es
  /// niemand. Die Kennung ist die von frueher: neuere Fassungen kennen sie
  /// auch, macOS 12 nur sie.
  Future<bool> _oeffneHinweisSeite() async {
    if (st.empfangswecker case final w?) return w.oeffneHinweisEinstellungen();
    return _amMac &&
        await Webseite.oeffne(Uri.parse(
            'x-apple.systempreferences:com.apple.preference.notifications'));
  }

  /// "Einschalten" auf der Karte und in den Einstellungen.
  Future<void> _schalteHinweiseEin() async {
    final uhr = Stopwatch()..start();
    var ok = await Benachrichtigungen.instanz.frageErlaubnis();
    // HAT ANDROID GERADE GEFRAGT, ist das die Antwort. Danach ungefragt noch
    // die Einstellungen zu oeffnen, uebergeht sie (Nachttest r10). Fragt
    // Android nicht mehr, kommt das Nein sofort.
    if (!ok && uhr.elapsedMilliseconds > 1000) {
      if (mounted) {
        _merkeHinweisStand(1);
        await _leseHinweise();
      }
      return;
    }
    // NACH EINEM NEIN FRAGT ANDROID NICHT MEHR, der Knopf taete dann nichts.
    // Also dorthin, wo es sich noch einschalten laesst. Der Browser hat keine
    // solche Seite, die sich oeffnen liesse — dann sagt es der Text.
    if (!ok) ok = await _oeffneHinweisSeite();
    if (!mounted) return;
    setState(() => _hinweisWegFehlt = !ok);
    _merkeHinweisStand(1);
    await _leseHinweise();
  }

  /// Ob die Liste es sagt: Hinweise sind aus, und es betrifft jemanden.
  bool get _hinweisKarteZeigen =>
      _hinweiseAn == false &&
      st.einstellungen.hinweisStand < 2 &&
      (st.einstellungen.hinweisStand == 1 || st.aktiveKontakte.isNotEmpty);

  /// Der Text mit seinen Knoepfen, fuer Liste und Einstellungen derselbe.
  Widget _hinweiseAus({required bool wegklickbar}) => Column(
          key: ValueKey(wegklickbar ? 'hinweise-aus-karte' : 'hinweise-aus'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _hinweisKasten('${t('n_meldungen.ausTitel')}. ${t('n_meldungen.ausText')}'),
            if (_hinweisWegFehlt) ...[
              const SizedBox(height: 6),
              _hinweisKasten(
                  t(kIsWeb ? 'n_meldungen.ausTextWeb' : 'n_meldungen.ausGehtNicht'),
                  warnend: false),
            ],
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 6, children: [
              outlineBtn(t('n_meldungen.ausKnopf'), _schalteHinweiseEin,
                  padding: const EdgeInsets.all(9)),
              if (wegklickbar)
                outlineBtn(t('n_meldungen.ausWeg'), () => _merkeHinweisStand(2),
                    accent: false, padding: const EdgeInsets.all(9)),
            ]),
          ]);
}
