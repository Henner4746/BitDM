// fake_messenger_core.dart
//
// In-memory reference implementation of MessengerCore. NO crypto, NO network.
// This is the BEHAVIOURAL SPEC: RealMessengerCore must look like this from the
// UI's point of view (same call order, same streams, same timing feel).
//
// Person A develops the UI against this. Person B mirrors these behaviours.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'anhang/abbruch.dart';
import 'fern_codewort.dart';
import 'messenger_core.dart'; // re-exports models.dart + errors.dart
import 'suchwort.dart';

class FakeMessengerCore implements MessengerCore {
  // Demo addresses (placeholders). Real address ENCODING is Person B's call —
  // see DECISIONS.md ("Adressierungsmodell").
  static const _me = 'bitdmDEMOme2f7k9x3q4tvb8hrsj3nc5wdy6zfmq2lx';
  static const _c1 = 'bitdmDEMOalice7qp2m9x4tvb8hrsj3nc5wdy6zfmq2lx';
  static const _c2 = 'bitdmDEMObob4rb9nkm3jwd7xlp2qcv8hfy5ztb8vqd';
  static const _c3 = 'bitdmDEMOcarol9hc4lpm8xkv2wrt6ndb3jqy7fszm4kp';

  String _myId = '';
  bool _init = false;
  ConnectionState _conn = ConnectionState.disconnected;

  final _contacts = <String, Contact>{};
  final _msgs = <String, List<Message>>{};
  int _seq = 0;

  final _incoming = StreamController<Message>.broadcast();
  final _status = StreamController<MessageStatusUpdate>.broadcast();
  final _connCtl = StreamController<ConnectionState>.broadcast();
  final _contactCtl = StreamController<ContactEvent>.broadcast();
  final _anhangStandCtl = StreamController<AnhangFortschritt>.broadcast();
  final _anhangWechselCtl = StreamController<AnhangEintrag>.broadcast();
  final _verlaufCtl = StreamController<String>.broadcast();

  /// chatId -> messageId -> wer -> Zeichen
  final _reaktionen = <String, Map<String, Reaktionen>>{};

  /// chatId -> messageId -> Eintrag
  final _anhaenge = <String, Map<String, AnhangEintrag>>{};

  DateTime get _now => DateTime.now().toUtc();
  String _nextId() => 'm${_seq++}-${_now.microsecondsSinceEpoch}';

  @override
  bool get isInitialized => _init;

  @override
  String get myId {
    if (!_init) throw const NotInitializedException();
    return _myId;
  }

  @override
  bool get hasIdentity => _hasIdentity;

  /// Set this before [initialize] to simulate a returning user (identity
  /// already on the device) instead of a first launch.
  bool simulateExistingIdentity = false;

  bool _hasIdentity = false;
  List<String> _phrase = const [];

  @override
  Future<bool> initialize() async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    _hasIdentity = simulateExistingIdentity;
    if (_hasIdentity) {
      _phrase = _demoPhrase;
      _adoptIdentity();
    }
    return _hasIdentity;
  }

  @override
  Future<List<String>> createIdentity() async {
    if (_hasIdentity) {
      throw StateError('identity already exists — call initialize() first');
    }
    await Future<void>.delayed(const Duration(milliseconds: 400));
    _phrase = _demoPhrase;
    _hasIdentity = true;
    _adoptIdentity();
    return List.unmodifiable(_phrase);
  }

  @override
  Future<String> restoreIdentity(List<String> words) async {
    if (_hasIdentity) {
      throw StateError('identity already exists — call initialize() first');
    }
    if (!isValidRecoveryPhrase(words)) {
      throw const InvalidRecoveryPhraseException();
    }
    await Future<void>.delayed(const Duration(milliseconds: 600));
    _phrase = List.of(words);
    _hasIdentity = true;
    _adoptIdentity();
    return _myId;
  }

  @override
  bool isValidRecoveryPhrase(List<String> words) {
    // The fake has no wordlist and no checksum — it only mimics the SHAPE of
    // the check so the UI can wire up live validation. The real core verifies
    // against the BIP39 wordlist and checksum.
    return words.length == kRecoveryPhraseWords &&
        words.every((w) => RegExp(r'^[a-z]{3,8}$').hasMatch(w));
  }

  @override
  Future<List<String>> getRecoveryPhrase() async {
    if (!_init) throw const NotInitializedException();
    return List.unmodifiable(_phrase);
  }

  /// Demo phrase — a real BIP39 phrase so the UI can be laid out against
  /// realistic word lengths. Never used for anything but display.
  static const _demoPhrase = [
    'abandon', 'abandon', 'abandon', 'abandon', 'abandon', 'abandon',
    'abandon', 'abandon', 'abandon', 'abandon', 'abandon', 'about',
  ];

  /// Populates the demo state once an identity exists, whichever way it came.
  void _adoptIdentity() {
    _myId = _me;
    final t = _now;
    _contacts[_c1] = Contact(id: _c1, addedAt: t);
    _contacts[_c2] = Contact(id: _c2, addedAt: t);
    _msgs[_c1] = [
      Message(id: _nextId(), chatId: _c1, senderId: _c1, text: 'Did you get the file?', isMine: false, timestamp: t, status: MessageStatus.delivered),
      Message(id: _nextId(), chatId: _c1, senderId: _me, text: 'Yes, everything arrived.', isMine: true, timestamp: t, status: MessageStatus.read),
    ];
    _msgs[_c2] = [];
    _init = true;
  }

  @override
  bool isValidAddress(String address) {
    final a = address.trim().replaceAll(RegExp(r'[\s-]'), '');
    return a.length >= 24 && RegExp(r'^[A-Za-z0-9]+$').hasMatch(a);
  }

  @override
  Future<void> connect() async {
    if (!_init) throw const NotInitializedException();
    _setConn(ConnectionState.connecting);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    _setConn(ConnectionState.online);
    // simulate an inbound contact request shortly after connecting
    Timer(const Duration(milliseconds: 900), () {
      // Eine blockierte Adresse fragt nicht noch einmal an — wie im echten
      // Kern, der ihre Anfrage still verwirft.
      if (_contactCtl.isClosed || _blockiert.containsKey(_c3)) return;
      // Nur einmal: eine zweite Anfrage ersetzt auch im echten Kern keinen
      // Kontakt — sonst waeren Annahme und Name wieder weg.
      _contacts.putIfAbsent(_c3, () => Contact(id: _c3, addedAt: _now, state: ContactState.incomingPending));
      _contactCtl.add(ContactEvent(type: ContactEventType.incomingRequest, contactId: _c3, at: _now));
    });
  }

  void _setConn(ConnectionState c) {
    _conn = c;
    if (!_connCtl.isClosed) _connCtl.add(c);
  }

  @override
  Future<void> disconnect() async => _setConn(ConnectionState.disconnected);

  @override
  ConnectionState get connectionState => _conn;

  @override
  Stream<ConnectionState> get connectionStateChanges => _connCtl.stream;

  @override
  Future<List<Contact>> getContacts() async =>
      _contacts.values.toList()..sort((a, b) => b.addedAt.compareTo(a.addedAt));

  @override
  Future<Contact> addContact(String address, {String? displayName}) async {
    if (!_init) throw const NotInitializedException();
    if (!isValidAddress(address)) throw InvalidAddressException(address);
    final id = address.trim();
    // Wer eine blockierte Adresse selbst hinzufuegt, hebt die Blockierung auf.
    _blockiert.remove(id);
    // Derselbe Vertrag wie im echten Kern: eine wartende Anfrage wird
    // angenommen, jeder andere bekannte Kontakt bleibt, wie er ist.
    final vorhanden = _contacts[id];
    if (vorhanden?.state == ContactState.incomingPending) {
      await acceptRequest(id);
      return _contacts[id]!;
    }
    if (vorhanden != null) return vorhanden;
    final c = Contact(id: id, addedAt: _now, displayName: displayName, state: ContactState.outgoingPending);
    _contacts[id] = c;
    _msgs.putIfAbsent(id, () => []);
    // simulate the peer accepting after a moment
    Timer(const Duration(milliseconds: 1200), () {
      if (_contactCtl.isClosed || !_contacts.containsKey(id)) return;
      _contacts[id] = _contacts[id]!.copyWith(state: ContactState.active);
      _contactCtl.add(ContactEvent(type: ContactEventType.requestAccepted, contactId: id, at: _now));
    });
    return c;
  }

  @override
  Future<void> acceptRequest(String contactId) async {
    final c = _contacts[contactId];
    if (c == null) throw UnknownContactException(contactId);
    _contacts[contactId] = c.copyWith(state: ContactState.active);
    _msgs.putIfAbsent(contactId, () => []);
    _contactCtl.add(ContactEvent(type: ContactEventType.requestAccepted, contactId: contactId, at: _now));
  }

  @override
  Future<void> declineRequest(String contactId) async {
    _contacts.remove(contactId);
    _contactCtl.add(ContactEvent(type: ContactEventType.requestDeclined, contactId: contactId, at: _now));
  }

  @override
  Future<void> removeContact(String contactId) async {
    _contacts.remove(contactId);
    _vergissVertrauten(contactId);
    _msgs.remove(contactId);
    _contactCtl.add(ContactEvent(type: ContactEventType.removed, contactId: contactId, at: _now));
  }

  // ──────────────────────────────────────────────────────────── Blockieren

  /// Adresse -> Eintrag, in der Reihenfolge des Blockierens.
  final _blockiert = <String, BlockierteAdresse>{};

  @override
  Future<void> blockiere(String adresse) async {
    if (!_init) throw const NotInitializedException();
    final id = adresse.trim();
    if (!isValidAddress(id) || id == _myId) {
      throw InvalidAddressException(adresse);
    }
    _blockiert.putIfAbsent(
        id,
        () => BlockierteAdresse(
            adresse: id,
            seit: _now,
            name: _contacts[id]?.displayName ?? _mitgliedsNamen[id]));
    // Wie im echten Kern: der Kontakt samt Verlauf geht, eine Absage nicht.
    if (_contacts.remove(id) != null) {
      _vergissVertrauten(id);
      _msgs.remove(id);
      _contactCtl.add(ContactEvent(
          type: ContactEventType.removed, contactId: id, at: _now));
    }
  }

  @override
  Future<void> hebeBlockierungAuf(String adresse) async =>
      _blockiert.remove(adresse.trim());

  @override
  Future<List<BlockierteAdresse>> getBlockierte() async =>
      List.unmodifiable(_blockiert.values);

  @override
  Stream<ContactEvent> get contactEvents => _contactCtl.stream;

  @override
  Future<List<Message>> getMessages(String contactId, {int limit = 50, DateTime? before}) async {
    if (!_kennt(contactId)) throw UnknownContactException(contactId);
    final all = _msgs[contactId] ?? const <Message>[];
    return List<Message>.unmodifiable(all.length > limit ? all.sublist(all.length - limit) : all);
  }

  @override
  Future<Message> sendMessage(String contactId, String text,
      {String? antwortAuf,
      DateTime? um,
      bool geheim = false,
      bool weitergeleitet = false}) async {
    if (!_init) throw const NotInitializedException();
    if (!_kennt(contactId)) throw UnknownContactException(contactId);
    final bytes = utf8.encode(text).length;
    if (bytes > kMaxTextBytes) throw MessageTooLargeException(bytes, kMaxTextBytes);
    final geplant = um != null && um.isAfter(_now);
    final msg = Message(id: _nextId(), chatId: contactId, senderId: _myId, text: text, isMine: true, timestamp: geplant ? um.toUtc() : _now, status: MessageStatus.sending, antwortAuf: antwortAuf, geplantFuer: geplant ? um.toUtc() : null, weitergeleitet: weitergeleitet);
    _msgs.putIfAbsent(contactId, () => []).add(msg);
    final gruppe = _gruppen[contactId];
    if (gruppe != null) {
      _empfaenger['$contactId:${msg.id}'] = {...gruppe.mitglieder}..remove(_me);
    }
    // Eine geplante bleibt im Entwurfskern einfach liegen — es gibt keinen
    // Nachversand, der sie spaeter schicken koennte.
    if (geplant) return msg;
    // Notizen bekommen keine Antwort vom Entwurfskern — aber sofort "sent",
    // NOCH VOR DER RUECKKEHR, genau wie im echten Kern. Die Oberflaeche muss
    // mit einem Status zurechtkommen, der vor seiner Nachricht eintrifft.
    if (contactId == _me) {
      _emitStatus(contactId, msg.id, MessageStatus.sent);
      return msg;
    }
    Timer(const Duration(milliseconds: 250), () => _emitStatus(contactId, msg.id, MessageStatus.sent));
    Timer(const Duration(milliseconds: 700), () => _emitStatus(contactId, msg.id, MessageStatus.delivered));
    // fake inbound auto-reply so the UI sees incomingMessages
    Timer(const Duration(milliseconds: 1100), () {
      if (_incoming.isClosed) return;
      final reply = Message(id: _nextId(), chatId: contactId, senderId: contactId, text: 'Understood.', isMine: false, timestamp: _now, status: MessageStatus.delivered);
      _msgs.putIfAbsent(contactId, () => []).add(reply);
      _incoming.add(reply);
    });
    return msg;
  }

  // ──────────────────────────────────────────────────────────── Anhaenge
  //
  // Der Entwurfskern legt hier NICHTS an und laedt NICHTS hoch — es gibt
  // weder Netz noch Lager. Was er nachbildet, ist das ZEITVERHALTEN: dass
  // Fortschritt in Schritten kommt und ein Zustandswechsel gemeldet wird.
  // Genau daran haengt die Oberflaeche.

  @override
  Stream<AnhangFortschritt> get anhangFortschritt => _anhangStandCtl.stream;

  @override
  Stream<AnhangEintrag> get anhangAenderungen => _anhangWechselCtl.stream;

  @override
  Future<Map<String, AnhangEintrag>> getAnhaenge(String contactId) async {
    if (!_init) throw const NotInitializedException();
    // Eine eigene Karte, wie beim echten Kern (dort kommt sie frisch aus der
    // Datenbank): AppState schreibt Wechsel hinein.
    return Map.of(_anhaenge[contactId] ?? const {});
  }

  bool _anhangAbbruch = false;

  @override
  Future<void> brichAnhangVersandAb() async => _anhangAbbruch = true;

  final Set<String> _holenAbgebrochen = {};

  @override
  Future<void> brichAnhangHolenAb(String contactId, String messageId) async {
    if (_anhaenge[contactId]?[messageId]?.zustand == AnhangZustand.laedt) {
      _holenAbgebrochen.add(messageId);
    }
  }

  @override
  Future<Message> sendeAnhang(String contactId, File datei,
      {String? name,
      int? groesse,
      bool einmal = false,
      bool weitergeleitet = false}) async {
    if (!_init) throw const NotInitializedException();
    if (!_kennt(contactId)) {
      throw UnknownContactException(contactId);
    }
    final gr = groesse ?? await datei.length();
    final id = _nextId();
    final angezeigt = name ?? datei.uri.pathSegments.last;

    // In Schritten melden, nicht in einem Sprung. Ein Fortschrittsbalken, der
    // von 0 auf 100 springt, sieht in der Entwicklung richtig aus und auf dem
    // Geraet kaputt.
    _anhangAbbruch = false;
    for (var i = 1; i <= 5; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 60));
      if (_anhangAbbruch) throw const AnhangAbgebrochen();
      if (_anhangStandCtl.isClosed) break;
      _anhangStandCtl.add(AnhangFortschritt(
          messageId: id,
          chatId: contactId,
          fertigeBytes: gr * i ~/ 5,
          gesamtBytes: gr));
    }

    final msg = Message(
        id: id,
        chatId: contactId,
        senderId: _myId,
        text: angezeigt,
        kind: MessageKind.anhang,
        isMine: true,
        timestamp: _now,
        status: MessageStatus.sending,
        weitergeleitet: weitergeleitet);
    _msgs.putIfAbsent(contactId, () => []).add(msg);
    _anhaenge.putIfAbsent(contactId, () => {})[id] = AnhangEintrag(
        messageId: id,
        chatId: contactId,
        senderId: _myId,
        name: angezeigt,
        groesse: gr,
        zustand: AnhangZustand.da,
        pfad: einmal ? null : datei.path,
        einmal: einmal);
    Timer(const Duration(milliseconds: 250),
        () => _emitStatus(contactId, id, MessageStatus.sent));
    return msg;
  }

  @override
  Future<AnhangEintrag> holeAnhang(String contactId, String messageId) async {
    if (!_init) throw const NotInitializedException();
    final e = _anhaenge[contactId]?[messageId];
    if (e == null) throw StateError('kein Anhang zu $messageId');
    if (e.zustand == AnhangZustand.da) return e;

    _setzeAnhang(e.copyWith(zustand: AnhangZustand.laedt));
    _holenAbgebrochen.remove(messageId);
    for (var i = 1; i <= 5; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 60));
      if (_holenAbgebrochen.remove(messageId)) {
        _setzeAnhang(e.copyWith(zustand: AnhangZustand.angekuendigt));
        throw const AnhangAbgebrochen();
      }
      if (_anhangStandCtl.isClosed) break;
      _anhangStandCtl.add(AnhangFortschritt(
          messageId: messageId,
          chatId: contactId,
          fertigeBytes: e.groesse * i ~/ 5,
          gesamtBytes: e.groesse));
    }
    return _setzeAnhang(
        e.copyWith(zustand: AnhangZustand.da, pfad: '/erfunden/${e.name}'));
  }

  /// DIE ATTRAPPE VERSCHLUESSELT NICHTS: der Pfad ist schon der Klartext
  /// (beim eigenen Anhang die Quelldatei). Herausgegeben wird er deshalb
  /// unveraendert, und [gibAnhangFrei] loescht nichts — es waere sonst die
  /// Datei des Nutzers.
  @override
  Future<File> entschluesselterAnhang(String contactId, String messageId) async {
    if (!_init) throw const NotInitializedException();
    final e = _anhaenge[contactId]?[messageId];
    final pfad = e?.pfad;
    if (e == null || pfad == null || e.zustand != AnhangZustand.da) {
      throw StateError('kein Anhang zu $messageId');
    }
    return File(pfad);
  }

  @override
  Future<Uint8List> anhangInhalt(String contactId, String messageId,
      {int grenze = 20 * 1024 * 1024}) async {
    final f = await entschluesselterAnhang(contactId, messageId);
    if (await f.length() > grenze) throw RuheDateiZuGross(grenze);
    return f.readAsBytes();
  }

  @override
  Stream<Uint8List> anhangStuecke(String contactId, String messageId) async* {
    yield await (await entschluesselterAnhang(contactId, messageId)).readAsBytes();
  }

  @override
  Future<void> gibAnhangFrei(File datei) async {}

  AnhangEintrag _setzeAnhang(AnhangEintrag e) {
    _anhaenge.putIfAbsent(e.chatId, () => {})[e.messageId] = e;
    if (!_anhangWechselCtl.isClosed) _anhangWechselCtl.add(e);
    return e;
  }

  void _emitStatus(String chatId, String messageId, MessageStatus s) {
    if (_status.isClosed) return;
    final list = _msgs[chatId];
    if (list != null) {
      final i = list.indexWhere((m) => m.id == messageId);
      if (i >= 0) list[i] = list[i].copyWith(status: s);
    }
    _status.add(MessageStatusUpdate(messageId: messageId, chatId: chatId, status: s, at: _now));
  }

  @override
  Stream<Message> get incomingMessages => _incoming.stream;

  @override
  Stream<MessageStatusUpdate> get messageStatusUpdates => _status.stream;

  @override
  Future<void> markRead(String contactId) async {
    if (!_kennt(contactId)) throw UnknownContactException(contactId);
    // Keine Lesebestaetigung im Entwurf — aber die Zahl merkt er sich.
    _gelesenBis[contactId] = _msgs[contactId]?.length ?? 0;
  }

  @override
  Future<Set<String>> zugestelltAn(String gruppe, String messageId) async => const {};

  /// Wie im echten Kern: die Mitglieder im Augenblick des Sendens.
  final _empfaenger = <String, Set<String>>{};

  @override
  Future<Set<String>?> empfaengerVon(String gruppe, String messageId) async =>
      _empfaenger['$gruppe:$messageId'];

  /// Fuer Tests: wer die Gruppe noch nicht bestaetigt hat.
  final gruppenWartende = <String, Map<String, DateTime>>{};

  @override
  Future<Map<String, Map<String, DateTime>>> getGruppenWartende() async => {
        for (final e in gruppenWartende.entries) e.key: {...e.value},
      };

  Fernloeschung _fl = const Fernloeschung();

  /// Wie im echten Kern (chat_repository.dart, entferneKontakt).
  void _vergissVertrauten(String id) => _fl = _fl.copyWith(
      vertraute: [..._fl.vertraute]..remove(id),
      anfragen: {..._fl.anfragen}..remove(id));
  final _flCtl = StreamController<Fernloeschung>.broadcast();

  @override
  Future<Fernloeschung> getFernloeschung() async => _fl;
  @override
  Future<void> setzeFernloeschung(Fernloeschung f) async => _fl = f;
  @override
  Future<bool> sendeLoeschanfrage(String contactId) async =>
      connectionState == ConnectionState.online;
  @override
  Stream<Fernloeschung> get fernloeschungAusgeloest => _flCtl.stream;

  FernCodewort? _codewort;

  @override
  Future<bool> hatFernCodewort() async => _codewort != null;

  @override
  Future<void> setzeFernCodewort(String? wort) async =>
      _codewort = wort == null ? null : FernCodewort.aus(wort);

  /// Fuer Tests: der gespeicherte Eintrag (nur Salz und Hash).
  FernCodewort? get codewortFuerTest => _codewort;

  String? _neuesteFassung;
  final _fassungCtl = StreamController<String?>.broadcast();

  @override
  String? get neuesteFassung => _neuesteFassung;

  @override
  Stream<String?> get neuesteFassungGemeldet => _fassungCtl.stream;

  /// Fuer Tests: der Relay nennt bei der Anmeldung [fassung], oder keine.
  void simuliereNeuesteFassung(String? fassung) {
    _neuesteFassung = fassung;
    _fassungCtl.add(fassung);
  }

  /// Fuer Tests: eine Loeschanfrage kommt von [von] an.
  void simuliereLoeschanfrage(String von) {
    final nachher = _fl.nimmAnfrage(von, _now);
    if (_fl.faellig == null && nachher.faellig != null) {
      _fl = nachher;
      _flCtl.add(nachher);
    } else {
      _fl = nachher;
    }
  }

  List<Verteiler> _verteiler = const [];

  @override
  Future<List<Verteiler>> getVerteiler() async => _verteiler;

  @override
  Future<void> speichereVerteiler(List<Verteiler> liste) async => _verteiler = List.of(liste);

  final Map<String, Entwurf> _entwuerfe = {};

  @override
  Future<Map<String, Entwurf>> getEntwuerfe() async => Map.of(_entwuerfe);

  @override
  Future<void> speichereEntwurf(String contactId, Entwurf? entwurf) async =>
      entwurf == null ? _entwuerfe.remove(contactId) : _entwuerfe[contactId] = entwurf;

  @override
  Future<List<Message>> getGeplante(String contactId) async => [
        for (final m in _msgs[contactId] ?? const <Message>[])
          if (m.isMine && !m.widerrufen && m.status == MessageStatus.sending)
            if (m.geplantFuer?.isAfter(DateTime.now()) ?? false) m,
      ]..sort((a, b) => a.geplantFuer!.compareTo(b.geplantFuer!));

  @override
  Future<bool> verschiebeGeplante(
      String contactId, String messageId, DateTime? um) async {
    if ((await getGeplante(contactId)).every((m) => m.id != messageId)) return false;
    final i = _stelle(contactId, messageId);
    final m = _msgs[contactId]![i];
    _msgs[contactId]![i] = Message(
        id: m.id, chatId: m.chatId, senderId: m.senderId, text: m.text,
        isMine: true, timestamp: (um ?? DateTime.now()).toUtc(),
        geplantFuer: um?.toUtc(), antwortAuf: m.antwortAuf,
        status: um == null ? MessageStatus.sent : MessageStatus.sending);
    _verlaufCtl.add(contactId);
    return true;
  }

  @override
  Future<bool> loescheGeplante(String contactId, String messageId) async {
    if ((await getGeplante(contactId)).every((m) => m.id != messageId)) return false;
    await loescheFuerMich(contactId, messageId);
    return true;
  }

  ({int stelle, Message m})? _geloeschte;

  @override
  Future<bool> holeGeloeschteZurueck(String contactId, String messageId) async {
    final g = _geloeschte;
    if (g == null || g.m.id != messageId) return false;
    _geloeschte = null;
    _msgs[contactId]!.insert(g.stelle.clamp(0, _msgs[contactId]!.length), g.m);
    _verlaufCtl.add(contactId);
    return true;
  }

  @override
  Future<void> leereChat(String contactId) async {
    _msgs[contactId]?.clear();
    _reaktionen.remove(contactId);
    _verlaufCtl.add(contactId);
  }

  @override
  Future<void> verbraucheEinmal(String contactId, String messageId) async {
    final e = _anhaenge[contactId]?[messageId];
    if (e == null || !e.einmal) return;
    _anhaenge[contactId]![messageId] = AnhangEintrag(
        messageId: e.messageId, chatId: e.chatId, senderId: e.senderId,
        name: e.name, groesse: e.groesse, zustand: AnhangZustand.verbraucht,
        einmal: true);
    _verlaufCtl.add(contactId);
  }

  /// Je Unterhaltung: wie viele Nachrichten beim letzten [markRead] da waren.
  final Map<String, int> _gelesenBis = {};

  @override
  Future<Map<String, int>> ungelesenJeChat() async => {
        for (final e in _msgs.entries)
          if (e.value.skip(_gelesenBis[e.key] ?? 0).where((m) => !m.isMine && !m.widerrufen).isNotEmpty)
            e.key: e.value.skip(_gelesenBis[e.key] ?? 0).where((m) => !m.isMine && !m.widerrufen).length,
      };

  @override
  Future<bool> markiereUngelesen(String contactId) async {
    if (!_kennt(contactId)) throw UnknownContactException(contactId);
    final i = _msgs[contactId]?.lastIndexWhere((m) => !m.isMine && !m.widerrufen) ?? -1;
    if (i >= 0 && i < (_gelesenBis[contactId] ?? 0)) _gelesenBis[contactId] = i;
    return i >= 0;
  }

  @override
  Future<Map<String, ChatVorschau>> vorschauen() async {
    ChatVorschau vorschau(String id, DateTime seit) {
      final m = _msgs[id]
          ?.where((m) => !(m.geplantFuer?.isAfter(_now) ?? false))
          .lastOrNull;
      return ChatVorschau(nachricht: m, aktiv: m?.timestamp ?? seit);
    }

    return {
      for (final c in _contacts.values) c.id: vorschau(c.id, c.addedAt),
      for (final g in _gruppen.values)
        g.id: vorschau(g.id, _gruppeSeit[g.id] ?? _now),
    };
  }

  @override
  Future<SafetyNumber> getSafetyNumber(String contactId) async {
    if (!_contacts.containsKey(contactId)) throw UnknownContactException(contactId);
    // Deterministic 60-digit number from both ids. NOT cryptographic — demo only.
    final seed = ([_myId, contactId]..sort()).join('|');
    final sb = StringBuffer();
    var h = 0x811c9dc5;
    for (var i = 0; sb.length < 60; i++) {
      for (final code in utf8.encode('$seed$i')) {
        h = ((h ^ code) * 0x01000193) & 0xFFFFFFFF;
      }
      sb.write((h % 100000).toString().padLeft(5, '0'));
    }
    // Derselbe Aufbau wie im echten Kern, nur mit den Adressen statt der
    // Schluessel: die Gegenseite traegt beide Teile umgekehrt.
    return SafetyNumber(
        contactId: contactId,
        digits: sb.toString().substring(0, 60),
        qrPayload: SafetyNumber.pruefQr(_myId, contactId));
  }

  @override
  Future<void> setVerified(String contactId, bool verified) async {
    final c = _contacts[contactId];
    if (c == null) throw UnknownContactException(contactId);
    _contacts[contactId] = c.copyWith(verified: verified);
  }

  AppPreferences _prefs = const AppPreferences();

  @override
  Future<AppPreferences> getPreferences() async => _prefs;

  @override
  Future<void> setPreferences(AppPreferences prefs) async => _prefs = prefs;

  @override
  Future<void> setContactPresence(String contactId, bool zeigen) async {
    final k = _contacts[contactId];
    if (k == null) throw UnknownContactException(contactId);
    _contacts[contactId] = k.copyWith(zeigtAnwesenheit: zeigen);
  }

  @override
  Future<int> purgeExpiredMessages() async => 0;

  @override
  Future<void> wipeEverything() async {
    _msgs.clear();
    _entwuerfe.clear();
    _contacts.clear();
    _blockiert.clear();
    _myId = '';
    _init = false;
    _hasIdentity = false;
    simulateExistingIdentity = false;
    _setConn(ConnectionState.disconnected);
  }

  /// Schliesst wieder ab, ohne etwas zu loeschen.
  ///
  /// Zuletzt hinterlegter Anstoss-Endpunkt. Im Entwurf gibt es keinen Relay,
  /// dem sich etwas sagen liesse — gemerkt wird er trotzdem, damit Tests
  /// nachsehen koennen, ob die Oberflaeche ihn ueberhaupt weiterreicht.
  String? pushEndpunkt;

  @override
  Future<void> setPushEndpoint(String? endpoint) async {
    pushEndpunkt = endpoint;
  }

  /// Im Entwurf gibt es keine Datenbank und keine Schluessel; nachgestellt
  /// wird nur der Zustand, auf den es der Oberflaeche ankommt: nicht mehr
  /// bereit, aber es GIBT eine Identitaet.
  @override
  Future<void> lock() async {
    _init = false;
    _setConn(ConnectionState.disconnected);
  }

  /// Die Attrappe hat keinen Seed: ein fester Schluessel, solange
  /// "entsperrt", wie beim echten Kern sonst nichts.
  @override
  Future<Uint8List?> walletAblageSchluessel() async =>
      _init ? Uint8List.fromList(List<int>.filled(32, 0x42)) : null;

  String? _walletVermerke;
  @override
  Future<String?> walletVermerke() async =>
      _init ? _walletVermerke : throw const NotInitializedException();
  @override
  Future<void> setzeWalletVermerke(String json) async =>
      _init ? _walletVermerke = json : throw const NotInitializedException();

  // ─────────────────────────────── Reaktionen, Bearbeiten, Loeschen, Suche
  //
  // Dieselben Regeln wie der echte Kern, damit die Oberflaeche gegen die
  // Attrappe nichts anbietet, was sie im Betrieb verweigert bekaeme.

  int _stelle(String contactId, String messageId) {
    if (!_init) throw const NotInitializedException();
    final liste = _msgs[contactId];
    if (liste == null) throw UnknownContactException(contactId);
    final i = liste.indexWhere((m) => m.id == messageId);
    if (i < 0) throw const BearbeitungNichtMoeglichException('keine solche Nachricht');
    return i;
  }

  @override
  Stream<String> get verlaufGeaendert => _verlaufCtl.stream;

  @override
  Future<void> reagiere(String contactId, String messageId, String? zeichen) async {
    _stelle(contactId, messageId);
    final je = _reaktionen.putIfAbsent(contactId, () => {}).putIfAbsent(messageId, () => {});
    if (zeichen == null || zeichen.isEmpty) {
      je.remove(_myId);
    } else {
      je[_myId] = zeichen;
    }
    _verlaufCtl.add(contactId);
  }

  @override
  Future<Map<String, Reaktionen>> getReaktionen(String contactId) async => {
        for (final e in (_reaktionen[contactId] ?? const <String, Reaktionen>{}).entries)
          if (e.value.isNotEmpty) e.key: Map.of(e.value),
      };

  @override
  Future<Message> bearbeite(String contactId, String messageId, String neuerText) async {
    final i = _stelle(contactId, messageId);
    final m = _msgs[contactId]![i];
    if (!m.isMine || m.kind != MessageKind.text || m.widerrufen ||
        _now.difference(m.timestamp) > kBearbeitungsFrist) {
      throw const BearbeitungNichtMoeglichException('nicht bearbeitbar');
    }
    final neu = m.copyWith(text: neuerText, bearbeitet: true);
    _msgs[contactId]![i] = neu;
    _verlaufCtl.add(contactId);
    return neu;
  }

  @override
  Future<void> widerrufe(String contactId, String messageId) async {
    final i = _stelle(contactId, messageId);
    final m = _msgs[contactId]![i];
    if (!m.isMine || m.widerrufen || _now.difference(m.timestamp) > kWiderrufsFrist) {
      throw const BearbeitungNichtMoeglichException('nicht widerrufbar');
    }
    _msgs[contactId]![i] = m.copyWith(text: '', widerrufen: true);
    _reaktionen[contactId]?.remove(messageId);
    _verlaufCtl.add(contactId);
  }

  /// chatId -> umfrageId -> wer -> Auswahl
  final _stimmen = <String, Map<String, Stimmen>>{};

  @override
  Future<Message> sendeUmfrage(String contactId, Umfrage umfrage,
      {String? antwortAuf}) async {
    if (!_kennt(contactId)) throw UnknownContactException(contactId);
    if (Umfrage.lies(umfrage.alsText()) == null) {
      throw ArgumentError.value(umfrage.frage, 'umfrage', 'taugt nicht');
    }
    final m = Message(id: _nextId(), chatId: contactId, senderId: _myId,
        text: umfrage.alsText(), kind: MessageKind.umfrage, isMine: true,
        timestamp: _now, status: MessageStatus.sent, antwortAuf: antwortAuf);
    _msgs.putIfAbsent(contactId, () => []).add(m);
    return m;
  }

  @override
  Future<Message> sendeZahlungsanfrage(String contactId, Zahlungsanfrage anfrage,
      {String? antwortAuf}) async {
    if (!_kennt(contactId)) throw UnknownContactException(contactId);
    if (Zahlungsanfrage.lies(anfrage.alsJson()) == null) {
      throw ArgumentError.value(anfrage.ziel, 'anfrage', 'taugt nicht');
    }
    final m = Message(id: _nextId(), chatId: contactId, senderId: _myId,
        text: anfrage.alsJson(), kind: MessageKind.zahlung, isMine: true,
        timestamp: _now, status: MessageStatus.sent, antwortAuf: antwortAuf);
    _msgs.putIfAbsent(contactId, () => []).add(m);
    return m;
  }

  @override
  Future<Message> sendeZahlungsbeleg(String contactId, Zahlungsbeleg beleg,
      {String? antwortAuf}) async {
    if (!_kennt(contactId)) throw UnknownContactException(contactId);
    final m = Message(id: _nextId(), chatId: contactId, senderId: _myId,
        text: beleg.alsJson(), kind: MessageKind.zahlungsbeleg, isMine: true,
        timestamp: _now, status: MessageStatus.sent, antwortAuf: antwortAuf);
    _msgs.putIfAbsent(contactId, () => []).add(m);
    return m;
  }

  /// Fuer Tests: der Kontakt [id] steht jetzt auf [zustand].
  void simuliereKontaktZustand(String id, ContactState zustand) {
    final k = _contacts[id];
    if (k == null) return;
    _contacts[id] = k.copyWith(state: zustand);
    _contactCtl.add(ContactEvent(
        type: ContactEventType.incomingRequest, contactId: id, at: _now));
  }

  /// Fuer Tests: [von] moechte schreiben. Eine blockierte Adresse kommt wie im
  /// echten Kern gar nicht erst an.
  void simuliereAnfrage(String von) {
    if (_blockiert.containsKey(von)) return;
    _contacts.putIfAbsent(von,
        () => Contact(id: von, addedAt: _now, state: ContactState.incomingPending));
    _contactCtl.add(ContactEvent(
        type: ContactEventType.incomingRequest, contactId: von, at: _now));
  }

  /// Fuer Tests: ein Anhang wurde angekuendigt — Nachricht und Eintrag.
  void simuliereAnhang(Message m, AnhangEintrag e) {
    _anhaenge.putIfAbsent(e.chatId, () => {})[e.messageId] = e;
    simuliereNachricht(m);
    // Wie der echte Kern: erst die Nachricht, dann ihr Anhang.
    _anhangWechselCtl.add(e);
  }

  /// Fuer Tests: [m] kommt an, wie sie ist.
  void simuliereNachricht(Message m) {
    // Von einer blockierten Adresse kommt nichts an, auch nicht in Gruppen.
    if (!m.isMine && _blockiert.containsKey(m.senderId)) return;
    _msgs.putIfAbsent(m.chatId, () => []).add(m);
    _incoming.add(m);
  }

  /// Fuer Tests: [von] schickt eine Zahlungsanfrage.
  Message simuliereZahlungsanfrage(String von, Zahlungsanfrage anfrage) {
    final m = Message(id: _nextId(), chatId: von, senderId: von,
        text: anfrage.alsJson(), kind: MessageKind.zahlung, isMine: false,
        timestamp: _now, status: MessageStatus.delivered);
    _msgs.putIfAbsent(von, () => []).add(m);
    _incoming.add(m);
    return m;
  }

  @override
  Future<void> stimme(String contactId, String umfrageId, List<int> auswahl) async {
    final i = _stelle(contactId, umfrageId);
    final u = Umfrage.lies(_msgs[contactId]![i].text);
    if (u == null || !u.gueltig(auswahl) || u.beendetAm != null) {
      throw const BearbeitungNichtMoeglichException('keine taugliche Stimme');
    }
    final je = _stimmen.putIfAbsent(contactId, () => {}).putIfAbsent(umfrageId, () => {});
    if (auswahl.isEmpty) {
      je.remove(_myId);
    } else {
      je[_myId] = List.of(auswahl);
    }
    _verlaufCtl.add(contactId);
  }

  @override
  Future<void> beendeUmfrage(String contactId, String umfrageId) async {
    final i = _stelle(contactId, umfrageId);
    final m = _msgs[contactId]![i];
    final u = m.isMine ? Umfrage.lies(m.text) : null;
    if (u == null || u.beendetAm != null) {
      throw const BearbeitungNichtMoeglichException('keine offene eigene Umfrage');
    }
    _msgs[contactId]![i] =
        m.copyWith(text: u.beendet(DateTime.now()).alsText());
    _verlaufCtl.add(contactId);
  }

  @override
  Future<Map<String, Stimmen>> getStimmen(String contactId) async => {
        for (final e in (_stimmen[contactId] ?? const <String, Stimmen>{}).entries)
          if (e.value.isNotEmpty) e.key: Map.of(e.value),
      };

  @override
  Future<void> hefteAn(String contactId, String messageId, bool an) async {
    final i = _stelle(contactId, messageId);
    final liste = _msgs[contactId]!;
    final m = liste[i];
    liste[i] = Message(
      id: m.id, chatId: m.chatId, senderId: m.senderId, text: m.text,
      kind: m.kind, isMine: m.isMine, timestamp: m.timestamp, status: m.status,
      antwortAuf: m.antwortAuf, bearbeitet: m.bearbeitet, widerrufen: m.widerrufen,
      angeheftetAm: an ? _now : null, weitergeleitet: m.weitergeleitet,
    );
    // Hoechstens drei, wie im echten Kern.
    final angeheftet = liste.where((x) => x.angeheftetAm != null).toList()
      ..sort((a, b) => b.angeheftetAm!.compareTo(a.angeheftetAm!));
    for (final alt in angeheftet.skip(3)) {
      final j = liste.indexOf(alt);
      liste[j] = Message(
        id: alt.id, chatId: alt.chatId, senderId: alt.senderId, text: alt.text,
        kind: alt.kind, isMine: alt.isMine, timestamp: alt.timestamp, status: alt.status,
        antwortAuf: alt.antwortAuf, bearbeitet: alt.bearbeitet, widerrufen: alt.widerrufen,
        weitergeleitet: alt.weitergeleitet,
      );
    }
    _verlaufCtl.add(contactId);
  }

  @override
  Future<void> setzeStern(String contactId, String messageId, bool an) async {
    final i = _stelle(contactId, messageId);
    final liste = _msgs[contactId]!;
    liste[i] = an ? liste[i].copyWith(sternAm: _now) : liste[i].copyWith(ohneStern: true);
    _verlaufCtl.add(contactId);
  }

  @override
  Future<List<Message>> sterne() async => [
        for (final l in _msgs.values) ...l.where((m) => m.sternAm != null && !m.widerrufen),
      ]..sort((a, b) => b.sternAm!.compareTo(a.sternAm!));

  @override
  Future<List<Message>> getEinzelne(String contactId, Set<String> ids) async => [
        for (final m in _msgs[contactId] ?? const <Message>[])
          if (ids.contains(m.id) || m.angeheftetAm != null) m,
      ];

  @override
  Future<bool> sendeErneut(String contactId, String messageId) async {
    final liste = _msgs[contactId] ?? const <Message>[];
    final i = liste.indexWhere((m) => m.id == messageId && m.isMine);
    if (i < 0 || liste[i].status != MessageStatus.failed) return false;
    liste[i] = liste[i].copyWith(status: MessageStatus.sent);
    _verlaufCtl.add(contactId);
    return true;
  }

  @override
  Future<void> loescheFuerMich(String contactId, String messageId) async {
    final i = _stelle(contactId, messageId);
    _geloeschte = (stelle: i, m: _msgs[contactId]![i]);
    _msgs[contactId]!.removeWhere((m) => m.id == messageId);
    _reaktionen[contactId]?.remove(messageId);
    _verlaufCtl.add(contactId);
  }

  @override
  Future<List<Message>> suche(String text, {String? contactId, int limit = 100}) async {
    final wort = Suchwort(text);
    if (wort.leer) return const [];
    final treffer = [
      for (final e in _msgs.entries)
        if (contactId == null || e.key == contactId)
          for (final m in e.value)
            if (m.kind == MessageKind.text && !m.widerrufen && wort.stecktIn(m.text)) m,
    ]..sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return treffer.take(limit).toList();
  }

  final _tippCtl = StreamController<TippMeldung>.broadcast();

  @override
  Stream<TippMeldung> get tippen => _tippCtl.stream;

  /// Der Entwurfskern hat keine Gegenstelle, die tippen koennte. Er meldet
  /// deshalb nur, was ein Test ihm vorgibt ([simuliereTippen]).
  @override
  Future<void> meldeTippen(String contactId, bool tippt) async {}

  void simuliereTippen(String contactId, bool tippt) =>
      _tippCtl.add(TippMeldung(contactId, tippt));

  /// Der Entwurfskern "verschluesselt" nicht — er legt JSON ab. Genug, damit
  /// die Oberflaeche den Weg Sichern → Einspielen durchlaufen kann.
  @override
  Future<Uint8List> erstelleSicherung({bool mitDateien = false}) async => Uint8List.fromList(utf8.encode(
      jsonEncode({'demo': true, 'n': _msgs.values.fold<int>(0, (a, l) => a + l.length)})));

  @override
  Future<int> spieleSicherungEin(Uint8List daten) async {
    try {
      final j = jsonDecode(utf8.decode(daten));
      if (j is Map && j['demo'] == true) return 0;
    } catch (_) {}
    throw const SicherungPasstNichtException('keine Demo-Sicherung');
  }

  final _gruppen = <String, Gruppe>{};
  final _gruppeSeit = <String, DateTime>{};
  final _gruppenCtl = StreamController<String>.broadcast();

  @override
  Stream<String> get gruppenGeaendert => _gruppenCtl.stream;

  @override
  Future<List<Gruppe>> getGruppen() async => _gruppen.values.toList();

  @override
  Future<Gruppe> legeGruppeAn(String name, List<String> mitglieder) async {
    if (name.trim().isEmpty || mitglieder.isEmpty ||
        mitglieder.length + 1 > Gruppe.maxMitglieder) {
      throw ArgumentError.value(name, 'name');
    }
    final id = 'g-${'x' * 20}${_gruppen.length.toString().padLeft(2, '0')}';
    final g = Gruppe(id: id, name: name.trim(), admin: _me, mitglieder: [_me, ...mitglieder]);
    _gruppen[id] = g;
    _gruppeSeit[id] = _now;
    _msgs[id] = [];
    _gruppenCtl.add(id);
    return g;
  }

  Gruppe _g(String id) => _gruppen[id] ?? (throw UnknownContactException(id));

  /// Die grauen Zeilen je Gruppe — wie im echten Kern aus dem Vergleich
  /// alter und neuer Stand (GruppenHinweis.zwischen).
  final _hinweise = <String, List<GruppenHinweis>>{};

  @override
  Future<List<GruppenHinweis>> getGruppenHinweise(String gruppeId) async =>
      List.unmodifiable(_hinweise[gruppeId] ?? const <GruppenHinweis>[]);

  /// Speichert [neu] und merkt sich, was sich gegenueber vorher geaendert hat.
  void _setzeGruppe(Gruppe neu,
      {GruppenHinweisArt fehlt = GruppenHinweisArt.entfernt}) {
    final alt = _gruppen[neu.id];
    _gruppen[neu.id] = neu;
    if (alt == null) return;
    _hinweise[neu.id] = GruppenHinweis.dazu(
        _hinweise[neu.id] ?? const [],
        GruppenHinweis.zwischen(alt, neu, _now,
            nach: _msgs[neu.id]?.lastOrNull?.id, fehlt: fehlt),
        jetzt: _now);
  }

  /// Ein Chat ist ein Kontakt oder eine Gruppe — wie im echten Kern
  /// (`_fordereChat`).
  bool _kennt(String id) => _contacts.containsKey(id) || _gruppen.containsKey(id);

  @override
  Future<void> fuegeZuGruppeHinzu(String gruppeId, List<String> neue) async {
    final g = _g(gruppeId);
    _setzeGruppe(g.copyWith(
        mitglieder: [...g.mitglieder, ...neue.where((n) => !g.mitglieder.contains(n))],
        version: g.version + 1));
    _ausgetreten[gruppeId]?.removeWhere(neue.contains);
    _gruppenCtl.add(gruppeId);
  }

  /// Wer selbst gegangen ist — wie im echten Kern nur die, die nicht wieder
  /// aufgenommen wurden.
  final _ausgetreten = <String, List<String>>{};

  @override
  Future<Map<String, List<String>>> getAusgetretene() async => {
        for (final e in _ausgetreten.entries)
          if (e.value.isNotEmpty) e.key: [...e.value],
      };

  /// Fuer Tests: [wer] tritt aus der Gruppe [gruppeId] aus.
  void simuliereAustritt(String gruppeId, String wer) {
    final g = _g(gruppeId);
    if (!g.mitglieder.contains(wer) || wer == _me) return;
    _setzeGruppe(
        g.copyWith(
            mitglieder: [...g.mitglieder]..remove(wer), version: g.version + 1),
        fehlt: GruppenHinweisArt.verlassen);
    (_ausgetreten[gruppeId] ??= [])
      ..remove(wer)
      ..add(wer);
    _gruppenCtl.add(gruppeId);
  }

  @override
  Future<void> entferneAusGruppe(String gruppeId, String mitglied) async {
    final g = _g(gruppeId);
    _setzeGruppe(g.copyWith(
        mitglieder: [...g.mitglieder]..remove(mitglied), version: g.version + 1));
    _gruppenCtl.add(gruppeId);
  }

  @override
  Future<void> benenneGruppe(String gruppeId, String name) async {
    final g = _g(gruppeId);
    _setzeGruppe(g.copyWith(name: name, version: g.version + 1));
    _gruppenCtl.add(gruppeId);
  }

  @override
  Future<void> verlasseGruppe(String gruppeId) async {
    final g = _g(gruppeId);
    _setzeGruppe(
        g.copyWith(
            aktiv: false,
            verlassen: true,
            admin: g.admin == _me ? Gruppe.nachfolger(g.mitglieder, _me) : null,
            mitglieder: [...g.mitglieder]..remove(_me)),
        fehlt: GruppenHinweisArt.verlassen);
    _gruppenCtl.add(gruppeId);
  }

  @override
  Future<void> loescheGruppe(String gruppeId) async {
    if (_g(gruppeId).aktiv) {
      throw const BearbeitungNichtMoeglichException('erst austreten');
    }
    _gruppen.remove(gruppeId);
    _gruppeSeit.remove(gruppeId);
    _hinweise.remove(gruppeId);
    _msgs.remove(gruppeId);
    _gruppenCtl.add(gruppeId);
  }

  final _mitgliedsNamen = <String, String>{};

  @override
  Future<Map<String, String>> getMitgliedsNamen() async => {..._mitgliedsNamen};

  @override
  Future<void> setzeMitgliedsName(String adresse, String? name) async {
    final sauber = Spitzname.bereinigt(name);
    if (sauber == null) {
      _mitgliedsNamen.remove(adresse);
    } else {
      _mitgliedsNamen[adresse] = sauber;
    }
  }

  /// Fuer Tests: ein anderer legt eine Gruppe an und nimmt mich auf — oder
  /// ([g] gibt es schon) aendert sie.
  void simuliereStand(Gruppe g) {
    if (_gruppen.containsKey(g.id)) {
      _setzeGruppe(g.copyWith(aktiv: g.mitglieder.contains(_me)));
    } else {
      _gruppen[g.id] = g;
      _gruppeSeit[g.id] = _now;
      _msgs[g.id] = [];
      if (g.admin != _me) {
        _hinweise[g.id] = [GruppenHinweis.neuBeiMir(g, _me, _now)];
      }
    }
    _gruppenCtl.add(g.id);
  }

  /// Fuer Tests: Reaktion und Stimme eines anderen.
  void simuliereReaktion(String chat, String id, String von, String zeichen) {
    _reaktionen.putIfAbsent(chat, () => {}).putIfAbsent(id, () => {})[von] = zeichen;
    _verlaufCtl.add(chat);
  }

  void simuliereStimme(String chat, String id, String von, List<int> auswahl) {
    _stimmen.putIfAbsent(chat, () => {}).putIfAbsent(id, () => {})[von] = auswahl;
    _verlaufCtl.add(chat);
  }

  /// Fuer Tests: eine Nachricht von [von] in einer Gruppe — der Entwurfskern
  /// antwortet sonst nur in Einzelchats sinnvoll.
  Message simuliereGruppenpost(String gid, String von, String text) {
    final m = Message(
        id: _nextId(), chatId: gid, senderId: von, text: text, isMine: false,
        timestamp: _now, status: MessageStatus.delivered);
    _msgs.putIfAbsent(gid, () => []).add(m);
    _incoming.add(m);
    return m;
  }

  @override
  Future<String> oeffneNotizen() async {
    _contacts.putIfAbsent(_me, () => Contact(id: _me, addedAt: _now));
    _msgs.putIfAbsent(_me, () => []);
    return _me;
  }

  @override
  Future<void> setzeChatFrist(String contactId, Duration? frist) async {
    // Auch fuer Gruppen, wie im echten Kern.
    final g = _gruppen[contactId];
    if (g != null) {
      _gruppen[contactId] = g.copyWith(fristSekunden: frist?.inSeconds);
      _gruppenCtl.add(contactId);
      return;
    }
    final c = _contacts[contactId];
    if (c == null) throw UnknownContactException(contactId);
    _contacts[contactId] = c.copyWith(fristSekunden: frist?.inSeconds);
  }

  @override
  Future<void> setzeOrdnung(String contactId, {bool? angeheftet, bool? archiviert, bool? stumm}) async {
    // Auch fuer Gruppen, wie im echten Kern.
    final g = _gruppen[contactId];
    if (g != null) {
      _gruppen[contactId] =
          g.copyWith(angeheftet: angeheftet, archiviert: archiviert, stumm: stumm);
      _gruppenCtl.add(contactId);
      return;
    }
    final c = _contacts[contactId];
    if (c == null) throw UnknownContactException(contactId);
    _contacts[contactId] = c.copyWith(angeheftet: angeheftet, archiviert: archiviert, stumm: stumm);
  }

  @override
  Future<void> setzeSpitzname(String contactId, String? name) async {
    final c = _contacts[contactId];
    if (c == null) throw UnknownContactException(contactId);
    _contacts[contactId] = c.copyWith(displayName: Spitzname.bereinigt(name));
  }

  @override
  Future<void> dispose() async {
    await _gruppenCtl.close();
    await _tippCtl.close();
    await _verlaufCtl.close();
    await _incoming.close();
    await _status.close();
    await _connCtl.close();
    await _contactCtl.close();
    await _anhangStandCtl.close();
    await _anhangWechselCtl.close();
  }
}
