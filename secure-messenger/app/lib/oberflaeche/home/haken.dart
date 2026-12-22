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
  Widget _hakenZeichen(Message m, {required bool nichtDa}) {
    final gelesen = !nichtDa && m.status == MessageStatus.read;
    final (zeichen, ansage) = nichtDa
        ? ('!', 'n_rest.standNichtDa')
        : switch (m.status) {
            MessageStatus.sending => ('◷', 'n_rest.standWartet'),
            MessageStatus.sent => ('✓', 'n_rest.standGesendet'),
            MessageStatus.delivered => ('✓✓', 'n_rest.standZugestellt'),
            MessageStatus.read => ('✓✓', 'n_rest.standGelesen'),
            MessageStatus.failed => ('!', 'n_rest.standNichtDa'),
          };
    final text = Text(zeichen,
        semanticsLabel: t(ansage),
        style: mono(size: 9.5, color: gelesen ? p.bg : p.dim));
    if (!gelesen) return text;
    return Container(
      key: ValueKey('gelesen-${m.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
          color: p.accLight, borderRadius: BorderRadius.circular(3)),
      child: text,
    );
  }
}
