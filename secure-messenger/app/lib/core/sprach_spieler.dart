// sprach_spieler.dart — eine Sprachnachricht anhoeren: anhalten, weiter,
// Stand, Tempo.
//
// Seit 22.12.2026. Vorher gab es nur "spiele": einmal angetippt, lief der Ton
// bis zum Ende, ohne Anzeige und ohne einen Weg, ihn anzuhalten.
//
// EINER FUER DIE GANZE APP. Zwei Sprachnachrichten zugleich versteht niemand;
// der Spieler in SprachKanal.kt kann ohnehin nur eine. Wer eine zweite
// antippt, haelt die erste an.
//
// DIE KLARTEXTKOPIE GEHT GLEICH WIEDER WEG. Android haelt die Datei offen,
// sobald sie vorbereitet ist; das Loeschen nimmt nur den Namen weg. Anhalten
// und Weiterspielen geht danach trotzdem.

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'sprache.dart';

class SprachSpieler extends ChangeNotifier {
  Object? _laeuft;
  Timer? _takt;

  /// Was gerade vorbereitet wird. Bis der Spieler die Datei offen hat, vergeht
  /// ein Augenblick, und so lange ist [_laeuft] noch leer.
  Object? _startet;

  /// Zaehlt jeden Start und jedes Anhalten: ein Start, der inzwischen
  /// ueberholt ist, traegt nichts mehr ein.
  int _lauf = 0;

  /// Zwischen zwei Nachfragen, wie weit es ist.
  static const _abstand = Duration(milliseconds: 200);

  /// Die Tempi, in der Reihenfolge, in der der Knopf sie durchgeht.
  static const tempi = [1.0, 1.5, 2.0];

  bool _pausiert = false;
  Duration _stand = Duration.zero;
  Duration _dauer = Duration.zero;

  /// Bleibt fuer die naechste Nachricht: wer schnell hoert, hoert alle so.
  double tempo = 1;

  bool istDran(Object schluessel) => _laeuft == schluessel;
  bool get pausiert => _pausiert;
  Duration get stand => _stand;
  Duration get dauer => _dauer;
  double get anteil => _dauer.inMilliseconds == 0
      ? 0
      : (_stand.inMilliseconds / _dauer.inMilliseconds).clamp(0.0, 1.0);

  /// Spielt [datei] unter [schluessel]. False: hier gibt es keinen Spieler
  /// (PC, Browser), oder die Datei laesst sich nicht abspielen.
  Future<bool> spiele(Object schluessel, File datei) async {
    // DOPPELT GETIPPT: der erste Tipp ist schon dabei. Ohne das liefen zwei
    // Zeitgeber, und einen davon hielt nichts mehr an.
    if (_startet == schluessel) return true;
    final ende = halt();
    final lauf = ++_lauf;
    _startet = schluessel;
    await ende;
    final ging = lauf == _lauf && await Sprache.spiele(datei.path);
    // Inzwischen eine andere angetippt: kein Fehler. Angehalten (gesperrt):
    // gehoert hat sie niemand.
    if (lauf != _lauf) return _startet != null || _laeuft != null;
    _startet = null;
    if (!ging) return false;
    _laeuft = schluessel;
    _pausiert = false;
    _stand = Duration.zero;
    _dauer = Duration.zero;
    if (tempo != 1) await Sprache.setzeTempo(tempo);
    await _frage();
    // Noch dieser Start, und nicht schon zu Ende.
    if (lauf == _lauf && _laeuft == schluessel) {
      _takt = Timer.periodic(_abstand, (_) => unawaited(_frage()));
    }
    notifyListeners();
    return true;
  }

  Future<void> pauseOderWeiter() async {
    if (_laeuft == null) return;
    _pausiert = !_pausiert;
    notifyListeners();
    await (_pausiert ? Sprache.pause() : Sprache.weiter());
  }

  Future<void> naechstesTempo() async {
    tempo = tempi[(tempi.indexOf(tempo) + 1) % tempi.length];
    notifyListeners();
    // AUCH WENN NICHTS LAEUFT: der Spieler merkt sich das Tempo. Sonst liefe
    // die naechste Nachricht noch mit dem alten, und daneben stuende das neue.
    await Sprache.setzeTempo(tempo);
  }

  /// Hoert auf. Auch beim Sperren: wer sein Geraet weglegt und sperrt, will
  /// nicht, dass die Nachricht weiter vorgelesen wird.
  Future<void> halt() async {
    if (_laeuft == null && _startet == null) return;
    _lauf++;
    _startet = null;
    _vergiss();
    await Sprache.halt();
  }

  Future<void> _frage() async {
    final fuer = _laeuft;
    if (fuer == null) return;
    final s = await Sprache.stand();
    if (_laeuft != fuer) return; // inzwischen eine andere
    if (s == null) {
      _vergiss(); // zu Ende
      return;
    }
    if (s.stand == _stand && s.dauer == _dauer) return;
    _stand = s.stand;
    _dauer = s.dauer;
    notifyListeners();
  }

  void _vergiss() {
    _takt?.cancel();
    _takt = null;
    _laeuft = null;
    _pausiert = false;
    _stand = Duration.zero;
    _dauer = Duration.zero;
    notifyListeners();
  }

  @override
  void dispose() {
    _takt?.cancel();
    _takt = null;
    _laeuft = null;
    _startet = null;
    _lauf++;
    super.dispose();
  }
}
