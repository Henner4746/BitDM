// teilen.dart — was andere Apps an BitDM teilen: ein Text, ein Bild, mehrere.
//
// Duenne Dart-Seite zum Kanal in TeilenKanal.kt. Wie die Bilder ins Geraet
// kommen (content:// in den Zwischenspeicher kopiert, nur Bilder, mit
// Obergrenzen), steht dort; hier steht, was danach mit ihnen passiert.
//
// ═══════════════════════════════════════════════════ DER ABLAUF IN KURZ
//
//   1. Eine andere App teilt. Kotlin kopiert, meldet "neu", und [TeilenAblauf]
//      holt das Ergebnis ab ([TeilenAblauf.wartend]).
//   2. Die Oberflaeche fragt, an welchen Chat es gehen soll — erst, wenn die
//      App entsperrt ist. Vorher wartet es nur.
//   3. Nach der Wahl steht der Text im Eingabefeld und die Bilder liegen
//      bereit ([TeilenAblauf.vorbereitetFuer]). GESENDET IST NOCH NICHTS.
//   4. Erst der Knopf schickt die Bilder, eines nach dem anderen, ueber
//      denselben Weg wie "Datei anhaengen" (AppState.anhangSenden). Dort
//      werden Ort, Kamera und Aufnahmezeit entfernt; geht das nicht, fragt die
//      App vorher. Ein geteiltes Bild hat also keinen eigenen, ungeprueften
//      Weg hinaus.
//
// Die Kopien im Zwischenspeicher werden geloescht, sobald ein Bild verschickt
// oder verworfen ist. Was liegen bleibt (Absturz, App beendet), raeumt
// TeilenKanal.kt beim naechsten Start und beim Beenden weg.

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Eine geteilte Datei — als Kopie im Zwischenspeicher der App.
///
/// HEISST NOCH NACH DEM BILD, weil es bis 22.12.2026 nur Bilder gab. Ob es
/// eines ist, sagt [istBild]: nur dann gibt es ein Vorschaubild.
@immutable
class GeteiltesBild {
  const GeteiltesBild(
      {required this.pfad, required this.name, required this.groesse, this.istBild = true});

  /// Wo die Kopie liegt. Der Dateiname beginnt immer mit [vorsilbe].
  final String pfad;

  /// Wie die Datei bei der teilenden App hiess. NUR ZUR ANZEIGE: beim Senden
  /// bekommt ein Bild ohnehin einen neutralen Namen (AppState.anhangSenden),
  /// denn "PXL_20261220_142233.jpg" verraet Telefon und Sekunde.
  final String name;

  final int groesse;

  /// Ob die teilende App es als Bild ausgibt.
  final bool istBild;

  /// Ob ein Vorschaubild gezeigt werden darf. NICHT BEI ALLEM: zum Zeigen
  /// liegt die Datei einmal ganz im Speicher, und ein Video von einem
  /// Gigabyte waere dabei kein Bild geworden, sondern ein Absturz.
  bool get vorschauMoeglich => istBild && groesse <= 64 * 1024 * 1024;

  File get datei => File(pfad);

  /// So beginnt jede Kopie, die TeilenKanal.kt anlegt.
  ///
  /// Auch eine Schutzlinie: geloescht wird hier nur, was so heisst. Ein Fehler
  /// im Kanal kann damit nie eine fremde Datei wegraeumen.
  static const String vorsilbe = 'geteilt-';

  /// Liest einen Eintrag aus dem Kanal, oder null, wenn er nicht taugt.
  static GeteiltesBild? ausKanal(Object? roh) {
    if (roh is! Map) return null;
    final pfad = roh['pfad'];
    if (pfad is! String || pfad.isEmpty) return null;
    final dateiname = pfad.split(RegExp(r'[\\/]')).last;
    if (!dateiname.startsWith(vorsilbe)) return null;
    final groesse = roh['groesse'];
    return GeteiltesBild(
      pfad: pfad,
      name: saubererName(roh['name']),
      groesse: groesse is int && groesse > 0 ? groesse : 0,
      istBild: roh['bild'] != false,
    );
  }

  /// Ein Name, der sich gefahrlos anzeigen laesst: ohne Pfadteile und
  /// Steuerzeichen, hoechstens 120 Zeichen. Den Namen bestimmt die teilende
  /// App, nicht BitDM.
  @visibleForTesting
  static String saubererName(Object? roh) {
    var n = roh is String ? roh : '';
    n = n.split(RegExp(r'[\\/]')).last;
    n = n.replaceAll(RegExp(r'[\x00-\x1f\x7f]'), '').trim();
    if (n.length > 120) n = n.substring(n.length - 120);
    return n.isEmpty ? 'bild' : n;
  }
}

/// Was auf einmal geteilt wurde.
@immutable
class Geteiltes {
  const Geteiltes({
    this.text,
    this.bilder = const [],
    this.uebersprungen = 0,
    this.zuGross = 0,
    this.keinPlatz = 0,
    this.gekuerzt = false,
    this.kommtNoch = false,
  });

  /// Der geteilte Text (oft ein Link), oder null.
  final String? text;

  final List<GeteiltesBild> bilder;

  /// Wie viele Teile nicht uebernommen wurden: nicht lesbar, nicht erlaubt
  /// oder mehr als [hoechstBilder]. Die Oberflaeche sagt es, statt sie still
  /// fallen zu lassen.
  final int uebersprungen;

  /// Wie viele groesser als [hoechstGroesse] waren.
  final int zuGross;

  /// Wie viele nicht mehr auf das Geraet passten.
  final int keinPlatz;

  /// Es wird noch kopiert (ein Video, eine Datei aus der Cloud). Der Rest ist
  /// dann leer; ist es so weit, meldet die Plattform sich wieder.
  final bool kommtNoch;

  /// Ob der Text laenger als [hoechstZeichen] war und abgeschnitten wurde.
  final bool gekuerzt;

  /// Hoechstens so viele Dateien auf einmal. Dieselbe Zahl steht in
  /// TeilenKanal.kt (HOECHSTENS_BILDER).
  static const int hoechstBilder = 10;

  /// Hoechstens so gross je Datei. Dieselbe Zahl steht in TeilenKopie.kt
  /// (HOECHSTENS); dort steht auch, warum.
  static const int hoechstGroesse = 1024 * 1024 * 1024;

  /// Hoechstens so viele Zeichen Text. Dieselbe Zahl steht in TeilenKanal.kt
  /// (HOECHSTENS_ZEICHEN). Eine Nachricht darf ohnehin nur 4096 Bytes haben;
  /// was darueber liegt, meldet das Eingabefeld beim Senden ("zu lang").
  static const int hoechstZeichen = 20000;

  /// Weder Text noch Bild.
  bool get leer => text == null && bilder.isEmpty;

  /// Liest, was der Kanal liefert. Null, wenn nichts angekommen ist.
  ///
  /// Prueft alles noch einmal, was Kotlin schon geprueft hat: der Kanal ist
  /// eine Grenze, und was ueber eine Grenze kommt, wird nicht geglaubt.
  static Geteiltes? ausKanal(Object? roh) {
    if (roh is! Map) return null;
    var text = roh['text'] is String ? roh['text'] as String : null;
    var gekuerzt = roh['gekuerzt'] == true;
    if (text != null && text.length > hoechstZeichen) {
      text = text.substring(0, hoechstZeichen);
      gekuerzt = true;
    }
    if (text != null && text.trim().isEmpty) text = null;

    if (roh['kommtNoch'] == true) return const Geteiltes(kommtNoch: true);

    int zahl(Object? v) => v is int && v > 0 ? (v > 999 ? 999 : v) : 0;
    var uebersprungen = zahl(roh['uebersprungen']);
    final zuGross = zahl(roh['zuGross']);
    final keinPlatz = zahl(roh['keinPlatz']);
    final bilder = <GeteiltesBild>[];
    final liste = roh['bilder'];
    if (liste is List) {
      for (final e in liste) {
        final b = GeteiltesBild.ausKanal(e);
        if (b == null || bilder.length >= hoechstBilder) {
          uebersprungen++;
          continue;
        }
        bilder.add(b);
      }
    }
    final g = Geteiltes(
        text: text,
        bilder: bilder,
        uebersprungen: uebersprungen,
        zuGross: zuGross,
        keinPlatz: keinPlatz,
        gekuerzt: gekuerzt);
    if (g.leer && uebersprungen + zuGross + keinPlatz == 0) return null;
    return g;
  }
}

/// Woher Geteiltes kommt. Eine Schnittstelle, damit Tests ohne Android
/// auskommen — dieselbe Ueberlegung wie bei DateiWahl (core/dateien.dart).
abstract class TeilenQuelle {
  const TeilenQuelle();

  /// Holt, was zuletzt geteilt wurde, und gibt es nur EINMAL heraus.
  Future<Geteiltes?> hole();

  /// Meldet [beiNeuem], sobald die Plattform etwas Neues hat. Null meldet ab.
  void horche(void Function()? beiNeuem);

  /// Haelt ein laufendes Kopieren an ([Geteiltes.kommtNoch]).
  Future<void> brichAb() async {}
}

/// Die echte, ueber den Kanal in TeilenKanal.kt. Nur unter Android; sonst
/// gibt es nichts zu holen.
class SystemTeilenQuelle extends TeilenQuelle {
  const SystemTeilenQuelle();

  static const _kanal = MethodChannel('bitdm/teilen');

  static bool get _aufAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<Geteiltes?> hole() async {
    if (!_aufAndroid) return null;
    try {
      return Geteiltes.ausKanal(await _kanal.invokeMethod<Object?>('hole'));
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<void> brichAb() async {
    if (!_aufAndroid) return;
    try {
      await _kanal.invokeMethod<void>('brichAb');
    } on MissingPluginException {
      // Dann laeuft auch nichts.
    } on PlatformException {
      // ebenso
    }
  }

  @override
  void horche(void Function()? beiNeuem) {
    if (!_aufAndroid) return;
    _kanal.setMethodCallHandler(beiNeuem == null
        ? null
        : (aufruf) async {
            if (aufruf.method == 'neu') beiNeuem();
            return null;
          });
  }
}

/// Haelt, was geteilt wurde, bis es verschickt oder verworfen ist.
///
/// KEIN TEIL DES APPSTATE: es gehoert der Oberflaeche, genau wie der
/// Entwurf im Eingabefeld. Gesendet wird ausschliesslich ueber den Rueckruf
/// in [sendeVorbereitete], den die Oberflaeche auf Knopfdruck aufruft.
class TeilenAblauf extends ChangeNotifier {
  TeilenAblauf(this.quelle) {
    quelle.horche(() => unawaited(pruefe()));
  }

  final TeilenQuelle quelle;

  Geteiltes? _wartend;

  /// Geteilt, aber noch keinem Chat zugeordnet.
  Geteiltes? get wartend => _wartend;

  String? _zielChat;
  List<GeteiltesBild> _vorbereitet = const [];
  bool _sendet = false;

  /// Was in diesem Augenblick hinausgeht.
  GeteiltesBild? _unterwegs;
  bool _entsorgt = false;

  /// Ob gerade Bilder hinausgehen.
  bool get sendet => _sendet;

  /// Die Bilder, die fuer [chatId] bereitliegen und auf "Senden" warten.
  List<GeteiltesBild> vorbereitetFuer(String chatId) =>
      chatId == _zielChat ? List.unmodifiable(_vorbereitet) : const [];

  /// Fragt die Quelle, ob es Neues gibt. Neues ersetzt, was noch auf die Wahl
  /// des Chats wartet — wer zweimal teilt, meint das zweite.
  Future<void> pruefe() async {
    final neu = await quelle.hole();
    if (neu == null) return;
    if (_entsorgt) {
      await _loesche(neu.bilder);
      return;
    }
    final alt = _wartend;
    _wartend = neu;
    notifyListeners();
    if (alt != null) await _loesche(alt.bilder);
  }

  /// "Abbrechen", waehrend noch kopiert wird.
  Future<void> brichKopierenAb() async {
    if (_wartend?.kommtNoch != true) return;
    _wartend = null;
    notifyListeners();
    await quelle.brichAb();
  }

  /// Ordnet das Wartende dem Chat [chatId] zu und gibt den Text fuer das
  /// Eingabefeld zurueck (oder null). HIER WIRD NICHTS GESENDET.
  ///
  /// Waehrend [sendet] bleibt das Wartende liegen: sonst koennte die neue Wahl
  /// die Kopie wegraeumen, die gerade hinausgeht. Die Oberflaeche fragt in
  /// der Zeit gar nicht erst.
  String? ordneZu(String chatId) {
    final g = _wartend;
    if (g == null || g.kommtNoch || _sendet) return null;
    _wartend = null;
    if (g.bilder.isNotEmpty) {
      if (_zielChat == chatId) {
        _vorbereitet = [..._vorbereitet, ...g.bilder];
      } else {
        // Was fuer einen anderen Chat bereitlag, geht: die neue Wahl gilt.
        final alt = _vorbereitet;
        _vorbereitet = g.bilder;
        _zielChat = chatId;
        unawaited(_loesche(alt));
      }
    }
    notifyListeners();
    return g.text;
  }

  /// "Abbrechen" bei der Wahl des Chats.
  Future<void> verwirfWartendes() async {
    final g = _wartend;
    if (g == null) return;
    if (g.kommtNoch) return brichKopierenAb();
    _wartend = null;
    notifyListeners();
    await _loesche(g.bilder);
  }

  /// Das Kreuz an den bereitliegenden Bildern.
  Future<void> verwirfVorbereitete() async {
    if (_sendet) return;
    final alt = _vorbereitet;
    _vorbereitet = const [];
    _zielChat = null;
    notifyListeners();
    await _loesche(alt);
  }

  /// Alles weg — wenn die Identitaet geloescht wird, und mit der Oberflaeche.
  Future<void> verwirfAlles() async {
    final weg = [
      ...?_wartend?.bilder,
      for (final b in _vorbereitet)
        // GEHT NUR DAS FENSTER, laeuft das Senden weiter (buehne.dart). Die
        // Datei darunter wegzuziehen hiesse, dass sie womoeglich nie ankommt;
        // sie geht danach weg, siehe [sendeVorbereitete].
        if (!_entsorgt || !identical(b, _unterwegs)) b,
    ];
    _wartend = null;
    _vorbereitet = const [];
    _zielChat = null;
    if (!_entsorgt) notifyListeners();
    await _loesche(weg);
  }

  /// Schickt die fuer [chatId] bereitliegenden Bilder, eines nach dem anderen.
  ///
  /// [sende] gibt true, wenn das Bild erledigt ist (verschickt, oder der
  /// Nutzer wollte es nach der Rueckfrage doch nicht). Bei false haelt der
  /// Ablauf an, und dieses Bild und alle danach bleiben fuer einen neuen
  /// Versuch liegen. Rueckgabe: wie viele erledigt wurden.
  Future<int> sendeVorbereitete(
      String chatId, Future<bool> Function(GeteiltesBild bild) sende) async {
    if (_sendet || chatId != _zielChat) return 0;
    _sendet = true;
    notifyListeners();
    var erledigt = 0;
    try {
      while (!_entsorgt && _zielChat == chatId && _vorbereitet.isNotEmpty) {
        final b = _unterwegs = _vorbereitet.first;
        if (!await sende(b)) {
          // Ohne Oberflaeche versucht es niemand noch einmal.
          if (_entsorgt) await _loesche([b]);
          break;
        }
        _vorbereitet = [
          for (final x in _vorbereitet)
            if (!identical(x, b)) x,
        ];
        erledigt++;
        await _loesche([b]);
        if (!_entsorgt) notifyListeners();
      }
      if (_vorbereitet.isEmpty) _zielChat = null;
    } finally {
      _sendet = false;
      _unterwegs = null;
      if (!_entsorgt) notifyListeners();
    }
    return erledigt;
  }

  Future<void> _loesche(Iterable<GeteiltesBild> bilder) async {
    for (final b in bilder) {
      try {
        await b.datei.delete();
      } catch (_) {
        // Schon weg, oder spaetestens beim naechsten Start (TeilenKanal.kt).
      }
    }
  }

  @override
  void dispose() {
    _entsorgt = true;
    quelle.horche(null);
    unawaited(verwirfAlles());
    super.dispose();
  }
}
