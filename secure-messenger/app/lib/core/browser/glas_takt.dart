// glas_takt.dart — wie schnell der Browser zeichnet, und ob er dafuer eine Grafikkarte hat.
// Nur fuer das Thema "Glas" (oberflaeche/glas_guete.dart).
//
// dart.library.io als Schluessel — Begruendung in store/sqlite_zugang.dart.
export 'glas_takt_web.dart' if (dart.library.io) 'glas_takt_native.dart';
