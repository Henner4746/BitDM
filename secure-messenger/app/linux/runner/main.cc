#include "my_application.h"
#include "update_tausch.h"

int main(int argc, char** argv) {
  // VOR ALLEM ANDEREN: `--tausche` ist kein BitDM mit Fenster. Und die Leitung
  // fuer das Startzeichen soll kein Kindprozess erben.
  const int endwert = update_auftrag(argc, argv);
  if (endwert >= 0) return endwert;
  update_merke_startzeichen();

  g_autoptr(MyApplication) app = my_application_new();
  return g_application_run(G_APPLICATION(app), argc, argv);
}
