// zustellhinweis_test.dart — an welchen eigenen Nachrichten steht, dass ihre
// Bestaetigung fehlt (lib/oberflaeche/zustellhinweis.dart).
//
// ANLASS (T07, 22.12.2026): B hatte A entfernt, A schrieb weiter, und nichts
// an As Bildschirm verriet, dass das niemand mehr bekommt.

import 'package:bitdm/core/models.dart';
import 'package:bitdm/oberflaeche/zustellhinweis.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final jetzt = DateTime.utc(2026, 12, 22, 12);

  Message m(String id, MessageStatus status, Duration alter,
          {bool meine = true, bool widerrufen = false}) =>
      Message(
        id: id,
        chatId: 'b',
        senderId: meine ? 'a' : 'b',
        text: id,
        isMine: meine,
        timestamp: jetzt.subtract(alter),
        status: status,
        widerrufen: widerrufen,
      );

  const einTag = Duration(hours: 25);

  test('frisch gesendet: kein Hinweis, auch nicht ueber Nacht', () {
    expect(
        zustellhinweise([
          m('1', MessageStatus.sent, const Duration(minutes: 1)),
          m('2', MessageStatus.sent, const Duration(hours: 23)),
        ], jetzt),
        isEmpty);
  });

  test('EIN HAKEN NACH EINEM TAG: noch nicht bestaetigt', () {
    expect(zustellhinweise([m('1', MessageStatus.sent, einTag)], jetzt),
        {'1': Zustellhinweis.nochNicht});
  });

  test('EINE SPAETERE KAM AN: bei der alten fehlt die Bestaetigung', () {
    // Der Fall aus T07: waehrend "entfernt" geschrieben, danach wieder
    // Kontakt, und die naechste Nachricht kommt an.
    for (final spaeter in [MessageStatus.delivered, MessageStatus.read]) {
      expect(
          zustellhinweise([
            m('weg', MessageStatus.sent, einTag),
            m('da', spaeter, const Duration(hours: 1)),
          ], jetzt),
          {'weg': Zustellhinweis.uebersprungen});
    }
  });

  test('eine FRUEHERE, die ankam, sagt nichts ueber die spaetere', () {
    expect(
        zustellhinweise([
          m('da', MessageStatus.read, const Duration(days: 2)),
          m('unterwegs', MessageStatus.sent, einTag),
        ], jetzt),
        {'unterwegs': Zustellhinweis.nochNicht});
  });

  test('nach der Frist des Relays stimmt "vielleicht noch" nicht mehr', () {
    expect(
        zustellhinweise(
            [m('1', MessageStatus.sent, const Duration(days: 15))], jetzt),
        isEmpty);
  });

  test('mehrere hintereinander: der Satz steht nur unter der letzten', () {
    expect(
        zustellhinweise([
          m('1', MessageStatus.sent, const Duration(days: 3)),
          m('2', MessageStatus.sent, const Duration(days: 2)),
          m('3', MessageStatus.sent, einTag),
          m('4', MessageStatus.sent, const Duration(minutes: 5)),
        ], jetzt),
        {'3': Zustellhinweis.nochNicht});
  });

  test('fremde, widerrufene, wartende und gescheiterte bleiben ohne', () {
    expect(
        zustellhinweise([
          m('fremd', MessageStatus.sent, einTag, meine: false),
          m('weg', MessageStatus.sent, einTag, widerrufen: true),
          m('uhr', MessageStatus.sending, einTag),
          m('rot', MessageStatus.failed, einTag),
        ], jetzt),
        isEmpty);
  });
}
