// anhang_mehr.dart — was rund um Anhaenge dazukam (Nachtlauf vom 22.12.2026):
// Meldungen, die sagen, woran es lag; Karten fuer das, was noch nicht hinaus
// ist; speichern und teilen; und die Bitte, einen abgelaufenen Anhang noch
// einmal zu schicken.
//
// Teil von home.dart (part). Der Zustand (Felder) steht in _HomeState bzw. in
// AppState, und was beim Sperren vergessen wird, regeln
// _raeumeOberflaecheAuf und AppState._vergissAngezeigtes.
part of '../home.dart';

/// "1:07" — Minuten und Sekunden, wie sie neben einem Ton stehen.
String dauerText(Duration d) =>
    '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

/// Ein Dateiname fuer eine Meldung: lange Namen in der Mitte gekuerzt, damit
/// die Endung stehen bleibt.
String kurzerName(String name, {int hoechstens = 32}) {
  final z = name.runes.toList();
  if (z.length <= hoechstens) return name;
  final hinten = hoechstens ~/ 3;
  final vorne = hoechstens - hinten - 1;
  return '${String.fromCharCodes(z.take(vorne))}…'
      '${String.fromCharCodes(z.skip(z.length - hinten))}';
}

extension _AnhangMehr on _HomeState {
  /// Der Satz zu einem Fehler rund um Anhaenge, oder null, wenn [f] keiner
  /// von hier ist (dann weiss [chatFehlerText] weiter).
  String? anhangFehlerText(String f) {
    return switch (f) {
      'anhangTeils' => _nichtGesendetText(),
      'anhangLeer' => t('n_anhang.leer'),
      'anhangDatei' => t('n_anhang.dateiFehler'),
      'speicherVoll' => t('n_browser.speicherVollNicht'),
      'anhangKeinPlatz' => t('n_anhang.keinPlatz'),
      'anhangKlemmt' => t('n_webtabs.anhangKlemmt'),
      'speichernFehler' => t('n_anhang.speichernFehler'),
      'teilenFehler' => t('n_anhang.teilenFehler'),
      'teilenNochmal' => t('n_webtabs.teilenNochmal'),
      'sprachFehler' => t('n_anhang.sprachFehler'),
      _ => null,
    };
  }

  /// Der Zusatz "Noch nicht gesendet: 3 von 5 Fotos." oder leer.
  ///
  /// Fuer einen Fehler, der mitten in einem Stapel ALLE traf (Leitung weg).
  /// Sonst stand nur "das ging nicht durch" da, und wie weit es gekommen war,
  /// musste man an den Blasen abzaehlen.
  String stapelRestText(String f) {
    if (f == 'anhangTeils' || !AppState.istAnhangFehler(f) || st.nichtGesendet.isEmpty) {
      return '';
    }
    return ' ${t('n_anhang.rest').replaceFirst('{n}', '${st.nichtGesendet.length}').replaceFirst('{m}', '${st.stapelGroesse}')}';
  }

  /// "Nicht gesendet: a.jpg (leer), b.jpg (zu gross). Der Rest ist raus."
  String _nichtGesendetText() {
    final alle = st.nichtGesendet;
    // Hoechstens fuenf Namen: dreissig fuellten den halben Bildschirm.
    const zeigen = 5;
    final teile = [
      for (final n in alle.take(zeigen))
        '${kurzerName(n.name)} (${switch (n.grund) {
          'anhangLeer' => t('n_anhang.grundLeer'),
          'anhangDatei' => t('n_anhang.grundDatei'),
          _ => t('n_anhang.grundZuGross'),
        }})',
      if (alle.length > zeigen)
        t('n_anhang.undWeitere').replaceFirst('{n}', '${alle.length - zeigen}'),
    ];
    return t(alle.length < st.stapelGroesse ? 'n_anhang.teils' : 'n_anhang.keins')
        .replaceFirst('{liste}', teile.join(', '));
  }

  /// Was in dieser Unterhaltung noch nicht hinaus ist — je eine Karte ueber
  /// der Schreibzeile. Siehe [AppState.offeneVersande].
  Widget offeneVersandKarten(String cid) {
    final offen = [
      for (final v in st.offeneVersande)
        if (v.chatId == cid) v
    ];
    if (offen.isEmpty) return const SizedBox.shrink();
    final sicht = MediaQuery.of(context);
    // HOECHSTENS EIN DRITTEL DER FREIEN HOEHE, dann wird gerollt: mehrere
    // Karten bei offener Tastatur und grosser Schrift schoeben sonst die
    // Schreibzeile aus dem Bild.
    return ConstrainedBox(
      constraints: BoxConstraints(
          maxHeight: (sicht.size.height - sicht.viewInsets.bottom) / 3),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final v in offen) _offeneKarte(v),
        ]),
      ),
    );
  }

  Widget _offeneKarte(OffenerVersand v) {
    final was = v.istAufnahme
        ? t('n_anhang.aufnahmeOffen').replaceFirst('{dauer}', dauerText(v.dauer!))
        : v.dateien.length == 1
            ? t('n_anhang.dateiOffen')
                .replaceFirst('{name}', kurzerName(v.dateien.single.name))
            : t('n_anhang.fotosOffen').replaceFirst('{n}', '${v.dateien.length}');
    final text = v.unterschrift.trim();
    return Container(
      key: ObjectKey(v),
      width: double.infinity,
      margin: _leistenRand(),
      padding: const EdgeInsets.all(11),
      decoration: _leistenDeko(
          color: p.surf2,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: p.line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text(was, style: mono(size: 12, color: p.ink, height: 1.4))),
          if (v.einmal) ...[const SizedBox(width: 8), marke(t('onceTag'))],
        ]),
        if (text.isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: mono(size: 11, color: p.muted, height: 1.4)),
        ],
        const SizedBox(height: 3),
        Text(
            v.wartet
                ? t('n_anhang.wartet')
                : v.istAufnahme
                    ? t('n_anhang.aufnahmeHinweis')
                    : t('n_anhang.dateiHinweis'),
            style: mono(size: 10.5, color: p.dim, height: 1.45)),
        const SizedBox(height: 8),
        _offeneKnoepfe(v),
      ]),
    );
  }

  Widget _offeneKnoepfe(OffenerVersand v) {
    void sende() {
      _zeigeVersand();
      unawaited(st.versende(v));
    }

    void verwirf() => unawaited(st.verwirfVersand(v));
    if (_apple != null) {
      final weg = _appleKapsel(t('n_anhang.offenVerwerfen'), verwirf, breit: true, klein: true);
      return v.wartet
          ? weg
          : _knopfPaar(
              _appleKapsel(t('n_anhang.offenSenden'), sende, haupt: true, breit: true, klein: true),
              weg);
    }
    return Row(children: [
      // Wartet sie nur auf eine andere, geht sie von selbst.
      if (!v.wartet) ...[
        Expanded(
          child: outlineBtn(t('n_anhang.offenSenden'), sende, padding: const EdgeInsets.all(8)),
        ),
        const SizedBox(width: 8),
      ],
      Expanded(
        child: outlineBtn(t('n_anhang.offenVerwerfen'), verwirf,
            accent: false, padding: const EdgeInsets.all(8)),
      ),
    ]);
  }

  /// Gleich geht etwas hinaus: die Karte "Wird geschickt" soll zu sehen sein.
  ///
  /// Sie haengt ganz unten im Verlauf und zaehlt dort nicht als Nachricht. Wer
  /// weiter oben las und ein Foto schickte, sah deshalb nichts, bis es oben
  /// war. Danach haelt die Liste das Ende von selbst.
  void _zeigeVersand() {
    if (mounted) setState(() => _ansEndeNr++);
  }

  // ═══════════════════════════════════════════════ Speichern und teilen

  /// Der Anhang zu [m], wenn er sich speichern laesst: er ist hier und keine
  /// Einmal-Ansicht.
  AnhangEintrag? speicherbarerAnhang(String cid, Message m) {
    if (m.widerrufen) return null;
    final a = st.anhangZu(cid, m.id);
    return a != null && !a.einmal && a.zustand == AnhangZustand.da && a.pfad != null
        ? a
        : null;
  }

  /// "Speichern …": was das bedeutet, und wohin es gehen soll.
  ///
  /// DER SATZ STEHT DAVOR, nicht danach: eine gespeicherte Kopie liegt
  /// unverschluesselt in der Galerie, im Download-Ordner oder in einer
  /// fremden App, und BitDM kann sie nicht mehr zuruecknehmen.
  ///
  /// [imVollbild]: die Unterhaltung ist verdeckt, eine Fehlermeldung dort
  /// saehe niemand. Dann kommt sie als Hinweis am unteren Rand.
  Future<void> anhangWeitergeben(AnhangEintrag a, {bool imVollbild = false}) async {
    final was = await zeigeBlatt<String>(
      context: context,
      backgroundColor: p.surf,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
      builder: (ctx) {
        Widget eintrag(String schluessel, String text) => Semantics(
              button: true,
              child: InkWell(
                key: ValueKey('anhang-$schluessel'),
                onTap: () => Navigator.pop(ctx, schluessel),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
                  child: Text(text, style: mono(size: 13.5, color: p.ink)),
                ),
              ),
            );
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(sprachName.hasMatch(a.name) ? t('voice') : kurzerName(a.name),
                        style: mono(size: 12.5, weight: FontWeight.w600, color: p.ink)),
                    const SizedBox(height: 5),
                    Text(t('n_anhang.kopieHinweis'),
                        style: mono(size: 11, color: p.muted, height: 1.5)),
                  ]),
                ),
                Container(height: 1, color: p.lineSoft),
                eintrag('speichern', t('n_anhang.speichernUnter')),
                if (st.dateien.teilenGeht) eintrag('teilen', t('n_anhang.teilen')),
                eintrag('abbrechen', t('cancel')),
                const SizedBox(height: 6),
              ],
            ),
          ),
        );
      },
    );
    switch (was) {
      case 'speichern':
        final wo = await st.anhangSpeichern(a);
        if (wo != null) {
          _hinweisLang(t('n_anhang.gespeichert').replaceFirst('{wo}', wo));
          return;
        }
      case 'teilen':
        if (await st.anhangTeilen(a) == false) st.setzeFehler('teilenFehler');
      default:
        return;
    }
    if (!imVollbild || !mounted) return;
    final f = chatFehlerText();
    if (f != null) _hinweisLang(f);
  }

  /// Wie [_hinweis], aber lang genug fuer einen Pfad.
  void _hinweisLang(String text) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
          SnackBar(content: Text(text), duration: const Duration(seconds: 6)));
  }

  // ═══════════════════════════════════════════════ Von selbst holen

  /// "Fotos von selbst holen: Nie / Nur WLAN / Immer" in den Einstellungen.
  Widget bilderHolenKarte() => settingCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          settingHead(t('n_anhang.holenTitel'), t('n_anhang.holenHinweis')),
          const SizedBox(height: 8),
          segmented(
            // OB ES EIN WLAN IST, SAGT DER BROWSER NICHT. "Nur WLAN" hiesse dort
            // nie, also steht es auch so da.
            ['nie', if (!imBrowser) 'wlan', 'immer'],
            [
              t('n_anhang.holenNie'),
              if (!imBrowser) t('n_anhang.holenWlan'),
              t('n_anhang.holenImmer'),
            ],
            imBrowser && st.einstellungen.bilderHolen == 'wlan'
                ? 'nie'
                : st.einstellungen.bilderHolen,
            (v) async {
              await st.setzeEinstellungen(st.einstellungen.copyWith(bilderHolen: v));
              // Bei zwei Spalten steht die Unterhaltung daneben offen.
              unawaited(st.holeVonSelbst());
            },
          ),
        ]),
      );

  // ═══════════════════════════════════════════════ Abgelaufen

  /// Was dasteht, wenn es einen Anhang nicht mehr gibt — und ein Weg weiter.
  ///
  /// Vorher war hier Schluss: "Nicht mehr da". Holen kann BitDM ihn nicht
  /// mehr, aber der Absender hat ihn meistens noch.
  Widget anhangWegBlock(String cid, Message m, {double breite = 200}) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(t('attachGone'), style: mono(size: 10.5, color: p.muted)),
          const SizedBox(height: 3),
          SizedBox(
            width: breite,
            child: Text(t(m.isMine ? 'n_anhang.eigenerWeg' : 'attachGoneWhy'),
                style: mono(size: 9.5, color: p.dim, height: 1.45)),
          ),
          if (!m.isMine && _kannSchreiben(cid)) ...[
            const SizedBox(height: 5),
            anhangKnopf(t('n_anhang.anfordern'), () => _fordereAn(m)),
          ],
        ],
      );

  /// Legt eine Bitte in die Schreibzeile, als Antwort auf den abgelaufenen
  /// Anhang. NICHT VON SELBST SENDEN: was in seinem Namen hinausgeht, soll
  /// der Nutzer vorher gelesen haben.
  void _fordereAn(Message m) {
    _antworteAuf(m);
    if (draftCtl.text.trim().isEmpty) {
      final text = t('n_anhang.anforderText');
      draftCtl.value = TextEditingValue(
          text: text, selection: TextSelection.collapsed(offset: text.length));
    }
  }
}

/// Die Seite unter einem bildschirmfuellenden Bild: Esc schliesst sie (am PC
/// gab es nur den Pfeil oben links), und mit [zuBeimVerlassen] schliesst sie
/// sich, sobald BitDM verdeckt ist.
class _BildSeite extends StatefulWidget {
  const _BildSeite({required this.zuBeimVerlassen, required this.child});

  /// Fuer die Einmal-Ansicht: sie blieb sonst offen liegen, waehrend BitDM im
  /// Hintergrund war, und stand beim Zurueckkommen wieder da.
  final bool zuBeimVerlassen;
  final Widget child;

  @override
  State<_BildSeite> createState() => _BildSeiteState();
}

class _BildSeiteState extends State<_BildSeite> {
  late final AppLifecycleListener _horcher;

  /// Sofort nichts mehr zeigen. Solange BitDM verdeckt ist, wird nichts
  /// gezeichnet; die Seite ginge erst nach dem Zurueckkommen zu, und das Bild
  /// waere dabei noch einmal zu sehen.
  bool _leer = false;

  @override
  void initState() {
    super.initState();
    _horcher = AppLifecycleListener(onHide: () {
      if (!widget.zuBeimVerlassen) return;
      setState(() => _leer = true);
      _zu();
    });
  }

  void _zu() {
    // Nur DIESE Seite, nicht was darueber liegt.
    if (ModalRoute.of(context)?.isCurrent ?? false) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _horcher.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
        bindings: {const SingleActivator(LogicalKeyboardKey.escape): _zu},
        child: Focus(
            autofocus: true,
            child: _leer ? const ColoredBox(color: Colors.black) : widget.child),
      );
}
