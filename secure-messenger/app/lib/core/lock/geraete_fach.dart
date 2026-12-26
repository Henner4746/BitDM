// geraete_fach.dart — der gesicherte Bereich des Geraets, ueber eigenen Kanal.
//
// WARUM NICHT flutter_secure_storage
// Das Paket baut seinen Anmeldedialog mit dem Application-Context und meldet
// sich nie an der Activity an. Auf manchen Geraeten — auf Samsung
// regelmaessig — erscheint dabei GAR KEIN Dialog. Beim Antippen passiert dann
// nichts: kein Fingerabdruck, kein Fehler, kein Hinweis. Genau so war es am
// 25.07.2026 auf einem S25 Ultra.
//
// Ausserdem leitet das Paket KeyStore-Alias, Einstellungsdatei und
// Schluesselspeicher alle drei aus EINEM Namensraum ab. Zwei Ablagen ohne
// eigene Namensraeume teilen sich damit den Schluessel — und die
// eingeschaltete Migration schreibt die Daten stillschweigend auf einen
// Schluessel ohne Anmeldezwang um. Die Anmeldung faellt weg, ohne dass es
// jemandem auffaellt.
//
// Der eigene Kanal (android/.../SchluesselfachKanal.kt) macht beides richtig:
// Dialog ueber die Activity, ein eigener Schluessel je Art.
//
// WAS HIER GESPEICHERT WIRD
// Ein 32-Byte-Fachschluessel, nicht die Identitaet. Er liegt verschluesselt in
// einer gewoehnlichen Datei; der Schluessel dazu entsteht im gesicherten
// Bereich und verlaesst ihn nie. Ohne Anmeldung verweigert das Geraet die
// Rechnung — auch mit Root, auch mit der Datei in der Hand.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';

import 'keystore_factor.dart';

export 'keystore_factor.dart' show FachschluesselUngueltig, GeraetKannNicht;

/// Welche Anmeldung das Fach verlangt.
enum GeraeteArt {
  /// Nur Fingerabdruck oder Gesicht. Die Geraete-PIN ist ausgeschlossen —
  /// sonst waeren es keine zwei Faktoren, sondern einer mit zwei Namen.
  biometrie('biometrie'),

  /// PIN, Muster oder Passwort des Telefons.
  geraetesperre('geraetesperre');

  const GeraeteArt(this.kennung);
  final String kennung;
}

/// Was das Geraet ueber eine Anmeldeart sagt.
class GeraeteStand {
  final bool ok;

  /// Was fehlt: ein Textschluessel (n_sperre.geraet.…) oder ein Satz, den
  /// Android selbst schon uebersetzt hat. Null, wenn alles da ist.
  final String? grund;

  /// Nur Apple: ein Gesicht oder ein Finger. Null, wo es niemand sagt.
  final BiometrieSorte? sorte;

  const GeraeteStand(this.ok, this.grund, {this.sorte});
}

/// Was der Sensor eines Apple-Geraets erkennt (apple/SchluesselfachKanal.swift).
enum BiometrieSorte { gesicht, finger }

/// Wird geworfen, wenn die Anmeldung nicht klappte.
class AnmeldungFehlgeschlagen implements Exception {
  /// Wie [GeraeteStand.grund]: Textschluessel oder ein Satz von Android.
  final String grund;

  /// Ob der Nutzer selbst abgebrochen hat. Dann ist es kein Fehler, sondern
  /// eine Entscheidung — und die Oberflaeche soll keine rote Meldung zeigen.
  final bool abgebrochen;

  const AnmeldungFehlgeschlagen(this.grund, {this.abgebrochen = false});

  @override
  String toString() => 'AnmeldungFehlgeschlagen: $grund';
}

/// Was auf dem Anmeldedialog von Android steht, in der Sprache der App.
typedef AnmeldeAufschrift = ({
  String titel,
  String biometrie,
  String geraetesperre,
  String abbrechen,
});

/// Der gesicherte Bereich, ueber den eigenen Kanal.
class GeraeteFach implements SchluesselAblage, EintragLoeschbar {
  GeraeteFach(this.art, {required this.verzeichnis, MethodChannel? kanal})
      : _kanal = kanal ?? const MethodChannel('bitdm/schluesselfach');

  final GeraeteArt art;

  /// Setzt die Oberflaeche beim Start und bei jedem Sprachwechsel
  /// (home.dart, _setzeMeldetexte). Der Kern kennt die Sprache nicht.
  static AnmeldeAufschrift? aufschrift;

  Map<String, Object?> _mitAufschrift(Uint8List daten) {
    final a = aufschrift;
    return {
      'art': art.kennung,
      'wert': daten,
      if (a != null) ...{
        'titel': a.titel,
        'untertitel':
            art == GeraeteArt.geraetesperre ? a.geraetesperre : a.biometrie,
        'abbrechen': a.abbrechen,
      },
    };
  }

  /// Wo die verschluesselten Fachschluessel liegen. Neben der Fachdatei.
  final String verzeichnis;

  final MethodChannel _kanal;

  File _datei(String schluessel) =>
      File('$verzeichnis${Platform.pathSeparator}$schluessel.bin');

  /// Fragt das Geraet, ob diese Anmeldeart ueberhaupt geht.
  ///
  /// VORHER fragen, nicht hinterher: sonst tippt der Nutzer, und dann kommt
  /// ein Dialog, der nie erscheint.
  Future<GeraeteStand> verfuegbar() async {
    try {
      final antwort = await _kanal.invokeMapMethod<String, Object?>(
          'verfuegbar', {'art': art.kennung});
      return GeraeteStand(
          antwort?['ok'] == true, antwort?['grund'] as String?,
          sorte: BiometrieSorte.values.asNameMap()[antwort?['sorte']]);
    } on PlatformException catch (e) {
      return GeraeteStand(false, e.message);
    } on MissingPluginException {
      return const GeraeteStand(false, 'n_sperre.geraet.gehtNicht');
    }
  }

  @override
  Future<void> schreibe(String schluessel, String wert) async {
    final geheim = await _rufe('schreibe', Uint8List.fromList(utf8.encode(wert)));
    await _datei(schluessel).writeAsBytes(geheim, flush: true);
  }

  @override
  Future<String?> lies(String schluessel) async {
    final datei = _datei(schluessel);
    if (!datei.existsSync()) return null;
    final klar = await _rufe('lies', await datei.readAsBytes());
    return utf8.decode(klar);
  }

  @override
  Future<void> loescheNurEintrag(String schluessel) async {
    try {
      final datei = _datei(schluessel);
      if (datei.existsSync()) datei.deleteSync();
    } catch (_) {
      // Die Datei bleibt vielleicht liegen. Ohne ihr Fach ist sie wertlos.
    }
  }

  @override
  Future<void> loesche(String schluessel) async {
    await loescheNurEintrag(schluessel);
    try {
      await _kanal.invokeMethod<bool>('loesche', {'art': art.kennung});
    } catch (_) {
      // Auch hier: ein Rest schadet nicht, ein Abbruch des Aufraeumens schon.
    }
  }

  /// Raeumt ALLES weg, was der gesicherte Bereich fuer BitDM haelt: jede
  /// `bitdm_slot_kek_*.bin` in [verzeichnis] und die Schluessel BEIDER Arten
  /// im Geraet.
  ///
  /// FUER DAS PANIK-LOESCHEN. Bis 25.09.2026 blieb danach beides liegen —
  /// `VaultSecretStore.delete()` entfernte nur die Fachdatei. Die Reste
  /// oeffnen nichts mehr (die Faecher sind weg), aber sie verraten, dass hier
  /// eine Sperre eingerichtet war: eine App, die nach dem Panik-Passwort wie
  /// frisch installiert aussehen soll, darf keine Fachschluessel neben sich
  /// liegen haben.
  ///
  /// Nach Namensanfang und nicht nach Fachliste: auch Reste frueherer Faecher
  /// (etwa nach einem abgebrochenen Aufraeumen) gehen so mit.
  ///
  /// Wirft nie. Jeder Schritt fuer sich; ein Fehler bei einem haelt die
  /// anderen nicht auf. Auf einem Geraet ohne den Kanal (Rechner, Tests)
  /// schlaegt der Aufruf still fehl — dort gibt es auch nichts zu loeschen.
  static Future<void> loescheAlles({
    required String verzeichnis,
    MethodChannel? kanal,
  }) async {
    try {
      final ordner = Directory(verzeichnis);
      if (ordner.existsSync()) {
        for (final e in ordner.listSync(followLinks: false)) {
          if (e is! File) continue;
          final name = e.uri.pathSegments.last;
          if (name.startsWith(KeystoreFactor.schluesselPraefix) &&
              name.endsWith('.bin')) {
            try {
              e.deleteSync();
            } catch (_) {}
          }
        }
      }
    } catch (_) {
      // Ein unlesbarer Ordner haelt das Loeschen der Geraeteschluessel nicht
      // auf — ohne die sind die Dateien ohnehin wertlos.
    }
    final k = kanal ?? const MethodChannel('bitdm/schluesselfach');
    for (final art in GeraeteArt.values) {
      try {
        await k.invokeMethod<bool>('loesche', {'art': art.kennung});
      } catch (_) {
        // Siehe oben: ein Rest schadet weniger als ein abgebrochenes
        // Aufraeumen.
      }
    }
  }

  Future<Uint8List> _rufe(String methode, Uint8List daten) async {
    try {
      final antwort = await _kanal.invokeMethod<Uint8List>(
          methode, _mitAufschrift(daten));
      if (antwort == null) {
        throw const AnmeldungFehlgeschlagen('n_sperre.geraet.fehler');
      }
      return antwort;
    } on PlatformException catch (e) {
      final text = e.message ?? e.code;
      throw switch (e.code) {
        'NICHT_VERFUEGBAR' => GeraetKannNicht(text),
        'SCHLUESSEL_UNGUELTIG' => const FachschluesselUngueltig(),
        'ABGEBROCHEN' => AnmeldungFehlgeschlagen(text, abgebrochen: true),
        // Was Android zur Anmeldung sagt ("Zu viele Versuche …"), hilft dem
        // Nutzer weiter und ist schon in seiner Sprache.
        'ANMELDUNG' => AnmeldungFehlgeschlagen(text),
        _ => const AnmeldungFehlgeschlagen('n_sperre.geraet.fehler'),
      };
    } on MissingPluginException {
      throw const GeraetKannNicht('n_sperre.geraet.gehtNicht');
    }
  }
}
