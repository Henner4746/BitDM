// nachreichen.dart — jemand hat ein neues Geraet (Teil des Kerns).
//
// HANDY VERLOREN, KEINE SICHERUNG: die Person richtet sich mit den zwoelf
// Woertern neu ein und meldet das alte Geraet ab. Was Freunde inzwischen
// geschrieben haben, liegt fuer das ALTE Geraet beim Relay, verschluesselt mit
// einer Sitzung, die es nicht mehr gibt. Beim Absender steht "gesendet", und
// lesen kann es niemand mehr. Dem Absender fehlt dafuer nichts: er hat die
// Nachricht noch, und mit dem neuen Geraet steht eine neue Sitzung.
//
// EIN TEIL VON real_messenger_core.dart, weil alles hier am Zustand des Kerns
// haengt (wie geraeteverwaltung.dart).

part of 'real_messenger_core.dart';

extension Nachreichen on RealMessengerCore {
  /// Die Geraete [neu] von [an] sind zum ersten Mal erreichbar: ihnen geht
  /// nach, was seit hoechstens vierzehn Tagen unquittiert beim Relay liegt.
  ///
  /// NUR AN DIE NEUEN GERAETE ([Nachzuegler]) und mit derselben Kennung: auf
  /// den alten kommt nichts doppelt an, und der Stand "gesendet" bleibt
  /// stehen, bis die Quittung da ist. Aelteres hat der Relay weggeworfen; das
  /// zeigt der Verlauf als "nicht angekommen" mit "Erneut senden".
  ///
  /// NUR BEI EINER NEUEN GERAETEKENNUNG. Eine neue Sitzung mit einem alten
  /// Geraet heisst etwas anderes: dort wurde der Kontakt entfernt oder
  /// blockiert, und was in der Zeit verworfen wurde, soll verworfen bleiben.
  ///
  /// KEINE GRUPPENNACHRICHTEN. Das neue Geraet kennt die Gruppe noch nicht
  /// und wuerfe sie weg — siehe [_bringeInGruppenZurueck].
  void _reicheNach(String an, Set<int> neu) {
    final chats = _chats;
    if (chats == null || neu.isEmpty || an == myId) return;
    if (chats.kontakt(an)?.state != ContactState.active) return;
    if (chats.istBlockiert(an)) return;
    final jetzt = DateTime.now().toUtc();
    final offen = chats.unzugestellt(an,
        seit: jetzt.subtract(RealMessengerCore.nachzueglerFrist));
    if (offen.isEmpty) return;
    // Wartet eine davon schon auf ein anderes Geraet, bleibt das dabei.
    final wartet = {
      for (final n in chats.nachzuegler())
        if (n.an == an && n.chat == an) n.id: n.geraete
    };
    for (final (i, id) in offen.indexed) {
      chats.merkeNachzuegler(Nachzuegler(
          chat: an,
          id: id,
          an: an,
          geraete: {...neu, ...?wartet[id]},
          // Sortiert wird nach dieser Zeit: jede eine Millisekunde spaeter,
          // sonst kaemen sie durcheinander an.
          seit: jetzt.add(Duration(milliseconds: i))));
    }
    _stosseNachversandAn();
  }

  /// [an] hat mich gerade (wieder) als Kontakt: er bekommt den Stand der
  /// Gruppen, die ich leite und in denen er steht.
  ///
  /// EIN NEUES GERAET KENNT SEINE GRUPPEN NICHT, und einen Stand nimmt es nur
  /// von einem angenommenen Kontakt ([_nimmGruppenStand]). Bis 22.12.2026 kam
  /// die Gruppe deshalb erst wieder, wenn der Admin sie zufaellig umbenannte
  /// oder jemanden hinzufuegte; bis dahin warf das Geraet jede
  /// Gruppennachricht still weg. Dieselbe Fassung wie zuletzt: wer die Gruppe
  /// noch hat, uebergeht sie.
  Future<void> _bringeInGruppenZurueck(String an) async {
    final chats = _chats;
    if (chats == null) return;
    for (final g in chats.alleGruppen()) {
      if (!g.aktiv || g.admin != myId || !g.mitglieder.contains(an)) continue;
      await _sendeSteuerung(
          an,
          Payload.gruppenStand(
              _neueId(), g.id, g.standText(), DateTime.now().toUtc()));
    }
  }
}
