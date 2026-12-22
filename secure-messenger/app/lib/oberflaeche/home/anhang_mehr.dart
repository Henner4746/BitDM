// anhang_mehr.dart — was rund um Anhaenge dazukam (Nachtlauf vom 22.12.2026):
// Meldungen, die sagen, woran es lag, und Aufnahmen, die nicht verlorengehen.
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
      'anhangKeinPlatz' => t('n_anhang.keinPlatz'),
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

  /// Aufnahmen dieser Unterhaltung, die noch nicht hinaus sind — je eine Karte
  /// ueber der Schreibzeile. Siehe [AppState.offeneAufnahmen].
  Widget offeneAufnahmenKarten(String cid) {
    final offen = [
      for (final o in st.offeneAufnahmen)
        if (o.chatId == cid) o
    ];
    if (offen.isEmpty) return const SizedBox.shrink();
    return Column(children: [
      for (final o in offen)
        Container(
          key: ValueKey('aufnahme-offen-${o.aufnahme.pfad}'),
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(17, 0, 17, 8),
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
              color: p.surf2,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: p.line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(
                    t('n_anhang.aufnahmeOffen')
                        .replaceFirst('{dauer}', dauerText(o.aufnahme.dauer)),
                    style: mono(size: 12, color: p.ink, height: 1.4)),
              ),
              if (o.einmal) ...[const SizedBox(width: 8), marke(t('onceTag'))],
            ]),
            const SizedBox(height: 3),
            Text(t('n_anhang.aufnahmeHinweis'),
                style: mono(size: 10.5, color: p.dim, height: 1.45)),
            const SizedBox(height: 8),
            // EINER NACH DEM ANDEREN, wie beim Plus daneben: waehrend etwas
            // hinausgeht, wartet der Knopf sichtbar.
            Row(children: [
              Expanded(
                child: outlineBtn(
                    t('n_anhang.aufnahmeSenden'),
                    st.schwebendeKennung == null
                        ? () {
                            _selbstGeschrieben = true;
                            unawaited(st.sendeSprachnachricht(cid, o.aufnahme,
                                einmal: o.einmal));
                          }
                        : null,
                    padding: const EdgeInsets.all(8)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: outlineBtn(t('n_anhang.aufnahmeVerwerfen'),
                    () => unawaited(st.verwirfAufnahme(o)),
                    accent: false, padding: const EdgeInsets.all(8)),
              ),
            ]),
          ]),
        ),
    ]);
  }
}
