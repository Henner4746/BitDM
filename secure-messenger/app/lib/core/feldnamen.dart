// feldnamen.dart — am Mac heissen Textfelder fuer die Bedienungshilfen, wie sie heissen.
//
// WAS SONST GESCHAH (nachgemessen am 25.12.2026): Flutter legt den Bedienungshilfen am Mac
// fuer jedes Textfeld eines von AppKit hin und sagt ihm nicht, wie es heisst. Das Suchfeld,
// das Passwort, die Nachricht: ueberall nur "Textfeld". Auf allen anderen Plattformen kommt
// der Name an.
//
// Deshalb sagt Dart dem Mac, wo gerade welches Feld liegt, und macos/Runner/Feldname.swift
// gibt es ihm weiter. NUR, SOLANGE JEMAND ZUHOERT: ohne Bedienungshilfen gibt es keinen
// Vorlesebaum, und dann geschieht hier nichts.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

abstract final class Feldnamen {
  static const _kanal = MethodChannel('bitdm/fenster');
  static bool _horcht = false;
  static List<Object> _zuletzt = const [];

  /// Einmal beim Start. Tut anderswo als am Mac nichts.
  static void horche() {
    if (_horcht || kIsWeb || defaultTargetPlatform != TargetPlatform.macOS) return;
    _horcht = true;
    // Nach dem Zeichnen jedes Bildes, das ohnehin entsteht.
    SchedulerBinding.instance.addPersistentFrameCallback((_) => _sieh());
  }

  static void _sieh() {
    if (!SemanticsBinding.instance.semanticsEnabled) return;
    final jetzt = <Object>[
      for (final v in RendererBinding.instance.renderViews)
        if (v.owner?.semanticsOwner?.rootSemanticsNode case final wurzel?) ...lies(wurzel),
    ];
    if (listEquals(jetzt, _zuletzt)) return;
    _zuletzt = jetzt;
    unawaited(_schicke(jetzt));
  }

  static Future<void> _schicke(List<Object> felder) async {
    try {
      await _kanal.invokeMethod<void>('feldnamen', felder);
    } on MissingPluginException {
      // Ein Test.
    } on PlatformException {
      // Dann heissen sie weiter "Textfeld".
    }
  }

  /// Alle Textfelder unter [wurzel]: Mitte waagerecht und senkrecht in Punkten des Fensters,
  /// dann der Name, eins hinter dem anderen.
  @visibleForTesting
  static List<Object> lies(SemanticsNode wurzel) {
    final aus = <Object>[];
    void geh(SemanticsNode n, Matrix4 bisher) {
      final d = n.getSemanticsData();
      if (d.flagsCollection.isTextField) {
        final mitte = MatrixUtils.transformRect(bisher, n.rect).center;
        final name = d.label.isNotEmpty ? d.label : d.hint;
        aus.addAll([mitte.dx.roundToDouble(), mitte.dy.roundToDouble(), name]);
      }
      n.visitChildren((k) {
        geh(k, k.transform == null ? bisher : bisher.multiplied(k.transform!));
        return true;
      });
    }

    // Die Wurzel selbst rechnet nur in Bildpunkte um.
    geh(wurzel, Matrix4.identity());
    return aus;
  }
}
