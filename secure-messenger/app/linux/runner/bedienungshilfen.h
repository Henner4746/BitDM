#ifndef RUNNER_BEDIENUNGSHILFEN_H_
#define RUNNER_BEDIENUNGSHILFEN_H_

#include <gtk/gtk.h>

// Verhindert, dass BitDM steht, sobald ein Vorleseprogramm nach der Lage eines
// Knopfes fragt. Gleich nach fl_view_new rufen, einmal je Lauf; warum, steht in
// bedienungshilfen.cc. [ansicht] ist gtk_widget_get_accessible der FlView.
void bedienungshilfen_richte_ein(AtkObject* ansicht);

#endif  // RUNNER_BEDIENUNGSHILFEN_H_
