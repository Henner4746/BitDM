#ifndef RUNNER_SCHLUESSELBUND_H_
#define RUNNER_SCHLUESSELBUND_H_

#include <flutter_linux/flutter_linux.h>

// Der Kanal "bitdm/schluesselbund": entfernt den Eintrag von BitDM aus dem
// Schluesselbund, ohne den Hauptfaden anzuhalten. Siehe schluesselbund.cc.
FlMethodChannel* schluesselbund_neu(FlBinaryMessenger* messenger);

#endif  // RUNNER_SCHLUESSELBUND_H_
