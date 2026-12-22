// meldung_ziel.dart — eine angetippte Meldung oeffnet den richtigen Chat.
//
// Teil von home.dart (part). Woher das Ziel kommt und warum in der Meldung
// selbst keine ID steht: core/melde_ziele.dart.
part of '../home.dart';

extension _MeldungZiel on _HomeState {
  /// Plant nach dem laufenden Bild den Sprung. Aus build() gerufen, wie
  /// [_planeEinladung] und aus demselben Grund.
  void _planeSprung() {
    if (st.sprungziel == null || _sprungGeplant) return;
    _sprungGeplant = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _sprungGeplant = false;
      if (mounted) _springeZumZiel();
    });
  }

  /// Springt, sobald nichts vorgeht: bei gesperrter App nach dem Entsperren,
  /// bei einem offenen Dialog nach dessen Ende. Dieselbe Regel wie bei
  /// Einladungslinks ([einladungDarfAufgehen]).
  void _springeZumZiel() {
    final ziel = st.sprungziel;
    if (ziel == null ||
        !einladungDarfAufgehen(
          bereit: st.bereit,
          hatIdentitaet: st.hatIdentitaet,
          gesperrt: st.gesperrt,
          bildschirm: screen,
          beschaeftigt: enroll != null ||
              panic ||
              !(ModalRoute.of(context)?.isCurrent ?? true),
        )) {
      return;
    }
    st.sprungziel = null;
    final id = ziel.chatId;
    // Den Chat kann es inzwischen nicht mehr geben: blockiert, entfernt,
    // geloescht. Dann die Liste — ein leerer Chat waere eine Sackgasse.
    if (id != null &&
        (st.aktiveKontakte.any((k) => k.id == id) || st.gruppeZu(id) != null)) {
      if (screen == 'chat' && chat == id) return;
      unawaited(oeffneChat(id));
    } else {
      go('chats');
    }
  }
}
