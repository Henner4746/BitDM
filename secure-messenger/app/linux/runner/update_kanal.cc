#include "update_kanal.h"

#include <cstring>
#include <string>

#include "update_tausch.h"

namespace {

// In Flatpak und Snap ist der Ordner nicht unserer, dort aktualisiert der
// Laden. (Pakete dafuer gibt es von uns nicht, aber vielleicht von anderen.)
gboolean in_einem_kaefig() {
  return g_getenv("FLATPAK_ID") != nullptr || g_getenv("SNAP") != nullptr ||
         g_getenv("APPIMAGE") != nullptr ||
         g_file_test("/.flatpak-info", G_FILE_TEST_EXISTS);
}

void bearbeite(FlMethodChannel* channel, FlMethodCall* aufruf, gpointer daten) {
  const gchar* methode = fl_method_call_get_name(aufruf);
  if (strcmp(methode, "ordner") == 0) {
    const std::string ordner = update_programmordner();
    const gboolean geht = !in_einem_kaefig() && update_ordner_taugt(ordner) &&
                          g_utf8_validate(ordner.c_str(), -1, nullptr);
    g_autoptr(FlValue) antwort =
        geht ? fl_value_new_string(ordner.c_str()) : fl_value_new_null();
    fl_method_call_respond_success(aufruf, antwort, nullptr);
  } else if (strcmp(methode, "gestartet") == 0) {
    update_gestartet();
    fl_method_call_respond_success(aufruf, nullptr, nullptr);
  } else if (strcmp(methode, "raeume") == 0) {
    update_raeume();
    fl_method_call_respond_success(aufruf, nullptr, nullptr);
  } else {
    fl_method_call_respond_not_implemented(aufruf, nullptr);
  }
}

}  // namespace

FlMethodChannel* update_kanal_neu(FlBinaryMessenger* messenger) {
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  FlMethodChannel* channel = fl_method_channel_new(messenger, "bitdm/update",
                                                   FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(channel, bearbeite, nullptr,
                                            nullptr);
  return channel;
}
