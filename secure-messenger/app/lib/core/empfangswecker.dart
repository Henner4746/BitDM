// empfangswecker.dart — der Draht zu Android, damit der Empfang weitergeht,
// wenn niemand die App offen hat.
//
// WAS ANDROID OHNE DART WISSEN MUSS, steht im [EmpfangsPlan]: wie oft geweckt
// wird, ob die Flutter-Maschine das Schliessen der App ueberlebt und ob ein
// Start ohne Oberflaeche ueberhaupt etwas bringt. Android liest ihn nach einem
// Neustart des Handys oder wenn es den Prozess beendet hatte — also genau dann,
// wenn es Dart nicht fragen kann. Die Gegenstelle sind EmpfangsPlan.kt,
// Empfangswecker.kt und BitdmMaschine.kt.
//
// Gemeldet wird er bei JEDER Aenderung von selbst (AppState.notifyListeners).
// Er haengt an der Sperre, der Frist, dem Takt, der Identitaet und der Sprache;
// an jeder dieser Stellen einzeln daran zu denken, ginge irgendwann schief —
// und auffallen wuerde es erst, wenn nichts mehr ankommt.

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Das Startargument, mit dem Android Dart ohne Oberflaeche startet. Steht
/// genauso in BitdmMaschine.kt.
const String hintergrundArgument = '--bitdm-hintergrund';

@immutable
class EmpfangsPlan {
  const EmpfangsPlan({
    this.minuten = 0,
    this.behalten = false,
    this.kaltstart = false,
    this.dienst = false,
    this.titel = 'BitDM',
    this.text = '',
    this.sprache,
    this.ruheVon,
    this.ruheBis,
    this.hinweis = '',
    this.geplantUm = 0,
    this.offenJetzt = false,
    this.offenNeu = false,
    this.geplantHinweis = '',
  });

  /// Abstand des Weckers in Minuten, 0 fuer "nicht wecken".
  final int minuten;

  /// Ob Dart weiterlaeuft, wenn die App geschlossen wird.
  final bool behalten;

  /// Ob ein Start ohne Oberflaeche etwas bringt.
  final bool kaltstart;

  /// Ob der Vordergrunddienst dazugehoert.
  final bool dienst;

  /// Was in der dauerhaften Meldung steht.
  final String titel;
  final String text;

  /// Sprache und Ruhezeit liegen in der verschluesselten Datenbank. Bei
  /// gesperrter App kommt trotzdem eine Meldung ("Vielleicht wartet eine
  /// Nachricht") — und die soll in der richtigen Sprache kommen und nachts
  /// schweigen. Deshalb merkt Android sie sich mit.
  ///
  /// null heisst "gerade nicht lesbar": dann bleibt stehen, was Android weiss.
  /// Eine Ruhezeit von -1 heisst "keine".
  final String? sprache;
  final int? ruheVon;
  final int? ruheBis;

  /// Was Android nach einem Neustart sagt, wenn BitDM mit einem Passwort zu
  /// ist und deshalb nichts ankommt. Leer: nichts sagen.
  final String hinweis;

  /// Wann die naechste geplante Nachricht hinaus soll (Epoche, ms), 0 fuer
  /// keine. null heisst wie oben "gerade nicht lesbar" — dann bleibt stehen,
  /// was Android weiss: gesperrt zu sein, loescht keinen Plan.
  final int? geplantUm;

  /// Ob Dart sie schicken kann, solange es laeuft, und ob es auch ein neuer
  /// Prozess koennte.
  final bool offenJetzt;
  final bool offenNeu;

  /// Was dasteht, wenn sie faellig ist und BitDM gesperrt.
  final String geplantHinweis;

  Map<String, Object?> alsMap() => {
        'minuten': minuten,
        'behalten': behalten,
        'kaltstart': kaltstart,
        'dienst': dienst,
        'titel': titel,
        'text': text,
        'sprache': sprache,
        'ruheVon': ruheVon,
        'ruheBis': ruheBis,
        'hinweis': hinweis,
        'geplantUm': geplantUm,
        'offenJetzt': offenJetzt,
        'offenNeu': offenNeu,
        'geplantHinweis': geplantHinweis,
      };

  @override
  bool operator ==(Object other) =>
      other is EmpfangsPlan && mapEquals(other.alsMap(), alsMap());

  @override
  int get hashCode => Object.hashAll(alsMap().values);

  @override
  String toString() => 'EmpfangsPlan(${alsMap()})';
}

/// Was sich Android von der letzten offenen App gemerkt hat.
@immutable
class Merkzettel {
  const Merkzettel({this.sprache, this.ruheVon = -1, this.ruheBis = -1});

  final String? sprache;

  /// Minuten nach Mitternacht, oder -1 fuer "keine Ruhezeit".
  final int ruheVon;
  final int ruheBis;
}

/// Die Android-Seite. Ersetzbar fuer Tests, wie [EmpfangsDienst].
class Empfangswecker {
  Empfangswecker({MethodChannel? kanal})
      : _kanal = kanal ?? const MethodChannel('bitdm/empfang');

  final MethodChannel _kanal;

  /// Schreibt den Plan fest und stellt den Wecker danach.
  Future<void> plane(EmpfangsPlan plan) async {
    try {
      await _kanal.invokeMethod<bool>('plane', plan.alsMap());
    } on Object {
      // Ohne Android-Seite (Test, Rechner) gibt es nichts zu planen.
    }
  }

  Future<Merkzettel> merkzettel() async {
    try {
      final m = await _kanal.invokeMapMethod<String, Object?>('merkzettel');
      return Merkzettel(
        sprache: m?['sprache'] as String?,
        ruheVon: m?['ruheVon'] as int? ?? -1,
        ruheBis: m?['ruheBis'] as int? ?? -1,
      );
    } on Object {
      return const Merkzettel();
    }
  }

  /// Oeffnet die Hinweis-Einstellungen des Systems fuer BitDM. false, wenn es
  /// die Seite nicht gibt.
  Future<bool> oeffneHinweisEinstellungen() async {
    try {
      return await _kanal.invokeMethod<bool>('oeffneHinweisEinstellungen') ?? false;
    } on Object {
      return false;
    }
  }

  /// Horcht auf Android.
  ///
  /// [blick]: der Wecker klingelt. Das Telefon bleibt wach, bis das Future
  /// fertig ist (hoechstens 45 Sekunden, BitdmMaschine.BLICK_HOECHSTENS_MS).
  ///
  /// [beiEnde]: der Dienst ist zu Ende, obwohl ihn niemand beendet hat —
  /// 'zeitAbgelaufen' oder 'nichtErlaubt'. BIS 22.12.2026 HORCHTE HIER
  /// NIEMAND: Android rief, und Dart hatte kein Ohr.
  void horche({
    required Future<void> Function() blick,
    required void Function(String was) beiEnde,
  }) {
    _kanal.setMethodCallHandler((ruf) async {
      switch (ruf.method) {
        case 'blick':
          await blick();
          return true;
        case 'zeitAbgelaufen' || 'nichtErlaubt':
          beiEnde(ruf.method);
          return true;
      }
      return null;
    });
  }
}
