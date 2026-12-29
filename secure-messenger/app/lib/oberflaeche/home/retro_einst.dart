// retro_einst.dart: das Thema "Retro": die Uebersicht der Einstellungen und die Kachel in der
// Themenwahl.
//
// Teil von home.dart (part).
part of '../home.dart';

extension _RetroEinst on _HomeState {
  Widget _retroEinstBild(String zeichen) => RetroZeichen(zeichen, groesse: 32);

  /// "Alles loeschen" am Ende der Uebersicht: ein eigener Rahmen, das Schild rot.
  Widget _retroPanikZeile(VoidCallback tun) {
    final f = _retro!;
    return _retroZeile(
      Row(children: [
        const RetroZeichen('exclamationmark.octagon.fill', groesse: 32),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('panic'), style: RetroSchrift.genau(15.5, fett: true, farbe: f.warn, hoehe: 1.3)),
            if (t('panicSub').isNotEmpty) Text(t('panicSub'), style: _zeilenText),
          ]),
        ),
        const SizedBox(width: 8),
        const RetroWeiter(),
      ]),
      tun,
    );
  }

  /// Die Kachel in der Themenwahl, in jedem Thema gleich: ein kleines Fenster auf dem Schreibtisch.
  Widget _retroKachel(Thema th, double breite, bool gewaehlt) {
    final f = th.retro!;
    Widget strich(double w, Color c) => Container(width: w, height: 3, color: c);
    return Container(
      width: breite,
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
          color: f.tisch,
          border: Border.all(
              color: gewaehlt ? p.accLight : f.kante, width: gewaehlt ? 2 : 1)),
      child: Container(
        padding: const EdgeInsets.all(2),
        decoration: RetroKasten(f, RetroArt.erhaben, color: f.flaeche),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            height: 9,
            color: f.titelA,
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Row(children: [
              strich(breite * .22, f.aufTitel),
              const Spacer(),
              Container(width: 6, height: 6, decoration: RetroKasten(f, RetroArt.fach, color: f.flaeche)),
            ]),
          ),
          const SizedBox(height: 2),
          Container(
            height: 14,
            padding: const EdgeInsets.all(3),
            decoration: RetroKasten(f, RetroArt.fach, color: f.feld),
            child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Align(alignment: Alignment.centerLeft, child: strich(breite * .3, f.schatten)),
              Align(alignment: Alignment.centerRight, child: strich(breite * .34, f.titelB)),
            ]),
          ),
          const SizedBox(height: 3),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            // SO HOCH WIE DIE KACHELN DANEBEN: die leere Zeile hat deren Schrift. Einen Punkt hoeher,
            // und in jedem anderen Thema rueckte alles darunter mit (28.12.2026).
            child: Stack(children: [
              Text('', style: TextStyle(fontFamily: _themen.first.monoSchrift, fontSize: 10.5, fontWeight: FontWeight.w600)),
              Positioned.fill(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(th.nameIn(lang),
                      maxLines: 1, style: RetroSchrift.genau(12, fett: true, farbe: f.tinte, hoehe: 1.2)),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
