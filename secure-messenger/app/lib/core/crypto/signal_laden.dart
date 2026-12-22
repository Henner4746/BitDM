// signal_laden.dart — libsignal bereitmachen, bevor ein Schluessel angefasst
// wird. Auf dem Geraet steckt sie in der App, im Browser kommt sie uebers Netz.
export 'signal_laden_web.dart' if (dart.library.io) 'signal_laden_native.dart';
