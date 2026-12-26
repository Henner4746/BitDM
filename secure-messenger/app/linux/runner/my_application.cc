#include "my_application.h"

#include <flutter_linux/flutter_linux.h>
#ifdef GDK_WINDOWING_X11
#include <gdk/gdkx.h>
#endif

#include "bedienungshilfen.h"
#include "datei_kanal.h"
#include "datenordner.h"
#include "einladung_kanal.h"
#include "fenster.h"
#include "geheime_ablage.h"
#include "schluesselbund.h"
#include "update_kanal.h"
#include "flutter/generated_plugin_registrant.h"

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
  // Das eine Fenster, oder nullptr. Wird beim Zerstoeren von selbst leer.
  GtkWindow* fenster;
  // Kanal "bitdm/fenster" — nach vorn holen, siehe fenster.cc.
  FlMethodChannel* fenster_kanal;
  // Kanal "bitdm/einladung" — Links, die ein zweiter Start mitbringt.
  FlMethodChannel* einladung_kanal;
  // Kanal "bitdm/dateien" — Dateiauswahl und Oeffnen, siehe datei_kanal.cc.
  FlMethodChannel* datei_kanal;
  // Kanal "bitdm/ablage" — die zwoelf Woerter mit Verlaufs-Sperre in die
  // Zwischenablage, siehe geheime_ablage.cc.
  FlMethodChannel* geheime_ablage;
  // Kanal "bitdm/schluesselbund" — den Eintrag im Schluesselbund entfernen,
  // siehe schluesselbund.cc.
  FlMethodChannel* schluesselbund;
  // Kanal "bitdm/update" — der Tausch gegen eine neue Fassung, siehe
  // update_kanal.cc.
  FlMethodChannel* update_kanal;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

// Called when first Flutter frame received.
static void first_frame_cb(MyApplication* self, FlView* view) {
  gtk_widget_show(gtk_widget_get_toplevel(GTK_WIDGET(view)));
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);
  // EIN FENSTER, NICHT ZWEI. Ein zweiter Start landet hier, im ersten Prozess
  // (siehe my_application_command_line).
  if (self->fenster != nullptr) {
    fenster_nach_vorn(self->fenster);
    return;
  }
  // Vor dem Fenster und vor Dart: beide schreiben hinein.
  datenordner();
  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));
  self->fenster = window;
  g_object_add_weak_pointer(G_OBJECT(window),
                            reinterpret_cast<gpointer*>(&self->fenster));

  // Use a header bar when running in GNOME as this is the common style used
  // by applications and is the setup most users will be using (e.g. Ubuntu
  // desktop).
  // If running on X and not using GNOME then just use a traditional title bar
  // in case the window manager does more exotic layout, e.g. tiling.
  // If running on Wayland assume the header bar will work (may need changing
  // if future cases occur).
  gboolean use_header_bar = TRUE;
#ifdef GDK_WINDOWING_X11
  GdkScreen* screen = gtk_window_get_screen(window);
  if (GDK_IS_X11_SCREEN(screen)) {
    const gchar* wm_name = gdk_x11_screen_get_window_manager_name(screen);
    if (g_strcmp0(wm_name, "GNOME Shell") != 0) {
      use_header_bar = FALSE;
    }
  }
#endif
  if (use_header_bar) {
    GtkHeaderBar* header_bar = GTK_HEADER_BAR(gtk_header_bar_new());
    gtk_widget_show(GTK_WIDGET(header_bar));
    gtk_header_bar_set_show_close_button(header_bar, TRUE);
    gtk_window_set_titlebar(window, GTK_WIDGET(header_bar));
  }

  // Titel, Symbol, Groesse und Ort.
  fenster_richte_ein(window);

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(
      project, self->dart_entrypoint_arguments);

  FlView* view = fl_view_new(project);
  // Ein Vorleseprogramm haelt die App sonst an, siehe bedienungshilfen.cc.
  bedienungshilfen_richte_ein(gtk_widget_get_accessible(GTK_WIDGET(view)));
  GdkRGBA background_color;
  // Background defaults to black, override it here if necessary, e.g. #00000000
  // for transparent.
  gdk_rgba_parse(&background_color, "#000000");
  fl_view_set_background_color(view, &background_color);
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));

  // Show the window when Flutter renders.
  // Requires the view to be realized so we can start rendering.
  g_signal_connect_swapped(view, "first-frame", G_CALLBACK(first_frame_cb),
                           self);
  gtk_widget_realize(GTK_WIDGET(view));

  fl_register_plugins(FL_PLUGIN_REGISTRY(view));
  FlBinaryMessenger* bote =
      fl_engine_get_binary_messenger(fl_view_get_engine(view));
  g_clear_object(&self->datei_kanal);
  self->datei_kanal = datei_kanal_neu(bote, window);
  g_clear_object(&self->geheime_ablage);
  self->geheime_ablage = geheime_ablage_neu(bote);
  g_clear_object(&self->schluesselbund);
  self->schluesselbund = schluesselbund_neu(bote);
  g_clear_object(&self->fenster_kanal);
  self->fenster_kanal = fenster_kanal_neu(bote, window);
  g_clear_object(&self->einladung_kanal);
  self->einladung_kanal = einladung_kanal_neu(bote);
  g_clear_object(&self->update_kanal);
  self->update_kanal = update_kanal_neu(bote);

  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// Implements GApplication::command_line.
//
// EIN BITDM JE BENUTZER. Bis zum 22.12.2026 stand hier die Vorlage von Flutter
// mit G_APPLICATION_NON_UNIQUE: ein zweiter Klick im Menue startete ein zweites
// BitDM auf derselben Datenbank, das erste war danach tot, und was man dort
// schrieb, ging verloren.
//
// Jetzt meldet sich BitDM mit seiner Kennung am Sitzungsbus an. Ein zweiter
// Start findet den ersten, schickt ihm seine Startargumente und endet; HIER
// kommen sie an, immer im ersten Prozess. Ohne Sitzungsbus laeuft jeder Start
// fuer sich — dann haelt die Sperrdatei im Dart-Kern den zweiten an
// (lib/core/store/instanz_sperre.dart).
static int my_application_command_line(GApplication* application,
                                       GApplicationCommandLine* zeile) {
  MyApplication* self = MY_APPLICATION(application);
  int anzahl = 0;
  g_auto(GStrv) argumente =
      g_application_command_line_get_arguments(zeile, &anzahl);
  // Das erste Argument ist der Programmname.
  gchar** rest = anzahl > 0 ? argumente + 1 : argumente;
  if (self->fenster == nullptr) {
    g_strfreev(self->dart_entrypoint_arguments);
    self->dart_entrypoint_arguments = g_strdupv(rest);
  } else {
    einladung_kanal_nimm(self->einladung_kanal, rest);
  }
  g_application_activate(application);
  return 0;
}

// Implements GApplication::startup.
static void my_application_startup(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application startup.

  G_APPLICATION_CLASS(my_application_parent_class)->startup(application);
}

// Implements GApplication::shutdown.
static void my_application_shutdown(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application shutdown.

  G_APPLICATION_CLASS(my_application_parent_class)->shutdown(application);
}

// Implements GObject::dispose.
static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  g_clear_object(&self->datei_kanal);
  g_clear_object(&self->geheime_ablage);
  g_clear_object(&self->schluesselbund);
  g_clear_object(&self->fenster_kanal);
  g_clear_object(&self->einladung_kanal);
  g_clear_object(&self->update_kanal);
  if (self->fenster != nullptr) {
    g_object_remove_weak_pointer(G_OBJECT(self->fenster),
                                 reinterpret_cast<gpointer*>(&self->fenster));
    self->fenster = nullptr;
  }
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->command_line = my_application_command_line;
  G_APPLICATION_CLASS(klass)->startup = my_application_startup;
  G_APPLICATION_CLASS(klass)->shutdown = my_application_shutdown;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) {}

MyApplication* my_application_new() {
  // Set the program name to the application ID, which helps various systems
  // like GTK and desktop environments map this running application to its
  // corresponding .desktop file. This ensures better integration by allowing
  // the application to be recognized beyond its binary name.
  g_set_prgname(APPLICATION_ID);

  // Der Name fuer Menschen, zum Beispiel ueber dem Dateidialog. Dort stand
  // sonst "com.bitdm.bitdm".
  g_set_application_name("BitDM");

  return MY_APPLICATION(g_object_new(my_application_get_type(),
                                     "application-id", APPLICATION_ID, "flags",
                                     G_APPLICATION_HANDLES_COMMAND_LINE,
                                     nullptr));
}
