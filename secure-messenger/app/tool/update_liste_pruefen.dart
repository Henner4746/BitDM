// update_liste_pruefen.dart — prueft eine ausgestellte Liste so, wie es jedes BitDM tut, bevor
// der Relay die Fassung ansagt.
//
//   P=--packages=.dart_tool/package_config.json
//   dart $P tool/update_liste_pruefen.dart 3.0.0 <Ordner>     gegen Dateien
//   dart $P tool/update_liste_pruefen.dart 3.0.0              gegen dateien.bitdm.net
//
// Mit --packages, sonst uebersetzt Dart erst Datenbank und Verschluesselung.
//
// DIESELBEN ZEILEN WIE IN DER APP (update_liste.dart, update_schluessel.dart): was hier durchgeht,
// geht dort durch. Unterschrieben wird mit einem anderen Programm in einer anderen Sprache
// (tools/update_liste/ListeUnterschreiben.java), und genau deshalb lohnt der Vergleich.

import 'dart:io';
import 'dart:typed_data';

import 'package:bitdm/core/update/update_art.dart';
import 'package:bitdm/core/update/update_liste.dart';
import 'package:bitdm/core/update/update_schluessel.dart';
import 'package:cryptography/dart.dart';

Future<void> main(List<String> args) async {
  // --probe <Kennung>:<Modulus>: ein Wegwerf-Schluessel, fuer die Tests.
  final stelle = args.indexOf('--probe');
  var schluessel = updateSchluessel;
  var rest = args;
  if (stelle >= 0) {
    final [kennung, modulus] = args[stelle + 1].split(':');
    schluessel = [UpdateSchluessel(kennung, modulus)];
    rest = [...args.take(stelle), ...args.skip(stelle + 2)];
  }
  if (rest.isEmpty || rest.length > 2 || !updateFassungTaugt(rest.first)) {
    stderr.writeln('dart tool/update_liste_pruefen.dart <Fassung> [<Ordner>]');
    exit(64);
  }
  final fassung = rest.first;
  final hole = rest.length == 2
      ? (String name) => File('${rest[1]}/$name').readAsBytes()
      : (String name) => _vomServer(Uri.parse('$updateBasis/update/$fassung/$name'));

  final UpdateListe liste;
  try {
    liste = UpdateListe.lies(await hole('liste'), schluessel: schluessel);
  } on ListeGiltNicht catch (e) {
    stderr.writeln('Die Liste gilt nicht: ${e.grund.name}');
    exit(1);
  }
  stdout.writeln('Unterschrift stimmt. Fassung ${liste.fassung}, gilt bis vor ${liste.gueltigBis}');
  var schlecht = 0, gut = 0;
  for (final art in UpdateArt.values.where((a) => a.laedt)) {
    String befund;
    try {
      // 0.0.0: hier geht es nicht darum, ob sie neuer ist als irgendwer.
      final d = liste.fuer(
          angesagt: fassung,
          eigene: '0.0.0',
          system: art.system!,
          name: art.dateiname(fassung),
          jetzt: DateTime.now());
      final b = await hole(d.name);
      final stimmt = b.length == d.groesse &&
          hexVon(const DartSha256().hashSync(b).bytes) == d.sha256;
      stimmt ? gut++ : schlecht++;
      befund = stimmt ? 'stimmt (${d.groesse} Byte)' : 'FALSCH: nicht die Datei aus der Liste';
    } on ListeGiltNicht catch (e) {
      if (e.grund == ListenGrund.nichtsFuerHier) {
        befund = 'steht nicht in der Liste, dort kommt nur der Hinweis';
      } else {
        schlecht++;
        befund = 'FALSCH: ${e.grund.name}';
      }
    } on Object catch (e) {
      schlecht++;
      befund = 'FALSCH: $e';
    }
    stdout.writeln('  ${art.system!.padRight(14)} $befund');
  }
  exit(schlecht == 0 && gut > 0 ? 0 : 1);
}

Future<Uint8List> _vomServer(Uri adresse) async {
  final client = HttpClient()..userAgent = null;
  try {
    final anfrage = await client.getUrl(adresse);
    anfrage.followRedirects = false;
    final antwort = await anfrage.close();
    if (antwort.statusCode != 200) throw HttpException('HTTP ${antwort.statusCode}', uri: adresse);
    final b = BytesBuilder(copy: false);
    await antwort.forEach(b.add);
    return b.takeBytes();
  } finally {
    client.close();
  }
}
