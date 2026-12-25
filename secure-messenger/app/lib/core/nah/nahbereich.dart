// nahbereich.dart — was der Funk sieht, mit dem, was die App weiss.
//
// Die Schicht dazwischen. Unter ihr liegt funk.dart, das Bytes und
// Geraeteadressen kennt; ueber ihr liegt die Wegwahl, die von Bluetooth nichts
// wissen will. Hier treffen sich beide: aus einem Sechser wird ein Kontakt,
// aus einem Kontakt ein Geraet.
//
// ═══════════════════════════════════════════════════════ DIE FUENF AUFGABEN
//
// 1. AUSSENDEN. Je Kontakt ein eigenes Leuchtfeuer (leuchtfeuer.dart sagt
//    warum). Zwanzig passen in eine Werbung, siehe [Nahbereich.jeWerbung].
//    Wer mehr Kontakte hat, sendet sie reihum.
//
// 2. ERKENNEN. Der Funk liefert zwanzig Sechser je Werbung, von denen die
//    allermeisten Fuellbytes sind. Die Tabelle sagt, welcher davon zu wem
//    gehoert — ein Hashzugriff, kein Rechnen.
//
// 3. PRUEFEN, ob hinter einem Leuchtfeuer wirklich der Kontakt steht. Ein
//    Leuchtfeuer ist oeffentlich und beweist fuer sich genommen nichts. Ein
//    Geraet gilt erst als erreichbar, wenn es eine Probe beantwortet hat
//    (siehe "Die Gegenprobe" unten).
//
// 4. BUCHFUEHREN, wer gerade in Reichweite ist. Mit Zeitstempel, denn
//    "gesehen" wird man einmal, "in Reichweite" ist man eine Weile.
//
// 5. EIN AUSGANG SEIN fuer die Wegwahl. Jeder Rahmen geht versiegelt hinaus
//    und wird beim Empfang geprueft (rahmen.dart). Was die Pruefung nicht
//    besteht oder schon einmal da war, wird verworfen.
//
// ═══════════════════════════════════════════════════════════ DIE GEGENPROBE
//
// Sieht V das Leuchtfeuer von A an Geraet D, schickt V an D eine Probe: 16
// Zufallsbytes, versiegelt mit dem Schluessel V an A. Nur wer das gemeinsame
// Geheimnis hat, kann sie lesen. A schickt dieselben 16 Byte versiegelt mit
// dem Schluessel A an V zurueck. Erst dann traegt V das Geraet D fuer A ein.
//
// Wer das Geheimnis nicht hat, bekommt also eine Probe, die er nicht lesen
// kann, und danach nichts mehr. Ein schon bewiesenes Geraet bleibt Ziel, was
// immer daneben sonst noch wirbt.
//
// ══════════════════════════════════════════ WAS HIER BEWUSST NICHT PASSIERT
//
// Es gibt KEINE Anwesenheitsanzeige nach aussen. Diese Klasse weiss, wer in
// Reichweite ist, und die Oberflaeche bekommt es nicht zu sehen — so steht es
// im Entwurf, und der Grund ist, dass ein Messenger ohne Telefonnummer nicht
// stattdessen Anwesenheit verraten soll. Die Angabe wird gebraucht, um einen
// Weg zu waehlen, und fuer sonst nichts.
//
// [neuInReichweite] ist kein Bruch damit, sondern derselbe Satz: sie geht an
// den Kern, damit er nachschicken kann, was liegengeblieben ist — nicht an die
// Oberflaeche. Wer sie irgendwann bis dorthin durchreicht, hat die
// Anwesenheitsanzeige gebaut, die hier ausgeschlossen ist.

import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart' show SecretKey;

import 'funk.dart';
import 'leuchtfeuer.dart';
import 'rahmen.dart';
import 'reisefunk.dart';
import 'wegwahl.dart';
import 'weiterreichen.dart';

/// Ein Umschlag, der ueber die Naehe hereinkam, MIT Absender.
///
/// WARUM DER ABSENDER NICHT IM UMSCHLAG STEHT
/// Beim Relay liefert der Server das Feld `from`. Hier gibt es keinen Server,
/// und die naheliegende Loesung — die eigene Adresse vor den Chiffretext
/// schreiben — waere genau der Fehler, gegen den leuchtfeuer.dart gebaut ist:
/// eine dauerhafte Kennung in der Luft.
///
/// Deshalb kommt der Absender aus der Marke des Rahmens, und er ist bewiesen:
/// der Rahmen liess sich mit dem Schluessel genau dieses Kontakts oeffnen.
class NahUmschlag {
  const NahUmschlag(this.von, this.umschlag);

  /// Die BitDM-Adresse des Kontakts.
  final String von;
  final Uint8List umschlag;
}

/// Ein Kontakt, den wir gerade erreichen koennen. Das Geraet hat eine Probe
/// beantwortet.
class InReichweite {
  InReichweite({
    required this.adresse,
    required this.geraet,
    required this.rssi,
    required this.zuletzt,
  });

  final String adresse;
  String geraet;
  int rssi;
  DateTime zuletzt;
}

/// Was im Rahmen steht — ein Byte, und es entscheidet alles Weitere.
///
/// WARUM UEBERHAUPT EIN TYP: ueber dieselbe Strecke gehen Dinge, die nichts
/// miteinander zu tun haben. Ein Umschlag ist verschluesselt und setzt eine
/// Sitzung voraus; eine Buendel-Anfrage ist gerade das, was man schickt, WEIL
/// es noch keine gibt. Ohne Typbyte muesste der Empfaenger raten, und raten
/// heisst hier: eine funktionierende Sitzung mit einem Fehlversuch
/// beschaedigen.
///
/// Seit Funkrahmen-Fassung 2 steht der Typ IM versiegelten Teil. Wer mithoert,
/// sieht also nicht einmal, ob ein Buendel oder eine Nachricht unterwegs ist,
/// nur wie lang der Rahmen ist.
class Nahtyp {
  /// Ein verschluesselter Umschlag. Der Weg, der am 29.07.2026 zwischen zwei
  /// echten Telefonen ohne Netz bewiesen wurde.
  static const int umschlag = 0;

  /// "Schick mir dein Schluesselbuendel." Ohne Nutzlast.
  static const int buendelAnfrage = 1;

  /// Das Buendel, als JSON in UTF-8. Ohne Adresse und ohne
  /// Identitaetsschluessel: beides kennt der Empfaenger schon aus der
  /// Kontaktliste.
  static const int buendelAntwort = 2;

  /// Die Gegenprobe: 16 Zufallsbytes. Bleibt in dieser Klasse.
  static const int probe = 3;

  /// Die Antwort darauf: dieselben 16 Byte. Bleibt in dieser Klasse.
  static const int probeAntwort = 4;
}

/// Alles, was ueber die Naehe kommt und KEIN Umschlag ist.
///
/// Getrennt vom Umschlag-Strom, weil der Kern damit etwas voellig anderes tut
/// — und weil ein Umschlag-Empfaenger, der ploetzlich JSON bekaeme, es der
/// Entschluesselung vorwerfen wuerde statt hierher zu zeigen.
class NahSonderpost {
  const NahSonderpost(this.von, this.typ, this.nutzlast);

  final String von;
  final int typ;
  final Uint8List nutzlast;
}

/// Wo ein Leuchtfeuer zuletzt zu sehen war, BEVOR das Geraet bewiesen ist.
class _Sichtung {
  _Sichtung(this.geraet, this.rssi, this.zuletzt);
  final String geraet;
  final int rssi;
  final DateTime zuletzt;
}

/// Eine Probe, auf deren Antwort wir warten.
class _Probe {
  _Probe(this.adresse, this.geraet, this.frage, this.seit);
  final String adresse;
  final String geraet;
  final Uint8List frage;
  final DateTime seit;
  DateTime? gesendet;
}

class Nahbereich implements Ausgang {
  Nahbereich({
    required Nahfunk funk,
    DateTime Function()? uhr,
    this.vergessenNach = const Duration(seconds: 90),
    this.wechselAlle = const Duration(seconds: 4),
    this.probeFrist = const Duration(seconds: 20),
    this.probeAbstand = const Duration(seconds: 5),
    this.warteFrist = const Duration(seconds: 8),
    this.reisetakt = const Reisetakt(),
  })  // Der Hinweis prefer_initializing_formals laesst sich hier nicht
      // befolgen: er wollte `this._funk`, und Dart erlaubt keine benannten
      // Parameter mit Unterstrich. Das Feld privat zu lassen ist richtiger,
      // als es fuer eine Pruefregel oeffentlich zu machen.
      // ignore: prefer_initializing_formals
      : _funk = funk,
        _jetzt = uhr ?? DateTime.now;

  final Nahfunk _funk;
  final DateTime Function() _jetzt;
  final _zufall = Random.secure();

  /// Zeiten fuer das Weiterreichen (reisefunk.dart).
  final Reisetakt reisetakt;

  /// Laeuft nur, wenn "Fuer andere weiterreichen" an ist.
  Reisefunk? _reise;

  /// Der Satz, der gerade in der Werbung steht. Der erste daraus ist der Gruss
  /// an Fremde (reisefunk.dart).
  List<Uint8List> _aufSendung = const [];

  /// Wie viele Leuchtfeuer in EINE Werbung gehen.
  ///
  /// ZWANZIG, NICHT VIERZIG. Gemessen waren am 26.07.2026 240 Byte, also 40
  /// Stueck. Seit die Leuchtwerbung verbindbar ist (29.07.2026), lehnt das
  /// S25 Ultra 240 Byte ab, und NahfunkKanal.kt sendet deshalb 120 Byte:
  /// `JE_WERBUNG = WERBUNG_BYTES / LEUCHTFEUER_BYTES`, also 20.
  ///
  /// Bis 2.3.1 stand hier trotzdem 40. Wer mehr als 20 Nahkontakte hatte,
  /// bekam jede Werbung mit FORM abgelehnt und war fuer ALLE unsichtbar, nicht
  /// nur fuer die zu vielen.
  /// test/nah/leuchtfeuer_anzahl_test.dart liest die Zahl aus der
  /// Kotlin-Datei und vergleicht.
  static const int jeWerbung = 20;

  /// Wie lange jemand als "in Reichweite" gilt, nachdem er zuletzt gesehen
  /// wurde.
  ///
  /// Grosszuegig, und das mit Absicht: eine Werbung geht auch mal unter,
  /// und jemanden zu frueh zu vergessen hiesse, eine Nachricht liegen zu
  /// lassen, obwohl der andere neben einem steht. Zu spaet zu vergessen kostet
  /// dagegen nur einen Verbindungsversuch, der scheitert.
  final Duration vergessenNach;

  /// Wie oft die ausgesendeten Leuchtfeuer wechseln, wenn es mehr als
  /// [jeWerbung] Kontakte gibt.
  final Duration wechselAlle;

  /// Wie lange eine Probe auf ihre Antwort wartet. Danach bekommt das Geraet
  /// bei der naechsten Sichtung eine neue.
  final Duration probeFrist;

  /// Wie oft dieselbe Probe hoechstens erneut hinausgeht, solange sie offen
  /// ist. Eine Werbung kommt mehrmals je Sekunde; ohne Abstand ginge mit jeder
  /// eine Probe hinaus.
  final Duration probeAbstand;

  /// Wie lange [schickeSonder] auf eine laufende Probe wartet.
  ///
  /// DER FALL, FUER DEN ES DAS GIBT: A hat uns schon bewiesen und fragt nach
  /// dem Buendel. Unsere Probe an A ist noch unterwegs. Ohne Warten ginge die
  /// Antwort ins Leere, und die Nachricht von A wartete, bis A einmal weg
  /// war und wiederkommt.
  final Duration warteFrist;

  /// BEWIESEN: Kontakte, deren Geraet eine Probe beantwortet hat.
  final _reichweite = <String, InReichweite>{};

  /// GESEHEN, aber nicht bewiesen: wo das Leuchtfeuer zuletzt auftauchte.
  /// Dorthin geht eine Probe, und dorthin geht unsere Antwort auf eine
  /// Probe des Kontakts.
  final _gesichtet = <String, _Sichtung>{};

  /// Offene Proben, je Kontakt und Geraet.
  final _proben = <String, _Probe>{};

  /// Hoechstens so viele offene Proben, damit fremde Werbung keinen
  /// unbegrenzten Speicher belegt.
  static const int _probenMax = 64;

  static const int _frageLaenge = 16;

  /// Wer auf einen Beweis wartet, siehe [warteFrist].
  final _wartende = <String, List<Completer<void>>>{};

  /// Schluessel je Richtung, Kontakt und Fenster. HKDF ist billig, aber
  /// nicht umsonst, und dieselben drei Fenster kommen immer wieder.
  final _schluessel = <String, Future<SecretKey>>{};

  /// Nonces, die schon da waren, je Kontakt und Fenster. Gegen das
  /// Wiedereinspielen.
  ///
  /// NUR IM SPEICHER, ein Neustart leert sie. Das genuegt, weil die Ebenen
  /// darueber Doppeltes selbst erkennen: ein Umschlag faellt bei Signal heraus,
  /// eine Probenantwort findet keine offene Probe, und eine Buendel-Anfrage
  /// bekommt keine Antwort, sobald eine Sitzung steht
  /// (real_messenger_core.dart, `_schickeBuendelUeberFunk`).
  final _nonces = <String, Set<String>>{};

  /// Mehr nimmt ein Kontakt in einem Fenster nicht an. Dorthin kommt nur, wer
  /// das Geheimnis hat; zwanzig Rahmen in der Minute sind schon viel.
  static const int _noncesMax = 4096;

  /// Je Geraet eine Kette: was an dasselbe Geraet geht, geht nacheinander.
  /// Der native Teil nimmt je Geraet nur eine Sendung an (BESETZT), und
  /// Probe, Antwort und Nachricht koennen sich sonst ueberholen.
  final _sendeKetten = <String, Future<void>>{};

  /// Eingehende Rahmen nacheinander. Das Oeffnen ist asynchron; ohne Kette
  /// koennten zwei Umschlaege desselben Kontakts die Plaetze tauschen.
  Future<void> _eingangsKette = Future<void>.value();

  final _eingang = StreamController<NahUmschlag>.broadcast();

  /// Wer gerade NEU in Reichweite gekommen ist.
  ///
  /// NUR DER UEBERGANG "war weg -> ist da", und "da" heisst seit Fassung 2:
  /// bewiesen. Eine Werbung kommt mehrmals je Sekunde und je Geraet; wer
  /// daran etwas haengt, haengt es an einen Dauerstrom.
  ///
  /// WOZU: ohne diese Meldung erfaehrt niemand ueber dieser Schicht, dass ein
  /// Weg aufgegangen ist. Beim Relay uebernimmt das `connect`. Mit "nur in der
  /// Naehe" gibt es kein Verbinden — und damit gab es dort auch keinen
  /// Nachversand: eine Nachricht blieb auf "sending" stehen, obwohl der
  /// Empfaenger wieder danebenstand. Das ist Regel 4 aus wegwahl.dart, und sie
  /// galt in genau dem Modus nicht, in dem die Naehe der einzige Weg ist.
  final _neuDa = StreamController<String>.broadcast();

  /// Was ueber die Naehe kam und kein Umschlag war.
  final _sonderpost = StreamController<NahSonderpost>.broadcast();

  /// Buendel-Anfragen und -Antworten. Wer sie beantwortet, weiss der Kern.
  Stream<NahSonderpost> get sonderpost => _sonderpost.stream;

  List<NahKontakt> _kontakte = const [];
  Map<String, NahKontakt> _kontaktNach = const {};
  LeuchtfeuerTabelle? _tabelle;

  /// Die eigenen Leuchtfeuer, eines je Kontakt, in derselben Reihenfolge,
  /// und das Fenster, fuer das sie gelten.
  ///
  /// BEIDE WERDEN ZUSAMMEN GESETZT, in einem Schritt ohne Wartepunkt. Ein
  /// Rahmen nimmt Marke und Schluessel aus demselben Fenster; stammte die
  /// Marke aus dem alten und der Schluessel aus dem neuen, liesse ihn der
  /// Empfaenger zu Recht durchfallen.
  List<Uint8List> _eigene = const [];
  int _fenster = 0;

  /// Fuer welches Fenster zuletzt ein Neubau angestossen wurde. Vor dem
  /// Wartepunkt gesetzt, damit der Takt nicht zweimal baut.
  int _geplantFuer = 0;

  Timer? _wechsel;
  StreamSubscription<Gesehen>? _sicht;
  StreamSubscription<Eingegangen>? _post;
  bool _laeuft = false;

  /// Zaehlt jedes [vergiss]. Was vor einem Wartepunkt begann und danach eine
  /// andere Zahl vorfindet, gehoert zu einem Lauf, den es nicht mehr gibt: es
  /// legt nichts mehr ab, gibt nichts weiter und sendet nichts.
  int _lauf = 0;

  /// Umschlaege, die ueber die Naehe hereingekommen sind.
  Stream<NahUmschlag> get eingang => _eingang.stream;

  /// Meldet einen Kontakt, sobald er wieder in Reichweite ist. Siehe [_neuDa].
  Stream<String> get neuInReichweite => _neuDa.stream;

  /// Wer gerade in Reichweite ist, und zwar bewiesen. Fuer den
  /// Verbindungstest und den Buendelweg im Kern.
  List<String> get inReichweite {
    _vergiss();
    return _reichweite.keys.toList();
  }

  /// Ob der Funk WIRKLICH laeuft.
  ///
  /// Nicht "ist eingeschaltet" und nicht "wurde eingerichtet", sondern: es
  /// geht etwas auf Sendung. Der Unterschied ist keine Wortklauberei — der
  /// Fruehausstieg bei leerer Kontaktliste (siehe `starte`) kehrt VOR
  /// `_laeuft = true` um, und genau dieser Fall sah von aussen lange aus wie
  /// ein laufender Funk.
  ///
  /// Der Verbindungstest fragt hier und nicht beim Kern nach. Der Kern weiss
  /// nur, was er aufgetragen hat; ob es ausgefuehrt wurde, weiss diese
  /// Klasse.
  bool get laeuft => _laeuft;

  @override
  bool get bereit {
    _vergiss();
    return _laeuft && _reichweite.isNotEmpty;
  }

  /// Ob GENAU [an] in Reichweite ist — die Frage, die die Wegwahl stellt.
  ///
  /// [bereit] sagt nur "irgendwer ist da" und taugt fuer den groben Blick
  /// ("lohnt ein Nachversand"). Fuer eine einzelne Nachricht ist es die
  /// falsche Frage: mit einem Nachbarn in Reichweite ging jede Nachricht an
  /// jeden anderen Kontakt "ueber die Naehe" — und scheiterte dort an
  /// NICHT_DA.
  @override
  bool bereitFuer(String an) {
    _vergiss();
    return _laeuft && _reichweite.containsKey(an);
  }

  @override
  Future<void> schicke(String an, Uint8List umschlag) async {
    _vergiss();
    await _schickeBewiesen(an, Nahtyp.umschlag, umschlag);
  }

  /// Schickt etwas, das kein Umschlag ist — eine Buendel-Anfrage oder -Antwort.
  ///
  /// Wartet bis [warteFrist], falls der Kontakt gerade gesehen, aber noch
  /// nicht bewiesen ist.
  Future<void> schickeSonder(String an, int typ, Uint8List nutzlast) async {
    _vergiss();
    if (!_reichweite.containsKey(an)) await _warteAufBeweis(an);
    await _schickeBewiesen(an, typ, nutzlast);
  }

  /// An das bewiesene Geraet von [an], und nur dorthin.
  Future<void> _schickeBewiesen(String an, int typ, Uint8List inhalt) async {
    final wer = _reichweite[an];
    if (wer == null) {
      throw FunkFehler('NICHT_DA', '$an ist nicht in Reichweite');
    }
    await _sendeAn(an, wer.geraet, typ, inhalt);
  }

  /// Versiegelt und schickt an ein bestimmtes Geraet.
  ///
  /// DIE MARKE VORNEWEG, und ohne sie kommt nichts an.
  ///
  /// ANDROID GIBT JEDER ROLLE EINE EIGENE ZUFALLSADRESSE. Die Adresse, unter
  /// der wir werben, ist NICHT die, unter der wir eine GATT-Verbindung
  /// aufbauen. Der Empfaenger kennt uns aber nur von der Werbung her —
  /// gemessen am 29.07.2026: gesendet von 47:E3:CD:3C:76:54, empfangen von
  /// 49:57:AC:37:64:E6, "Absender: 0 Treffer". Der Umschlag kam vollstaendig
  /// an und wurde verworfen, weil niemand sagen konnte, von wem.
  ///
  /// Die Marke loest das, ohne etwas preiszugeben: es ist genau das
  /// Leuchtfeuer, das wir fuer DIESEN Kontakt ohnehin oeffentlich aussenden.
  /// Der Empfaenger schlaegt es in derselben Tabelle nach, mit der er uns
  /// erkennt, und nimmt den Schluessel fuer genau diesen Kontakt und dieses
  /// Fenster. Laesst sich der Rahmen damit oeffnen, ist der Absender bewiesen.
  Future<void> _sendeAn(
      String an, String geraet, int typ, Uint8List inhalt) async {
    // Marke und Fenster OHNE Wartepunkt dazwischen lesen, siehe [_eigene].
    final k = _kontaktNach[an];
    final i = _kontakte.indexWhere((x) => x.adresse == an);
    final eigene = _eigene;
    final fenster = _fenster;
    final lauf = _lauf;
    if (k == null || i < 0 || i >= eigene.length) {
      throw FunkFehler('KEIN_FEUER', 'kein Leuchtfeuer fuer $an');
    }
    final rahmen = await Funkrahmen.versiegle(
      schluessel: await _schluesselFuer(k, fenster, ausgehend: true),
      marke: eigene[i],
      typ: typ,
      inhalt: inhalt,
    );
    await _nachGeraet(geraet, () {
      if (lauf != _lauf) throw const FunkFehler('NICHT_DA', 'Funk angehalten');
      return _funk.sende(geraet, rahmen);
    });
  }

  Future<void> _nachGeraet(String geraet, Future<void> Function() aufgabe) {
    final vorher = _sendeKetten[geraet] ?? Future<void>.value();
    final lauf = vorher.then((_) => aufgabe());
    // Die Kette selbst kennt keine Fehler, sonst ginge nach einem einzigen
    // Fehlschlag nichts mehr an dieses Geraet. Der Aufrufer bekommt [lauf]
    // und damit den Fehler.
    final ende = lauf.then<void>((_) {}, onError: (Object _) {});
    _sendeKetten[geraet] = ende;
    unawaited(ende.then((_) {
      if (identical(_sendeKetten[geraet], ende)) _sendeKetten.remove(geraet);
    }));
    return lauf;
  }

  Future<SecretKey> _schluesselFuer(NahKontakt k, int fenster,
          {required bool ausgehend}) =>
      _schluessel.putIfAbsent(
        '${ausgehend ? 'aus' : 'ein'}|${k.adresse}|$fenster',
        () => Funkrahmen.schluessel(
          geheimnis: k.geheimnis,
          von: ausgehend ? _eigenerOeffentlicher : k.identitaet,
          an: ausgehend ? k.identitaet : _eigenerOeffentlicher,
          fenster: fenster,
        ),
      );

  /// Faengt an, sich zu zeigen und zu suchen.
  ///
  /// [eigenerOeffentlicher] ist der eigene Identitaetsschluessel, 32 Byte ohne
  /// Typbyte — er geht in jedes ausgesendete Leuchtfeuer ein, damit sich die
  /// Richtung nicht vertauschen laesst, und in jeden Rahmenschluessel.
  ///
  /// [weiter]: traegt auch fuer andere (docs/WEITERREICHEN.md). Ohne laeuft
  /// alles wie immer, und Rahmen von Fremden fallen weg.
  Future<void> starte({
    required List<NahKontakt> kontakte,
    required Uint8List eigenerOeffentlicher,
    Weiterreichen? weiter,
  }) async {
    vergiss();
    // WIRD WAEHREND DES AUFBAUS ANGEHALTEN, ist er hinfaellig: alles aus und
    // ein Fehler, damit niemand den Funk fuer eingerichtet haelt.
    final lauf = _lauf;
    Future<void> gilt() async {
      if (lauf == _lauf) return;
      try {
        await _funk.allesAus();
      } on FunkFehler {
        // Wie in [halt].
      }
      throw const FunkFehler('NICHT_DA', 'Funk angehalten');
    }

    await _schalteAb();
    await gilt();
    if (kontakte.isEmpty && weiter == null) {
      // Ohne Kontakte gibt es nichts auszusenden und niemanden zu finden.
      // Trotzdem zu senden hiesse, eine Werbung aus reinen Fuellbytes in die
      // Gegend zu rufen — Funkverkehr ohne jeden Zweck. Wer weiterreicht, hat
      // einen: dann finden ihn die, fuer die er traegt.
      return;
    }
    _reise = weiter == null
        ? null
        : (Reisefunk(
            funk: _funk,
            kern: weiter,
            gruss: () => _aufSendung.firstOrNull,
            takt: reisetakt,
            panne: _eingangPanne,
          )..starte());
    _kontakte = kontakte;
    _kontaktNach = {for (final k in kontakte) k.adresse: k};
    _eigenerOeffentlicher = eigenerOeffentlicher;

    _funk.horcheAuf();
    await _baueFuerJetzt();
    await gilt();

    _sicht = _funk.gesehen.listen(_sah);
    _post = _funk.eingang.listen(_kamAn);

    await _funk.postfachAuf(begegnungen: weiter != null);
    await _funk.sucheAn();
    await gilt();
    _laeuft = true;

    _wechsel = Timer.periodic(wechselAlle, (_) => _tick());
  }

  Uint8List _eigenerOeffentlicher = Uint8List(0);
  int _wechselStand = 0;

  /// Vergisst SOFORT, ohne auf das Telefon zu warten, alles ueber die
  /// Kontakte: ihre Geheimnisse, die Schluessel daraus, Marken, Proben und wer
  /// in Reichweite ist. Ab hier wird kein Rahmen mehr angenommen, keine Probe
  /// beantwortet und nichts mehr gesendet, auch nichts fuer Fremde. Den Funk
  /// selbst schaltet [halt] ab.
  ///
  /// GETRENNT VON [halt], weil Sperren und Loeschen das hier zuerst brauchen
  /// und das Telefon sich mit dem Abschalten Zeit lassen darf.
  void vergiss() {
    _lauf++;
    _wechsel?.cancel();
    _wechsel = null;
    _kontakte = const [];
    _kontaktNach = const {};
    _tabelle = null;
    _eigene = const [];
    _reichweite.clear();
    _gesichtet.clear();
    _proben.clear();
    _nonces.clear();
    _schluessel.clear();
    _sendeKetten.clear();
    _lassWartendeFallen('Funk angehalten');
    // Was [weiter] selbst weiss, vergisst sein Besitzer: beim Neuaufsetzen
    // laeuft derselbe Kern weiter ([Weiterreichen.vergiss]).
    _reise?.halt();
    _reise = null;
    _aufSendung = const [];
  }

  Future<void> halt() async {
    vergiss();
    await _schalteAb();
  }

  Future<void> _schalteAb() async {
    await _sicht?.cancel();
    _sicht = null;
    await _post?.cancel();
    _post = null;
    if (_laeuft) {
      _laeuft = false;
      try {
        await _funk.allesAus();
      } on FunkFehler {
        // Beim Abschalten ist ein Fehlschlag kein Fehler: entweder es war
        // ohnehin schon aus, oder Bluetooth ist inzwischen abgeschaltet.
      }
    }
  }

  /// Rechnet Tabelle und eigene Leuchtfeuer fuer das laufende Zeitfenster.
  Future<void> _baueFuerJetzt() async {
    final zeit = _jetzt();
    final fenster = Leuchtfeuer.fensterFuer(zeit);
    _geplantFuer = fenster;
    final lauf = _lauf;
    final tabelle = await LeuchtfeuerTabelle.baue(_kontakte, zeit);
    final eigene = [
      for (final k in _kontakte)
        await Leuchtfeuer.eigenesFuer(
          geheimnis: k.geheimnis,
          eigenerOeffentlicher: _eigenerOeffentlicher,
          zeit: zeit,
        )
    ];
    if (lauf != _lauf) return;
    // Ab hier ohne Wartepunkt: Tabelle, Marken und Fenster wechseln zusammen.
    _tabelle = tabelle;
    _eigene = eigene;
    _fenster = fenster;
    _wechselStand = 0;
    _raeumeFensterAuf(fenster);
    await _sendeStand();
  }

  /// Was aelter ist als das vorige Fenster, laesst sich nicht mehr zuordnen —
  /// die Tabelle fuehrt es nicht. Seine Schluessel und Nonces koennen weg.
  void _raeumeFensterAuf(int fenster) {
    bool alt(String schluessel) =>
        (int.tryParse(schluessel.split('|').last) ?? fenster) < fenster - 1;
    _schluessel.removeWhere((s, _) => alt(s));
    _nonces.removeWhere((s, _) => alt(s));
  }

  /// Sendet den gerade an der Reihe befindlichen Satz aus.
  Future<void> _sendeStand() async {
    if (_eigene.isEmpty) {
      if (_reise == null) return;
      // KEINE KONTAKTE, ABER WIR TRAGEN FUER ANDERE: eine Werbung wie jede
      // andere, nur ohne jemanden darin. Von aussen ist kein Unterschied.
      await _werbeAn([
        Uint8List.fromList([
          for (var i = 0; i < leuchtfeuerLaenge; i++) _zufall.nextInt(256),
        ]),
      ]);
      return;
    }
    final von = _wechselStand;
    final bis = (von + jeWerbung).clamp(0, _eigene.length);
    var satz = _eigene.sublist(von, bis);
    // Am Ende der Liste mit dem Anfang auffuellen, statt eine halbleere
    // Werbung zu senden: sonst waere der letzte Satz kleiner, und die
    // Kontakte darin haetten eine kuerzere Sendezeit als die anderen.
    if (satz.length < jeWerbung && _eigene.length > jeWerbung) {
      satz = [...satz, ..._eigene.take(jeWerbung - satz.length)];
    }
    await _werbeAn(satz);
  }

  Future<void> _werbeAn(List<Uint8List> satz) async {
    final lauf = _lauf;
    try {
      await _funk.werbeAn(satz);
      if (lauf == _lauf) _aufSendung = satz;
    } on FunkFehler catch (e) {
      _eingangPanne('Aussenden ging nicht: ${e.grund}');
    }
  }

  void _tick() {
    // Fensterwechsel geht vor: mit einer veralteten Tabelle findet man
    // niemanden mehr, und man wird auch nicht mehr gefunden.
    if (Leuchtfeuer.fensterFuer(_jetzt()) != _geplantFuer) {
      unawaited(_baueFuerJetzt());
      return;
    }
    if (_eigene.length <= jeWerbung) return;
    _wechselStand = (_wechselStand + jeWerbung) % _eigene.length;
    unawaited(_sendeStand());
  }

  void _sah(Gesehen g) {
    _reise?.sah(g);
    final t = _tabelle;
    if (t == null) {
      return;
    }
    final zeit = _jetzt();

    // AUFRAEUMEN VOR DEM EINTRAGEN, anders als in `_kamAn`.
    //
    // Hier wird nebenbei die Frage beantwortet "war der eben noch weg". Wer
    // einen abgelaufenen Eintrag stehen laesst, beantwortet sie mit nein:
    // derselbe Kontakt taucht nach zehn Minuten wieder auf, sein alter Eintrag
    // wird nur aufgefrischt, und der Uebergang faellt unter den Tisch. Genau
    // daran haengt der Nachversand.
    _vergiss();

    // EIN FENSTER LAG IST ERLAUBT, und das ist wichtiger, als es aussieht.
    //
    // Die Tabelle enthaelt die Leuchtfeuer fuer DREI Fenster: das vorige, das
    // laufende und das naechste (leuchtfeuer.dart, `fensterUmZeit`). Eine im
    // Fenster f gebaute Tabelle stimmt also auch noch in f+1. Wer hier auf
    // `giltNoch` besteht — genaue Gleichheit —, wirft sie schon beim
    // Ueberschreiten der Grenze weg und erkennt bis zum naechsten Takt
    // niemanden mehr. Das waere alle 15 Minuten eine blinde Luecke: genau der
    // Fehler, gegen den das Vor- und Rueckfenster ueberhaupt gebaut wurde,
    // und einer, der sich am Schreibtisch nie zeigt.
    //
    // Zwei Fenster Lag sind dagegen wirklich vorbei. Nachschlagen wuerde dann
    // nichts mehr finden — schaden koennte es nur, indem ein aufgezeichnetes
    // altes Leuchtfeuer laenger gilt, als es soll. Deshalb die Grenze.
    //
    // Nachgebaut wird hier nichts: das ist eine Rechnung je Kontakt und liefe
    // bei jedem Bluetooth-Fund. Dafuer ist der Takt da.
    if (Leuchtfeuer.fensterFuer(zeit) > t.gebautFuer + 1) {
      return;
    }

    for (final l in g.leuchtfeuer) {
      final wer = t.wer(l);
      if (wer == null) continue;
      _gesichtet[wer] = _Sichtung(g.geraet, g.rssi, zeit);
      final da = _reichweite[wer];
      if (da != null && da.geraet == g.geraet) {
        // DASSELBE GERAET, DAS SCHON BEWIESEN IST: nur auffrischen.
        da.rssi = g.rssi;
        da.zuletzt = zeit;
        continue;
      }
      // EIN NEUES GERAET ZEIGT DIESES LEUCHTFEUER. Das alte Ziel bleibt, bis
      // das neue eine Probe beantwortet hat.
      _probiere(wer, g.geraet);

      // KEIN break, UND WAS DAS FUER ZWEI KONTAKTE AUF EINEM GERAET HEISST.
      //
      // Zwei Treffer aus derselben Werbung heissen: zwei Kontakte teilen sich
      // ein Telefon. Beide bekommen ihre eigene Probe, und beide koennen
      // eingetragen werden. Beim Empfang gibt es seit den versiegelten
      // Rahmen keine Verwechslung mehr: die Marke sagt, wer, und der
      // Schluessel beweist es.
    }
  }

  /// Schickt eine Probe an [geraet], ob dort wirklich [wer] steht.
  void _probiere(String wer, String geraet) {
    final schluessel = '$wer|$geraet';
    final zeit = _jetzt();
    var p = _proben[schluessel];
    if (p == null) {
      if (_proben.length >= _probenMax) {
        _eingangPanne('zu viele offene Proben, $geraet wird nicht geprueft');
        return;
      }
      final frage = Uint8List(_frageLaenge);
      for (var i = 0; i < frage.length; i++) {
        frage[i] = _zufall.nextInt(256);
      }
      p = _Probe(wer, geraet, frage, zeit);
      _proben[schluessel] = p;
    }
    final zuletzt = p.gesendet;
    if (zuletzt != null && zeit.difference(zuletzt) < probeAbstand) return;
    p.gesendet = zeit;
    unawaited(_sendeAn(wer, geraet, Nahtyp.probe, p.frage).catchError(
        (Object e) => _eingangPanne('Probe an $geraet ging nicht: $e')));
  }

  /// Wartet, bis [an] bewiesen ist, oder wirft NICHT_DA.
  Future<void> _warteAufBeweis(String an) async {
    final s = _gesichtet[an];
    if (s == null) {
      throw FunkFehler('NICHT_DA', '$an ist nicht in Reichweite');
    }
    final c = Completer<void>();
    (_wartende[an] ??= []).add(c);
    _probiere(an, s.geraet);
    try {
      await c.future.timeout(warteFrist);
    } on TimeoutException {
      throw FunkFehler('NICHT_DA', '$an hat die Probe nicht beantwortet');
    } finally {
      _wartende[an]?.remove(c);
    }
  }

  void _lassWartendeFallen(String grund) {
    for (final liste in _wartende.values) {
      for (final c in liste) {
        if (!c.isCompleted) c.completeError(FunkFehler('NICHT_DA', grund));
      }
    }
    _wartende.clear();
  }

  void _kamAn(Eingegangen e) {
    // KEIN _vergiss() DAVOR, und das ist keine Nachlaessigkeit.
    //
    // Die Frist beantwortet die Frage "kann ich dorthin senden". Hier ist die
    // Frage eine andere: jemand HAT geschrieben. Ob er gerade als erreichbar
    // gilt, spielt fuer das Annehmen keine Rolle — der Rahmen beweist selbst,
    // von wem er ist.
    _eingangsKette = _eingangsKette
        .then((_) => _nimmRahmen(e))
        .catchError((Object f) => _eingangPanne('Rahmen: $f'));
  }

  Future<void> _nimmRahmen(Eingegangen e) async {
    // NUR VERSIEGELTE RAHMEN, und kein Rueckfall auf die Geraeteadresse: die
    // wechselt bei Android ohnehin je Rolle (siehe [_sendeAn]). Entweder der
    // Rahmen oeffnet sich mit dem Schluessel eines Kontakts, oder er ist nicht
    // von einem.
    final t = _tabelle;
    final lauf = _lauf;
    final marke = Funkrahmen.marke(e.umschlag);
    final treffer = marke == null ? null : t?.treffer(marke);
    final k = treffer == null ? null : _kontaktNach[treffer.adresse];
    // ERST DIE KONTAKTE, DANN DIE FREMDEN. Eine Marke ist Zufall und kann
    // aussehen wie der Anfang einer Nachricht von Fremden; umgekehrt findet
    // deren Anfang in der Tabelle niemanden.
    //
    // NICHT ABWARTEN: das Weiterreichen antwortet ueber den Funk, und solange
    // stuenden die Rahmen der Kontakte in der Kette. Die Reihenfolge je Fremdem
    // haelt der Kern selbst (weiterreichen.dart, `_nacheinander`).
    final reise = _reise;
    if (k == null && reise != null && Reisefunk.istReise(e.umschlag)) {
      unawaited(reise.nimm(e).catchError(
          (Object f) => _eingangPanne('Weiterreichen: $f')));
      return;
    }
    if (t == null || marke == null) {
      _eingangPanne('Rahmen von ${e.geraet} verworfen: nicht versiegelt');
      return;
    }
    if (treffer == null || k == null) {
      _eingangPanne('Rahmen von ${e.geraet} verworfen: unbekannte Marke');
      return;
    }
    final offen = await Funkrahmen.oeffne(
      schluessel: await _schluesselFuer(k, treffer.fenster, ausgehend: false),
      rahmen: e.umschlag,
    );
    if (lauf != _lauf) return;
    if (offen == null) {
      // Gefaelscht, verdorben, falsche Richtung oder falsches Fenster. Der
      // Unterschied spielt keine Rolle; geglaubt wird nichts davon.
      _eingangPanne('Rahmen von ${e.geraet} verworfen: Pruefung fehlgeschlagen');
      return;
    }
    if (!_merkeNonce(treffer, offen.nonce)) {
      _eingangPanne('Rahmen von ${e.geraet} verworfen: schon einmal da');
      return;
    }
    switch (offen.typ) {
      case Nahtyp.umschlag:
        if (!_eingang.isClosed) {
          _eingang.add(NahUmschlag(treffer.adresse, offen.inhalt));
        }
      case Nahtyp.probe:
        _beantworteProbe(treffer.adresse, offen.inhalt);
      case Nahtyp.probeAntwort:
        _nimmProbenAntwort(treffer.adresse, offen.inhalt);
      default:
        // ALLES ANDERE GEHT IN EINEN EIGENEN STROM. Ein unbekannter Typ
        // wird durchgereicht statt verworfen: entscheiden soll die Ebene,
        // die weiss, was sie kennt — hier wuesste man nur, dass es neu ist.
        if (!_sonderpost.isClosed) {
          _sonderpost.add(NahSonderpost(treffer.adresse, offen.typ, offen.inhalt));
        }
    }
  }

  /// Vermerkt eine Nonce. Falsch, wenn sie schon da war (oder die Liste
  /// dieses Kontakts voll ist).
  bool _merkeNonce(LeuchtfeuerTreffer t, Uint8List nonce) {
    final liste = _nonces.putIfAbsent('${t.adresse}|${t.fenster}', () => {});
    if (liste.length >= _noncesMax) return false;
    return liste.add(_hex(nonce));
  }

  /// Beantwortet eine Probe von [von]: dieselben 16 Byte, versiegelt in
  /// unsere Richtung, an das Geraet, an dem [von] zu sehen ist.
  void _beantworteProbe(String von, Uint8List frage) {
    if (frage.length != _frageLaenge) return;
    final ziel = _antwortZiel(von);
    if (ziel == null) {
      // Wir sehen sein Leuchtfeuer nicht und wissen also nicht, wohin. Die
      // Gegenseite probiert es bei der naechsten Sichtung wieder.
      _eingangPanne('Probe von $von: kein Geraet bekannt, keine Antwort');
      return;
    }
    unawaited(_sendeAn(von, ziel, Nahtyp.probeAntwort, frage).catchError(
        (Object e) => _eingangPanne('Antwort an $ziel ging nicht: $e')));
  }

  /// Wohin die Antwort auf eine Probe geht.
  ///
  /// Zuerst an das bewiesene Geraet, wenn es gerade wirbt. Sonst an das, an
  /// dem das Leuchtfeuer zuletzt zu sehen war — dort hat die Gegenseite
  /// womoeglich eben die Adresse gewechselt. Steht dort jemand anderes, kann
  /// er die Antwort nicht lesen, und die Gegenseite fragt spaeter noch einmal.
  String? _antwortZiel(String von) {
    final zeit = _jetzt();
    final b = _reichweite[von];
    if (b != null && zeit.difference(b.zuletzt) < const Duration(seconds: 10)) {
      return b.geraet;
    }
    final s = _gesichtet[von];
    if (s != null && zeit.difference(s.zuletzt) < vergessenNach) return s.geraet;
    return b?.geraet;
  }

  void _nimmProbenAntwort(String von, Uint8List frage) {
    _vergiss();
    _Probe? p;
    for (final q in _proben.values) {
      if (q.adresse == von && _gleich(q.frage, frage)) {
        p = q;
        break;
      }
    }
    if (p == null) {
      // Abgelaufen, schon beantwortet, oder nie gestellt.
      _eingangPanne('Antwort von $von ohne offene Probe verworfen');
      return;
    }
    _proben.remove('${p.adresse}|${p.geraet}');
    final zeit = _jetzt();
    final s = _gesichtet[von];
    final rssi = s != null && s.geraet == p.geraet ? s.rssi : 0;
    final da = _reichweite[von];
    if (da == null) {
      _reichweite[von] = InReichweite(
          adresse: von, geraet: p.geraet, rssi: rssi, zuletzt: zeit);
      // ERST EINTRAGEN, DANN MELDEN: wer auf die Meldung hin sofort sendet,
      // muss den Eintrag schon vorfinden.
      if (!_neuDa.isClosed) _neuDa.add(von);
    } else {
      // Er war schon da und hat die Adresse gewechselt. Kein Uebergang,
      // also keine Meldung.
      da.geraet = p.geraet;
      da.rssi = rssi;
      da.zuletzt = zeit;
    }
    final wartende = _wartende.remove(von) ?? const [];
    for (final c in wartende) {
      if (!c.isCompleted) c.complete();
    }
  }

  void _vergiss() {
    final zeit = _jetzt();
    final grenze = zeit.subtract(vergessenNach);
    _reichweite.removeWhere((_, v) => v.zuletzt.isBefore(grenze));
    _gesichtet.removeWhere((_, v) => v.zuletzt.isBefore(grenze));
    _proben.removeWhere((_, p) => zeit.difference(p.seit) >= probeFrist);
  }

  void _eingangPanne(String s) {
    // Absichtlich kein Werfen: die Naehe ist die Ausfallsicherung. Wenn sie
    // nicht geht, soll die App weiterlaufen, nicht stehenbleiben.
    assert(() {
      // ignore: avoid_print
      print('[Naehe] $s');
      return true;
    }());
  }

  static bool _gleich(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    var d = 0;
    for (var i = 0; i < a.length; i++) {
      d |= a[i] ^ b[i];
    }
    return d == 0;
  }

  static String _hex(Uint8List b) =>
      b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();

  Future<void> dispose() async {
    await halt();
    await _eingang.close();
    await _neuDa.close();
    await _sonderpost.close();
  }
}
