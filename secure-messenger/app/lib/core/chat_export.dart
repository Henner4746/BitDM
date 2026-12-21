// chat_export.dart — einen Chat als lesbare Datei aufschreiben (Text oder HTML).
//
// REINE FORMATIERUNG, ohne Dateien und ohne Oberflaeche: die Funktionen
// bekommen die Nachrichten und fertige Texte und geben eine Zeichenkette
// zurueck. So ist das Format ohne Geraet pruefbar (test/core/chat_export_test.dart).
//
// WAS DRIN IST: Datum, Uhrzeit, Absender, Text. Anhaenge nur als Dateiname —
// die Datei selbst geht nie in den Export. Umfragen, Zahlungen und Belege
// stehen als kurzer Vermerk; ihre Rohdaten (JSON, Adressen, Betraege) bleiben
// draussen.
//
// WAS NICHT DRIN IST: Einmal-Ansichten (auch die schon angesehenen), Nachrichten,
// die noch geplant und nicht gesendet sind, Nachrichten mit Loeschfrist und
// Teile der zwoelf Woerter ("BITDM-TEIL-…"). Dieselbe Regel wie beim
// Weiterleiten (core/weiterleitung.dart) und bei der Sicherung (dort nur
// `expires_at IS NULL`): wer "loescht sich nach einer Stunde" einstellt, meint
// auch "nicht in einer Datei auf dem Rechner", und ein Teil der Woerter
// gehoert genau einer Person. Fuer alle geloeschte Nachrichten stehen nur als
// Vermerk da, ihr Inhalt ist ohnehin weg.
//
// DIE DATEI IST NICHT VERSCHLUESSELT. Das sagt die Oberflaeche VOR dem Export
// und der Kopf der Datei noch einmal.

import 'models.dart';
import 'weiterleitung.dart';

/// Die Texte, die in der Datei vorkommen, in der Sprache der App. Die
/// Oberflaeche fuellt sie aus der Textdatei; hier stehen keine Woerter fest.
class ChatExportTexte {
  const ChatExportTexte({
    required this.kopf,
    required this.exportiertAm,
    required this.hinweis,
    required this.ohneEinmal,
    required this.ich,
    required this.anhang,
    required this.umfrage,
    required this.zahlung,
    required this.geloescht,
    required this.leer,
  });

  /// "BitDM-Chat mit {name}"
  final String kopf;

  /// "Exportiert am {zeit}"
  final String exportiertAm;

  /// Der Hinweis, dass die Datei nicht verschluesselt ist.
  final String hinweis;

  /// Der Hinweis, was fehlt: Einmal-Ansichten, Nachrichten mit Loeschfrist
  /// und Teile der zwoelf Woerter.
  final String ohneEinmal;

  final String ich;

  /// Vor dem Dateinamen eines Anhangs, z. B. "Anhang".
  final String anhang;
  final String umfrage;
  final String zahlung;
  final String geloescht;

  /// Wenn nichts zu exportieren war.
  final String leer;
}

class ChatExport {
  const ChatExport._();

  /// Welche Nachrichten in den Export kommen, in der Reihenfolge von [alle].
  ///
  /// [anhaenge] ist die Karte der Anhaenge dieses Chats (Nachrichtenkennung →
  /// Eintrag). Eine Einmal-Ansicht fliegt raus, egal in welchem Zustand.
  /// Ebenso jede Nachricht, die sich von selbst loescht, und jeder Teil der
  /// zwoelf Woerter (siehe Kopf dieser Datei).
  static List<Message> auswahl(
    List<Message> alle,
    Map<String, AnhangEintrag> anhaenge, {
    required DateTime jetzt,
  }) {
    return [
      for (final m in alle)
        if (!(anhaenge[m.id]?.einmal ?? false) &&
            !(m.geplantFuer != null && m.geplantFuer!.isAfter(jetzt)) &&
            !verschwindetVonSelbst(m) &&
            !istWoerterTeil(m))
          m,
    ];
  }

  /// Die Zeile hinter dem Absender: der Text oder ein Vermerk.
  static String inhalt(Message m, ChatExportTexte t) {
    if (m.widerrufen) return '[${t.geloescht}]';
    switch (m.kind) {
      case MessageKind.text:
        return m.text;
      case MessageKind.anhang:
        return '[${t.anhang}] ${m.text}';
      case MessageKind.umfrage:
        final u = Umfrage.lies(m.text);
        return u == null ? '[${t.umfrage}]' : '[${t.umfrage}] ${u.frage}';
      case MessageKind.zahlung:
      case MessageKind.zahlungsbeleg:
        return '[${t.zahlung}]';
    }
  }

  static String _zwei(int n) => n.toString().padLeft(2, '0');

  /// "2026-12-20" in der Ortszeit.
  static String datum(DateTime z) {
    final l = z.toLocal();
    return '${l.year.toString().padLeft(4, '0')}-${_zwei(l.month)}-${_zwei(l.day)}';
  }

  /// "14:03" in der Ortszeit.
  static String uhrzeit(DateTime z) {
    final l = z.toLocal();
    return '${_zwei(l.hour)}:${_zwei(l.minute)}';
  }

  /// "2026-12-20 14:03"
  static String zeitpunkt(DateTime z) => '${datum(z)} ${uhrzeit(z)}';

  /// Der Text-Export. [absender] liefert den Namen zu einer Nachricht
  /// (eigene: "Ich"; fremde: Spitzname oder Kurz-ID).
  static String alsText({
    required List<Message> nachrichten,
    required String Function(Message) absender,
    required ChatExportTexte texte,
    required DateTime exportiertAm,
  }) {
    final b = StringBuffer()
      ..writeln(texte.kopf)
      ..writeln(texte.exportiertAm.replaceAll('{zeit}', zeitpunkt(exportiertAm)))
      ..writeln()
      ..writeln(texte.hinweis)
      ..writeln(texte.ohneEinmal)
      ..writeln('-' * 40)
      ..writeln();
    if (nachrichten.isEmpty) b.writeln(texte.leer);
    for (final m in nachrichten) {
      final kopf = '[${zeitpunkt(m.timestamp)}] ${absender(m)}: ';
      final zeilen = inhalt(m, texte).replaceAll('\r\n', '\n').split('\n');
      b.writeln('$kopf${zeilen.first}');
      // Folgezeilen eingerueckt, damit jeder Eintrag als ein Block lesbar bleibt.
      for (final z in zeilen.skip(1)) {
        b.writeln('    $z');
      }
    }
    return b.toString();
  }

  static String _h(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&#39;');

  /// Der HTML-Export: eine einzelne Datei ohne Skripte, Bilder oder
  /// Fremdadressen — nur Text und ein wenig Gestaltung. Alles Fremde ist
  /// maskiert.
  static String alsHtml({
    required List<Message> nachrichten,
    required String Function(Message) absender,
    required ChatExportTexte texte,
    required DateTime exportiertAm,
    required String sprache,
  }) {
    final b = StringBuffer()
      ..writeln('<!DOCTYPE html>')
      ..writeln('<html lang="${_h(sprache)}">')
      ..writeln('<head>')
      ..writeln('<meta charset="utf-8">')
      ..writeln('<meta name="viewport" content="width=device-width, initial-scale=1">')
      ..writeln('<title>${_h(texte.kopf)}</title>')
      ..writeln('<style>')
      ..writeln('body{font-family:sans-serif;max-width:46rem;margin:1.5rem auto;padding:0 1rem;line-height:1.45}')
      ..writeln('.hinweis{border:2px solid #b00020;padding:.6rem .8rem;margin:1rem 0;font-weight:bold}')
      ..writeln('.m{margin:.6rem 0;white-space:pre-wrap;overflow-wrap:anywhere}')
      ..writeln('.z{color:#555;font-size:.85em}')
      ..writeln('.a{font-weight:bold}')
      ..writeln('</style>')
      ..writeln('</head>')
      ..writeln('<body>')
      ..writeln('<h1>${_h(texte.kopf)}</h1>')
      ..writeln('<p>${_h(texte.exportiertAm.replaceAll('{zeit}', zeitpunkt(exportiertAm)))}</p>')
      ..writeln('<p class="hinweis">${_h(texte.hinweis)}</p>')
      ..writeln('<p>${_h(texte.ohneEinmal)}</p>')
      ..writeln('<hr>');
    if (nachrichten.isEmpty) b.writeln('<p>${_h(texte.leer)}</p>');
    for (final m in nachrichten) {
      b.writeln('<div class="m"><span class="z">${_h(zeitpunkt(m.timestamp))}</span> '
          '<span class="a">${_h(absender(m))}</span>: ${_h(inhalt(m, texte))}</div>');
    }
    b
      ..writeln('</body>')
      ..writeln('</html>');
    return b.toString();
  }

  /// Ein Dateiname aus dem Chatnamen und dem Tag: nur a–z, 0–9 und Bindestrich,
  /// damit er auf jedem Dateisystem geht.
  static String dateiname(String titel, DateTime tag, {required bool html}) {
    var slug = titel
        .toLowerCase()
        .replaceAll('ä', 'ae')
        .replaceAll('ö', 'oe')
        .replaceAll('ü', 'ue')
        .replaceAll('ß', 'ss')
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    if (slug.length > 30) slug = slug.substring(0, 30).replaceAll(RegExp(r'-+$'), '');
    if (slug.isEmpty) slug = 'chat';
    return 'bitdm-chat-$slug-${datum(tag)}.${html ? 'html' : 'txt'}';
  }
}
