// vorleseprogramm_lage_test.dart — die Lageabfrage eines Vorleseprogramms haelt
// BitDM unter Linux nicht an (F-006, 25.12.2026).
//
// Uebersetzt linux/runner/bedienungshilfen.cc mit einem kleinen Hauptprogramm.
// Es spielt nach, was Flutter und atk-bridge tun: eine Klasse FlViewAccessible,
// in die beim Einhaengen eine Abfrage eingetragen wird, die auf sich selbst
// wartet. Braucht keinen Bildschirm; ohne C++ oder GTK wird uebersprungen.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _haupt = r'''
#include "bedienungshilfen.h"
#include <string.h>

typedef AtkPlug FlViewAccessible;
typedef AtkPlugClass FlViewAccessibleClass;
static gint kinder(AtkObject*) { return 7; }
static void fl_view_accessible_init(FlViewAccessible*) {}
static void fl_view_accessible_class_init(FlViewAccessibleClass* k) {
  ATK_OBJECT_CLASS(k)->get_n_children = kinder;
}
static void eigene(AtkComponent*, gint* x, gint* y, gint* b, gint* h, AtkCoordType) {
  *x = 1; *y = 2; *b = 3; *h = 4;
}
static void eigene_init(AtkComponentIface* i) { i->get_extents = eigene; }
static GType art(bool neu) {
  GType t = g_type_register_static_simple(ATK_TYPE_PLUG, "FlViewAccessible",
      sizeof(FlViewAccessibleClass), (GClassInitFunc)fl_view_accessible_class_init,
      sizeof(FlViewAccessible), (GInstanceInitFunc)fl_view_accessible_init, (GTypeFlags)0);
  const GInterfaceInfo info = {(GInterfaceInitFunc)eigene_init, nullptr, nullptr};
  if (neu) g_type_add_interface_static(t, ATK_TYPE_COMPONENT, &info);
  return t;
}

// Die Ansicht im Fenster: sie kennt ihre Lage.
typedef AtkObject Ansicht;
typedef AtkObjectClass AnsichtClass;
static void ansicht_lage(AtkComponent*, gint* x, gint* y, gint* b, gint* h, AtkCoordType k) {
  *x = k == ATK_XY_SCREEN ? 100 : 5; *y = 20; *b = 300; *h = 400;
}
static void ansicht_komponente(AtkComponentIface* i) { i->get_extents = ansicht_lage; }
static void ansicht_init(Ansicht*) {}
static void ansicht_class_init(AnsichtClass*) {}
G_DEFINE_TYPE_WITH_CODE(Ansicht, ansicht, ATK_TYPE_OBJECT,
    G_IMPLEMENT_INTERFACE(ATK_TYPE_COMPONENT, ansicht_komponente))

static void wartet_auf_sich(AtkComponent*, gint*, gint*, gint*, gint*, AtkCoordType) {
  g_print("STEHT"); exit(3);
}
static void wartet_ort(AtkComponent*, gint*, gint*, AtkCoordType) { g_print("STEHT"); exit(3); }
static void wartet_groesse(AtkComponent*, gint*, gint*) { g_print("STEHT"); exit(3); }

int main(int anzahl, char** worte) {
  const bool neu = anzahl > 1 && strcmp(worte[1], "neu") == 0;
  const GType t = art(neu);
  AtkObject* ansicht = ATK_OBJECT(g_object_new(ansicht_get_type(), nullptr));
  bedienungshilfen_richte_ein(ansicht);
  AtkObject* plug = ATK_OBJECT(g_object_new(t, nullptr));
  if (!neu) {
    // So macht es atk-bridge (impl_Embedded in socket-adaptor.c).
    AtkComponentIface* i = ATK_COMPONENT_GET_IFACE(plug);
    i->get_extents = wartet_auf_sich;
    i->get_position = wartet_ort;
    i->get_size = wartet_groesse;
  }
  const int n = atk_object_get_n_accessible_children(plug);
  int x, y, b, h;
  atk_component_get_extents(ATK_COMPONENT(plug), &x, &y, &b, &h, ATK_XY_SCREEN);
  g_print("%d: %d %d %d %d", n, x, y, b, h);
  if (neu) return 0;
  G_GNUC_BEGIN_IGNORE_DEPRECATIONS
  atk_component_get_position(ATK_COMPONENT(plug), &x, &y, ATK_XY_WINDOW);
  atk_component_get_size(ATK_COMPONENT(plug), &b, &h);
  G_GNUC_END_IGNORE_DEPRECATIONS
  g_print(", %d %d %d %d", x, y, b, h);
  g_object_unref(ansicht);
  atk_component_get_extents(ATK_COMPONENT(plug), &x, &y, &b, &h, ATK_XY_SCREEN);
  g_print(", %d", x);
}
''';

void main() {
  late Directory ordner;
  String? programm;

  setUpAll(() {
    ordner = Directory.systemTemp.createTempSync('bitdm_vorlesen');
    if (!Platform.isLinux) return;
    ProcessResult flags;
    try {
      flags = Process.runSync('pkg-config', ['--cflags', '--libs', 'gtk+-3.0']);
    } on ProcessException {
      return;
    }
    if (flags.exitCode != 0) return;
    File('${ordner.path}/haupt.cc').writeAsStringSync(_haupt);
    for (final cxx in ['c++', 'g++', 'clang++']) {
      try {
        final r = Process.runSync(cxx, [
          '-std=c++14', '-Wall', '-Werror', '-Ilinux/runner', //
          'linux/runner/bedienungshilfen.cc', '${ordner.path}/haupt.cc',
          '-o', '${ordner.path}/probe',
          ...(flags.stdout as String).trim().split(RegExp(r'\s+')),
        ]);
        if (r.exitCode != 0) fail('${r.stderr}');
        programm = '${ordner.path}/probe';
        return;
      } on ProcessException {
        // Den naechsten versuchen.
      }
    }
  });
  tearDownAll(() => ordner.deleteSync(recursive: true));

  String? lauf(String wort) {
    if (programm == null) {
      markTestSkipped('kein Linux mit C++ und GTK');
      return null;
    }
    return Process.runSync(programm!, [wort]).stdout as String;
  }

  test('DIE LAGE KOMMT VOM FENSTER und nicht ueber den Meldungsbus', () {
    final aus = lauf('alt');
    if (aus != null) expect(aus, '7: 100 20 300 400, 5 20 300 400, -1');
  });

  test('ein Flutter mit eigener Lageabfrage bleibt, wie es ist', () {
    final aus = lauf('neu');
    if (aus != null) expect(aus, '7: 1 2 3 4');
  });

  test('die Ansicht wird beim Start angemeldet', () {
    final quelle = File('linux/runner/my_application.cc').readAsStringSync();
    expect(quelle, matches(RegExp(r'fl_view_new\(project\);[^}]*bedienungshilfen_richte_ein\(\s*gtk_widget_get_accessible')));
  });
}
