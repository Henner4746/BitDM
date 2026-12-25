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
  const _Aufklapp({super.key, required this.bau});

  /// Baut die Karte; [offen] sagt, ob die Antwort zu sehen ist.
  final Widget Function(bool offen, VoidCallback umschalten) bau;

  @override
  State<_Aufklapp> createState() => _AufklappState();
}

class _AufklappState extends State<_Aufklapp> {
  bool _offen = false;

  @override
  Widget build(BuildContext context) =>
      widget.bau(_offen, () => setState(() => _offen = !_offen));
}

extension _Hilfe on _HomeState {
  /// Die Zeile in den Einstellungen, die zur Hilfe fuehrt.
  Widget hilfeZeile() => KeyedSubtree(
        key: const ValueKey('hilfe-zeile'),
        child: settingCard(
          onTap: () => go('hilfe'),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t('hilfe.zeile'), style: _zeilenTitel),
                Text(t(textAufTelefon ? 'n_rest.hilfeAmHandy' : 'hilfe.zeileSub'), style: mono(size: 11, color: p.dim)),
              ]),
            ),
            _weiterPfeil,
          ]),
        ),
      );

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
  Widget _hilfeFrage(String name) => _Aufklapp(
        key: ValueKey('hilfe-$name'),
        bau: (offen, umschalten) => Padding(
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

  Widget hilfeScreen() {
    return SingleChildScrollView(
      padding: _seitenRand(const EdgeInsets.fromLTRB(22, 17, 22, 22)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: _gruppiert([
        _ausserhalb(Row(children: [
          iconBtn('‹', () => go('set')),
          if (_apple == null) const SizedBox(width: 11),
          Expanded(child: h2(t('hilfe.titel'), size: 20)),
        ])),
        const SizedBox(height: 14),
        label6(t('hilfe.fragenKopf')),
        for (final n in hilfeFragen) _hilfeFrage(n),
        // Nur, wo es das Thema "Glas" gibt (texte/n_glas.dart).
        if (_glasEigen) _hilfeFrage('glas'),
        const SizedBox(height: 18),
        label6(t('hilfe.versteckKopf')),
        for (final n in hilfeVersteckt) _hilfeFrage(n),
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
      ])),
    );
  }

  /// Die Uebersicht der Tastenkuerzel — ueber F1 oder ? und ueber die Hilfe.
  ///
  /// Als Fenster ueber dem Bildschirm und nicht als eigener Bildschirm: wer F1
  /// drueckt, steckt mitten in etwas (einer Anfrage, einer Nachricht) und soll
  /// danach genau dort weitermachen. Escape schliesst es, wie jedes Fenster.
  Future<void> _zeigeKuerzel() => showDialog<void>(
        context: context,
        builder: (ctx) => Rueckfrage(
          key: const ValueKey('kuerzel-uebersicht'),
          title: Text(t('hilfe.kuerzel.titel')),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (var i = 1; i <= hilfeKuerzelAnzahl; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 140,
                            child: Text(
                                // Strg + N gehoert im Browser dem Browser.
                                t(i == 8 && kIsWeb
                                    ? 'n_dialoge.k8.tasteWeb'
                                    : 'hilfe.k$i.taste'),
                                style: mono(
                                    size: 12,
                                    weight: FontWeight.w600,
                                    color: p.accLight)),
                          ),
                          Expanded(
                            child: Text(t('hilfe.k$i.was'),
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
