// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
// schau.dart: die App zum Ansehen, voller erfundener Chats und ohne Netz.
//
//   flutter build apk --release -t test_manuell/schau.dart
//
// Dieselbe Geschichte wie auf den Bildern der Webseite (galerie_buehne.dart). ALLES LIEGT IM
// ARBEITSSPEICHER: Beim naechsten Start ist jede Aenderung wieder weg, und nichts wird verschickt.
// Fuer das Urteil ueber Aussehen und Bedienung, nicht fuer echte Nachrichten.

import 'dart:io';

import 'package:bitdm/core/glas_stand_eigen.dart';
import 'package:bitdm/core/lock/keystore_factor.dart';
import 'package:bitdm/core/lock/vault_store.dart';
import 'package:bitdm/core/material_farben.dart';
import 'package:bitdm/core/passwortmanager.dart';
import 'package:bitdm/core/passwortmanager_geraet.dart';
import 'package:bitdm/core/secret_store.dart';
import 'package:bitdm/core/wallet/wallet_ablage.dart';
import 'package:bitdm/main.dart';
import 'package:bitdm/oberflaeche/glas_start.dart';
import 'package:bitdm/oberflaeche/m3_stil.dart' show materialAutoId;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../test/support/n_dialoge_hilfe.dart' show NahfunkAttrappe;
import 'galerie_buehne.dart';

class _Fach implements SchluesselAblage {
  final _daten = <String, String>{};
  @override
  Future<String?> lies(String k) async => _daten[k];
  @override
  Future<void> schreibe(String k, String v) async => _daten[k] = v;
  @override
  Future<void> loesche(String k) async => _daten.remove(k);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final ordner = Directory('${(await getTemporaryDirectory()).path}/schau');
  if (ordner.existsSync()) ordner.deleteSync(recursive: true);
  ordner.createSync(recursive: true);
  await maleGalerieBilder(ordner.path);

  final sprache =
      WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'de' ? 'de' : 'en';
  Passwortmanager.dieser = passwortmanagerHier();
  await EigenerGlasStand.starte();
  await MaterialFarben.instanz.starte();
  final st = GalerieStand(GalerieKern(sprache, gelesen: false)..ordner = ordner.path,
      tresor: VaultSecretStore(
          datei: vaultDateiIn(ordner.path),
          basis: InMemorySecretStore()..write(Uint8List.fromList(List.generate(16, (i) => i + 7))),
          jetzt: () => DateTime.now().millisecondsSinceEpoch),
      ablagen: (_) => _Fach())
    ..funk = NahfunkAttrappe()
    ..walletAblage = SpeicherWalletAblage();
  await st.boot();
  await st.setzeEinstellungen(
      st.einstellungen.copyWith(sprache: sprache, thema: materialAutoId, materialAngeboten: true));
  await glasVorDemBild();
  runApp(BitApp(state: st));
}
