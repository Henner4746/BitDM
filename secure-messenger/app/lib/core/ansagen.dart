// ansagen.dart — am Mac spricht VoiceOver, was sich auf der Seite von selbst meldet.
//
// WAS SONST GESCHAH (nachgemessen am 25.12.2026): Eine neue Nachricht, "Damit ging es nicht
// auf.", "Code falsch" sind in BitDM als `liveRegion` ausgezeichnet. Android, iPhone und der
// Browser sprechen so etwas von selbst. Flutter reicht es am Mac nicht weiter, dort blieb alles
// stumm.
//
// Deshalb sieht Dart nach jedem Bild im Vorlesebaum nach und sagt selbst an, was neu dasteht.
// EINE STELLE FUER ALLE und nicht eine Ansage an jedem der gut dreissig Orte: die vergaesse man
// beim naechsten. NUR, SOLANGE JEMAND ZUHOERT, wie in feldnamen.dart.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

abstract final class Ansagen {
  static bool _horcht = false;

  /// Was beim letzten Bild dastand: je Knoten sein Satz. Null: es hoerte niemand zu.
  static Map<int, String>? _zuletzt;

  /// Einmal beim Start. Tut anderswo als am Mac nichts.
  static void horche() {
    if (_horcht || kIsWeb || defaultTargetPlatform != TargetPlatform.macOS) return;
    _horcht = true;
    SchedulerBinding.instance.addPersistentFrameCallback((_) => _sieh());
  }

  static void _sieh() {
    if (!SemanticsBinding.instance.semanticsEnabled) {
      _zuletzt = null;
      return;
    }
    for (final v in RendererBinding.instance.renderViews) {
      final jetzt = lies(v);
      final satz = neues(_zuletzt, jetzt);
      _zuletzt = jetzt;
      // EINE Ansage je Bild: die zweite schnitte der ersten sonst das Wort ab.
      if (satz.isNotEmpty) {
        unawaited(SemanticsService.sendAnnouncement(v.flutterView, satz, TextDirection.ltr));
      }
    }
  }

  /// Was gegenueber [vorher] zu sagen ist: neue Knoten und solche mit anderem Satz, wie unter
  /// Android. Beim ersten Mal nichts, denn was schon dasteht, liest VoiceOver selbst.
  @visibleForTesting
  static String neues(Map<int, String>? vorher, Map<int, String> jetzt) => vorher == null
      ? ''
      : [
          for (final MapEntry(:key, :value) in jetzt.entries)
            if (value.isNotEmpty && vorher[key] != value) value,
        ].join('\n');

  /// Alle Stellen in [ansicht], die sich melden, mit ihrem Satz.
  @visibleForTesting
  static Map<int, String> lies(RenderView ansicht) {
    final wurzel = ansicht.owner?.semanticsOwner?.rootSemanticsNode;
    final aus = <int, String>{};
    void geh(SemanticsNode n) {
      final d = n.getSemanticsData();
      if (d.flagsCollection.isHidden) return;
      if (d.flagsCollection.isLiveRegion) aus[n.id] = _satz(n, d);
      // Was in [n] aufgeht, steht schon in dessen Daten.
      if (n.mergeAllDescendantsIntoThisNode) return;
      n.visitChildren((k) {
        geh(k);
        return true;
      });
    }

    if (wurzel != null) geh(wurzel);
    return aus;
  }

  /// Der Text des Knotens. Hat er selbst keinen, dann der seiner Teile, aber ohne Knoepfe und
  /// Felder darin: die findet man beim Weitergehen.
  static String _satz(SemanticsNode n, SemanticsData d) {
    final eigen = [d.label, d.value].where((s) => s.trim().isNotEmpty).join(', ');
    if (eigen.isNotEmpty || n.mergeAllDescendantsIntoThisNode) return eigen;
    final teile = <String>[];
    void geh(SemanticsNode k) {
      final kd = k.getSemanticsData();
      final f = kd.flagsCollection;
      if (f.isHidden || f.isButton || f.isTextField) return;
      if (kd.label.trim().isNotEmpty) teile.add(kd.label);
      if (k.mergeAllDescendantsIntoThisNode) return;
      k.visitChildren((e) {
        geh(e);
        return true;
      });
    }

    n.visitChildren((k) {
      geh(k);
      return true;
    });
    return teile.join('\n');
  }
}
