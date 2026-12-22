// woerter_probe_test.dart — die Kontrolle nach den zwoelf Woertern, ohne
// Oberflaeche (lib/core/woerter_probe.dart).
//
// Geprueft wird, was die Oberflaeche voraussetzt: drei verschiedene Stellen,
// aufsteigend; je vier verschiedene Woerter zur Wahl mit genau einem
// richtigen; "stimmt" nur, wenn ALLES stimmt; und nach `vergiss` nichts mehr.

import 'dart:math';

import 'package:bitdm/core/crypto/bip39.dart';
import 'package:bitdm/core/crypto/wordlist_english.dart';
import 'package:bitdm/core/woerter_probe.dart';
import 'package:flutter_test/flutter_test.dart';

/// Zwoelf verschiedene Woerter, wie fast jede echte Phrase.
const _phrase = [
  'legal', 'winner', 'thank', 'year', 'wave', 'sausage',
  'worth', 'useful', 'legal', 'winner', 'thank', 'yellow',
];

/// Die Phrase des Entwurfskerns: elfmal dasselbe Wort.
const _abandon = [
  'abandon', 'abandon', 'abandon', 'abandon', 'abandon', 'abandon',
  'abandon', 'abandon', 'abandon', 'abandon', 'abandon', 'about',
];

void main() {
  test('DIE FALSCHEN NUMMERN, wie sie auf dem Bildschirm stehen', () {
    final p = WoerterProbe.neu(_phrase, zufall: Random(7));
    expect(p.falscheNummern, [for (final s in p.stellen) s + 1],
        reason: 'eine fehlende Antwort zaehlt als falsch');
    for (var k = 0; k < p.stellen.length; k++) {
      p.waehle(k, _phrase[p.stellen[k]]);
    }
    expect(p.falscheNummern, isEmpty);
    p.waehle(1, p.auswahl[1].firstWhere((w) => w != _phrase[p.stellen[1]]));
    expect(p.falscheNummern, [p.stellen[1] + 1]);
    p.vergiss();
    expect(p.falscheNummern, isEmpty);
  });

  test('DREI VERSCHIEDENE STELLEN, AUFSTEIGEND, IM BEREICH', () {
    for (var saat = 0; saat < 200; saat++) {
      final p = WoerterProbe.neu(_phrase, zufall: Random(saat));
      expect(p.stellen, hasLength(3));
      expect(p.stellen.toSet(), hasLength(3), reason: 'eine Stelle doppelt');
      expect(p.stellen, orderedEquals([...p.stellen]..sort()));
      expect(p.stellen.every((s) => s >= 0 && s < 12), isTrue);
    }
  });

  test('DIE STELLEN SIND ZUFAELLIG, nicht immer dieselben', () {
    final gesehen = <String>{
      for (var saat = 0; saat < 50; saat++)
        WoerterProbe.neu(_phrase, zufall: Random(saat)).stellen.join(','),
    };
    expect(gesehen.length, greaterThan(10));
  });

  test('JE VIER VERSCHIEDENE WOERTER, GENAU EINES RICHTIG, alle aus der '
      'BIP39-Liste', () {
    for (final phrase in [_phrase, _abandon, Bip39.generate()]) {
      for (var saat = 0; saat < 100; saat++) {
        final p = WoerterProbe.neu(phrase, zufall: Random(saat));
        for (var k = 0; k < p.stellen.length; k++) {
          final wahl = p.auswahl[k];
          final richtig = phrase[p.stellen[k]];
          expect(wahl, hasLength(4));
          expect(wahl.toSet(), hasLength(4), reason: 'ein Wort doppelt: $wahl');
          expect(wahl.where((w) => w == richtig), hasLength(1));
          expect(wahl.every(bip39EnglishWordlist.contains), isTrue);
        }
      }
    }
  });

  test('DIE ANDEREN WOERTER KOMMEN ZUERST AUS DER PHRASE — so prueft die '
      'Frage die Reihenfolge', () {
    final p = WoerterProbe.neu(_phrase, zufall: Random(7));
    for (var k = 0; k < p.stellen.length; k++) {
      final richtig = _phrase[p.stellen[k]];
      for (final w in p.auswahl[k]) {
        expect(_phrase.contains(w), isTrue,
            reason: '"$w" stand nicht auf dem Bildschirm, obwohl die Phrase '
                'genug andere Woerter hat (richtig: $richtig)');
      }
    }
  });

  test('STIMMT NUR, WENN ALLES STIMMT', () {
    final p = WoerterProbe.neu(_phrase, zufall: Random(3));
    expect(p.vollstaendig, isFalse);
    expect(p.stimmt, isFalse, reason: 'ohne Antwort stimmt nichts');

    // Zwei richtig, eine falsch.
    for (var k = 0; k < 2; k++) {
      p.waehle(k, _phrase[p.stellen[k]]);
    }
    expect(p.vollstaendig, isFalse);
    final falsch =
        p.auswahl[2].firstWhere((w) => w != _phrase[p.stellen[2]]);
    p.waehle(2, falsch);
    expect(p.vollstaendig, isTrue);
    expect(p.stimmt, isFalse);

    // Umentschieden: jetzt alles richtig.
    p.waehle(2, _phrase[p.stellen[2]]);
    expect(p.gewaehlt(2), _phrase[p.stellen[2]]);
    expect(p.stimmt, isTrue);
  });

  test('EIN WORT, DAS NICHT ZUR WAHL STEHT, WIRD NICHT ANGENOMMEN', () {
    final p = WoerterProbe.neu(_abandon, zufall: Random(1));
    // Ein echtes BIP39-Wort, das hier nur nicht zur Wahl steht.
    final fremd = bip39EnglishWordlist
        .firstWhere((w) => !p.auswahl[0].contains(w));
    p.waehle(0, fremd);
    expect(p.gewaehlt(0), isNull);
  });

  test('DOPPELTE WOERTER: jede Stelle mit demselben Wort zaehlt richtig', () {
    // Elfmal "abandon": wer an Stelle 3 "abandon" waehlt, hat recht — auch
    // wenn dasselbe Wort an zehn anderen Stellen steht.
    final p = WoerterProbe.neu(_abandon, zufall: Random(5));
    for (var k = 0; k < p.stellen.length; k++) {
      p.waehle(k, _abandon[p.stellen[k]]);
    }
    expect(p.stimmt, isTrue);
  });

  test('NACH vergiss() STIMMT NICHTS MEHR', () {
    final p = WoerterProbe.neu(_phrase, zufall: Random(9));
    for (var k = 0; k < p.stellen.length; k++) {
      p.waehle(k, _phrase[p.stellen[k]]);
    }
    expect(p.stimmt, isTrue);
    p.vergiss();
    expect(p.stimmt, isFalse);
    expect(p.vollstaendig, isFalse);
  });

  test('WENIGER WOERTER ALS FRAGEN: jede Stelle einmal; keine Woerter: Fehler',
      () {
    final p = WoerterProbe.neu(['legal', 'winner'], zufall: Random(2));
    expect(p.stellen, [0, 1]);
    expect(() => WoerterProbe.neu(const []), throwsArgumentError);
  });
}
