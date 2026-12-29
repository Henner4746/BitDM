// relay_client.dart — die Verbindung zum Relay.
//
// Der Relay ist absichtlich dumm: er speichert Prekey-Bundles, reicht
// verschluesselte Umschlaege weiter und puffert sie, wenn der Empfaenger
// offline ist. Lesen kann er nichts. Diese Datei spricht mit ihm, sie
// entschluesselt selbst nichts — das macht die Schicht darueber.
//
// KEINE ZUSAETZLICHE ABHAENGIGKEIT: HTTP und WebSocket kommen auf dem Geraet
// aus dart:io, im Browser aus dessen eigener WebSocket und fetch (package:web,
// vom Dart-Team, kam ueber package:sqlite3 ohnehin mit). Ein Paket wie `http`
// waere hier zusaetzliche Angriffsflaeche fuer Arbeit, die das SDK schon kann.
// Die Weiche steht in netz_zugang.dart.
//
// WAS DIESE SCHICHT BEWUSST NICHT TUT: sich selbst wieder verbinden. Wann ein
// Messenger nach einem Abbruch neu verbindet, ist keine Netzwerkfrage, sondern
// eine Akkufrage — und sie haengt am Vordergrunddienst und am Sparmodus, die
// es noch nicht gibt. Ein hier eingebauter Wiederverbindungsversuch wuerde
// spaeter gegen diese Entscheidungen arbeiten. Die Schicht meldet den Abbruch
// und ueberlaesst die Entscheidung nach oben.

import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';


import 'package:libsignal/libsignal.dart' show PrivateKey;

import '../crypto/signal_identity.dart';
import '../nah/wegwahl.dart' show Ausgangsfehler;
import 'eigener_server.dart';
import 'eigenes_netz.dart';
import 'geraeteliste.dart';
import 'netz_zugang.dart';
import 'netzweg.dart' show Netzweg;
import 'relay_protocol.dart';

/// Warum der Relay dieses Geraet gerade nicht hereinlaesst — dort, wo es KEIN
/// Netzproblem ist (seit 22.12.2026).
///
/// Bis dahin stand fuer alles "keine Verbindung" da, und fuer jedes 507 "zu
/// viele Geraete", auch wenn der Relay selbst voll war. Der Nutzer suchte den
/// Fehler dann bei seinem WLAN oder meldete ein Geraet ab, das nichts dafuer
/// konnte.
enum RelayAbsage {
  /// Zu viele Anfragen von diesem Anschluss (429). Gibt in Sekunden nach.
  gebremst,

  /// Von diesem Anschluss kamen heute schon zu viele neue Konten (429).
  neueKonten,

  /// Der Betreiber hat diese Adresse gesperrt (423, WebSocket 4423).
  gesperrt,

  /// Diese Adresse hat schon alle Geraete, die sie haben darf (507).
  geraeteVoll,

  /// Der Relay nimmt niemanden Neues mehr auf (503, vor 22.12.2026: 507).
  relayVoll,

  /// Der Relay ist gerade ausgelastet oder startet neu (502 bis 504, 1013).
  ueberlastet,
}

class RelayException implements Exception, Ausgangsfehler {
  final String grund;
  final int? statusCode;

  /// Das Kennwort der Absage, wie relay_server.py es schickt (`Absage.code`).
  /// Ein Relay vor dem 22.12.2026 schickt keins.
  final String? code;

  /// Wie lange der Relay zu warten bittet.
  final Duration? warten;
  const RelayException(this.grund, {this.statusCode, this.code, this.warten});

  /// Was der Relay damit gemeint hat, oder null, wenn es ein gewoehnlicher
  /// Fehler ist. Erst das Kennwort, dann — fuer aeltere Relays — Status und
  /// Wortlaut.
  RelayAbsage? get absage {
    switch (code) {
      case 'gebremst':
        return RelayAbsage.gebremst;
      case 'neue_adressen':
        return RelayAbsage.neueKonten;
      case 'gesperrt':
        return RelayAbsage.gesperrt;
      case 'geraete_voll':
        return RelayAbsage.geraeteVoll;
      case 'relay_voll':
        return RelayAbsage.relayVoll;
      case 'ueberlastet':
        return RelayAbsage.ueberlastet;
    }
    return switch (statusCode) {
      423 => RelayAbsage.gesperrt,
      429 when grund.contains('neue Adressen') => RelayAbsage.neueKonten,
      429 => RelayAbsage.gebremst,
      507 when grund.contains('keine neuen') => RelayAbsage.relayVoll,
      507 => RelayAbsage.geraeteVoll,
      502 || 503 || 504 => RelayAbsage.ueberlastet,
      _ => null,
    };
  }

  /// Der Grund, wenn er die Anmeldung ohne Angabe ablehnt: ein Schluessel passt
  /// nicht zu dem, was er kennt.
  static const abgelehnt = 'der Server hat die Anmeldung abgelehnt';

  /// Ob er dieses Geraet nicht (mehr) kennt oder ihm seinen Schluessel nicht
  /// glaubt, auf jedem der drei Wege, auf denen er das sagt.
  bool get geraetPasstNicht =>
      this is RelayAbgemeldetFehler ||
      statusCode == 403 ||
      grund == abgelehnt && absage == null;

  /// Aus einem Rahmen oder Rumpf des Relays (`code`, `retry_after`).
  factory RelayException._ausRumpf(String grund, Map<Object?, Object?> m,
      {int? statusCode}) {
    final code = m['code'];
    final s = m['retry_after'];
    return RelayException(grund,
        statusCode: statusCode,
        code: code is String ? code : null,
        warten: s is num && s.isFinite && s > 0
            ? Duration(seconds: s.clamp(1, 86400).ceil())
            : null);
  }

  /// "nicht verbunden" scheitert, bevor ein Byte die Leitung verlaesst
  /// ([send] prueft die WebSocket zuerst). Dann hat der Relay sicher nichts
  /// bekommen, und die Wegwahl merkt sich keinen Relay-Versuch (seit
  /// 25.09.2026; vorher galt auch das als mehrdeutig).
  @override
  bool get nichtsHinaus => grund == 'nicht verbunden';
  @override
  String toString() =>
      'RelayException: $grund${statusCode == null ? '' : ' (HTTP $statusCode)'}';
}

/// Was hier gespeichert wurde, uebersteht das Neuladen nicht
/// ([RelayClient.erstFest]): es geht nichts hinaus, was darauf beruht.
///
/// VORHER GING ES TROTZDEM HINAUS (Funktionstest vom 25.12.2026, B-001). Nach
/// dem Neuladen stand der Ratchet dann auf einem Stand, den die Gegenseite
/// laengst verbraucht hatte, und der Chat blieb in beide Richtungen still.
class SpeicherVoll extends RelayException {
  const SpeicherVoll() : super('der eigene Speicher nimmt nichts mehr an');
  @override
  bool get nichtsHinaus => true;
}

/// Der Relay kennt dieses Geraet nicht (WebSocket-Schluss 4401, "erst
/// /register aufrufen"). Passiert, wenn er es nach langer Funkstille vergessen
/// hat (Aufraeumen vergessener Geraete) oder seine Datenbank neu ist. Der Kern
/// meldet sich daraufhin beim naechsten Versuch neu an — bis 25.09.2026 hielt
/// er sich weiter fuer angemeldet und blieb fuer immer "ohne Verbindung".
class RelayUnbekannt extends RelayException {
  const RelayUnbekannt() : super('der Relay kennt dieses Geraet nicht');
}

/// Der Relay hat dieses Geraet abgewiesen, weil es nicht (mehr) in der
/// Geraeteliste steht (WebSocket-Schluss 4410, docs/GERAETEABMELDUNG.md §8.4).
///
/// NICHT wie [RelayUnbekannt] behandeln: dort meldet sich der Kern neu an.
/// Hier muss er die signierte Liste selbst ansehen — ob er wirklich
/// abgemeldet ist, entscheidet die Liste, nie dieser Code allein.
class RelayAbgemeldetFehler extends RelayException {
  const RelayAbgemeldetFehler()
      : super('dieses Geraet steht nicht in der Geraeteliste');
}

sealed class RelayEvent {
  const RelayEvent();
}

/// Waehrend der Verbindung: dieses Geraet wurde aus der Geraeteliste
/// genommen. Gleich danach schliesst der Relay mit 4410.
class RelayAbgemeldet extends RelayEvent {
  const RelayAbgemeldet(this.epoche);
  final int epoche;
}

/// Die Geraeteliste der eigenen Adresse hat eine neue Fassung.
class RelayGeraetelisteNeu extends RelayEvent {
  const RelayGeraetelisteNeu(this.epoche);
  final int epoche;
}

/// Ein Geraet bittet um Beitritt zur eigenen Adresse.
class RelayBeitritt extends RelayEvent {
  const RelayBeitritt();
}

/// Ein Umschlag fuer uns. [ciphertext] ist noch verschluesselt.
///
/// [q] ist die Kennung der Warteschlangenzeile beim Relay und steht nur bei
/// GEPUFFERTEN Nachrichten. Wer sie hat, muss sie nach dem Speichern an
/// [RelayClient.bestaetigeEmpfang] geben — sonst schickt der Relay die
/// Nachricht beim naechsten Verbinden wieder. Null heisst entweder live
/// zugestellt oder ein Relay, der den Nachweis nicht kennt; in beiden Faellen
/// ist nichts zu tun.
class RelayMessage extends RelayEvent {
  final String from;
  final Uint8List ciphertext;
  final DateTime at;
  final int? q;

  /// Von WELCHEM Geraet des Absenders — die wichtigste Erweiterung des ganzen
  /// Mehrgeraete-Vorhabens, und sie liegt auf der Empfangsseite.
  ///
  /// Ohne sie waere jedes Fanout wirkungslos: zwei Chiffretexte kaemen an,
  /// beide wuerden gegen die Sitzung `name:1` probiert, einer scheitert immer
  /// — und der Ratchet-Fortschritt wird auch beim Fehlschlag festgeschrieben
  /// (real_messenger_core `_behandleEingangsfehler`). Die zweite Nachricht
  /// waere unwiederbringlich weg, ohne Fehler und ohne Spur.
  ///
  /// Der Relay setzt sie aus der ANGEMELDETEN VERBINDUNG des Absenders, nie
  /// aus dem Rahmen. Fehlt sie, ist es Geraet 1 (Spezifikation §3).
  final int vonGeraet;

  const RelayMessage(
      {required this.from,
      required this.ciphertext,
      required this.at,
      this.q,
      this.vonGeraet = 1});
}

/// Der Vorrat an One-Time-Prekeys geht zur Neige.
class RelayPreKeysLow extends RelayEvent {
  final int remaining;
  const RelayPreKeysLow(this.remaining);
}

/// Der Server hat etwas bemaengelt, das keiner gesendeten Nachricht zuzuordnen
/// war.
class RelayProtocolError extends RelayEvent {
  final String reason;
  const RelayProtocolError(this.reason);
}

/// Der Relay hat bei der Anmeldung gesagt, welche App-Fassung die neueste
/// veroeffentlichte ist (Feld `neueste` in `auth_result`). Ein Relay, der
/// das Feld nicht kennt, schickt es nicht — dann kommt dieses Ereignis nie.
///
/// Nur eine Auskunft fuer den Update-Hinweis: sie aendert am Protokoll
/// nichts, und die App fragt dafuer nirgends sonst nach.
class RelayNeuesteFassung extends RelayEvent {
  final String fassung;
  const RelayNeuesteFassung(this.fassung);
}

/// Der Relay hat bei der Anmeldung keine Fassung genannt: er kennt das Feld
/// nicht, oder eine Ansage wurde zurueckgenommen.
class RelayKeineFassung extends RelayEvent {
  const RelayKeineFassung();
}

/// Die Verbindung ist weg. Ob und wann neu verbunden wird, entscheidet die
/// Schicht darueber.
/// Die Erlaubnis des Relays, ein Stueck im Zwischenlager abzulegen.
///
/// Der Relay schickt auch fertige Adressen mit. Sie stehen hier BEWUSST
/// NICHT: der Client kennt die Kennung — er hat sie selbst gewuerfelt — und
/// seinen Lagerplatz aus der eigenen Einstellung. Adressen vom Server zu
/// uebernehmen hiesse, ihm die Wahl zu lassen, wohin die Bloecke gehen.
/// Siehe lib/core/anhang/lager_client.dart.
class BlobMarke {
  const BlobMarke({
    required this.kennung,
    required this.groesse,
    required this.ablauf,
    required this.marke,
  });

  final String kennung;
  final int groesse;
  final int ablauf;
  final String marke;
}

class RelayDisconnected extends RelayEvent {
  final int? closeCode;

  /// Niemand hat geschlossen: es kam keine Antwort mehr, und die App hat die
  /// Leitung selbst aufgegeben ([RelayClient.lebt]).
  final bool stillTot;

  /// Ob der Relay auf dieser Leitung ueberhaupt je etwas bestaetigt hat. Starb
  /// sie stumm, liegt es nicht am Funkloch, und der naechste Versuch wartet
  /// laenger (app_state `_planeWiederverbindung`).
  final bool hatGeantwortet;
  const RelayDisconnected(this.closeCode,
      {this.stillTot = false, this.hatGeantwortet = true});
}

class RelayClient {
  RelayClient({
    required this.baseUri,
    required this.identity,
    Duration? ackTimeout,
    Duration? handshakeTimeout,
    Duration? aufbauFrist,
    this.anlaufFrist = const Duration(seconds: 45),
    this.geraeteKennung,
    this.erstFest,
  })  : ackTimeout = ackTimeout ?? const Duration(seconds: 20),
        handshakeTimeout = handshakeTimeout ?? const Duration(seconds: 15),
        _aufbauFrist = aufbauFrist;

  /// Etwa `https://relay.bitdm.net` oder `http://127.0.0.1:8099`.
  final Uri baseUri;
  final SignalIdentity identity;
  final Duration ackTimeout;
  final Duration handshakeTimeout;
  final Duration? _aufbauFrist;

  /// Wie lange eine FRISCHE Leitung stumm sein darf, bevor sie als tot gilt.
  ///
  /// DER RELAY RAEUMT ERST DIE ALTE WEG. Starb sie still, haelt er sie noch
  /// fuer offen, und eine neue Anmeldung desselben Geraets wartet dort, bis die
  /// alte zu ist — auf eine Antwort, die nie kommt, bis zu 20 Sekunden
  /// (relay_server.py, `await old.close`, bis mindestens 2.2.0; gefunden am
  /// 22.12.2026). So lange bestaetigt er nichts. Wer die neue Leitung da schon
  /// aufgaebe, finge immer wieder von vorn an.
  final Duration anlaufFrist;

  /// Wie lange eine HTTP-Anfrage oder das Oeffnen der WebSocket dauern darf.
  ///
  /// OHNE DIESE FRIST hing die App in einem Netz, das alles verschluckt, bis
  /// zu zwei Minuten bei "verbindet" fest, und niemand versuchte es neu.
  /// Ueber Tor laenger: ein Weg dorthin braucht allein bis zu 45 Sekunden
  /// (netzweg.dart).
  Duration get aufbauFrist =>
      _aufbauFrist ?? Duration(seconds: Netzweg.proxy == null ? 30 : 75);

  /// Kehrt zurueck, wenn alles bisher Gespeicherte einen Neustart uebersteht,
  /// und sagt, ob es das tut. Nur im Browser gesetzt (store/ablage_vfs.dart);
  /// auf dem Geraet steht es nach dem COMMIT schon fest.
  ///
  /// Gewartet wird, bevor eine Nachricht bestaetigt wird (der Relay loescht sie
  /// daraufhin), bevor etwas Verschluesseltes hinausgeht (der Ratchet darf
  /// danach nicht zurueckspringen) und bevor Schluessel oder die Geraeteliste
  /// hochgeladen werden (der private Teil muss noch da sein).
  ///
  /// SAGT SIE NEIN, GESCHIEHT NICHTS DAVON: Gesendetes scheitert mit
  /// [SpeicherVoll], und ein Nachweis wartet, bis es doch noch feststeht
  /// ([bestaetigeOffene]).
  final Future<bool> Function()? erstFest;

  /// Vor allem, was sich auf den eigenen Speicher verlaesst.
  Future<void> _nurWennFest() async {
    if (erstFest case final warteAuf? when !await warteAuf()) {
      throw const SpeicherVoll();
    }
  }

  /// Wie lang ein Nonce des Relays zu sein hat, auf das Byte.
  ///
  /// Der Server erzeugt `secrets.token_bytes(32)` — bei der WS-Anmeldung und
  /// bei der Registrierung. Geprueft wird es, weil mit demselben
  /// Identitaetsschluessel auch Prekeys signiert werden: siehe die
  /// Begruendung bei `case 'challenge'`.
  static const int nonceLaenge = 32;

  // ═══════════════════════ ANMELDUNG MIT KONTEXT (Audit 16.10.2026, KR-2)
  //
  // Die 32-Byte-Pruefung oben verhindert, dass der Identitaetsschluessel
  // fremde FORMATE signiert. Sie verhindert nicht, dass ein boesartiger
  // Relay A die Challenge von Relay B weiterreicht: 32 Byte von B sind auch
  // 32 Byte. A haette dann eine Signatur, mit der er sich bei B als dieser
  // Nutzer anmeldet. Die neue Form nennt deshalb Zweck, Relay, Adresse und
  // Geraet:
  //
  //   /ws:       "BitDM-Relay-Anmeldung-v1\n" host "\n" adresse "\n" geraet "\n" nonce
  //   /register: "BitDM-Relay-Registrierung-v1\n" host "\n" nonce sha256(buendel)
  //
  // `host` ist [baseUri].host - der Name, unter dem DIESE App den Relay
  // erreicht hat, nie ein Wert, den der Relay schickt. Eine Signatur fuer A
  // nennt A, und B nimmt sie nicht an (relay_server.py, angemeldeter_relay).
  //
  // NUR, WENN DER RELAY DEN NAMEN NENNT (Feld `relay` der Challenge). Ein
  // Relay vor dieser Fassung kennt die neue Form nicht und haette jede
  // Anmeldung abgelehnt; ein Relay, dem der eigene Name fehlt (etwa die
  // Onion-Adresse), ebenso. Dann bleibt es bei der alten Form, wie bis 2.0.0.
  // Einem Relay, der die Liste absichtlich weglaesst, gibt die App damit nur,
  // was sie ihm bisher auch gab - und ein Relay mit
  // BITDM_ANMELDUNG_PFLICHT=1 nimmt die alte Form nicht mehr an.

  /// Vorsatz der neuen Form bei `/ws`. Dieselben Zeichen in relay_server.py.
  static const String anmeldungWsPraefix = 'BitDM-Relay-Anmeldung-v1\n';

  /// Vorsatz der neuen Form bei `/register`.
  static const String registrierungPraefix = 'BitDM-Relay-Registrierung-v1\n';

  /// Was bei `/ws` in der neuen Form signiert wird.
  static Uint8List anmeldeNachricht(
          String host, String adresse, int geraet, List<int> nonce) =>
      Uint8List.fromList([
        ...utf8.encode('$anmeldungWsPraefix$host\n$adresse\n$geraet\n'),
        ...nonce,
      ]);

  /// Was bei `/register` in der neuen Form signiert wird. [nonceUndHash] ist
  /// die alte Nachricht, `nonce || sha256(buendel)`.
  static Uint8List registrierNachricht(String host, List<int> nonceUndHash) =>
      Uint8List.fromList([
        ...utf8.encode('$registrierungPraefix$host\n'),
        ...nonceUndHash,
      ]);

  /// Der eigene Relay-Name, wenn der Relay ihn fuer die neue Form nennt.
  /// Sonst null: dann gilt die alte Form.
  String? kontextName(Object? angekuendigt) {
    if (angekuendigt is! List) return null;
    final host = baseUri.host.toLowerCase();
    if (host.isEmpty) return null;
    return angekuendigt.contains(host) ? host : null;
  }

  /// Welches Geraet dieser Adresse hier spricht. NULL HEISST GERAET 1.
  ///
  /// ═══════════════ DIE EINE REGEL, DIE DIE UMSTELLUNG TRAEGT
  ///
  /// Geraet 1 schickt seine Kennung auf KEINEM Weg mit: nicht in der
  /// Challenge, nicht im Buendel, nicht in der WebSocket-Query, nicht im
  /// Rahmen. Damit sind seine Bytes Zeichen fuer Zeichen die von vor der
  /// Umstellung — und ein Relay, der `device_id` noch nicht kennt, bedient es
  /// unveraendert weiter. Die Spezifikation macht das ausdruecklich
  /// gleichwertig: "fehlt device_id / to_device, ist es Geraet 1" (§3).
  ///
  /// Nicht `final`, weil die Kennung erst feststeht, wenn der Relay einmal
  /// nach der eigenen Geraeteliste gefragt wurde (§1) — und dafuer braucht es
  /// diesen Client schon.
  int? geraeteKennung;

  /// Der oeffentliche Schluessel fuer Browser-Push (core/web_push.dart), wenn
  /// dieser Relay ihn anbietet. Null heisst: hier gibt es ihn nicht.
  String? webPushSchluessel;

  /// Der Geraeteschluessel dieses Geraets (docs/GERAETEABMELDUNG.md §8.1).
  ///
  /// GESETZT, SOBALD DIE ADRESSE EINE GERAETELISTE HAT. Dann unterschreibt er
  /// bei `/register` und bei der WebSocket-Anmeldung zusaetzlich dieselben
  /// Bytes wie der Identitaetsschluessel — den haben alle Geraete der Adresse,
  /// auch ein abgemeldetes; erst dieser Schluessel unterscheidet sie. Null:
  /// keine Liste (oder ein Relay, der keine kennt), dann geht nichts davon
  /// hinaus.
  PrivateKey? geraeteSchluessel;

  final _events = StreamController<RelayEvent>.broadcast();
  final _wartendeAcks = <String, Completer<void>>{};

  /// Wartende Marken-Anfragen, nach Kennung.
  ///
  /// Eine eigene Ablage neben [_wartendeAcks], weil der Relay Marken ueber
  /// die KENNUNG zuordnet und nicht ueber die laufende Nummer der Sendung.
  /// Beides in eine Ablage zu werfen hiesse, zwei Namensraeume zu mischen —
  /// und eine Kennung, die zufaellig wie eine Sendungsnummer aussieht, waere
  /// ein Fehler, den niemand je fände.
  final _wartendeMarken = <String, Completer<BlobMarke>>{};
  final _zufall = Random();

  WsLeitung? _ws;
  var _laufendeNummer = 0;

  /// Hat der Relay die Anmeldung auf [_ws] angenommen?
  var _istAngemeldet = false;

  /// Die Leitung zum Senden: [_ws], aber erst NACH der Anmeldung.
  ///
  /// DER ERSTE RAHMEN MUSS DIE UNTERSCHRIFT SEIN. Bis 22.12.2026 galt eine
  /// Leitung schon als offen, sobald sie stand. Wer genau beim Wiederverbinden
  /// schrieb, dessen Nachricht kam vor der Unterschrift beim Relay an; der las
  /// sie als Antwort auf seine Frage und warf die Verbindung mit 4403 hinaus.
  WsLeitung? get _angemeldete => _istAngemeldet ? _ws : null;

  /// Die Leitung, die [_gibLeitungAuf] aufgegeben hat. Ihr Schluss kommt
  /// Sekunden spaeter nach und darf dann nichts mehr melden: bis dahin steht
  /// womoeglich schon die naechste.
  WsLeitung? _aufgegeben;

  /// Wie viele Rahmen gekommen sind, und wann der letzte. Jeder zaehlt: wer
  /// irgendetwas hoert, hat keine tote Leitung.
  var _gehoert = 0;
  var _zuletztGehoert = DateTime.fromMillisecondsSinceEpoch(0);
  var _hatGeantwortet = false;
  var _verbundenUm = DateTime.fromMillisecondsSinceEpoch(0);

  Stream<RelayEvent> get events => _events.stream;

  bool get isConnected => _angemeldete?.offen ?? false;

  String get address => identity.address;

  // ════════════════════════════════════════════════════════ Registrieren

  /// Meldet das Bundle beim Relay an — mit Besitznachweis.
  ///
  /// Zwei Schritte, und der zweite ist der Grund fuer den ersten: der Server
  /// gibt ein Einmal-Nonce aus, und die Signatur geht ueber Nonce UND
  /// Bundle-Inhalt. Wuerde nur das Nonce signiert, koennte jemand eine
  /// abgefangene Signatur nehmen und ein eigenes Bundle daruntersetzen — der
  /// Server speicherte dann einen fremden Schluessel unter dieser Adresse.
  ///
  /// Rueckgabe: wie viele One-Time-Prekeys der Server jetzt vorraetig hat.
  Future<int> register(RelayPreKeyBundle bundle) async {
    if (bundle.userId != address) {
      throw RelayException('Bundle gehoert zu einer anderen Adresse');
    }

    // DIE KENNUNG GEHOERT SCHON IN DIE CHALLENGE: der Server haelt die Nonces
    // ab jetzt unter (user_id, device_id) (Spezifikation §2.1). Ohne sie
    // holte ein zweites Geraet dem ersten das Nonce weg, waehrend beide sich
    // gerade anmelden.
    final challenge = await _postJson('/register/challenge', {
      'user_id': address,
      if (bundle.deviceId != null) 'device_id': bundle.deviceId,
    });
    final nonce = base64.decode(challenge['nonce']! as String);
    // Dieselbe Pruefung wie bei der WS-Challenge, und aus demselben Grund
    // (siehe [nonceLaenge]). Hier haengt zwar der Hash des eigenen Buendels
    // hinten dran, was die Bytes schwer steuerbar macht — aber „schwer“ ist
    // kein Riegel, und die Pruefung kostet eine Zeile.
    if (nonce.length != nonceLaenge) {
      throw const RelayException(
          'der Server hat eine unzulaessige Challenge geschickt');
    }

    // XEdDSA ueber den Identitaetsschluessel. Seit 2.0.0 aus der offiziellen
    // libsignal; der Relay prueft sie unveraendert (am 16.10.2026 mit 40
    // Signaturen beider Vorzeichen nachgewiesen, docs/LIBSIGNAL-UMSTIEG.md).
    // Mit Kontext, wenn der Relay den eigenen Namen nennt (siehe
    // [anmeldungWsPraefix]); sonst die alte Form.
    final kontext = kontextName(challenge['relay']);
    final roh = bundle.registrationChallenge(Uint8List.fromList(nonce));
    final nachricht =
        kontext == null ? roh : registrierNachricht(kontext, roh);
    final signatur = identity.keyPair.sign(message: nachricht);
    final gs = geraeteSchluessel;

    await _nurWennFest();
    final antwort = await _postJson('/register', {
      'bundle': bundle.toJson(),
      'signature': base64.encode(signatur),
      'relay': ?kontext,
      if (gs != null)
        'geraete_signatur': base64.encode(gs.sign(
            message: [...utf8.encode(anmeldePraefix), ...nachricht])),
      // DER SIGNIERTE PREKEY, AN DIESES GERAET GEBUNDEN
      // (docs/GERAETEABMELDUNG.md §12.5 a). Kontakte pruefen sie gegen den
      // Schluessel aus der Liste; ohne sie koennte der Relay das Buendel
      // eines abgemeldeten Geraets unter dieser Kennung ausliefern. Ein Relay
      // vor 2.0.1 ignoriert das Feld.
      if (gs != null)
        'spk_geraete_sig': base64.encode(gs.sign(
            message: spkNachricht(address, bundle.deviceId ?? 1,
                bundle.signedPreKeyId, bundle.signedPreKey))),
    });
    return antwort['one_time_prekeys'] as int? ?? 0;
  }

  /// Holt das Bundle einer Gegenstelle, um eine Sitzung aufzubauen.
  ///
  /// Traegt der Relay `geraete` mit, steht in [RelayBundleResponse.alleGeraete]
  /// je Geraet ein eigenes Buendel MIT EIGENEM Einmalschluessel — genau einer
  /// je Geraet, nicht einer je Antwort.
  Future<RelayBundleResponse> fetchBundle(String userId) async {
    final j = await _getJson('/prekey/$userId');
    return RelayBundleResponse.fromJson(j);
  }

  /// Welche Geraete diese Adresse hat — OHNE Schluessel und ohne Verbrauch.
  ///
  /// Das ist der Aufruf, der oft kommt (alle sechs Stunden je Kontakt, nach
  /// jedem Verbinden fuer die eigene Adresse), und genau deshalb zieht er
  /// keinen Einmalschluessel: `?nur_geraete=1` kostet nur den IP-Eimer
  /// (Spezifikation §3.3).
  ///
  /// NULL HEISST "DIESER RELAY KENNT DIE FRAGE NICHT" und nicht "keine
  /// Geraete". Ein Relay vor der Umstellung ignoriert den Parameter und
  /// antwortet mit dem gewoehnlichen Buendel — ohne `geraete`. Der Unterschied
  /// entscheidet: bei null bleibt es beim heutigen Verhalten (ein Geraet), bei
  /// einer leeren Liste ist die Adresse unbekannt.
  ///
  /// ═══════════════ UND DANN WIRD NICHT MEHR GEFRAGT — siehe [_kenntGeraete]
  Future<List<int>?> geraeteliste(String userId) async {
    if (!_kenntGeraete) return null;
    final j = await _getJson('/prekey/$userId', abfrage: {'nur_geraete': '1'});
    final roh = j['geraete'];
    if (roh is! List) {
      _kenntGeraete = false;
      return null;
    }
    return [
      for (final g in roh)
        if (g is Map && g['device_id'] is int) g['device_id']! as int,
    ];
  }

  /// Ob dieser Relay `?nur_geraete=1` ueberhaupt versteht.
  ///
  /// GEGEN DEN RELAY, DER HEUTE LAEUFT, IST DIE FRAGE NICHT KOSTENLOS. Er
  /// kennt den Parameter nicht, FastAPI verwirft ihn stumm, und der Handler
  /// laeuft seinen Normalweg — samt `DELETE FROM one_time_prekeys ...
  /// RETURNING`. Jede Frage zieht also einen Einmalschluessel der ABGEFRAGTEN
  /// Adresse, und die Antwort wird hier weggeworfen, weil `geraete` fehlt.
  ///
  /// Ohne dieses Gedaechtnis wiederholt sich das je gesendeter Nutzlast:
  /// `_frischeGeraeteAuf` vermerkt bei null bewusst nichts, also ist die
  /// Geraeteliste dauerhaft faellig. Text, Anhang, Lese- und Empfangsquittung
  /// — jedes Mal ein Umlauf und ein fremder Einmalschluessel.
  ///
  /// EINMAL JE VERBINDUNG genuegt: `connect()` baut fuer jeden Versuch einen
  /// frischen RelayClient (real_messenger_core `_neuerRelay`), ein
  /// aktualisierter Relay wird also beim naechsten Verbinden erkannt.
  bool _kenntGeraete = true;

  // ═══════════════════════════════════════════════════════ Geraeteliste

  /// Die signierte Geraeteliste einer Adresse, so wie der Relay sie fuehrt —
  /// ungeprueft (das macht `Geraeteliste.pruefe`). Null: es gibt keine.
  ///
  /// 404 HEISST HIER "KEINE LISTE", gleich ob der Relay die Adresse nicht hat
  /// oder den Pfad nicht kennt (alter Relay). Den Unterschied klaert erst der
  /// Versuch, eine anzulegen ([setzeGeraeteliste]).
  Future<Map<String, Object?>?> holeGeraeteliste(String userId) async {
    try {
      return await _getJson('/geraeteliste/$userId');
    } on RelayException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  /// Reicht eine neue Fassung ein. Rueckgabe: die Epoche, die der Relay jetzt
  /// fuehrt. 409: die Epoche passt nicht (jemand war schneller); 404/405: der
  /// Relay kennt keine Geraeteliste.
  ///
  /// [zweck] (docs/GERAETEABMELDUNG.md §13): [zweckZuruecksetzen] nur, wenn der
  /// Nutzer es eben verlangt hat; [zweckBeleg], um eine bekannte Fassung zu
  /// zeigen. Relays bis 3.0.0 ueberlesen ihn.
  Future<int> setzeGeraeteliste(Geraeteliste liste, {String? zweck}) async {
    await _nurWennFest();
    final antwort =
        await _postJson('/geraeteliste', {...liste.alsJson(), 'zweck': ?zweck});
    return (antwort['epoche'] as num?)?.toInt() ?? liste.epoche;
  }

  /// Bittet um Beitritt (§8.5).
  Future<void> beantrageBeitritt(Beitrittsanfrage anfrage) async {
    await _nurWennFest();
    await _postJson('/geraeteliste/beitritt', anfrage.alsJson());
  }

  /// Die offenen Beitrittsanfragen der eigenen Adresse — ungeprueft.
  Future<List<Map<String, Object?>>> holeBeitritte(String userId) async {
    final j = await _getJson('/geraeteliste/$userId/beitritte');
    final roh = j['beitritte'];
    if (roh is! List) return const [];
    return [
      for (final b in roh)
        if (b is Map) b.cast<String, Object?>(),
    ];
  }

  // ═══════════════════════════════════════════════════════════ Verbindung

  /// Verbindet und weist sich aus.
  ///
  /// Der Server schickt zuerst ein Nonce, das mit dem Identitaetsschluessel
  /// signiert zurueckkommen muss. Erst danach werden Nachrichten zugestellt.
  Future<void> connect() async {
    if (_ws != null) throw const RelayException('bereits verbunden');
    _pruefeWeg();

    final wsUri = baseUri.replace(
      scheme: baseUri.scheme == 'https' ? 'wss' : 'ws',
      path: '$_pfadOhneSchraegstrich/ws',
      queryParameters: {
        'user_id': address,
        if (geraeteKennung != null) 'device_id': '$geraeteKennung',
      },
    );

    final WsLeitung ws;
    try {
      ws = await _mitFrist(wsOeffnen(wsUri), zuSpaet: (w) => w.schliesse());
    } on WsAbgelehnt catch (e) {
      throw RelayException('Verbindung fehlgeschlagen: $e',
          statusCode: e.status);
    } on Object catch (e) {
      throw RelayException('Verbindung fehlgeschlagen: $e');
    }
    _ws = ws;
    _istAngemeldet = false;
    _hatGeantwortet = false;
    _verbundenUm = DateTime.now();

    final angemeldet = Completer<void>();
    ws.rahmen.listen(
      (roh) {
        _gehoert++;
        _zuletztGehoert = DateTime.now();
        // Ab dem ersten Rahmen NACH der Anmeldung arbeitet der Relay an dieser
        // Leitung ([anlaufFrist]).
        if (angemeldet.isCompleted) _hatGeantwortet = true;
        _verarbeite(roh, angemeldet);
      },
      onDone: () {
        // Laengst aufgegeben und gemeldet ([_gibLeitungAuf]).
        if (identical(_aufgegeben, ws)) {
          _aufgegeben = null;
          return;
        }
        final code = ws.schlusscode;
        _ws = null;
        _brichAlleAcksAb('Verbindung beendet');
        if (!angemeldet.isCompleted) {
          angemeldet.completeError(code == 4401
              ? const RelayUnbekannt()
              : code == 4410
              ? const RelayAbgemeldetFehler()
              : RelayException('Verbindung vor der Anmeldung beendet '
                  '(Code $code)', code: _codeZu(code)));
        }
        if (!_events.isClosed) {
          _events.add(RelayDisconnected(code, hatGeantwortet: _hatGeantwortet));
        }
      },
      onError: (Object e) {
        if (!angemeldet.isCompleted) {
          angemeldet.completeError(RelayException('Verbindungsfehler: $e'));
        }
      },
      cancelOnError: false,
    );

    try {
      await angemeldet.future.timeout(handshakeTimeout);
    } on TimeoutException {
      await close();
      throw const RelayException('Anmeldung hat zu lange gedauert');
    }
  }

  /// Das Kennwort zu einem Schlusscode, falls er eine Absage ist.
  static String? _codeZu(int? schluss) => switch (schluss) {
        4423 => 'gesperrt',
        1013 => 'ueberlastet',
        _ => null,
      };

  String get _pfadOhneSchraegstrich =>
      baseUri.path.endsWith('/')
          ? baseUri.path.substring(0, baseUri.path.length - 1)
          : baseUri.path;

  void _verarbeite(dynamic roh, Completer<void> angemeldet) {
    // NACH `dispose()` KOMMT NOCH POST. `ws.close()` haelt Rahmen nicht auf,
    // die schon in der Leitung stecken; ein `add` auf den geschlossenen
    // Strom warf dann "Cannot add new events after calling close" (4 von 6
    // Laeufen von anhang_end_to_end_test). Verwerfen verliert nichts: der
    // Empfangsnachweis geht erst nach dem Speichern hinaus, der Relay
    // behaelt die Zeile also und stellt sie beim naechsten Verbinden zu.
    if (_events.isClosed) return;
    final Map<String, Object?> m;
    try {
      m = (jsonDecode(roh as String) as Map).cast<String, Object?>();
    } catch (_) {
      // Kein JSON — der Server ist die einzige Gegenstelle, das sollte nicht
      // vorkommen. Nicht abstuerzen, aber melden.
      _events.add(const RelayProtocolError('unlesbare Antwort'));
      return;
    }

    switch (m['type']) {
      case 'challenge':
        final nonce = base64.decode(m['nonce']! as String);
        // DIE LAENGE WIRD GEPRUEFT, UND ZWAR HART.
        //
        // Hier wird mit dem IDENTITAETSSCHLUESSEL signiert, und zwar mit
        // derselben Funktion, die auch die signierten Prekeys signiert. Ohne
        // Laengenpruefung ist das ein Signaturorakel: Ein boesartiger Relay
        // schickt als „Challenge“
        //   * 33 Byte `0x05 ‖ K` und bekommt eine gueltige
        //     Signed-Prekey-Signatur fuer einen Schluessel K, dessen privaten
        //     Teil er selbst kennt (key_helper signiert genau diese 33 Byte),
        //   * 64 Byte `nonce ‖ sha256(bundle)` und bekommt eine gueltige
        //     Registrierungssignatur fuer ein selbst gewaehltes Buendel.
        // Mitlesen kann er damit nicht — X3DH braucht zusaetzlich
        // DH(EK_A, IK_B) —, aber er kann sich gegenueber anderen Relays als
        // der Nutzer ausgeben und untergeschobene Prekeys verteilen.
        //
        // 32 Byte ist, was der Server schickt (`secrets.token_bytes(32)`).
        // Alles andere ist kein Nonce, sondern ein Versuch.
        //
        // DAS IST DIE HAELFTE DER BEHEBUNG. Die andere ist der feste
        // Kontext in der Signatur (Relay-Name, Adresse, Geraet), siehe
        // [anmeldungWsPraefix] - nur mit ihm ist die Signatur ueber ein
        // 32-Byte-Nonce eines Relays bei keinem anderen verwendbar.
        if (nonce.length != nonceLaenge) {
          _events.add(const RelayProtocolError(
              'Challenge mit unzulaessiger Nonce-Laenge'));
          if (!angemeldet.isCompleted) {
            angemeldet.completeError(const RelayException(
                'der Server hat eine unzulaessige Challenge geschickt'));
          }
          // Nichts signieren und die Leitung zumachen.
          unawaited(close());
          return;
        }
        // DIE GERAETEKENNUNG WIRD MITSIGNIERT, sobald sie in der Query steht
        // (Spezifikation §2.2): nonce ‖ uint32be(device_id), also 36 statt 32
        // Byte. Ein Herunterhandeln faellt damit geschlossen aus — streicht
        // jemand `device_id` aus der Query, erwartet der Server 32 Byte, wir
        // haben 36 signiert, und die Verbindung endet mit 4403.
        //
        // Bei Geraet 1 steht sie NICHT in der Query, es werden also die
        // heutigen 32 Byte signiert. Siehe [geraeteKennung].
        //
        // IN DER NEUEN FORM (KR-2) steht das Geraet immer in den Bytes, auch
        // Geraet 1 - der Relay setzt dort fuer eine fehlende Kennung 1 ein.
        final g = geraeteKennung;
        final kontext = kontextName(m['relay']);
        final Uint8List zuSignieren;
        if (kontext != null) {
          zuSignieren = anmeldeNachricht(kontext, address, g ?? 1, nonce);
        } else if (g == null) {
          zuSignieren = Uint8List.fromList(nonce);
        } else {
          zuSignieren = Uint8List.fromList([
            ...nonce,
            ...(ByteData(4)..setUint32(0, g, Endian.big)).buffer.asUint8List(),
          ]);
        }
        final sig = identity.keyPair.sign(message: zuSignieren);
        // Mit Geraeteliste dieselben Bytes noch einmal, mit dem
        // Geraeteschluessel (§8.4). Ohne Liste geht das Feld gar nicht hinaus.
        final gs = geraeteSchluessel;
        // Das Koennen steht im SELBEN Rahmen wie die Signatur — der muss
        // ohnehin raus, und damit liegt es dem Relay VOR der ersten
        // Zustellung vor. Alles Spaetere haelfe der ersten Ladung nicht, und
        // genau die ist die gefaehrdete.
        //
        // Ein Relay, der das Feld nicht kennt, ignoriert es und schickt kein
        // `q` — dann wird hier auch nie bestaetigt, und es bleibt beim
        // bisherigen Verhalten. Gemessen gegen den unveraenderten Server:
        // die Anmeldung mit dem Zusatzfeld beantwortet er mit
        // {'type': 'auth_result', 'ok': True}.
        _ws?.sende(jsonEncode({
          'signature': base64.encode(sig),
          'relay': ?kontext,
          'empfangsnachweis': true,
          if (gs != null)
            'geraete_signatur': base64.encode(gs.sign(
                message: [...utf8.encode(anmeldePraefix), ...zuSignieren])),
        }));

      case 'auth_result':
        if (m['ok'] == true) {
          _istAngemeldet = true;
          _kannFluechtig = m['fluechtig'] == true;
          final wp = m['webpush'];
          webPushSchluessel = wp is String && wp.length == 87 ? wp : null;
          // VOR dem Abschluss der Anmeldung: wer nach `connect()` fragt,
          // findet die Fassung dann schon vor.
          //
          // AUCH "NICHTS" IST EINE AUSKUNFT: nimmt Henrik eine Ansage zurueck,
          // darf niemand die Fassung mehr einrichten (core/update/).
          final f = liesFassung(m['neueste']);
          _neuesteFassung = f;
          _events.add(f == null
              ? const RelayKeineFassung()
              : RelayNeuesteFassung(f));
          if (!angemeldet.isCompleted) angemeldet.complete();
        } else if (!angemeldet.isCompleted) {
          // MIT DEM GRUND, wenn der Relay einen nennt (gesperrt, ausgelastet).
          // Sein Wortlaut geht nicht mit: gezeigt wird ein eigener Text.
          angemeldet.completeError(RelayException._ausRumpf(
              RelayException.abgelehnt, m));
        }

      case 'message':
        _events.add(RelayMessage(
          from: m['from'] as String? ?? '',
          ciphertext:
              Uint8List.fromList(base64.decode(m['ciphertext']! as String)),
          at: DateTime.fromMillisecondsSinceEpoch(
              (((m['ts'] as num?) ?? 0) * 1000).round(),
              isUtc: true),
          // `as num?` und nicht `as int?`: ein JSON-Wert darf auch als
          // double ankommen, und ein Wurf hier verschluckte den ganzen
          // Rahmen — die Nachricht selbst waere weg, nicht nur ihre Kennung.
          q: (m['q'] as num?)?.toInt(),
          // Fehlt das Feld, ist es Geraet 1 — dieselbe Regel wie ueberall
          // sonst. Ein Relay vor der Umstellung schickt es nicht, und dort
          // gibt es je Adresse ohnehin nur ein Geraet.
          vonGeraet: (m['from_device'] as num?)?.toInt() ?? 1,
        ));

      case 'prekeys_low':
        _events.add(RelayPreKeysLow(m['remaining'] as int? ?? 0));

      case 'ack':
        _loeseAckAus(m['id'], null);

      case 'blob_marke_ok':
        final k = m['kennung'];
        final c = k is String ? _wartendeMarken.remove(k) : null;
        if (c != null && !c.isCompleted) {
          c.complete(BlobMarke(
            kennung: k! as String,
            groesse: m['groesse']! as int,
            ablauf: m['ablauf']! as int,
            marke: m['marke']! as String,
          ));
        }

      case 'error':
        final grund = m['reason'] as String? ?? 'unbekannter Fehler';
        // Eine Absage kann zu einer Marken-Anfrage gehoeren — der Relay
        // spiegelt dann die Kennung zurueck. Zuerst dort nachsehen: sonst
        // landet "Tagesmenge erschoepft" als allgemeine Meldung, und der
        // Versand wartet bis zur Zeitgrenze auf eine Antwort, die schon da
        // war.
        final k = m['kennung'];
        final marke = k is String ? _wartendeMarken.remove(k) : null;
        if (marke != null) {
          if (!marke.isCompleted) marke.completeError(RelayException(grund));
          return;
        }
        _loeseAckAus(m['id'], grund);

      // Die Geraeteliste (docs/GERAETEABMELDUNG.md §8.3). Nur Hinweise: was
      // wirklich gilt, liest der Kern aus der signierten Liste.
      case 'abgemeldet':
        _events.add(RelayAbgemeldet((m['epoche'] as num?)?.toInt() ?? 0));

      case 'geraeteliste':
        _events.add(RelayGeraetelisteNeu((m['epoche'] as num?)?.toInt() ?? 0));

      case 'beitritt':
        _events.add(const RelayBeitritt());

      case 'abmelden_ok':
        _abmeldungFertig();

      case 'push_ok':
        // Die Bestaetigung fuer den Anstoss-Endpunkt. Niemand wartet darauf —
        // sie hier trotzdem zu nennen, ist wichtig: sonst faellt sie unten in
        // "unbekannte Nachrichtenart" und die Oberflaeche zeigt einen Fehler,
        // wo alles in Ordnung ist.
        break;

      default:
        _events.add(RelayProtocolError('unbekannte Nachrichtenart: '
            '${m['type']}'));
    }
  }

  void _loeseAckAus(Object? id, String? fehler) {
    // Ohne Kennung laesst sich nichts zuordnen — dann kann der Fehler nur
    // allgemein gemeldet werden.
    final c = id is String ? _wartendeAcks.remove(id) : null;
    if (c == null) {
      if (fehler != null) _events.add(RelayProtocolError(fehler));
      return;
    }
    if (fehler == null) {
      c.complete();
    } else {
      c.completeError(RelayException(fehler));
    }
  }

  void _brichAlleAcksAb(String grund) {
    for (final c in _wartendeAcks.values) {
      if (!c.isCompleted) c.completeError(RelayException(grund));
    }
    _wartendeAcks.clear();
    // Auch die wartenden Marken. Ohne diese Zeile haengt ein Versand nach
    // einem Verbindungsabbruch bis zur Zeitgrenze — und zwar mitten in einer
    // Datei, an der schon lange gearbeitet wird.
    for (final c in _wartendeMarken.values) {
      if (!c.isCompleted) c.completeError(RelayException(grund));
    }
    _wartendeMarken.clear();
    _abmeldungFertig();
  }

  Completer<void>? _abmeldung;

  void _abmeldungFertig() {
    final c = _abmeldung;
    _abmeldung = null;
    if (c != null && !c.isCompleted) c.complete();
  }

  /// Dieses Geraet geht fuer immer ("Alles loeschen"): der Relay soll
  /// Schluessel, wartende Post und Anstoss-Adresse gleich wegwerfen, statt sie
  /// dreissig Tage aufzuheben.
  ///
  /// Kehrt zurueck, sobald er es bestaetigt oder die Verbindung endet. Ein
  /// Relay vor dem 22.12.2026 uebergeht den Rahmen und antwortet nie — WER DAS
  /// AUFRUFT, SETZT EINE FRIST.
  Future<void> meldeAb() async {
    final ws = _angemeldete;
    if (ws == null) throw const RelayException('nicht verbunden');
    final c = _abmeldung ??= Completer<void>();
    ws.sende(jsonEncode({'type': 'abmelden'}));
    await c.future;
  }

  // ════════════════════════════════════════════════════════════════ Senden

  /// Schickt einen bereits verschluesselten Umschlag an [to].
  ///
  /// Kehrt zurueck, sobald der Server bestaetigt hat — also entweder
  /// weitergeleitet (Empfaenger online) oder gepuffert (Empfaenger offline).
  /// Beides heisst: die Nachricht liegt nicht mehr nur bei uns.
  ///
  /// Die Kennung ist der Grund, warum das ueberhaupt zuverlaessig geht: ohne
  /// sie traegt die Bestaetigung nur die Zieladresse, und bei zwei Nachrichten
  /// an denselben Kontakt liesse sich nicht sagen, welche gemeint ist.
  Future<void> send(String to, Uint8List ciphertext) =>
      sendeAnGeraet(to, null, ciphertext);

  /// Ob der Relay fluechtige Rahmen kennt — gesagt bei der Anmeldung.
  ///
  /// Nur dann darf [sendeFluechtig] benutzt werden. Ein alter Relay kennt das
  /// Feld nicht, pufferte den Rahmen wie jede Nachricht und weckte den
  /// Empfaenger dafuer.
  bool get kannFluechtig => _kannFluechtig;
  bool _kannFluechtig = false;

  /// Die neueste veroeffentlichte App-Fassung laut Relay — oder null, wenn
  /// er es (noch) nicht gesagt hat. Siehe [RelayNeuesteFassung].
  String? get neuesteFassung => _neuesteFassung;
  String? _neuesteFassung;

  /// Nimmt nur, was wie eine Fassungsnummer aussieht: Ziffern, Punkte und
  /// ein kurzer Zusatz, hoechstens 32 Zeichen. Alles andere — auch ein
  /// Relay, der hier einen Satz oder eine Adresse unterbringen will — gilt
  /// als nicht gesagt; angezeigt wird der Wert naemlich in der Chatliste.
  static String? liesFassung(Object? wert) {
    if (wert is! String) return null;
    final f = wert.trim();
    if (f.isEmpty || f.length > 32) return null;
    return _fassungsMuster.hasMatch(f) ? f : null;
  }

  static final _fassungsMuster =
      RegExp(r'^\d{1,6}(\.\d{1,6}){0,3}([-+][0-9A-Za-z.-]{1,24})?$');

  /// Schickt etwas, das nur im Augenblick zaehlt: der Relay reicht es an eine
  /// bestehende Verbindung weiter und verwirft es sonst — ohne
  /// Warteschlange, ohne Anstoss.
  Future<void> sendeFluechtig(
      String to, int? geraet, Uint8List ciphertext) async {
    if (_angemeldete == null) throw const RelayException('nicht verbunden');
    await _nurWennFest();
    final ws = _angemeldete;
    if (ws == null) throw const RelayException('nicht verbunden');
    if (!_kannFluechtig) {
      throw const RelayException('dieser Relay kennt keine fluechtigen Rahmen');
    }
    // 0x100000000 UND NICHT `1 << 32`, hier und in sendeAnGeraet. Auf der VM ist
    // beides dieselbe Zahl; im Browser rechnet dart2js Verschiebungen in 32
    // Bit, und `1 << 32` ist dort 0. `nextInt(0)` warf "RangeError: max must
    // be in range 0 < max ≤ 2^32, was 0" — gemessen am 25.09.2026 in Chrome:
    // im Browser ging deshalb KEINE einzige Nachricht hinaus, die Wegwahl
    // meldete nur "der Relay hat abgelehnt".
    final id = '${_laufendeNummer++}-${_zufall.nextInt(0x100000000)}';
    final warte = Completer<void>();
    _wartendeAcks[id] = warte;
    ws.sende(jsonEncode({
      'type': 'message',
      'id': id,
      'to': to,
      'to_device': ?geraet,
      'ciphertext': base64.encode(ciphertext),
      'fluechtig': true,
    }));
    await _warteAufAck(id, warte, ciphertext.length);
  }

  /// TARNVERKEHR: ein Rahmen, der von aussen aussieht wie eine Nachricht —
  /// gleicher Aufbau, "geraeus" ist genauso lang wie "message", eine
  /// zufaellige Zieladresse und ein Chiffretext aus Zufall in den Groessen, in
  /// denen echte Umschlaege vorkommen. Der Relay verwirft ihn (er nimmt nur
  /// "message"); wer die Leitung beobachtet, kann ihn nicht von einer echten
  /// unterscheiden. Gegen den Relay selbst hilft das nicht — das waere ein
  /// Tarnverkehr, den er speichern muesste.
  void sendeGeraeusch() => _schickeGeraeusch(_neueNummer());

  // 0x100000000 statt 1 << 32: im Browser ergibt die Verschiebung 0.
  String _neueNummer() =>
      '${_laufendeNummer++}-${_zufall.nextInt(0x100000000)}';

  void _schickeGeraeusch(String id) {
    final ws = _angemeldete;
    if (ws == null) return;
    const alphabet = 'abcdefghijklmnopqrstuvwxyz234567';
    final to = String.fromCharCodes(
        List.generate(56, (_) => alphabet.codeUnitAt(_zufall.nextInt(32))));
    // Echte Umschlaege: Nutzlast auf 256er-Bloecke aufgefuellt plus
    // Signal-Kopf; meist ein bis drei Bloecke.
    final laenge = 256 * (1 + _zufall.nextInt(3)) + 60 + _zufall.nextInt(40);
    ws.sende(jsonEncode({
      'type': 'geraeus',
      'id': id,
      'to': to,
      'ciphertext': base64.encode(List.generate(laenge, (_) => _zufall.nextInt(256))),
    }));
  }

  // ═══════════════════════════════════════════════ Lebt die Leitung noch?
  //
  // EINE TOTE LEITUNG SCHLIESST NICHT. Startet der Router neu oder wechselt
  // ein VPN, schluckt sie alles, und die App haelt sie fuer offen: oben stand
  // "Verbunden", Eigenes blieb auf der Uhr, Fremdes kam nicht (Nachttest vom
  // 22.12.2026, minutenlang). Gemerkt wird es nur an einer Antwort, die
  // ausbleibt.

  /// Wann zuletzt irgendetwas vom Relay kam.
  DateTime get zuletztGehoert => _zuletztGehoert;

  /// Die laufende Frage. Eine genuegt: ihre Antwort gilt fuer alle.
  Future<bool>? _lebensfrage;

  /// Schickt etwas ueber die Leitung und wartet auf Antwort. False: sie ist
  /// tot — dann hat [_gibLeitungAuf] sie geschlossen und den Abbruch gemeldet.
  ///
  /// GEFRAGT WIRD MIT EINEM TARNRAHMEN: den beantwortet der Relay seit
  /// September 2026 mit einem `ack` wie eine Nachricht, speichert nichts und
  /// stoert niemanden damit. Ein neuer Rahmen "lebst du" braeuchte einen neuen
  /// Relay und fiele auf der Leitung auf.
  ///
  /// EIN RELAY DAVOR ANTWORTET DARAUF NICHT. Er ist daran zu erkennen, dass er
  /// auch fluechtige Rahmen nicht kennt (beides kam in derselben Fassung);
  /// ihn zu fragen hiesse, eine gute Leitung jede Minute zu kappen.
  ///
  /// [hoechstensStill]: kam in dieser Zeit schon etwas, ist die Frage
  /// beantwortet, und es geht nichts hinaus.
  Future<bool> lebt(
      {Duration? frist, Duration hoechstensStill = Duration.zero}) async {
    if (!isConnected) return false;
    if (!_kannFluechtig) return true;
    if (DateTime.now().difference(_zuletztGehoert) < hoechstensStill) {
      return true;
    }
    return _lebensfrage ??= _frageLeitung(frist ?? ackTimeout)
        .whenComplete(() => _lebensfrage = null);
  }

  /// [frist], auf einer frischen Leitung laenger ([anlaufFrist]).
  Duration _geduld(Duration frist) {
    if (_hatGeantwortet) return frist;
    final rest = anlaufFrist - DateTime.now().difference(_verbundenUm);
    return rest > frist ? rest : frist;
  }

  Future<bool> _frageLeitung(Duration frist) async {
    final id = _neueNummer();
    final warte = Completer<void>();
    _wartendeAcks[id] = warte;
    final vorher = _gehoert;
    try {
      _schickeGeraeusch(id);
      await warte.future.timeout(_geduld(frist));
      return true;
    } on TimeoutException {
      _wartendeAcks.remove(id);
      // Etwas anderes kam durch: lahm, aber nicht tot.
      if (_gehoert != vorher) return true;
      _gibLeitungAuf();
      return false;
    } on Object {
      // Waehrenddessen geschlossen.
      _wartendeAcks.remove(id);
      return false;
    }
  }

  /// Wartet auf die Bestaetigung zu [id]. Bleibt sie aus, scheitert dieser
  /// Versand — und die Leitung wird aufgegeben, wenn seitdem GAR NICHTS mehr
  /// kam. Kam etwas anderes, entscheidet eine Nachfrage: eine lahme Leitung zu
  /// kappen, waehrend sie noch uebertraegt, kostete sie nur einen Anlauf.
  ///
  /// [gross] wie bei [_mitFrist]: ein Stueck Abgleich hat bis zu 30 KB, und auf
  /// gedrosselter Leitung ist es nach [ackTimeout] noch gar nicht ganz draussen.
  /// Mitten darin gekappt, finge es nach jedem Verbinden wieder von vorn an.
  Future<void> _warteAufAck(String id, Completer<void> warte, int gross) async {
    final vorher = _gehoert;
    try {
      await warte.future
          .timeout(_geduld(ackTimeout) + Duration(seconds: gross ~/ 1024));
    } on TimeoutException {
      _wartendeAcks.remove(id);
      _antwortBliebAus(vorher);
      throw const RelayException('keine Bestaetigung vom Server');
    }
  }

  void _antwortBliebAus(int vorher) {
    if (_gehoert == vorher) {
      _gibLeitungAuf();
    } else {
      unawaited(lebt());
    }
  }

  /// Schliesst eine Leitung, auf der nichts mehr zurueckkommt, und meldet den
  /// Abbruch SOFORT.
  ///
  /// NICHT AUF DAS SCHLIESSEN WARTEN: die Gegenseite antwortet ja gerade
  /// nicht. dart:io wartet darauf fuenf Sekunden, ein Browser bis zu einer
  /// Minute.
  ///
  /// Was unterwegs war, bleibt beim Aufrufer liegen und geht nach dem
  /// naechsten Verbinden noch einmal hinaus, mit derselben Kennung. Hatte der
  /// Relay es doch schon, verwirft der Empfaenger die zweite Kopie.
  void _gibLeitungAuf() {
    final ws = _ws;
    if (ws == null) return;
    _ws = null;
    _aufgegeben = ws;
    _brichAlleAcksAb('keine Antwort mehr');
    if (!_events.isClosed) {
      _events.add(RelayDisconnected(null,
          stillTot: true, hatGeantwortet: _hatGeantwortet));
    }
    unawaited(ws.schliesse().catchError((Object _) {}));
  }

  /// [was], hoechstens [aufbauFrist] lang. Wird es danach doch noch fertig,
  /// raeumt [zuSpaet] es weg.
  ///
  /// [gross]: wie viele Zeichen dafuer hinausgehen. JE KILOBYTE EINE SEKUNDE
  /// MEHR: die Anmeldung traegt mit den Kyber-Schluesseln rund 100 KB, und mit
  /// gedrosseltem Datenvolumen (32 kbit/s) waere sie sonst nie fertig geworden
  /// — ein Neuer kaeme gar nicht erst herein.
  Future<T> _mitFrist<T>(Future<T> was,
      {Future<void> Function(T)? zuSpaet, int gross = 0}) {
    final frist = aufbauFrist + Duration(seconds: gross ~/ 1024);
    var abgelaufen = false;
    if (zuSpaet != null) {
      unawaited(was.then<void>((w) async {
        if (abgelaufen) await zuSpaet(w);
      }, onError: (Object _) {}));
    }
    return was.timeout(frist, onTimeout: () {
      abgelaufen = true;
      throw NetzNichtErreichbar(
          'keine Antwort innerhalb von ${frist.inSeconds} Sekunden');
    });
  }

  /// Wie [send], nur an ein bestimmtes GERAET der Adresse.
  ///
  /// EIGENE METHODE UND KEIN ZUSATZPARAMETER AN [send]: `send` steht in
  /// Attrappen der Tests als Zweiparameter-Methode und ist damit Teil der
  /// Schnittstelle, gegen die andere bauen. Ein zusaetzlicher Parameter waere
  /// eine Aenderung an fremden Dateien.
  ///
  /// [geraet] null laesst `to_device` weg und erzeugt damit den heutigen
  /// Rahmen — siehe [geraeteKennung].
  Future<void> sendeAnGeraet(
      String to, int? geraet, Uint8List ciphertext) async {
    if (_angemeldete == null) throw const RelayException('nicht verbunden');
    await _nurWennFest();
    final ws = _angemeldete;
    if (ws == null) throw const RelayException('nicht verbunden');

    final id = '${_laufendeNummer++}-${_zufall.nextInt(0x100000000)}';
    final warte = Completer<void>();
    _wartendeAcks[id] = warte;

    ws.sende(jsonEncode({
      'type': 'message',
      'id': id,
      'to': to,
      // `?geraet` laesst den Schluessel ganz weg, wenn nichts dasteht — und
      // genau das ist gemeint: kein `to_device` heisst Geraet 1.
      'to_device': ?geraet,
      'ciphertext': base64.encode(ciphertext),
    }));

    await _warteAufAck(id, warte, ciphertext.length);
  }

  // ══════════════════════════════════ Erlaubnis fuer das Zwischenlager

  /// Holt die Erlaubnis, ein Stueck von [groesse] Byte unter [kennung]
  /// abzulegen.
  ///
  /// DIE KENNUNG WAEHLT DER CLIENT, der Relay unterschreibt sie blind. Er
  /// koennte sie genauso gut wuerfeln — dann wuesste er aber, welche Datei im
  /// Lager zu welcher Adresse gehoert. So weiss er es nicht, und das ist
  /// umsonst zu haben.
  ///
  /// [groesse] ist die Groesse IM LAGER, also mit dem Beglaubigungsanhang der
  /// Verschluesselung. Die Marke gilt fuer genau diese Zahl; eine andere
  /// weist das Lager ab.
  ///
  /// UEBER DIE BESTEHENDE VERBINDUNG, aus demselben Grund wie beim
  /// Anstoss-Endpunkt: hier ist schon nachgewiesen, wem diese Adresse gehoert.
  Future<BlobMarke> holeMarke(String kennung, int groesse) async {
    final ws = _angemeldete;
    if (ws == null) throw const RelayException('nicht verbunden');
    if (!_kennungMuster.hasMatch(kennung)) {
      // Selbst pruefen, statt es dem Server zu ueberlassen: seine Absage auf
      // eine unsinnige Kennung traegt die Kennung nicht zurueck, und dann
      // wartet hier jemand bis zur Zeitgrenze auf eine Antwort, die es nie
      // geben wird.
      throw const RelayException('Kennung ungueltig');
    }

    final warte = Completer<BlobMarke>();
    _wartendeMarken[kennung] = warte;
    final vorher = _gehoert;
    ws.sende(jsonEncode({
      'type': 'blob_marke',
      'kennung': kennung,
      'groesse': groesse,
    }));

    try {
      return await warte.future.timeout(_geduld(ackTimeout));
    } on TimeoutException {
      _wartendeMarken.remove(kennung);
      _antwortBliebAus(vorher);
      throw const RelayException('keine Erlaubnis vom Server');
    }
  }

  static final _kennungMuster = RegExp(r'^[a-z2-7]{52}$');

  /// Hinterlegt beim Relay, wohin angestossen werden soll, wenn diese Adresse
  /// nicht verbunden ist. Null loescht den Eintrag.
  ///
  /// UEBER DIE BESTEHENDE VERBINDUNG und nicht ueber einen eigenen Pfad: hier
  /// ist schon nachgewiesen, wem diese Adresse gehoert. Ein zweiter Weg
  /// muesste denselben Nachweis noch einmal fuehren, und jede zweite Umsetzung
  /// desselben Nachweises ist eine Gelegenheit, ihn falsch zu machen.
  ///
  /// OHNE WARTEN AUF ANTWORT. Der Relay bestaetigt mit push_ok, aber ob der
  /// Anstoss eingetragen ist, aendert nichts daran, ob Nachrichten ankommen —
  /// er beschleunigt nur. Darauf zu warten hiesse, den Verbindungsaufbau von
  /// etwas abhaengig zu machen, das auch fehlschlagen darf.
  void setzePushEndpunkt(String? endpunkt) {
    final ws = _angemeldete;
    if (ws == null) throw const RelayException('nicht verbunden');
    ws.sende(jsonEncode({
      'type': 'push_endpoint',
      'endpoint': endpunkt ?? '',
    }));
  }

  /// Meldet dem Relay, dass die Warteschlangenzeile [q] dauerhaft bei uns
  /// liegt. Darauf loescht er sie.
  ///
  /// NUR NACH DEM SPEICHERN AUFRUFEN. Von hier aus liesse sich das nicht
  /// pruefen — deshalb ruft diese Schicht sich NICHT selbst, sondern die
  /// Schicht, die schreibt (real_messenger_core._verarbeiteEingang).
  ///
  /// EIN NACHWEIS JE NACHRICHT und kein Buendel: kein Zeitgeber, kein
  /// Fenster, in dem ein halbes Buendel verlorengeht. Die Menge ist
  /// unkritisch — bei den hoechstens 500 Zeilen je Adresse sind das rund
  /// 20 KB nach oben.
  ///
  /// Wirft nicht, wenn die Verbindung weg ist: ein Nachweis, der nicht
  /// hinausgeht, ist kein Fehler. Die Zeile bleibt beim Relay liegen und
  /// kommt noch einmal — genau die Richtung, in die der Irrtum fallen soll.
  ///
  /// Mit [erstFest] geht der Nachweis erst hinaus, wenn die Zeile einen
  /// Neustart uebersteht. So lange liegt sie beim Relay, und wer vorher neu
  /// laedt, bekommt sie noch einmal; doppelt gelesen wird nichts.
  void bestaetigeEmpfang(int q) {
    if (erstFest == null) return _sendeNachweis(q);
    _unbestaetigt.add(q);
    bestaetigeOffene();
  }

  /// Schickt die Nachweise, die noch darauf warten, dass es feststeht. Der Kern
  /// ruft das auch, wenn der Speicher wieder etwas annimmt.
  void bestaetigeOffene() {
    final warteAuf = erstFest;
    if (warteAuf == null || _unbestaetigt.isEmpty) return;
    final jetzt = {..._unbestaetigt};
    unawaited(warteAuf().then((ok) {
      if (ok) jetzt.where(_unbestaetigt.remove).forEach(_sendeNachweis);
    }));
  }

  final Set<int> _unbestaetigt = {};

  void _sendeNachweis(int q) {
    final ws = _angemeldete;
    if (ws == null || !ws.offen) return;
    try {
      ws.sende(jsonEncode({
        'type': 'empfangen',
        'ids': [q],
      }));
    } on StateError {
      // Zwischen der Pruefung und dem Schreiben kann die Leitung fallen.
    }
  }

  Future<void> close() async {
    final ws = _ws;
    _ws = null;
    _brichAlleAcksAb('Verbindung geschlossen');
    await ws?.schliesse();
  }

  /// Gibt alle Mittel frei. Danach ist dieser Client nicht mehr verwendbar.
  Future<void> dispose() async {
    await close();
    await _events.close();
  }

  // ══════════════════════════════════════════════════════════════════ HTTP

  Future<Map<String, Object?>> _postJson(
      String pfad, Map<String, Object?> body) async {
    return _anfrage('POST', pfad, body);
  }

  Future<Map<String, Object?>> _getJson(String pfad,
      {Map<String, String>? abfrage}) async {
    return _anfrage('GET', pfad, null, abfrage);
  }

  /// Klartext nur im eigenen Netz (eigenes_netz.dart). HIER und nicht beim
  /// Anlegen: vor dem ersten Byte, aber so, dass die App trotzdem aufgeht.
  void _pruefeWeg() {
    if (!serverWegTaugt(baseUri)) throw const RelayException(serverWegGrund);
    if (istOnion(baseUri) && Netzweg.proxy == null) {
      throw const RelayException(onionOhneTorGrund);
    }
  }

  Future<Map<String, Object?>> _anfrage(String methode, String pfad,
      Map<String, Object?>? body, [Map<String, String>? abfrage]) async {
    _pruefeWeg();
    // DIE ABFRAGE GEHOERT NICHT IN DEN PFAD. `Uri.replace(path: ...)`
    // kodiert das Fragezeichen zu %3F — daraus wuerde ein Pfad namens
    // "/prekey/aaa?nur_geraete=1" und der Server antwortete mit 404.
    final uri = baseUri.replace(
        path: '$_pfadOhneSchraegstrich$pfad', queryParameters: abfrage);
    final json = body == null ? null : jsonEncode(body);
    final NetzAntwort resp;
    try {
      resp = await _mitFrist(netzAnfrage(methode, uri, json: json),
          gross: json?.length ?? 0);
    } on NetzNichtErreichbar catch (e) {
      throw RelayException('Relay nicht erreichbar: ${e.grund}');
    }
    final text = resp.text;

    if (resp.status >= 400) {
      // Der Server schickt bei Fehlern {"detail": "..."}.
      String grund = text;
      Map<Object?, Object?> rumpf = const {};
      try {
        final j = jsonDecode(text);
        if (j is Map) {
          rumpf = j;
          if (j['detail'] != null) grund = '${j['detail']}';
        }
      } catch (_) {
        // Kein JSON — dann eben der Rohtext.
      }
      throw RelayException._ausRumpf(grund, rumpf, statusCode: resp.status);
    }

    final j = jsonDecode(text);
    if (j is! Map) throw const RelayException('unerwartete Antwort');
    return j.cast<String, Object?>();
  }
}
