// wallet_ablage.dart — wo die Woerter der Wallet liegen.
//
// Im Schluesselspeicher des Systems (Android Keystore, unter Linux und auf
// Apple-Geraeten der Schluesselbund), unter einem EIGENEN Eintrag — getrennt vom Eintrag der
// Identitaet (secret_store.dart), mit dem er nichts teilt.
//
// SEIT 18.12.2026 HINTER DER APP-SPERRE: Hier liegt nur noch ein
// verschlossener Umschlag (wallet_tresor.dart), dessen Schluessel es nur bei
// entsperrter App gibt. Bis 2.1.0 lag hier das Klartext-JSON mit den
// Woertern; AppState.ladeWallet stellt solche Ablagen beim ersten Laden um.
// Diese Klasse selbst verschluesselt nichts, sie legt nur ab.
//
// "ALLES LOESCHEN" UND DAS PANIK-PASSWORT LOESCHEN DIE WALLET MIT
// (AppState._vergissIdentitaet). Ohne aufgeschriebene Woerter ist das Geld
// danach weg — die Oberflaeche sagt das beim Anlegen.

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../geraetespeicher.dart';

/// Kommen [schreibe] und [loesche] ohne Fehler zurueck, ist es geschehen und
/// gilt auch nach einem Neustart.
abstract class WalletAblage {
  Future<String?> lies();
  Future<void> schreibe(String json);
  Future<void> loesche();
}

class GeraeteWalletAblage implements WalletAblage {
  GeraeteWalletAblage({FlutterSecureStorage? speicher, this.nurWallet})
      : _speicher = speicher ??
            // Dieselben Angaben wie fuer die Identitaet: ein Lesefehler kommt
            // als Fehler an, statt den Eintrag zu loeschen. Hier geht es um
            // Geld (geraetespeicher.dart).
            geraeteSchluesselspeicher;

  final FlutterSecureStorage _speicher;
  static const _schluessel = 'bitdm_wallet_v1';

  /// Ob in diesem Speicher gerade NUR die Wallet liegt. Mit App-Sperre ist das
  /// so, dann steht die Identitaet in der Fachdatei.
  ///
  /// Nur dann darf [loesche] einen Speicher zuruecksetzen, der nicht mehr
  /// aufgeht. Ohne das waere es eine Sackgasse: die alte Wallet nicht zu
  /// lesen, nicht zu loeschen, und deshalb auch keine neue anzulegen.
  final Future<bool> Function()? nurWallet;

  @override
  Future<String?> lies() => ohneVerlust(() => _speicher.read(key: _schluessel));
  @override
  Future<void> schreibe(String json) => schreibeEintrag(_speicher, _schluessel, json);
  @override
  Future<void> loesche() async => await nurWallet?.call() ?? false
      ? loescheNotfallsAlles(_speicher, _schluessel)
      : loescheEintrag(_speicher, _schluessel);
}

class SpeicherWalletAblage implements WalletAblage {
  String? _wert;
  @override
  Future<String?> lies() async => _wert;
  @override
  Future<void> schreibe(String json) async => _wert = json;
  @override
  Future<void> loesche() async => _wert = null;
}
