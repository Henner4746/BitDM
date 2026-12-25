#include "fenster.h"

#ifdef GDK_WINDOWING_X11
#include <gdk/gdkx.h>
#endif

#include <cstring>

#include "datenordner.h"

namespace {

constexpr char kTitel[] = "BitDM";

// Beim ersten Start, wenn der Bildschirm so viel hergibt.
constexpr int kBreite = 1280;
constexpr int kHoehe = 720;

// Darunter wird es unbenutzbar. Die Breite ist die eines kleinen Telefons,
// dafuer ist die Oberflaeche gebaut.
constexpr int kMindestBreite = 360;
constexpr int kMindestHoehe = 480;

// Was ueber dem Fensterinhalt noch steht. Wie hoch die Titelleiste wirklich
// ist, weiss vor dem Zeigen niemand.
constexpr int kTitelleiste = 40;

// Passt die Wunschgroesse nicht, bleibt beim ersten Start ringsum etwas frei —
// man soll sehen, dass es ein Fenster ist.
constexpr int kAnteilProzent = 92;

// So lange muss Ruhe sein, bevor gemerkt wird: beim Ziehen am Rand kommen
// Dutzende Ereignisse in der Sekunde.
constexpr guint kRuheMs = 700;

constexpr char kGruppe[] = "Fenster";
constexpr char kWecker[] = "bitdm-merk-wecker";

// ~/.local/share/com.bitdm.bitdm/fenster.ini — neben der Datenbank, damit
// "diesen Ordner loeschen" weiterhin alles ist. Es stehen fuenf Zahlen darin.
gchar* merkdatei() {
  return g_build_filename(datenordner(), "fenster.ini", nullptr);
}

// Unter Wayland erfaehrt ein Programm seinen Ort nicht und kann ihn auch nicht
// bestimmen; dort entscheidet immer die Arbeitsflaeche.
gboolean ort_bekannt(GtkWindow* fenster) {
#ifdef GDK_WINDOWING_X11
  return GDK_IS_X11_DISPLAY(gtk_widget_get_display(GTK_WIDGET(fenster)));
#else
  return FALSE;
#endif
}

void merke(GtkWindow* fenster) {
  GdkWindow* gdk = gtk_widget_get_window(GTK_WIDGET(fenster));
  if (gdk == nullptr || !gtk_widget_get_visible(GTK_WIDGET(fenster))) return;
  const int stand = gdk_window_get_state(gdk);
  if (stand & (GDK_WINDOW_STATE_ICONIFIED | GDK_WINDOW_STATE_WITHDRAWN |
               GDK_WINDOW_STATE_FULLSCREEN)) {
    return;
  }

  g_autofree gchar* pfad = merkdatei();
  g_autoptr(GKeyFile) datei = g_key_file_new();
  g_key_file_load_from_file(datei, pfad, G_KEY_FILE_NONE, nullptr);

  const gboolean gross = (stand & GDK_WINDOW_STATE_MAXIMIZED) != 0;
  g_key_file_set_boolean(datei, kGruppe, "gross", gross);
  // Gross oder angedockt: dann bleibt stehen, wie es DAVOR war — dahin geht
  // das Fenster beim Verkleinern zurueck.
  if (!gross && !(stand & GDK_WINDOW_STATE_TILED)) {
    int breite = 0, hoehe = 0;
    gtk_window_get_size(fenster, &breite, &hoehe);
    g_key_file_set_integer(datei, kGruppe, "breite", breite);
    g_key_file_set_integer(datei, kGruppe, "hoehe", hoehe);
    if (ort_bekannt(fenster)) {
      int x = 0, y = 0;
      gtk_window_get_position(fenster, &x, &y);
      g_key_file_set_integer(datei, kGruppe, "x", x);
      g_key_file_set_integer(datei, kGruppe, "y", y);
    }
  }

  // KEINEN ORDNER ANLEGEN (warum: datenordner.cc). Geht das Schreiben schief,
  // kommt das Fenster eben wie beim ersten Mal.
  g_key_file_save_to_file(datei, pfad, nullptr);
}

void halte_wecker_an(GtkWindow* fenster) {
  const guint wecker =
      GPOINTER_TO_UINT(g_object_get_data(G_OBJECT(fenster), kWecker));
  if (wecker != 0) g_source_remove(wecker);
  g_object_set_data(G_OBJECT(fenster), kWecker, nullptr);
}

gboolean wecker_cb(gpointer daten) {
  g_object_set_data(G_OBJECT(daten), kWecker, nullptr);
  merke(GTK_WINDOW(daten));
  return G_SOURCE_REMOVE;
}

void stelle_wecker(GtkWindow* fenster) {
  halte_wecker_an(fenster);
  g_object_set_data(G_OBJECT(fenster), kWecker,
                    GUINT_TO_POINTER(g_timeout_add(kRuheMs, wecker_cb, fenster)));
}

gboolean configure_cb(GtkWidget* widget, GdkEvent* ereignis, gpointer daten) {
  stelle_wecker(GTK_WINDOW(widget));
  return FALSE;
}

gboolean stand_cb(GtkWidget* widget, GdkEvent* ereignis, gpointer daten) {
  stelle_wecker(GTK_WINDOW(widget));
  return FALSE;
}

gboolean schliessen_cb(GtkWidget* widget, GdkEvent* ereignis, gpointer daten) {
  halte_wecker_an(GTK_WINDOW(widget));
  merke(GTK_WINDOW(widget));
  return FALSE;
}

void ende_cb(GtkWidget* widget, gpointer daten) {
  halte_wecker_an(GTK_WINDOW(widget));
}

// Liest eine Zahl; FALSE, wenn es sie nicht gibt oder sie Unsinn ist.
gboolean lies(GKeyFile* datei, const char* name, int* wert) {
  g_autoptr(GError) fehler = nullptr;
  const int w = g_key_file_get_integer(datei, kGruppe, name, &fehler);
  if (fehler != nullptr || w < -32768 || w > 32767) return FALSE;
  *wert = w;
  return TRUE;
}

// Groesse, Ort und Mindestgroesse.
//
// NIE GROESSER ALS DER ARBEITSBEREICH. 1280x720 stand fest im Programm; auf
// 1366x768 mit 125 % sind nur gut 1090x610 Punkte da, und das Eingabefeld lag
// unter der Taskleiste. Dasselbe gilt fuer eine gemerkte Groesse, wenn seither
// der Bildschirm gewechselt hat.
void stelle_platz_ein(GtkWindow* fenster) {
  g_autofree gchar* pfad = merkdatei();
  g_autoptr(GKeyFile) datei = g_key_file_new();
  g_key_file_load_from_file(datei, pfad, G_KEY_FILE_NONE, nullptr);

  int breite = kBreite, hoehe = kHoehe;
  const gboolean gemerkt =
      lies(datei, "breite", &breite) && lies(datei, "hoehe", &hoehe);
  if (!gemerkt) {
    breite = kBreite;
    hoehe = kHoehe;
  }
  int x = 0, y = 0;
  const gboolean ort = ort_bekannt(fenster) && lies(datei, "x", &x) &&
                       lies(datei, "y", &y);

  GdkDisplay* anzeige = gtk_widget_get_display(GTK_WIDGET(fenster));
  GdkMonitor* schirm = nullptr;
  if (ort) {
    // Der naechstgelegene, wenn es den alten nicht mehr gibt.
    schirm = gdk_display_get_monitor_at_point(anzeige, x + breite / 2,
                                              y + hoehe / 2);
  }
  if (schirm == nullptr) schirm = gdk_display_get_primary_monitor(anzeige);
  if (schirm == nullptr && gdk_display_get_n_monitors(anzeige) > 0) {
    schirm = gdk_display_get_monitor(anzeige, 0);
  }

  int mindest_breite = kMindestBreite, mindest_hoehe = kMindestHoehe;
  if (schirm != nullptr) {
    GdkRectangle platz;
    gdk_monitor_get_workarea(schirm, &platz);
    const int frei_b = platz.width;
    const int frei_h = platz.height - kTitelleiste;
    if (frei_b > 0 && frei_h > 0) {
      mindest_breite = MIN(mindest_breite, frei_b);
      mindest_hoehe = MIN(mindest_hoehe, frei_h);
      if (!gemerkt) {
        breite = MIN(breite, frei_b * kAnteilProzent / 100);
        hoehe = MIN(hoehe, frei_h * kAnteilProzent / 100);
      }
      breite = CLAMP(breite, mindest_breite, frei_b);
      hoehe = CLAMP(hoehe, mindest_hoehe, frei_h);
      x = CLAMP(x, platz.x, platz.x + frei_b - breite);
      y = CLAMP(y, platz.y, platz.y + frei_h - hoehe);
    }
  }

  GdkGeometry grenzen = {};
  grenzen.min_width = mindest_breite;
  grenzen.min_height = mindest_hoehe;
  gtk_window_set_geometry_hints(fenster, nullptr, &grenzen, GDK_HINT_MIN_SIZE);
  gtk_window_set_default_size(fenster, breite, hoehe);
  if (ort) gtk_window_move(fenster, x, y);
  if (g_key_file_get_boolean(datei, kGruppe, "gross", nullptr)) {
    gtk_window_maximize(fenster);
  }
}

// data/bitdm.png aus dem Programmordner. Fehlt es, hat das Fenster eben kein
// Symbol; mit Menueeintrag nimmt die Arbeitsflaeche ohnehin dessen.
void setze_symbol(GtkWindow* fenster) {
  g_autofree gchar* programm = g_file_read_link("/proc/self/exe", nullptr);
  if (programm == nullptr) return;
  g_autofree gchar* ordner = g_path_get_dirname(programm);
  g_autofree gchar* bild =
      g_build_filename(ordner, "data", "bitdm.png", nullptr);
  gtk_window_set_icon_from_file(fenster, bild, nullptr);
}

// Faerbt die Kopfleiste wie den Inhalt darunter (Thema "Glas"), oder nimmt die
// Farbe wieder weg. NUR WO BITDM SIE SELBST ZEICHNET (GNOME, Wayland): eine
// Titelleiste der Fensterverwaltung gehoert ihr. Die Knoepfe bleiben in jedem
// Fall die des Systems, an ihrem gewohnten Platz.
void titelfarbe(GtkWindow* fenster, FlValue* angaben) {
  GtkWidget* leiste = gtk_window_get_titlebar(fenster);
  if (leiste == nullptr) return;
  static GtkCssProvider* stil = nullptr;
  if (stil == nullptr) {
    stil = gtk_css_provider_new();
    gtk_style_context_add_provider_for_screen(
        gtk_widget_get_screen(leiste), GTK_STYLE_PROVIDER(stil),
        GTK_STYLE_PROVIDER_PRIORITY_APPLICATION);
    gtk_style_context_add_class(gtk_widget_get_style_context(leiste),
                                "bitdm-glas");
  }
  FlValue* farbe = fl_value_lookup_string(angaben, "farbe");
  if (farbe == nullptr || fl_value_get_type(farbe) != FL_VALUE_TYPE_INT) {
    gtk_css_provider_load_from_data(stil, "", -1, nullptr);
    return;
  }
  FlValue* dunkel = fl_value_lookup_string(angaben, "dunkel");
  const gboolean hell = !(dunkel != nullptr &&
                          fl_value_get_type(dunkel) == FL_VALUE_TYPE_BOOL &&
                          fl_value_get_bool(dunkel));
  g_autofree gchar* css = g_strdup_printf(
      "headerbar.bitdm-glas, headerbar.bitdm-glas:backdrop {"
      " background: #%06x; border: none; box-shadow: none; }"
      "headerbar.bitdm-glas * { color: %s; text-shadow: none;"
      " -gtk-icon-shadow: none; }",
      static_cast<unsigned>(fl_value_get_int(farbe) & 0xFFFFFF),
      hell ? "#1d1d1f" : "#f5f5f7");
  gtk_css_provider_load_from_data(stil, css, -1, nullptr);
}

void bearbeite(FlMethodChannel* channel, FlMethodCall* aufruf, gpointer daten) {
  if (strcmp(fl_method_call_get_name(aufruf), "nachVorn") == 0) {
    fenster_nach_vorn(GTK_WINDOW(daten));
    g_autoptr(FlValue) ging = fl_value_new_bool(TRUE);
    fl_method_call_respond_success(aufruf, ging, nullptr);
  } else if (strcmp(fl_method_call_get_name(aufruf), "titelfarbe") == 0) {
    FlValue* angaben = fl_method_call_get_args(aufruf);
    if (angaben != nullptr && fl_value_get_type(angaben) == FL_VALUE_TYPE_MAP) {
      titelfarbe(GTK_WINDOW(daten), angaben);
    }
    fl_method_call_respond_success(aufruf, nullptr, nullptr);
  } else {
    fl_method_call_respond_not_implemented(aufruf, nullptr);
  }
}

}  // namespace

void fenster_richte_ein(GtkWindow* fenster) {
  // Auch mit Kopfleiste: die zeigt den Fenstertitel, und Taskleiste und
  // Fensterwechsler kennen nur ihn.
  gtk_window_set_title(fenster, kTitel);
  setze_symbol(fenster);
  stelle_platz_ein(fenster);
  g_signal_connect(fenster, "configure-event", G_CALLBACK(configure_cb), nullptr);
  g_signal_connect(fenster, "window-state-event", G_CALLBACK(stand_cb), nullptr);
  g_signal_connect(fenster, "delete-event", G_CALLBACK(schliessen_cb), nullptr);
  g_signal_connect(fenster, "destroy", G_CALLBACK(ende_cb), nullptr);
}

void fenster_nach_vorn(GtkWindow* fenster) {
  if (!gtk_widget_get_visible(GTK_WIDGET(fenster))) return;
  guint32 zeit = GDK_CURRENT_TIME;
#ifdef GDK_WINDOWING_X11
  // MIT DER ZEIT VON JETZT. Mit der letzten Eingabe in DIESEM Fenster hielte
  // die Fensterverwaltung den Wunsch fuer veraltet und liesse es hinten.
  GdkWindow* gdk = gtk_widget_get_window(GTK_WIDGET(fenster));
  if (gdk != nullptr && GDK_IS_X11_WINDOW(gdk)) {
    // Ohne diese Ereignisart wartete gdk_x11_get_server_time fuer immer.
    gdk_window_set_events(
        gdk, static_cast<GdkEventMask>(gdk_window_get_events(gdk) |
                                       GDK_PROPERTY_CHANGE_MASK));
    zeit = gdk_x11_get_server_time(gdk);
  }
#endif
  gtk_window_deiconify(fenster);
  gtk_window_present_with_time(fenster, zeit);
}

FlMethodChannel* fenster_kanal_neu(FlBinaryMessenger* messenger,
                                   GtkWindow* fenster) {
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  FlMethodChannel* channel = fl_method_channel_new(messenger, "bitdm/fenster",
                                                   FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(channel, bearbeite, fenster,
                                            nullptr);
  return channel;
}
