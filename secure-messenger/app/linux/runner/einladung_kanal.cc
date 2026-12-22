#include "einladung_kanal.h"

#include <cstring>

namespace {

// Unter diesem Namen haengt der wartende Link am Kanal.
constexpr char kWartend[] = "bitdm-wartender-link";

// Wie einladungHoechstLaenge in lib/core/einladung_eingang.dart: was laenger
// ist, ist keine Einladung und kommt gar nicht erst hinueber.
constexpr size_t kHoechstLaenge = 512;

void bearbeite(FlMethodChannel* channel, FlMethodCall* aufruf, gpointer daten) {
  if (strcmp(fl_method_call_get_name(aufruf), "holeLink") != 0) {
    fl_method_call_respond_not_implemented(aufruf, nullptr);
    return;
  }
  // Wer ihn abholt, nimmt ihn mit — so kommt keiner zweimal an.
  g_autofree gchar* link = static_cast<gchar*>(
      g_object_steal_data(G_OBJECT(channel), kWartend));
  g_autoptr(FlValue) antwort =
      link == nullptr ? fl_value_new_null() : fl_value_new_string(link);
  fl_method_call_respond_success(aufruf, antwort, nullptr);
}

}  // namespace

FlMethodChannel* einladung_kanal_neu(FlBinaryMessenger* messenger) {
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  FlMethodChannel* channel = fl_method_channel_new(messenger, "bitdm/einladung",
                                                   FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(channel, bearbeite, nullptr,
                                            nullptr);
  return channel;
}

void einladung_kanal_nimm(FlMethodChannel* kanal, gchar** argumente) {
  if (kanal == nullptr || argumente == nullptr) return;
  for (gchar** a = argumente; *a != nullptr; a++) {
    if (strstr(*a, "://") == nullptr) continue;
    // Der Kanal nimmt nur gueltiges UTF-8; ein Startargument darf alles sein.
    if (strlen(*a) > kHoechstLaenge || !g_utf8_validate(*a, -1, nullptr)) {
      continue;
    }
    g_object_set_data_full(G_OBJECT(kanal), kWartend, g_strdup(*a), g_free);
    // ANSTOSSEN, NICHT MITSCHICKEN: Dart holt ihn mit 'holeLink' ab. Hoert
    // dort noch niemand zu, geht der Link nicht verloren — Dart fragt beim
    // Aufbau ohnehin einmal nach.
    fl_method_channel_invoke_method(kanal, "neu", nullptr, nullptr, nullptr,
                                    nullptr);
    return;
  }
}
