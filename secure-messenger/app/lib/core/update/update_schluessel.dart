// update_schluessel.dart — wem der Updater glaubt, und wo er nachsieht.
//
// DER SCHLUESSEL IST DER, MIT DEM HENRIK DIE APK UNTERSCHREIBT. Hier steht nur sein oeffentlicher
// Teil; er steckt in jeder APK und kam aus der veroeffentlichten 2.3.1 heraus, nicht aus Henriks
// Schluesselspeicher. Das Zertifikat dazu ist test/update/apk_zertifikat.txt, und
// test/update/update_schluessel_test.dart haelt fest: sein Fingerabdruck ist der aus dem
// F-Droid-Rezept, sein Modulus der von hier. So tauscht ihn niemand unbemerkt aus.
//
// MIT EINER FASSUNG LIEGT ER FEST. Wer 3.0.0 hat, glaubt genau diesem Schluessel, bis eine von
// ihm unterschriebene Fassung einen anderen mitbringt.

import 'update_liste.dart';

const _henrik = UpdateSchluessel(
    'e325b01c',
    'efaaf15e91b59db5cc3409ddc6887b126054fcdb917bb5802beeeb247807383eb3022f13d2e160de'
    '60f8f1a4d2d63ebb4a8a22b95a9fa36bd364e2a5dc204c231a6205bee591793c65ee2e65ff52fffd'
    'd7c1fdda83a53f7964e343ec2d6f9e6685c6b9e8818d6b0927a7d7a4472426ca8d6fe86df827680a'
    '1d52e17084bc4a8dfc97c8a591c8435bcceb9c391cae23886ae1b8ba3844024016b53c5ca3665608'
    'f0047abe9f5a0d11cfc2d6e55eee7304d1c500e40fbad7009b7861a23b01f39b6ac80ed470c7ed2a'
    '0b2d3104cf457f33df55c757ac656130b611b9632eeff7083babc8d0fcac18152fa977dcaeb1a268'
    '333ffdc55d3a7e43c0e5fb3076ab7d8589fbcb87a261d5333db9b98f570b4ca8317e613d88ee955f'
    'f637cc973161589be97f417ce58a62f16bc34e859d656dd31b4300e4f08f65144ac5dd93da21f438'
    '131b6e8a62e7d9014c5de591421c9da4595d67642164d0d5b54b74d35634a89a07986affbe95f34a'
    'd932ef76f79c01e22fe1ead8fac5871ab068219a21926b5c94bd3b9f45fa4d2053534077b060a922'
    'dadeebfddf1171d5345fabd028e84de6b0750b7356d896e31709c2c4316e965ae94aaf36418c53af'
    '9045e03824d7a786ceb95fed6f216a339c009d5fe3054da3a4260dede56fdf8fe54284505a702e6e'
    '7872d1f217d3b58e8a40171a79eb0ea744755d4729f5d0e1e029d023a74d3af3');

/// NUR FUER TESTBAUTEN, in jeder Freigabe leer (darauf achten derselbe Test und die
/// Bau-Workflows). `<Kennung>:<Modulus als Hex>`:
///   flutter build linux --dart-define=BITDM_UPDATE_BASIS=http://127.0.0.1:8098
///                       --dart-define=BITDM_UPDATE_SCHLUESSEL=0a1b2c3d:9f…
const String updateProbeBasis = String.fromEnvironment('BITDM_UPDATE_BASIS');
const String updateProbeSchluessel = String.fromEnvironment('BITDM_UPDATE_SCHLUESSEL');

/// Ob dieser Bau gegen einen eigenen Server und mit einem Wegwerf-Schluessel laeuft.
const bool updateProbe = updateProbeBasis != '' && updateProbeSchluessel != '';

/// NUR VON HIER, und nie ersatzweise von woanders: dieser Server sieht die Adressen der Nutzer
/// schon bei jedem Anhang. GitHub oder bitdm.net (hinter Cloudflare) erfuehren neu, wer BitDM
/// benutzt.
const String updateBasis = updateProbe ? updateProbeBasis : 'https://dateien.bitdm.net';

/// Welche Unterschriften gelten. Ein Testbau kennt nur seinen eigenen Schluessel.
List<UpdateSchluessel> get updateSchluessel {
  if (!updateProbe) return const [_henrik];
  final [kennung, modulus] = updateProbeSchluessel.split(':');
  return [UpdateSchluessel(kennung, modulus)];
}
