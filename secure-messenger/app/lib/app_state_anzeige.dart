// app_state_anzeige.dart — was man von BitDM sieht, solange es zu ist.
//
// Teil von app_state.dart (part); die Felder stehen dort neben
// [AppState.notifyListeners].
//
//   * DIE VORSCHAU in der App-Uebersicht des Telefons (Fensterschutz.kt);
//   * SPRACHE, THEMA, SCHRIFTGROESSE UND KONTRAST des Sperrbildschirms. Sie
//     stehen in der verschluesselten Datenbank, und die ist gesperrt noch zu:
//     bis 22.12.2026 kam der Sperrbildschirm nach jedem Kaltstart in der Sprache
//     des Geraets und im Grundthema, egal was gewaehlt war, und bis 25.12.2026
//     mit gewoehnlicher Schrift.

part of 'app_state.dart';

/// Was der Sperrbildschirm zum Zeichnen braucht, und SONST NICHTS: das liegt
/// unverschluesselt neben der Fachdatei. Wer hier etwas dazulegt, legt es offen.
class AnzeigeMerker {
  const AnzeigeMerker(
      {this.sprache, this.thema, this.schrift = 'normal', this.kontrast = false});

  final String? sprache;
  final String? thema;

  /// Wie [AppPreferences.schriftGroesse] und [AppPreferences.hoherKontrast].
  /// Steht nur da, wenn es von der Vorgabe abweicht.
  final String schrift;
  final bool kontrast;

  static const String dateiname = 'bitdm-anzeige.json';

  /// Neben der Fachdatei.
  static FachAblage ablageIn(String verzeichnis) => DateiFachAblage(
      File('$verzeichnis${Platform.pathSeparator}$dateiname'));

  String alsText() => jsonEncode({
        if (sprache != null) 'sprache': sprache,
        if (thema != null) 'thema': thema,
        if (schrift != 'normal') 'schrift': schrift,
        if (kontrast) 'kontrast': true,
      });

  /// Wirft nie: ein kaputter Zettel ist so gut wie keiner.
  static AnzeigeMerker ausText(String text) {
    try {
      final j = jsonDecode(text) as Map;
      final s = j['sprache'], t = j['thema'], g = j['schrift'];
      return AnzeigeMerker(
          sprache: s is String ? s : null,
          thema: t is String ? t : null,
          schrift: g is String ? g : 'normal',
          kontrast: j['kontrast'] == true);
    } catch (_) {
      return const AnzeigeMerker();
    }
  }

  @override
  bool operator ==(Object other) =>
      other is AnzeigeMerker &&
      other.sprache == sprache &&
      other.thema == thema &&
      other.schrift == schrift &&
      other.kontrast == kontrast;

  @override
  int get hashCode => Object.hash(sprache, thema, schrift, kontrast);
}

extension AnzeigeWennZu on AppState {
  /// Ob die App-Uebersicht BitDM ohne Bild zeigen soll: es ist gesperrt, oder
  /// es sperrt nach dem Weglegen. Bei "Nie sperren" und ohne Entsperr-Methode
  /// kommt jeder mit dem Telefon ohnehin hinein.
  bool get vorschauVerbergen =>
      gesperrt || (faktoren.isNotEmpty && !_nieSperren);

  void _meldeVorschau() {
    if (!bereit) return;
    final soll = vorschauVerbergen;
    if (soll == _gemeldeteVorschau) return;
    _gemeldeteVorschau = soll;
    unawaited(Fenster.vorschauSperre(soll));
  }

  /// Die Sprache der Oberflaeche. Null: die des Geraets.
  String? get anzeigeSprache => _einstellungenBekannt
      ? einstellungen.sprache
      : einstellungen.sprache ?? _anzeigeMerker?.sprache;

  /// Das gewaehlte Thema.
  ///
  /// OHNE IDENTITAET GILT DAS EINER NEUEN INSTALLATION ([AppState.neuesThema]). Nach dem
  /// Panik-Wort also genau dasselbe wie auf einem Geraet, auf dem BitDM nie war
  /// (test/oberflaeche/m3_panik_test.dart). Nicht, wenn hier noch alte Daten liegen: dann war
  /// schon jemand da, und dem wechselt die App ihr Aussehen nicht.
  String get anzeigeThemaId => _einstellungenBekannt
      ? einstellungen.thema
      : _anzeigeMerker?.thema ??
          (bereit &&
                  !hatIdentitaet &&
                  !alteDaten &&
                  einstellungen.thema == const AppPreferences().thema
              ? AppState.neuesThema
              : einstellungen.thema);

  /// Die Schriftgroesse der App, als Stufe ([schriftFaktorVon]).
  String get anzeigeSchrift => _einstellungenBekannt
      ? einstellungen.schriftGroesse
      : _anzeigeMerker?.schrift ?? einstellungen.schriftGroesse;

  /// "Hoher Kontrast".
  bool get anzeigeKontrast => _einstellungenBekannt
      ? einstellungen.hoherKontrast
      : _anzeigeMerker?.kontrast ?? einstellungen.hoherKontrast;

  /// Liest den Zettel. Vor dem ersten Bild (main.dart).
  Future<void> ladeAnzeige() async {
    final a = anzeigeAblage;
    if (a == null) return;
    // Wurde das Loeschen beim letzten Mal nicht fertig, geht der Zettel gleich.
    if (_echt?.loeschenOffen ?? false) return _vergissAnzeige();
    try {
      if (a.existiert()) _anzeigeMerker = AnzeigeMerker.ausText(await a.lies());
    } catch (_) {
      // Dann eben in der Sprache des Geraets.
    }
  }

  /// Haelt den Zettel auf dem Stand der Einstellungen.
  ///
  /// NUR MIT EINER SPERRE: ohne sie ist die Datenbank beim Start gleich offen,
  /// und dann braucht niemand einen offenen Zettel.
  void _merkeAnzeige() {
    final a = anzeigeAblage;
    if (a == null || !bereit || gesperrt) return;
    final AnzeigeMerker? neu;
    if (!hatIdentitaet || faktoren.isEmpty) {
      neu = null;
    } else if (_einstellungenBekannt) {
      neu = AnzeigeMerker(
          sprache: einstellungen.sprache,
          thema: einstellungen.thema,
          schrift: einstellungen.schriftGroesse,
          kontrast: einstellungen.hoherKontrast);
    } else {
      return;
    }
    if (neu == _anzeigeMerker) return;
    _anzeigeMerker = neu;
    unawaited(_schreibeAnzeige());
  }

  /// Schreibt, was gerade gilt — einer nach dem anderen, sonst koennte ein
  /// spaetes Schreiben den Zettel nach dem Loeschen wieder hinlegen.
  Future<void> _schreibeAnzeige() => _anzeigeLauf = _anzeigeLauf.then((_) async {
        final a = anzeigeAblage;
        final m = _anzeigeMerker;
        try {
          m == null ? a?.loesche() : await a?.schreibe(m.alsText());
        } catch (_) {
          // Kein Platz, keine Rechte: nur das Aussehen des Sperrbildschirms.
        }
      });

  /// Nach "alles loeschen", dem Panik-Wort und einer Abmeldung. Erst fertig,
  /// wenn der Zettel weg ist.
  Future<void> _vergissAnzeige() async {
    _anzeigeMerker = null;
    if (anzeigeAblage != null) await _schreibeAnzeige();
  }
}
