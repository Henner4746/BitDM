// meldung.dart — Missbrauch melden: Gruende, Meldetext, Mail-Link.
//
// Erstnutzer-Paket "melden" (Dezember 2026), Pflicht fuer die
// winget-Richtlinie 2.12: wer belaestigt, betrogen oder mit illegalen
// Inhalten beschickt wird, braucht einen Weg, das zu melden.
//
// WAS HINAUSGEHT, BESTIMMT DER MENSCH. BitDM kann keine Nachricht lesen —
// weder das Relay noch wir. Eine Meldung enthaelt deshalb nur die gemeldete
// ID, den Grund und GENAU die Nachrichten, die der Meldende selbst angehakt
// hat, im Klartext. Ab Werk ist keine angehakt.
//
// DIE APP SCHICKT NICHTS SELBST. Der Text geht als mailto-Link an das
// Mailprogramm des Menschen; abschicken muss er dort selbst. Klappt das
// nicht, kommt der Text in die Zwischenablage (lib/oberflaeche/home/melden.dart).
//
// REINES DART (kein Flutter), damit der Aufbau des Textes ohne Oberflaeche
// pruefbar ist (test/core/meldung_test.dart).

import 'crypto/address.dart';

/// Wohin Meldungen gehen.
const meldeAdresse = 'kontakt@bitdm.net';

/// Der Betreff jeder Meldung. Fest und in beiden Sprachen gleich, damit sich
/// Meldungen im Postfach finden lassen.
const meldeBetreff = 'BitDM-Meldung';

/// Hoechstlaenge des ganzen mailto-Links.
///
/// Windows reicht Links an ShellExecute weiter, und manche Mailprogramme
/// schneiden lange mailto-Links still ab. Eine abgeschnittene Meldung waere
/// schlimmer als keine: Wer laenger wird, bekommt den Text in die
/// Zwischenablage und eine Mail mit dem Hinweis, ihn einzufuegen.
const meldeLinkGrenze = 1800;

/// Warum jemand meldet. Die Reihenfolge ist die im Meldeblatt.
enum MeldeGrund {
  belaestigung,
  betrug,
  illegal,
  sonstiges;

  /// Der Textschluessel des Namens (lib/texte/melden.dart).
  String get textSchluessel => 'melden.grund.$name';
}

/// Eine Nachricht, die der Meldende selbst zum Mitschicken angehakt hat.
class MeldeNachricht {
  const MeldeNachricht(
      {required this.zeit, required this.vonMir, required this.text});

  /// Wann sie geschrieben wurde.
  final DateTime zeit;

  /// Ob der Meldende sie selbst geschrieben hat.
  final bool vonMir;

  /// Was in ihr steht, so wie es in der Unterhaltung zu lesen ist.
  final String text;
}

/// Der Meldetext: Betreff, gemeldete ID und Grund — und, nur wenn der Mensch
/// welche angehakt hat, [nachrichten] in der gegebenen Reihenfolge.
///
/// [t] liefert die Beschriftungen in der Sprache der App (textFuer).
String meldeText({
  required String Function(String k) t,
  required String id,
  required MeldeGrund grund,
  List<MeldeNachricht> nachrichten = const [],
}) {
  final b = StringBuffer()
    ..writeln(meldeBetreff)
    ..writeln('${t('melden.text.id')}: ${BitdmAddress.format(id).toUpperCase()}')
    ..writeln('${t('melden.text.grund')}: ${t(grund.textSchluessel)}');
  if (nachrichten.isNotEmpty) {
    b
      ..writeln()
      ..writeln('${t('melden.text.nachrichten')}:');
    for (final n in nachrichten) {
      final wer = n.vonMir ? t('melden.text.ich') : t('melden.text.gemeldet');
      // Mehrzeiliges eingerueckt: sonst saehe die zweite Zeile einer
      // Nachricht aus wie der Anfang einer neuen.
      final inhalt = n.text.replaceAll('\r\n', '\n').replaceAll('\n', '\n    ');
      b.writeln('[${_utcZeit(n.zeit)}] $wer: $inhalt');
    }
  }
  return b.toString().trimRight();
}

/// Der mailto-Link an [meldeAdresse] mit [text] als Inhalt.
///
/// LEERZEICHEN ALS %20, NICHT ALS '+'. `Uri(queryParameters: …)` schreibt
/// '+', und viele Mailprogramme zeigen das genau so an. Zeilenumbrueche als
/// CRLF, wie RFC 6068 es fuer mailto verlangt.
Uri meldeMailLink(String text) {
  final inhalt = text.replaceAll('\r\n', '\n').replaceAll('\n', '\r\n');
  return Uri.parse('mailto:$meldeAdresse'
      '?subject=${Uri.encodeComponent(meldeBetreff)}'
      '&body=${Uri.encodeComponent(inhalt)}');
}

/// Ob [link] kurz genug ist, um ihn ungekuerzt weiterzugeben.
bool meldeLinkPasst(Uri link) => link.toString().length <= meldeLinkGrenze;

/// Zeit in UTC, minutengenau: "2026-12-20 14:03 UTC". UTC, weil der Empfaenger
/// die Zeitzone des Meldenden nicht kennt.
String _utcZeit(DateTime zeit) {
  final u = zeit.toUtc();
  String zwei(int z) => z.toString().padLeft(2, '0');
  return '${u.year}-${zwei(u.month)}-${zwei(u.day)} '
      '${zwei(u.hour)}:${zwei(u.minute)} UTC';
}
