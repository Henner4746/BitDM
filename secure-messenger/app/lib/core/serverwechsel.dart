// serverwechsel.dart — auf einen anderen Server umstellen und wieder zurueck
// (Teil des Kerns). Was wo liegt und warum: docs/EIGENER-SERVER.md.
//
// EIN SERVER JE IDENTITAET. Zwischen Servern leitet niemand weiter: wer an
// einem anderen haengt, ist fuer diesen hier unbekannt. Seine Nachrichten
// warten dann ([_fehltHier]), statt verworfen zu werden.
//
// BEIM ALTEN WIRD NICHT ABGEMELDET. Das loeschte dort, was in diesem Augenblick
// noch hereinkommt. So hebt er es vierzehn Tage auf, und beim Zurueckstellen
// ist es da; nach dreissig Tagen vergisst er dieses Geraet von selbst.
//
// EIN TEIL VON real_messenger_core.dart, weil alles hier am Zustand des Kerns
// haengt (wie leitung.dart).

part of 'real_messenger_core.dart';

/// Unter welchem Namen der eigene Server in `meta` liegt.
///
/// NICHT IN DEN EINSTELLUNGEN ([AppPreferences]): die wandern in die Sicherung,
/// und wer sie einspielt, haette damit ungefragt den Server gewechselt.
const String _serverMerker = 'server_eigen';

/// Siehe [Serverwechsel._nichtHier].
const Duration _nachfrageAbstand = Duration(seconds: 30);

/// Gesetzt, sobald dieses Geraet je umgestellt wurde.
const String _serverGewechselt = 'server_gewechselt';

/// Welche Dateien noch auf welchem Server liegen: `chat/nachricht` → Adresse.
const String _anhangOrte = 'anhang_server';

Map<String, String> _liesAnhangOrte(CommonDatabase raw) {
  final r = raw.select('SELECT value FROM meta WHERE key = ?', [_anhangOrte]);
  if (r.isEmpty) return const {};
  try {
    return (jsonDecode(r.first['value'] as String) as Map).cast();
  } on Object {
    return const {};
  }
}

extension Serverwechsel on RealMessengerCore {
  /// Der gewaehlte Server, oder null fuer den mitgelieferten.
  EigenerServer? get eigenerServer => _eigener;

  /// Siehe [mitgelieferterName].
  String get mitgelieferterServer => mitgelieferterName(_mitgeliefert);

  /// Ob [s] der mitgelieferte ist, gleich unter welchem seiner Namen. Auch
  /// "bitdm.net": das steht in der App, also tippt es jemand ein.
  bool istMitgeliefert(EigenerServer s) =>
      istMitgelieferterServer(s, _mitgeliefert, _mitgeliefertTor);

  /// Stellt auf [neu] um, null heisst zurueck auf den mitgelieferten, und
  /// verbindet neu. Mit [verbinden] false nur umstellen: vor der allerersten
  /// Verbindung baut der Aufrufer sie selbst auf.
  ///
  /// WIRFT, WENN ES SICH NICHT SPEICHERN LAESST; dann gilt weiter der alte.
  Future<void> wechsleServer(EigenerServer? neu, {bool verbinden = true}) async {
    final db = _db;
    if (db == null) throw const NotInitializedException();
    if (_wechseltServer) throw StateError('es wird schon umgestellt');
    if (neu != null && istMitgeliefert(neu)) neu = null;
    if (neu?.relay == _eigener?.relay) {
      // Derselbe, hoechstens sagt er inzwischen etwas anderes ueber Push.
      if (neu != null) _schreibeMeta(_serverMerker, neu.alsText());
      _eigener = neu;
      return;
    }

    _wechseltServer = true;
    try {
      // DER ALTE SOLL DIESES GERAET NICHT WEITER WECKEN: geholt wird dort
      // nichts mehr, und die Push-Adresse ist eine Kennung.
      try {
        _relay?.setzePushEndpunkt(null);
      } catch (_) {
        // Nicht verbunden.
      }
      await disconnect();
      // Waehrenddessen gesperrt oder alles geloescht: dann gibt es nichts mehr
      // umzustellen. AB HIER BIS ZUM VERBINDEN KEIN WARTEN MEHR.
      if (!identical(_db, db)) return;
      final gescheitert = _merkeWechsel(db, neu);
      _eigener = neu;
      _vergissServerwissen();
      _setzeNetzweg();
      for (final m in gescheitert) {
        _meldeStatus(MessageStatusUpdate(
            messageId: m.id,
            chatId: m.chat,
            status: MessageStatus.failed,
            at: DateTime.now().toUtc()));
      }
    } finally {
      _wechseltServer = false;
      // Auch, wenn es nicht ging: dann wieder mit dem alten.
      if (verbinden && identical(_db, db)) await connect();
    }
  }

  /// Was ein Wechsel in der Datenbank aendert, alles oder nichts. Rueckgabe:
  /// die eigenen Dateien, die jetzt neu hochgeladen werden muessen.
  List<({String chat, String id})> _merkeWechsel(
      EncryptedDatabase db, EigenerServer? neu) {
    final alt = relayUri.toString();
    // VOR DER TRANSAKTION: es liest nur.
    final nachzuegler = _chats!.nachzuegler();
    return db.transaction((raw) {
      void setze(String k, String? v) => v == null
          ? raw.execute('DELETE FROM meta WHERE key = ?', [k])
          : raw.execute(
              'INSERT INTO meta (key, value) VALUES (?,?) '
              'ON CONFLICT(key) DO UPDATE SET value = excluded.value',
              [k, v]);

      // EIGENE DATEIEN, DIE NOCH NICHT HINAUS SIND: hochgeladen sind sie beim
      // alten Server, der Empfaenger suchte sie beim neuen. "Noch einmal
      // senden" laedt sie dort hoch.
      final gescheitert = [
        for (final r in raw.select(
            'SELECT chat_id, id FROM messages WHERE is_mine = 1 AND kind = ? '
            'AND status = ? AND widerrufen = 0',
            [MessageKind.anhang.index, MessageStatus.sending.index]))
          (chat: r['chat_id'] as String, id: r['id'] as String)
      ];
      for (final m in gescheitert) {
        raw.execute(
            'UPDATE messages SET status = ? WHERE chat_id = ? AND id = ? '
            'AND is_mine = 1',
            [MessageStatus.failed.index, m.chat, m.id]);
      }

      // WO DIE UEBRIGEN LIEGEN: was noch zu holen ist, und was einzelnen
      // Geraeten noch nachgereicht wird. Ein schon vermerkter Ort bleibt.
      final bisher = _liesAnhangOrte(raw);
      final orte = <String, String>{};
      void merke(String chat, String id) {
        final k = '$chat/$id';
        orte[k] = bisher[k] ?? alt;
      }

      for (final r in raw.select(
          'SELECT chat_id, message_id FROM anhaenge WHERE zustand IN (?,?,?)', [
        AnhangZustand.angekuendigt.index,
        AnhangZustand.laedt.index,
        AnhangZustand.gescheitert.index,
      ])) {
        merke(r['chat_id'] as String, r['message_id'] as String);
      }
      for (final n in nachzuegler) {
        final datei = raw.select(
            'SELECT 1 FROM messages WHERE chat_id = ? AND id = ? AND kind = ?',
            [n.chat, n.id, MessageKind.anhang.index]).isNotEmpty;
        if (datei) merke(n.chat, n.id);
      }
      setze(_anhangOrte, orte.isEmpty ? null : jsonEncode(orte));

      // "NICHT ANGEKOMMEN" WUESSTE BITDM NICHT: die Quittungen fuer alles, was
      // beim alten liegt, kommen auch nur dort an. Es bleibt bei "gesendet".
      raw.execute(
          'UPDATE messages SET schon_beim_relay = 1 WHERE schon_beim_relay > 1');
      setze('relay_zuletzt_online', null);
      // Wer welche Geraete hat, sagt ab jetzt ein anderer. Vor der naechsten
      // Nachricht wird gefragt, und das kostet keinen Schluessel.
      raw.execute('UPDATE contacts SET geraete_geprueft = 0');
      setze(_serverMerker, neu?.alsText());
      setze(_serverGewechselt, '1');
      return gescheitert;
    });
  }

  /// Was der Kern im Arbeitsspeicher ueber DIESEN Server weiss, gilt beim
  /// naechsten nicht.
  void _vergissServerwissen() {
    abgeholtBis = null;
    _leitung.vergiss();
    if (!_leitung.wechsel.isClosed) _leitung.wechsel.add(null);
    _leitung.stillTot = 0;
    _bremsWecker?.cancel();
    _bremsPause = RealMessengerCore.bremsPauseAnfang;
    _vergissPlatz();
    _gruppeDraussen.clear();
    _listeGefragt.clear();
    _stempelGefragt.clear();
    _relayKenntNicht.clear();
    _relayVerschweigt = null;
    _listeBeimServerAelter = false;
    _listeErneuert = null;
    _belegGereicht.clear();
    _fremdGefragt.clear();
    _verglichenBis = null;
    _geraeteZahl = null;
    _merkeAbsage(null);
    _neuesteFassung = null;
    if (!_fassungCtl.isClosed) _fassungCtl.add(null);
  }

  // ═══════════════════════════════════════════════════ Wo liegt die Datei?

  /// Auf welchem Server die Stuecke zu [id] liegen, wenn es nicht
  /// selbstverstaendlich der jetzige ist.
  String? _anhangServer(String chat, String id) {
    final db = _db;
    return db == null ? null : _liesAnhangOrte(db.raw)['$chat/$id'];
  }

  /// Wie viele empfangene Dateien nach einem Wechsel erst einmal nicht mehr zu
  /// laden sind. Fuer den Satz vor dem Umschalten.
  int get nochNichtGeladen {
    final db = _db;
    if (db == null) return 0;
    final orte = _liesAnhangOrte(db.raw);
    final hier = relayUri.toString();
    return db.raw
        .select(
            'SELECT chat_id, message_id FROM anhaenge '
            'WHERE zustand IN (?,?) AND sender_id <> ?', [
          AnhangZustand.angekuendigt.index,
          AnhangZustand.gescheitert.index,
          myId,
        ])
        .where((r) => (orte['${r['chat_id']}/${r['message_id']}'] ?? hier) == hier)
        .length;
  }

  // ═════════════════════════════════════════════ Wer ist (noch) nicht hier?

  /// Der Bescheid fuer [an], solange der Server ihn nicht kennt.
  ///
  /// WER GERADE SCHREIBT, WARTET NICHT ZEHN MINUTEN: steht die letzte Auskunft
  /// schon eine Weile, wird nebenher nachgefragt. Hoechstens einmal je halbe
  /// Minute, denn hinter der ersten Nachricht warten oft noch viele.
  Wegbescheid _nichtHier(String an) {
    final zuletzt = _leitung.gefragt[an];
    if (zuletzt == null || DateTime.now().difference(zuletzt) > _nachfrageAbstand) {
      _leitung.gefragt[an] = DateTime.now();
      unawaited(_frageFehlendeNach(nur: an));
    }
    return const Wegbescheid(Weg.liegt, RealMessengerCore.zieladresseUnbekannt);
  }

  /// Ob der Server [an] gerade nicht kennt und es auch keinen anderen Weg gibt.
  /// Eine Anfrage geht trotzdem hinaus: an ihr merkt BitDM, dass er da ist.
  bool _fehltHier(String an, PayloadKind art) =>
      _leitung.unbekannt.contains(an) &&
      art != PayloadKind.contactRequest &&
      _relayOffen &&
      _weiter == null &&
      !(_nah?.inReichweite.contains(an) ?? false);

  /// Von [von] kam gerade etwas ueber diesen Server: er ist also da.
  void _istDochHier(String von) {
    if (!_leitung.unbekannt.contains(von)) return;
    _merkeUnbekannt(von, false);
    _stosseNachversandAn();
  }

  /// Sind die inzwischen da, die eben noch fehlten? Nach jedem Verbinden, und
  /// solange jemand hinsieht, alle paar Minuten.
  ///
  /// NUR NACH DENEN, DENEN MAN SCHREIBEN WOLLTE. Nach dem Umstellen gleich alle
  /// Kontakte abzufragen, gaebe dem neuen Server das ganze Adressbuch.
  Future<void> _frageFehlendeNach({String? nur}) async {
    final relay = _relay;
    final chats = _chats;
    if (relay == null || chats == null) return;
    var einer = false;
    for (final id in nur == null ? _leitung.unbekannt.toList() : [nur]) {
      // Eigene offene Anfragen fragen selbst nach ([_frageAn]).
      if (chats.kontakt(id)?.state == ContactState.outgoingPending) continue;
      try {
        await relay.geraeteliste(id);
      } on RelayException catch (e) {
        if (e.statusCode == 404) continue;
        break; // Gebremst oder abgerissen: beim naechsten Mal.
      }
      if (!identical(_relay, relay)) return;
      _merkeUnbekannt(id, false);
      einer = true;
    }
    if (einer) _stosseNachversandAn();
  }

  /// [wer] aus der Gruppe [gid] ist nicht an diesem Server und bekommt
  /// [nachricht], sobald er es ist ([Nachzuegler], hoechstens vierzehn Tage).
  ///
  /// Bis 3.0 galt sie fuer ihn als erledigt: gedacht war das fuer geloeschte
  /// Konten, und wer nur umzog, bekam sie nie.
  void _merkeFuerSpaeter(String gid, String nachricht, Set<String> wer) {
    final chats = _chats;
    final store = _store;
    if (chats == null || store == null) return;
    for (final m in wer) {
      final geraete = _bekannteGeraete(store, m).toSet();
      if (geraete.isEmpty) continue;
      chats.merkeNachzuegler(Nachzuegler(
          chat: gid,
          id: nachricht,
          an: m,
          geraete: geraete,
          seit: DateTime.now().toUtc()));
    }
  }

  bool get _warWoanders => _db?.meta(_serverGewechselt) != null;
}
