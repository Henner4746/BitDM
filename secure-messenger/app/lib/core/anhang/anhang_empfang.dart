// anhang_empfang.dart — aus der Anleitung wieder eine Datei machen.
//
// Der Weg zurueck, und er ist misstrauischer als der Hinweg. Auf dem Hinweg
// stammt alles aus der eigenen App; hier stammt die Anleitung von der
// Gegenstelle und die Bytes von einem Server. Beide koennen luegen, und beide
// tun es auf verschiedene Weise:
//
//   DIE GEGENSTELLE koennte eine Anleitung schicken, die nicht aufgeht —
//   Stuecke, die die angekuendigte Groesse nicht ergeben, Kennungen, die
//   irgendwohin zeigen. Das faengt rezept.dart ab, beim Lesen.
//
//   DER SERVER koennte VERTAUSCHEN: unter der Kennung von Stueck 3 die Bytes
//   von Stueck 5 ausliefern. Faelschen kann er nichts — jedes Stueck ist mit
//   GCM beglaubigt —, aber vertauschen schon. Das faengt der beglaubigte
//   Zusatz ab (siehe stueck_krypto.dart), und die Pruefsumme ueber die ganze
//   Datei faengt ab, was dann noch uebrig ist.
//
// GESCHRIEBEN WIRD IN EINE NEBENDATEI und erst am Ende umbenannt. Bricht der
// Empfang ab — bei drei Gigabyte auf Mobilfunk der Normalfall —, liegt kein
// halbes Bild in der Galerie, das aussieht, als waere es ganz.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import 'abbruch.dart';
import 'lager_client.dart';
import 'rezept.dart';
import 'native_krypto.dart';
import 'ruhe_datei.dart';
import 'stueck_krypto.dart';

class AnhangKaputt implements Exception {
  const AnhangKaputt(this.grund);
  final String grund;
  @override
  String toString() => 'AnhangKaputt: $grund';
}

class EmpfangsStand {
  const EmpfangsStand({
    required this.fertigeBytes,
    required this.gesamtBytes,
    required this.stueckNr,
    required this.stueckZahl,
  });

  final int fertigeBytes;
  final int gesamtBytes;
  final int stueckNr;
  final int stueckZahl;

  double get anteil => gesamtBytes == 0 ? 0 : fertigeBytes / gesamtBytes;
}

class AnhangEmpfang {
  AnhangEmpfang({
    required this.lager,
    StueckKrypto? krypto,
    this.ersteGeduld = const Duration(seconds: 1),
  }) : krypto = krypto ?? NativeStueckKrypto();

  final LagerClient lager;

  /// Die Pause nach dem ersten Abriss; danach verdoppelt bis zum
  /// Fuenfzehnfachen. Kuerzer nur im Test.
  final Duration ersteGeduld;

  /// NATIV, mit Rueckfall auf Dart.
  ///
  /// Der Unterschied ist gemessen und gross: 16,6 MB/s in Dart gegen rund 90
  /// ueber javax.crypto. Bei einem 32-MiB-Stueck sind das zwei Sekunden gegen
  /// eine Drittelsekunde, bei einer grossen Datei Minuten gegen Sekunden.
  ///
  /// Wo es den Kanal nicht gibt — im Einheitentest, auf allem ausser Android —
  /// rechnet weiter Dart, und zwar bitgleich. Siehe native_krypto.dart.
  final StueckKrypto krypto;

  /// Holt alle Stuecke und schreibt die Datei nach [ziel].
  ///
  /// [ziel] wird vom Aufrufer bestimmt und muss schon gesaeubert sein — der
  /// Name aus der Anleitung kommt von der Gegenstelle und taugt nicht als
  /// Pfad. Siehe [sichererName].
  ///
  /// [ruheSchluessel]: steht er da, landet die Datei NICHT im Klartext auf
  /// dem Datentraeger, sondern im Ablageformat (ruhe_datei.dart) — schon
  /// waehrend des Empfangs, Stueck fuer Stueck, ohne einen Umweg ueber eine
  /// Klartextdatei. So macht es der Kern seit 25.09.2026; ohne Schluessel
  /// (Werkzeuge, alte Tests) bleibt es beim Klartext.
  ///
  /// [abbruch]: haelt den Empfang an, auch mitten im Stueck. Es bleibt nichts
  /// liegen, und [hole] wirft [AnhangAbgebrochen].
  Future<File> hole(
    Rezept rezept,
    File ziel, {
    void Function(EmpfangsStand)? fortschritt,
    bool danachWegwerfen = true,
    Uint8List? ruheSchluessel,
    Abbruch? abbruch,
  }) async {
    abbruch?.pruefe();
    final unfertig = File('${ziel.path}.teil');
    final schreiber = ruheSchluessel == null
        ? _KlarSchreiber(await unfertig.open(mode: FileMode.writeOnly), unfertig)
        : _RuheSchreiberHuelle(await RuheSchreiber.oeffne(unfertig, ruheSchluessel));
    var ganz = false;
    final summe = Sha256();
    final summeSink = summe.newHashSink();
    var fertigeBytes = 0;

    try {
      for (var i = 0; i < rezept.stuecke.length; i++) {
        final s = rezept.stuecke[i];

        final geheim = await _holeMitFortsetzen(
          s,
          i,
          // Gedeckelt auf die Klargroesse, aus demselben Grund wie beim
          // Versand: geholt wird das Stueck mit seinem
          // Beglaubigungsanhang, gemeint ist die Datei.
          (imStueck) => fortschritt?.call(EmpfangsStand(
                fertigeBytes:
                    fertigeBytes + (imStueck > s.klarGroesse ? s.klarGroesse : imStueck),
                gesamtBytes: rezept.gesamtGroesse,
                stueckNr: i + 1,
                stueckZahl: rezept.stuecke.length,
              )),
          abbruch,
        );

        final Uint8List klar;
        try {
          klar = await krypto.entschluessle(
            geheim: geheim,
            schluessel: s.schluessel,
            nonce: s.nonce,
            nummer: i,
            vonWievielen: rezept.stuecke.length,
          );
        } on StueckKaputt {
          // Der aussagekraeftigste Fehler des ganzen Wegs: hier ist entweder
          // der Schluessel falsch (dann stimmt die Anleitung nicht) oder das
          // Stueck wurde vertauscht oder veraendert. Beides heisst: nicht
          // weitermachen.
          throw AnhangKaputt('Stueck ${i + 1} laesst sich nicht oeffnen');
        }

        // HIER STAND EINE PRUEFUNG AUF klar.length != s.klarGroesse.
        // Sie ist raus, weil sie nicht feuern KANN: [_holeMitFortsetzen]
        // nimmt genau s.lagerGroesse Byte entgegen und lehnt jede andere
        // Menge ab, und GCM macht aus n+16 Byte immer genau n. Eine Zeile,
        // die aussieht, als pruefe sie etwas, und es nicht tut, ist
        // schlimmer als keine — beim naechsten Lesen haelt man die Sache fuer
        // erledigt.
        //
        // Die Groesse wird also geprueft, nur eine Schicht tiefer. Was dort
        // fehlte, war die Stuecknummer in der Meldung; die steht jetzt da.

        summeSink.add(klar);
        await schreiber.schreibe(klar);
        fertigeBytes += klar.length;
      }
      await schreiber.schliesse();
      ganz = true;
    } finally {
      // Abgebrochen: die halbe Nebendatei geht mit. Vorher blieb sie liegen
      // (bei der alten Fassung im Klartext).
      if (!ganz) await schreiber.verwirf();
    }

    summeSink.close();
    final ist = Uint8List.fromList((await summeSink.hash()).bytes);

    // DIE PRUEFSUMME ZUM SCHLUSS, obwohl jedes Stueck schon beglaubigt war.
    // Sie faengt das ab, was auf Stueck-Ebene niemand sieht: eine Anleitung,
    // in der ein Stueck fehlt oder die Reihenfolge eine andere ist als beim
    // Absender gemeint.
    if (!_gleich(ist, rezept.pruefsumme)) {
      await unfertig.delete();
      throw const AnhangKaputt('die Pruefsumme stimmt nicht');
    }

    // NIE UEBER EINE VORHANDENE DATEI. `rename` ersetzt das Ziel stillschweigend
    // — bis 25.09.2026 ueberschrieb so ein Anhang den eines anderen Chats mit
    // gleicher Kennung und gleichem Namen. Der Aufrufer waehlt einen freien
    // Namen; steht dort trotzdem etwas, wird abgebrochen statt ersetzt.
    if (await ziel.exists()) {
      await unfertig.delete();
      throw const AnhangKaputt('am Ziel liegt schon eine Datei');
    }

    // ERST JETZT umbenennen. Bis hierher heisst die Datei ".teil" und sieht
    // niemand fuer fertig an.
    final fertig = await unfertig.rename(ziel.path);

    if (danachWegwerfen) {
      // Ohne Warten und ohne Fehlerbehandlung — wirfWeg verschluckt selbst.
      // Je frueher ein Block aus dem Lager verschwindet, desto besser, aber
      // ein Empfang darf daran nicht haengen.
      unawaited(Future.wait(
          rezept.stuecke.map((s) => lager.wirfWeg(s.kennung))));
    }

    return fertig;
  }

  /// Holt ein Stueck und setzt fort, wenn die Uebertragung abreisst.
  ///
  /// DAS IST DER GRUND, warum nginx den Download direkt macht und nicht der
  /// Dienst: Bereichs-Anfragen kann es von sich aus. Ohne sie faengt jedes
  /// Funkloch das Stueck von vorne an — und bei 16 MiB auf einer schlechten
  /// Strecke waere das ein Empfang, der nie fertig wird.
  ///
  /// GENAU DAS PASSIERTE BIS 22.12.2026 TROTZDEM: `habe` blieb nach jedem
  /// Abriss auf 0, weil niemand den Stand uebernahm. Und ein echter Abriss
  /// (HttpException, SocketException) ist keine [LagerException] — er kam hier
  /// gar nicht an, der Empfang gab beim ersten Funkloch auf.
  Future<Uint8List> _holeMitFortsetzen(Stueck s, int nr,
      void Function(int) fortschritt, Abbruch? abbruch) async {
    // EIN FUNKLOCH DARF EINE MINUTE DAUERN. Mit vier Versuchen war nach sieben
    // Sekunden Schluss, und der naechste Tipp holte alles von vorn
    // (Geraetetest vom 22.12.2026). Eine Absage des Servers wird dagegen nicht
    // besser, je oefter man fragt.
    const versuche = 4, versucheImFunkloch = 8;
    final ganz = Uint8List(s.lagerGroesse);
    var habe = 0;

    for (var versuch = 0; versuch < versucheImFunkloch; versuch++) {
      var imVersuch = 0;
      try {
        await lager.hole(
          s.kennung,
          erwarteteGroesse: s.lagerGroesse,
          abByte: habe,
          ziel: Uint8List.sublistView(ganz, habe),
          abbruch: abbruch,
          fortschritt: (imTeil) {
            imVersuch = imTeil;
            fortschritt(habe + imTeil);
          },
        );
        return ganz;
      } on LagerLeer {
        // Weg ist weg. Ein weiterer Versuch bringt nichts — und die
        // Oberflaeche muss darauf etwas anderes sagen als bei einem
        // Netzfehler ("schon abgeholt oder abgelaufen" statt "noch einmal
        // versuchen"). Deshalb bleibt dieser Fehler, wie er ist.
        rethrow;
      } on LagerException catch (e) {
        if (e is LagerZuViel || e.status != null) {
          // NICHT DARAUF AUFBAUEN. Zu viele Daten: dann stimmt auch das
          // bisherige nicht. Eine Absage mit Nummer: vielleicht kann der
          // Server keine Bereiche (200 statt 206) — dann von vorne.
          habe = 0;
        } else {
          habe += imVersuch;
        }
        if (versuch >= versuche - 1) {
          // MIT DER STUECKNUMMER. Ohne sie heisst es bei einer Datei aus 192
          // Stuecken nur "mehr Daten als angekuendigt", und niemand weiss,
          // welches gemeint ist.
          //
          // NUR "ZU VIELE DATEN" IST EIN KAPUTTER ANHANG. Alles andere ist das
          // Netz, und dort hilft ein neuer Versuch — bis 22.12.2026 stand
          // auch bei einer haengenden Leitung "nicht heil angekommen, bitte
          // die Gegenstelle um eine neue".
          if (e is LagerZuViel) throw AnhangKaputt('Stueck ${nr + 1}: ${e.grund}');
          throw LagerException('Stueck ${nr + 1}: ${e.grund}', status: e.status);
        }
      } on IOException {
        // Die Verbindung ist weg (Funkloch, WLAN gewechselt). Was da ist,
        // bleibt; der naechste Versuch setzt dahinter fort. Im letzten bleibt
        // der Fehler, wie er ist: an einer SocketException haengt die
        // Auskunft "laeuft Orbot?" (AppState._merkeTechnisch).
        habe += imVersuch;
        if (versuch == versucheImFunkloch - 1) rethrow;
      }
      if (habe >= ganz.length) return ganz;
      final pause =
          Future<void>.delayed(ersteGeduld * min(1 << versuch, 15));
      await (abbruch == null ? pause : abbruch.oder(pause));
    }
    throw const AnhangKaputt('unerreichbar');
  }

  static bool _gleich(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    var unterschied = 0;
    for (var i = 0; i < a.length; i++) {
      unterschied |= a[i] ^ b[i];
    }
    return unterschied == 0;
  }

  /// Macht aus einem Namen der Gegenstelle einen, der als Dateiname taugt.
  ///
  /// DER NAME KOMMT VON DRAUSSEN. Wer ihn ungeprueft nimmt, laedt sich
  /// "../../shared_prefs/irgendwas" ein — der Anhang landet dann nicht im
  /// Ordner, sondern ueberschreibt etwas.
  ///
  /// UMLAUTE BLEIBEN (seit 22.12.2026), und mit ihnen jede Schrift, Leerzeichen
  /// und Satzzeichen. Bis dahin blieb nur A-Z, 0-9, Punkt und Strich: aus
  /// "Rechnung für Müller.pdf" wurde "Rechnung_f_r_M_ller.pdf", aus einem
  /// kyrillischen Namen eine Reihe von Strichen. Was gefaehrlich ist, faellt
  /// weiter weg, jetzt aber beim Namen genannt:
  ///
  ///   * alles, womit ein Dateisystem etwas vorhat: / \ : * ? " < > |
  ///   * UNSICHTBARES — Steuerzeichen, Zeichen fuer die Schreibrichtung,
  ///     Zeichen ohne Breite. Ein U+202E dreht, was dahinter steht: ein
  ///     Programm sieht damit aus wie ein Bild.
  ///   * mehrere Leerzeichen hintereinander: hinter fuenfzig davon steht die
  ///     wahre Endung ausserhalb des Bildes.
  ///   * Punkte vorn (".." und versteckte Dateien), Punkte und Leerzeichen
  ///     hinten (Windows laesst sie weg — "x.exe." wird "x.exe").
  ///   * die Geraetenamen von Windows: "CON.txt" laesst sich dort nicht
  ///     anlegen.
  static String sichererName(String roh) {
    var s = roh
        // Unsichtbar, also ersatzlos: ein Strich an ihrer Stelle erklaerte
        // niemandem etwas. Die letzten Zeichen gelten als Buchstaben und
        // zeichnen trotzdem nichts.
        .replaceAll(
            RegExp(r'[\p{Cf}\u034F\u115F\u1160\u17B4\u17B5\u2800\u3164\uFFA0]',
                unicode: true),
            '')
        // ERST DANACH: fuer RegExp zaehlt auch U+FEFF als Leerzeichen.
        .replaceAll(RegExp(r'[\s\p{Z}]+', unicode: true), ' ')
        .replaceAll(RegExp(r'[/\\:*?"<>|\p{C}]', unicode: true), '_');

    // Fuehrende Punkte weg: ".." waere sonst immer noch "..", und
    // ".irgendwas" versteckt die Datei nur.
    s = _ohneRaender(s);
    if (s.isEmpty) return 'anhang';
    s = _ohneRaender(_gekuerzt(s));

    final vorn = s.split('.').first.trimRight().toUpperCase();
    if (_geraeteNamen.hasMatch(vorn)) s = '_$s';
    return s.isEmpty ? 'anhang' : s;
  }

  /// Auch mit hochgestellter Eins, Zwei und Drei (U+00B9, B2, B3): fuer
  /// Windows ist das derselbe Anschluss.
  static final _geraeteNamen = RegExp(
      r'^(CON|PRN|AUX|NUL|CONIN\$|CONOUT\$|(COM|LPT)[0-9\u00B9\u00B2\u00B3])$');

  static String _ohneRaender(String s) =>
      s.replaceAll(RegExp(r'^[. ]+'), '').replaceAll(RegExp(r'[. ]+$'), '');

  /// Hoechstens 120 Zeichen und 180 Byte, die Endung bleibt.
  ///
  /// BYTE UND NICHT NUR ZEICHEN: Dateisysteme zaehlen Byte (255), und vor den
  /// Namen kommt noch eine Kennung, dahinter ".teil". Ein "ü" sind zwei, ein
  /// Schriftzeichen drei.
  static String _gekuerzt(String s) {
    const zeichen = 120, bytes = 180;
    if (s.length <= zeichen && utf8.encode(s).length <= bytes) return s;
    final punkt = s.lastIndexOf('.');
    // Eine "Endung" von zwanzig Zeichen ist keine.
    final endung = punkt > 0 && s.length - punkt <= 16 ? s.substring(punkt) : '';
    final rumpf = endung.isEmpty ? s : s.substring(0, punkt);
    final platz = bytes - utf8.encode(endung).length;
    final b = StringBuffer();
    var laenge = 0, belegt = 0;
    for (final z in rumpf.runes) {
      final c = String.fromCharCode(z);
      final n = utf8.encode(c).length;
      if (belegt + n > platz || laenge + c.length + endung.length > zeichen) break;
      b.write(c);
      belegt += n;
      laenge += c.length;
    }
    return '$b$endung';
  }
}

/// Wohin [AnhangEmpfang.hole] schreibt — Klartext oder Ablageformat.
abstract class _Schreiber {
  Future<void> schreibe(Uint8List daten);
  Future<void> schliesse();
  Future<void> verwirf();
}

class _KlarSchreiber implements _Schreiber {
  _KlarSchreiber(this._z, this._datei);
  final RandomAccessFile _z;
  final File _datei;
  var _zu = false;
  @override
  Future<void> schreibe(Uint8List daten) => _z.writeFrom(daten);
  @override
  Future<void> schliesse() async {
    _zu = true;
    await _z.close();
  }

  @override
  Future<void> verwirf() async {
    if (!_zu) {
      _zu = true;
      try {
        await _z.close();
      } catch (_) {}
    }
    try {
      if (await _datei.exists()) await _datei.delete();
    } catch (_) {}
  }
}

class _RuheSchreiberHuelle implements _Schreiber {
  _RuheSchreiberHuelle(this._s);
  final RuheSchreiber _s;
  @override
  Future<void> schreibe(Uint8List daten) => _s.schreibe(daten);
  @override
  Future<void> schliesse() => _s.schliesse();
  @override
  Future<void> verwirf() => _s.verwirf();
}
