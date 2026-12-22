// pc_namen_test.dart — Namen, die an mehreren Stellen gleich sein muessen, ohne
// dass ein Uebersetzer es merkt.
//
// Der wichtigste: Aus APPLICATION_ID (Linux) und CompanyName/ProductName
// (Windows) entsteht der Datenordner. Wer sie "verschoenert", laesst alle
// Nutzer nach dem Aktualisieren vor einem leeren BitDM stehen.

import 'dart:io';

import 'package:bitdm/core/lock/vault_store.dart';
import 'package:flutter_test/flutter_test.dart';

String _lies(String pfad) => File(pfad).readAsStringSync();

/// Die Werte einer Schluesseldatei (.desktop), ohne Sprachfassungen.
Map<String, String> _eintrag(String text) => {
      for (final zeile in text.split('\n'))
        if (zeile.contains('='))
          zeile.substring(0, zeile.indexOf('=')):
              zeile.substring(zeile.indexOf('=') + 1).trim(),
    };

void main() {
  test('der Datenordner bleibt, wo er ist', () {
    expect(_lies('linux/CMakeLists.txt'),
        contains('set(APPLICATION_ID "com.bitdm.bitdm")'));
    final rc = _lies('windows/runner/Runner.rc');
    expect(rc, contains(r'VALUE "CompanyName", "com.bitdm" "\0"'));
    expect(rc, contains(r'VALUE "ProductName", "bitdm" "\0"'));
    expect(_lies('windows/bitdm.iss'), contains(r"'{userappdata}\com.bitdm'"));
  });

  test('Windows zeigt BitDM, und die Lizenz stimmt', () {
    final rc = _lies('windows/runner/Runner.rc');
    expect(rc, contains(r'VALUE "FileDescription", "BitDM" "\0"'));
    expect(rc, contains('AGPL'));
    expect(rc, isNot(contains('All rights reserved')));
  });

  test('der Installer fragt nach demselben Mutex, den BitDM haelt', () {
    final mutex = RegExp(r'kMutex\[\] = L"([^"]+)"')
        .firstMatch(_lies('windows/runner/einzelstart.cpp'))!
        .group(1)!;
    expect(_lies('windows/bitdm.iss'), contains("Mutex = '$mutex';"));
  });

  test('Linux: das Startprogramm erkennt vorhandene Daten an denselben Namen',
      () {
    // Kennt es einen davon nicht mehr, legt es neben den Daten von jemandem mit
    // Programmordner ~/.local/share/bitdm einen leeren Datenordner an, und beim
    // naechsten Start sind alle Chats scheinbar weg (Gegenpruefung 22.12.2026).
    final runner = _lies('linux/runner/datenordner.cc');
    expect(runner, contains('"bitdm.db", "$vaultDateiname"'));
    expect(_lies('lib/main.dart'), contains(r"'$ablageWeg/bitdm.db'"));
    // Und niemand sonst im Startprogramm legt ihn an.
    for (final f in Directory('linux/runner').listSync().whereType<File>()) {
      if (f.uri.pathSegments.last == 'datenordner.cc') continue;
      expect(f.readAsStringSync(), isNot(contains('g_mkdir')), reason: f.path);
    }
  });

  group('Linux-Archiv', () {
    test('Menueeintrag, Symbol, Skript und Kurzanleitung kommen mit', () {
      final cmake = _lies('linux/CMakeLists.txt');
      for (final datei in const [
        'bitdm.png',
        'com.bitdm.bitdm.desktop',
        'README.txt',
        'menu-entry.sh',
      ]) {
        expect(File('linux/paket/$datei').existsSync(), isTrue, reason: datei);
        expect(cmake, contains('/paket/$datei"'), reason: datei);
      }
      // Dort liest runner/fenster.cc das Fenstersymbol.
      expect(cmake, contains(RegExp(r'paket/bitdm\.png"\s+DESTINATION '
          r'"\$\{INSTALL_BUNDLE_DATA_DIR\}"')));
    });

    test('der Menueeintrag gehoert zum Fenster und nimmt Einladungslinks', () {
      final e = _eintrag(_lies('linux/paket/com.bitdm.bitdm.desktop'));
      expect(e['Name'], 'BitDM');
      // Sonst zeigt die Leiste ein zweites, graues Symbol neben dem Eintrag.
      expect(e['StartupWMClass'], 'com.bitdm.bitdm');
      expect(e['MimeType'], 'x-scheme-handler/bitdm;');
      expect(e['Exec'], endsWith(' %u'));
    });
  });
}
