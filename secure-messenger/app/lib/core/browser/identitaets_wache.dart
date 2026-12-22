// identitaets_wache.dart — ueberlebt die Identitaet diesen Browser-Tab?
//
// Ohne App-Passwort liegt sie nur im Arbeitsspeicher (main.dart, `basis:`):
// Neuladen, Schliessen oder zweimal "Zurueck" kosten sie. Bis 22.12.2026 fragte
// im Moment des Verlassens niemand nach. Mit App-Passwort bleibt sie im
// Speicher des Browsers — und den darf er wegraeumen, solange ihn niemand
// bittet, es zu lassen (navigator.storage.persist).
//
// Hier steht nur, WANN; das Tun kommt von aussen (main.dart gibt die Wege aus
// browser_zugang_web.dart herein). So laesst es sich ohne Browser pruefen.

class IdentitaetsWache {
  IdentitaetsWache({required this.nurImTab, required this.behalten});

  /// Ob es die Identitaet nur in diesem Tab gibt. Gerufen bei jedem Wechsel.
  final void Function(bool nurImTab) nurImTab;

  /// Den Browser bitten, die Daten zu behalten. [eingerichtet]: das
  /// App-Passwort wurde gerade erst festgelegt, sonst war es beim Start da.
  final void Function({required bool eingerichtet}) behalten;

  bool? _nurImTab;
  bool? _bleibt;

  /// Nach jeder Aenderung des Zustands rufen.
  void pruefe({
    required bool bereit,
    required bool hatIdentitaet,
    required bool hatPasswort,
  }) {
    // Vor dem Ende des Starts steht noch nicht fest, was es gibt.
    if (!bereit) return;
    final nur = hatIdentitaet && !hatPasswort;
    if (nur != _nurImTab) {
      _nurImTab = nur;
      nurImTab(nur);
    }
    final bleibt = hatIdentitaet && hatPasswort;
    if (bleibt && _bleibt != true) behalten(eingerichtet: _bleibt == false);
    _bleibt = bleibt;
  }
}
