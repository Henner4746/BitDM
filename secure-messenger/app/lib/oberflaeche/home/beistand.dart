// beistand.dart — statt der Treffer, wenn eine Suche danach klingt, dass jemand nicht mehr leben
// will (texte/notlage.dart). Ruhig und sofort da: nichts bewegt sich, nichts fuehrt zu BitDM.
//
// Teil von home.dart (part).
part of '../home.dart';

extension _Beistand on _HomeState {
  /// Was statt gewoehnlicher Treffer zu [frage] dasteht, oder null.
  List<Widget>? _stattTreffer(String frage) => switch (notlage(frage)) {
        Notlage.nein => null,
        Notlage.offen => const [],
        Notlage.ja => [_beistand()],
      };

  Widget _beistand() => _ausserhalb(Semantics(
        key: const ValueKey('beistand'),
        container: true,
        liveRegion: true,
        child: _m3 != null ? _m3Beistand() : Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t('notlage.titel'),
                style: mono(size: 16, weight: FontWeight.w600, color: p.ink, height: 1.4)),
            const SizedBox(height: 8),
            Text(t('notlage.text'), style: mono(size: 13, color: p.ink, height: 1.5)),
            const SizedBox(height: 15),
            for (final (text, ziel) in notlageWege[lang] ?? notlageWege['en']!) ...[
              KeyedSubtree(
                key: ValueKey(ziel),
                child: outlineBtn(t(text), () => unawaited(_oeffneHilfsweg(ziel)),
                    fontSize: 13, padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 12)),
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 7),
            Text(t('notlage.gefahr'), style: mono(size: 13, color: p.ink, height: 1.5)),
          ]),
        ),
      ));

  /// KEINE FEHLERMELDUNG, wenn es hier nicht geht (am PC gibt es oft kein Telefonprogramm): die
  /// Nummer steht auf dem Knopf.
  Future<void> _oeffneHilfsweg(String ziel) async {
    try {
      await launchUrl(Uri.parse(ziel), mode: LaunchMode.externalApplication);
    } catch (_) {}
  }
}
