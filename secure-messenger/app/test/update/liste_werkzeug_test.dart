// liste_werkzeug_test.dart — was Henriks Werkzeug ausstellt, nimmt die App auch an.
//
// tools/update_liste/ListeUnterschreiben.java laeuft hier mit einem Wegwerf-Schluessel in einem
// echten Terminal (ein pty), so wie bei ihm: das Kennwort wird getippt. Gelesen wird das Ergebnis
// mit genau dem Code, der in der App steckt. Braucht Java ab 17, keytool und Python; ohne wird
// uebersprungen.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bitdm/core/update/update_art.dart';
import 'package:bitdm/core/update/update_liste.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/python_befehl.dart';
import '../support/update_hilfe.dart';

/// Startet argv[2:] in einem Terminal und tippt nacheinander, was in argv[1] steht (JSON: Paare aus
/// "worauf warten" und "was tippen"). Gibt die ganze Ausgabe her, und ob das Kennwort in der
/// Prozessliste stand.
const _terminal = r'''
import json, os, pty, select, subprocess, sys, time
schritte = json.loads(sys.argv[1])
pid, fd = pty.fork()
if pid == 0:
    os.execvp(sys.argv[2], sys.argv[2:])
aus, offen, liste, ende = b"", 0, "", time.time() + 60
while time.time() < ende:
    r, _, _ = select.select([fd], [], [], 0.2)
    if r:
        try:
            b = os.read(fd, 4096)
        except OSError:
            break
        if not b:
            break
        aus += b
    if schritte and schritte[0][0].encode() in aus[offen:]:
        offen = len(aus)
        liste += subprocess.run(["ps", "-ww", "-eo", "args"], capture_output=True, text=True).stdout
        os.write(fd, schritte.pop(0)[1].encode() + b"\n")
_, status = os.waitpid(pid, 0)
print(json.dumps({"aus": aus.decode("utf-8", "replace"), "ende": os.waitstatus_to_exitcode(status),
                  "liste": [z for z in liste.splitlines() if "ListeUnterschreiben" in z and "pty" not in z]}))
''';

const _werkzeug = '../tools/update_liste/ListeUnterschreiben.java';
const _kennwort = 'ein-wegwerf-Kennwort-77';

void main() {
  late Directory ordner;
  String? fehlt = 'nur unter Linux: das Terminal ist ein pty';
  late String speicher, abdruck;
  late UpdateSchluessel schluessel;

  String keytool(List<String> a) {
    final r = Process.runSync('keytool', a);
    if (r.exitCode != 0) fail('${r.stdout}${r.stderr}');
    return '${r.stdout}';
  }

  Uint8List der(String jks) {
    keytool(['-exportcert', '-keystore', jks, '-storepass', _kennwort, '-alias', 'probe', '-file', '$jks.der']);
    return File('$jks.der').readAsBytesSync();
  }

  void erzeuge(String jks) => keytool([
        '-genkeypair', '-keystore', jks, '-storetype', 'JKS', '-storepass', _kennwort, '-keypass', _kennwort, //
        '-alias', 'probe', '-keyalg', 'RSA', '-keysize', '2048', '-validity', '30', '-dname', 'CN=Wegwerf'
      ]);

  setUpAll(() {
    ordner = Directory.systemTemp.createTempSync('bitdm-werkzeug');
    if (!Platform.isLinux) return;
    try {
      final v = Process.runSync('java', ['-version']).stderr as String;
      final zahl = int.tryParse(RegExp(r'version "(\d+)').firstMatch(v)?[1] ?? '') ?? 0;
      if (zahl < 17) {
        fehlt = 'Java $zahl ist zu alt';
        return;
      }
      Process.runSync('keytool', ['-help']);
    } on ProcessException {
      fehlt = 'ohne Java';
      return;
    }
    speicher = '${ordner.path}/probe.jks';
    erzeuge(speicher);
    final d = der(speicher);
    abdruck = sha256Von(d);
    // INTEGER, 257 Bytes mit fuehrender Null, dann der Exponent 65537.
    final m = RegExp('0282010100([0-9a-f]{512})0203010001').firstMatch(hexVon(d))![1]!;
    schluessel = UpdateSchluessel(abdruck.substring(0, 8), m);
    fehlt = null;
  });
  tearDownAll(() => ordner.deleteSync(recursive: true));

  late Directory release;
  setUp(() => release = ordner.createTempSync('release'));

  bool ohne() {
    if (fehlt == null) return false;
    markTestSkipped(fehlt!);
    return true;
  }

  void lege({String fassung = '3.0.1', Set<UpdateArt> aus = const {}}) {
    for (final a in UpdateArt.values) {
      if (!a.laedt || aus.contains(a)) continue;
      final f = File('${release.path}/${a.dateiname(fassung)}');
      if (a != UpdateArt.androidPaket) {
        f.writeAsStringSync('$a ' * 1000);
        continue;
      }
      // Eine Attrappe von einer APK, unterschrieben wie eine echte (jarsigner legt dieselbe
      // META-INF/*.RSA an wie apksigner).
      File('${release.path}/inhalt').writeAsStringSync('Inhalt');
      for (final befehl in [
        ['jar', 'cf', f.path, '-C', release.path, 'inhalt'],
        ['jarsigner', '-keystore', speicher, '-storepass', _kennwort, f.path, 'probe'],
      ]) {
        final r = Process.runSync(befehl.first, befehl.sublist(1));
        expect(r.exitCode, 0, reason: '${r.stdout}${r.stderr}');
      }
      File('${release.path}/inhalt').deleteSync();
    }
  }

  Future<Map<String, Object?>> starte(List<String> argumente, List<(String, String)> tippt,
      {String? jks, String? zertifikat}) async {
    final p = await startePython([
      '-c', _terminal, jsonEncode([for (final (worauf, was) in tippt) [worauf, was]]), //
      'java', _werkzeug, '--speicher', jks ?? speicher, '--probe-zertifikat', zertifikat ?? abdruck,
      ...argumente
    ], environment: {'LC_ALL': 'C.UTF-8'});
    final aus = await p.stdout.transform(utf8.decoder).join();
    return jsonDecode(aus) as Map<String, Object?>;
  }

  const tippFassung = ('tipp die Fassung ab', '3.0.1');
  const tippKennwort = ('Kennwort des Schlüsselspeichers', _kennwort);
  File liste() => File('${release.path}/liste');

  test('AUSGESTELLT IN JAVA, GEPRUEFT IN DART: jede Datei steht richtig darin', () async {
    if (ohne()) return;
    lege();
    final r = await starte(['3.0.1', release.path], [tippFassung, tippKennwort]);
    expect(r['ende'], 0, reason: '${r['aus']}');
    final l = UpdateListe.lies(liste().readAsBytesSync(), schluessel: [schluessel]);
    for (final a in UpdateArt.values.where((a) => a.laedt)) {
      final d = l.fuer(
          angesagt: '3.0.1',
          eigene: '3.0.0',
          system: a.system!,
          name: a.dateiname('3.0.1'),
          jetzt: DateTime.now());
      final b = File('${release.path}/${d.name}').readAsBytesSync();
      expect((d.groesse, d.sha256), (b.length, sha256Von(b)), reason: a.name);
    }
    final tage = l.gueltigBis.difference(DateTime.now().toUtc()).inDays;
    expect(tage, inInclusiveRange(179, 181));

    // DAS KENNWORT IST NIRGENDS ZU SEHEN: nicht im Terminal, nicht in der Prozessliste, in keiner
    // Datei.
    expect(r['aus'], isNot(contains(_kennwort)));
    expect(r['liste'], isNotEmpty, reason: 'sonst haette der Blick in die Liste nichts gesehen');
    expect('${r['liste']}', isNot(contains(_kennwort)));
    for (final f in release.listSync().whereType<File>()) {
      expect(latin1.decode(f.readAsBytesSync()), isNot(contains(_kennwort)));
    }

    // Und tool/update_liste_pruefen.dart sieht es genauso.
    final dart = '${File(Platform.resolvedExecutable).parent.path}/../../../dart-sdk/bin/dart';
    if (!File(dart).existsSync()) return;
    final pruefung = Process.runSync(dart, [
      '--packages=.dart_tool/package_config.json', 'tool/update_liste_pruefen.dart', //
      '--probe', '${schluessel.kennung}:${schluessel.modulus}', '3.0.1', release.path
    ]);
    expect(pruefung.exitCode, 0, reason: '${pruefung.stdout}${pruefung.stderr}');
    expect('stimmt ('.allMatches('${pruefung.stdout}'), hasLength(4));
    File('${release.path}/${UpdateArt.macPaket.dateiname('3.0.1')}').writeAsStringSync('getauscht');
    expect(
        Process.runSync(dart, [
          '--packages=.dart_tool/package_config.json', 'tool/update_liste_pruefen.dart', //
          '--probe', '${schluessel.kennung}:${schluessel.modulus}', '3.0.1', release.path
        ]).exitCode,
        1);
  }, timeout: const Timeout(Duration(minutes: 3)));

  Future<void> schreibtNichts(List<(String, String)> tippt, String sagt,
      {String? jks, String? zertifikat, List<String>? argumente}) async {
    final r = await starte(argumente ?? ['3.0.1', release.path], tippt,
        jks: jks, zertifikat: zertifikat);
    expect(r['aus'], contains(sagt));
    expect(r['ende'], 1);
    expect(liste().existsSync(), isFalse);
    expect(File('${release.path}/liste.neu').existsSync(), isFalse);
  }

  test('FALSCHES KENNWORT, FALSCH ABGETIPPT, FREMDER SCHLUESSEL: es wird nichts geschrieben',
      () async {
    if (ohne()) return;
    lege();
    await schreibtNichts([tippFassung, ('Kennwort des Schlüsselspeichers', 'falsch')],
        'Das Kennwort passt nicht');
    await schreibtNichts([('tipp die Fassung ab', '3.0.2')], 'nicht bestätigt');
    final fremd = '${ordner.path}/fremd.jks';
    erzeuge(fremd);
    await schreibtNichts([tippFassung, tippKennwort], 'nicht der Schlüssel von BitDM', jks: fremd);
    // OHNE --probe-zertifikat gilt nur Henriks: ein Wegwerf-Schluessel stellt nichts Echtes aus.
    await schreibtNichts([], 'nicht mit dem Schlüssel von BitDM unterschrieben',
        zertifikat: 'e325b01c08a1a679b6aac20ac9ae3ee255591b46b37dd92717f97085acc22063');
    await schreibtNichts([], 'keine Fassung', argumente: ['3.0.1/..', release.path]);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('EINE DATEI FEHLT: es fragt, und ohne sie steht das System nicht in der Liste', () async {
    if (ohne()) return;
    lege(aus: {UpdateArt.macPaket});
    await schreibtNichts([('Trotzdem weiter', 'n')], 'Es fehlt eine Datei');
    final r = await starte(
        ['3.0.1', release.path], [('Trotzdem weiter', 'j'), tippFassung, tippKennwort]);
    expect(r['ende'], 0, reason: '${r['aus']}');
    expect(liste().readAsStringSync(), isNot(contains('datei mac')));
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('EINE APK OHNE UNTERSCHRIFT oder eine falsche Pruefsumme daneben faellt auf', () async {
    if (ohne()) return;
    lege();
    final sha = File('${release.path}/bitdm-linux-x64-3.0.1.tar.gz.sha256')
      ..writeAsStringSync('${'0' * 64}  bitdm-linux-x64-3.0.1.tar.gz\n');
    await schreibtNichts([], 'passt nicht zu');
    sha.deleteSync();
    final apk = File('${release.path}/bitdm-3.0.1.apk');
    File('${release.path}/inhalt').writeAsStringSync('Inhalt');
    Process.runSync('jar', ['cf', apk.path, '-C', release.path, 'inhalt']);
    await schreibtNichts([], 'nicht mit dem Schlüssel von BitDM unterschrieben');
    apk.writeAsStringSync('gar keine');
    await schreibtNichts([], 'ist keine APK');
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('VERLAENGERN: nur das Datum ist neu, die Dateien muessen nicht mehr da sein', () async {
    if (ohne()) return;
    lege();
    expect((await starte(['3.0.1', release.path], [tippFassung, tippKennwort]))['ende'], 0);
    final lang = liste().readAsStringSync();
    expect((await starte(['--tage', '3', '3.0.1', release.path], [tippFassung, tippKennwort]))['ende'], 0);
    expect(liste().readAsStringSync(), isNot(lang));
    for (final f in release.listSync()) {
      if (!f.path.endsWith('/liste')) f.deleteSync();
    }
    final kurz = liste().readAsStringSync();
    final r = await starte(['--verlaengern', '3.0.1', release.path], [tippFassung, tippKennwort]);
    expect(r['ende'], 0, reason: '${r['aus']}');
    expect(liste().readAsStringSync(), lang,
        reason: 'gleiche Liste, gleiche Unterschrift: das laesst sich nachrechnen');

    // EINE UNTERWEGS GEAENDERTE LISTE darf Henrik nicht aus Versehen mitunterschreiben.
    final geaendert = kurz.replaceFirst(RegExp('[0-9a-f]{64}'), 'a' * 64);
    liste().writeAsStringSync(geaendert);
    final f = await starte(['--verlaengern', '3.0.1', release.path], [tippFassung, tippKennwort]);
    expect(f['ende'], 1);
    expect(f['aus'], contains('nicht deine Unterschrift'));
    expect(liste().readAsStringSync(), geaendert);
    expect((await starte(['--verlaengern', '3.0.2', release.path], []))['ende'], 1);
  }, timeout: const Timeout(Duration(minutes: 3)));
}
