// gruppen_hinweise_test.dart — die grauen Zeilen im Gruppenverlauf, ohne
// Netz und ohne Datenbank: was aus zwei Staenden wird, wie die Zeilen
// gespeichert, gekappt, richtiggestellt und zwischen die Nachrichten
// eingeordnet werden (lib/core/gruppen_hinweise.dart).

import 'package:bitdm/core/gruppen_hinweise.dart';
import 'package:bitdm/core/models.dart';
import 'package:flutter_test/flutter_test.dart';

const _gid = 'g-CCCCCCCCCCCCCCCCCCCCCC';
const _anna = 'bitdmanna';
const _bob = 'bitdmbob';
const _carl = 'bitdmcarl';
const _dora = 'bitdmdora';

final _t0 = DateTime.utc(2026, 12, 20, 12);

Gruppe _gruppe(List<String> mitglieder, {String name = 'Wanderung'}) =>
    Gruppe(id: _gid, name: name, admin: _anna, mitglieder: mitglieder);

Message _nachricht(String id, DateTime zeit) => Message(
    id: id, chatId: _gid, senderId: _bob, text: id, isMine: false,
    timestamp: zeit);

/// "art:wer" bzw. "umbenannt:Name" — lesbar in der Fehlermeldung.
List<String> _kurz(Iterable<GruppenHinweis> l) =>
    [for (final h in l) '${h.art.name}:${h.wer ?? h.name}'];

void main() {
  group('zwischen', () {
    test('wer fehlt, wer dazukam, der Name — in dieser Reihenfolge', () {
      final alt = _gruppe([_anna, _bob, _carl]);
      final neu = _gruppe([_anna, _bob, _dora], name: 'Wanderung 2');
      final h = GruppenHinweis.zwischen(alt, neu, _t0, nach: 'm1');
      expect(_kurz(h), ['entfernt:$_carl', 'hinzugefuegt:$_dora', 'umbenannt:Wanderung 2']);
      expect(h.every((x) => x.zeit == _t0 && x.nach == 'm1'), isTrue);
    });

    test('ohne Aenderung keine Zeile', () {
      final g = _gruppe([_anna, _bob]);
      expect(GruppenHinweis.zwischen(g, g.copyWith(version: 2), _t0), isEmpty);
    });

    test('wer selbst ging, ist "verlassen", nicht "entfernt"', () {
      final h = GruppenHinweis.zwischen(_gruppe([_anna, _bob]), _gruppe([_anna]), _t0,
          fehlt: GruppenHinweisArt.verlassen);
      expect(_kurz(h), ['verlassen:$_bob']);
    });
  });

  group('Speichern', () {
    test('alsText und listeAus geben dasselbe zurueck', () {
      final l = [
        GruppenHinweis(GruppenHinweisArt.hinzugefuegt, _t0, wer: _dora, nach: 'm1'),
        GruppenHinweis(GruppenHinweisArt.umbenannt, _t0, name: 'Grillen „draußen“'),
        GruppenHinweis(GruppenHinweisArt.nichtMehrDabei, _t0, wer: _carl),
      ];
      final zurueck = GruppenHinweis.listeAus(GruppenHinweis.alsText(l));
      expect(_kurz(zurueck), _kurz(l));
      expect(zurueck.first.nach, 'm1');
      expect(zurueck.first.zeit, _t0);
      expect(zurueck[1].nach, isNull);
    });

    test('Kaputtes faellt weg, der Rest bleibt', () {
      expect(GruppenHinweis.listeAus(null), isEmpty);
      expect(GruppenHinweis.listeAus('kein json'), isEmpty);
      expect(GruppenHinweis.listeAus('{"a":1}'), isEmpty);
      final l = GruppenHinweis.listeAus('['
          '{"a":"hinzugefuegt","z":1,"w":"x"},'
          '{"a":"gibtsnicht","z":1,"w":"x"},'
          '{"a":"entfernt","z":"1","w":"x"},'
          '{"a":"entfernt","z":1},' // ohne Person
          '{"a":"umbenannt","z":1,"w":"x"},' // ohne Namen
          '{"a":"verlassen","z":1,"w":5},'
          '7'
          ']');
      expect(_kurz(l), ['hinzugefuegt:x']);
    });
  });

  group('dazu und juengerAls', () {
    test('hoechstens maxJeGruppe, die neuesten bleiben', () {
      final viele = [
        for (var i = 0; i < GruppenHinweis.maxJeGruppe; i++)
          GruppenHinweis(GruppenHinweisArt.hinzugefuegt, _t0, wer: 'alt$i'),
      ];
      final l = GruppenHinweis.dazu(viele,
          [GruppenHinweis(GruppenHinweisArt.entfernt, _t0, wer: 'neu')],
          jetzt: _t0);
      expect(l, hasLength(GruppenHinweis.maxJeGruppe));
      expect(l.first.wer, 'alt1');
      expect(l.last.wer, 'neu');
    });

    test('mit Loeschfrist geht, was aelter ist — ohne Frist bleibt alles', () {
      final l = [
        GruppenHinweis(GruppenHinweisArt.hinzugefuegt,
            _t0.subtract(const Duration(hours: 2)), wer: _bob),
        GruppenHinweis(GruppenHinweisArt.hinzugefuegt,
            _t0.subtract(const Duration(minutes: 30)), wer: _carl),
      ];
      expect(_kurz(GruppenHinweis.juengerAls(l, const Duration(hours: 1), _t0)),
          ['hinzugefuegt:$_carl']);
      expect(GruppenHinweis.juengerAls(l, null, _t0), hasLength(2));
      expect(GruppenHinweis.juengerAls(l, Duration.zero, _t0), hasLength(2));
    });
  });

  group('alsVerlassen', () {
    final entfernt = GruppenHinweis(GruppenHinweisArt.entfernt, _t0, wer: _bob, nach: 'm1');

    test('"entfernt" wird "verlassen", Zeit und Stelle bleiben', () {
      final l = GruppenHinweis.alsVerlassen([
        GruppenHinweis(GruppenHinweisArt.hinzugefuegt, _t0, wer: _dora),
        entfernt,
        GruppenHinweis(GruppenHinweisArt.umbenannt, _t0, name: 'x'),
      ], _bob, gesendet: _t0.subtract(const Duration(seconds: 3)));
      expect(_kurz(l!), ['hinzugefuegt:$_dora', 'verlassen:$_bob', 'umbenannt:x']);
      expect(l[1].zeit, _t0);
      expect(l[1].nach, 'm1');
    });

    test('eine Zeile ueber einen zweiten Verwalter steht nicht im Weg', () {
      final l = GruppenHinweis.alsVerlassen([
        entfernt,
        GruppenHinweis(GruppenHinweisArt.zweiterVerwalter, _t0, wer: _bob),
      ], _bob);
      expect(_kurz(l!), ['verlassen:$_bob', 'zweiterVerwalter:$_bob']);
    });

    test('auch "nicht mehr dabei"', () {
      final l = GruppenHinweis.alsVerlassen(
          [GruppenHinweis(GruppenHinweisArt.nichtMehrDabei, _t0, wer: _bob)], _bob);
      expect(_kurz(l!), ['verlassen:$_bob']);
    });

    test('nichts zu tun: andere Art zuletzt, niemand, oder erst danach abgeschickt', () {
      expect(GruppenHinweis.alsVerlassen([], _bob), isNull);
      expect(
          GruppenHinweis.alsVerlassen([
            entfernt,
            GruppenHinweis(GruppenHinweisArt.hinzugefuegt, _t0, wer: _bob),
          ], _bob),
          isNull,
          reason: 'zuletzt wurde er wieder aufgenommen');
      expect(GruppenHinweis.alsVerlassen([entfernt], _carl), isNull);
      // Wer entfernt wurde und eine Stunde spaeter einen Austritt schickt,
      // ist nicht freiwillig gegangen.
      expect(
          GruppenHinweis.alsVerlassen([entfernt], _bob,
              gesendet: _t0.add(const Duration(hours: 1))),
          isNull);
      // Eine Uhr, die ein paar Minuten vorgeht, zaehlt noch.
      expect(
          GruppenHinweis.alsVerlassen([entfernt], _bob,
              gesendet: _t0.add(const Duration(minutes: 2))),
          isNotNull);
    });
  });

  group('einordnen', () {
    final m1 = _nachricht('m1', _t0);
    final m2 = _nachricht('m2', _t0.add(const Duration(minutes: 1)));
    final m3 = _nachricht('m3', _t0.add(const Duration(minutes: 2)));

    test('hinter die Nachricht, die zuletzt dastand — nicht nach der Uhr', () {
      // Doras erste Nachricht (m2) traegt eine Uhrzeit VOR der Zeile, weil
      // ihre Uhr nachgeht. Sie kam trotzdem danach an.
      final h = GruppenHinweis(GruppenHinweisArt.hinzugefuegt,
          _t0.add(const Duration(minutes: 5)), wer: _dora, nach: 'm1');
      final p = GruppenHinweis.einordnen([m1, m2, m3], [h]);
      expect(p, hasLength(4));
      expect(p[1], [h], reason: 'zwischen m1 und m2');
      expect(p[0] + p[2] + p[3], isEmpty);
    });

    test('ohne Nachricht davor steht die Zeile ganz oben', () {
      final h = GruppenHinweis(GruppenHinweisArt.umbenannt, _t0, name: 'x');
      expect(GruppenHinweis.einordnen([m1, m2], [h])[0], [h]);
      expect(GruppenHinweis.einordnen([], [h]), [
        [h]
      ]);
    });

    test('fehlt die Nachricht davor, entscheidet die Zeit', () {
      final h = GruppenHinweis(GruppenHinweisArt.entfernt,
          _t0.add(const Duration(seconds: 90)), wer: _carl, nach: 'geloescht');
      expect(GruppenHinweis.einordnen([m1, m2, m3], [h])[2], [h],
          reason: 'nach m2 (12:01), vor m3 (12:02)');
      final spaet = GruppenHinweis(GruppenHinweisArt.entfernt,
          _t0.add(const Duration(hours: 1)), wer: _carl, nach: 'geloescht');
      expect(GruppenHinweis.einordnen([m1, m2, m3], [spaet])[3], [spaet]);
    });

    test('gekappter Verlauf: was vor der ersten geladenen Nachricht war, faellt weg', () {
      final ohneAnker = GruppenHinweis(GruppenHinweisArt.umbenannt, _t0, name: 'x');
      final frueh = GruppenHinweis(GruppenHinweisArt.hinzugefuegt,
          _t0.subtract(const Duration(days: 3)), wer: _dora, nach: 'laengst-weg');
      final mitAnker = GruppenHinweis(GruppenHinweisArt.entfernt, _t0, wer: _carl, nach: 'm2');
      final p = GruppenHinweis.einordnen([m1, m2, m3], [ohneAnker, frueh, mitAnker],
          gekappt: true);
      expect(p[0], isEmpty);
      expect(p[2], [mitAnker]);
      // Ungekappt stehen beide oben.
      final q = GruppenHinweis.einordnen([m1, m2, m3], [ohneAnker, frueh]);
      expect(q[0], [ohneAnker, frueh]);
    });

    test('die Reihenfolge der Zeilen bleibt, auch wenn ein Anker frueher liegt', () {
      final a = GruppenHinweis(GruppenHinweisArt.hinzugefuegt, _t0, wer: _dora, nach: 'm2');
      // Spaeter erfahren, aber ihr Anker (m1) steht weiter oben — etwa weil
      // m2 danach erst eingespielt wurde. Sie rutscht nicht vor [a].
      final b = GruppenHinweis(GruppenHinweisArt.entfernt,
          _t0.add(const Duration(minutes: 1)), wer: _carl, nach: 'm1');
      final p = GruppenHinweis.einordnen([m1, m2, m3], [a, b]);
      expect(p[2], [a, b]);
    });
  });
}
