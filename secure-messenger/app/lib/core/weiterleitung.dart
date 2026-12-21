// weiterleitung.dart — was weitergeleitet werden darf und was nicht.
//
// EINE REGEL AN EINER STELLE. Das Nachrichtenmenue fragt sie, um den Eintrag
// "Weiterleiten" ueberhaupt zu zeigen, und AppState.leiteWeiter fragt sie
// unmittelbar vor dem Senden noch einmal — falls die Blase veraltet war.
//
// WAS HINAUSGEHT, ist immer eine NEUE Nachricht von mir: neue Kennung, neue
// Zeit, die Frist der Ziel-Unterhaltung, und nur der Vermerk "weitergeleitet"
// (Payload.weitergeleitet). Wer sie urspruenglich schrieb, reist nicht mit.

import 'models.dart';

/// Warum eine Nachricht nicht weitergeleitet werden kann.
enum Weiterleitsperre {
  /// Geloescht, eine Umfrage, eine Zahlungsanfrage oder ein Beleg: nichts,
  /// was als neue Nachricht von mir einen Sinn ergaebe. Eine weitergeleitete
  /// Zahlungsanfrage saehe aus, als wollte ICH das Geld.
  art,

  /// Eine Einmal-Ansicht: einmal ansehen, danach weg. Eine Weiterleitung
  /// waere genau die Kopie, die es nach dieser Zusage nicht geben darf.
  einmal,

  /// Die Nachricht loescht sich von selbst ([Message.verfaelltAm]). Eine
  /// Weiterleitung lebte nach der Frist weiter — beim neuen Empfaenger, der
  /// von der Frist nichts weiss.
  frist,

  /// Ein Teil der zwoelf Woerter fuer Vertrauenskontakte ("BITDM-TEIL-…",
  /// core/crypto/teilgeheimnis.dart). Er gehoert genau einer Person;
  /// weitergereicht schwaecht er den Schutz, fuer den er da ist.
  geheim,

  /// Ein Anhang, der noch nicht auf diesem Geraet liegt. Erst holen, dann
  /// geht es.
  nichtGeholt,

  /// Ein Anhang, dessen Datei hier nicht (mehr) liegt und sich auch nicht
  /// mehr holen laesst — abgelaufen, oder ein eigener ueber 50 MB, von dem
  /// keine Kopie blieb.
  nichtDa,
}

/// Wie ein Teil der zwoelf Woerter beginnt. So locker wie Teil.ausText liest:
/// Gross- und Kleinschreibung egal, Bindestrich, Leerzeichen oder Unterstrich
/// zwischen den Stuecken — und danach die Formatversion als Ziffer, damit ein
/// Satz wie "BitDM, Teil zwei" nicht gemeint ist.
final _teilAnfang = RegExp(r'BITDM[\s\-_]*TEIL[\s\-_]*\d', caseSensitive: false);

/// Loescht sich [m] von selbst? Beides zaehlt: der Verfall aus der Datenbank
/// (eigene wie empfangene) und die Frist, mit der eine eigene verfasst wurde.
///
/// AUCH FUER DEN CHAT-EXPORT (core/chat_export.dart): eine Kopie, die nach
/// der Frist weiterlebt, ist dort genauso falsch wie beim Weiterleiten.
bool verschwindetVonSelbst(Message m) =>
    m.verfaelltAm != null || (m.fristSekunden ?? 0) > 0;

/// Ist [m] ein Teil der zwoelf Woerter ("BITDM-TEIL-…")? Ein solcher Teil
/// reist immer als Text. Auch der Chat-Export laesst ihn weg.
bool istWoerterTeil(Message m) =>
    m.kind == MessageKind.text && _teilAnfang.hasMatch(m.text);

/// Darf [m] weitergeleitet werden? null heisst ja.
///
/// [anhang] ist der Eintrag zu einem Anhang, oder null, wenn keiner bekannt
/// ist (dann gilt der Anhang als nicht da — lieber kein Menuepunkt als einer,
/// der scheitert).
Weiterleitsperre? weiterleitsperre(Message m, AnhangEintrag? anhang) {
  if (m.widerrufen) return Weiterleitsperre.art;
  if (m.kind != MessageKind.text && m.kind != MessageKind.anhang) {
    return Weiterleitsperre.art;
  }
  // VOR allem anderen: eine Einmal-Ansicht bleibt gesperrt, gleich in
  // welchem Zustand ihre Datei gerade ist.
  if (anhang?.einmal ?? false) return Weiterleitsperre.einmal;
  if (verschwindetVonSelbst(m)) return Weiterleitsperre.frist;
  if (m.kind == MessageKind.text) {
    return istWoerterTeil(m) ? Weiterleitsperre.geheim : null;
  }
  if (anhang == null) return Weiterleitsperre.nichtDa;
  return switch (anhang.zustand) {
    AnhangZustand.da =>
      anhang.pfad == null ? Weiterleitsperre.nichtDa : null,
    AnhangZustand.angekuendigt ||
    AnhangZustand.laedt ||
    AnhangZustand.gescheitert =>
      Weiterleitsperre.nichtGeholt,
    AnhangZustand.weg => Weiterleitsperre.nichtDa,
    AnhangZustand.verbraucht => Weiterleitsperre.einmal,
  };
}
