// Einladungstext fuer "Freund einladen" (Erstnutzer-Paket, Dezember 2026).
//
// Ein fertiger Text, den der Mensch selbst weitergibt: Teilen-Dialog
// (Android), Zwischenablage oder E-Mail-Entwurf. Nichts davon geht von selbst
// irgendwohin. In den Text kommt nur ein Satz und der Einladungslink.
import 'einladung.dart';
import '../data.dart';

/// Der Einladungstext fuer [id] in der Sprache [lang] ('de' oder 'en').
String einladungsText(String id, String lang) =>
    textFuer(lang, 'freund_einladen.text', telefon: true)
        .replaceAll('{link}', einladungsLink(id));

/// Der Betreff des E-Mail-Entwurfs.
String einladungsBetreff(String lang) =>
    textFuer(lang, 'freund_einladen.betreff', telefon: true);

/// Ein mailto-Link nur mit Betreff und Text, ohne Empfaenger. Prozent-
/// codiert von Hand: Uri(queryParameters:) macht aus Leerzeichen ein '+',
/// das Mailprogramme woertlich uebernehmen.
Uri einladungsMailto(String id, String lang) => Uri.parse(
    'mailto:?subject=${Uri.encodeComponent(einladungsBetreff(lang))}'
    '&body=${Uri.encodeComponent(einladungsText(id, lang))}');
