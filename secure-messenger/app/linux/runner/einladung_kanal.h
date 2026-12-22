#ifndef RUNNER_EINLADUNG_KANAL_H_
#define RUNNER_EINLADUNG_KANAL_H_

#include <flutter_linux/flutter_linux.h>
#include <gtk/gtk.h>

// Kanal "bitdm/einladung" unter Linux — dasselbe wie EinladungsKanal.kt unter
// Android und einladung_kanal.cpp unter Windows. Die Gegenstelle ist
// EinladungsKanal in lib/core/einladung_eingang.dart.
//
// Er bringt nur Links, die ein ZWEITER Start mitbringt, waehrend BitDM schon
// laeuft (my_application.cc). Den Link vom ersten Start liest main() selbst
// aus den Startargumenten.
FlMethodChannel* einladung_kanal_neu(FlBinaryMessenger* messenger);

// Sucht in [argumente] (nullptr-terminiert) den ersten Link und reicht ihn
// weiter. Kein Link: nichts passiert. Ob er wirklich eine Einladung ist,
// entscheidet die Dart-Seite.
void einladung_kanal_nimm(FlMethodChannel* kanal, gchar** argumente);

#endif  // RUNNER_EINLADUNG_KANAL_H_
