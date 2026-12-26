// update_linux_test.dart — der Tausch unter Linux, mit erfundenen Programmen.
//
// Uebersetzt linux/runner/update_tausch.cc mit einem kleinen Hauptprogramm, das statt eines
// Fensters einem Drehbuch folgt, und laesst die Dart-Haelfte (update_linux.dart) damit reden. Es
// sind echte Prozesse und echte Ordner. Den ganzen Weg mit dem richtigen BitDM geht
// tools/windows_pruefung.py --nur-update.
//
// WORAUF ES ANKOMMT: was auch passiert, am Platz liegt danach IMMER EIN GANZES BitDM.

import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:bitdm/core/update/update_einrichter.dart';
import 'package:bitdm/core/update/update_linux.dart';
import 'package:bitdm/core/update/update_liste.dart';

import 'package:flutter_test/flutter_test.dart';

import '../support/update_hilfe.dart';

/// Was die erfundenen Programme tun, steht je Ordner in data/flutter_assets/drehbuch; was sie
/// taten, in der Datei, die protokoll daneben nennt.
const _haupt = r'''
#include "update_tausch.h"
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#include <string>
static std::string lies(const std::string& p) {
  char b[1000] = {0};
  FILE* f = fopen(p.c_str(), "r");
  if (f) { size_t n = fread(b, 1, 999, f); b[n] = 0; fclose(f); }
  std::string s = b;
  while (!s.empty() && s.back() == '\n') s.pop_back();
  return s;
}
int main(int argc, char** argv) {
  const int e = update_auftrag(argc, argv);
  if (e >= 0) return e;
  if (argc == 3 && !strcmp(argv[1], "--taugt")) return update_ordner_taugt(argv[2]) ? 0 : 1;
  if (argc == 3 && !strcmp(argv[1], "--bei-anderen")) return update_offen_bei_anderen(argv[2]) ? 0 : 1;
  if (argc == 2 && !strcmp(argv[1], "--raeume")) { update_raeume(); return 0; }
  update_merke_startzeichen();
  const std::string hier = update_programmordner();
  const std::string buch = lies(hier + "/data/flutter_assets/drehbuch");
  if (FILE* f = fopen(lies(hier + "/data/flutter_assets/protokoll").c_str(), "a")) {
    fprintf(f, "%s %s\n", lies(hier + "/data/flutter_assets/fassung").c_str(), argc > 1 ? argv[1] : "-");
    fclose(f);
  }
  // GTK schreibt nach stderr. Wer dabei stirbt, war keine gute neue Fassung.
  fprintf(stderr, "Gtk-WARNING\n"); fflush(stderr);
  if (buch == "stirbt") return 1;
  if (buch == "geht-gut-aus") return 0;
  if (buch == "haengt") { sleep(4); return 0; }
  update_gestartet();
  // Ein zweites Zeichen darf nichts anrichten.
  update_gestartet();
  usleep(300000);
  return 0;
}
''';

void main() {
  late Directory wurzel;
  String? programm;
  String? bibliothek;

  String? uebersetze(List<String> argumente) {
    for (final cxx in ['c++', 'g++', 'clang++']) {
      try {
        final r = Process.runSync(cxx, argumente);
        return r.exitCode == 0 ? '' : '${r.stderr}';
      } on ProcessException {
        // Den naechsten versuchen.
      }
    }
    return null;
  }

  setUpAll(() {
    wurzel = Directory.systemTemp.createTempSync('bitdm-tausch');
    if (!Platform.isLinux) return;
    File('${wurzel.path}/haupt.cc').writeAsStringSync(_haupt);
    File('${wurzel.path}/leer.cc').writeAsStringSync('extern "C" int nichts() { return 0; }');
    final r = uebersetze([
      '-std=c++14', '-Wall', '-Werror', '-O2', '-DBITDM_UPDATE_GEDULD=2', '-DBITDM_UPDATE_RESTE=2',
      '-Ilinux/runner', //
      'linux/runner/update_tausch.cc', '${wurzel.path}/haupt.cc', '-ldl',
      '-o', '${wurzel.path}/bitdm'
    ]);
    if (r == null) return;
    if (r.isNotEmpty) fail(r);
    expect(uebersetze(['-shared', '-fPIC', '${wurzel.path}/leer.cc', '-o', '${wurzel.path}/leer.so']), '');
    programm = '${wurzel.path}/bitdm';
    bibliothek = '${wurzel.path}/leer.so';
  });
  tearDownAll(() => wurzel.deleteSync(recursive: true));

  late Directory ort;
  setUp(() => ort = wurzel.createTempSync('ort mit Lücke '));

  File protokoll() => File('${ort.path}/protokoll');
  String prot() => protokoll().existsSync() ? protokoll().readAsStringSync().trim() : '';

  /// Legt ein BitDM an, wie es ausgepackt aussieht.
  Directory lege(String wo, String fassung, {String drehbuch = '', int ballast = 200000}) {
    final o = Directory('${ort.path}/$wo')..createSync(recursive: true);
    Directory('${o.path}/lib').createSync();
    Directory('${o.path}/data/flutter_assets').createSync(recursive: true);
    File(programm!).copySync('${o.path}/bitdm');
    for (final b in ['libapp.so', 'libsqlite3.so', 'liblibsignal_frb.so']) {
      File(bibliothek!).copySync('${o.path}/lib/$b');
    }
    File('${o.path}/data/flutter_assets/fassung').writeAsStringSync(fassung);
    File('${o.path}/data/flutter_assets/drehbuch').writeAsStringSync(drehbuch);
    File('${o.path}/data/flutter_assets/protokoll').writeAsStringSync(protokoll().path);
    File('${o.path}/data/flutter_assets/ballast').writeAsStringSync(fassung * ballast);
    File('${o.path}/README.txt').writeAsStringSync('BitDM $fassung');
    return o;
  }

  /// Welche Fassung ganz in [o] liegt. "halb", wenn etwas fehlt oder gemischt ist.
  String liegt(Directory o) {
    try {
      final f = File('${o.path}/data/flutter_assets/fassung').readAsStringSync();
      final ganz = File('${o.path}/README.txt').readAsStringSync() == 'BitDM $f' &&
          File('${o.path}/data/flutter_assets/ballast').readAsStringSync().startsWith(f) &&
          File('${o.path}/data/flutter_assets/ballast').lengthSync() == f.length * 200000 &&
          File('${o.path}/lib/liblibsignal_frb.so').existsSync() &&
          FileStat.statSync('${o.path}/bitdm').mode & 0x40 != 0;
      return ganz ? f : 'halb';
    } on FileSystemException {
      return 'halb';
    }
  }

  /// Wie .github/workflows/linux.yml das Paket schnuert.
  File schnuere(Directory o) {
    final p = File('${ort.path}/paket.tar.gz');
    final r = Process.runSync('tar',
        ['-C', o.path, '--transform', r's,^\.,bitdm,S', '-czf', p.path, '.']);
    expect(r.exitCode, 0, reason: '${r.stderr}');
    o.deleteSync(recursive: true);
    return p;
  }

  List<String> reste() => [
        for (final e in ort.listSync())
          if (e.path.contains('.bitdm-tausch-')) e.path
      ];

  Future<void> warteAuf(bool Function() wenn, [int s = 8]) async {
    for (var i = 0; !wenn() && i < s * 50; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  /// Der ganze Weg der alten Fassung. [vorDemLos]: statt "los" zu schreiben und zu gehen.
  Future<List<String>> tausche(Directory alt, File paket,
      {UpdateDatei? soll, Future<void> Function(LinuxEinrichter e)? beende}) async {
    final e = LinuxEinrichter(
        programmordner: () async => alt.path, geduld: const Duration(seconds: 5));
    final b = paket.readAsBytesSync();
    final schritte = <String>[];
    await e.richteEin(UpdateAuftrag(
        paket: paket,
        soll: soll ?? UpdateDatei(name: 'x', groesse: b.length, sha256: sha256Von(b)),
        fassung: '2',
        schliesse: () async => schritte.add('zu'),
        beende: () async {
          schritte.add('ende');
          // Die Leitung geht zu, wie wenn der Prozess endet.
          await (beende?.call(e) ?? e.leitung!.close());
        }));
    return schritte;
  }

  bool ohne() {
    if (programm != null) return false;
    markTestSkipped('kein Linux mit C++');
    return true;
  }

  Matcher gescheitert({bool falscheDatei = false}) => throwsA(isA<EinrichtenGescheitert>()
      .having((e) => e.falscheDatei, 'falscheDatei', falscheDatei));

  test('EIN GUTER TAUSCH: die neue liegt am Platz und laeuft, von der alten ist nichts uebrig',
      () async {
    if (ohne()) return;
    final paket = schnuere(lege('b', '2'));
    final alt = lege('BitDM äöü', '1');
    Process.runSync('chmod', ['751', alt.path]);
    expect(await tausche(alt, paket), ['zu', 'ende']);
    await warteAuf(() => prot().isNotEmpty && reste().isEmpty);
    expect(prot(), '2 --nach-update');
    expect(liegt(alt), '2');
    expect(reste(), isEmpty);
    expect((FileStat.statSync(alt.path).mode & 0x1ff).toRadixString(8), '751',
        reason: 'wer BitDM starten durfte, darf es weiter');
  });

  test('DIE NEUE LAEDT HIER NICHT: die alte laeuft einfach weiter, und nichts bleibt liegen',
      () async {
    if (ohne()) return;
    final kaputt = lege('b', '2');
    File('${kaputt.path}/lib/libsqlite3.so').writeAsStringSync('keine Bibliothek');
    final paket = schnuere(kaputt);
    final alt = lege('a', '1');
    await expectLater(tausche(alt, paket), gescheitert());
    expect((liegt(alt), reste().length, prot()), ('1', 0, ''));
    // Ein Programm, das gar nicht erst startet.
    final leer = lege('b', '2');
    File('${leer.path}/bitdm').writeAsStringSync('#!/gibt/es/nicht\n');
    await expectLater(tausche(alt, schnuere(leer)), gescheitert());
    expect((liegt(alt), reste().length), ('1', 0));
  });

  test('DIE NEUE STIRBT VOR IHREM ZEICHEN: zurueckgetauscht, die alte startet und weiss es',
      () async {
    if (ohne()) return;
    for (final buch in ['stirbt', 'geht-gut-aus']) {
      if (protokoll().existsSync()) protokoll().deleteSync();
      final paket = schnuere(lege('b', '2', drehbuch: buch));
      final alt = lege('a-$buch', '1');
      await tausche(alt, paket);
      await warteAuf(() => prot().contains('\n') && reste().isEmpty);
      expect(prot().split('\n'), ['2 --nach-update', '1 --update-misslungen'], reason: buch);
      expect(liegt(alt), '1', reason: buch);
      expect(reste(), isEmpty, reason: buch);
    }
  });

  test('DIE NEUE HAENGT: nichts wird angefasst, die alte bleibt daneben liegen', () async {
    if (ohne()) return;
    final paket = schnuere(lege('b', '2', drehbuch: 'haengt'));
    final alt = lege('a', '1');
    await tausche(alt, paket);
    await Future<void>.delayed(const Duration(seconds: 3));
    expect(liegt(alt), '2');
    expect(liegt(Directory(reste().single)), '1');
  });

  test('DIE ALTE STIRBT OHNE "los": nichts wird getauscht', () async {
    if (ohne()) return;
    final paket = schnuere(lege('b', '2'));
    final alt = lege('a', '1');
    final neu = Directory('${ort.path}/.bitdm-tausch-abcdef')..createSync();
    Process.runSync('tar', ['-xzf', paket.path, '--strip-components=1', '-C', neu.path]);
    for (final wort in ['', 'lo', 'los', 'los los\n']) {
      if (!neu.existsSync()) {
        neu.createSync();
        Process.runSync('tar', ['-xzf', paket.path, '--strip-components=1', '-C', neu.path]);
      }
      final p = await Process.start('${neu.path}/bitdm', ['--tausche', alt.path]);
      final erste = await p.stdout.transform(const SystemEncoding().decoder).first;
      expect(erste, 'bereit 1\n');
      p.stdin.write(wort);
      await p.stdin.close();
      expect(await p.exitCode, 7, reason: '"$wort"');
      expect((liegt(alt), reste().length, prot()), ('1', 0, ''));
    }
  });

  test('ABGESCHOSSEN, WANN AUCH IMMER: am Platz liegt immer ein ganzes BitDM', () async {
    if (ohne()) return;
    final paket = schnuere(lege('b', '2'));
    final wuerfel = Random(7);
    final gesehen = <String>{};
    for (var i = 0; i < 40; i++) {
      final alt = lege('a$i', '1');
      final neu = Directory('${ort.path}/.bitdm-tausch-ab${1000 + i}')..createSync();
      Process.runSync('tar', ['-xzf', paket.path, '--strip-components=1', '-C', neu.path]);
      final p = await Process.start('${neu.path}/bitdm', ['--tausche', alt.path]);
      await p.stdout.first;
      p.stdin.write('los\n');
      unawaited(p.stdin.close());
      await Future<void>.delayed(Duration(microseconds: wuerfel.nextInt(9000)));
      p.kill(ProcessSignal.sigkill);
      await p.exitCode;
      final da = liegt(alt);
      expect(da, isNot('halb'), reason: 'Lauf $i');
      gesehen.add(da);
    }
    // Sonst haette der Test immer nur eine Seite getroffen.
    expect(gesehen, {'1', '2'});
  });

  test('EINE ANDERE DATEI ALS DIE GEPRUEFTE: es wird nicht einmal ausgepackt', () async {
    if (ohne()) return;
    final paket = schnuere(lege('b', '2'));
    final alt = lege('a', '1');
    final b = paket.readAsBytesSync();
    final soll = UpdateDatei(name: 'x', groesse: b.length, sha256: sha256Von(b));
    paket.writeAsBytesSync([...b]..[b.length ~/ 2] ^= 1);
    await expectLater(tausche(alt, paket, soll: soll), gescheitert(falscheDatei: true));
    paket.writeAsBytesSync(b.sublist(0, b.length - 1));
    await expectLater(tausche(alt, paket, soll: soll), gescheitert(falscheDatei: true));
    paket.deleteSync();
    paket.createSync();
    await expectLater(tausche(alt, paket, soll: soll), gescheitert(falscheDatei: true));
    expect((liegt(alt), reste().length), ('1', 0));
  });

  test('KEIN ARCHIV, obwohl der Pruefwert stimmt: BitDM laeuft weiter', () async {
    if (ohne()) return;
    final alt = lege('a', '1');
    final paket = File('${ort.path}/p')..writeAsStringSync('kein Archiv' * 1000);
    await expectLater(tausche(alt, paket), gescheitert());
    expect((liegt(alt), reste().length), ('1', 0));
  });

  test('KEIN SCHREIBRECHT DANEBEN: BitDM laeuft weiter', () async {
    if (ohne()) return;
    final paket = schnuere(lege('b', '2'));
    final alt = lege('zu/a', '1');
    Process.runSync('chmod', ['555', '${ort.path}/zu']);
    try {
      await expectLater(tausche(alt, paket), gescheitert());
      expect(liegt(alt), '1');
    } finally {
      Process.runSync('chmod', ['755', '${ort.path}/zu']);
    }
  });

  test('EIN ORDNER, DEN MAN NICHT TAUSCHEN DARF', () {
    if (ohne()) return;
    bool taugt(String wo) => Process.runSync(programm!, ['--taugt', wo]).exitCode == 0;
    final gut = lege('gut', '1');
    File('${gut.path}/data/icudtl.dat').createSync();
    File('${gut.path}/data/bitdm.png').createSync();
    File('${gut.path}/lib/libwebcrypto.so.1.2').createSync();
    expect(taugt(gut.path), isTrue);
    void nicht(String was, void Function(Directory o) tu) {
      final o = lege(was, '1');
      tu(o);
      expect(taugt(o.path), isFalse, reason: was);
    }

    // DAS WICHTIGSTE: bei manchen liegen hier die Nachrichten (docs/LINUX.md).
    nicht('mit Nachrichten', (o) => File('${o.path}/bitdm.db').createSync());
    nicht('mit etwas Eigenem', (o) => File('${o.path}/meine notizen.txt').createSync());
    // EINE EBENE TIEFER GENAUSO: der alte Ordner wird nach dem Tausch geloescht, samt allem darin.
    nicht('mit einer Sicherung in data',
        (o) => File('${o.path}/data/bitdm-sicherung-2026-12-26.bitdm').createSync());
    nicht('mit einem Ordner in data', (o) => Directory('${o.path}/data/Fotos').createSync());
    nicht('mit etwas Eigenem in lib', (o) => File('${o.path}/lib/notiz.txt').createSync());
    nicht('ohne Programm', (o) => File('${o.path}/bitdm').deleteSync());
    nicht('fuer alle beschreibbar', (o) => Process.runSync('chmod', ['777', o.path]));
    nicht('darin etwas fuer alle beschreibbar',
        (o) => Process.runSync('chmod', ['777', '${o.path}/lib']));
    nicht('mit einem Link darin', (o) {
      Directory('${o.path}/data').renameSync('${ort.path}/woanders');
      Link('${o.path}/data').createSync('${ort.path}/woanders');
    });
    expect(taugt('/usr/bin'), isFalse, reason: 'gehoert jemand anderem');
    expect(taugt('${ort.path}/gibt es nicht'), isFalse);
    // Ein Link AUF den Ordner ist keiner: ausgetauscht wuerde sonst nur der Link.
    Link('${ort.path}/verweis').createSync(gut.path);
    expect(taugt('${ort.path}/verweis'), isFalse);
  });

  test('EIN ANDERES KONTO HAT ES OFFEN: das faellt auf, das eigene zaehlt dabei nicht', () async {
    if (ohne()) return;
    bool offen(String wo) => Process.runSync(programm!, ['--bei-anderen', wo]).exitCode == 0;
    final o = lege('a', '1', drehbuch: 'haengt');
    final p = await Process.start('${o.path}/bitdm', []);
    addTearDown(p.kill);
    await warteAuf(() => prot().isNotEmpty);
    expect(offen('${o.path}/bitdm'), isFalse, reason: 'das sieht laeuft() genauer');
    expect(offen('${ort.path}/gibt es nicht'), isFalse);

    // Ein zweites Konto gibt es im Test nicht, aber auf jedem Rechner laeuft etwas, das root gehoert.
    final ich = Process.runSync('id', ['-u']).stdout.toString().trim();
    for (final d in Directory('/proc').listSync().whereType<Directory>()) {
      if (int.tryParse(d.uri.pathSegments.lastWhere((s) => s.isNotEmpty)) == null) continue;
      final String weg;
      try {
        weg = File('${d.path}/cmdline').readAsStringSync().split('\u0000').first;
        final status = File('${d.path}/status').readAsStringSync();
        if (RegExp(r'^Uid:\s+\d+\s+(\d+)', multiLine: true).firstMatch(status)?[1] == ich) continue;
      } on FileSystemException {
        continue;
      }
      if (!weg.startsWith('/') || !File(weg).existsSync()) continue;
      expect(offen(weg), isTrue, reason: weg);
      return;
    }
    markTestSkipped('hier laeuft nichts von anderen');
  }, skip: !Platform.isLinux);

  test('VON HAND GERUFEN passiert nichts', () {
    if (ohne()) return;
    final a = lege('a', '1'), b = lege('b', '2');
    expect(Process.runSync('${a.path}/bitdm', ['--tausche', b.path]).exitCode, 3);
    expect((liegt(a), liegt(b)), ('1', '2'));
    expect(Process.runSync('${a.path}/bitdm', ['--startprobe']).exitCode, 0);
    File('${a.path}/lib/liblibsignal_frb.so').deleteSync();
    expect(Process.runSync('${a.path}/bitdm', ['--startprobe']).exitCode, 5);
  });

  test('RESTE: nur eigene Tauschordner, nur alte, und nie etwas Fremdes', () async {
    if (ohne()) return;
    final a = lege('a', '1');
    final reif = lege('.bitdm-tausch-reif00', '1');
    final fremd = lege('.bitdm-tausch-fremd0', '1');
    File('${fremd.path}/bitdm.db').writeAsStringSync('Nachrichten');
    final tiefer = lege('.bitdm-tausch-tiefer', '1');
    File('${tiefer.path}/data/bitdm-sicherung.bitdm').writeAsStringSync('Nachrichten');
    // Beim letzten Mal kam das Loeschen nicht bis zum Ende.
    final halb = lege('.bitdm-tausch-halb00', '1');
    Directory('${halb.path}/lib').deleteSync(recursive: true);
    final anders = Directory('${ort.path}/.bitdm-tauschen')..createSync();
    // Das Alter steht in der ctime, und die laesst sich nicht setzen.
    await Future<void>.delayed(const Duration(milliseconds: 3100));
    final frisch = lege('.bitdm-tausch-neu000', '1');
    Process.runSync('${a.path}/bitdm', ['--raeume']);
    expect(reif.existsSync() || halb.existsSync(), isFalse);
    expect(frisch.existsSync(), isTrue, reason: 'dort packt vielleicht gerade jemand aus');
    expect(fremd.existsSync() && anders.existsSync(), isTrue);
    expect(File('${tiefer.path}/data/bitdm-sicherung.bitdm').existsSync(), isTrue);
    expect(liegt(a), '1');
  });

  test('DIE NAMEN SIND DIE AUS linux/CMakeLists.txt', () {
    final quelle = File('linux/runner/update_tausch.cc').readAsStringSync();
    Set<String> liste(String name) {
      final block = RegExp('$name' r'\[\] = \{([^}]*)\}').firstMatch(quelle)![1]!;
      return {for (final m in RegExp('"([^"]+)"').allMatches(block)) m[1]!};
    }
    final bau = File('linux/CMakeLists.txt').readAsStringSync();
    // Was der Bau oben in den Ordner legt: das Programm, lib, data und die Dateien aus paket/.
    final soll = {
      RegExp(r'set\(BINARY_NAME "([^"]+)"\)').firstMatch(bau)![1]!,
      for (final m in RegExp(r'CMAKE_INSTALL_PREFIX\}/([a-z]+)"').allMatches(bau)) m[1]!,
      for (final e in Directory('linux/paket').listSync())
        if (!e.path.endsWith('.png')) e.uri.pathSegments.last,
    };
    expect(liste('kMitgebracht'), soll);
    // Und in data: die Schriftdaten, die Dateien der App und das Symbol. Was in lib liegt, sind
    // Bibliotheken, die heissen mit jeder Fassung anders.
    expect(bau, contains(r'install(FILES "${FLUTTER_ICU_DATA_FILE}" DESTINATION "${INSTALL_BUNDLE_DATA_DIR}"'));
    expect(liste('kInData'), {
      'icudtl.dat',
      RegExp(r'set\(FLUTTER_ASSET_DIR_NAME "([^"]+)"\)').firstMatch(bau)![1]!,
      for (final e in Directory('linux/paket').listSync())
        if (e.path.endsWith('.png')) e.uri.pathSegments.last,
    });
    expect(RegExp(r'DESTINATION "\$\{INSTALL_BUNDLE_DATA_DIR\}"').allMatches(bau), hasLength(3),
        reason: 'kommt etwas dazu, gehoert es in kInData');
  });

  test('DIE ABSPRACHE mit 3.0.0 steht auf beiden Seiten gleich da', () {
    final neu = File('linux/runner/update_tausch.cc').readAsStringSync();
    final alt = File('lib/core/update/update_linux.dart').readAsStringSync();
    for (final wort in ['--tausche', 'bereit 1', r'los\n', '.bitdm-tausch-']) {
      expect(neu, contains(wort), reason: wort);
      expect(alt, contains(wort), reason: wort);
    }
    for (final a in [nachUpdateArgument, updateMisslungenArgument]) {
      expect(neu, contains('"$a"'));
    }
  });
}
