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
  /// und wuerfe sie weg — siehe [Gruppenkern._schickeGruppenAn].
  void _reicheGeraetenNach(String an, Set<int> neu) {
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

  // ═══════════════════════════════════ Ein Geraet ohne hinterlegte Schluessel
  //
  // DER AUGENBLICK DES KOPPELNS. Das alte Geraet hat das neue schon in seine
  // Liste geschrieben und verteilt sie, das neue meldet sich beim Relay erst
  // eine Sekunde spaeter an. Schickte ein Freund genau dazwischen etwas — eine
  // Quittung genuegt —, sah er nach, fand das Geraet beim Relay nicht und
  // merkte sich "geprueft": sechs Stunden lang bekam es nichts von ihm.
  // Gefunden am 22.12.2026 beim Zusammenfuehren (test/net/n_geraete_test.dart).

  /// Wann nach einem solchen Geraet noch einmal gesehen wird.
  static const kontaktAbstaende = <Duration>[
    Duration(seconds: 2),
    Duration(seconds: 5),
    Duration(seconds: 15),
    Duration(minutes: 1),
    Duration(minutes: 5),
  ];

  /// Geraete aus der signierten Liste von [an], an die sich noch nichts
  /// verschluesseln laesst. Leer, sobald alle Versuche verbraucht sind: ein
  /// Geraet mit einer App vor 2.0.0 bekommt nie eine Sitzung.
  Set<int> _nochOhneSitzung(BitdmSignalStore store, String an) {
    if (an == myId) return const {};
    final liste = _listeVon(an);
    if (liste == null || _listeVeraltet(an)) return const {};
    final offen = {...liste.kennungen}..removeAll(store.geraeteVon(an));
    if (offen.isEmpty) return const {};
    final a = _abgleich;
    final versuche = a.kontaktVersuche['$an:${liste.epoche}'] ?? 0;
    final wartet = a.kontaktWecker[an]?.isActive ?? false;
    return wartet || versuche < kontaktAbstaende.length ? offen : const {};
  }

  /// Nach jedem Nachsehen bei [an] gerufen ([_frischeGeraeteAuf]). Rueckgabe:
  /// ob noch eines aussteht und deshalb bald wieder gefragt wird.
  bool _seheNochmalNach(BitdmSignalStore store, String an) {
    if (_nochOhneSitzung(store, an).isEmpty) return false;
    final a = _abgleich;
    if (a.kontaktWecker[an]?.isActive ?? false) return true;
    final schluessel = '$an:${_listeVon(an)!.epoche}';
    final versuch = a.kontaktVersuche[schluessel] ?? 0;
    a.kontaktVersuche[schluessel] = versuch + 1;
    a.kontaktWecker[an] = Timer(kontaktAbstaende[versuch], () async {
      a.kontaktWecker.remove(an);
      if (!identical(_store, store) || !_relayOffen) return;
      final vorher = _bekannteGeraete(store, an);
      final jetzt = await _frischeGeraeteAuf(store, an, vorher);
      if (!identical(_store, store)) return;
      if (jetzt.any((g) => !vorher.contains(g))) _stosseNachversandAn();
    });
    return true;
  }
}
