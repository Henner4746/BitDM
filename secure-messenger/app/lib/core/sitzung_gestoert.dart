// sitzung_gestoert.dart — wenn zwei Geraete nicht mehr dieselbe Sitzung haben
// (Teil des Kerns).
//
// WIE ES DAZU KOMMT: ein Geraet steht auf einem aelteren Stand als dem, den die
// Gegenseite kennt. Im Browser war das ein voller Speicher und danach ein
// Neuladen (Funktionstest vom 25.12.2026, B-001; seither schickt BitDM dann
// nichts mehr). Am Handy und am Rechner eine zurueckgespielte Kopie des Ordners
// oder ein aelteres Abbild der ganzen Maschine.
//
// WAS DANN GESCHAH: was der eine schickt, traegt Zaehler, die drueben schon
// verbraucht sind, und gilt dort als Wiederholung. Was der andere schickt, laesst
// sich hier nicht oeffnen. Beides wurde still verworfen, auf beiden Seiten stand
// "Gesendet", und der Chat blieb fuer immer still.
//
// WAS HIER GESCHIEHT: es wird bemerkt, steht in beiden Chats, und ein Knopf baut
// die Sitzung neu auf.
//
// NUR EIN KNOPF, KEIN AUTOMAT. Unlesbares kann jeder erzeugen, der auf der Leitung
// sitzt, voran der Relay. Setzte BitDM daraufhin von selbst Sitzungen zurueck,
// bestimmte ein Fremder, wann das geschieht (die Grenze in signal_errors.dart).
// Ein Hinweis zu viel kostet dagegen nichts. Was nach dem Erneuern noch einmal
// hinausgeht, wird mit der NEUEN Sitzung verschluesselt, nie mit der alten.

part of 'real_messenger_core.dart';

/// Woran die Stoerung zu sehen war.
enum Stoerung {
  /// Es kommt an, laesst sich aber nicht oeffnen: vermutlich steht DIESES Geraet
  /// auf dem alten Stand. Vorbei, sobald sich wieder etwas oeffnen laesst.
  unlesbar,

  /// Neues mit laengst verbrauchten Zaehlern: der ANDERE steht auf dem alten
  /// Stand. Vorbei erst mit einer neuen Sitzung.
  verbraucht,
}

/// So lange bleibt ein Abdruck. Der Relay stellt vierzehn Tage lang zu.
const Duration _abdruckFrist = Duration(days: 16);

const String _stoerungSchluessel = 'gestoert:';

extension GestoerteSitzung on RealMessengerCore {
  /// Ob Nachrichten zwischen mir und [adresse] gerade nicht zu lesen sind.
  /// Jeder Wechsel kommt ueber [Leitung.leitungGeaendert].
  Stoerung? stoerungBei(String adresse) => _gestoert[adresse];

  /// Beim Oeffnen der Datenbank.
  void _ladeStoerungen(EncryptedDatabase db, SignalStoreRepository repo) {
    final jetzt = DateTime.now().toUtc();
    repo.vergissUmschlaege(vor: jetzt.subtract(_abdruckFrist));
    final seit = int.tryParse(db.meta('umschlaege_seit') ?? '') ??
        // GAB ES SCHON SITZUNGEN, fehlen die Abdruecke von vor dem Update. Einen
        // Tag Luft, falls die Uhr hier anders geht als die des Relays.
        (_store!.state.sessions.isEmpty
            ? 0
            : jetzt.add(const Duration(days: 1)).millisecondsSinceEpoch);
    if (db.meta('umschlaege_seit') == null) _schreibeMeta('umschlaege_seit', '$seit');
    _umschlaegeSeit = DateTime.fromMillisecondsSinceEpoch(seit, isUtc: true);
    _gestoert.clear();
    _erneuertAm.clear();
    for (final z in db.raw.select(
        "SELECT key, value FROM meta WHERE key LIKE '$_stoerungSchluessel%'")) {
      final art = Stoerung.values.asNameMap()[z['value']];
      if (art != null) {
        _gestoert[(z['key'] as String).substring(_stoerungSchluessel.length)] = art;
      }
    }
  }

  void _schreibeMeta(String schluessel, String? wert) => _db?.transaction((raw) =>
      wert == null
          ? raw.execute('DELETE FROM meta WHERE key = ?', [schluessel])
          : raw.execute(
              'INSERT INTO meta (key, value) VALUES (?,?) '
              'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
              [schluessel, wert]));

  void _setzeStoerung(String von, Stoerung? art) {
    if (_gestoert[von] == art) return;
    art == null ? _gestoert.remove(von) : _gestoert[von] = art;
    _schreibeMeta('$_stoerungSchluessel$von', art?.name);
    if (!_leitung.wechsel.isClosed) _leitung.wechsel.add(null);
  }

  static String _abdruck(Uint8List umschlag) => base64Url
      .encode(const DartSha256().hashSync(umschlag).bytes.sublist(0, 18));

  /// Ein Umschlag von [von] liess sich nicht oeffnen, und es ist keiner, der
  /// schon einmal da war. [am]: wann der Relay ihn annahm.
  void _pruefeStoerung(Object fehler, String von, DateTime am) {
    // NUR WAS LIBSIGNAL SAGT. Alles andere (falscher Absender, falsches Geraet,
    // kein Umschlag) hat die Gegenseite nicht geschickt.
    if (fehler is! LibSignalException || von == myId) return;
    final chats = _chats!;
    if (chats.istBlockiert(von)) return;
    final kontakt = chats.kontakt(von)?.state == ContactState.active;
    if (!kontakt && !_teiltGruppeMit(von)) return;
    final art = classify(fehler) == SignalFailure.duplicate
        ? Stoerung.verbraucht
        : Stoerung.unlesbar;
    if (art == Stoerung.verbraucht && am.isBefore(_umschlaegeSeit)) return;
    if (_gestoert.containsKey(von)) return;
    // WAS NOCH UNTERWEGS WAR, als hier erneuert wurde, ist mit der alten Sitzung
    // verschluesselt. Danach kommt vom selben Geraet nur noch Neues; der Relay
    // haelt die Reihenfolge ein. Kommt eine Stunde lang nichts, half es nicht.
    final erneuert = _erneuertAm[von];
    if (erneuert != null &&
        DateTime.now().difference(erneuert) < const Duration(hours: 1)) {
      return;
    }
    _setzeStoerung(von, art);
    // DAMIT ES DRUEBEN AUCH AUFFAELLT: eine leere Quittung. Ist die Sitzung
    // wirklich kaputt, laesst sie sich dort ebenso wenig lesen; ist sie heil,
    // geschieht nichts. Hoechstens eine in der Stunde, sonst schrieben sich zwei
    // kaputte Seiten reihum.
    if (_gruppeDran('gestoert:$von', takte: 60)) _schickeLeere(von);
  }

  void _schickeLeere(String an) {
    if (_chats?.kontakt(an)?.state == ContactState.active) {
      unawaited(_sendeSteuerung(
          an,
          Payload.control(
              PayloadKind.deliveryReceipt, _neueId(), DateTime.now().toUtc())));
    } else {
      _fordereGruppenpostNach(an);
    }
  }

  /// Eine Nachricht von [von] ging auf, mit [neueSitzung] oder der alten.
  void _oeffnetWieder(String von, Payload p, {required bool neueSitzung}) {
    _erneuertAm.remove(von);
    final war = _gestoert[von];
    if (war != null && (neueSitzung || war == Stoerung.unlesbar)) {
      _setzeStoerung(von, null);
    }
    if (!neueSitzung) return;
    // LEER UEBER EINE NEUE SITZUNG heisst: "ich habe erneuert, mir fehlt etwas".
    final bittet = p.kind == PayloadKind.deliveryReceipt &&
        p.gruppe == null &&
        p.refs.isEmpty;
    if (war != null || bittet) _reicheAllesNach(von);
  }

  /// Was [an] nie bestaetigt hat, einzeln und in den gemeinsamen Gruppen.
  void _reicheAllesNach(String an) {
    final store = _store, chats = _chats;
    if (store == null || chats == null) return;
    _reicheGeraetenNach(an, _bekannteGeraete(store, an).toSet());
    if (chats.istBlockiert(an)) return;
    for (final g in chats.alleGruppen()) {
      if (g.aktiv && g.mitglieder.contains(an)) {
        unawaited(_reicheNachrichtenNach(an, g.id));
      }
    }
  }

  /// "Verschluesselung erneuern": baut die Sitzungen mit [an] neu auf und
  /// schickt nach, was nie ankam. Wirft, wenn es gerade nicht geht.
  Future<void> erneuereVerschluesselung(String an) async {
    final store = _store;
    if (store == null) throw const NotInitializedException();
    if (speicherKlemmt) throw const SpeicherVoll();
    final relay = _relay;
    if (relay == null || !relay.isConnected) {
      throw const RelayException('nicht verbunden');
    }
    // ZUERST DIE EIGENEN SCHLUESSEL BEIM RELAY. Steht dieses Geraet auf einem
    // alten Stand, liegen dort welche, die es nicht mehr hat, und wer damit eine
    // Sitzung aufbaut, bliebe unlesbar. Geht es nicht, hilft der Rest trotzdem.
    try {
      await _meldeAn(relay);
    } catch (_) {}
    final neu = await _bauSitzungen(store, an, await relay.fetchBundle(an),
        erneuern: true);
    if (neu.isEmpty) throw const RelayException('kein Geraet erreichbar');
    _chats?.setzeGeraeteGeprueft(an, DateTime.now().toUtc().millisecondsSinceEpoch);
    _setzeStoerung(an, null);
    _erneuertAm[an] = DateTime.now();
    // Bringt die neue Sitzung hinueber und bittet um das, was hier fehlt.
    _schickeLeere(an);
    _reicheAllesNach(an);
  }

  /// Nach einem gescheiterten Schreiben ([BitdmSignalStore.ersetzeDurch]):
  /// Datentraeger voll, Datenbank von jemand anderem weitergeschrieben.
  Future<void> _vergissUngespeichertes(BitdmSignalStore store) =>
      _signalExklusiv(() async {
        final repo = _signalRepo;
        if (repo == null || !identical(_store, store)) return;
        try {
          store.ersetzeDurch(repo.loadState());
        } catch (_) {
          // Auch lesen geht nicht. Dann hilft nur der Neustart.
        }
      });
}
