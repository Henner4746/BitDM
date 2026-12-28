// tor_karte.dart — die Karte in der Chatliste, wenn Tor an ist und niemand auf
// dem Port antwortet. Wann sie erscheint, entscheidet TorHinweis
// (oberflaeche/tor_hinweis.dart); hier steht nur, wie sie aussieht.
//
// Teil von home.dart (part).
part of '../home.dart';

extension _TorKarte on _HomeState {
  /// Nicht im Browser (der kann kein SOCKS) und nicht bei "nur in der Naehe":
  /// dort ist ohne Verbindung alles in Ordnung.
  bool get _torPruefen =>
      !kIsWeb &&
      st.einstellungen.tor &&
      !st.einstellungen.nurNahbereich &&
      st.verbindung != ConnectionState.online;

  Widget _torKarte() {
    final port = st.einstellungen.torPort;
    final orbot = defaultTargetPlatform == TargetPlatform.android;
    return TorHinweis(
      port: port,
      wiederDa: () => unawaited(st.verbindeJetzt()),
      karte: (_) => Semantics(
        liveRegion: true,
        child: Container(
          key: const ValueKey('tor-stumm'),
          margin: EdgeInsets.fromLTRB(_kartenRand(17), 2, _kartenRand(17), 10),
          padding: const EdgeInsets.all(11),
          decoration: _deko(
              color: p.surf2,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: p.line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t(orbot ? 'n_rest.torKarte' : 'n_rest.torKartePc'),
                style: mono(size: 12.5, weight: FontWeight.w600, color: p.ink, height: 1.4)),
            const SizedBox(height: 4),
            Text(
                t(orbot ? 'n_rest.torKarteSub' : 'n_rest.torKartePcSub')
                    .replaceFirst('{port}', '$port'),
                style: mono(size: 11.5, color: p.muted, height: 1.45)),
            const SizedBox(height: 8),
            outlineBtn(t('n_rest.torZuEinstellungen'),
                () => go('set-verbindung'),
                accent: false, padding: const EdgeInsets.all(8)),
          ]),
        ),
      ),
    );
  }
}
