#ifndef RUNNER_DATEI_KANAL_H_
#define RUNNER_DATEI_KANAL_H_

#include <flutter_linux/flutter_linux.h>
#include <gtk/gtk.h>

// Kanal "bitdm/dateien" unter Linux — dasselbe wie DateiKanal.kt unter
// Android und datei_kanal.cpp unter Windows. Die Gegenstelle ist
// lib/core/dateien.dart.
//
// "waehlen", "oeffne" und "speicherort" gibt es hier, "gibFrei" ist leer.
// "speichern" fehlt mit Absicht: hier wird nur nach dem Ort gefragt, kopiert
// wird in dateien.dart.
//
// [fenster] ist das Fenster, ueber dem der Dialog steht; es wird nicht
// gehalten und muss den Kanal ueberleben.
FlMethodChannel* datei_kanal_neu(FlBinaryMessenger* messenger,
                                 GtkWindow* fenster);

#endif  // RUNNER_DATEI_KANAL_H_
