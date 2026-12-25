// rahmen_test.dart — der versiegelte Funkrahmen (Fassung 2).
//
// Diese Datei prueft die Huelle: dass nur der Empfaenger sie oeffnet, dass sie
// nichts vom Inhalt zeigt und dass Veraendertes auffaellt. Was der Nahbereich
// damit macht (verwerfen, Nonce-Liste, Gegenprobe), steht in
// nahbereich_test.dart.

import 'dart:convert';
import 'dart:typed_data';

import 'package:bitdm/core/nah/leuchtfeuer.dart';
import 'package:bitdm/core/nah/rahmen.dart';
import 'package:cryptography/cryptography.dart' show SecretKey;
import 'package:flutter_test/flutter_test.dart';

String hex(List<int> b) => b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();

void main() {
  // Dieselben Eingaben wie leuchtfeuer_zahlen_test.dart, damit Marke und
  // Schluessel aus einer Rechnung kommen.
  final geheimnis = Uint8List.fromList(List.generate(32, (i) => i));
  final von = Uint8List.fromList(List.generate(32, (i) => 255 - i));
  final an = Uint8List.fromList(List.generate(32, (i) => 32 + i));
  const fenster = 1983641;

  Future<Uint8List> marke() => Leuchtfeuer.fuerFenster(
      geheimnis: geheimnis, senderOeffentlicher: von, fenster: fenster);

  Future<SecretKey> schluessel({Uint8List? v, Uint8List? a, int f = fenster}) =>
      Funkrahmen.schluessel(
          geheimnis: geheimnis, von: v ?? von, an: a ?? an, fenster: f);

  group('Feste Zahlen', () {
    // AUS EINER UNABHAENGIGEN RECHNUNG, nicht aus diesem Code: Python mit
    // `cryptography` 46 (HKDF-SHA256, salt leer, info wie in rahmen.dart;
    // ChaCha20Poly1305 mit AAD = Marke | 0xB2). Dieselbe Rechnung lieferte
    // auch die Marke ea46b452b761 aus leuchtfeuer_zahlen_test.dart, das
    // Modell stimmt also. Eine zweite Implementierung (etwa am PC) rechnet
    // gegen genau diese Werte.
    test('der Schluessel', () async {
      final k = await Funkrahmen.schluessel(
          geheimnis: geheimnis, von: von, an: an, fenster: fenster);
      expect(hex(await k.extractBytes()),
          '8c617fd2689308fc55226ed2162f3c01f37b2158930c15ed2e7b692e88ac9fdf');
    });

    test('die Gegenrichtung hat einen anderen', () async {
      final k = await Funkrahmen.schluessel(
          geheimnis: geheimnis, von: an, an: von, fenster: fenster);
      expect(hex(await k.extractBytes()),
          '4d71602575f834a91db2a1ba82c1c9688ef2bafdc56f191900a86bd461cec41c');
    });

    test('der ganze Rahmen', () async {
      final r = await Funkrahmen.versiegle(
        schluessel: await schluessel(),
        marke: await marke(),
        typ: 2,
        inhalt: Uint8List.fromList(utf8.encode('{"x":1}')),
        nonce: List.generate(12, (i) => 0xA0 + i),
      );
      expect(
          hex(r),
          'ea46b452b761b2a0a1a2a3a4a5a6a7a8a9aaab'
          'c377751226b7e2a2b4f02f28641854b3e353308dc6e547e7',
          reason: 'das Verfahren hat sich geaendert — beide Seiten muessen '
              'gleichzeitig aktualisiert werden, sonst versteht sich niemand '
              'mehr');
    });
  });

  group('Hin und zurueck', () {
    test('was versiegelt wurde, laesst sich mit demselben Schluessel oeffnen',
        () async {
      final k = await schluessel();
      final inhalt = Uint8List.fromList(List.generate(300, (i) => i & 0xFF));
      final r = await Funkrahmen.versiegle(
          schluessel: k, marke: await marke(), typ: 0, inhalt: inhalt);
      final o = await Funkrahmen.oeffne(schluessel: k, rahmen: r);
      expect(o, isNotNull);
      expect(o!.typ, 0);
      expect(o.inhalt, inhalt);
      expect(o.nonce, hasLength(Funkrahmen.nonceLaenge));
      expect(r.length, inhalt.length + Funkrahmen.aufschlag);
    });

    test('jeder Rahmen hat eine eigene Nonce', () async {
      // Eine Nonce zweimal unter demselben Schluessel bricht
      // ChaCha20-Poly1305: aus zwei Chiffraten liesse sich die Summe der
      // Klartexte lesen. Und die Liste gegen das Wiedereinspielen haengt
      // ebenfalls an der Nonce.
      final k = await schluessel();
      final nonces = <String>{};
      for (var i = 0; i < 50; i++) {
        final r = await Funkrahmen.versiegle(
            schluessel: k, marke: await marke(), typ: 1, inhalt: Uint8List(0));
        nonces.add(hex((await Funkrahmen.oeffne(schluessel: k, rahmen: r))!.nonce));
      }
      expect(nonces, hasLength(50));
    });

    test('ein leerer Inhalt geht auch (die Buendel-Anfrage)', () async {
      final k = await schluessel();
      final r = await Funkrahmen.versiegle(
          schluessel: k, marke: await marke(), typ: 1, inhalt: Uint8List(0));
      expect(r.length, Funkrahmen.mindestLaenge);
      final o = await Funkrahmen.oeffne(schluessel: k, rahmen: r);
      expect(o!.typ, 1);
      expect(o.inhalt, isEmpty);
    });
  });

  group('Was in der Luft zu sehen ist', () {
    test('nur die Marke, nichts vom Inhalt', () async {
      // Der schwerste Fall: ein Inhalt mit Adresse und Schluessel. Kein Stueck
      // davon darf im Rahmen stehen, weder als Text noch als rohe Bytes.
      final adresse = 'bitdm-adresse-die-niemand-sehen-soll';
      final schl = Uint8List.fromList(List.generate(32, (i) => 0x40 + i));
      final karte = utf8.encode(jsonEncode({
        'user_id': adresse,
        'identity_key': base64.encode(schl),
      }));
      final r = await Funkrahmen.versiegle(
          schluessel: await schluessel(),
          marke: await marke(),
          typ: 2,
          inhalt: Uint8List.fromList([...karte, ...schl]));
      final luft = latin1.decode(r);
      expect(luft.contains('user_id'), isFalse);
      expect(luft.contains(adresse), isFalse);
      expect(luft.contains(base64.encode(schl)), isFalse);
      expect(hex(r).contains(hex(schl)), isFalse,
          reason: 'auch roh nicht');
      expect(r.sublist(0, leuchtfeuerLaenge), await marke(),
          reason: 'die Marke bleibt offen, sonst wuesste der Empfaenger nicht, '
              'mit welchem Schluessel er pruefen soll');
    });

    test('auch der Typ ist nicht zu sehen', () async {
      // Buendel oder Nachricht, an der Stelle nach der Marke steht immer
      // dasselbe Byte: die Kennung der Fassung.
      final k = await schluessel();
      for (final typ in [0, 1, 2, 3, 4]) {
        final r = await Funkrahmen.versiegle(
            schluessel: k, marke: await marke(), typ: typ, inhalt: Uint8List(4));
        expect(r[leuchtfeuerLaenge], Funkrahmen.kennung);
      }
    });

    test('DIE KENNUNG IST KEIN ALTER TYP — eine App bis 2.3.1 legt den Rahmen '
        'still weg', () {
      // 2.3.1 liest das Byte nach der Marke als Typ: 0 Umschlag, 1 und 2 das
      // Buendel. Alles andere geht dort als unbekannte Sonderpost in den
      // `default`-Zweig und wird nicht angefasst. Waere die Kennung 0, liefe
      // der Rahmen dort in die Signal-Entschluesselung.
      expect(Funkrahmen.kennung, isNot(anyOf(0, 1, 2)));
    });
  });

  group('Was nicht echt ist, laesst sich nicht oeffnen', () {
    late Uint8List echt;
    late SecretKey k;

    setUp(() async {
      k = await schluessel();
      echt = await Funkrahmen.versiegle(
          schluessel: k,
          marke: await marke(),
          typ: 0,
          inhalt: Uint8List.fromList(List.generate(40, (i) => i)));
    });

    test('JEDES veraenderte Byte faellt auf — Marke, Kennung, Nonce, '
        'Chiffrat, Tag', () async {
      for (var i = 0; i < echt.length; i++) {
        final kaputt = Uint8List.fromList(echt)..[i] ^= 0x01;
        expect(await Funkrahmen.oeffne(schluessel: k, rahmen: kaputt), isNull,
            reason: 'Byte $i veraendert und trotzdem geoeffnet');
      }
    });

    test('abgeschnitten oder verlaengert', () async {
      expect(
          await Funkrahmen.oeffne(
              schluessel: k, rahmen: echt.sublist(0, echt.length - 1)),
          isNull);
      expect(
          await Funkrahmen.oeffne(
              schluessel: k, rahmen: Uint8List.fromList([...echt, 0])),
          isNull);
      expect(
          await Funkrahmen.oeffne(
              schluessel: k, rahmen: echt.sublist(0, Funkrahmen.kopfLaenge)),
          isNull);
    });

    test('DIE ANDERE RICHTUNG: was A an V schickt, ist kein Rahmen von V an A',
        () async {
      final andersrum = await schluessel(v: an, a: von);
      expect(await Funkrahmen.oeffne(schluessel: andersrum, rahmen: echt),
          isNull);
    });

    test('EIN ANDERES FENSTER: ein Rahmen gilt nicht laenger als seine Marke',
        () async {
      for (final f in [fenster - 1, fenster + 1, fenster + 96]) {
        expect(
            await Funkrahmen.oeffne(
                schluessel: await schluessel(f: f), rahmen: echt),
            isNull,
            reason: 'Fenster $f');
      }
    });

    test('ein anderer Kontakt hat einen anderen Schluessel', () async {
      final fremd = await Funkrahmen.schluessel(
          geheimnis: Uint8List.fromList(List.generate(32, (i) => 99 - i)),
          von: von,
          an: an,
          fenster: fenster);
      expect(await Funkrahmen.oeffne(schluessel: fremd, rahmen: echt), isNull);
    });

    test('EIN RAHMEN DER ERSTEN FASSUNG (Marke, Typ, Inhalt) ist keiner',
        () async {
      final alt = Uint8List.fromList([...await marke(), 1]);
      expect(Funkrahmen.marke(alt), isNull);
      expect(await Funkrahmen.oeffne(schluessel: k, rahmen: alt), isNull);
      final altLang = Uint8List.fromList([...await marke(), 0, ...Uint8List(60)]);
      expect(Funkrahmen.marke(altLang), isNull);
      expect(await Funkrahmen.oeffne(schluessel: k, rahmen: altLang), isNull);
    });

    test('eine gestohlene Marke vor einem eigenen Rahmen hilft nicht', () async {
      // Die Marke ist oeffentlich. Wer sie vor einen Rahmen setzt, den er mit
      // einem selbst ausgedachten Schluessel versiegelt hat, kommt damit
      // durch die Formpruefung, aber nicht durch das Tag.
      final geraten = await Funkrahmen.schluessel(
          geheimnis: Uint8List(32), von: von, an: an, fenster: fenster);
      final falsch = await Funkrahmen.versiegle(
          schluessel: geraten, marke: await marke(), typ: 1, inhalt: Uint8List(0));
      expect(Funkrahmen.marke(falsch), isNotNull);
      expect(await Funkrahmen.oeffne(schluessel: k, rahmen: falsch), isNull);
    });
  });

  test('ein Fenster ueber 2^31 rechnet richtig', () async {
    // Big-Endian ueber acht Byte wie beim Leuchtfeuer. Kein Fenster kommt dort
    // in diesem Jahrhundert an, aber die Schreibweise ist dieselbe.
    final a = await Funkrahmen.schluessel(
        geheimnis: geheimnis, von: von, an: an, fenster: 0x80000001);
    final b = await Funkrahmen.schluessel(
        geheimnis: geheimnis, von: von, an: an, fenster: 1);
    expect(hex(await a.extractBytes()), isNot(hex(await b.extractBytes())));
  });
}
