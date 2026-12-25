#ifndef RUNNER_DATEI_PROGRAMM_H_
#define RUNNER_DATEI_PROGRAMM_H_

#include <gio/gio.h>

// Ob der Desktop fuer die Datei [pfad] ein Programm kennt. Ohne GTK und
// Flutter, damit test/core/datei_programm_test.dart es allein uebersetzen kann.
gboolean datei_hat_programm(const gchar* pfad);

#endif  // RUNNER_DATEI_PROGRAMM_H_
