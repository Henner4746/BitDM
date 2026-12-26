// dateien.dart — eine Datei aussuchen und eine empfangene oeffnen.
//
// Duenne Dart-Seite zum Kanal in DateiKanal.kt. Die Begruendungen fuer das
// WIE stehen dort; hier steht das WARUM DIESER WEG.
//
// ═══════════════════════════════════ WARUM EIN EIGENER KANAL UND KEIN PAKET
//
// Es gibt Pakete dafuer (file_picker, file_selector). Beide liefern am Ende
// dasselbe: einen Pfad. Dagegen sprechen drei Dinge, die in diesem Projekt
// schon einmal Geld gekostet haben:
//
//   * Jede Abhaengigkeit ist Angriffsflaeche. google_fonts flog raus, weil es
//     zur Laufzeit nachlud; sqlite3mc ist gepinnt, weil F-Droid
//     reproduzierbare Bauten verlangt.
//   * Die App HAT schon einen Kanal (MainActivity.kt, fuer Teilen und
//     App-Oeffnen). Ein zweiter ist kein Fremdkoerper, sondern dieselbe
//     Technik noch einmal.
//   * Der eigentliche Grund: DREI GIGABYTE DUERFEN NICHT KOPIERT WERDEN.
//     Pakete geben in der Regel einen Pfad in den App-Zwischenspeicher
//     zurueck — sie kopieren also. Bei 3 GB heisst das 3 GB doppelt auf einem
//     Telefon, plus die Zeit dafuer. Der eigene Kanal reicht stattdessen
//     einen Zugang auf die ORIGINALDATEI durch.
//
// ═══════════════════════════════════════════════ UND AM PC (seit 17.10.2026)
//
// Derselbe Kanal, gebaut in den Startprogrammen: windows/runner/
// datei_kanal.cpp und linux/runner/datei_kanal.cc, seit 24.12.2026 auch
// macos/Runner/DateiKanal.swift und ios/Runner/DateiKanal.swift. Bis dahin gab es ihn dort
// nicht, und "Datei anhaengen" war am PC ein Knopf, der nichts tat. Im
// Browser gibt es ihn weiterhin nicht — dort ist der Menuepunkt abgeschaltet
// und sagt, warum ([DateiWahl.auswahlFehlt]).

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// Eine ausgewaehlte Datei — und der Zettel, mit dem man sie wieder loslaesst.
class GewaehlteDatei {
  const GewaehlteDatei({
    required this.pfad,
    required this.name,
    required this.groesse,
    required this.zettel,
    required this.kopiert,
  });

  /// Ein Pfad, den dart:io lesen kann.
  final String pfad;

  /// Wie die Datei heisst — aus dem Dokument, nicht aus dem Pfad. Der Pfad
  /// ist bei Android-Dokumenten eine Nummer und kein Name.
  final String name;

  final int groesse;

  /// Womit der Zugang wieder freigegeben wird. MUSS nach dem Senden an
  /// [Dateien.gibFrei] — sonst bleibt eine Dateikennung offen, und davon hat
  /// ein Prozess nur eine begrenzte Zahl.
  final String zettel;

  /// Ob die Datei fuer diesen Zugriff KOPIERT werden musste.
  ///
  /// Der Regelfall ist false: der Kanal reicht die Originaldatei durch. Bei
  /// Anbietern, die keine echte Datei liefern (Cloud-Speicher), geht das
  /// nicht — dann liegt eine Kopie im Zwischenspeicher, und die Oberflaeche
  /// darf ruhig wissen, dass gerade doppelt so viel Platz belegt ist.
  final bool kopiert;

  File get datei => File(pfad);
}

/// Mehrere ausgewaehlte Dateien auf einmal (Fotos), siehe
/// [DateiWahl.waehlenMehrere].
///
/// JEDE von ihnen hat ihren eigenen Zettel und muss an [DateiWahl.gibFrei] —
/// auch die, die am Ende nicht gesendet werden.
class MehrereGewaehlt {
  const MehrereGewaehlt(this.dateien, {this.ausgelassen = 0, this.zuViele = 0});

  final List<GewaehlteDatei> dateien;

  /// Gewaehlt, aber nicht zu oeffnen — etwa weil sie nur in der Cloud liegen
  /// (siehe DateiKanal.kt, "DER FALL, DER NICHT GEHT"). Fehlen in [dateien].
  final int ausgelassen;

  /// Ueber die Hoechstzahl hinaus gewaehlt und deshalb gar nicht erst
  /// geoeffnet. Fehlen in [dateien].
  final int zuViele;
}

/// Woher eine Datei kommt und wohin eine geht.
///
/// EINE SCHNITTSTELLE UND KEINE STATISCHE KLASSE, damit sich das Ganze
/// austauschen laesst. Der Grund ist das Testen ohne Menschen:
///
/// Der Auswahldialog gehoert ANDROID, nicht BitDM. Ihn in einem Testlauf per
/// uiautomator nachzuklicken hiesse, gegen eine fremde Oberflaeche zu testen,
/// die sich mit jeder Android-Fassung und jedem Hersteller aendert — und
/// wenn sie sich aendert, wird der Test rot, ohne dass an BitDM etwas kaputt
/// ist. Das ist die schlechteste Sorte Test: einer, der aus dem falschen
/// Grund ausschlaegt.
///
/// Was BitDM gehoert, faengt DAHINTER an: bei "der Nutzer hat eine Datei mit
/// diesem Pfad, diesem Namen und dieser Groesse gewaehlt". Genau das laesst
/// sich hier einsetzen, und dann laeuft der ganze Anhang-Weg auf einem
/// Emulator durch, ohne dass jemand tippt.
///
/// Der Dialog selbst wird EINMAL von Hand geprueft, nicht bei jedem Lauf.
abstract class DateiWahl {
  const DateiWahl();

  Future<GewaehlteDatei?> waehlen();

  /// Mehrere Dateien auf einmal, fuer Fotos. Null, wenn abgebrochen wurde.
  ///
  /// [nurBilder]: der Dialog zeigt nur Bilder, wo er das kann. [hoechstens]:
  /// mehr werden nicht geoeffnet (siehe [MehrereGewaehlt.zuViele]).
  ///
  /// Mit Rumpf: wo es keine Mehrfachauswahl gibt (Attrappen in Tests), wird
  /// eine einzelne Datei gewaehlt — der Weg danach ist derselbe.
  Future<MehrereGewaehlt?> waehlenMehrere(
      {bool nurBilder = false, int hoechstens = 30}) async {
    final eine = await waehlen();
    return eine == null ? null : MehrereGewaehlt([eine]);
  }

  /// Null, wenn [waehlen] hier einen Dialog zeigen kann — sonst der Grund,
  /// als Schluessel fuer die Oberflaeche: 'anhangWeb' im Browser,
  /// 'anhangKeinDialog' auf einer Plattform ohne Kanal. Wo nicht, ist "Datei
  /// anhaengen" abgeschaltet und sagt, warum, statt auf Druck still nichts zu
  /// tun. Mit Rumpf: Attrappen in Tests bleiben unveraendert gueltig.
  String? get auswahlFehlt => null;

  Future<void> gibFrei(String zettel);
  Future<bool> oeffne(String pfad, {String? name});

  /// Legt die Datei [quelle] unter dem Vorschlag [name] dort ab, wo der
  /// Nutzer es waehlt. Rueckgabe: eine Beschreibung des Orts, oder null, wenn
  /// abgebrochen wurde.
  ///
  /// Mit Rumpf statt abstrakt: Attrappen in Tests, die davon nichts wissen,
  /// bleiben so unveraendert gueltig.
  Future<String?> speichere(String quelle, String name) async => null;

  /// Wie [speichere], fuer eine SICHERUNG: sagt dazu, ob sie nachweislich ganz
  /// angekommen ist. In einem Cloud-Ordner laesst sich das nicht immer
  /// nachlesen, und gerade hier darf "Gespeichert" nicht zu viel versprechen.
  Future<({String wo, bool geprueft})?> speichereSicherung(
      String quelle, String name) async {
    final wo = await speichere(quelle, name);
    return wo == null ? null : (wo: wo, geprueft: true);
  }

  /// Wie [speichere], fuer eine Datei, die von der GEGENSTELLE kam: am PC mit
  /// der Markierung "aus dem Internet" (Windows), damit ein Programm darin
  /// nicht ohne Rueckfrage startet.
  Future<String?> speichereAnhang(String quelle, String name) => speichere(quelle, name);

  /// Ob [oeffne] eine Datei wirklich an ein anderes Programm gibt. Im Browser
  /// nicht: dort bleibt nur Speichern, und einen Knopf "Oeffnen" gibt es dann
  /// nicht ein zweites Mal dafuer.
  bool get oeffnetFremdes => true;

  /// Ob es hier ein Teilen-Menue gibt (Android und iPhone).
  bool get teilenGeht => false;

  /// Reicht die Datei [pfad] ueber das Teilen-Menue weiter. False, wenn keine
  /// App sie nimmt.
  Future<bool> teile(String pfad, {String? name}) async => false;

  /// Ob [oeffne] und [teile] selbst eine Kopie anlegen und sie wegraeumen, sobald sie
  /// ausgedient hat (iPhone). Dann braucht unsere nicht liegen zu bleiben.
  bool get eigeneKopie => false;

  /// Schliesst alles, was BitDM vom System hat zeigen lassen und was Entschluesseltes zeigt
  /// oder weitergibt: die Vorschau einer Datei, "Teilen", "Speichern unter". Nur auf dem
  /// iPhone gehoert das zu BitDM und bliebe ueber dem Sperrbildschirm stehen. Wirft nie.
  Future<void> schliesse() async {}

  /// Ob das Netz gerade nichts kostet: WLAN oder Kabel ohne Datenlimit. Im
  /// Zweifel false — dann wird nichts von selbst geholt.
  Future<bool> ohneDatenlimit() async => false;

  /// NUR IM BROWSER: speichern und teilen aus einem Strom, ohne entschluesselte
  /// Kopie dazwischen. Die laege dort im Arbeitsspeicher, und zusammen mit dem,
  /// was der Browser selbst haelt, gleich doppelt.
  bool get nimmtStuecke => false;

  /// Wie [speichereAnhang].
  Future<String?> speichereStuecke(Stream<List<int>> stuecke, String name) =>
      throw UnsupportedError('nur im Browser');

  /// Wie [teile]. Wirft [NochmalTippen]; das Fertige steht dann unter
  /// [kennung] fuer den naechsten Aufruf bereit.
  Future<bool> teileStuecke(
          Object kennung, Stream<List<int>> Function() stuecke, String name) =>
      throw UnsupportedError('nur im Browser');

  /// Gibt her, was davon noch im Klartext bereitliegt. Beim Sperren und
  /// Loeschen.
  void vergissKlartext() {}
}

/// Der Browser oeffnet sein Teilen-Menue nur kurz nach einem Tippen, und das
/// Entschluesseln hat zu lange gedauert. Beim naechsten Tippen geht es sofort.
class NochmalTippen implements Exception {
  const NochmalTippen();
}

/// Die echte, ueber den Kanal in DateiKanal.kt (bzw. datei_kanal.cpp/.cc).
class SystemDateiWahl extends DateiWahl {
  /// [imBrowser] nur fuer Tests: kIsWeb laesst sich dort nicht umstellen.
  const SystemDateiWahl({this.imBrowser = kIsWeb});

  final bool imBrowser;

  @override
  String? get auswahlFehlt =>
      Dateien.auswahlFehltAuf(defaultTargetPlatform, imBrowser: imBrowser);

  @override
  Future<GewaehlteDatei?> waehlen() => Dateien.waehlen();
  @override
  Future<MehrereGewaehlt?> waehlenMehrere(
          {bool nurBilder = false, int hoechstens = 30}) =>
      Dateien.waehlenMehrere(nurBilder: nurBilder, hoechstens: hoechstens);
  @override
  Future<void> gibFrei(String zettel) => Dateien.gibFrei(zettel);
  @override
  Future<bool> oeffne(String pfad, {String? name}) =>
      Dateien.oeffne(pfad, name: name);
  @override
  Future<String?> speichere(String quelle, String name) =>
      Dateien.speichere(quelle, name);
  @override
  Future<({String wo, bool geprueft})?> speichereSicherung(
          String quelle, String name) =>
      Dateien.speichereMitStand(quelle, name);
  @override
  Future<String?> speichereAnhang(String quelle, String name) =>
      Dateien.speichere(quelle, name, vonAussen: true);
  @override
  bool get teilenGeht =>
      !imBrowser &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  @override
  Future<bool> teile(String pfad, {String? name}) => Dateien.teile(pfad, name: name);
  @override
  bool get eigeneKopie => !imBrowser && defaultTargetPlatform == TargetPlatform.iOS;
  @override
  Future<void> schliesse() async {
    // Der Mac hat keine Kopie wie das iPhone, aber der zweite Name einer aktiven
    // Datei (Oeffnungskopie.swift) bleibt sonst lesbar liegen.
    if (eigeneKopie || !imBrowser && defaultTargetPlatform == TargetPlatform.macOS) {
      await Dateien.schliesse();
    }
  }
  @override
  Future<bool> ohneDatenlimit() => Dateien.ohneDatenlimit(imBrowser: imBrowser);
}

class Dateien {
  static const _kanal = MethodChannel('bitdm/dateien');

  /// Wo es den Kanal gibt: in der Android-App und in den Startprogrammen fuer
  /// Windows, Linux, Mac und iPhone.
  static const _mitKanal = {
    TargetPlatform.android,
    TargetPlatform.windows,
    TargetPlatform.linux,
    TargetPlatform.macOS,
    TargetPlatform.iOS,
  };

  /// Warum es auf [plattform] keine Dateiauswahl gibt, oder null, wenn es
  /// sie gibt (siehe [DateiWahl.auswahlFehlt]).
  ///
  /// [imBrowser] MUSS zuerst geprueft werden: im Browser auf einem Android-
  /// Telefon meldet defaultTargetPlatform android, Kanaele gibt es dort aber
  /// keine.
  static String? auswahlFehltAuf(TargetPlatform plattform,
      {bool imBrowser = kIsWeb}) {
    if (imBrowser) return 'anhangWeb';
    return _mitKanal.contains(plattform) ? null : 'anhangKeinDialog';
  }

  /// Endungen, die ein Betrachter AUSFUEHRT statt nur zeigt: HTML, SVG,
  /// Skripte. Am PC gehen sie an das Programm fuer Text. Dieselbe Liste steht
  /// fuer Android in DateiKanal.kt (AKTIVE_ENDUNGEN) — dort wird sie zu
  /// text/plain. Bei einer Aenderung beide nachziehen.
  static const _aktiveEndungen = {
    'html', 'htm', 'xhtml', 'shtml', 'svg', 'svgz', 'mht', 'mhtml', 'js',
    'xml', 'hta',
  };

  /// Ob [name] auf eine Endung aus [_aktiveEndungen] endet.
  @visibleForTesting
  static bool aktiverInhalt(String name) {
    final punkt = name.lastIndexOf('.');
    if (punkt < 0 || punkt >= name.length - 1) return false;
    return _aktiveEndungen.contains(name.substring(punkt + 1).toLowerCase());
  }

  /// Oeffnet die Dateiauswahl des Systems. Null, wenn abgebrochen wurde.
  ///
  /// KEINE BERECHTIGUNG NOETIG. Das Storage Access Framework fragt den Nutzer
  /// selbst, und er waehlt genau eine Datei — die App bekommt Zugang zu ihr
  /// und zu nichts sonst. Eine Berechtigung wie READ_EXTERNAL_STORAGE waere
  /// der Zugriff auf ALLES, fuer den Gegenwert einer einzigen Datei.
  static Future<GewaehlteDatei?> waehlen() async {
    try {
      final a = await _kanal.invokeMapMethod<String, Object?>('waehlen');
      if (a == null) return null;
      return _gewaehlt(a);
    } on MissingPluginException {
      // Im Browser und in Widget-Tests. Die Oberflaeche fragt vorher
      // [DateiWahl.auswahlFehlt] und bietet die Auswahl dort gar nicht an.
      return null;
    } on PlatformException {
      return null;
    }
  }

  static GewaehlteDatei _gewaehlt(Map<Object?, Object?> a) => GewaehlteDatei(
        pfad: a['pfad']! as String,
        name: a['name']! as String,
        groesse: a['groesse']! as int,
        zettel: a['zettel']! as String,
        kopiert: a['kopiert'] as bool? ?? false,
      );

  /// Mehrere Dateien auf einmal (Fotos). Null, wenn abgebrochen wurde.
  ///
  /// ANDROID: derselbe Dialog wie bei [waehlen], mit EXTRA_ALLOW_MULTIPLE —
  /// wieder ohne Berechtigung, die App bekommt genau die gewaehlten Dateien.
  ///
  /// AM PC kennen die Startprogramme (datei_kanal.cpp/.cc) nur 'waehlen';
  /// die Frage kommt dort als MissingPluginException zurueck, und es wird
  /// eine einzelne Datei gewaehlt. Ehrlich weniger, aber kein toter Knopf.
  static Future<MehrereGewaehlt?> waehlenMehrere(
      {bool nurBilder = false, int hoechstens = 30}) async {
    final Map<String, Object?>? a;
    try {
      a = await _kanal.invokeMapMethod<String, Object?>('waehlenMehrere',
          {'nurBilder': nurBilder, 'hoechstens': hoechstens});
    } on MissingPluginException {
      final eine = await waehlen();
      return eine == null ? null : MehrereGewaehlt([eine]);
    } on PlatformException {
      return null;
    }
    if (a == null) return null;
    final liste = a['dateien'];
    return MehrereGewaehlt(
      [
        if (liste is List)
          for (final e in liste)
            if (e is Map) _gewaehlt(e),
      ],
      ausgelassen: a['ausgelassen'] as int? ?? 0,
      zuViele: a['zuViele'] as int? ?? 0,
    );
  }

  /// Speichert eine Datei an einem Ort nach Wahl des Nutzers.
  ///
  /// ANDROID: der "Speichern unter"-Dialog des Systems (ACTION_CREATE_DOCUMENT)
  /// — wieder ohne Berechtigung, der Nutzer waehlt genau diesen einen Ort.
  /// MAC UND IPHONE: ebenso, der Kanal speichert und liest nach.
  /// UNTER WINDOWS UND LINUX fragt das Startprogramm nur nach dem Ort
  /// ('speicherort'), kopiert wird hier. Kennt es den Dialog nicht, landet die Datei im
  /// Download-Ordner, unter einem freien Namen, und die Rueckgabe sagt, wo.
  ///
  /// WIRFT, WENN DAS SCHREIBEN SCHEITERT (seit 22.12.2026). Vorher kam null
  /// zurueck, dasselbe wie bei "abgebrochen" — bei vollem Geraet sah es aus,
  /// als waere nichts gewesen.
  ///
  /// UND NUR, WAS GANZ ANGEKOMMEN IST, GILT ALS GESPEICHERT: beide Wege lesen
  /// die Datei danach noch einmal und vergleichen sie mit der Quelle
  /// (DateiKanal.kt, schreibeGeprueft; hier [_kopiereGeprueft]). Eine
  /// abgeschnittene Sicherung faellt sonst erst auf, wenn man sie braucht.
  /// Die eine Ausnahme ist ein Cloud-Ordner unter Android, der sich noch nicht
  /// nachlesen laesst: [speichereMitStand] sagt es.
  ///
  /// Rueckgabe: unter Android der Name, den die Datei wirklich bekam, am
  /// Rechner der Pfad.
  static Future<String?> speichere(String quelle, String name,
          {bool vonAussen = false}) async =>
      (await speichereMitStand(quelle, name, vonAussen: vonAussen))?.wo;

  /// Wie [speichere], und ob sich die Datei danach nachlesen liess.
  static Future<({String wo, bool geprueft})?> speichereMitStand(
      String quelle, String name, {bool vonAussen = false}) async {
    try {
      final a = await _kanal
          .invokeMethod<Object?>('speichern', {'pfad': quelle, 'name': name});
      if (a == null) return null;
      final wo = a is Map ? a['name'] : a;
      return (
        wo: wo is String && wo.isNotEmpty ? wo : name,
        geprueft: !(a is Map && a['ungeprueft'] == true),
      );
    } on MissingPluginException {
      final wo = await _speichereAmPc(quelle, name, vonAussen: vonAussen);
      return wo == null ? null : (wo: wo, geprueft: true);
    } on PlatformException catch (e) {
      // "laeuft": es ist schon ein Dialog offen, der antwortet selbst. Alles
      // andere (voll, kein Dateiwaehler) ist ein Fehler und wird gesagt.
      if (e.code == 'laeuft') return null;
      throw FileSystemException('Speichern gescheitert: ${e.message}');
    }
  }

  static Future<String?> _speichereAmPc(String quelle, String name,
      {required bool vonAussen}) async {
    String? ziel;
    try {
      ziel = await _kanal.invokeMethod<String>('speicherort', {'name': name});
      if (ziel == null) return null; // abgebrochen
    } on MissingPluginException {
      ziel = null;
    } on PlatformException {
      ziel = null; // kein Dialog auf diesem Rechner
    }
    if (ziel == null) {
      final ordner = await ablageOrdner([
        getDownloadsDirectory,
        getApplicationDocumentsDirectory,
        () async => _heimordner(),
        getApplicationSupportDirectory,
      ]);
      ziel = await freierName(ordner, name);
    }
    // SOLL EINE VORHANDENE DATEI ERSETZT WERDEN, entsteht die neue daneben und
    // nimmt erst ganz fertig ihren Platz ein. Sonst waere bei vollem
    // Datentraeger beides weg: die alte Sicherung und die neue.
    final gabEsSchon = await File(ziel).exists();
    final neu = gabEsSchon ? '$ziel.bitdm-neu' : ziel;
    try {
      await _kopiereGeprueft(File(quelle), File(neu));
      if (gabEsSchon) await File(neu).rename(ziel);
    } catch (_) {
      // Halb kopiert ist nicht gespeichert.
      try {
        await File(neu).delete();
      } catch (_) {}
      rethrow;
    }
    if (vonAussen && Platform.isWindows) await _markiereAlsFremd(ziel);
    return ziel;
  }

  /// Das reine Kopieren. Austauschbar, damit ein Test eine Platte nachstellen
  /// kann, die weniger behaelt, als sie sagt.
  @visibleForTesting
  static Future<void> Function(File quelle, File ziel) kopierer =
      (quelle, ziel) async => quelle.copy(ziel.path);

  /// Kopiert und kommt nur zurueck, wenn [ziel] danach dasselbe enthaelt.
  static Future<void> _kopiereGeprueft(File quelle, File ziel) async {
    await kopierer(quelle, ziel);
    // AUF DIE PLATTE, nicht nur in den Puffer des Systems: erst dabei faellt
    // auf, dass ein Stick voll oder schon abgezogen ist.
    final auf = await ziel.open(mode: FileMode.append);
    try {
      await auf.flush();
    } finally {
      await auf.close();
    }
    if (!await _gleich(quelle, ziel)) {
      throw FileSystemException('unvollstaendig gespeichert', ziel.path);
    }
  }

  static Future<bool> _gleich(File a, File b) async {
    if (await a.length() != await b.length()) return false;
    final vonA = await a.open();
    try {
      final vonB = await b.open();
      try {
        while (true) {
          final x = await vonA.read(1 << 20);
          final y = await vonB.read(1 << 20);
          if (x.length != y.length) return false;
          if (x.isEmpty) return true;
          for (var i = 0; i < x.length; i++) {
            if (x[i] != y[i]) return false;
          }
        }
      } finally {
        await vonB.close();
      }
    } finally {
      await vonA.close();
    }
  }

  /// Ein Pfad in [ordner], an dem noch nichts liegt: "foto.jpg", sonst
  /// "foto (2).jpg". NIE UEBERSCHREIBEN — ohne Dialog hat niemand gefragt, ob
  /// die vorhandene Datei weg darf.
  @visibleForTesting
  static Future<String> freierName(Directory ordner, String name) async {
    final punkt = name.lastIndexOf('.');
    final rumpf = punkt > 0 ? name.substring(0, punkt) : name;
    final endung = punkt > 0 ? name.substring(punkt) : '';
    for (var n = 1;; n++) {
      final p = '${ordner.path}${Platform.pathSeparator}'
          '${n == 1 ? name : '$rumpf ($n)$endung'}';
      if (await FileSystemEntity.type(p) == FileSystemEntityType.notFound) return p;
    }
  }

  /// Die Markierung, die auch Browser setzen (Zone.Identifier): mit ihr fragt
  /// Windows nach, bevor es ein Programm aus einem Anhang startet. Beim
  /// Oeffnen macht das IAttachmentExecute (datei_kanal.cpp); eine
  /// gespeicherte Kopie kaeme ohne diese Zeilen als eigene Datei daher.
  static Future<void> _markiereAlsFremd(String pfad) async {
    try {
      await File('$pfad:Zone.Identifier')
          .writeAsString('[ZoneTransfer]\r\nZoneId=3\r\n');
    } catch (_) {
      // Ein USB-Stick mit FAT kennt das nicht. Gespeichert ist sie trotzdem.
    }
  }

  static Future<bool> teile(String pfad, {String? name}) async {
    try {
      return await _kanal
              .invokeMethod<bool>('teile', {'pfad': pfad, 'name': name}) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Siehe [DateiWahl.schliesse].
  static Future<void> schliesse() async {
    try {
      await _kanal.invokeMethod<void>('schliesse');
    } on MissingPluginException {
      // Ein Test.
    } on PlatformException {
      // Dann war nichts offen.
    }
  }

  /// Siehe [DateiWahl.ohneDatenlimit]. AM PC gilt jedes Netz als frei; dort
  /// gibt es keinen Kanal fuer die Frage, und Mobilfunk ist die Ausnahme.
  static Future<bool> ohneDatenlimit({bool imBrowser = kIsWeb}) async {
    if (imBrowser) return false;
    if (defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS) {
      return true;
    }
    try {
      return await _kanal.invokeMethod<bool>('ohneDatenlimit') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Der erste Ordner aus [kandidaten], den es gibt oder der sich anlegen
  /// laesst. Ein Kandidat, der wirft oder null gibt, wird uebersprungen.
  ///
  /// UNTER LINUX FEHLT OFT `xdg-user-dir` (schlanke Installationen, Container,
  /// manche Tiling-Desktops). Dann gibt `getDownloadsDirectory` null, und
  /// `getApplicationDocumentsDirectory` wirft MissingPlatformDirectoryException
  /// (path_provider_linux fragt dasselbe Werkzeug). Bis 22.11.2026 flog diese
  /// Ausnahme bis zum Knopf durch: "Sicherung erstellen" schloss sich ohne
  /// Meldung und ohne Datei (QA-Bericht vom 18.11.2026, T1-BAK-001). Danach
  /// kommen das Heimatverzeichnis und der eigene Datenordner der App — der
  /// letzte existiert immer, ist aber schwer zu finden, deshalb nur als
  /// letzter Ausweg; die Meldung nennt den Pfad.
  ///
  /// Ein Ordner, den es (noch) nicht gibt — etwa ~/Downloads, das xdg nennt,
  /// das aber nie angelegt wurde —, wird angelegt. Wirft erst, wenn kein
  /// einziger Kandidat taugt; das sieht der Nutzer dann als Fehler.
  @visibleForTesting
  static Future<Directory> ablageOrdner(
      List<Future<Directory?> Function()> kandidaten) async {
    Object? letzter;
    for (final k in kandidaten) {
      try {
        final d = await k();
        if (d == null) continue;
        if (!await d.exists()) await d.create(recursive: true);
        return d;
      } catch (e) {
        letzter = e;
      }
    }
    throw FileSystemException(
        'kein Ordner zum Ablegen gefunden', letzter?.toString());
  }

  static Directory? _heimordner() {
    final heim = Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];
    return heim == null || heim.isEmpty ? null : Directory(heim);
  }

  /// Gibt den Zugang wieder frei. Wirft nie.
  static Future<void> gibFrei(String zettel) async {
    try {
      await _kanal.invokeMethod<void>('gibFrei', {'zettel': zettel});
    } catch (_) {
      // absichtlich still
    }
  }

  /// Reicht eine empfangene Datei an die App weiter, die sie oeffnen kann.
  ///
  /// Ueber einen FileProvider: die Datei liegt im privaten Bereich von BitDM,
  /// und ohne ihn koennte keine andere App sie sehen. Der Provider gibt
  /// genau diese eine Datei frei, genau fuer diesen einen Aufruf.
  ///
  /// Rueckgabe: false, wenn keine App sie oeffnen kann. Das ist kein Fehler,
  /// sondern eine Antwort — und die Oberflaeche kann dann sagen, dass nichts
  /// da ist, statt einen leeren Dialog zu zeigen.
  ///
  /// AM PC geht die Datei durch die Anhangpruefung des Systems (Windows) und
  /// aktive Inhalte als Text auf ('alsText'); Android entscheidet das selbst
  /// und uebergeht den Schalter.
  static Future<bool> oeffne(String pfad, {String? name}) async {
    try {
      return await _kanal.invokeMethod<bool>('oeffne', {
            'pfad': pfad,
            'name': name,
            // Beide: der Name kommt vom Absender, die Endung auf der Platte
            // entscheidet, welches Programm Windows nimmt.
            'alsText': aktiverInhalt(pfad) || aktiverInhalt(name ?? ''),
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }
}
