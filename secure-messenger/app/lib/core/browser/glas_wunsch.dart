// glas_wunsch.dart — was der Browser ueber Kontrast und Durchsicht weiss und Flutter nicht
// weitergibt. Nur fuer das Thema "Glas" (core/glas_stand_eigen.dart).
//
// dart.library.io als Schluessel — Begruendung in store/sqlite_zugang.dart.
export 'glas_wunsch_web.dart' if (dart.library.io) 'glas_wunsch_native.dart';
