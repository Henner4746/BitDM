// datei_programm_test.dart — "Oeffnen" sagt es, wenn Linux kein Programm fuer
// die Datei hat. GTK meldet dann trotzdem Erfolg, und es geschah still nichts.
//
// Uebersetzt linux/runner/datei_programm.cc mit einem kleinen Hauptprogramm und
// gibt ihm einen Desktop mit genau einem Programm. Ohne C++ oder GIO wird
// uebersprungen.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory ordner;
  String? programm;

  setUpAll(() {
    ordner = Directory.systemTemp.createTempSync('bitdm_programm');
    if (!Platform.isLinux) return;
    ProcessResult flags;
    try {
      flags = Process.runSync('pkg-config', ['--cflags', '--libs', 'gio-2.0']);
    } on ProcessException {
      return;
    }
    if (flags.exitCode != 0) return;
    File('${ordner.path}/haupt.cc').writeAsStringSync('#include "datei_programm.h"\n'
        'int main(int, char** w) { g_print(datei_hat_programm(w[1]) ? "ja" : "nein"); }\n');
    File('${ordner.path}/daten/applications/bild.desktop')
      ..createSync(recursive: true)
      ..writeAsStringSync('[Desktop Entry]\nType=Application\nName=Bild\n'
          'Exec=/bin/true %f\nMimeType=image/png;\n');
    File('${ordner.path}/daten/applications/mimeapps.list')
        .writeAsStringSync('[Default Applications]\nimage/png=bild.desktop\n');
    File('${ordner.path}/daten/applications/mimeinfo.cache')
        .writeAsStringSync('[MIME Cache]\nimage/png=bild.desktop;\n');
    File('${ordner.path}/daten/mime/globs2')
      ..createSync(recursive: true)
      ..writeAsStringSync('50:image/png:*.png\n');
    for (final cxx in ['c++', 'g++', 'clang++']) {
      try {
        final r = Process.runSync(cxx, [
          '-std=c++14', '-Wall', '-Werror', '-Ilinux/runner', //
          'linux/runner/datei_programm.cc', '${ordner.path}/haupt.cc',
          '-o', '${ordner.path}/probe',
          ...(flags.stdout as String).trim().split(RegExp(r'\s+')),
        ]);
        if (r.exitCode != 0) fail('${r.stderr}');
        programm = '${ordner.path}/probe';
        return;
      } on ProcessException {
        // Den naechsten versuchen.
      }
    }
  });
  tearDownAll(() => ordner.deleteSync(recursive: true));

  /// Null: hier laesst es sich nicht pruefen.
  String? frage(String name, List<int> inhalt) {
    if (programm == null) {
      markTestSkipped('kein Linux mit C++ und GIO');
      return null;
    }
    final datei = File('${ordner.path}/$name')..writeAsBytesSync(inhalt);
    return Process.runSync(programm!, [datei.path], includeParentEnvironment: false, environment: {
      'PATH': Platform.environment['PATH'] ?? '',
      'HOME': ordner.path,
      'XDG_DATA_HOME': '${ordner.path}/daten',
      'XDG_CONFIG_HOME': '${ordner.path}/config',
      'XDG_CONFIG_DIRS': '${ordner.path}/leer',
      'XDG_DATA_DIRS': '${ordner.path}/leer',
    }).stdout as String;
  }

  const png = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0, 0, 0, 13];

  test('KEIN PROGRAMM FUER DIE DATEI: das kommt zurueck', () {
    final aus = frage('probe.xyz', [0, 1, 2, 255, 254]);
    if (aus != null) expect(aus, 'nein');
  });

  test('mit Programm geht sie auf', () {
    final aus = frage('bild.png', png);
    if (aus != null) expect(aus, 'ja');
  });

  test('der Kanal fragt, bevor GTK oeffnet', () {
    final quelle = File('linux/runner/datei_kanal.cc').readAsStringSync();
    expect(quelle, matches(RegExp(
        r'if \(!datei_hat_programm\(pfad\)\) return FALSE;\s*return gtk_show_uri_on_window')));
  });
}
