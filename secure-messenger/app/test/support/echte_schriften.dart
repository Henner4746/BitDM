// echte_schriften.dart — die Schriften der App in einen Widget-Test laden.
//
// OHNE SIE MISST EIN TEST AUF UEBERLAUF DAS FALSCHE: die Ersatzschrift von
// flutter_test ist je Zeichen so breit wie hoch, Chivo Mono nur rund 0,6-mal
// so breit. Bei doppelter Schrift laufen dann Zeilen ueber, die auf dem Geraet
// bequem passen.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';

/// In `setUpAll` aufrufen.
Future<void> ladeEchteSchriften() async {
  for (final (name, datei) in const [
    ('Doto', 'Doto.ttf'),
    ('Chivo Mono', 'ChivoMono.ttf'),
    ('BitDM Symbole', 'NotoSansSymbols2-BitDM.ttf'),
    ('BitDM Mathe', 'NotoSansMath-BitDM.ttf'),
    ('BitDM Kana', 'NotoSansJP-BitDM.ttf'),
  ]) {
    final bytes = File('assets/fonts/$datei').readAsBytesSync();
    await (FontLoader(name)
          ..addFont(Future.value(ByteData.sublistView(bytes))))
        .load();
  }
}

/// Zweiter Name derselben Sache (aus einem anderen Zweig uebernommen).
Future<void> ladeAppSchriften() => ladeEchteSchriften();
