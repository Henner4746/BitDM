// apple_haptik.dart — das Thema "Glas" / "Liquid Glass": was man fuehlt. DIE EINZIGE STELLE,
// an der dieses Thema das Geraet tippen laesst. Woher die Zuordnung kommt: docs/GLAS.md, "Was
// man fuehlt".
//
// EIN EREIGNIS, EIN TICK, und nur, was der Mensch gerade selbst getan hat. Eine Nachricht, die
// ankommt, ein Haken, der blau wird: nichts.
//
// UEBER DIE RUECKMELDUNGEN DES SYSTEMS, nie ueber den Vibrationsmotor selbst: unter Android gilt
// so die Einstellung des Geraets (`View.performHapticFeedback`), auf dem iPhone "Systemhaptik".
//
// WER ES RUFT, prueft vorher, ob dieses Thema gilt. Browser, Windows und Linux: nichts.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../core/glas.dart';

abstract final class AppleHaptik {
  static bool get _android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  static bool get _iphone => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  static bool get _mac => !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;

  static void _tu(Future<void> Function() was) {
    if (_android || _iphone) unawaited(was());
  }

  /// Eine andere Wahl: Reiter, Feld, Schalter.
  static void auswahl() => _tu(HapticFeedback.selectionClick);

  /// Dasselbe, waehrend der Finger noch zieht. DAS EINZIGE, WAS AUCH AM MAC TICKT: dort soll
  /// das Trackpad nur beim Ziehen antworten, wenn etwas einrastet.
  static void rastet() => _mac ? unawaited(Glas.instanz.ruf<void>('haptik')) : auswahl();

  /// Eine Zeile weiter am Drehrad. Auf dem iPhone tickt Flutters Rad schon selbst.
  static void walze() {
    if (_android) auswahl();
  }

  /// Lange gehalten, und jetzt geht das Menue auf. ANDROID HAT DAFUER EIN EIGENES ZEICHEN
  /// (LONG_PRESS); auf dem iPhone waere derselbe Ruf das lange Brummen eines Anrufs.
  static void gehalten() => _tu(_android ? HapticFeedback.vibrate : HapticFeedback.mediumImpact);

  /// Etwas trifft auf: die Blase ist weit genug zum Antworten, die Aufnahme beginnt oder endet.
  static void stoss() => _tu(HapticFeedback.lightImpact);

  /// Es hat geklappt, es ging schief, und: danach ist etwas weg.
  static void erfolg() => _tu(HapticFeedback.successNotification);
  static void fehler() => _tu(HapticFeedback.errorNotification);
  static void warnung() => _tu(HapticFeedback.warningNotification);
}
