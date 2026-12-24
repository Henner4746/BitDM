// melder.dart — Meldungen und Browser-Push, hinter derselben Weiche wie
// browser_zugang.dart.
export 'melder_web.dart' if (dart.library.io) 'melder_native.dart';
