// fenster_fokus.dart — ob das Fenster unter Linux den Fokus hat.
//
// WARUM NICHT FLUTTER ALLEIN: dessen Meldung haengt daran, dass der
// Fensterverwalter `_NET_WM_STATE_FOCUSED` setzt. Openbox tut das nicht
// (LXDE und LXQt nehmen es), und dann
//
//   * kam nie `inactive`: ein Fenster hinter dem Browser zaehlte als
//     angesehen, eine neue Nachricht meldete sich nicht und galt als gelesen;
//   * kam nach dem Verkleinern nie `resumed`: die App hielt sich weiter fuer
//     weggelegt, obwohl man davor sass.
//
// window_manager fragt GTK selbst (focus-in/focus-out), und das stimmt
// ueberall. NUR LINUX: unter Windows meldet Flutter den Wechsel zuverlaessig,
// und ein zweiter Weg waere dort nur eine zweite Fehlerquelle.
export 'fenster_fokus_web.dart' if (dart.library.io) 'fenster_fokus_native.dart';
