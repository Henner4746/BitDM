// Einladungslinks von aussen annehmen (Paket "einladungslink_app", Dezember 2026).
//
// Das Format steht in einladung.dart. Hier steht, wie ein Link HEREINKOMMT:
//
//   Android        EinladungEmpfang.kt nimmt ihn an und reicht ihn an
//                  MainActivity weiter, EinladungsKanal.kt bringt ihn ueber
//                  den Kanal bitdm/einladung: der Link vom Start und jeder,
//                  den Android spaeter bringt.
//   Web-Fassung    /app/?add=<ID> oder /app/#add=<ID>, beim Start aus
//                  Uri.base (main.dart), im schon offenen Tab ueber
//                  browser/adress_wechsel.dart. Geht der Link in einem ZWEITEN
//                  Tab auf, reicht der ihn weiter (browser/tab_waechter.dart).
//   Linux/Windows  bitdm://add/<ID> als Startargument (main.dart, main(args)).
//                  Laeuft BitDM schon, reicht der zweite Start den Link an das
//                  offene Fenster weiter und endet; er kommt dann ueber
//                  denselben Kanal wie unter Android
//                  (linux/runner/einladung_kanal.cc,
//                  windows/runner/einladung_kanal.cpp).
//                  ANGEMELDET ist das Schema unter Linux mit dem Menueeintrag
//                  (linux/paket/menu-entry.sh), unter Windows noch nicht —
//                  warum, steht in windows/bitdm.iss.
//   Mac/iPhone     macOS und iOS reichen bitdm:// selbst herein
//                  (AppDelegate.swift, SceneDelegate.swift), weiter geht es
//                  ueber denselben Kanal (EinladungKanal.swift). Angemeldet ist
//                  das Schema in der Info.plist.
//
// Was er bewirkt, ist ueberall dasselbe: "Kontakt hinzufuegen" geht mit der ID
// im Feld auf (home/einladungslink.dart). HINZUGEFUEGT WIRD NIE VON SELBST, erst
// mit "Anfrage senden". Ein Link kann von jedem kommen; ein Druck darauf darf
// niemandem eine Anfrage schicken, die der Mensch nicht selbst abgeschickt hat.
//
// Ist die App gesperrt oder gibt es noch keine Identitaet, wartet die ID in
// [Einladungseingang], bis die App offen ist. NUR IM ARBEITSSPEICHER: auf die
// Platte kommt sie erst, wenn der Mensch die Anfrage wirklich sendet.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'einladung.dart';

/// Laenger ist kein Einladungslink. Was laenger ist, wird gar nicht erst
/// gelesen.
///
/// Eine ID hat 56 Zeichen, mit Strichen und Vorsatz gut 90. Der Rest ist Platz
/// fuer Zusaetze spaeterer Fassungen ([ohneZusatz]): ein Name aus Emojis wird
/// im Link zwoelfmal so lang. Dieselbe Zahl steht in EinladungsKanal.kt.
const einladungHoechstLaenge = 2048;

/// So lang darf die ID darin hoechstens sein.
const _idHoechstLaenge = 128;

/// [idAusEinladung], aber ohne Wurf: ein kaputtes %-Zeichen im Link
/// (`bitdm://add/%zz`) laesst Uri.decodeComponent werfen, und ein Link von
/// aussen darf die App nicht anhalten.
String? _ohneWurf(String text) {
  if (text.length > einladungHoechstLaenge) return null;
  try {
    final id = idAusEinladung(text);
    return id == null || id.length > _idHoechstLaenge ? null : id;
  } catch (_) {
    return null;
  }
}

/// Die ID aus einem Link, wie ihn ein anderes Programm hereinreicht.
///
/// NUR DIE BEIDEN LINKFORMEN, kein roher Text. [idAusEinladung] nimmt auch
/// eine nackte ID an (fuer das Einfuegen ins Feld); bei Startargumenten wuerde
/// aus "--verbose" damit die ID "verbose".
String? idAusLink(String link) {
  var s = link.trim();
  // Manche Programme haengen beim Weiterreichen ein '/' an
  // (bitdm://add/<ID>/); zur ID gehoert es nie.
  while (s.endsWith('/')) {
    s = s.substring(0, s.length - 1);
  }
  if (!s.contains('://')) return null;
  return _ohneWurf(s);
}

/// Am Rechner: die ID aus dem ersten Startargument, das ein Einladungslink
/// ist. Alles andere in [args] bleibt unbeachtet.
String? idAusStartargumenten(List<String> args) {
  for (final a in args) {
    final id = idAusLink(a);
    if (id != null) return id;
  }
  return null;
}

/// In der Web-Fassung: die ID aus `/app/?add=<ID>` oder `/app/#add=<ID>`.
///
/// Die Form mit # ist die bessere: was nach dem # steht, schickt der Browser
/// nicht an den Server, die Form mit ? schon (dort landet sie im Protokoll).
/// Flutter schreibt seine eigenen Wege ebenfalls hinter das # ("#/"); auch
/// `#/?add=<ID>` wird deshalb erkannt.
///
/// Weitere Angaben daneben oder dahinter (`#add=<ID>&n=...`) werden
/// uebergangen, auch kaputte. Steht `add` zweimal da, gilt das erste.
String? idAusWebAdresse(Uri adresse) {
  final roh = _addAus(adresse.query) ??
      _addAus(adresse.fragment.replaceFirst(RegExp(r'^[/?]+'), ''));
  if (roh == null) return null;
  try {
    final wert = Uri.decodeQueryComponent(ohneZusatz(roh));
    return wert.trim().isEmpty ? null : _ohneWurf(wert);
  } catch (_) {
    // Kaputte %-Zeichen in der ID: dann ist da keine Einladung.
    return null;
  }
}

/// Der rohe Wert von `add` in [teil] (`a=1&add=<ID>&b=2`), oder null.
String? _addAus(String teil) {
  for (final paar in teil.split('&')) {
    if (paar.startsWith('add=')) return paar.substring(4);
  }
  return null;
}

/// Die Bildschirme, auf denen "Kontakt hinzufuegen" aufgehen darf.
///
/// NICHT darunter: alles vor und in der Einrichtung ('onboard', 'creating',
/// 'phrase', 'secure', 'restore'). Mitten aus den zwoelf Woertern
/// herauszuspringen hiesse, sie vielleicht nie aufzuschreiben.
///
/// 'erstkontakt' (Schritt 3 des Einstiegs) nimmt die Einladung selbst an und
/// bleibt stehen.
const Set<String> einladungsBildschirme = {
  'erstkontakt',
  'chats', 'chat', 'id', 'set', 'add', 'test',
};

/// Ob eine wartende Einladung jetzt "Kontakt hinzufuegen" oeffnen darf.
///
/// [beschaeftigt]: es laeuft gerade etwas, das nicht unterbrochen werden soll
/// (das Einrichten eines Faktors, die Frage zur Notfall-Loeschung, ein Dialog
/// obendrauf). Danach wird ohnehin neu gebaut, und dann geht sie auf.
bool einladungDarfAufgehen({
  required bool bereit,
  required bool hatIdentitaet,
  required bool gesperrt,
  required String bildschirm,
  bool beschaeftigt = false,
}) =>
    bereit &&
    hatIdentitaet &&
    !gesperrt &&
    !beschaeftigt &&
    // 'set-...' sind die Gruppen der Einstellungen (home/einst_uebersicht.dart).
    (einladungsBildschirme.contains(bildschirm) || bildschirm.startsWith('set-'));

/// Hebt die ID aus dem letzten Einladungslink auf, bis die App sie zeigen darf.
///
/// Meldet sich (ChangeNotifier), wenn eine neue ankommt — die Oberflaeche
/// sieht dann nach, ob sie sie gleich zeigen kann.
class Einladungseingang extends ChangeNotifier {
  String? _wartend;

  /// Die ID, die darauf wartet, gezeigt zu werden (normalisiert), oder null.
  String? get wartend => _wartend;

  /// Nimmt einen Link an, wie ihn Android oder ein Startargument bringt.
  /// true, wenn es ein Einladungslink war.
  bool nimmLink(String link) => nimmId(idAusLink(link));

  /// Nimmt eine schon herausgelesene ID an. Ein neuer Link ersetzt einen, der
  /// noch wartet: gemeint ist der zuletzt angetippte.
  bool nimmId(String? id) {
    if (id == null || id.isEmpty) return false;
    _wartend = id;
    notifyListeners();
    return true;
  }

  /// Gibt die wartende ID heraus und vergisst sie damit, aber nur, wenn
  /// [darf]. Sonst null, und sie wartet weiter. So kommt eine Einladung genau
  /// einmal an.
  String? abholen({required bool darf}) {
    final id = _wartend;
    if (!darf || id == null) return null;
    _wartend = null;
    return id;
  }

  /// Vergisst eine wartende ID, etwa nach dem Loeschen der Identitaet: eine
  /// geloeschte App soll aussehen wie frisch installiert.
  void vergiss() => _wartend = null;
}

/// Der Draht zur Plattform (Kanal bitdm/einladung): EinladungsKanal.kt unter
/// Android, einladung_kanal.cc unter Linux, einladung_kanal.cpp unter Windows,
/// EinladungKanal.swift auf Mac und iPhone.
///
/// ABHOLEN STATT SCHIEBEN. Dart fragt beim Start mit 'holeLink'; bringt
/// die Plattform spaeter einen neuen Link, stoesst die Gegenseite mit 'neu' an, und
/// Dart holt ihn ab. So geht ein Link, der vor dem ersten Bild kommt, nicht
/// verloren, und keiner kommt zweimal an: wer ihn abholt, nimmt ihn mit.
class EinladungsKanal {
  EinladungsKanal({MethodChannel? kanal})
      : _kanal = kanal ?? const MethodChannel('bitdm/einladung');

  final MethodChannel _kanal;

  /// Holt den Link vom Start und jeden, den die Plattform spaeter bringt.
  void horche(void Function(String link) beiLink) {
    _kanal.setMethodCallHandler((aufruf) async {
      if (aufruf.method == 'neu') await hole(beiLink);
      return null;
    });
    unawaited(hole(beiLink));
  }

  /// Fragt einmal nach. Wirft nie: ohne den Kanal (Test, Browser)
  /// gibt es auch keinen Link.
  Future<void> hole(void Function(String link) beiLink) async {
    try {
      final link = await _kanal.invokeMethod<String>('holeLink');
      if (link != null && link.isNotEmpty) beiLink(link);
    } on MissingPluginException {
      // Den Kanal gibt es hier nicht: nichts abzuholen.
    } on PlatformException {
      // Die Gegenseite hatte nichts Brauchbares: dann eben kein Link.
    }
  }

  /// Haengt den Horcher wieder ab (beim Abbau von Home).
  void schliesse() => _kanal.setMethodCallHandler(null);
}
