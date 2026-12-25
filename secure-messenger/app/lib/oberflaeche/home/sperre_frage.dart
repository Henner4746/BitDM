// sperre_frage.dart — nach der ersten Sperre: wann soll sie zugehen?
//
// Teil von home.dart (part). Gerufen von _mitNachweis (zugriff.dart), wenn der
// ERSTE Faktor eingerichtet ist.
//
// WARUM GEFRAGT WIRD. Ab Werk sperrt BitDM "sofort", und gesperrt kann es
// nichts abholen: der Relay verlangt eine Unterschrift, und der Schluessel
// dafuer liegt hinter der Sperre. Wer eine Sperre einrichtete, schaltete also
// nebenbei den Empfang ab und erfuhr es nicht (Nachttest vom 22.12.2026).
part of '../home.dart';

extension _SperreFrage on _HomeState {
  /// Fragt nach der Frist — nur dort, wo sie ueber den Empfang entscheidet.
  ///
  /// NUR AUF ANDROID: am Rechner bleibt BitDM offen, solange das Fenster da
  /// ist. Und nur, wenn der Empfang im Hintergrund ueberhaupt an ist.
  Future<void> _frageNachFrist() async {
    if (!mounted || !_nurAufAndroid) return;
    if (!st.empfangsTakt.an || st.sperrfristAlsZahl != 0 || st.gesperrt) return;

    final frist = await zeigeBlatt<int>(
      context: context,
      backgroundColor: p.surf,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(14))),
      builder: (ctx) {
        Widget wahl(int sekunden, String k, {bool empfohlen = false}) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                  key: ValueKey('frist-$sekunden'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    outlineBtn(t('n_meldungen.$k'), () => Navigator.pop(ctx, sekunden),
                        accent: empfohlen, padding: const EdgeInsets.all(11)),
                    const SizedBox(height: 4),
                    Text(t('n_meldungen.${k}Sub'),
                        style: mono(size: 11.5, color: p.muted, height: 1.45)),
                  ]),
            );
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.85),
            child: SingleChildScrollView(
              key: const ValueKey('sperre-frage'),
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
              child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    h2(t('n_meldungen.sperreTitel'), size: 20),
                    const SizedBox(height: 10),
                    Text(t('n_meldungen.sperreText'),
                        style: mono(size: 12.5, color: p.ink, height: 1.5)),
                    const SizedBox(height: 16),
                    wahl(300, 'sperre5', empfohlen: true),
                    wahl(-1, 'sperreNie'),
                    wahl(0, 'sperreSofort'),
                    Text(t('n_meldungen.sperreSpaeter'),
                        style: mono(size: 11, color: p.dim, height: 1.5)),
                  ]),
            ),
          ),
        );
      },
    );
    // Weggewischt heisst: es bleibt bei "sofort". Eine Sperre wird nicht
    // schwaecher, ohne dass es jemand gewaehlt hat.
    if (frist == null || frist == 0 || !mounted) return;
    try {
      // OHNE NEUE ANMELDUNG, anders als in den Einstellungen: die Sperre ist
      // gerade erst entstanden, vor einem Augenblick gab es gar keine.
      await st.setzeSperrfrist(frist);
    } on Object catch (e) {
      if (mounted) setState(() => lockFehler = _sperrFehler(e));
    }
  }
}
