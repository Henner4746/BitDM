// chat_vorschau_test.dart — die Reihenfolge der Chatliste und die Zeit in
// ihren Zeilen, ohne Oberflaeche.

import 'package:bitdm/core/chat_vorschau.dart';
import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/data.dart' show textFuer;
import 'package:bitdm/oberflaeche/listenzeit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final t0 = DateTime.utc(2026, 12, 20, 12);
  DateTime um(int minuten) => t0.add(Duration(minutes: minuten));

  ChatVorschau vorschau(String chat, int minuten) => ChatVorschau(
      aktiv: um(minuten),
      nachricht: Message(
          id: 'm-$chat', chatId: chat, senderId: chat, text: 'x',
          isMine: false, timestamp: um(minuten)));

  group('ordneChats', () {
    test('DIE NEUESTE NACHRICHT STEHT OBEN, KONTAKTE UND GRUPPEN GEMISCHT', () {
      final folge = ordneChats([
        (id: 'anna', angeheftet: false, seit: um(0)),
        (id: 'g-wandern', angeheftet: false, seit: um(1)),
        (id: 'ben', angeheftet: false, seit: um(2)),
      ], {
        'anna': vorschau('anna', 30),
        'g-wandern': vorschau('g-wandern', 20),
        'ben': vorschau('ben', 10),
      });
      expect(folge, ['anna', 'g-wandern', 'ben']);
    });

    test('OHNE NACHRICHT ZAEHLT DER TAG DES HINZUFUEGENS', () {
      final folge = ordneChats([
        (id: 'alt', angeheftet: false, seit: um(0)),
        (id: 'neu', angeheftet: false, seit: um(50)),
        (id: 'mitte', angeheftet: false, seit: um(1)),
      ], {
        'mitte': vorschau('mitte', 30),
        'neu': ChatVorschau(aktiv: um(50)),
      });
      expect(folge, ['neu', 'mitte', 'alt']);
    });

    test('ANGEHEFTETE BLEIBEN OBEN, UNTER SICH NACH DER NEUESTEN NACHRICHT', () {
      final folge = ordneChats([
        (id: 'frei', angeheftet: false, seit: um(0)),
        (id: 'fest1', angeheftet: true, seit: um(0)),
        (id: 'fest2', angeheftet: true, seit: um(0)),
      ], {
        'frei': vorschau('frei', 99),
        'fest1': vorschau('fest1', 5),
        'fest2': vorschau('fest2', 6),
      });
      expect(folge, ['fest2', 'fest1', 'frei']);
    });

    test('BEI GLEICHER ZEIT BLEIBT DIE REIHENFOLGE STEHEN', () {
      final a = [for (final id in ['c', 'a', 'b']) (id: id, angeheftet: false, seit: t0)];
      expect(ordneChats(a, const {}), ['a', 'b', 'c']);
      expect(ordneChats(a.reversed, const {}), ['a', 'b', 'c']);
    });
  });

  test('EINE FALSCHE UHR DER GEGENSTELLE STEHT NICHT IN DER ZEILE', () {
    final v = ChatVorschau(
        aktiv: t0,
        nachricht: Message(
            id: 'm', chatId: 'anna', senderId: 'anna', text: 'x', isMine: false,
            timestamp: t0.add(const Duration(days: 400))));
    expect(v.zeit, t0);
  });

  group('listenZeit', () {
    // Dienstag, 22.12.2026, 09:30 Ortszeit.
    final jetzt = DateTime(2026, 12, 22, 9, 30);
    String zeit(DateTime wann, String sprache) =>
        listenZeit(wann, jetzt: jetzt, t: (k) => textFuer(sprache, k));

    test('heute, gestern, diese Woche, aelter', () {
      expect(zeit(DateTime(2026, 12, 22, 0, 5), 'de'), '00:05');
      expect(zeit(DateTime(2026, 12, 21, 23, 59), 'de'), 'Gestern');
      expect(zeit(DateTime(2026, 12, 20, 23, 59), 'de'), 'So');
      expect(zeit(DateTime(2026, 12, 16, 8), 'de'), 'Mi');
      // Genau eine Woche zurueck hiesse wieder "Di" — das waere heute.
      expect(zeit(DateTime(2026, 12, 15, 8), 'de'), '15.12.');
      expect(zeit(DateTime(2025, 3, 4, 8), 'de'), '04.03.25');
    });

    test('auf Englisch ohne Verwechslung von Tag und Monat', () {
      expect(zeit(DateTime(2026, 12, 21, 8), 'en'), 'Yesterday');
      expect(zeit(DateTime(2026, 12, 18, 8), 'en'), 'Fri');
      expect(zeit(DateTime(2026, 3, 4, 8), 'en'), '4 Mar');
      expect(zeit(DateTime(2025, 3, 4, 8), 'en'), '4 Mar 2025');
    });

    test('eine Zeit aus der Zukunft bleibt eine Uhrzeit', () {
      expect(zeit(DateTime(2026, 12, 23, 8, 1), 'de'), '08:01');
    });
  });
}
