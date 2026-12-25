// windows_dpapi.dart — der Schutz, den Windows einem Konto gibt (DPAPI): was damit verschluesselt
// ist, geht nur in derselben Anmeldung wieder auf.
//
// dart.library.io als Schluessel — Begruendung in store/sqlite_zugang.dart.
export 'windows_dpapi_web.dart' if (dart.library.io) 'windows_dpapi_native.dart';
