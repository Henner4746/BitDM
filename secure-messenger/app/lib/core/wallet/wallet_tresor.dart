// wallet_tresor.dart — die Woerter der Wallet verschlossen ablegen.
//
// WARUM ES DAS GIBT (Analyse vom 18.12.2026, Befund SEHR HOCH): Bis 2.1.0
// lagen die zwoelf Woerter der Wallet als Klartext-JSON im Schluesselspeicher
// des Systems (wallet_ablage.dart). Die App-Sperre schuetzte Nachrichten,
// Anhaenge und die Identitaet, aber nicht das Geld daneben: wer das
// entsperrte Geraet hatte und den Systemspeicher auslesen konnte, nahm die
// Woerter mit.
//
// Jetzt liegt in derselben Ablage nur noch dieser Umschlag. Sein Schluessel
// ist der Wallet-Ablageschluessel des Kerns
// (MessengerCore.walletAblageSchluessel), den es nur gibt, solange die App
// entsperrt ist. Damit steht die Wallet hinter DERSELBEN Sperre wie die
// Nachrichten: mit App-Passwort oder anderem Faktor hinter diesem, ohne
// Faktor (bewusst uebersprungen, SEC-H1) wie bisher nur hinter dem
// Systemspeicher.
//
// FORMAT (JSON, ein Objekt):
//   art  "bitdm-wallet-tresor"  — erkennt den Umschlag; alles andere ist
//                                 eine Ablage von 2.1.0 (Klartext-JSON)
//   v    1
//   n    Nonce, 12 Byte, Base64
//   c    Chiffretext, Base64
//   m    GCM-Beglaubigung, 16 Byte, Base64
// AES-256-GCM, beglaubigter Zusatz "bitdm-wallet-tresor v1". Ein neuer
// Nonce bei jedem Schreiben; geschrieben wird selten (Anlegen, Einspielen,
// Serverwechsel), eine Wiederholung bei 96 Bit Zufall ist kein Thema.
//
// UMSTELLUNG: Findet die App beim Laden noch eine Klartext-Ablage, liest sie
// sie einmal und schreibt sie sofort als Umschlag zurueck (AppState.ladeWallet).

import 'dart:convert';

import 'package:cryptography/cryptography.dart';

class WalletTresor {
  WalletTresor._();

  static const String art = 'bitdm-wallet-tresor';
  static const int fassung = 1;
  static final List<int> _zusatz = utf8.encode('$art v$fassung');

  /// Ist [roh] ein verschlossener Umschlag (und nicht die Klartext-Ablage
  /// von 2.1.0)?
  static bool istVerschlossen(String roh) {
    try {
      final j = jsonDecode(roh);
      return j is Map && j['art'] == art;
    } on FormatException {
      return false;
    }
  }

  /// Verschliesst [klar] mit [schluessel] (32 Byte).
  static Future<String> verschliesse(String klar, List<int> schluessel) async {
    if (schluessel.length != 32) {
      throw ArgumentError.value(schluessel.length, 'schluessel', 'muss 32 Byte haben');
    }
    final box = await AesGcm.with256bits().encrypt(
      utf8.encode(klar),
      secretKey: SecretKey(List<int>.of(schluessel)),
      aad: _zusatz,
    );
    return jsonEncode({
      'art': art,
      'v': fassung,
      'n': base64Encode(box.nonce),
      'c': base64Encode(box.cipherText),
      'm': base64Encode(box.mac.bytes),
    });
  }

  /// Oeffnet einen Umschlag. Wirft [WalletTresorFehler], wenn er beschaedigt
  /// ist, eine unbekannte Fassung hat oder der Schluessel nicht passt — von
  /// aussen bewusst nicht unterscheidbar.
  static Future<String> oeffne(String roh, List<int> schluessel) async {
    try {
      final j = jsonDecode(roh) as Map<String, dynamic>;
      if (j['art'] != art || j['v'] != fassung) throw const WalletTresorFehler();
      final klar = await AesGcm.with256bits().decrypt(
        SecretBox(base64Decode(j['c'] as String),
            nonce: base64Decode(j['n'] as String),
            mac: Mac(base64Decode(j['m'] as String))),
        secretKey: SecretKey(List<int>.of(schluessel)),
        aad: _zusatz,
      );
      return utf8.decode(klar);
    } on WalletTresorFehler {
      rethrow;
    } on Object {
      throw const WalletTresorFehler();
    }
  }
}

/// Der Umschlag liess sich nicht oeffnen.
class WalletTresorFehler implements Exception {
  const WalletTresorFehler();
  @override
  String toString() => 'Die Wallet-Ablage lässt sich nicht öffnen.';
}
