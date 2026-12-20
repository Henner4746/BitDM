// meldung_test.dart — der Aufbau des Meldetextes (Paket "melden").
//
// Was hier zaehlt: ohne Auswahl steht in der Meldung NUR die ID und der
// Grund; mit Auswahl genau die ausgewaehlten Nachrichten, keine andere. Und
// der Mail-Link traegt den Text unveraendert, ohne '+' statt Leerzeichen.

import 'package:bitdm/core/meldung.dart';
import 'package:bitdm/data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const roh = 'bitdmdemoalice7qp2m9x4tvb8hrsj3nc5wdy6zfmq2lx';
  const formatiert =
      'BITD-MDEM-OALI-CE7Q-P2M9-X4TV-B8HR-SJ3N-C5WD-Y6ZF-MQ2L-X';
  String de(String k) => textFuer('de', k, telefon: true);
  String en(String k) => textFuer('en', k, telefon: true);

  test('OHNE NACHRICHTEN: nur Betreff, ID und Grund', () {
    final text = meldeText(t: de, id: roh, grund: MeldeGrund.belaestigung);
    expect(text.split('\n'), [
      'BitDM-Meldung',
      'Gemeldete ID: $formatiert',
      'Grund: Belästigung',
    ]);
  });

  test('die ID steht in der Schreibweise der App, egal wie sie hereinkommt', () {
    final a = meldeText(t: de, id: roh, grund: MeldeGrund.betrug);
    final b = meldeText(t: de, id: formatiert, grund: MeldeGrund.betrug);
    expect(a, b);
  });

  test('MIT AUSWAHL: genau die ausgewaehlten, in der gegebenen Reihenfolge', () {
    final auswahl = [
      MeldeNachricht(
          zeit: DateTime.utc(2026, 12, 20, 9, 5),
          vonMir: false,
          text: 'Schick mir 50 Euro'),
      MeldeNachricht(
          zeit: DateTime.utc(2026, 12, 20, 9, 7), vonMir: true, text: 'Nein.'),
    ];
    final text =
        meldeText(t: de, id: roh, grund: MeldeGrund.betrug, nachrichten: auswahl);
    expect(text.split('\n'), [
      'BitDM-Meldung',
      'Gemeldete ID: $formatiert',
      'Grund: Betrug oder Spam',
      '',
      'Ausgewählte Nachrichten:',
      '[2026-12-20 09:05 UTC] Gemeldet: Schick mir 50 Euro',
      '[2026-12-20 09:07 UTC] Ich: Nein.',
    ]);
  });

  test('eine mehrzeilige Nachricht bleibt EINE Nachricht (eingerueckt)', () {
    final text = meldeText(t: en, id: roh, grund: MeldeGrund.sonstiges, nachrichten: [
      MeldeNachricht(
          zeit: DateTime.utc(2026, 1, 2, 3, 4),
          vonMir: false,
          text: 'erste Zeile\r\nzweite Zeile'),
    ]);
    expect(text.split('\n').sublist(3), [
      '',
      'Selected messages:',
      '[2026-01-02 03:04 UTC] Reported: erste Zeile',
      '    zweite Zeile',
    ]);
  });

  test('die Zeit steht in UTC, auch wenn sie lokal hereinkommt', () {
    final lokal = DateTime.utc(2026, 12, 20, 23, 59).toLocal();
    final text = meldeText(t: en, id: roh, grund: MeldeGrund.illegal, nachrichten: [
      MeldeNachricht(zeit: lokal, vonMir: true, text: 'x'),
    ]);
    expect(text, contains('[2026-12-20 23:59 UTC] Me: x'));
  });

  test('jeder Grund hat in beiden Sprachen einen Namen', () {
    for (final g in MeldeGrund.values) {
      for (final t in [de, en]) {
        expect(t(g.textSchluessel), isNot(g.textSchluessel), reason: g.name);
      }
    }
  });

  test('MAIL-LINK: an kontakt@bitdm.net, Betreff fest, Text unveraendert', () {
    final text = meldeText(t: de, id: roh, grund: MeldeGrund.belaestigung);
    final link = meldeMailLink(text);
    expect(link.scheme, 'mailto');
    expect(link.path, 'kontakt@bitdm.net');
    expect(link.queryParameters['subject'], 'BitDM-Meldung');
    // RFC 6068: Zeilenumbrueche als CRLF.
    expect(link.queryParameters['body'], text.replaceAll('\n', '\r\n'));
    // Leerzeichen als %20 — ein '+' zeigen viele Mailprogramme als '+' an.
    expect(link.toString(), isNot(contains('+')));
    expect(link.toString(), contains('%20'));
    expect(meldeLinkPasst(link), isTrue);
  });

  test('ein zu langer Text passt nicht in den Link', () {
    final lang = meldeText(t: de, id: roh, grund: MeldeGrund.sonstiges, nachrichten: [
      for (var i = 0; i < 40; i++)
        MeldeNachricht(
            zeit: DateTime.utc(2026), vonMir: false, text: 'Nachricht Nummer $i'),
    ]);
    expect(meldeLinkPasst(meldeMailLink(lang)), isFalse);
  });
}
