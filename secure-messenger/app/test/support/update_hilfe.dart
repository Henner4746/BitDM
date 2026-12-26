// update_hilfe.dart — Listen fuer die Tests des Updaters, unterschrieben mit einem Schluessel, den
// es nur fuer die Dauer eines Laufs gibt. Er steht in keiner Datei.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:bitdm/core/anhang/abbruch.dart';
import 'package:bitdm/core/update/update_art.dart';
import 'package:bitdm/core/update/update_einrichter.dart';
import 'package:bitdm/core/update/update_laden.dart';
import 'package:bitdm/core/update/update_liste.dart';
import 'package:cryptography/dart.dart';
import 'package:pointycastle/export.dart';

class WegwerfSchluessel {
  WegwerfSchluessel._(this.kennung, this._n, this._d);

  /// 2048 Bit statt der 4096 von Henrik: gerechnet wird genauso, nur schneller.
  factory WegwerfSchluessel.neu({String kennung = 'abcdef01'}) {
    final zufall = Random.secure();
    final quelle = FortunaRandom()
      ..seed(KeyParameter(
          Uint8List.fromList([for (var i = 0; i < 32; i++) zufall.nextInt(256)])));
    final paar = (RSAKeyGenerator()
          ..init(ParametersWithRandom(
              RSAKeyGeneratorParameters(BigInt.from(65537), 2048, 64), quelle)))
        .generateKeyPair();
    return WegwerfSchluessel._(
        kennung, paar.privateKey.modulus!, paar.privateKey.privateExponent!);
  }

  final String kennung;
  final BigInt _n, _d;

  UpdateSchluessel get oeffentlich => UpdateSchluessel(kennung, _n.toRadixString(16));
  BigInt get modulus => _n;

  static const _vorspann = '3031300d060960864801650304020105000420';

  /// [block]: was statt des richtigen Blocks unterschrieben wird, als Hexzeichen.
  Uint8List unterschreibe(List<int> daten, {String Function(String richtig)? block}) {
    final ende = '00$_vorspann${hexVon(const DartSha256().hashSync(daten).bytes)}';
    var b = '0001${'f' * (512 - 4 - ende.length)}$ende';
    if (block != null) b = block(b);
    return bytes(BigInt.parse(b, radix: 16).modPow(_d, _n));
  }

  Uint8List bytes(BigInt z) {
    final h = z.toRadixString(16).padLeft(512, '0');
    return Uint8List.fromList(
        [for (var i = 0; i < 512; i += 2) int.parse(h.substring(i, i + 2), radix: 16)]);
  }

  String zeile(List<int> daten) => 'unterschrift $kennung ${base64.encode(unterschreibe(daten))}\n';
}

/// Der unterschriebene Teil.
String listenText({
  String kopf = 'BitDM-Update 1',
  String fassung = '3.0.1',
  String gueltigBis = '2027-07-15',
  List<String>? dateien,
}) =>
    [
      kopf,
      'fassung $fassung',
      'gueltig-bis $gueltigBis',
      ...dateien ??
          [
            for (final (system, name) in [
              ('windows-setup', 'bitdm-windows-setup-$fassung.exe'),
              ('linux-x64', 'bitdm-linux-x64-$fassung.tar.gz'),
              ('mac', 'BitDM-$fassung-mac.dmg'),
              ('android', 'bitdm-$fassung.apk'),
            ])
              'datei $system $name 1000 ${'0f' * 32}'
          ],
      'ende\n',
    ].join('\n');

Uint8List unterschrieben(String text, WegwerfSchluessel s) =>
    Uint8List.fromList([...latin1.encode(text), ...ascii.encode(s.zeile(latin1.encode(text)))]);

String sha256Von(List<int> b) => hexVon(const DartSha256().hashSync(b).bytes);

/// Ein Server, wie er unter dateien.bitdm.net steht: `/update/<fassung>/<name>`.
class UpdateServer {
  UpdateServer._(this._server);

  static Future<UpdateServer> starte() async {
    final s = UpdateServer._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));
    s._server.listen((r) async {
      s.anfragen.add('${r.method} ${r.uri.path}');
      s.koepfe.add({
        r.headers.toString().split('\n').map((z) => z.split(':').first.trim().toLowerCase())
      }.expand((e) => e).where((e) => e.isNotEmpty).toSet());
      s.bereiche.add(r.headers.value('range'));
      final eigen = s.antworte;
      if (eigen != null && await eigen(r)) return;
      final b = s.dateien[r.uri.path];
      if (b == null) {
        r.response.statusCode = 404;
        await r.response.close();
        return;
      }
      final ab = RegExp(r'^bytes=(\d+)-$').firstMatch(r.headers.value('range') ?? '')?[1];
      final von = ab == null ? 0 : int.parse(ab);
      if (von > 0 && s.kannFortsetzen) {
        r.response
          ..statusCode = 206
          ..headers.set('content-range', 'bytes $von-${b.length - 1}/${b.length}');
      }
      final rest = b.sublist(s.kannFortsetzen ? von : 0);
      r.response.contentLength = rest.length;
      r.response.add(rest);
      await r.response.close();
    }, onError: (_) {});
    return s;
  }

  final HttpServer _server;
  final dateien = <String, List<int>>{};
  final anfragen = <String>[];

  /// Welche Kopfzeilen je Anfrage ankamen, und das "Range" daraus.
  final koepfe = <Set<String>>[];
  final bereiche = <String?>[];
  bool kannFortsetzen = true;

  /// Antwortet selbst und sagt dann true.
  Future<bool> Function(HttpRequest r)? antworte;

  Uri get basis => Uri.parse('http://127.0.0.1:${_server.port}');

  void lege(String fassung, String name, List<int> b) => dateien['/update/$fassung/$name'] = b;

  /// Legt Paket und Liste fuer [system] hin.
  void gibHeraus(WegwerfSchluessel s, String fassung, String system, String name, List<int> paket,
      {String gueltigBis = '2099-01-01', String? sha256, int? groesse}) {
    lege(fassung, name, paket);
    lege(
        fassung,
        'liste',
        unterschrieben(
            listenText(fassung: fassung, gueltigBis: gueltigBis, dateien: [
              'datei $system $name ${groesse ?? paket.length} ${sha256 ?? sha256Von(paket)}'
            ]),
            s));
  }

  Future<void> halt() => _server.close(force: true);
}

/// Der Einrichter ohne System dahinter: merkt sich, was er tun sollte.
class EinrichterAttrappe extends UpdateEinrichter {
  EinrichterAttrappe({this.welche = UpdateArt.linuxOrdner, Directory? wo})
      : wo = wo ?? Directory('/gibt/es/nicht');
  UpdateArt welche;
  final Directory wo;

  /// Was [richteEin] wirft, statt etwas zu tun.
  Object? wirft;

  /// Haelt [richteEin] an.
  Completer<void>? haelt;
  final auftraege = <UpdateAuftrag>[];
  var geraeumt = 0;

  @override
  Future<UpdateArt> art() async => welche;
  @override
  Future<Directory> ordner() async => Directory('${wo.path}/update');
  @override
  Future<Directory> bereiteOrdner() async => wo.existsSync() ? super.bereiteOrdner() : ordner();
  @override
  Future<void> raeume() async => geraeumt++;
  @override
  Future<void> richteEin(UpdateAuftrag a) async {
    await haelt?.future;
    if (wirft case final w?) throw w;
    auftraege.add(a);
    await a.schliesse();
    await a.beende();
  }
}

/// Ein Lader ohne Netz und ohne Platte, fuer Widget-Tests: die Uhr dort steht, und auf eine echte
/// Antwort wartete er ewig.
class LaderAttrappe extends UpdateLader {
  LaderAttrappe(this.ich) : super(basis: Uri.parse('http://127.0.0.1:1'));
  final WegwerfSchluessel ich;
  int groesse = 60060393;

  /// Wirft beim Laden des Pakets.
  Object? wirft;

  /// Haelt das Paket bei [anteil] an.
  Completer<void>? haelt;
  double anteil = .42;
  final geholt = <String>[];

  @override
  Future<Uint8List> liste(String fassung, {Abbruch? abbruch}) async {
    geholt.add('liste $fassung');
    return unterschrieben(
        listenText(fassung: fassung, gueltigBis: '2999-01-01', dateien: [
          for (final a in UpdateArt.values)
            if (a.laedt) 'datei ${a.system} ${a.dateiname(fassung)} $groesse ${'a' * 64}'
        ]),
        ich);
  }

  @override
  Future<File> paket(UpdateDatei datei,
      {required String fassung,
      required Directory ordner,
      void Function(double anteil)? fortschritt,
      Abbruch? abbruch}) async {
    geholt.add(datei.name);
    fortschritt?.call(anteil);
    if (haelt case final h?) await (abbruch?.oder(h.future) ?? h.future);
    if (wirft case final w?) throw w;
    return File('${ordner.path}/${datei.name}');
  }
}
