#include "datei_programm.h"

gboolean datei_hat_programm(const gchar* pfad) {
  // In einer Sandbox (Flatpak, Snap) sieht BitDM die Programme draussen nicht.
  // Dort fragt das Portal den Nutzer selbst.
  if (g_file_test("/.flatpak-info", G_FILE_TEST_EXISTS) ||
      g_getenv("SNAP") != nullptr) {
    return TRUE;
  }
  // Dieselbe Suche, die GIO beim Oeffnen selbst macht.
  g_autoptr(GFile) datei = g_file_new_for_path(pfad);
  g_autoptr(GAppInfo) programm =
      g_file_query_default_handler(datei, nullptr, nullptr);
  return programm != nullptr;
}
