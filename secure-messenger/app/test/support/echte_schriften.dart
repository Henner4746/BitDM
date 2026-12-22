// echte_schriften.dart — laedt die Schriften der App in einen Widget-Test.
//
// Ohne sie zeichnet flutter_test jedes Zeichen als Quadrat. Fuer "ist der
// Knopf da" reicht das; ob ein Wort umbricht oder ein Reiter in die Zeile
// passt, laesst sich damit nicht messen.

import 'dart:io';

import 'package:flutter/services.dart';

Future<void> ladeAppSchriften() async {
  const schriften = {
    'Doto': 'assets/fonts/Doto.ttf',
    'Chivo Mono': 'assets/fonts/ChivoMono.ttf',
    'BitDM Symbole': 'assets/fonts/NotoSansSymbols2-BitDM.ttf',
    'BitDM Mathe': 'assets/fonts/NotoSansMath-BitDM.ttf',
  };
  for (final e in schriften.entries) {
    final daten = await File(e.value).readAsBytes();
    await (FontLoader(e.key)
          ..addFont(Future.value(ByteData.sublistView(daten))))
        .load();
  }
}
