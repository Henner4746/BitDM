// eigene_geraete.dart — was die Geraete EINER Identitaet einander sagen.
//
// Teil von real_messenger_core.dart. Paket "geraete" (22.12.2026).
//
// WARUM ES DAS GIBT. "Alles Neue erscheint auf beiden" steht im Startbildschirm,
// und es stimmte nicht:
//   * Direkt nach dem Koppeln kannte das alte Geraet das neue in der Liste,
//     hatte aber noch keine Sitzung mit ihm. Es sah genau einmal nach — in
//     derselben Sekunde, in der das neue noch gar nicht angemeldet war — und
//     danach erst beim naechsten Verbinden wieder. Bis dahin ging jede eigene
//     Nachricht am neuen Geraet vorbei, und niemand merkte sie sich.
//   * Gruppen, die es vor dem Koppeln schon gab, erfuhr das neue Geraet nie.
//     Jede Nachricht darin verwarf es still.
//   * Eine abgelehnte Anfrage, eine Sperre und "gelesen" blieben auf dem
//     Geraet, auf dem sie passierten.
//
// DIE NUTZLAST ist [PayloadKind.abgleich] (21): JSON in `x`, die Art in `a`.
// Fassungen bis 2.2.0 kennen sie nicht und uebergehen sie still. Sie wird NUR
// von der eigenen Adresse genommen und geht nur an Geraete der eigenen,
// signierten Liste — Ende-zu-Ende verschluesselt wie jede Nachricht.
//
// KEIN GERAET DER LISTE KANN DAMIT EINEN VERLAUF LOESCHEN (derselbe Grundsatz
// wie bei _wirdAbgemeldet): eine Sperre von nebenan sperrt, laesst den Chat
// aber stehen, und eine abgelehnte Anfrage nimmt nur eine noch OFFENE weg.
part of 'real_messenger_core.dart';

/// Was der Abgleich sich im laufenden Prozess merkt.
class _Abgleichstand {
  Timer? nachfassTimer;
  int nachfassVersuch = 0;

  /// Geraete, die in dieser Sitzung lange genug keine Schluessel zeigten.
  /// Nach ihnen wird erst nach dem naechsten Start wieder gefragt.
  final aufgegeben = <int>{};

  /// Nach Geraeten von FREUNDEN sehen, die noch keine Schluessel hinterlegt
  /// haben (nachreichen.dart): Adresse -> Wecker, Adresse:Fassung -> Versuche.
  final kontaktWecker = <String, Timer>{};
  final kontaktVersuche = <String, int>{};

  DateTime? bitteZuletzt;
  final gebeten = <int>{};

  Timer? gelesenWecker;

  final wechsel = StreamController<void>.broadcast();

  /// Anfragen mit falschem Code: die Nachweise, die schon bekannt sind, und
  /// wie viele seit dem Zeigen des Codes dazukamen.
  final codeNachweise = <String>{};
  bool codeGrundlinie = false;
  int falscheCodes = 0;

  /// Ein Geraet mit den zwoelf Woertern, das hier niemand erwartet hat.
  ({String schluessel, String? name})? neuesGeraet;
  final abgewinkt = <String>{};

  DateTime? vorgestellt;

  /// Der Code, dessen Fenster hier zuging, und bis wann er gegolten haette. Er
  /// laesst niemanden mehr herein; an ihm erkennt dieses Geraet nur, wem es das
  /// noch sagen muss ([EigeneGeraete._sagCodeIstZu]).
  ({Uint8List code, DateTime bis})? geschlossen;

  /// Der Nachweis der eigenen Anfrage, auf deren Antwort dieses Geraet wartet.
  String? wartetAuf;

  /// Das andere Geraet hat gesagt, dass es den Code nicht mehr zeigt.
  bool codeIstZu = false;

  /// Laeuft sie noch, wartet das Beitreten darauf: beide suchen sich eine
  /// freie Kennung, und zwei zugleich naehmen sich zwei verschiedene.
  Future<void> vorstellung = Future<void>.value();

  void halte() {
    nachfassTimer?.cancel();
    nachfassTimer = null;
    gelesenWecker?.cancel();
    gelesenWecker = null;
    for (final w in kontaktWecker.values) {
      w.cancel();
    }
    kontaktWecker.clear();
    kontaktVersuche.clear();
  }

  /// Gesperrt, abgemeldet oder geloescht: was hier steht, gehoerte zu der
  /// Identitaet, die eben offen war. Ohne das fragte eine NEUE Identitaet
  /// nach dem fremden Geraet der alten.
  ///
  /// [abgewinkt] BLEIBT: es sind nur Schluessel fremder Geraete, und nach dem
  /// Entsperren soll dieselbe Frage nicht noch einmal kommen.
  void vergiss() {
    halte();
    nachfassVersuch = 0;
    aufgegeben.clear();
    bitteZuletzt = null;
    gebeten.clear();
    neuesGeraet = null;
    vorgestellt = null;
    vergissGeschlossen();
    codeIstZu = false;
  }

  void vergissGeschlossen() {
    final g = geschlossen;
    if (g != null) g.code.fillRange(0, g.code.length, 0);
    geschlossen = null;
  }
}

extension EigeneGeraete on RealMessengerCore {
  /// Wie oft nach einem Geraet gesehen wird, das in der Liste steht, mit dem
  /// es aber noch keine Sitzung gibt. Kurz am Anfang: das neue Geraet meldet
  /// sich binnen Sekunden an. Zusammen gut sieben Minuten.
  static const nachfassAbstaende = <Duration>[
    Duration(seconds: 1),
    Duration(seconds: 2),
    Duration(seconds: 3),
    Duration(seconds: 5),
    Duration(seconds: 8),
    Duration(seconds: 13),
    Duration(seconds: 20),
    Duration(seconds: 30),
    Duration(minutes: 1),
    Duration(minutes: 2),
    Duration(minutes: 3),
  ];

  /// So oft bittet ein Geraet hoechstens um den Abgleich — je Verbindung
  /// einmal. Ein anderes Geraet mit 2.2.0 antwortet nie.
  static const _bittenHoechstens = 12;

  /// Wie gross ein Stueck des Abgleichs wird. Der Relay nimmt 64 KiB; die
  /// Anfuehrungszeichen im JSON werden noch einmal maskiert.
  static const _stueckBytes = 16000;

  static const _gruppenpostHoechstens = 300;

  /// So lange wird behalten, wann etwas zuletzt geaendert wurde. Laenger lebt
  /// keine Aenderung: 14 Tage im Ausgang, dann 14 Tage beim Relay.
  static const _standzeitFrist = Duration(days: 30);

  /// Ein anderes eigenes Geraet hat Kontakte, Gruppen, Sperren, Namen oder den
  /// Lesestand veraendert.
  Stream<void> get eigeneGeaendert => _abgleich.wechsel.stream;

  // ═══════════════════════════════════════════════ Wer noch keine Sitzung hat

  /// Eigene Geraete, die in der Liste stehen, an die sich aber (noch) nichts
  /// verschluesseln laesst. Fuer sie wird aufgehoben, was hinausgeht.
  ///
  /// NUR, WER IN DEN LETZTEN ZWEI WOCHEN DAZUKAM: ein Eintrag, der nie
  /// Schluessel hinterlegt hat, sammelte sonst fuer immer Nachzuegler.
  Set<int> _wartendeEigene(BitdmSignalStore store) {
    final liste = _listeVon(myId);
    if (liste == null || liste.geraete.length < 2) return const {};
    final da = _bekannteGeraete(store, myId);
    final jetzt = DateTime.now().toUtc();
    final schluessel = _infoSchluessel;
    final aus = <int>{};
    for (final e in liste.geraete) {
      if (e.id == geraetId || da.contains(e.id)) continue;
      final seit = schluessel == null
          ? null
          : GeraeteInfo.entschluessle(schluessel, e.info)?.seit;
      if (seit == null ||
          jetzt.difference(seit) <= RealMessengerCore.nachzueglerFrist) {
        aus.add(e.id);
      }
    }
    return aus;
  }

  bool _hatEigeneGeraete(BitdmSignalStore store) =>
      _bekannteGeraete(store, myId).isNotEmpty ||
      _wartendeEigene(store).isNotEmpty;

  /// Schickt [p] an die eigenen Geraete, mit denen es eine Sitzung gibt. Was
  /// fehlt, steht im Zettel.
  Future<_Geraetestand> _anEigene(BitdmSignalStore store, Payload p,
      {Set<int>? nur}) async {
    final stand = _Geraetestand(nur: nur);
    // OHNE SITZUNG NICHT ANFANGEN: _sendePayload holte dafuer das eigene
    // Buendel, und das kostet jedes Mal Einmalschluessel.
    if (_bekannteGeraete(store, myId).isEmpty) return stand;
    try {
      await _sendePayload(myId, p, spiegeln: false, stand: stand);
    } catch (_) {
      // Was fehlt, steht in `stand`.
    }
    await _vergissFremdeSitzungen(store);
    return stand;
  }

  /// WAEHREND DES SENDENS ABGEMELDET: das Verschluesseln schreibt die Sitzung
  /// zurueck, die die neue Liste eben geloescht hat. Benutzt wuerde sie nie
  /// ([_bekannteGeraete] fragt die Liste), aber sie soll auch nicht daliegen.
  Future<void> _vergissFremdeSitzungen(BitdmSignalStore store) async {
    // Waehrend des Sendens kann auch gesperrt oder abgemeldet worden sein.
    if (!identical(_store, store)) return;
    final liste = _listeVon(myId);
    if (liste == null) return;
    final weg = [
      for (final g in store.geraeteVon(myId))
        if (g != geraetId && !liste.kennungen.contains(g)) g,
    ];
    if (weg.isEmpty) return;
    for (final g in weg) {
      await store.deleteSession(ProtocolAddress(name: myId, deviceId: g));
    }
    _signalRepo?.commit(store);
  }

  /// Wird nach jedem Nachsehen gerufen ([_frischeEigeneGeraeteAuf]): fehlt
  /// noch ein Geraet, kommt in wachsenden Abstaenden der naechste Versuch.
  void _planeNachfassen() {
    final a = _abgleich;
    a.nachfassTimer?.cancel();
    a.nachfassTimer = null;
    final store = _store;
    if (store == null || !_relayOffen) return;
    final offen = _wartendeEigene(store).difference(a.aufgegeben);
    if (offen.isEmpty) {
      a.nachfassVersuch = 0;
      return;
    }
    if (a.nachfassVersuch >= nachfassAbstaende.length) {
      a.aufgegeben.addAll(offen);
      a.nachfassVersuch = 0;
      return;
    }
    a.nachfassTimer = Timer(nachfassAbstaende[a.nachfassVersuch++],
        () => unawaited(_frischeEigeneGeraeteAuf()));
  }

  // ═══════════════════════════════════════════════════════════════ Abgleich

  Payload _abgleichNutzlast(Map<String, Object?> j, [DateTime? wann]) =>
      Payload.abgleich(_neueId(), jsonEncode(j), wann ?? DateTime.now().toUtc());

  // WAS ZULETZT GALT. Eine Aenderung wartet im Ausgang, bis JEDES eigene Geraet
  // sie hat, und geht nach einem Neustart der App noch einmal an alle. Nimmt
  // eines nichts mehr an (Postfach voll), kaeme so zwei Wochen lang bei jedem
  // Start eine alte Sperre wieder, die am anderen laengst aufgehoben ist —
  // still, und die Nachrichten der Person mit ihr. Deshalb traegt jede Aenderung
  // ihren Zeitpunkt, und genommen wird nur, was NEUER ist als das, was hier
  // schon steht. Dieselbe Aenderung zum zweiten Mal ist nicht neuer.
  //
  // Schluessel `<Feld>:<Chat>`: n Name, f Frist, p angeheftet, r archiviert,
  // s Sperre, a abgelehnt, e Anfrage gestellt, d Geraetename.

  Map<String, int> _standzeiten() {
    try {
      final j = jsonDecode(_db?.meta('abgleich_zeiten') ?? '{}');
      return {
        if (j is Map)
          for (final e in j.entries)
            if (e.key is String && e.value is int) e.key as String: e.value as int,
      };
    } on FormatException {
      return {};
    }
  }

  void _merkeStandzeiten(Map<String, int> neu) {
    final ab = DateTime.now()
        .toUtc()
        .subtract(_standzeitFrist)
        .millisecondsSinceEpoch;
    final alle = {..._standzeiten(), ...neu}..removeWhere((_, ms) => ms < ab);
    _setzeMeta('abgleich_zeiten', jsonEncode(alle));
  }

  /// Der Zeitpunkt fuer eine Aenderung VON HIER. Nie frueher als das, was sie
  /// ersetzt: geht die Uhr des anderen Geraets vor, gaelte sonst dort weiter
  /// dessen aelterer Stand.
  DateTime _neuerStand(Iterable<String> felder) {
    final alle = _standzeiten();
    var ms = DateTime.now().toUtc().millisecondsSinceEpoch;
    for (final f in felder) {
      ms = max(ms, (alle[f] ?? 0) + 1);
    }
    _merkeStandzeiten({for (final f in felder) f: ms});
    return DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
  }

  /// Ob eine Aenderung VON NEBENAN neuer ist als das, was hier gilt. Wenn ja,
  /// gilt ab jetzt sie.
  bool _giltNoch(String feld, DateTime wann) {
    final ms = wann.toUtc().millisecondsSinceEpoch;
    if ((_standzeiten()[feld] ?? 0) >= ms) return false;
    _merkeStandzeiten({feld: ms});
    return true;
  }

  /// Sagt den anderen eigenen Geraeten etwas, das nicht verloren gehen darf:
  /// erst in den Ausgang, dann senden, wie [_sendeSteuerung]. [felder]: was
  /// sich damit geaendert hat ([_neuerStand]).
  void _sagEigenen(Map<String, Object?> j, {Iterable<String> felder = const []}) {
    final store = _store;
    final chats = _chats;
    if (store == null || chats == null || !_hatEigeneGeraete(store)) return;
    final p = _abgleichNutzlast(j, felder.isEmpty ? null : _neuerStand(felder));
    final seq = chats.legeInAusgang(myId, p.toBytes());
    unawaited(_versucheAusgang(seq, myId, p));
  }

  /// Ein Gruppenstand oder Austritt fuer die eigenen Geraete, als Mitglied wie
  /// alle anderen auch. Bis 22.12.2026 ging das einmal direkt hinaus: lag die
  /// Leitung gerade, erfuhr das Zweitgeraet nie davon.
  void _sagEigenenInGruppe(String gruppe, Payload p) {
    final store = _store;
    final chats = _chats;
    if (store == null || chats == null || !_hatEigeneGeraete(store)) return;
    final seq = chats.legeInAusgang(myId, p.toBytes());
    unawaited(_versucheAusgang(seq, myId, p));
  }

  /// Bittet die anderen eigenen Geraete um das, was hier fehlt.
  ///
  /// ZWEI DINGE AUF EINMAL: die Bitte bringt Kontakte und Gruppen, und als
  /// Erstnachricht baut sie beim alten Geraet sofort die Sitzung — auch bei
  /// einem mit 2.2.0, das den Inhalt gar nicht versteht.
  ///
  /// `voll` nach einem Beitritt. Ein Geraet, das schon vor dieser Fassung
  /// gekoppelt war, bittet einmal um die GRUPPEN: die fehlen ihm genauso, und
  /// Gruppen lassen sich nicht loeschen — bei Kontakten kaeme zurueck, was
  /// jemand auf nur einem Geraet entfernt hat.
  Future<void> _bitteUmAbgleich() async {
    final store = _store;
    final db = _db;
    if (store == null || db == null || !_relayOffen) return;
    if (_geraeteStand != ListenStand.mitglied) return;
    final m = db.meta('abgleich');
    if (m == 'fertig') return;
    final da = _bekannteGeraete(store, myId).toSet();
    if (da.isEmpty) return;
    final a = _abgleich;
    final jetzt = DateTime.now();
    final zuletzt = a.bitteZuletzt;
    if (a.gebeten.containsAll(da) &&
        zuletzt != null &&
        jetzt.difference(zuletzt) < const Duration(minutes: 1)) {
      return;
    }
    final teile = (m ?? 'gruppen:0').split(':');
    final versuch = int.tryParse(teile.last) ?? 0;
    if (versuch >= _bittenHoechstens) {
      _setzeMeta('abgleich', 'fertig');
      return;
    }
    a.bitteZuletzt = jetzt;
    a.gebeten.addAll(da);
    _setzeMeta('abgleich', '${teile.first}:${versuch + 1}');
    await _anEigene(
        store, _abgleichNutzlast({'a': 'bitte', 'w': teile.first}));
  }

  /// Antwortet auf eine Bitte — nur dem Geraet, das gefragt hat.
  Future<void> _schickeStand(int geraet, {required bool nurGruppen}) async {
    final store = _store;
    if (store == null) return;
    for (final p in _standTeile(nurGruppen: nurGruppen)) {
      if (!identical(_store, store)) return;
      final s = await _anEigene(store, p, nur: {geraet});
      // Nicht weiter gegen eine tote Leitung: das Geraet fragt beim naechsten
      // Verbinden noch einmal.
      if (!s.draussen.contains(geraet)) return;
    }
  }

  List<Payload> _standTeile({required bool nurGruppen}) {
    final chats = _chats;
    if (chats == null) return const [];
    final eintraege = <(String, Map<String, Object?>)>[
      if (!nurGruppen) ...[
        for (final b in chats.blockierte()) ('b', b.alsJson()),
        for (final e in _sperrzeiten())
          ('z', {'a': e.adresse, 'v': e.von, 'b': e.bis}),
        for (final k in chats.alleKontakte())
          if (k.id != myId) ('k', _kontaktAlsJson(k)),
        for (final e in _geraetenamen().entries) ('d', {'k': e.key, 'n': e.value}),
      ],
      for (final g in chats.alleGruppen()) ('g', _gruppeAlsJson(g)),
    ];
    final teile = <Map<String, List<Object?>>>[{}];
    var groesse = 0;
    for (final (art, j) in eintraege) {
      final n = utf8.encode(jsonEncode(j)).length;
      if (groesse > 0 && groesse + n > _stueckBytes) {
        teile.add({});
        groesse = 0;
      }
      (teile.last[art] ??= []).add(j);
      groesse += n;
    }
    return [
      for (var i = 0; i < teile.length; i++)
        _abgleichNutzlast({'a': 'stand', 'i': i, 's': teile.length, ...teile[i]}),
    ];
  }

  /// "GEPRUEFT" UND "STUMM" REISEN NICHT MIT. Den Sicherheitscode vergleicht
  /// man mit einem Geraet in der Hand (Spezifikation §9), und stumm ist oft
  /// gerade nur EIN Geraet.
  Map<String, Object?> _kontaktAlsJson(Contact k) => {
        'i': k.id,
        'z': switch (k.state) {
          ContactState.active => 'a',
          ContactState.outgoingPending => 'o',
          ContactState.incomingPending => 'e',
        },
        't': k.addedAt.toUtc().millisecondsSinceEpoch,
        'n': ?k.displayName,
        'f': ?k.fristSekunden,
        if (k.angeheftet) 'p': 1,
        if (k.archiviert) 'r': 1,
        if (k.state == ContactState.outgoingPending &&
            (_chats?.ruhendeAnfragen().contains(k.id) ?? false))
          'u': 1,
      };

  Map<String, Object?> _gruppeAlsJson(Gruppe g) => {
        'i': g.id,
        's': g.standText(),
        if (!g.aktiv) 'x': 1,
        if (g.verlassen) 'w': 1,
        'f': ?g.fristSekunden,
        if (g.angeheftet) 'p': 1,
        if (g.archiviert) 'r': 1,
      };

  /// Name (n), Frist (f), Angeheftet (p) oder Archiv (r) einer Unterhaltung
  /// hat sich hier geaendert: die anderen Geraete ziehen nach.
  ///
  /// `nur` NENNT, WAS SICH GEAENDERT HAT. Der ganze Kontakt reist mit (fehlt er
  /// drueben, entsteht er so), aber uebernommen wird nur das Genannte: sonst
  /// loeschte ein Anheften am Rechner den Namen, den das Telefon derweil ohne
  /// Netz vergeben hat.
  void _meldeAenderung(String chat, List<String> nur) {
    if (chat == myId || nur.isEmpty) return;
    final felder = [for (final f in nur) '$f:$chat'];
    if (_istGruppe(chat)) {
      final g = _chats?.gruppe(chat);
      if (g != null) {
        _sagEigenen({'a': 'aenderung', 'nur': nur, 'g': [_gruppeAlsJson(g)]},
            felder: felder);
      }
      return;
    }
    final k = _chats?.kontakt(chat);
    if (k != null) {
      _sagEigenen({'a': 'aenderung', 'nur': nur, 'k': [_kontaktAlsJson(k)]},
          felder: felder);
    }
  }

  // ═══════════════════════════════════════════════════════════════ Eingang

  /// Nur von der EIGENEN Adresse gerufen (_nimmUmschlagJetzt).
  void _nimmAbgleich(Payload p, int vonGeraet, BitdmSignalStore store) {
    final Object? j = jsonDecode(p.text);
    if (j is! Map) return;
    final wann = p.sentAt;
    switch (j['a']) {
      case 'bitte':
        unawaited(_schickeStand(vonGeraet, nurGruppen: j['w'] == 'gruppen'));
        return;
      case 'stand':
        _nimmStand(j, store, wann);
        final i = j['i'];
        final s = j['s'];
        if (i is int && s is int && i >= s - 1) _setzeMeta('abgleich', 'fertig');
      case 'aenderung':
        final nur = j['nur'];
        _nimmStand(j, store, wann,
            nur: {if (nur is List) ...nur.whereType<String>()});
      case 'abgelehnt':
        _nimmAblehnungVonNebenan(j['i'], wann);
      case 'sperre':
        final adresse = j['i'];
        if (adresse is! String) return;
        if (j['an'] == 1) {
          final n = j['n'];
          _nimmSperreVonNebenan(adresse, wann, n is String ? n : null);
        } else {
          final k = j['k'];
          _nimmFreigabeVonNebenan(adresse, wann, k is Map ? k : null);
        }
      case 'gelesen':
        final c = j['c'];
        if (c is Map) _nimmGelesen(c.cast<String, Object?>());
      case 'geraetename':
        final k = j['k'];
        final n = j['n'];
        if (k is String && _giltNoch('d:$k', wann)) {
          _merkeGeraetename(k, n is String ? n : null);
        }
        _meldeGeraete();
      default:
        // Eine spaetere Fassung.
        return;
    }
    if (!_abgleich.wechsel.isClosed) _abgleich.wechsel.add(null);
  }

  /// [nur] null: der ganze Stand beim Koppeln — er ergaenzt, was fehlt, und
  /// ueberschreibt nichts.
  void _nimmStand(Map<Object?, Object?> j, BitdmSignalStore store, DateTime wann,
      {Set<String>? nur}) {
    Iterable<Map<Object?, Object?>> liste(String k) =>
        j[k] is List ? (j[k] as List).whereType<Map<Object?, Object?>>() : const [];
    for (final b in liste('b')) {
      final a = b['a'];
      final t = b['t'];
      final n = b['n'];
      if (a is String && t is int) {
        _nimmSperreVonNebenan(
            a, _zeitAus(t), n is String ? n : null);
      }
    }
    for (final z in liste('z')) {
      if (z case {'a': final String a, 'v': final int v, 'b': final int b}
          when _taugtAlsFremde(a)) {
        _merkeSperrzeit(a, _zeitAus(v), _zeitAus(b), gebracht: true);
      }
    }
    for (final k in liste('k')) {
      _nimmKontaktVonNebenan(k, wann, nur: nur);
    }
    for (final g in liste('g')) {
      _nimmGruppeVonNebenan(g, store, wann, nur: nur);
    }
    final namen = _geraetenamen();
    for (final d in liste('d')) {
      final k = d['k'];
      final n = d['n'];
      if (k is String && n is String && !namen.containsKey(k)) {
        _merkeGeraetename(k, n);
      }
    }
  }

  static DateTime _zeitAus(int ms) {
    final jetzt = DateTime.now().toUtc();
    if (ms < 0 || ms > jetzt.millisecondsSinceEpoch) return jetzt;
    return DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
  }

  static int? _fristAus(Object? f) =>
      f is int && f >= 0 && f <= 365 * 24 * 3600 ? f : null;

  bool _taugtAlsFremde(String a) =>
      a != myId && BitdmAddress.normalize(a) == a && BitdmAddress.isValid(a);

  void _nimmKontaktVonNebenan(Map<Object?, Object?> j, DateTime wann,
      {Set<String>? nur}) {
    final chats = _chats!;
    final id = j['i'];
    if (id is! String || !_taugtAlsFremde(id) || chats.istBlockiert(id)) return;
    final zustand = switch (j['z']) {
      'a' => ContactState.active,
      'o' => ContactState.outgoingPending,
      'e' => ContactState.incomingPending,
      _ => null,
    };
    if (zustand == null) return;
    // NICHTS NEUES DARIN, dann auch kein neuer Kontakt: eine Wiederholung
    // brachte sonst einen zurueck, den man hier inzwischen entfernt hat.
    final gilt = {for (final f in nur ?? const <String>{}) if (_giltNoch('$f:$id', wann)) f};
    if (nur != null && gilt.isEmpty) return;
    final name = Spitzname.bereinigt(j['n']);
    final alt = chats.kontakt(id);
    if (alt == null) {
      final t = j['t'];
      chats.speichereKontakt(Contact(
        id: id,
        displayName: name,
        addedAt: _zeitAus(t is int ? t : -1),
        state: zustand,
        fristSekunden: _fristAus(j['f']),
        angeheftet: j['p'] == 1,
        archiviert: j['r'] == 1,
      ));
      if (j['u'] == 1) chats.lasseAnfrageRuhen(id);
      return;
    }
    // DER ZUSTAND GEHT NUR VORWAERTS: angenommen bleibt angenommen, auch wenn
    // das andere Geraet die Zusage noch nicht kennt.
    var neu = alt.state != ContactState.active && zustand == ContactState.active
        ? alt.copyWith(state: ContactState.active)
        : alt;
    neu = nur == null
        ? neu.copyWith(displayName: neu.displayName ?? name)
        : neu.copyWith(
            displayName: gilt.contains('n') ? name : neu.displayName,
            fristSekunden:
                gilt.contains('f') ? _fristAus(j['f']) : neu.fristSekunden,
            angeheftet: gilt.contains('p') ? j['p'] == 1 : null,
            archiviert: gilt.contains('r') ? j['r'] == 1 : null);
    chats.speichereKontakt(neu);
  }

  void _nimmGruppeVonNebenan(
      Map<Object?, Object?> j, BitdmSignalStore store, DateTime wann,
      {Set<String>? nur}) {
    final chats = _chats!;
    final id = j['i'];
    final s = j['s'];
    if (id is! String || s is! String) return;
    final stand = Gruppe.lies(id, s, adresseTaugt: BitdmAddress.isValid);
    if (stand == null) return;
    final alt = chats.gruppe(id);
    if (alt == null) {
      // NICHT NUR VOM ADMIN wie bei [_nimmGruppenStand]: es ist die Liste, die
      // MEIN anderes Geraet vom Admin bekommen hat. Wer dort schreibt, wird
      // weiter gegen sie geprueft.
      chats.speichereGruppe(
          stand.copyWith(
            aktiv: j['x'] != 1 && stand.mitglieder.contains(myId),
            verlassen: j['w'] == 1,
            fristSekunden: _fristAus(j['f']),
            angeheftet: j['p'] == 1,
            archiviert: j['r'] == 1,
          ),
          store: store);
      _gruppenWechsel.add(id);
      for (final wer in chats.nimmVerpasst(id)) {
        if (stand.mitglieder.contains(wer)) _fordereNach(wer, id);
      }
      _spieleGruppenpostNach(id, store);
      return;
    }
    var neu = alt;
    if (!alt.verlassen && j['w'] == 1 && stand.version >= alt.version) {
      // DORT AUSGETRETEN, waehrend dieses Geraet abgemeldet war. Die Fassung
      // steigt beim Austritt nicht; ohne diesen Zweig hielte es sich weiter
      // fuer ein Mitglied und schriebe ins Leere.
      neu = neu.copyWith(
          admin: stand.admin,
          mitglieder: stand.mitglieder,
          version: stand.version,
          aktiv: false,
          verlassen: true,
          aufgenommen: stand.aufgenommen);
    } else if (!alt.verlassen && stand.version > alt.version) {
      neu = neu.copyWith(
          name: stand.name,
          admin: stand.admin,
          mitglieder: stand.mitglieder,
          version: stand.version,
          aktiv: j['x'] != 1 && stand.mitglieder.contains(myId),
          aufgenommen: stand.aufgenommen);
    }
    final gilt = {for (final f in nur ?? const <String>{}) if (_giltNoch('$f:$id', wann)) f};
    if (gilt.isNotEmpty) {
      neu = neu.copyWith(
          fristSekunden:
              gilt.contains('f') ? _fristAus(j['f']) : neu.fristSekunden,
          angeheftet: gilt.contains('p') ? j['p'] == 1 : null,
          archiviert: gilt.contains('r') ? j['r'] == 1 : null);
    }
    if (identical(neu, alt)) return;
    chats.speichereGruppe(neu, store: store);
    if (neu.version != alt.version) _merkeAenderung(alt, neu);
    _gruppenWechsel.add(id);
  }

  /// Dieselbe Anfrage wurde auf einem anderen Geraet abgelehnt.
  ///
  /// NUR EINE OFFENE, und nur eine, die VOR der Absage gestellt wurde: fragt
  /// die Person danach noch einmal, ist das eine neue Anfrage. Gemessen an der
  /// Zeit der Anfrage selbst ([_istSchonAbgelehnt]), nicht an ihrer Ankunft:
  /// war dieses Geraet aus, kommen beide erst Stunden spaeter zusammen an.
  void _nimmAblehnungVonNebenan(Object? id, DateTime wann) {
    final chats = _chats!;
    if (id is! String || !_giltNoch('a:$id', wann)) return;
    final k = chats.kontakt(id);
    if (k == null || k.state != ContactState.incomingPending) return;
    final gestellt =
        _standzeiten()['e:$id'] ?? k.addedAt.toUtc().millisecondsSinceEpoch;
    if (gestellt > wann.millisecondsSinceEpoch) return;
    unawaited(_loescheDateien(chats.entferneKontakt(id).dateien));
    _nahGeheimnisse.remove(id);
    _contacts.add(ContactEvent(
        type: ContactEventType.removed, contactId: id, at: DateTime.now().toUtc()));
  }

  /// Ob diese Anfrage auf einem anderen eigenen Geraet schon abgelehnt ist —
  /// die Absage kann VOR ihr eintreffen, denn jeder Absender hat seine eigene
  /// Reihe. Sonst wird gemerkt, wann sie gestellt wurde.
  bool _istSchonAbgelehnt(String von, Payload p, BitdmSignalStore store) {
    if (p.kind != PayloadKind.contactRequest &&
        p.kind != PayloadKind.text &&
        p.kind != PayloadKind.anhang &&
        p.kind != PayloadKind.umfrage) {
      return false;
    }
    final k = _chats!.kontakt(von);
    if (k != null && k.state != ContactState.incomingPending) return false;
    if (!_hatEigeneGeraete(store)) return false;
    final alle = _standzeiten();
    final ms = min(p.sentAt.toUtc().millisecondsSinceEpoch,
        DateTime.now().toUtc().millisecondsSinceEpoch);
    if (k == null && ms <= (alle['a:$von'] ?? -1)) return true;
    if (ms > (alle['e:$von'] ?? -1)) _merkeStandzeiten({'e:$von': ms});
    return false;
  }

  // ═══════════════════════════════════════════ Von wann bis wann jemand gesperrt war
  //
  // WAS IN EINER BLOCKADE KAM, BLEIBT VERWORFEN — auch auf einem Geraet, das
  // erst danach dazukommt. Der Absender hat es noch als "gesendet" und reicht
  // es einem neuen Geraet nach (nachreichen.dart); dort war die Sperre laengst
  // aufgehoben, es erschien, und er sah "Gelesen" (Nachpruefung r13 vom
  // 22.12.2026). Deshalb reist die Zeit der Sperre beim Koppeln mit.
  //
  // NUR DAS NEUE GERAET ([gebracht]) misst daran. Auf den alten wurde schon
  // verworfen, was kam; dort koennte eine falsch gehende Uhr des Absenders
  // nur noch etwas treffen, das gelten soll.

  List<({String adresse, int von, int bis, bool gebracht})> _sperrzeiten() {
    try {
      final j = jsonDecode(_db?.meta('sperrzeiten') ?? '[]');
      return [
        if (j is List)
          for (final e in j)
            if (e case {'a': final String a, 'v': final int v, 'b': final int b})
              (adresse: a, von: v, bis: b, gebracht: e['g'] == 1),
      ];
    } on FormatException {
      return const [];
    }
  }

  /// Aelteres als vierzehn Tage reicht niemand mehr nach.
  void _merkeSperrzeit(String adresse, DateTime von, DateTime bis,
      {bool gebracht = false}) {
    final ab = DateTime.now()
        .toUtc()
        .subtract(RealMessengerCore.nachzueglerFrist)
        .millisecondsSinceEpoch;
    final neu = (
      adresse: adresse,
      von: von.toUtc().millisecondsSinceEpoch,
      bis: bis.toUtc().millisecondsSinceEpoch,
      gebracht: gebracht,
    );
    final alle = {..._sperrzeiten(), neu}.where((e) => e.bis >= ab);
    _setzeMeta(
        'sperrzeiten',
        jsonEncode([
          for (final e in alle)
            {'a': e.adresse, 'v': e.von, 'b': e.bis, if (e.gebracht) 'g': 1},
        ]));
  }

  /// Hebt eine Sperre auf und merkt sich, wie lange sie galt.
  void _gibFrei(String adresse, DateTime bis) {
    final b = _chats!.blockierte().where((x) => x.adresse == adresse).firstOrNull;
    if (b != null) _merkeSperrzeit(adresse, b.seit, bis);
    _chats!.hebeBlockierungAuf(adresse);
  }

  /// Ob [p] geschrieben wurde, als [von] auf den anderen Geraeten gesperrt war.
  bool _fielInSperre(String von, Payload p) {
    final ms = p.sentAt.toUtc().millisecondsSinceEpoch;
    return _sperrzeiten().any((e) =>
        e.gebracht && e.adresse == von && ms >= e.von && ms <= e.bis);
  }

  void _nimmSperreVonNebenan(String adresse, DateTime seit, String? name) {
    final chats = _chats!;
    if (!_taugtAlsFremde(adresse) || !_giltNoch('s:$adresse', seit)) return;
    if (chats.istBlockiert(adresse)) return;
    final k = chats.kontakt(adresse);
    chats.blockiere(BlockierteAdresse(
        adresse: adresse,
        seit: seit,
        name: k?.displayName ?? Spitzname.bereinigt(name)));
    // DER VERLAUF BLEIBT HIER STEHEN (Kopf dieser Datei). Eine offene Anfrage
    // dagegen ist damit beantwortet.
    if (k != null && k.state != ContactState.active) {
      unawaited(_loescheDateien(chats.entferneKontakt(adresse).dateien));
    }
    _nahGeheimnisse.remove(adresse);
  }

  /// [kontakt]: der Kontakt, wie er nebenan steht. Wer HIER blockiert hat, hat
  /// ihn hier geloescht; ohne ihn meldete sich die Person als Fremde.
  void _nimmFreigabeVonNebenan(
      String adresse, DateTime wann, Map<Object?, Object?>? kontakt) {
    final chats = _chats!;
    final b = chats.blockierte().where((x) => x.adresse == adresse).firstOrNull;
    // Danach hier neu blockiert? Dann gilt das Neuere.
    if (!_giltNoch('s:$adresse', wann) || (b?.seit.isAfter(wann) ?? false)) {
      return;
    }
    _gibFrei(adresse, wann);
    if (kontakt != null && kontakt['i'] == adresse) {
      _nimmKontaktVonNebenan(kontakt, wann);
    }
  }

  // ═══════════════════════════════════════════════════════════════ Gelesen

  /// VOR dem Merken hier gerufen ([markRead]): nur wenn wirklich etwas
  /// ungelesen war, erfahren es die anderen Geraete.
  void _merkeGelesenFuerEigene(String chat) {
    final store = _store;
    final db = _db;
    if (store == null || db == null || _bekannteGeraete(store, myId).isEmpty) {
      return;
    }
    final r = db.raw.select(
        'SELECT sender_id, id FROM messages WHERE chat_id = ?1 AND is_mine = 0 '
        'AND seq > COALESCE((SELECT bis_seq FROM gelesen WHERE chat_id = ?1), 0) '
        'ORDER BY seq DESC LIMIT 1',
        [chat]);
    if (r.isEmpty) return;
    _setzeMeta(
        'gelesen_offen',
        jsonEncode({
          ..._gelesenOffen(),
          chat: [r.first['sender_id'], r.first['id']],
        }));
    _planeGelesen();
  }

  /// GESAMMELT UND VERZOEGERT: wer durch fuenf Chats blaettert, schickt eine
  /// Meldung, und der Zeitpunkt verraet dem Relay nicht den Griff zum Geraet.
  void _planeGelesen() => _abgleich.gelesenWecker ??= Timer(
      const Duration(seconds: 1) + quittungsVerzug(),
      () => unawaited(_schickeGelesen()));

  /// Was hier gelesen ist und die anderen Geraete noch nicht wissen: Chat →
  /// [Absender, Kennung] der neuesten Nachricht.
  ///
  /// IN DER DATENBANK, je Chat ein Eintrag. Am Telefon ist es der Normalfall,
  /// kurz zu lesen und es wegzulegen — da ist die Verzoegerung unten noch nicht
  /// um. Bis zur Gegenpruefung am 22.12.2026 stand es nur im Speicher, und der
  /// andere blieb bei "1 ungelesen".
  Map<String, Object?> _gelesenOffen() {
    try {
      final j = jsonDecode(_db?.meta('gelesen_offen') ?? '{}');
      return j is Map<String, Object?> ? j : {};
    } on FormatException {
      return {};
    }
  }

  /// Nicht ueber den Ausgang: der Lesestand ist beim naechsten Lesen ueberholt.
  /// Ohne Leitung wartet er bis zum naechsten Verbinden.
  Future<void> _schickeGelesen() async {
    _abgleich.gelesenWecker?.cancel();
    _abgleich.gelesenWecker = null;
    final store = _store;
    if (store == null || !_relayOffen) return;
    // In Stuecken: nach langem Lesen ohne Netz waere es sonst zu gross fuer
    // eine Nachricht.
    final jetzt = Map.fromEntries(_gelesenOffen().entries.take(80));
    if (jetzt.isEmpty) return;
    final s = await _anEigene(
        store, _abgleichNutzlast({'a': 'gelesen', 'c': jetzt}));
    if (s.draussen.isEmpty || !identical(_store, store)) return;
    // Was waehrend des Sendens dazukam, bleibt stehen.
    final rest = _gelesenOffen()
      ..removeWhere((chat, w) => jsonEncode(w) == jsonEncode(jetzt[chat]));
    _setzeMeta('gelesen_offen', jsonEncode(rest));
    if (rest.isNotEmpty) _planeGelesen();
  }

  void _nimmGelesen(Map<String, Object?> chats, {bool nochmal = true}) {
    final db = _db;
    if (db == null) return;
    final fehlt = <String, Object?>{};
    for (final e in chats.entries) {
      final w = e.value;
      if (w is! List || w.length != 2 || w[0] is! String || w[1] is! String) {
        continue;
      }
      // NACH DER KENNUNG, nicht nach der Stelle: jedes Geraet zaehlt seinen
      // Verlauf selbst.
      final r = db.raw.select(
          'SELECT seq FROM messages WHERE chat_id = ? AND sender_id = ? AND id = ?',
          [e.key, w[0], w[1]]);
      if (r.isEmpty) {
        fehlt[e.key] = w;
        continue;
      }
      db.transaction((raw) => raw.execute(
          'INSERT INTO gelesen (chat_id, bis_seq) VALUES (?,?) '
          'ON CONFLICT(chat_id) DO UPDATE SET bis_seq = MAX(bis_seq, excluded.bis_seq)',
          [e.key, r.first['seq']]));
    }
    // DIE NACHRICHT IST VIELLEICHT NOCH UNTERWEGS: nach langer Zeit offline
    // kommen beide zugleich, und jeder Absender hat seine eigene Reihe.
    if (fehlt.isEmpty || !nochmal) return;
    final store = _store;
    Timer(const Duration(seconds: 5), () {
      if (store == null || !identical(_store, store)) return;
      _nimmGelesen(fehlt, nochmal: false);
      if (!_abgleich.wechsel.isClosed) _abgleich.wechsel.add(null);
    });
  }

  // ═══════════════════════════════════════ Gruppenpost vor der Gruppe

  /// Eine Nachricht aus einer Gruppe, die dieses Geraet noch nicht kennt.
  ///
  /// Die Mitglieder schreiben einem neuen Geraet, sobald sie es in der Liste
  /// sehen — das kann vor dem Abgleich sein. Verworfen waere sie fuer immer
  /// weg: der Relay hat seinen Nachweis dann schon.
  void _hebeGruppenpostAuf(String von, Payload huelle, bool ueberNaehe) {
    final db = _db;
    if (db == null) return;
    // VON FREMDEN NUR, solange der Abgleich aussteht. Sonst fuellte jeder, der
    // eine Gruppenkennung erfindet, die Datenbank.
    if (von != myId &&
        ((_listeVon(myId)?.geraete.length ?? 1) < 2 ||
            db.meta('abgleich') == 'fertig')) {
      return;
    }
    final jetzt = DateTime.now().toUtc();
    final alle = db.raw.select(
        "SELECT key FROM meta WHERE key >= 'gruppenpost:' AND key < 'gruppenpost:~' "
        'ORDER BY key');
    // `gruppenpost:<Zeit>:<laufende Nummer>:<Gruppe>` — sortiert ist zugleich
    // die Reihenfolge, in der sie kamen.
    final weg = [
      for (final (i, r) in alle.indexed)
        if (i <= alle.length - _gruppenpostHoechstens ||
            jetzt.millisecondsSinceEpoch -
                    (int.tryParse((r['key'] as String).split(':')[1]) ?? 0) >
                RealMessengerCore.nachzueglerFrist.inMilliseconds)
          r['key'] as String,
    ];
    final nummer = '${_gruppenpostNummer = (_gruppenpostNummer + 1) % 1000000}'
        .padLeft(6, '0');
    db.transaction((raw) {
      for (final k in weg) {
        raw.execute('DELETE FROM meta WHERE key = ?', [k]);
      }
      raw.execute('INSERT OR REPLACE INTO meta (key, value) VALUES (?,?)', [
        'gruppenpost:${'${jetzt.millisecondsSinceEpoch}'.padLeft(15, '0')}:'
            '$nummer:${huelle.gruppe}',
        jsonEncode({
          'v': von,
          'b': base64.encode(huelle.toBytes()),
          if (ueberNaehe) 'n': 1,
        }),
      ]);
    });
  }

  /// Die Gruppe ist jetzt da: was auf sie wartete, kommt in den Verlauf.
  void _spieleGruppenpostNach(String gruppe, BitdmSignalStore store) {
    final db = _db;
    if (db == null) return;
    for (final r in db.raw.select(
        "SELECT key, value FROM meta WHERE key >= 'gruppenpost:' "
        "AND key < 'gruppenpost:~' ORDER BY key")) {
      final key = r['key'] as String;
      if (!key.endsWith(':$gruppe')) continue;
      try {
        final j = (jsonDecode(r['value'] as String) as Map).cast<String, Object?>();
        _nimmGruppe(j['v']! as String,
            Payload.fromBytes(base64.decode(j['b']! as String)), j['n'] == 1, store);
      } catch (e) {
        if (!RealMessengerCore._istFormatfehler(e)) rethrow;
      }
      _loescheMeta(key);
    }
  }

  // ═══════════════════════════════════════ Falscher Code, fremdes Geraet

  /// Wie oft auf den gezeigten Code eine Anfrage mit einem ANDEREN Code kam.
  int get falscheCodes => _abgleich.falscheCodes;

  void _beginneCodeWache() {
    final a = _abgleich;
    a.codeNachweise.clear();
    a.codeGrundlinie = false;
    a.falscheCodes = 0;
    // Wer den Code zeigt, erwartet das Geraet.
    a.neuesGeraet = null;
  }

  void _merkeFalscheCodes(List<Beitrittsanfrage> fremde) {
    final a = _abgleich;
    final schluessel = _infoSchluessel;
    var neu = 0;
    for (final f in fremde) {
      if (!a.codeNachweise.add(base64.encode(f.nachweis))) continue;
      // EINE VORSTELLUNG IST KEIN VERSUCH: das Geraet hat noch gar keinen Code.
      if (schluessel != null &&
          (GeraeteInfo.entschluessle(schluessel, f.info)?.vorstellung ?? false)) {
        continue;
      }
      neu++;
    }
    // WAS BEIM ERSTEN BLICK SCHON DALAG, galt einem frueheren Code.
    final erster = !a.codeGrundlinie;
    a.codeGrundlinie = true;
    if (erster || neu == 0) return;
    a.falscheCodes += neu;
    _meldeGeraete();
  }

  /// Ein Geraet mit den richtigen Woertern sagt den anderen, dass es da ist —
  /// einmal, sobald es merkt, dass es nicht in der Liste steht.
  ///
  /// WARUM: bis 22.12.2026 sah ein Dieb der zwoelf Woerter nach dem Eingeben
  /// nur "nicht bestaetigt", und der Besitzer erfuhr nichts davon. Jetzt fragt
  /// jedes Geraet der Liste: "Warst du das?" Wer die Woerter mit einem
  /// eigenen Programm benutzt, laesst das natuerlich weg.
  ///
  /// EINE GEWOEHNLICHE BEITRITTSANFRAGE mit einem Nachweis zu einem Code, den
  /// niemand kennt; der Relay lernt nichts Neues. Die richtige Anfrage mit
  /// Code ersetzt sie dort (gleiche Kennung).
  Future<void> _stelleDichVor(Geraeteliste liste) async {
    final a = _abgleich;
    final store = _store;
    final schluessel = _infoSchluessel;
    if (store == null || schluessel == null) return;
    final jetzt = DateTime.now();
    final zuletzt = a.vorgestellt;
    if (zuletzt != null && jetzt.difference(zuletzt) < _beitrittsFrist) return;
    a.vorgestellt = jetzt;
    try {
      final relay = _httpRelay();
      if (await _fragtSchon(relay, schluessel)) return;
      await _sorgeFuerFreieKennung(relay, liste);
      final gs = await _gibGeraeteschluessel();
      if (!identical(_store, store) ||
          _geraeteStand != ListenStand.beitrittNoetig) {
        return;
      }
      await relay.beantrageBeitritt(Beitrittsanfrage.unterschreibe(
        identitaet: store.identity,
        geraeteschluessel: gs,
        deviceId: geraetId,
        info: GeraeteInfo(_plattformName(), jetzt, vorstellung: true)
            .verschluessle(schluessel),
        code: Beitrittscode.neu(),
      ));
    } catch (_) {
      // Eine Hoeflichkeit; beitreten geht auch ohne.
    }
  }

  /// Ob von diesem Geraet schon eine Anfrage beim Relay liegt. Dann keine
  /// neue: sie ersetzte die alte.
  ///
  /// STEHT EIN CODE DARIN, WARTET DAS GERAET WEITER. Wer im Browser neu laedt
  /// oder die App beim Warten schliesst, hat den Code schon eingegeben, und
  /// er gilt noch. ABER NUR, WAS VON DER FRIST UEBRIG IST, und nicht nach
  /// "Abbrechen" ([brichBeitrittAb]).
  Future<bool> _fragtSchon(RelayClient relay, Uint8List schluessel) async {
    final eigener = _eigenerSchluesselOderNull();
    if (eigener == null) return false;
    for (final roh in await relay.holeBeitritte(myId)) {
      final Beitrittsanfrage a;
      try {
        a = Beitrittsanfrage.pruefe(roh, adresse: myId);
      } on GeraetelisteUngueltig {
        continue;
      }
      if (a.deviceId != geraetId || !_gleicheBytes(a.schluessel, eigener)) {
        continue;
      }
      final info = GeraeteInfo.entschluessle(schluessel, a.info);
      final nachweis = base64.encode(a.nachweis);
      final jetzt = DateTime.now();
      // Geht die Uhr jetzt anders, hoechstens die ganze Frist.
      final voll = jetzt.add(_beitrittsFrist);
      final rest = info?.seit.toLocal().add(_beitrittsFrist) ?? voll;
      if (!(info?.vorstellung ?? false) &&
          rest.isAfter(jetzt) &&
          _db?.meta(_beitrittAufgegeben) != nachweis &&
          _geraeteStand == ListenStand.beitrittNoetig) {
        _abgleich.wartetAuf = nachweis;
        _warteAufAufnahme(rest.isBefore(voll) ? rest : voll);
      }
      return true;
    }
    return false;
  }

  /// Ein Geraet mit meinen Woertern, dem hier gerade niemand einen Code zeigt.
  ///
  /// NICHT MEHR, WENN ES IN DER LISTE STEHT: bei drei Geraeten fragen alle, und
  /// eines antwortet. Die anderen warnten sonst weiter vor einem Geraet, das
  /// laengst dazugehoert.
  ({String schluessel, String? name})? get _fragendes {
    final n = _abgleich.neuesGeraet;
    if (n == null || _store == null) return null;
    // NUR, WER SELBST DAZUGEHOERT, kann einen Code zeigen. Ein abgemeldetes
    // Geraet fragte sonst nach dem, das es gerade abgemeldet hatte (r1).
    if (_geraeteStand != ListenStand.mitglied) return null;
    final da = _listeVon(myId)?.geraete ?? const <GeraeteEintrag>[];
    return da.any((e) => base64.encode(e.schluessel) == n.schluessel) ? null : n;
  }

  String? get neuesGeraetName => _fragendes?.name;
  bool get neuesGeraetDa => _fragendes != null;

  /// Der Nutzer hat die Frage beantwortet; dasselbe Geraet fragt nicht wieder.
  void vergissNeuesGeraet() {
    final n = _abgleich.neuesGeraet;
    if (n == null) return;
    _abgleich.abgewinkt.add(n.schluessel);
    _abgleich.neuesGeraet = null;
    _meldeGeraete();
  }

  Future<void> _pruefeFremdeAnfrage() async {
    final relay = _relay;
    if (relay == null || _store == null) return;
    if (_geraeteStand != ListenStand.mitglied) return;
    try {
      final liste = _eigeneListeOderNull();
      final schluessel = _infoSchluessel;
      if (liste == null || schluessel == null) return;
      final da = {for (final e in liste.geraete) base64.encode(e.schluessel)};
      for (final roh in await relay.holeBeitritte(myId)) {
        final Beitrittsanfrage a;
        try {
          a = Beitrittsanfrage.pruefe(roh, adresse: myId);
        } on GeraetelisteUngueltig {
          continue;
        }
        final k = base64.encode(a.schluessel);
        if (da.contains(k)) continue;
        await _sagCodeIstZu(relay, liste, a);
        if (_abgleich.abgewinkt.contains(k)) continue;
        if (_hinzufuegeCode != null) return;
        _abgleich.neuesGeraet = (
          schluessel: k,
          name: GeraeteInfo.entschluessle(schluessel, a.info)?.name,
        );
        _meldeGeraete();
        return;
      }
    } catch (_) {
      // Beim naechsten Hinweis des Relays.
    }
  }

  /// Fragt jemand mit GENAU DEM CODE, dessen Fenster hier zuging, erfaehrt er es
  /// gleich. Bis 25.12.2026 wartete das neue Geraet, bis nach 20 Sekunden ein
  /// allgemeiner Hinweis kam.
  ///
  /// OHNE NEUES BEIM RELAY: eine Beitrittsanfrage mit der Kennung des neuen
  /// Geraets, aber mit dem Schluessel DIESES Geraets. Sie ersetzt dort die
  /// Anfrage, und nur ein Geraet der Liste kann sie unterschreiben. Als
  /// Vorstellung zaehlt sie nirgends als falscher Code, und wer in der Liste
  /// steht, loest auf den anderen Geraeten keine Frage aus, auch nicht in
  /// aelteren Fassungen.
  ///
  /// EIN FALSCHER CODE BLEIBT OHNE ANTWORT, wie bisher.
  Future<void> _sagCodeIstZu(
      RelayClient relay, Geraeteliste liste, Beitrittsanfrage a) async {
    final g = _abgleich.geschlossen;
    final store = _store, schluessel = _infoSchluessel;
    // Wird es in diesem Augenblick noch aufgenommen, gibt es nichts abzusagen.
    if (g == null || store == null || schluessel == null || _pruefeLaeuft) return;
    if (DateTime.now().isAfter(g.bis)) return _abgleich.vergissGeschlossen();
    if (!a.passtZu(g.code) || liste.kennungen.contains(a.deviceId)) return;
    try {
      await relay.beantrageBeitritt(Beitrittsanfrage.unterschreibe(
        identitaet: store.identity,
        geraeteschluessel: await _gibGeraeteschluessel(),
        deviceId: a.deviceId,
        info: GeraeteInfo(_plattformName(), DateTime.now(), vorstellung: true)
            .verschluessle(schluessel),
        code: Beitrittscode.neu(),
      ));
    } catch (_) {
      // Eine Hoeflichkeit: ohne sie kommt drueben der allgemeine Hinweis.
    }
  }

  /// Ob ein Geraet der Liste auf die eigene Anfrage so geantwortet hat.
  Future<bool> _codeIstZu(RelayClient relay, Geraeteliste liste) async {
    for (final roh in await relay.holeBeitritte(myId)) {
      try {
        final a = Beitrittsanfrage.pruefe(roh, adresse: myId);
        if (a.deviceId == geraetId &&
            liste.geraete.any((e) => _gleicheBytes(e.schluessel, a.schluessel))) {
          return true;
        }
      } on GeraetelisteUngueltig {
        continue;
      }
    }
    return false;
  }

  // ═══════════════════════════════════════════════════════ Namen der Geraete

  /// Geraeteschluessel (base64) -> der Name, den der Nutzer vergeben hat.
  ///
  /// NICHT IN DER SIGNIERTEN LISTE, obwohl deren Info verschluesselt ist: eine
  /// Umbenennung waere eine neue Epoche und ginge an alle Kontakte hinaus.
  Map<String, String> _geraetenamen() {
    try {
      final j = jsonDecode(_db?.meta('geraetenamen') ?? '{}');
      return {
        if (j is Map)
          for (final e in j.entries)
            if (e.key is String && e.value is String)
              e.key as String: e.value as String,
      };
    } on FormatException {
      return {};
    }
  }

  void _merkeGeraetename(String schluessel, String? name) {
    final liste = _listeVon(myId);
    // NUR GERAETE DER LISTE: abgemeldete fallen hier zugleich heraus.
    final da = {
      if (liste != null)
        for (final e in liste.geraete) base64.encode(e.schluessel),
    };
    final alle = _geraetenamen()..removeWhere((k, _) => !da.contains(k));
    final rein = Spitzname.bereinigt(name);
    if (rein == null) {
      alle.remove(schluessel);
    } else if (da.contains(schluessel)) {
      alle[schluessel] = rein;
    }
    _setzeMeta('geraetenamen', jsonEncode(alle));
  }

  /// Gibt dem eigenen Geraet [id] einen Namen; null nimmt ihn zurueck. Die
  /// anderen eigenen Geraete erfahren ihn, sonst niemand.
  Future<void> benenneGeraet(int id, String? name) async {
    if (_store == null) throw const NotInitializedException();
    final e = _listeVon(myId)?.geraete.where((x) => x.id == id).firstOrNull;
    if (e == null) return;
    final k = base64.encode(e.schluessel);
    _merkeGeraetename(k, name);
    _sagEigenen({'a': 'geraetename', 'k': k, 'n': ?Spitzname.bereinigt(name)},
        felder: ['d:$k']);
    _meldeGeraete();
  }
}

int _gruppenpostNummer = 0;
