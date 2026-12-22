// esplora_takt.dart — hoechstens wenige Anfragen zugleich, und Ruhe, wenn der
// Server bremst.
//
// WARUM: die Suche nach benutzten Adressen stellt rund 40 Fragen. Bis 2.2.0
// gingen sie in Zehnerpacken hinaus, der voreingestellte Server antwortete
// mit 429 ("Too Many Requests"), und das Guthaben blieb leer (Nachttest vom
// 22.12.2026, t03 Fund 2).
//
// EIN ANDERER SERVER WIRD NIE VON SELBST GEFRAGT: auch er saehe die Adressen
// und die IP. Das entscheidet der Nutzer.

import 'dart:async';
import 'dart:collection';

import 'esplora.dart';

class EsploraTakt {
  EsploraTakt({
    this.hoechstens = 2,
    this.pausen = const [
      Duration(seconds: 2),
      Duration(seconds: 5),
      Duration(seconds: 10),
      Duration(seconds: 20),
    ],
    Future<void> Function(Duration)? warte,
  }) : _warte = warte ?? Future<void>.delayed;

  /// So viele Anfragen laufen zugleich.
  final int hoechstens;

  /// Wie lange nach der ersten, zweiten … Abweisung Ruhe ist. Danach gilt die
  /// Abweisung.
  final List<Duration> pausen;
  final Future<void> Function(Duration) _warte;

  int _laufend = 0;
  final _schlange = Queue<Completer<void>>();

  /// Laeuft gerade eine Pause? Sie gilt fuer ALLE: wer danebensteht und
  /// weiterfragt, verlaengert die Sperre nur.
  Future<void>? _pause;
  int _stufe = 0;

  /// Zaehlt, wie oft aufgegeben wurde. Wer davor schon anstand, gibt mit auf —
  /// sonst liefe jede der 40 Fragen einzeln in dieselbe Wand.
  int _aufgegeben = 0;
  Object _warum = const EsploraUnerreichbar('');

  /// Fuehrt [frage] aus, sobald ein Platz frei ist. Bei 429 mit wachsender
  /// Pause noch einmal. [vorrang]: vor allen, die schon warten.
  Future<T> nimm<T>(Future<T> Function() frage, {bool vorrang = false}) async {
    final seit = _aufgegeben;
    while (true) {
      await _platz(vorrang);
      try {
        if (_aufgegeben != seit) throw _warum;
        final r = await frage();
        _stufe = 0;
        return r;
      } on WalletOhneNetz {
        rethrow;
      } on EsploraFehler catch (e) {
        if (e is EsploraUnerreichbar) _gibAuf(seit, e);
        if (e.status != 429 || _aufgegeben != seit) rethrow;
        // Nur die erste Abweisung einer Runde zaehlt; die anderen, die
        // zugleich unterwegs waren, warten dieselbe Pause ab.
        if (_pause == null) {
          final laut = e.warten ?? Duration.zero;
          if (_stufe >= pausen.length || laut > pausen.last) {
            _stufe = 0;
            _gibAuf(seit, e);
            rethrow;
          }
          final eigen = pausen[_stufe++];
          _haltAn(laut > eigen ? laut : eigen);
        }
      } on Object {
        // Keine Antwort in der Frist: den Wartenden ginge es genauso. Sie
        // haben noch nichts abgeschickt, und genau das bekommen sie gesagt.
        _gibAuf(seit, const EsploraUnerreichbar('nicht mehr versucht'));
        rethrow;
      } finally {
        _frei();
      }
    }
  }

  void _gibAuf(int seit, Object warum) {
    if (_aufgegeben != seit) return;
    _aufgegeben++;
    _warum = warum;
  }

  void _haltAn(Duration d) {
    late final Future<void> diese;
    diese = _warte(d).whenComplete(() {
      if (identical(_pause, diese)) _pause = null;
    });
    _pause = diese;
  }

  Future<void> _platz(bool vorrang) async {
    while (true) {
      final p = _pause;
      if (p != null) {
        await p;
        continue;
      }
      if (_laufend < hoechstens) {
        _laufend++;
        return;
      }
      final c = Completer<void>();
      vorrang ? _schlange.addFirst(c) : _schlange.addLast(c);
      await c.future;
    }
  }

  void _frei() {
    _laufend--;
    if (_schlange.isNotEmpty) _schlange.removeFirst().complete();
  }
}
