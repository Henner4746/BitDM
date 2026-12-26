// update_linux.dart — der Tausch unter Linux, die Haelfte der ALTEN Fassung.
//
// SO KLEIN WIE MOEGLICH, denn was hier falsch ist, laesst sich beim ersten Update nicht mehr
// nachbessern: es laeuft ja noch die alte. Sie packt aus, startet die neue mit `--tausche`,
// wartet auf deren Zusage und geht. Getauscht, gewartet und notfalls zurueckgetauscht wird in der
// neuen (linux/runner/update_tausch.cc).
//
// DIE ABSPRACHE, zwei Woerter, und sie liegt mit 3.0.0 fest:
//   neu -> alt   "bereit 1\n"  ich laufe auf diesem Rechner und darf tauschen
//   alt -> neu   "los\n"       die Datenbank ist zu; sobald auch diese Leitung zu ist, bin ich weg
// Kommt "bereit" nie, etwa weil eine Bibliothek fehlt, ist noch nichts passiert.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cryptography/dart.dart';
import 'package:flutter/foundation.dart';

import 'update_art.dart';
import 'update_einrichter.dart';
import 'update_liste.dart';

class LinuxEinrichter extends UpdateEinrichter {
  LinuxEinrichter({
    Future<String?> Function()? programmordner,
    this.geduld = const Duration(seconds: 20),
  }) : _programmordner =
            programmordner ?? (() => UpdateEinrichter.frage<String>('ordner'));

  /// Der Ordner, in dem BitDM liegt, wenn er sich tauschen laesst; sonst null. Die Bedingungen
  /// stehen in update_tausch.cc (`update_ordner_taugt`).
  final Future<String?> Function() _programmordner;

  /// So lange darf die neue Fassung brauchen, bis sie "bereit" sagt.
  final Duration geduld;

  /// Nur fuer Tests: die Leitung zur neuen Fassung. Zu geht sie sonst, wenn dieser Prozess endet.
  @visibleForTesting
  IOSink? leitung;

  @override
  Future<UpdateArt> art() async =>
      Platform.version.contains('linux_x64') && await _programmordner() != null
          ? UpdateArt.linuxOrdner
          : UpdateArt.hinweis;

  @override
  Future<void> raeume() => UpdateEinrichter.frage<void>('raeume');

  @override
  Future<Directory> bereiteOrdner() async {
    final o = await super.bereiteOrdner();
    // Lesen duerfte das Paket jeder. Hineinlegen soll keiner etwas. Geht es nicht, macht das auch
    // nichts: geprueft wird vor dem Auspacken noch einmal, im Speicher.
    try {
      await Process.run('chmod', ['700', o.path]);
    } on ProcessException {
      // Ein Linux ohne chmod im Pfad.
    }
    return o;
  }

  @override
  Future<void> richteEin(UpdateAuftrag a) async {
    final programm = await _programmordner();
    if (programm == null) throw const EinrichtenGescheitert('Ordner');

    // GEPRUEFT UND AUSGEPACKT WIRD DERSELBE SPEICHER. Zwischen beidem gibt es keine Datei, die
    // jemand tauschen koennte.
    final Uint8List bytes;
    try {
      bytes = await a.paket.readAsBytes();
    } on FileSystemException {
      throw const EinrichtenGescheitert('Paket weg');
    }
    if (bytes.length != a.soll.groesse || await compute(_sha256, bytes) != a.soll.sha256) {
      throw const EinrichtenGescheitert('andere Datei', falscheDatei: true);
    }

    final Directory neu;
    try {
      // DANEBEN, denn getauscht wird durch Umbenennen, und das geht nur auf derselben Platte. Mit
      // zufaelligem Namen und nur fuer dieses Konto (mkdtemp).
      neu = await Directory(programm).parent.createTemp('.bitdm-tausch-');
    } on FileSystemException catch (e) {
      throw EinrichtenGescheitert('Ordner daneben: ${e.osError?.errorCode}');
    }
    Process? helfer;
    try {
      await _packeAus(bytes, neu);
      helfer = await Process.start('${neu.path}/bitdm', ['--tausche', programm],
          mode: ProcessStartMode.detachedWithStdio);
      await _warteAufZusage(helfer);
    } on Object catch (e) {
      helfer?.kill(ProcessSignal.sigkill);
      try {
        await neu.delete(recursive: true);
      } on FileSystemException {
        // Dann raeumt es [raeume] beim naechsten Start.
      }
      throw e is EinrichtenGescheitert ? e : EinrichtenGescheitert('${e.runtimeType}');
    }

    leitung = helfer.stdin;
    // AB HIER GIBT ES KEIN ZURUECK mehr in dieses Programm.
    await a.schliesse();
    try {
      helfer.stdin.write('los\n');
      // NUR ABSCHICKEN, NICHT ZUMACHEN: dass die Leitung zugeht, ist fuer die neue Fassung das
      // Zeichen, dass dieser Prozess wirklich weg ist.
      await helfer.stdin.flush();
    } on Object {
      // Der Helfer ist gerade gestorben, getauscht wird nichts. Dann eben das alte BitDM.
      await Process.start('$programm/bitdm', [updateMisslungenArgument],
          mode: ProcessStartMode.detached);
    }
    await a.beende();
  }

  static Future<void> _packeAus(Uint8List bytes, Directory ziel) async {
    // tar gibt es auf jedem Linux mit einem Desktop. Ein Eintrag mit ".." kaeme hier nicht
    // hinaus (GNU tar laesst ihn aus), und unterschrieben ist das Paket obendrein.
    final tar = await Process.start(
        'tar', ['-xzf', '-', '--strip-components=1', '--no-same-owner', '-C', ziel.path],
        environment: {'TAR_OPTIONS': '', 'GZIP': '', 'LC_ALL': 'C'});
    unawaited(tar.stdout.drain<void>());
    unawaited(tar.stderr.drain<void>());
    // Bricht tar ab (Platte voll), reisst die Leitung. Der Grund steht dann im Endwert.
    tar.stdin.done.ignore();
    try {
      tar.stdin.add(bytes);
      await tar.stdin.close();
    } on Object {
      // siehe oben
    }
    final aus = await tar.exitCode.timeout(const Duration(minutes: 2), onTimeout: () {
      tar.kill(ProcessSignal.sigkill);
      return -1;
    });
    if (aus != 0) throw EinrichtenGescheitert('tar $aus');
  }

  Future<void> _warteAufZusage(Process helfer) async {
    unawaited(helfer.stderr.drain<void>());
    final erste = await helfer.stdout
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .firstWhere((_) => true, orElse: () => '')
        .timeout(geduld, onTimeout: () => '');
    if (erste != 'bereit 1') throw const EinrichtenGescheitert('neue Fassung startet nicht');
  }

  static String _sha256(Uint8List b) => hexVon(const DartSha256().hashSync(b).bytes);
}
