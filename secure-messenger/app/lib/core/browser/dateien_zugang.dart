// dateien_zugang.dart — Dateien im Browser, hinter derselben Weiche wie
// browser_zugang.dart:
//   * [browserDateienBereit] stellt vor dem Kern das Dateisystem hin
//     (dateisystem.dart ueber IndexedDB);
//   * [browserDateiWahl] waehlt, speichert und teilt Dateien.
//
// dart.library.io als Schluessel — Begruendung in store/sqlite_zugang.dart.
export 'dateien_zugang_web.dart' if (dart.library.io) 'dateien_zugang_native.dart';
