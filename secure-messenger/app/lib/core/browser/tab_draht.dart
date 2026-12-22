// tab_draht.dart — die Weiche zum Browser fuer tab_waechter.dart.
//
// Wie browser_zugang.dart: auf dem Geraet wirft der Aufruf, jeder Aufrufer
// steht hinter `kIsWeb`.
export 'tab_draht_web.dart' if (dart.library.io) 'tab_draht_native.dart';
