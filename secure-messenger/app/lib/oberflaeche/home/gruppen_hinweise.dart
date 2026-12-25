// gruppen_hinweise.dart — die grauen Zeilen im Gruppenverlauf: wer dazukam,
// wer ging, wer entfernt wurde, wie die Gruppe jetzt heisst.
//
// Teil von home.dart (part). Woher die Zeilen kommen und warum es sie gibt,
// steht in lib/core/gruppen_hinweise.dart.
part of '../home.dart';

extension _GruppenHinweise on _HomeState {
  /// Die Zeilen von [cid], eingeordnet zwischen die Nachrichten [liste]:
  /// Eintrag i steht vor Nachricht i, der letzte hinter allen.
  List<List<GruppenHinweis>> gruppenHinweiseFuer(String cid, List<Message> liste) =>
      GruppenHinweis.einordnen(liste, st.hinweiseZu(cid),
          gekappt: st.hatAeltere(cid));

  /// Wie eine Person in der Zeile heisst: ihr Spitzname, wenn der Nutzer
  /// einen vergeben hat, sonst die Kurzform der Adresse — dieselbe wie an
  /// den Blasen. Beides kommt von derselben Stelle wie ueberall sonst
  /// (AppState.spitznameVon, kurzId in spitznamen.dart).
  String _hinweisName(String adresse) {
    final spitzname = st.spitznameVon(adresse);
    final sauber =
        spitzname == null ? '' : Zahlungsanfrage.bereinigeText(spitzname);
    return sauber.isNotEmpty ? sauber : kurzId(adresse);
  }

  /// Der Satz der Zeile, ohne Uhrzeit.
  String gruppenHinweisText(GruppenHinweis h) {
    final wer = h.wer;
    final ich = wer != null && wer == st.meineAdresse;
    String ueber(String schluessel, String duSchluessel) => ich
        ? t(duSchluessel)
        : t(schluessel).replaceAll('{wer}', _hinweisName(wer ?? ''));
    return switch (h.art) {
      // MICH hat jemand aufgenommen: wer, steht dabei (seit 22.12.2026).
      GruppenHinweisArt.hinzugefuegt when ich && h.von != null && h.von != wer =>
        t('n_gruppen.duHinzugefuegtVon')
            .replaceAll('{wer}', _hinweisName(h.von!)),
      GruppenHinweisArt.angelegt =>
        ueber('n_gruppen.angelegt', 'n_gruppen.duAngelegt'),
      GruppenHinweisArt.uebernommen =>
        ueber('n_gruppen.uebernommen', 'n_gruppen.duUebernommen'),
      GruppenHinweisArt.zweiterVerwalter => t('gruppen_hinweise.zweiterVerwalter')
          .replaceAll('{wer}', _hinweisName(wer ?? '')),
      GruppenHinweisArt.hinzugefuegt => ueber(
          'gruppen_hinweise.hinzugefuegt', 'gruppen_hinweise.duHinzugefuegt'),
      GruppenHinweisArt.verlassen =>
        ueber('gruppen_hinweise.verlassen', 'gruppen_hinweise.duVerlassen'),
      GruppenHinweisArt.entfernt =>
        ueber('gruppen_hinweise.entfernt', 'gruppen_hinweise.duEntfernt'),
      GruppenHinweisArt.nichtMehrDabei => ueber(
          'gruppen_hinweise.nichtMehrDabei', 'gruppen_hinweise.duNichtMehrDabei'),
      // DER NAME KOMMT VOM ADMIN — bereinigt wie ein Zahlungstext: ohne
      // Richtungsumschalter, die den Rest der Zeile umdrehen, ohne Umbrueche.
      GruppenHinweisArt.umbenannt => t('gruppen_hinweise.umbenannt')
          .replaceAll('{name}', Zahlungsanfrage.bereinigeText(h.name ?? '')),
    };
  }

  /// Eine graue Zeile mitten im Verlauf, mit der Uhrzeit, zu der dieses
  /// Geraet es erfahren hat.
  Widget gruppenHinweisZeile(GruppenHinweis h, {String? zeit}) => Padding(
        key: ObjectKey(h),
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 8),
        child: Center(
          child: Text('${gruppenHinweisText(h)} · ${zeit ?? zeitVon(h.zeit)}',
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: mono(size: 11, color: p.muted, height: 1.4)),
        ),
      );
}
