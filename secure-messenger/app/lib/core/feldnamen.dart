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
    if (!SemanticsBinding.instance.semanticsEnabled) {
      _zuletzt = const [];
      return;
    }
    final jetzt = <Object>[
      for (final v in RendererBinding.instance.renderViews)
        ...lies(v),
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

  /// Alle Textfelder in [ansicht]: Mitte waagerecht und senkrecht in Punkten des Fensters,
  /// dann der Name, eins hinter dem anderen.
  @visibleForTesting
  static List<Object> lies(RenderView ansicht) {
    final wurzel = ansicht.owner?.semanticsOwner?.rootSemanticsNode;
    if (wurzel == null || ansicht.size.isEmpty) return const [];
    // Am Mac rechnet der Vorlesebaum in Bildpunkten, im Test in Punkten.
    final dichte = wurzel.rect.width / ansicht.size.width;
    final aus = <Object>[];
    void geh(SemanticsNode n, Matrix4 bisher) {
      final d = n.getSemanticsData();
      if (d.flagsCollection.isTextField) {
        final mitte = MatrixUtils.transformRect(bisher, n.rect).center / dichte;
        final name = d.label.isNotEmpty ? d.label : d.hint;
        aus.addAll([mitte.dx.roundToDouble(), mitte.dy.roundToDouble(), name]);
      }
      n.visitChildren((k) {
        geh(k, k.transform == null ? bisher : bisher.multiplied(k.transform!));
        return true;
      });
    }

    geh(wurzel, Matrix4.identity());
    return aus;
  }
}
