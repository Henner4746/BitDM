// wallet_ablage.dart — wo die Woerter der Wallet liegen.
//
// Im Schluesselspeicher des Systems (Android Keystore, unter Linux der
// Schluesselbund), unter einem EIGENEN Eintrag — getrennt vom Eintrag der
// Identitaet (secret_store.dart), mit dem er nichts teilt.
//
// BEKANNTE LUECKE VOR EINER FREIGABE FUER ECHTES GELD: die Woerter liegen
// nicht hinter der App-Sperre (lib/core/lock/), sondern nur hinter dem
// Systemspeicher. Die Oberflaeche zeigt die Wallet nur in der entsperrten
// App; wer das Geraet entsperrt in der Hand hat und den Systemspeicher
// auslesen kann, kommt aber an sie heran. Steht im PR.
//
// "ALLES LOESCHEN" UND DAS PANIK-PASSWORT LOESCHEN DIE WALLET MIT
// (AppState._vergissIdentitaet). Ohne aufgeschriebene Woerter ist das Geld
// danach weg — die Oberflaeche sagt das beim Anlegen.

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract class WalletAblage {
  Future<String?> lies();
  Future<void> schreibe(String json);
  Future<void> loesche();
}

class GeraeteWalletAblage implements WalletAblage {
  GeraeteWalletAblage({FlutterSecureStorage? speicher})
      : _speicher = speicher ??
            const FlutterSecureStorage(
                aOptions: AndroidOptions(
                    migrateOnAlgorithmChange: true, migrateWithBackup: true));

  final FlutterSecureStorage _speicher;
  static const _schluessel = 'bitdm_wallet_v1';

  @override
  Future<String?> lies() => _speicher.read(key: _schluessel);
  @override
  Future<void> schreibe(String json) => _speicher.write(key: _schluessel, value: json);
  @override
  Future<void> loesche() => _speicher.delete(key: _schluessel);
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
