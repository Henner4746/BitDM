// hilfe.dart — Hilfeseite in den Einstellungen, Tastenkuerzel-Uebersicht.
//
// Teil von home.dart (part). Die Texte stehen in lib/texte/hilfe.dart; dort
// steht auch, woraus jede Antwort nachgelesen ist.
part of '../home.dart';

/// Eine Frage, die sich auf- und zuklappen laesst.
///
/// EIN EIGENES WIDGET UND KEIN Feld in _HomeState: das Geruest baut bei jeder
/// Regung des AppState neu, und eine Antwort, die dabei wieder zuklappt, waere
/// beim Lesen im Weg. Der Zustand haengt hier, am Schluessel der Frage.
class _Aufklapp extends StatefulWidget {
  const _Aufklapp({super.key, this.offen = false, required this.bau});

  /// Steht die Antwort schon da, wenn die Frage zum ersten Mal erscheint?
  final bool offen;

  /// Baut die Karte; [offen] sagt, ob die Antwort zu sehen ist.
  final Widget Function(bool offen, VoidCallback umschalten) bau;

  @override
  State<_Aufklapp> createState() => _AufklappState();
}

class _AufklappState extends State<_Aufklapp> {
  late bool _offen = widget.offen;

  @override
  Widget build(BuildContext context) =>
      widget.bau(_offen, () => setState(() => _offen = !_offen));
}

extension _Hilfe on _HomeState {
  /// Die Antwort auf die Frage [name].
  ///
  /// AM PC STEHT BEIM EMPFANG DER SATZ FUER DEN PC VORN. In texte/hilfe.dart
  /// ist er der letzte Absatz, nach zweien ueber Android und die Akku-
  /// Einstellungen, die es dort nicht gibt.
  ///
  /// AM MAC KOMMT BEI DEN GRENZEN EINE DAZU: das fremde Programm traegt den Namen einer
  /// geoeffneten Datei selbst unter "Benutzte Objekte" ein (nachgesehen mit dem QuickTime
  /// Player, 24.12.2026), und dort bleibt er, auch wenn in BitDM alles geloescht ist.
  String _hilfeAntwort(String name) {
    final text = t('hilfe.$name.antwort');
    if (name == 'grenzen' && _amMac) return text + t('n_apple.geoeffnet');
    if (name == 'hintergrund' && st.webPushAngeboten) {
      return '$text\n\n${t('n_webtabs.pushHilfe')}';
    }
    if (name != 'hintergrund' || imBrowser || !_amRechner) return text;
    final teile = text.split('\n\n');
    return [teile.last, ...teile.take(teile.length - 1)].join('\n\n');
  }

  /// Eine Frage mit ihrer Antwort. [name] ist der Teil des Schluessels
  /// zwischen "hilfe." und ".frage" bzw. ".antwort".
  Widget _hilfeFrage(String name, {String? offen}) => _Aufklapp(
        key: ValueKey('hilfe-$name'),
        offen: (offen ?? _hilfeOffen) == name,
        bau: (offen, umschalten) => _m3 != null
            ? _m3HilfeFrage(name, offen, umschalten)
            : Padding(
          padding: EdgeInsets.only(bottom: _apple == null ? 3 : 0),
          child: settingCard(
            onTap: umschalten,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text(t('hilfe.$name.frage'),
                      style: _zeilenTitel),
                ),
                const SizedBox(width: 8),
                // Das Zeichen sagt nur "auf/zu"; vorgelesen wird es nicht.
                // Offen steht derselbe Winkel gedreht da: "⌄" fehlt den
                // Ersatzschriften (test/oberflaeche/schriftzeichen_test.dart).
                ExcludeSemantics(
                  child: RotatedBox(quarterTurns: offen ? 1 : 0, child: _pfeil),
                ),
              ]),
              if (offen) ...[
                const SizedBox(height: 8),
                Text(_hilfeAntwort(name),
                    key: ValueKey('hilfe-$name-antwort'),
                    style: mono(size: 11.5, color: p.muted, height: 1.6)),
              ],
            ]),
          ),
        ),
      );

  /// Auf und zu. Beim Aufgehen steht die Schreibmarke gleich im Feld.
  void _hilfeSucheUm() {
    setState(() {
      _hilfeSucht = !_hilfeSucht;
      hilfeSuchCtl.clear();
    });
    if (!_hilfeSucht) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _hilfeSucht) _hilfeSuchFokus.requestFocus();
    });
  }

  /// DIE LUPE, UND SONST NICHTS (die Suche soll niemanden anschreien, aber
  /// wer sie sucht, findet sie). Kein Rahmen, kein Hinweis, kein Feld, bis jemand tippt.
  Widget get _hilfeLupe {
    // In "Material" steht sie im Kopf der Seite ([_M3Rahmen._m3Mehr]).
    if (_m3 != null) return const SizedBox.shrink();
    const zeichen = 'magnifyingglass';
    final name = t('hilfe.suche');
    return KeyedSubtree(
      key: const ValueKey('hilfe-lupe'),
      child: _retro != null
          ? RetroBildknopf(zeichen, name, _hilfeSucheUm, groesse: _retroLeistenknopf, kasten: _retroLeistenhoehe)
          : _apple != null
          ? _appleZeichenKnopf(zeichen, name, _hilfeSucheUm)
          : _knopfAnsage(name, true, _Bedienbar(
              imFenster: _imFenster,
              onTap: _hilfeSucheUm,
              bau: (ueber, fokus) => Masse.trefferflaeche(
                onTap: _hilfeSucheUm,
                child: ExcludeSemantics(
                  child: SizedBox.square(
                    dimension: 30,
                    child: Center(
                        child: Zeichen(zeichen,
                            groesse: 15,
                            gewicht: Gewicht.mittel,
                            farbe: ueber || fokus ? p.accHover : p.muted)),
                  ),
                ),
              ),
            )),
    );
  }

  List<Widget> _hilfeTreffer(String frage) {
    if (_stattTreffer(frage) case final statt?) return statt;
    final treffer = hilfeSuche(frage, lang, dazu: [if (_glasEigen) 'glas']);
    return [
      if (treffer.isEmpty)
        _ausserhalb(Padding(
          key: const ValueKey('hilfe-nichts'),
          padding: const EdgeInsets.symmetric(vertical: 22),
          child: Text(_ei(frage) ?? t('hilfe.nichts'), style: mono(size: 12, color: p.muted, height: 1.5)),
        )),
      for (final n in treffer) _hilfeFrage(n),
    ];
  }

  Widget hilfeScreen() {
    final frage = hilfeSuchCtl.text.trim();
    // AUS DER SUCHE DER EINSTELLUNGEN UND UEBER "MEHR DAZU": die gesuchte Antwort steht ganz oben
    // und offen da. Zu ihr hinzurollen schob den Weg zurueck aus dem Bild.
    final gesucht = _hilfeOffen;
    return SingleChildScrollView(
      padding: _seitenRand(const EdgeInsets.fromLTRB(22, 17, 22, 22)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: _gruppiert([
        _ausserhalb(Row(children: [
          iconBtn('‹', _gehZurueck),
          if (_apple == null) const SizedBox(width: 11),
          Expanded(child: h2(t('hilfe.titel'), size: 20)),
          // In "Retro" steht sie in der Titelleiste (retro_rahmen.dart).
          if (!_hilfeSucht && _retro == null) _hilfeLupe,
        ])),
        const SizedBox(height: 14),
        if (_hilfeSucht) ...[
          _ausserhalb(_suchfeldMit(hilfeSuchCtl, t('hilfe.suche'), 'hilfe-suche',
              fokusKnoten: _hilfeSuchFokus, zu: _hilfeSucheUm)),
          const SizedBox(height: 14),
        ],
        if (_hilfeSucht && frage.isNotEmpty) ..._hilfeTreffer(frage) else ...[
        if (gesucht != null) ...[_hilfeFrage(gesucht), const SizedBox(height: 18)],
        label6(t('hilfe.fragenKopf')),
        for (final n in hilfeFragen) if (n != gesucht) _hilfeFrage(n),
        // Nur, wo es das Thema "Glas" gibt (texte/n_glas.dart).
        if (_glasEigen && gesucht != 'glas') _hilfeFrage('glas'),
        const SizedBox(height: 18),
        label6(t('hilfe.versteckKopf')),
        for (final n in hilfeVersteckt) if (n != gesucht) _hilfeFrage(n),
        // NUR WO ES EINE TASTATUR GIBT: dieselbe Weiche wie die Tasten selbst
        // (_mitTasten). Auf dem Telefon waere der Eintrag eine Antwort auf eine
        // Frage, die dort niemand hat.
        if (_imFenster) ...[
          const SizedBox(height: 18),
          label6(t('hilfe.pcKopf')),
          KeyedSubtree(
            key: const ValueKey('hilfe-kuerzel'),
            child: settingCard(
              onTap: _zeigeKuerzel,
              child: Row(children: [
                Expanded(
                  child: Text(t('hilfe.kuerzel.frage'),
                      style: _zeilenTitel),
                ),
                const SizedBox(width: 8),
                _weiterPfeil,
              ]),
            ),
          ),
        ],
        ],
      ])),
    );
  }

  /// Eine Mac-Tastatur, auch vor dem Browser: dort steht "Befehl" und nicht "Strg".
  bool get _macTasten => defaultTargetPlatform == TargetPlatform.macOS;

  /// Taste und Wirkung jeder Zeile, als Textschluessel.
  List<(String, String)> _kuerzelZeilen() => [
        for (var i = 1; i <= hilfeKuerzelAnzahl; i++)
          (
            switch (i) {
              // Strg + N gehoert im Browser dem Browser.
              8 when imBrowser => _macTasten ? 'n_dialoge.mac.k8Web' : 'n_dialoge.k8.tasteWeb',
              4 || 7 || 8 || 9 when _macTasten => 'n_dialoge.mac.k$i',
              _ => 'hilfe.k$i.taste',
            },
            'hilfe.k$i.was',
          ),
        if (_amMac) ('n_dialoge.mac.k11', 'n_dialoge.mac.k11Was'),
      ];

  /// Die Uebersicht der Tastenkuerzel — ueber F1 oder ? und ueber die Hilfe.
  ///
  /// Als Fenster ueber dem Bildschirm und nicht als eigener Bildschirm: wer F1
  /// drueckt, steckt mitten in etwas (einer Anfrage, einer Nachricht) und soll
  /// danach genau dort weitermachen. Escape schliesst es, wie jedes Fenster.
  Future<void> _zeigeKuerzel() => showDialog<void>(
        context: context,
        builder: (ctx) => Rueckfrage(
          key: const ValueKey('kuerzel-uebersicht'),
          title: Text(t(_macTasten ? 'n_dialoge.mac.titel' : 'hilfe.kuerzel.titel')),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (final (taste, was) in _kuerzelZeilen())
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 140,
                            child: Text(t(taste),
                                style: mono(
                                    size: 12,
                                    weight: FontWeight.w600,
                                    color: p.accLight)),
                          ),
                          Expanded(
                            child: Text(t(was),
                                style: mono(
                                    size: 11.5, color: p.muted, height: 1.5)),
                          ),
                        ]),
                  ),
              ]),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: Text(t('close'))),
          ],
        ),
      );
}
