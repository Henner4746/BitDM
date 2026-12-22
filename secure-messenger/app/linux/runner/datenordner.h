#ifndef RUNNER_DATENORDNER_H_
#define RUNNER_DATENORDNER_H_

#include <glib.h>

// Der Ordner, in dem Datenbank und Schluesselfach liegen:
// ~/.local/share/com.bitdm.bitdm. Rufen, BEVOR Dart startet — warum, steht in
// datenordner.cc. Gewaehlt wird einmal je Lauf; der Text gehoert dieser Datei.
const gchar* datenordner();

#endif  // RUNNER_DATENORDNER_H_
