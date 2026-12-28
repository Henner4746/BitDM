// passwortmanager.dart — die zwoelf Woerter in den Passwortmanager und zurueck.
//
// NUR AUF TIPP, NIE VON SELBST. Ueberall sonst bittet BitDM Tastatur und Browser
// ausdruecklich, sich die Woerter NICHT zu merken (oberflaeche/eingabetaste.dart,
// `ausfuellen`). Die Ausnahme steht an genau dieser Stelle.
//
// SICHERHEITSRELEVANT. Wer hier etwas aendert, haelt sich an drei Dinge:
//   * Die Woerter stehen in keiner Meldung, keinem Protokoll und keiner URL. Ein
//     Fehler kommt nur als [PmStand] heraus, nie mit dem Text des Systems: der
//     koennte den Eintrag enthalten.
//   * Was ein Passwortmanager liefert, ist fremde Eingabe. Heraus geht es nur durch
//     [strengeWoerter]; was dort durchfaellt, sieht auch der Aufrufer nicht.
//   * Nur die Identitaet. Die Wallet hat eigene zwoelf Woerter und keinen Knopf.
import 'package:flutter/foundation.dart';

import 'crypto/bip39.dart';

/// Welchen Weg es hier gibt.
enum PmWeg {
  /// Keinen: es bleibt beim Kopieren.
  keiner,

  /// Die Schnittstelle des Systems (Android ab 14).
  system,

  /// Der Browser hat einen eigenen Weg fuer Knoepfe (Chromium). Das Formular gibt
  /// es dort zusaetzlich, fuer Passwortmanager als Erweiterung.
  browser,

  /// Nur ueber ein Formular, das der Browser erkennt (Firefox, Safari).
  formular,
}

/// Was herauskam. Mehr erfaehrt niemand.
enum PmStand {
  /// Das System hat den Eintrag angenommen.
  gespeichert,

  /// Uebergeben. Ob der Nutzer zustimmt, sagt der Browser nicht.
  browserFragt,

  /// Zwoelf gueltige Woerter sind da.
  geholt,

  /// Da war ein Eintrag, aber keine zwoelf gueltigen Woerter.
  ungueltig,

  abgebrochen,

  /// Kein Passwortmanager, der das kann, oder kein passender Eintrag.
  nichtsDa,

  fehler,
}

/// Das Ergebnis von [Passwortmanager.hole]. [woerter] gibt es nur bei
/// [PmStand.geholt].
class PmGeholt {
  const PmGeholt(this.stand, [this.woerter]);
  final PmStand stand;
  final List<String>? woerter;

  /// OHNE DIE WOERTER, falls das Objekt doch einmal in einer Meldung landet.
  @override
  String toString() => 'PmGeholt(${stand.name})';
}

/// Was im Formular steht, das der Browser erkennt. Nur im Browser gebraucht.
class PmFormular {
  const PmFormular({
    required this.titel,
    required this.text,
    required this.name,
    required this.woerter,
    required this.ja,
    required this.nein,
  });
  final String titel, text, name, woerter, ja, nein;
}

abstract class Passwortmanager {
  const Passwortmanager();

  /// Der dieses Geraets. Tests setzen ihren eigenen ein.
  static Passwortmanager dieser = const KeinPasswortmanager();

  /// Was hier geht. Vor [frage] immer [PmWeg.keiner].
  PmWeg get weg;

  /// Fragt das System einmal, was geht. Zeigt und speichert nichts.
  Future<void> frage();

  /// Uebergibt [woerter] unter [name]. [formular]: der zweite Weg im Browser.
  @protected
  Future<PmStand> gibWeiter(String name, String woerter, {PmFormular? formular});

  /// Laesst den Nutzer einen Eintrag waehlen. [text] ist ungeprueft.
  @protected
  Future<({PmStand stand, String? text})> laesstWaehlen({PmFormular? formular});

  /// Schliesst, was BitDM selbst dafuer offen hat: beim Sperren und Loeschen.
  ///
  /// DAS FENSTER DES SYSTEMS NUR BEIM LOESCHEN ([geloescht]). Beim Sperren bleibt es, und sein
  /// Ergebnis verfaellt: entsperrt sich der Passwortmanager in einem eigenen Fenster, ist BitDM
  /// weggelegt und sperrt vielleicht sofort. Nach dem Loeschen stuende darin aber weiter der
  /// Name des Eintrags, und er liesse sich noch speichern.
  void brichAb({bool geloescht = false}) {}

  /// Speichert die zwoelf Woerter der Identitaet [adresse]. Wirft nie.
  ///
  /// Erst nach dem Warnfenster und `frischBestaetigt` rufen
  /// (oberflaeche/home/passwortmanager.dart).
  Future<PmStand> speichere(String adresse, List<String> woerter,
      {PmFormular? formular}) async {
    // Was sich spaeter nicht zurueckholen laesst, wird gar nicht erst gespeichert.
    final text = woerter.join(' ');
    if (weg == PmWeg.keiner || strengeWoerter(text) == null) return PmStand.fehler;
    try {
      return await gibWeiter(eintragsName(adresse), text, formular: formular);
    } on Object {
      return PmStand.fehler;
    }
  }

  /// Holt die zwoelf Woerter, wenn der Nutzer einen passenden Eintrag waehlt.
  /// Wirft nie.
  Future<PmGeholt> hole({PmFormular? formular}) async {
    if (weg == PmWeg.keiner) return const PmGeholt(PmStand.nichtsDa);
    try {
      final (:stand, :text) = await laesstWaehlen(formular: formular);
      if (stand != PmStand.geholt) return PmGeholt(stand);
      final woerter = strengeWoerter(text);
      return woerter == null
          ? const PmGeholt(PmStand.ungueltig)
          : PmGeholt(PmStand.geholt, woerter);
    } on Object {
      return const PmGeholt(PmStand.fehler);
    }
  }

  /// Wie der Eintrag heisst: "BitDM ABCD…WXYZ".
  ///
  /// NICHT DIE GANZE ID und kein Wort davon, was darin steckt. Ohne die acht Zeichen
  /// waeren zwei Identitaeten nicht auseinanderzuhalten.
  static String eintragsName(String adresse) {
    final a = adresse.replaceAll('-', '').toUpperCase();
    return a.length < 12
        ? 'BitDM'
        : 'BitDM ${a.substring(0, 4)}…${a.substring(a.length - 4)}';
  }

  static final RegExp _zwoelf = RegExp(r'^[a-z]{3,8}(?:\s+[a-z]{3,8}){11}$');

  /// Die zwoelf Woerter aus [text], oder null.
  ///
  /// STRENGER ALS DAS EINGABEFELD. Dort trennt alles, was kein Buchstabe ist, damit
  /// auch "1. wort 2. wort" geht. Hier waehlt jemand einen Eintrag, und aus einem
  /// fremden Passwort darf nichts werden, das nach Woertern aussieht. Auch die
  /// Pruefsumme muss stimmen, BEVOR irgendetwas uebernommen wird.
  static List<String>? strengeWoerter(String? text) {
    // Weit ueber zwoelf mal acht Buchstaben: nicht erst zerlegen.
    if (text == null || text.length > 400) return null;
    final s = text.trim();
    if (!_zwoelf.hasMatch(s)) return null;
    final woerter = s.split(RegExp(r'\s+'));
    return Bip39.validate(woerter) ? woerter : null;
  }
}

/// Wo es keinen Weg gibt.
class KeinPasswortmanager extends Passwortmanager {
  const KeinPasswortmanager();

  @override
  PmWeg get weg => PmWeg.keiner;

  @override
  Future<void> frage() async {}

  @override
  Future<PmStand> gibWeiter(String name, String woerter, {PmFormular? formular}) async =>
      PmStand.nichtsDa;

  @override
  Future<({PmStand stand, String? text})> laesstWaehlen({PmFormular? formular}) async =>
      (stand: PmStand.nichtsDa, text: null);
}
