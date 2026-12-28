// server.dart — der eigene Server im Hauptbildschirm: die Zeile unter
// "Verbindung" und der ruhige Satz an einem Kontakt, der noch nicht dort ist.
// Die Wahl selbst steht in server_seite.dart.
//
// Teil von home.dart (part).
part of '../home.dart';

extension _Server on _HomeState {
  Widget _serverZeile() => KeyedSubtree(
        key: const ValueKey('einstellungen-server'),
        child: settingCard(
          onTap: () => unawaited(zeigeServer(context, st, _geraeteStil)),
          child: Row(children: [
            Expanded(child: settingHead(t('n_server.titel'), st.serverName)),
            const SizedBox(width: 8),
            _weiterPfeil,
          ]),
        ),
      );

  /// Warum eine Anfrage noch wartet, wenn der Server die ID nicht kennt. Am
  /// eigenen ist das meist kein Tippfehler: der andere ist noch nicht dort.
  String get _unbekanntText =>
      t(st.eigenerServer == null ? 'n_leitung.idUnbekannt' : 'n_server.anfrageWartet');

  /// Im Chat mit jemandem, der gerade nicht an diesem Server ist. KEIN FEHLER:
  /// es ist nichts schiefgegangen, und nichts geht verloren.
  List<Widget> _nichtAmServerHinweis(String cid) => [
        if (!Gruppe.istGruppenId(cid) && !st.istNotizen(cid) && st.serverKenntNicht(cid))
          Padding(
            key: const ValueKey('hinweis-nicht-am-server'),
            padding: _leistenRand(),
            child: _angesagt(_hinweisKasten(
                t(st.eigenerServer == null
                    ? 'n_server.nochNichtStandard'
                    : 'n_server.nochNicht'),
                warnend: false)),
          ),
      ];
}
