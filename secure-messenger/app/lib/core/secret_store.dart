// secret_store.dart — wo die Entropie liegt, aus der alles entsteht.
//
// 16 Bytes. Daraus werden die zwoelf Woerter, der Identitaetsschluessel, die
// Adresse und der Datenbankschluessel. Wer sie hat, IST der Nutzer.
//
// WARUM DIE ENTROPIE UND NICHT DER SEED
// Aus der Entropie lassen sich die zwoelf Woerter wieder herleiten, aus dem
// Seed nicht — BIP39 fuehrt die Woerter durch PBKDF2, und das laesst sich nicht
// umkehren. Wuerde nur der Seed gespeichert, koennte die App die Phrase in den
// Einstellungen nie wieder anzeigen. Der Seed wird beim Entsperren neu
// gerechnet; das kostet 2048 PBKDF2-Durchgaenge, also wenige Millisekunden,
// einmal je Start.
//
// WARUM EINE SCHNITTSTELLE UND NICHT DIREKT DAS PAKET
// Zwei Gruende. Erstens laeuft ein Plattform-Plugin in `flutter test` nicht —
// ohne diese Trennung waere der gesamte Kern nicht pruefbar. Zweitens soll
// spaeter die App-Sperre aus lib/core/lock/ an diese Stelle treten: dann liegt
// die Entropie nicht mehr im Schluesselspeicher des Geraets, sondern in einem
// Fach hinter Fingerabdruck oder Hardware-Stick. Der Kern merkt davon nichts.

import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'errors.dart';
import 'geraetespeicher.dart';

abstract class SecretStore {
  /// Die gespeicherte Entropie, oder null, wenn es noch keine Identitaet gibt.
  Future<Uint8List?> read();

  /// Legt die Entropie ab. Ueberschreibt eine vorhandene.
  Future<void> write(Uint8List entropy);

  /// Loescht sie. Danach ist die Identitaet ohne die zwoelf Woerter weg.
  Future<void> delete();
}

/// Der Schluesselspeicher des Geraets.
class DeviceSecretStore implements SecretStore {
  DeviceSecretStore({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(aOptions: schluesselspeicherAndroid);

  final FlutterSecureStorage _storage;

  static const _schluessel = 'bitdm_identity_entropy_v1';

  @override
  Future<Uint8List?> read() async {
    // ZWEI GETRENNTE FEHLER. Antwortet das Plugin nicht, ist der Speicher nur
    // zu (unter Linux: Schluesselbund gesperrt) — die Identitaet kann noch da
    // sein. Steht dagegen Unsinn drin, ist sie beschaedigt. Bis 17.10.2026
    // fing ein gemeinsames catch beides als dasselbe.
    final String? b64;
    try {
      b64 = await _liesNochmal();
    } catch (e) {
      // Die Meldung des Plugins koennte den Wert enthalten. Sie darf nicht
      // weitergereicht werden.
      throw SchluesselspeicherException(
          'Schluesselspeicher nicht lesbar (${e.runtimeType})');
    }
    if (b64 == null) return null;
    final Uint8List bytes;
    try {
      bytes = base64.decode(b64);
    } on FormatException {
      // Ohne die Meldung: eine FormatException traegt den Text, an dem sie
      // scheiterte.
      throw const StorageException(
          'die gespeicherte Identitaet ist beschaedigt');
    }
    if (bytes.length != 16) {
      throw const StorageException(
          'die gespeicherte Identitaet hat die falsche Groesse');
    }
    return bytes;
  }

  /// Liest, und bei einem Fehler gleich noch einmal.
  ///
  /// Bis 2.2.0 uebernahm das Paket den zweiten Versuch — nachdem es den
  /// Eintrag geloescht hatte. Der zweite Versuch ist richtig, das Loeschen
  /// davor nicht: der gesicherte Bereich mancher Geraete stolpert einmal und
  /// antwortet dann wieder.
  ///
  /// NICHT UNTER LINUX: dort ist der haeufigste Fehler ein gesperrter
  /// Schluesselbund, und jeder Versuch fragt den Nutzer nach dem Passwort.
  Future<String?> _liesNochmal() async {
    try {
      return await _storage.read(key: _schluessel);
    } catch (_) {
      if (defaultTargetPlatform == TargetPlatform.linux) rethrow;
      return _storage.read(key: _schluessel);
    }
  }

  @override
  Future<void> write(Uint8List entropy) async {
    if (entropy.length != 16) {
      throw ArgumentError('Entropie muss 16 Bytes haben, hat ${entropy.length}');
    }
    try {
      await _storage.write(key: _schluessel, value: base64.encode(entropy));
    } catch (e) {
      throw SchluesselspeicherException(
          'Schluesselspeicher nicht beschreibbar (${e.runtimeType})');
    }
  }

  /// LOESCHEN MUSS AUCH GEHEN, WENN LESEN NICHT MEHR GEHT. Das Paket oeffnet
  /// vor jedem Loeschen den Speicher, und bei einem kaputten Schluessel
  /// scheitert schon das — "Alles loeschen" und das Panik-Passwort brachen
  /// dann ab, BEVOR die Datenbank an der Reihe war. Erst hier, wo ohnehin
  /// alles weg soll, darf das Paket den ganzen Speicher zuruecksetzen
  /// (`resetOnError: true`). Damit geht auch die Wallet-Ablage; sie war mit
  /// demselben Schluessel verschlossen und genauso unlesbar.
  ///
  /// NUR UNTER ANDROID: nur dort kennt das Paket diesen Schalter.
  @override
  Future<void> delete() async {
    try {
      await _storage.delete(key: _schluessel);
    } catch (e) {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        try {
          await _storage.delete(
              key: _schluessel,
              aOptions: schluesselspeicherAndroid.copyWith(resetOnError: true));
          return;
        } catch (_) {
          // Weiter mit dem ersten Fehler.
        }
      }
      throw SchluesselspeicherException(
          'Schluesselspeicher nicht loeschbar (${e.runtimeType})');
    }
  }
}

/// Haelt die Entropie im Arbeitsspeicher — nach dem Neustart ist sie weg.
///
/// Fuer Tests, UND im Browser als Grundspeicher, solange kein App-Passwort
/// eingerichtet ist. Warum dort nicht der Schluesselspeicher des Pakets:
/// siehe main.dart bei `basis:`.
class InMemorySecretStore implements SecretStore {
  Uint8List? _wert;

  InMemorySecretStore([Uint8List? anfang]) : _wert = anfang;

  @override
  Future<Uint8List?> read() async => _wert;

  @override
  Future<void> write(Uint8List entropy) async {
    if (entropy.length != 16) {
      throw ArgumentError('Entropie muss 16 Bytes haben');
    }
    _wert = Uint8List.fromList(entropy);
  }

  @override
  Future<void> delete() async => _wert = null;
}
