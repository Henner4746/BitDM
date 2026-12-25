// datenordner_rechte_test.dart — unter Linux liest nur das eigene Konto mit.
//
// Uebersetzt linux/runner/datenordner.cc mit einem kleinen Hauptprogramm und
// sieht sich die Rechte auf der Platte an. Ohne C++-Uebersetzer oder GLib wird
// uebersprungen.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory ordner;
  String? programm;

  setUpAll(() {
    ordner = Directory.systemTemp.createTempSync('bitdm_rechte');
    if (!Platform.isLinux) return;
    ProcessResult? flags;
    try {
      flags = Process.runSync('pkg-config', ['--cflags', '--libs', 'glib-2.0']);
    } on ProcessException {
      return;
    }
    if (flags.exitCode != 0) return;
    File('${ordner.path}/haupt.cc').writeAsStringSync('#include "datenordner.h"\n'
        'int main() { g_print("%s", datenordner()); }\n');
    for (final cxx in ['c++', 'g++', 'clang++']) {
      try {
        final r = Process.runSync(cxx, [
          '-std=c++14', '-Wall', '-Werror', '-DAPPLICATION_ID="com.bitdm.bitdm"',
          '-Ilinux/runner', 'linux/runner/datenordner.cc', '${ordner.path}/haupt.cc',
          '-o', '${ordner.path}/bitdm',
          ...(flags.stdout as String).trim().split(RegExp(r'\s+')), //
        ]);
        if (r.exitCode != 0) fail('${r.stderr}');
        programm = '${ordner.path}/bitdm';
        return;
      } on ProcessException {
        // Den naechsten versuchen.
      }
    }
  });
  tearDownAll(() => ordner.deleteSync(recursive: true));

  late Directory daten;
  setUp(() => daten = ordner.createTempSync('daten'));

  String waehle() {
    final r = Process.runSync(programm!, const [], environment: {'XDG_DATA_HOME': daten.path});
    expect(r.exitCode, 0);
    return r.stdout as String;
  }

  void rechte(String pfad, String soll) =>
      Process.runSync('chmod', [soll, '${daten.path}/$pfad']);
  String hat(String pfad) =>
      (FileStat.statSync('${daten.path}/$pfad').mode & 0x1FF).toRadixString(8);

  bool ohne() {
    if (programm != null) return false;
    markTestSkipped('kein Linux mit C++ und GLib');
    return true;
  }

  test('ein vorhandener Datenordner bekommt 0700', () {
    if (ohne()) return;
    Directory('${daten.path}/com.bitdm.bitdm').createSync();
    rechte('com.bitdm.bitdm', '755');
    expect(waehle(), '${daten.path}/com.bitdm.bitdm');
    expect(hat('com.bitdm.bitdm'), '700');
  });

  test('ein neuer auch', () {
    if (ohne()) return;
    waehle();
    expect(hat('com.bitdm.bitdm'), '700');
  });

  test('am alten Ort nur die Daten, nicht das Programm', () {
    if (ohne()) return;
    Directory('${daten.path}/bitdm/anhaenge').createSync(recursive: true);
    for (final f in ['bitdm.db', 'bitdm.db-wal', 'bitdm-faecher.json', 'bitdm.so']) {
      File('${daten.path}/bitdm/$f').writeAsStringSync('x');
      rechte('bitdm/$f', '644');
    }
    rechte('bitdm', '755');
    rechte('bitdm/anhaenge', '755');
    expect(waehle(), '${daten.path}/bitdm');
    for (final f in ['bitdm.db', 'bitdm.db-wal', 'bitdm-faecher.json']) {
      expect(hat('bitdm/$f'), '600', reason: f);
    }
    expect(hat('bitdm/anhaenge'), '700');
    expect(hat('bitdm/bitdm.so'), '644');
    expect(hat('bitdm'), '755');
  });
}
