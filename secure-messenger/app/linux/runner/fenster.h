#ifndef RUNNER_FENSTER_H_
#define RUNNER_FENSTER_H_

#include <flutter_linux/flutter_linux.h>
#include <gtk/gtk.h>

// Alles, was das Fenster selbst angeht: Titel, Symbol, Mindestgroesse, und
// dass Groesse und Ort den naechsten Start ueberleben. Das Gegenstueck unter
// Windows ist fenster_platz.cpp.

// Richtet [fenster] ein. Vor dem ersten Zeigen aufrufen.
void fenster_richte_ein(GtkWindow* fenster);

// Holt [fenster] nach vorn — beim zweiten Start und beim Klick auf eine
// Meldung. Ist es noch nicht zu sehen (erstes Bild steht aus), passiert nichts.
void fenster_nach_vorn(GtkWindow* fenster);

// Kanal "bitdm/fenster" unter Linux. Kennt "nachVorn" und "titelfarbe"; die
// Screenshot-Sperre gibt es hier nicht (lib/core/fenster.dart).
FlMethodChannel* fenster_kanal_neu(FlBinaryMessenger* messenger,
                                   GtkWindow* fenster);

#endif  // RUNNER_FENSTER_H_
