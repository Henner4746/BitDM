// signal_laden_native.dart — siehe signal_laden.dart.
import 'package:libsignal/libsignal.dart';

/// Einmal je Isolate genuegt; ein zweiter Aufruf tut nichts.
Future<void> signalLaden() => LibSignal.init();

/// Hier gibt es nichts zu holen.
Future<void> signalVorladen() async {}
