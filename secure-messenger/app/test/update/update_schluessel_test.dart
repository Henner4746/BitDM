// update_schluessel_test.dart — steht in der App der richtige Schluessel, und bleibt ein
// Testbau ein Testbau?

import 'dart:convert';
import 'dart:io';

import 'package:bitdm/core/update/update_art.dart';
import 'package:bitdm/core/update/update_liste.dart';
import 'package:bitdm/core/update/update_schluessel.dart';
import 'package:bitdm/main.dart' show relayBasis;
import 'package:flutter_test/flutter_test.dart';

import '../support/update_hilfe.dart';

void main() {
  test('DER SCHLUESSEL IST DER AUS DEM F-DROID-REZEPT, mit dem auch die APK unterschrieben ist', () {
    final der = base64.decode(File('test/update/apk_zertifikat.txt')
        .readAsLinesSync()
        .where((z) => z.isNotEmpty && !z.startsWith('-----'))
        .join());
    final abdruck = sha256Von(der);
    final rezept = File('../fdroid/com.bitdm.bitdm.yml').readAsStringSync();
    expect(RegExp(r'^AllowedAPKSigningKeys: ([0-9a-f]{64})$', multiLine: true).firstMatch(rezept)?[1],
        abdruck);

    final s = updateSchluessel.single;
    expect(s.kennung, abdruck.substring(0, 8));
    // Im Zertifikat: INTEGER, 513 Bytes (eine fuehrende Null), dann der Exponent 65537.
    expect(hexVon(der), contains('0282020100${s.modulus}0203010001'));
    expect(BigInt.parse(s.modulus, radix: 16).bitLength, 4096);
  });

  test('AB WERK IST NICHTS UMGEBOGEN: eigener Server, kein Schluessel aus dem Bau', () {
    expect(updateProbeBasis, isEmpty);
    expect(updateProbeSchluessel, isEmpty);
    expect(updateProbe, isFalse);
    expect(updateBasis, 'https://dateien.bitdm.net');
    // Der Updater haengt an genau dieser Adresse (main.dart).
    expect(relayBasis, 'https://relay.bitdm.net');
  });

  test('KEIN FREIGABE-BAU GIBT ETWAS DAVON MIT', () {
    final ordner = Directory('../../.github/workflows');
    if (!ordner.existsSync()) return markTestSkipped('ohne die Workflows ausgepackt');
    for (final name in ['linux.yml', 'windows.yml', 'android-fdroid.yml']) {
      expect(File('${ordner.path}/$name').readAsStringSync(), isNot(contains('BITDM_UPDATE_')),
          reason: name);
    }
    expect(File('../fdroid/com.bitdm.bitdm.yml').readAsStringSync(), isNot(contains('BITDM_UPDATE_')));
  });

  test('update_art: die Namen sind die vom Release, und ein Schalter wirkt', () {
    expect({
      for (final a in UpdateArt.values)
        if (a.laedt) a.system: a.dateiname('3.0.1')
    }, {
      'windows-setup': 'bitdm-windows-setup-3.0.1.exe',
      'linux-x64': 'bitdm-linux-x64-3.0.1.tar.gz',
      'mac': 'BitDM-3.0.1-mac.dmg',
      'android': 'bitdm-3.0.1.apk',
    });
    expect(updateFreigegeben.keys.toSet(), {
      for (final a in UpdateArt.values)
        if (a.laedt) a
    });
    for (final a in UpdateArt.values) {
      expect(freigegebeneArt(a, probe: true), a);
      expect(freigegebeneArt(a),
          !a.laedt || updateFreigegeben[a]! ? a : UpdateArt.hinweis);
    }
    // Auf dem Handy und am Mac laedt nichts von selbst.
    expect([for (final a in UpdateArt.values) if (a.vonSelbst) a],
        [UpdateArt.windowsSetup, UpdateArt.linuxOrdner]);
  });
}
