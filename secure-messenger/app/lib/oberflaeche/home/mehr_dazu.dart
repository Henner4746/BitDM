// mehr_dazu.dart — der Weg von einer Seite oder einem Fenster zur passenden Antwort der Hilfe.
//
// Teil von home.dart (part). Die Seiten sagen, was man tun kann;
// warum und wie genau, steht hinter diesem Zeichen.
//
// HOECHSTENS EINES JE SEITE ODER FENSTER. NIE AM SPERRBILDSCHIRM: dort soll nichts stehen, was
// erklaert, was BitDM bei welchem Wort tut.
part of '../home.dart';

/// Zu welcher Antwort das Fragezeichen einer Seite der Einstellungen fuehrt.
const Map<String, String> mehrDazuSeiten = {
  'konto': 'woerter',
  'sperre': 'schloss',
  'privat': 'privat',
  'sicherung': 'sicherung',
  'notfall': 'notfall',
  'meldungen': 'hintergrund',
  'chats': 'dateien',
  'verbindung': 'verbindung',
  'ueber': 'updates',
};

extension _MehrDazu on _HomeState {
  String _mehrDazuName(String name) => '${t('hilfe.mehr')}: ${t('hilfe.$name.frage')}';

  /// Oeffnet die Hilfe bei [name], aufgeklappt. Zurueck fuehrt hierher.
  void _zeigeHilfe(String name) {
    final von = screen;
    _hilfeOffen = name;
    go('hilfe');
    _einstVon = von;
  }

  /// Das kleine Fragezeichen rechts im Kopf einer Seite.
  ///
  /// GEZEICHNET UND NICHT AUS DER ZEICHENSCHRIFT: die hat keins, und so sieht es in jedem Thema
  /// gleich aus.
  ///
  /// IN "MATERIAL" steht es im Kopf der Seite ([_M3Rahmen._m3Mehr]), hier dann nicht noch einmal.
  Widget _mehrDazu(String name) => _retro != null
      ? (_schirmDarin != null && _RetroRahmen._retroMehrName(_schirmDarin) == name
          ? const SizedBox.shrink()
          : _retroMehrKnopf(name))
      : _m3 != null
      ? (_m3ImInneren && _M3Rahmen._m3MehrName(screen) == name
          ? const SizedBox.shrink()
          : _m3MehrKnopf(name))
      : KeyedSubtree(
        key: ValueKey('mehr-dazu-$name'),
        child: _knopfAnsage(
          _mehrDazuName(name),
          true,
          _Bedienbar(
            imFenster: _imFenster,
            onTap: () => _zeigeHilfe(name),
            bau: (ueber, fokus) => Masse.trefferflaeche(
              onTap: () => _zeigeHilfe(name),
              child: ExcludeSemantics(
                child: Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: ShapeDecoration(
                      color: fokus ? p.wash : null,
                      shape: CircleBorder(
                          side: BorderSide(color: ueber || fokus ? p.accHover : p.dim))),
                  child: Text('?',
                      textScaler: TextScaler.noScaling,
                      style: mono(
                              size: 13,
                              weight: FontWeight.w600,
                              color: ueber || fokus ? p.accHover : p.muted)
                          .copyWith(height: 1)),
                ),
              ),
            ),
          ),
        ),
      );

  /// "Mehr dazu" am Ende eines Fensters. DIE HILFE LEGT SICH DARUEBER: was im Fenster schon
  /// getippt oder angekreuzt ist, steht danach noch da.
  /// Die Zeile haelt die Trefferflaeche so schmal wie das Wort, sonst stuende es mittig.
  Widget _mehrDazuImFenster(BuildContext ctx, String name) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: _m3 != null
            ? KeyedSubtree(
                key: ValueKey('mehr-dazu-$name'),
                child: M3Knopf(t('hilfe.mehr'), () => unawaited(_hilfeFenster(ctx, name)),
                    art: M3Art.text, ansage: _mehrDazuName(name)))
            : Row(mainAxisSize: MainAxisSize.min, children: [
          KeyedSubtree(
            key: ValueKey('mehr-dazu-$name'),
            child: _retro != null
                ? RetroKnopf(t('hilfe.mehr'), () => unawaited(_hilfeFenster(ctx, name)),
                    klein: true, ansage: _mehrDazuName(name))
                : _knopfAnsage(
              _mehrDazuName(name),
              true,
              _Bedienbar(
                imFenster: _imFenster,
                onTap: () => unawaited(_hilfeFenster(ctx, name)),
                bau: (ueber, fokus) => Masse.trefferflaeche(
                  onTap: () => unawaited(_hilfeFenster(ctx, name)),
                  child: ExcludeSemantics(
                    child: Text(t('hilfe.mehr'),
                        style: mono(
                                size: 12,
                                weight: FontWeight.w600,
                                color: ueber || fokus ? p.accHover : p.accLight)
                            .copyWith(
                                decoration: TextDecoration.underline,
                                decorationColor: ueber || fokus ? p.accHover : p.accLight)),
                  ),
                ),
              ),
            ),
          ),
        ]),
      );

  /// Die Hilfe als Fenster ueber einem Fenster: die gesuchte Antwort zuoberst und offen, darunter
  /// die uebrigen Fragen.
  Future<void> _hilfeFenster(BuildContext ctx, String name) => showDialog<void>(
        context: ctx,
        builder: (c) => Rueckfrage(
          key: const ValueKey('hilfe-fenster'),
          backgroundColor: p.surf,
          title: Text(t('hilfe.titel'),
              style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final n in {name, ...hilfeFragen, ...hilfeVersteckt}) _hilfeFrage(n, offen: name),
              ]),
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text(t('close')))],
        ),
      );
}
