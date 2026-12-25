// bedienungshilfen.cc — ein Vorleseprogramm darf BitDM nicht anhalten.
//
// WAS SCHIEFGING (F-006, 25.12.2026). Fragte ein Vorleseprogramm wie Orca nach
// der Lage eines Knopfes, stand das ganze Fenster 25 Sekunden, bei jeder Frage
// von neuem. Das liegt an Flutter 3.24 bis 3.50, nicht an BitDM: Flutter haengt
// seine Knoepfe als AtkPlug ins Fenster. Der ist fuer Teile aus einem ANDEREN
// Programm gedacht, darum traegt atk-bridge beim Einhaengen ("Embedded") eine
// Lageabfrage ein, die ueber den Meldungsbus beim Fenster nachfragt und auf die
// Antwort wartet. Hier ist das Fenster aber derselbe Prozess im selben Faden:
// er wartet auf sich selbst, bis die Zeit um ist.
//
// WIE ES HIER BEHOBEN IST. Genau wie in Flutter selbst seit 3.52
// (flutter/flutter#196338): atk-bridge ruft direkt nach dem Eintragen
// get_n_children am Plug auf. Dort kommt unsere eigene Lageabfrage wieder
// hinein. Sie fragt das Fenster unmittelbar, ohne Bus, und liefert damit auch
// die richtige Lage auf dem Schirm.
//
// WANN ES WEG KANN: sobald BitDM mit Flutter 3.52 oder neuer baut. Bis dahin
// schadet es nicht: bringt Flutter eine eigene Lageabfrage mit oder heisst die
// Klasse anders, tut diese Datei nichts.

#include "bedienungshilfen.h"

namespace {

// Die Klasse, die Flutter fuer den Plug anlegt (fl_view_accessible.cc).
constexpr char kKlasse[] = "FlViewAccessible";

// Die Flutter-Ansicht im Fenster, so wie Vorleseprogramme sie sehen. BitDM hat
// genau eine. Wird beim Zerstoeren leer.
AtkObject* die_ansicht = nullptr;

gint (*echte_kinderzahl)(AtkObject*) = nullptr;

void lage(AtkComponent*, gint* x, gint* y, gint* breite, gint* hoehe,
          AtkCoordType art) {
  if (!ATK_IS_COMPONENT(die_ansicht)) {
    *x = *y = *breite = *hoehe = -1;
    return;
  }
  atk_component_get_extents(ATK_COMPONENT(die_ansicht), x, y, breite, hoehe, art);
}

void ort(AtkComponent* teil, gint* x, gint* y, AtkCoordType art) {
  atk_component_get_extents(teil, x, y, nullptr, nullptr, art);
}

void groesse(AtkComponent* teil, gint* breite, gint* hoehe) {
  atk_component_get_extents(teil, nullptr, nullptr, breite, hoehe,
                            ATK_XY_WINDOW);
}

void trage_ein(AtkComponentIface* tafel) {
  tafel->get_extents = lage;
  tafel->get_position = ort;
  tafel->get_size = groesse;
}

gint kinderzahl(AtkObject* plug) {
  trage_ein(ATK_COMPONENT_GET_IFACE(plug));
  return echte_kinderzahl(plug);
}

}  // namespace

void bedienungshilfen_richte_ein(AtkObject* ansicht) {
  g_set_weak_pointer(&die_ansicht, ansicht);
  if (echte_kinderzahl != nullptr) return;

  const GType art = g_type_from_name(kKlasse);
  if (art == 0 || !g_type_is_a(art, ATK_TYPE_PLUG)) return;
  // Wird nie freigegeben: die Aenderung soll so lange gelten wie das Programm.
  gpointer klasse = g_type_class_ref(art);
  auto* tafel = static_cast<AtkComponentIface*>(
      g_type_interface_peek(klasse, ATK_TYPE_COMPONENT));
  // Neueres Flutter hat schon eine eigene Lageabfrage.
  if (tafel == nullptr || tafel->get_extents != nullptr) return;

  trage_ein(tafel);
  echte_kinderzahl = ATK_OBJECT_CLASS(klasse)->get_n_children;
  ATK_OBJECT_CLASS(klasse)->get_n_children = kinderzahl;
}
