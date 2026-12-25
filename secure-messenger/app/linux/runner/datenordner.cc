#include "datenordner.h"

#include <glib/gstdio.h>

#include <initializer_list>

namespace {

// Woran man erkennt, dass in einem Ordner schon ein BitDM steckt. Dieselben
// Namen wie in lib/main.dart und lib/core/lock/vault_store.dart;
// test/core/pc_namen_test.dart vergleicht sie.
constexpr const char* kDaten[] = {"bitdm.db", "bitdm-faecher.json"};

gboolean hat_daten(const gchar* ordner) {
  for (const char* name : kDaten) {
    g_autofree gchar* pfad = g_build_filename(ordner, name, nullptr);
    if (g_file_test(pfad, G_FILE_TEST_EXISTS)) return TRUE;
  }
  return FALSE;
}

// AUCH EIN ORDNER, DEN ES SCHON GAB, ist nur fuer dieses Konto: angelegt haben
// kann ihn eine aeltere Fassung oder jemand von Hand. Scheitert es (fremdes
// Dateisystem), startet BitDM trotzdem.
void nur_fuer_mich(const gchar* pfad) {
  if (g_file_test(pfad, G_FILE_TEST_IS_DIR)) {
    g_chmod(pfad, 0700);
  } else if (g_file_test(pfad, G_FILE_TEST_EXISTS)) {
    g_chmod(pfad, 0600);
  }
}

// Am alten Ort liegt auch das Programm, und das duerfen andere starten. Also
// nur, was BitDM dort ablegt.
void nur_daten_fuer_mich(const gchar* ordner) {
  for (const char* name : kDaten) {
    for (const char* endung : {"", "-wal", "-shm", ".neu"}) {
      g_autofree gchar* datei = g_strconcat(name, endung, nullptr);
      g_autofree gchar* pfad = g_build_filename(ordner, datei, nullptr);
      nur_fuer_mich(pfad);
    }
  }
  g_autofree gchar* anhaenge = g_build_filename(ordner, "anhaenge", nullptr);
  nur_fuer_mich(anhaenge);
}

gchar* waehle() {
  gchar* richtig =
      g_build_filename(g_get_user_data_dir(), APPLICATION_ID, nullptr);
  if (g_file_test(richtig, G_FILE_TEST_IS_DIR)) {
    nur_fuer_mich(richtig);
    return richtig;
  }

  g_autofree gchar* programm = g_file_read_link("/proc/self/exe", nullptr);
  if (programm != nullptr) {
    g_autofree gchar* name = g_path_get_basename(programm);
    g_autofree gchar* alt =
        g_build_filename(g_get_user_data_dir(), name, nullptr);
    if (hat_daten(alt)) {
      nur_daten_fuer_mich(alt);
      g_free(richtig);
      return static_cast<gchar*>(g_steal_pointer(&alt));
    }
  }
  g_mkdir_with_parents(richtig, 0700);
  return richtig;
}

}  // namespace

// DIE FALLE HEISST ~/.local/share/bitdm. Gibt es com.bitdm.bitdm noch nicht,
// nimmt path_provider_linux einen Ordner mit dem Namen des PROGRAMMS, falls dort
// einer liegt. Das ist keine alte Ablage, sondern der Programmordner von
// jemandem, der BitDM nach ~/.local/share entpackt hat — und dann liegen seine
// Nachrichten zwischen den Programmdateien.
//
//  * Liegen sie schon dort, BLEIBT ES DABEI. Dann darf hier auch niemand
//    com.bitdm.bitdm anlegen (auch nicht fuer fenster.ini): ab dem naechsten
//    Start naehme path_provider den neuen, leeren Ordner, und alle Chats waeren
//    scheinbar weg.
//  * Sonst wird com.bitdm.bitdm gleich angelegt, bevor Dart danach fragt. So
//    mischen sich Programm und Nachrichten gar nicht erst.
//
// EINMAL JE LAUF: nach dem Panik-Modus ist die Datenbank weg, Dart schreibt
// aber weiter in den Ordner vom Start. Neu gewaehlt wird erst beim naechsten.
const gchar* datenordner() {
  static gchar* gewaehlt = waehle();
  return gewaehlt;
}
