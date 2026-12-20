// weiterleitung_test.dart — Weiterleiten im Kern (Erstnutzer-Paket, Dezember
// 2026): was auf der Leitung steht (Payload `w`), was der Nachversand
// mitnimmt, und welche Nachricht gar nicht weiter darf
// (core/weiterleitung.dart).
//
// Gemessen wird vor allem, was NICHT hinausgeht: eine Weiterleitung traegt
// nur den Vermerk — keine Adresse, keine Kennung und keine Zeit des
// Originals.

import 'dart:convert';
import 'dart:typed_data';

import 'package:bitdm/core/messenger_core.dart';
import 'package:bitdm/core/net/payload.dart';
import 'package:bitdm/core/real_messenger_core.dart';
import 'package:bitdm/core/weiterleitung.dart';
import 'package:flutter_test/flutter_test.dart';

/// Der JSON-Teil einer Nutzlast — ohne Art-Byte, Endmarke und Auffuellung.
Map<String, Object?> _json(Payload p) {
  final b = p.toBytes();
  var ende = b.length;
  while (b[ende - 1] == 0) {
    ende--;
  }
  ende--; // 0x80
  return (jsonDecode(utf8.decode(b.sublist(1, ende))) as Map)
      .cast<String, Object?>();
}

/// Eine Nutzlast mit beliebigem Inhalt — so, wie eine fremde oder
/// veraenderte Gegenstelle sie bauen koennte.
Uint8List _roh(PayloadKind art, Map<String, Object?> j) {
  final inhalt = [art.code, ...utf8.encode(jsonEncode(j)), 0x80];
  final rest = inhalt.length % Payload.blockSize;
  return Uint8List.fromList([
    ...inhalt,
    ...List.filled(rest == 0 ? 0 : Payload.blockSize - rest, 0),
  ]);
}

final _t0 = DateTime.utc(2026, 12, 20, 12);
const _gruppe = 'g-AAAAAAAAAAAAAAAAAAAAAA';

Message _nachricht(
  String text, {
  MessageKind art = MessageKind.text,
  bool weitergeleitet = false,
  DateTime? verfaelltAm,
  int? frist,
  bool widerrufen = false,
}) =>
    Message(
      id: 'm1',
      chatId: 'anna',
      senderId: 'anna',
      text: text,
      kind: art,
      isMine: false,
      timestamp: _t0,
      weitergeleitet: weitergeleitet,
      verfaelltAm: verfaelltAm,
      fristSekunden: frist,
      widerrufen: widerrufen,
    );

AnhangEintrag _anhang({
  bool einmal = false,
  AnhangZustand zustand = AnhangZustand.da,
  String? pfad = '/anhaenge/m1_plan.pdf',
}) =>
    AnhangEintrag(
      messageId: 'm1',
      chatId: 'anna',
      senderId: 'anna',
      name: 'plan.pdf',
      groesse: 1200,
      zustand: zustand,
      pfad: pfad,
      einmal: einmal,
    );

void main() {
  group('AUF DER LEITUNG', () {
    test('EIN WEITERGELEITETER TEXT TRAEGT NUR DEN VERMERK', () {
      final p = Payload.text('neu1', 'Treffen um acht?', _t0,
          weitergeleitet: true);
      final j = _json(p);
      expect(j.keys.toSet(), {'id', 't', 'x', 'w'},
          reason: 'kein Feld fuer Absender, alte Kennung oder alte Zeit');
      expect(j['w'], 1);

      final gelesen = Payload.fromBytes(p.toBytes());
      expect(gelesen.weitergeleitet, isTrue);
      expect(gelesen.text, 'Treffen um acht?');
      expect(gelesen.antwortAuf, isNull);
    });

    test('OHNE WEITERLEITUNG STEHT KEIN w IN DER NUTZLAST', () {
      final p = Payload.text('neu2', 'Hallo', _t0);
      expect(_json(p).containsKey('w'), isFalse,
          reason: 'jede alte Nachricht saehe sonst anders aus als vorher');
      expect(Payload.fromBytes(p.toBytes()).weitergeleitet, isFalse);
    });

    test('EIN ANHANG MIT VERMERK UND FRIST', () {
      final p = Payload.anhang('a1', '{"v":1}', _t0,
          lebensdauer: const Duration(hours: 1), weitergeleitet: true);
      expect(_json(p).keys.toSet(), {'id', 't', 'x', 'l', 'w'});
      final gelesen = Payload.fromBytes(p.toBytes());
      expect(gelesen.weitergeleitet, isTrue);
      expect(gelesen.ttlSeconds, 3600);
    });

    test('DIE STEMPEL UND DIE GRUPPENHUELLE LASSEN DEN VERMERK STEHEN', () {
      final p = Payload.text('neu3', 'Hallo', _t0, weitergeleitet: true);
      expect(p.gestempelt(kenntEpoche: 3).weitergeleitet, isTrue,
          reason: 'die Stempel kommen unmittelbar vor dem Senden dazu');
      expect(Payload.inGruppe(_gruppe, p).innere.weitergeleitet, isTrue);
    });

    test('NUR GENAU 1 ZAEHLT, UND NUR AN TEXT UND ANHANG', () {
      Map<String, Object?> mit(Object? w) =>
          {'id': 'x1', 't': _t0.millisecondsSinceEpoch, 'x': 'hallo', 'w': w};
      expect(Payload.fromBytes(_roh(PayloadKind.text, mit(1))).weitergeleitet,
          isTrue);
      for (final w in [0, 2, 'ja', true, null]) {
        final p = Payload.fromBytes(_roh(PayloadKind.text, mit(w)));
        expect(p.weitergeleitet, isFalse, reason: 'w = $w');
        expect(p.text, 'hallo', reason: 'die Nachricht selbst bleibt lesbar');
      }
      expect(
          Payload.fromBytes(_roh(PayloadKind.umfrage, mit(1))).weitergeleitet,
          isFalse);
    });
  });

  group('NACHVERSAND', () {
    test('EINE WEITERLEITUNG IM AUSGANG BEHAELT IHREN VERMERK', () {
      final text = Message(
          id: 'n1',
          chatId: 'bob',
          senderId: 'ich',
          text: 'Treffen um acht?',
          isMine: true,
          timestamp: _t0,
          status: MessageStatus.sending,
          fristSekunden: 0,
          weitergeleitet: true);
      expect(RealMessengerCore.nachversand(text, null).weitergeleitet, isTrue);

      final anhang = Message(
          id: 'n2',
          chatId: 'bob',
          senderId: 'ich',
          text: 'plan.pdf',
          kind: MessageKind.anhang,
          isMine: true,
          timestamp: _t0,
          status: MessageStatus.sending,
          fristSekunden: 0,
          weitergeleitet: true);
      expect(
          RealMessengerCore.nachversand(anhang, null, rezept: '{"v":1}')
              .weitergeleitet,
          isTrue);

      final gewoehnlich = Message(
          id: 'n3',
          chatId: 'bob',
          senderId: 'ich',
          text: 'Hallo',
          isMine: true,
          timestamp: _t0,
          status: MessageStatus.sending,
          fristSekunden: 0);
      expect(RealMessengerCore.nachversand(gewoehnlich, null).weitergeleitet,
          isFalse);
    });
  });

  group('WAS NICHT WEITER DARF', () {
    test('ein gewoehnlicher Text darf weiter, auch ein schon weitergeleiteter',
        () {
      expect(weiterleitsperre(_nachricht('Hallo'), null), isNull);
      expect(weiterleitsperre(_nachricht('Hallo', weitergeleitet: true), null),
          isNull);
      expect(weiterleitsperre(_nachricht('Hallo', frist: 0), null), isNull,
          reason: '0 heisst ohne Frist');
    });

    test('GELOESCHT, UMFRAGE, ZAHLUNG: nichts, was als neue Nachricht taugt',
        () {
      expect(weiterleitsperre(_nachricht('x', widerrufen: true), null),
          Weiterleitsperre.art);
      for (final art in [
        MessageKind.umfrage,
        MessageKind.zahlung,
        MessageKind.zahlungsbeleg,
      ]) {
        expect(weiterleitsperre(_nachricht('{}', art: art), null),
            Weiterleitsperre.art,
            reason: '$art');
      }
    });

    test('EINE EINMAL-ANSICHT NIE — gleich in welchem Zustand', () {
      final m = _nachricht('foto.jpg', art: MessageKind.anhang);
      for (final z in AnhangZustand.values) {
        expect(weiterleitsperre(m, _anhang(einmal: true, zustand: z, pfad: null)),
            Weiterleitsperre.einmal,
            reason: '$z');
      }
      expect(weiterleitsperre(m, _anhang(zustand: AnhangZustand.verbraucht)),
          Weiterleitsperre.einmal);
    });

    test('EINE NACHRICHT, DIE SICH SELBST LOESCHT, NIE', () {
      final bald = _t0.add(const Duration(minutes: 5));
      expect(weiterleitsperre(_nachricht('Hallo', verfaelltAm: bald), null),
          Weiterleitsperre.frist);
      expect(weiterleitsperre(_nachricht('Hallo', frist: 3600), null),
          Weiterleitsperre.frist,
          reason: 'die Frist, mit der eine eigene verfasst wurde');
      expect(
          weiterleitsperre(
              _nachricht('plan.pdf', art: MessageKind.anhang, verfaelltAm: bald),
              _anhang()),
          Weiterleitsperre.frist);
    });

    test('EIN TEIL DER ZWOELF WOERTER NIE', () {
      expect(
          weiterleitsperre(
              _nachricht('Bitte gut aufheben:\n\n'
                  'BITDM-TEIL-2-3-1-ABCD-EFGH-IJKL-MNOP-QRST'),
              null),
          Weiterleitsperre.geheim);
      expect(
          weiterleitsperre(
              _nachricht('bitdm teil 2 3 1 abcd efgh ijkl mnop qrst'), null),
          Weiterleitsperre.geheim,
          reason: 'so locker, wie Teil.ausText ihn liest');
      expect(weiterleitsperre(_nachricht('BitDM, Teil zwei der Anleitung'), null),
          isNull,
          reason: 'ein gewoehnlicher Satz ist kein Teil');
    });

    test('EIN ANHANG NUR, WENN SEINE DATEI HIER LIEGT', () {
      final m = _nachricht('plan.pdf', art: MessageKind.anhang);
      expect(weiterleitsperre(m, _anhang()), isNull);
      for (final z in [
        AnhangZustand.angekuendigt,
        AnhangZustand.laedt,
        AnhangZustand.gescheitert,
      ]) {
        expect(weiterleitsperre(m, _anhang(zustand: z, pfad: null)),
            Weiterleitsperre.nichtGeholt,
            reason: '$z');
      }
      expect(weiterleitsperre(m, _anhang(zustand: AnhangZustand.weg, pfad: null)),
          Weiterleitsperre.nichtDa);
      expect(weiterleitsperre(m, _anhang(pfad: null)), Weiterleitsperre.nichtDa,
          reason: 'ein eigener ueber 50 MB hat keine Kopie');
      expect(weiterleitsperre(m, null), Weiterleitsperre.nichtDa);
    });
  });
}
