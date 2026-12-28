// verbindungstest.dart — die Kette einzeln durchgehen und sagen, wo sie reisst.
//
// WOFUER
// "That did not go through. Check the connection and try again." Dieser Satz
// stand am 26.07.2026 auf Henriks Bildschirm, und er ist wahr und nutzlos
// zugleich: er nennt kein Glied der Kette. Zwischen "abgeschickt" und
// "angekommen" liegen Netz, Namensaufloesung, TLS, WebSocket, Anmeldung beim
// Relay, Marke fuers Zwischenlager, Hochladen, Herunterladen. Faellt eines
// davon aus, sieht der Nutzer immer denselben Satz.
//
// Dieser Test geht jedes Glied EINZELN durch und sagt beim ersten, das haelt
// nicht, was es soll. Er raet nicht: er tut jeweils genau das, was der Betrieb
// auch tut.
//
// DER ANHANG-TEIL LAEDT WIRKLICH HOCH — ein paar Byte, und wirft sie danach
// wieder weg. Nur so faellt auf, wenn das Lager Marken annimmt, aber keine
// Daten; oder wenn nginx den Weg kennt und der Dienst dahinter nicht.
//
// WAS ER NICHT TUT: Zustaende erfinden. Wo etwas noch nicht gebaut ist — die
// Zustellung ueber die Naehe — sagt er das, statt es als Fehler auszugeben.
// Ein Testbericht, der Ungebautes rot anzeigt, treibt Leute dazu, an ihrem
// Telefon herumzustellen.

import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;

import 'anhang/lager_client.dart';
import 'net/eigener_server.dart';
import 'net/eigenes_netz.dart';
import 'net/netz_zugang.dart';
import 'net/netzweg.dart';
import 'net/relay_client.dart';

/// Wie ein Schritt ausgegangen ist.
enum Befund {
  /// Tut, was er soll.
  gut,

  /// Tut es nicht. Der Grund steht dabei.
  schlecht,

  /// Nicht geprueft, weil ein Schritt davor schon gescheitert ist.
  uebersprungen,

  /// Geprueft, und das Ergebnis ist weder gut noch schlecht — etwa eine
  /// Einstellung, die der Nutzer bewusst so gewaehlt hat.
  hinweis,
}

class Schritt {
  const Schritt(this.schluessel, this.befund,
      {this.detail, this.hinweis, this.werte = const {}, this.rat, this.dauer});

  /// Uebersetzungsschluessel des Namens. KEIN fertiger Satz: die Sprache
  /// waehlt die Oberflaeche.
  final String schluessel;
  final Befund befund;

  /// Was das System oder der Server woertlich gemeldet hat ("HTTP 502",
  /// "Connection refused") — zum Weitergeben. KEIN EIGENER SATZ: bis
  /// 22.12.2026 standen hier deutsche Saetze, auch auf Englisch.
  ///
  /// Darf eine Fehlermeldung enthalten, aber NIEMALS eine Blob-Kennung oder
  /// eine Adresse: der Bericht wird abfotografiert und weitergereicht.
  final String? detail;

  /// Uebersetzungsschluessel des Satzes FUER DEN NUTZER: was los ist.
  final String? hinweis;

  /// Was in [hinweis] fuer die Platzhalter steht (`{sek}` ...).
  final Map<String, String> werte;

  /// Uebersetzungsschluessel: was man dagegen tun kann.
  final String? rat;

  final Duration? dauer;
}

/// Warum ein Schritt nicht hielt, in Schluesseln. [hinweis] null: nichts
/// Genaueres bekannt, dann gilt der Satz des Schritts.
typedef _Grund = ({String? hinweis, Map<String, String> werte, String? detail});

/// Ein Fehler, zu dem der Test den Satz schon kennt.
class _Befundet implements Exception {
  const _Befundet(this.hinweis);
  final String hinweis;
}

/// Das Ergebnis eines ganzen Durchlaufs.
class Testbericht {
  const Testbericht(this.schritte);

  final List<Schritt> schritte;

  bool get allesGut => schritte.every((s) => s.befund != Befund.schlecht);

  /// Der erste Schritt, der nicht hielt — das ist der, den man beheben muss.
  Schritt? get ersterFehler =>
      schritte.cast<Schritt?>().firstWhere((s) => s!.befund == Befund.schlecht,
          orElse: () => null);
}

/// Was der Test von aussen braucht.
///
/// Als Schnittstelle und nicht als fester Bezug auf den Kern: so laesst sich
/// jeder einzelne Schritt im Test zum Scheitern bringen, ohne einen Server zu
/// betreiben.
abstract class TestUmgebung {
  Uri get relay;
  Uri get lager;

  /// Die eigene Adresse, oder null, wenn es noch keine gibt.
  String? get eigeneAdresse;

  /// Der verbundene Relay, oder null.
  RelayClient? get relayClient;

  /// Ob der Nutzer "nur in der Naehe" eingeschaltet hat.
  bool get nurNahbereich;

  /// Ob der Nutzer den Funk eingeschaltet hat.
  bool get naheAn;

  /// Ob der Funk WIRKLICH laeuft — nicht, ob er laufen soll.
  ///
  /// Der Unterschied ist der ganze Sinn dieses Schritts. Am 27.07.2026 stand
  /// auf einem von zwei Telefonen der Schalter auf an, und es funkte
  /// trotzdem nicht: der Nahbereich war mit einer leeren Kontaktliste
  /// aufgesetzt worden und hat danach nie neu aufgesetzt. Von aussen war das
  /// nicht zu sehen — die Einstellung sagte "an", das Geraet schwieg, und der
  /// Verbindungstest kannte den Funk gar nicht.
  bool get naheLaeuft;

  /// Wie viele Kontakte am Funk teilnehmen (Anwesenheit nicht abgeschaltet).
  int get naheKontakte;

  /// Wie viele davon gerade in Reichweite sind.
  int get naheInReichweite;

  /// Der Tor-Proxy (Orbot), wenn "Ueber Tor verbinden" an ist, sonst null.
  SocksZiel? get torProxy;

  /// Ein HTTP-Client fuer die einfachen Abfragen.
  HttpClient httpClient();

  /// Ein Lager-Client auf [lager].
  LagerClient lagerClient();
}

class Verbindungstest {
  Verbindungstest(this.umgebung,
      {this.zeitgrenze = const Duration(seconds: 12),
      this.imBrowser = kIsWeb,
      this.absage,
      this.listeAelter = false,
      this.netzlage = pruefeNetzlage});

  final TestUmgebung umgebung;

  /// Warum der Server dieses Geraet zuletzt nicht hereinliess, oder null.
  final RelayAbsage? absage;

  /// Er hat eine aeltere Geraeteliste und laesst dieses Geraet deshalb nicht
  /// herein. Am Netz liegt es dann nicht.
  final bool listeAelter;

  /// Woher die Zeile "Internet" es weiss. Fuer Tests ersetzbar.
  final Future<Netzlage> Function(Uri server, {bool ohneNamen}) netzlage;

  /// Im Browser fehlen Funk und Anhaenge. Das sagt der Test dann, statt es als
  /// Fehler oder als Schalter auf "aus" auszugeben.
  final bool imBrowser;
  final Duration zeitgrenze;

  static final _zufall = Random.secure();

  /// Oeffnet den Proxy und schickt den SOCKS5-Gruss ("keine Anmeldung").
  static Future<void> _pruefeSocks(SocksZiel p) async {
    Socket? s;
    try {
      s = await Socket.connect(p.host, p.port, timeout: const Duration(seconds: 4));
    } on SocketException {
      throw const _Befundet('n_leitung.torWeg');
    }
    try {
      s.add(const [5, 1, 0]);
      await s.flush();
      final antwort = <int>[];
      await for (final stueck in s.timeout(const Duration(seconds: 4))) {
        antwort.addAll(stueck);
        if (antwort.length >= 2) break;
      }
      if (antwort.length < 2 || antwort[0] != 5 || antwort[1] != 0) {
        throw const _Befundet('n_leitung.torFremd');
      }
    } on TimeoutException {
      throw const _Befundet('n_leitung.torWeg');
    } finally {
      s.destroy();
    }
  }

  /// Ob auf [p] ein SOCKS5-Proxy antwortet. Wirft nie. Fuer die Karte in der
  /// Chatliste (oberflaeche/tor_hinweis.dart).
  static Future<bool> torAntwortet(SocksZiel p) async {
    try {
      await _pruefeSocks(p);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Laeuft die Kette durch. Meldet jeden Schritt einzeln ueber [beiSchritt],
  /// damit die Oberflaeche mitwaechst, statt am Ende alles auf einmal zu
  /// zeigen.
  Future<Testbericht> lauf({void Function(Schritt)? beiSchritt}) async {
    final schritte = <Schritt>[];

    void merke(Schritt s) {
      schritte.add(s);
      beiSchritt?.call(s);
    }

    // ── 1. Identitaet ──────────────────────────────────────────────────
    final ich = umgebung.eigeneAdresse;
    if (ich == null) {
      merke(const Schritt('pruefIdentitaet', Befund.schlecht,
          hinweis: 'n_leitung.keineIdentitaet'));
      return Testbericht(schritte);
    }
    merke(const Schritt('pruefIdentitaet', Befund.gut));

    // DER FUNK KOMMT VOR DEM AUSSTIEG FUER "NUR IN DER NAEHE".
    //
    // Er stand danach, und damit war er in genau dem Modus unsichtbar, in dem
    // er der EINZIGE Weg ist: der Ausstieg unten kehrt vorher um. Wer "nur in
    // der Naehe" einschaltet und dann wissen will, warum nichts ankommt, sah
    // eine Zeile "kein Server" und sonst nichts.
    //
    // Aufgefallen am 29.07.2026, und zwar teuer: aus der fehlenden Zeile habe
    // ich geschlossen, der Schalter stehe auf aus — er stand auf an, und beide
    // Telefone funkten laengst.
    // ── 2. Der Funk ───────────────────────────────────────────────────
    //
    // ER STAND HIER LANGE NICHT, und das hat einen Fehler gekostet: auf einem
    // Telefon war der Schalter an und das Geraet funkte trotzdem nicht, und
    // die App hatte keine einzige Stelle, an der man das sehen konnte. Ein
    // Diagnosebildschirm, der den halben Weg nicht kennt, sagt genau dann
    // nichts, wenn man ihn braucht.
    //
    // Drei Zahlen statt eines Hakens: laeuft er, wie viele Kontakte nehmen
    // teil, wie viele sind gerade da. Nur zusammen sagen sie, WO es klemmt —
    // "laeuft, 0 Kontakte" ist ein anderer Fehler als "laeuft nicht" und ein
    // dritter als "laeuft, 3 Kontakte, keiner in Reichweite" (das ist gar
    // keiner, da ist bloss niemand in der Naehe).
    // DIE ZEILE STEHT JETZT IMMER DA, AUCH WENN DER SCHALTER AUS IST.
    //
    // Vorher hing der ganze Schritt an `if (umgebung.naheAn)` — und damit
    // schwieg die Diagnose ausgerechnet in dem Fall, in dem man sie
    // aufschlaegt: der Schalter geht nicht an, und der Bildschirm, der sagen
    // soll warum, zeigt die Zeile gar nicht erst.
    //
    // Am 29.07.2026 hat mich genau das eine Stunde gekostet. Aus "die Zeile
    // fehlt" liess sich zwar rueckschliessen, dass naheAn falsch ist, aber
    // das ist ein Schluss fuer jemanden, der den Quelltext kennt — nicht die
    // Auskunft, fuer die dieser Bildschirm gebaut ist.
    //
    // Im Browser gibt es weder den Funk noch den Schalter. "Der Schalter steht
    // auf aus" schickte dort jeden auf die Suche danach.
    if (imBrowser) {
      merke(const Schritt('pruefFunk', Befund.uebersprungen,
          hinweis: 'n_webtabs.pruefKeinFunk'));
    } else if (umgebung.naheAn) {
      merke(Schritt(
        'pruefFunk',
        umgebung.naheLaeuft ? Befund.gut : Befund.schlecht,
        hinweis: umgebung.naheLaeuft ? 'n_leitung.funk' : 'n_leitung.funkTot',
        werte: {
          'n': '${umgebung.naheKontakte}',
          'm': '${umgebung.naheInReichweite}',
        },
        rat: umgebung.naheLaeuft ? null : 'n_leitung.ratFunk',
      ));
    } else {
      merke(const Schritt(
        'pruefFunk',
        Befund.uebersprungen,
        hinweis: 'n_dialoge.funkAus',
      ));
    }


    // ── 3. Nur in der Naehe ────────────────────────────────────────────
    //
    // ZUERST, nicht zuletzt. Wer den Schalter an hat, soll nicht erst drei
    // rote Zeilen sehen und dann erfahren, dass er sie selbst verursacht hat.
    if (umgebung.nurNahbereich) {
      merke(const Schritt('pruefNahbereich', Befund.hinweis));
      for (final s in const ['pruefRelay', 'pruefAngemeldet', 'pruefLager']) {
        merke(Schritt(s, Befund.uebersprungen));
      }
      return Testbericht(schritte);
    }

    // ── 3a. Internet ───────────────────────────────────────────────────
    //
    // DIE ERSTE FRAGE, DIE JEDER HAT: liegt es an mir oder am Server? Bis
    // 22.12.2026 stand ohne Netz nur "keine offene Verbindung zum Relay" da.
    //
    // ANTWORTET DER SERVER, IST DIE FRAGE BEANTWORTET. Deshalb wird er zuerst
    // gefragt und erst danach nach dem Netz gesehen; gezeigt wird es in der
    // Reihenfolge, in der man sucht.
    final tor = umgebung.torProxy;
    final r = await _messen(_frageServer);
    final lage = r.$1 == null
        ? Netzlage.da
        : await netzlage(umgebung.relay,
            ohneNamen: tor != null || istOnion(umgebung.relay));
    merke(switch (lage) {
      Netzlage.da => const Schritt('n_leitung.pruefInternet', Befund.gut),
      Netzlage.keinNetz => const Schritt(
          'n_leitung.pruefInternet', Befund.schlecht,
          hinweis: 'n_leitung.keinNetz', rat: 'n_leitung.ratNetz'),
      Netzlage.keinInternet => const Schritt(
          'n_leitung.pruefInternet', Befund.schlecht,
          hinweis: 'n_leitung.keinInternet', rat: 'n_leitung.ratInternet'),
    });
    if (lage != Netzlage.da) {
      // NUR EINE ROTE ZEILE, und zwar die, an der man etwas tun kann.
      for (final s in [
        if (tor != null) 'pruefTor',
        'pruefRelay',
        'pruefAngemeldet',
        'pruefLager'
      ]) {
        merke(Schritt(s, Befund.uebersprungen));
      }
      return Testbericht(schritte);
    }

    // ── 3b. Tor ────────────────────────────────────────────────────────
    //
    // SEIT 27.09.2026. Auf einem S25 stand "Ueber Tor verbinden" an, Orbot
    // war nicht installiert (nur der Tor Browser, der anderen Apps keinen
    // Proxy gibt). Der Bildschirm sagte "keine offene Verbindung zum Relay",
    // und als letzten Fehler "Connection refused ... 127.0.0.1, port = 40654"
    // — Dart nennt dort den EIGENEN Absender-Port, nicht 9050. Nichts davon
    // fuehrte zum Schalter. Jetzt wird der Proxy selbst gefragt, und zwar mit
    // dem SOCKS5-Gruss: ein offener Port allein koennte auch etwas anderes sein.
    if (tor != null) {
      final t = await _messen(() => _pruefeSocks(tor));
      merke(Schritt('pruefTor', t.$1 == null ? Befund.gut : Befund.schlecht,
          hinweis: t.$1 == null
              ? 'n_leitung.torDa'
              : t.$1!.hinweis ?? 'n_leitung.torWeg',
          werte: {'wo': '${tor.host}:${tor.port}'},
          rat: t.$1 == null ? null : 'n_leitung.ratTor',
          dauer: t.$2));
      if (t.$1 != null) {
        for (final s in const ['pruefRelay', 'pruefAngemeldet', 'pruefLager']) {
          merke(Schritt(s, Befund.uebersprungen));
        }
        return Testbericht(schritte);
      }
    }

    // ── 3. Relay: Verbindung ───────────────────────────────────────────
    // Gefragt wurde schon oben ([_frageServer]).
    if (r.$1 case final g?) {
      merke(_schlecht('pruefRelay', g, r.$2,
          sonst: 'n_leitung.serverWeg',
          // Zu einer Absage steht im Satz selbst, was zu tun ist.
          rat: switch (g.hinweis) {
            // Die Leitung war eben noch offen: dann liegt es nicht daran,
            // dass dieses Netz BitDM sperrt.
            'n_leitung.leitungTot' ||
            'n_leitung.keineAntwort' =>
              'n_leitung.ratGleich',
            'n_leitung.nurHttps' ||
            'n_server.torNoetig' ||
            'n_geraete.listeAelter' =>
              null,
            final h? when h.startsWith('relay.') => null,
            _ => 'n_leitung.ratServer',
          }));
      for (final s in const ['pruefAngemeldet', 'pruefLager']) {
        merke(Schritt(s, Befund.uebersprungen));
      }
      return Testbericht(schritte);
    }
    merke(Schritt('pruefRelay', Befund.gut, dauer: r.$2));

    // ── 4. Angemeldet? ─────────────────────────────────────────────────
    //
    // Das eigene Buendel abholen. Kommt es, kennt der Relay diese Adresse —
    // und das ist die Voraussetzung dafuer, dass jemand eine Sitzung mit ihr
    // aufbauen kann. Ein stiller Fehlschlag genau hier war der Grund, warum
    // die App nach einem Serverwechsel lautlos verstummte.
    final a = await _messen(() async {
      await umgebung.relayClient!.fetchBundle(ich);
    });
    merke(a.$1 == null
        ? Schritt('pruefAngemeldet', Befund.gut, dauer: a.$2)
        : a.$1!.hinweis == 'n_leitung.idWeg'
            ? _schlecht('pruefAngemeldet', a.$1!, a.$2,
                sonst: 'n_leitung.idWeg', rat: 'n_leitung.ratIdWeg')
            : _schlecht('pruefAngemeldet', a.$1!, a.$2,
                sonst: 'n_leitung.serverWeg', rat: 'n_leitung.ratServer'));

    // ── 5. Zwischenlager, den ganzen Weg ───────────────────────────────
    // Auch im Browser (seit 25.12.2026): dort zeigt er zugleich, ob das Lager
    // die Web-App ueberhaupt zulaesst (CORS).
    final l = await _messen(_lagerDurchstich);
    merke(l.$1 == null
        ? Schritt('pruefLager', Befund.gut, dauer: l.$2)
        : _schlecht('pruefLager', l.$1!, l.$2,
            sonst: 'n_leitung.lagerWeg', rat: 'n_leitung.ratLager'));

    return Testbericht(schritte);
  }

  Schritt _schlecht(String schluessel, _Grund g, Duration dauer,
          {required String sonst, String? rat}) =>
      Schritt(schluessel, Befund.schlecht,
          hinweis: g.hinweis ?? sonst,
          werte: g.werte,
          detail: g.detail,
          rat: rat,
          dauer: dauer);

  /// Steht die Leitung, und antwortet jemand am anderen Ende?
  Future<void> _frageServer() async {
    final c = umgebung.relayClient;
    if (c == null || !c.isConnected) {
      // Der haeufigste Fehler beim Selbstbauen soll nicht wie ein Netzfehler
      // aussehen.
      if (!serverWegTaugt(umgebung.relay)) {
        throw const _Befundet('n_leitung.nurHttps');
      }
      if (istOnion(umgebung.relay) && umgebung.torProxy == null) {
        throw const _Befundet('n_server.torNoetig');
      }
      if (listeAelter) throw const _Befundet('n_geraete.listeAelter');
      // Der Server hat gesagt, warum er nicht will.
      final a = absage;
      throw _Befundet(a == null ? 'n_leitung.serverWeg' : 'relay.${a.name}');
    }
    // OFFEN HEISST NICHT LEBENDIG. Bis 22.12.2026 war hier Schluss: der
    // Schritt stand auf gut, waehrend die Leitung seit Minuten alles
    // schluckte. Ist sie tot, verbindet die App danach von selbst neu.
    if (!await c.lebt(frist: const Duration(seconds: 10))) {
      throw const _Befundet('n_leitung.leitungTot');
    }
  }

  /// Marke holen, hochladen, herunterladen, vergleichen, wegwerfen.
  ///
  /// KEIN EINZIGER SCHRITT DAVON DARF FEHLEN. Eine Marke zu bekommen beweist
  /// nur, dass der Relay sein Geheimnis hat. Hochladen beweist, dass das Lager
  /// dasselbe Geheimnis hat und Platz. Herunterladen beweist, dass nginx den
  /// Weg kennt. Erst der Vergleich beweist, dass wirklich dieselben Bytes
  /// ankamen.
  Future<void> _lagerDurchstich() async {
    final kennung = _kennung();
    final probe = Uint8List.fromList(
        List<int>.generate(64, (_) => _zufall.nextInt(256)));

    final marke = await umgebung.relayClient!.holeMarke(kennung, probe.length);

    final lager = umgebung.lagerClient();
    try {
      await lager.lege(
        Marke(
          kennung: marke.kennung,
          groesse: marke.groesse,
          ablauf: marke.ablauf,
          marke: marke.marke,
        ),
        probe,
      );

      final zurueck =
          await lager.hole(kennung, erwarteteGroesse: probe.length);
      if (zurueck.length != probe.length) {
        throw LagerException(
            'zurueck kamen ${zurueck.length} statt ${probe.length} Byte');
      }
      for (var i = 0; i < probe.length; i++) {
        if (zurueck[i] != probe[i]) {
          throw const LagerException('die Bytes kamen veraendert zurueck');
        }
      }
    } finally {
      // AUFRAEUMEN AUCH IM FEHLERFALL. Sonst bleibt bei jedem Testlauf ein
      // Rest liegen, und irgendwann ist das Lager voll mit Proben.
      try {
        await lager.wirfWeg(kennung);
      } catch (_) {}
      lager.schliesse();
    }
  }

  String _kennung() {
    const zeichen = 'abcdefghijklmnopqrstuvwxyz234567';
    return List.generate(52, (_) => zeichen[_zufall.nextInt(32)]).join();
  }

  /// Fuehrt [was] aus und gibt (Grund oder null, Dauer) zurueck.
  Future<(_Grund?, Duration)> _messen(Future<void> Function() was) async {
    final start = DateTime.now();
    try {
      await was().timeout(zeitgrenze);
      return (null, DateTime.now().difference(start));
    } on TimeoutException {
      return (
        (
          hinweis: 'n_leitung.keineAntwort',
          werte: {'sek': '${zeitgrenze.inSeconds}'},
          detail: null
        ),
        DateTime.now().difference(start)
      );
    } catch (e) {
      return (_grund(e), DateTime.now().difference(start));
    }
  }

  /// Macht aus einer Ausnahme etwas, das man vorlesen kann.
  ///
  /// OHNE KENNUNGEN UND ADRESSEN: der Bericht wird abfotografiert und
  /// weitergeschickt. Was hier steht, soll den Fehler benennen und sonst
  /// nichts verraten. Die eigenen Texte der Ausnahmen gehen nicht mit: sie
  /// sind deutsch und fuer den, der im Quelltext sucht.
  static _Grund _grund(Object e) {
    _Grund g(String? hinweis, [String? detail]) =>
        (hinweis: hinweis, werte: const {}, detail: detail);
    if (e is _Befundet) return g(e.hinweis);
    if (e is LagerVoll) return g('n_leitung.lagerVoll');
    if (e is LagerException) {
      return g(null, e.status == null ? null : 'HTTP ${e.status}');
    }
    if (e is RelayException) {
      if (e.absage case final a?) return g('relay.${a.name}');
      if (e.statusCode == 404) return g('n_leitung.idWeg');
      return g(null, e.statusCode == null ? null : 'HTTP ${e.statusCode}');
    }
    // NICHT e.message: darin steht der Name des Servers ("Failed host
    // lookup: '…'"), und der Bericht wird weitergeschickt.
    if (e is SocketException) return g(null, e.osError?.message);
    if (e is HandshakeException) return g(null, 'TLS');
    if (e is HttpException) return g(null, e.message);
    return g(null, e.runtimeType.toString());
  }
}
