// Der Zweig fuer Android, Windows und Linux: hier gibt es nichts davon.
// Jeder Aufrufer steht hinter `kIsWeb`; ein Aufruf hier ist ein Fehler im
// Aufrufer und soll laut sein.

import 'dart:typed_data';

import '../lock/fach_ablage.dart';

FachAblage browserFachAblage(String schluessel) =>
    throw UnsupportedError('browserFachAblage gibt es nur im Browser');

Future<void> browserDownload(Uint8List daten, String name) =>
    throw UnsupportedError('browserDownload gibt es nur im Browser');

Future<Uint8List?> browserDateiLesen({String annehmen = '.bitdm'}) =>
    throw UnsupportedError('browserDateiLesen gibt es nur im Browser');

void browserNeuLaden() =>
    throw UnsupportedError('browserNeuLaden gibt es nur im Browser');

void browserNurHier(bool nurHier) =>
    throw UnsupportedError('browserNurHier gibt es nur im Browser');

Future<bool?> browserSpeicherBehalten({required bool eingerichtet}) =>
    throw UnsupportedError('browserSpeicherBehalten gibt es nur im Browser');

void browserTitel(String titel) =>
    throw UnsupportedError('browserTitel gibt es nur im Browser');

void browserSymbol({required bool neu}) =>
    throw UnsupportedError('browserSymbol gibt es nur im Browser');

void browserNetzHorchen(void Function(bool da) beiWechsel) =>
    throw UnsupportedError('browserNetzHorchen gibt es nur im Browser');

bool browserSafariAmMac() => false;

bool browserAlsApp() => false;

bool browserHomeHinweisNoetig() => false;

void browserHomeHinweisMerken() =>
    throw UnsupportedError('browserHomeHinweisMerken gibt es nur im Browser');

void browserHomeHinweisVergessen() =>
    throw UnsupportedError('browserHomeHinweisVergessen gibt es nur im Browser');
