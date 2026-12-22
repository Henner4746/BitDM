// formatierung_test.dart — *fett*, _kursiv_, ~durch~, `fest`, ||Spoiler||.
//
// Die Haelfte der Faelle prueft, was NICHT formatiert werden darf: eine
// Rechnung, ein Dateiname, ein einzelnes Sternchen. Ein Formatierer, der zu
// gierig ist, verstuemmelt gewoehnliche Saetze — das faellt mehr auf als
// eine fehlende Auszeichnung.

import 'package:bitdm/formatierung.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

List<String> z(String s) =>
    Formatierung.zerlege(s).map((a) => a.toString()).toList();

void main() {
  group('was formatiert wird', () {
    test('die fuenf Arten', () {
      expect(z('*fett*'), ['fett|fett']);
      expect(z('_kursiv_'), ['kursiv|kursiv']);
      expect(z('~weg~'), ['weg|durch']);
      expect(z('`code`'), ['code|fest']);
      expect(z('||geheim||'), ['geheim|spoiler']);
    });

    test('mitten im Satz, mit Satzzeichen danach', () {
      expect(z('Das ist *wichtig*, oder?'),
          ['Das ist ', 'wichtig|fett', ', oder?']);
    });

    test('verschachtelt', () {
      expect(z('*fett _und kursiv_*'), ['fett |fett', 'und kursiv|fett|kursiv']);
    });

    test('in festem Text wird nichts weiter ausgewertet', () {
      expect(z('`a*b*c`'), ['a*b*c|fest']);
    });
  });

  group('was NICHT formatiert wird', () {
    test('eine Rechnung', () => expect(z('2*3*4'), ['2*3*4']));
    test('ein Dateiname', () => expect(z('datei_name_neu.txt'), ['datei_name_neu.txt']));
    test('ein einzelnes Zeichen', () => expect(z('5 * 3'), ['5 * 3']));
    test('leer dazwischen', () => expect(z('**'), ['**']));
    test('Leerzeichen am Rand', () => expect(z('* nicht *'), ['* nicht *']));
    test('ungeschlossen', () => expect(z('*offen'), ['*offen']));
    test('das Schulterzucken behaelt seine Arme',
        () => expect(z(r'egal ¯\_(ツ)_/¯'), [r'egal ¯\_(ツ)_/¯']));
  });

  group('Adressen', () {
    test('ihre Zeichen sind keine Formatierung', () {
      expect(z('siehe https://a.example/_neu_/*x* jetzt'),
          ['siehe ', 'https://a.example/_neu_/*x|link', '* jetzt']);
    });

    test('formatiert drumherum', () {
      expect(z('*https://a.example*'), ['https://a.example|fett|link']);
      expect(z('_https://a.example/b_'), ['https://a.example/b|kursiv|link']);
      expect(z('`https://a.example`'), ['https://a.example|fest|link']);
      expect(z('||geheim https://a.example||'),
          ['geheim |spoiler', 'https://a.example|spoiler|link']);
    });

    test('mehrere in der richtigen Reihenfolge', () {
      expect(z('https://a.example *und* https://b.example.'), [
        'https://a.example|link', ' ', 'und|fett', ' ', 'https://b.example|link', '.',
      ]);
    });

    test('in der einzeiligen Fassung stehen sie da, unter dem Spoiler nicht', () {
      expect(Formatierung.schlicht('*Neu:* https://a.example/_x_'),
          'Neu: https://a.example/_x_');
      expect(Formatierung.schlicht('||https://a.example||'), '▒▒▒');
    });
  });

  testWidgets('EINE ADRESSE IST ANTIPPBAR, UNTER DEM SPOILER ERST NACH DEM AUFDECKEN',
      (tester) async {
    final getippt = <String>[];
    Future<void> zeige(String s) => tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: FormatierterText(s,
                key: ValueKey(s),
                stil: const TextStyle(color: Colors.white),
                festStil: const TextStyle(),
                verdeckt: const Color(0xFF123456),
                linkFarbe: const Color(0xFF00FF00),
                onLink: getippt.add),
          ),
        ));
    await zeige('siehe https://a.example/x bitte');
    await tester.tapOnText(find.textRange.ofSubstring('siehe'));
    expect(getippt, isEmpty);
    await tester.tapOnText(find.textRange.ofSubstring('https://a.example/x'));
    expect(getippt, ['https://a.example/x']);

    getippt.clear();
    await zeige('||https://b.example||');
    await tester.tapOnText(find.textRange.ofSubstring('https://b.example'));
    await tester.pump();
    expect(getippt, isEmpty, reason: 'der erste Tipp deckt nur auf');
    await tester.tapOnText(find.textRange.ofSubstring('https://b.example'));
    expect(getippt, ['https://b.example']);
  });

  test('tausend Schichten laufen nicht ueber', () {
    final s = '${'*_~' * 1000}x${'~_*' * 1000}';
    expect(() => Formatierung.zerlege(s), returnsNormally);
  });

  testWidgets('ein Spoiler ist verdeckt, bis man ihn antippt', (tester) async {
    const verdeckt = Color(0xFF123456);
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: FormatierterText('Der Moerder ist ||der Gaertner||',
            stil: TextStyle(color: Colors.white),
            festStil: TextStyle(),
            verdeckt: verdeckt),
      ),
    ));
    TextSpan spoiler() {
      final rich = tester.widget<Text>(find.byType(Text)).textSpan! as TextSpan;
      return rich.children!.cast<TextSpan>().firstWhere((s) => s.text == 'der Gaertner');
    }

    expect(spoiler().style!.color, verdeckt, reason: 'der Spoiler ist lesbar');
    expect(tester.getSemantics(find.byType(Text)).label, isNot(contains('Gaertner')),
        reason: 'die Vorleseschrift verraet den Spoiler');
    await tester.tap(find.byType(Text));
    await tester.pump();
    expect(spoiler().style!.color, isNot(verdeckt));
    expect(tester.getSemantics(find.byType(Text)).label, contains('Gaertner'));
  });

  group('schlicht — fuer Vorschau, Zitat und angeheftete Leiste', () {
    test('ohne Auszeichnungszeichen', () {
      expect(Formatierung.schlicht('Das ist *wichtig* und _neu_'), 'Das ist wichtig und neu');
    });
    test('der Spoiler bleibt verdeckt', () {
      expect(Formatierung.schlicht('Der Moerder ist ||der Gaertner||'), 'Der Moerder ist ▒▒▒');
    });
    test('ein Spoiler mit Auszeichnung darin ist EINE Luecke', () {
      expect(Formatierung.schlicht('||a *b* c||!'), '▒▒▒!');
    });
    test('gewoehnlicher Text bleibt, wie er ist', () {
      expect(Formatierung.schlicht('2*3*4 und datei_name_neu'), '2*3*4 und datei_name_neu');
    });
  });
}
