#include "schluesselbund.h"

#include <cstring>

#include <libsecret/secret.h>

// "loesche" {still: bool} entfernt den ganzen Eintrag, den
// flutter_secure_storage_linux fuer BitDM anlegt. Antwort: true = weg (oder nie
// da gewesen), false = der Schluesselbund ist gesperrt und bleibt es.
//
// ALLES ASYNCHRON. Das Paket benutzt die _sync-Aufrufe von libsecret; sie halten
// den Hauptfaden an, und mit ihm Fenster und Dart.
//
// STILL HEISST: NIE EINE NACHFRAGE. Ob er gesperrt ist, sagt die Eigenschaft
// "Locked" der Sammlung; sie zu lesen fragt niemanden. ERST DANACH wird gesucht:
// manche Dienste fragen schon beim Suchen, wenn sie zu sind. Und das Loeschen
// geht dann direkt an den Eintrag: secret_item_delete wuerde eine Nachfrage, die
// der Dienst zurueckgibt, gleich anzeigen.

namespace {

// GESUCHT WIRD NUR NACH DEM MERKMAL, das flutter_secure_storage_linux_plugin.cc
// setzt. Der Schemaname des Pakets taugt nicht dazu: es merkt sich einen Zeiger
// auf einen Text, den es danach ersetzt, und im Schluesselbund steht dann etwa
// "$".
const SecretSchema kSchema = {
    APPLICATION_ID "/FlutterSecureStorage",
    SECRET_SCHEMA_DONT_MATCH_NAME,
    {{"account", SECRET_SCHEMA_ATTRIBUTE_STRING},
     {nullptr, SECRET_SCHEMA_ATTRIBUTE_STRING}},
    0, nullptr, nullptr, nullptr, nullptr, nullptr, nullptr, nullptr};

struct Auftrag {
  FlMethodCall* aufruf;
  gboolean still;
  SecretService* dienst;
  GList* eintraege;  // SecretItem*, noch zu loeschen
};

void fertig(Auftrag* a) {
  g_object_unref(a->aufruf);
  g_clear_object(&a->dienst);
  g_list_free_full(a->eintraege, g_object_unref);
  g_free(a);
}

void antworte(Auftrag* a, gboolean weg) {
  g_autoptr(FlValue) wert = fl_value_new_bool(weg);
  fl_method_call_respond_success(a->aufruf, wert, nullptr);
  fertig(a);
}

void scheitere(Auftrag* a, const GError* fehler) {
  g_autofree gchar* text =
      g_utf8_make_valid(fehler != nullptr ? fehler->message : "", -1);
  fl_method_call_respond_error(a->aufruf, "Schluesselbund", text, nullptr,
                               nullptr);
  fertig(a);
}

void naechster(Auftrag* a);

// Danach ist der vorderste Eintrag erledigt.
void einer_weg(Auftrag* a) {
  g_object_unref(a->eintraege->data);
  a->eintraege = g_list_delete_link(a->eintraege, a->eintraege);
  naechster(a);
}

void still_geloescht(GObject* quelle, GAsyncResult* ergebnis, gpointer daten) {
  Auftrag* a = static_cast<Auftrag*>(daten);
  g_autoptr(GError) fehler = nullptr;
  g_autoptr(GVariant) antwort =
      g_dbus_proxy_call_finish(G_DBUS_PROXY(quelle), ergebnis, &fehler);
  if (antwort == nullptr) {
    if (g_error_matches(fehler, SECRET_ERROR, SECRET_ERROR_NO_SUCH_OBJECT)) {
      return einer_weg(a);
    }
    if (g_error_matches(fehler, SECRET_ERROR, SECRET_ERROR_IS_LOCKED)) {
      return antworte(a, FALSE);
    }
    return scheitere(a, fehler);
  }
  // "/" heisst erledigt. Sonst ist es eine Nachfrage, die auf jemanden wartet:
  // die zeigt BitDM nicht.
  const gchar* nachfrage = "/";
  if (g_variant_is_of_type(antwort, G_VARIANT_TYPE("(o)"))) {
    g_variant_get(antwort, "(&o)", &nachfrage);
  }
  if (strcmp(nachfrage, "/") != 0) return antworte(a, FALSE);
  einer_weg(a);
}

void geloescht(GObject* quelle, GAsyncResult* ergebnis, gpointer daten) {
  Auftrag* a = static_cast<Auftrag*>(daten);
  g_autoptr(GError) fehler = nullptr;
  if (secret_item_delete_finish(SECRET_ITEM(quelle), ergebnis, &fehler) ||
      g_error_matches(fehler, SECRET_ERROR, SECRET_ERROR_NO_SUCH_OBJECT)) {
    return einer_weg(a);
  }
  // Ohne Fehler hat der Nutzer die Nachfrage weggeklickt.
  if (fehler == nullptr) return antworte(a, FALSE);
  scheitere(a, fehler);
}

void naechster(Auftrag* a) {
  if (a->eintraege == nullptr) return antworte(a, TRUE);
  SecretItem* eintrag = SECRET_ITEM(a->eintraege->data);
  if (secret_item_get_locked(eintrag)) return antworte(a, FALSE);
  if (a->still) {
    g_dbus_proxy_call(G_DBUS_PROXY(eintrag), "Delete", nullptr,
                      G_DBUS_CALL_FLAGS_NONE, -1, nullptr, still_geloescht, a);
  } else {
    secret_item_delete(eintrag, nullptr, geloescht, a);
  }
}

void gefunden(GObject* quelle, GAsyncResult* ergebnis, gpointer daten) {
  Auftrag* a = static_cast<Auftrag*>(daten);
  g_autoptr(GError) fehler = nullptr;
  a->eintraege = secret_service_search_finish(a->dienst, ergebnis, &fehler);
  if (fehler != nullptr) return scheitere(a, fehler);
  naechster(a);
}

void suche(Auftrag* a) {
  g_autoptr(GHashTable) merkmale = secret_attributes_build(
      &kSchema, "account", APPLICATION_ID ".secureStorage", nullptr);
  int wie = SECRET_SEARCH_ALL;
  if (!a->still) wie |= SECRET_SEARCH_UNLOCK;
  secret_service_search(a->dienst, &kSchema, merkmale,
                        static_cast<SecretSearchFlags>(wie), nullptr, gefunden,
                        a);
}

void entsperrt(GObject* quelle, GAsyncResult* ergebnis, gpointer daten) {
  Auftrag* a = static_cast<Auftrag*>(daten);
  g_autoptr(GError) fehler = nullptr;
  const gint wieviele =
      secret_service_unlock_finish(a->dienst, ergebnis, nullptr, &fehler);
  if (fehler != nullptr) return scheitere(a, fehler);
  if (wieviele == 0) return antworte(a, FALSE);
  suche(a);
}

void sammlung_da(GObject* quelle, GAsyncResult* ergebnis, gpointer daten) {
  Auftrag* a = static_cast<Auftrag*>(daten);
  g_autoptr(GError) fehler = nullptr;
  g_autoptr(SecretCollection) sammlung =
      secret_collection_for_alias_finish(ergebnis, &fehler);
  if (fehler != nullptr) return scheitere(a, fehler);
  // Ohne Standardsammlung kann der Eintrag noch in einer anderen liegen.
  if (sammlung == nullptr || !secret_collection_get_locked(sammlung)) {
    return suche(a);
  }
  if (a->still) return antworte(a, FALSE);
  GList* eine = g_list_append(nullptr, sammlung);
  secret_service_unlock(a->dienst, eine, nullptr, entsperrt, a);
  g_list_free(eine);
}

void dienst_da(GObject* quelle, GAsyncResult* ergebnis, gpointer daten) {
  Auftrag* a = static_cast<Auftrag*>(daten);
  g_autoptr(GError) fehler = nullptr;
  a->dienst = secret_service_get_finish(ergebnis, &fehler);
  if (a->dienst == nullptr) return scheitere(a, fehler);
  secret_collection_for_alias(a->dienst, SECRET_COLLECTION_DEFAULT,
                              SECRET_COLLECTION_NONE, nullptr, sammlung_da, a);
}

void bearbeite(FlMethodChannel* channel, FlMethodCall* aufruf, gpointer daten) {
  if (strcmp(fl_method_call_get_name(aufruf), "loesche") != 0) {
    fl_method_call_respond_not_implemented(aufruf, nullptr);
    return;
  }
  // OHNE ANGABE STILL: eine Nachfrage muss jemand ausdruecklich wollen.
  gboolean still = TRUE;
  FlValue* argumente = fl_method_call_get_args(aufruf);
  if (argumente != nullptr &&
      fl_value_get_type(argumente) == FL_VALUE_TYPE_MAP) {
    FlValue* wert = fl_value_lookup_string(argumente, "still");
    if (wert != nullptr && fl_value_get_type(wert) == FL_VALUE_TYPE_BOOL) {
      still = fl_value_get_bool(wert);
    }
  }
  Auftrag* a = g_new0(Auftrag, 1);
  a->aufruf = FL_METHOD_CALL(g_object_ref(aufruf));
  a->still = still;
  secret_service_get(SECRET_SERVICE_NONE, nullptr, dienst_da, a);
}

}  // namespace

FlMethodChannel* schluesselbund_neu(FlBinaryMessenger* messenger) {
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  FlMethodChannel* channel = fl_method_channel_new(
      messenger, "bitdm/schluesselbund", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(channel, bearbeite, nullptr,
                                            nullptr);
  return channel;
}
