// haken.dart — das Zeichen hinter der Uhrzeit einer eigenen Nachricht.
//
// Teil von home.dart (part), gerufen von nachricht.dart.
//
// GELESEN IST NICHT NUR EINE ANDERE FARBE. Bis 22.12.2026 waren zugestellt und
// gelesen dieselben zwei Haken, einmal grau, einmal farbig. Wer Farben schlecht
// unterscheidet oder ein Thema mit blasser Farbe hat, sah keinen Unterschied,
// und beim Vorlesen gab es gar keinen. Jetzt stehen die gelesenen in einem
// gefuellten Feld, und jede Stufe hat einen Namen.
part of '../home.dart';

extension _Haken on _HomeState {
  (String, String) _haken(Message m, {required bool nichtDa}) => nichtDa
      ? ('!', 'n_rest.standNichtDa')
      : switch (m.status) {
          MessageStatus.sending => ('◷', 'n_rest.standWartet'),
          MessageStatus.sent => ('✓', 'n_rest.standGesendet'),
          MessageStatus.delivered => ('✓✓', 'n_rest.standZugestellt'),
          MessageStatus.read => ('✓✓', 'n_rest.standGelesen'),
          MessageStatus.failed => ('!', 'n_rest.standNichtDa'),
        };

  /// Der Stand in Worten.
  String _hakenAnsage(Message m, {required bool nichtDa}) =>
      t(_haken(m, nichtDa: nichtDa).$2);

  Widget _hakenZeichen(Message m, {required bool nichtDa}) {
    final gelesen = !nichtDa && m.status == MessageStatus.read;
    // IN "LIQUID GLASS" UND "MATERIAL" STEHT ES ALS WORT DA, wie in den Nachrichten von Apple
    // und Google.
    if (_eigeneForm) {
      final wartet = !nichtDa && m.status == MessageStatus.sending;
      return KeyedSubtree(
        key: gelesen ? ValueKey('gelesen-${m.id}') : null,
        child: wartet
            ? Semantics(
                label: _hakenAnsage(m, nichtDa: nichtDa),
                child: Zeichen('clock', groesse: 9, gewicht: Gewicht.mittel, farbe: p.dim))
            : Text(_hakenAnsage(m, nichtDa: nichtDa),
                style: mono(
                    size: 9.5,
                    weight: gelesen ? FontWeight.w600 : FontWeight.w400,
                    color: p.dim)),
      );
    }
    final text = Text(_haken(m, nichtDa: nichtDa).$1,
        semanticsLabel: _hakenAnsage(m, nichtDa: nichtDa),
        style: mono(size: 9.5, color: gelesen ? p.bg : p.dim));
    if (!gelesen) return text;
    return Container(
      key: ValueKey('gelesen-${m.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 3),
      decoration: _deko(
          color: p.accLight, borderRadius: BorderRadius.circular(3)),
      child: text,
    );
  }
}
