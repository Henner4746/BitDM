// passwortmanager_zugang.dart — welcher Passwortmanager hier gemeint ist.
//
// dart.library.io als Schluessel — Begruendung in store/sqlite_zugang.dart.
export 'passwortmanager_web.dart' if (dart.library.io) 'passwortmanager_geraet.dart';
