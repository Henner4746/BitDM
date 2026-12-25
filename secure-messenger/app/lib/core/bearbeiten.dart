// bearbeiten.dart — das Menue "Bearbeiten" am Mac wirkt in den Textfeldern von BitDM.
//
// WAS SONST GESCHAH (nachgemessen am 25.12.2026): Die Punkte gingen an ein unsichtbares
// Textfeld, das Flutter dem Mac hinlegt. Das gab nichts an die App weiter: Einsetzen und "Alles
// auswaehlen" taten nichts, Ausschneiden liess den Text stehen, Widerrufen war immer grau.
//
// Jetzt schickt macos/Runner/Bearbeiten.swift den Punkt hierher, und er tut dasselbe wie die
// Taste dazu. Umgekehrt weiss das Menue von hier, was gerade geht. Es fragt danach sofort und
// kann nicht warten, deshalb wird es ihm vorher gesagt, und nur, wenn sich etwas geaendert hat.

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

abstract final class Bearbeiten {
  static const _kanal = MethodChannel('bitdm/bearbeiten');
  static bool _horcht = false;
  static List<String> _zuletzt = const [];

  /// Einmal beim Start. Tut anderswo als am Mac nichts.
  static void horche() {
    if (_horcht || kIsWeb || defaultTargetPlatform != TargetPlatform.macOS) return;
    _horcht = true;
    _kanal.setMethodCallHandler((aufruf) async {
      if (aufruf.method == 'tu') tu('${aufruf.arguments}');
    });
    // Nach jedem Bild, das ohnehin entsteht: Auswahl, Text und Fokus aendern sich nie ohne.
    SchedulerBinding.instance.addPersistentFrameCallback((_) => _sieh());
  }

  static void _sieh() {
    final jetzt = geht();
    if (listEquals(jetzt, _zuletzt)) return;
    _zuletzt = jetzt;
    unawaited(_schicke(jetzt));
  }

  static Future<void> _schicke(List<String> punkte) async {
    try {
      await _kanal.invokeMethod<void>('geht', punkte);
    } on MissingPluginException {
      // Ein Test.
    } on PlatformException {
      // Dann bleibt das Menue, wie es war.
    }
  }

  static BuildContext? get _hier {
    final c = FocusManager.instance.primaryFocus?.context;
    return c != null && c.mounted ? c : null;
  }

  /// Welche Punkte gerade etwas taeten.
  @visibleForTesting
  static List<String> geht() {
    final hier = _hier;
    if (hier == null) return const [];
    final feld = hier.findAncestorStateOfType<EditableTextState>();
    if (feld == null) return const [];
    final w = feld.textEditingValue;
    final auswahl = w.selection.isValid && !w.selection.isCollapsed;
    final schreiben = !feld.widget.readOnly;
    // Aus einem verdeckten Feld (Passwort) kommt nichts heraus.
    final offen = !feld.widget.obscureText;
    return [
      if (schreiben) ...['undo', 'redo', 'paste'],
      if (auswahl && offen) 'copy',
      if (auswahl && offen && schreiben) 'cut',
      if (auswahl && schreiben) 'delete',
      if (w.text.isNotEmpty) 'selectAll',
    ];
  }

  /// Tut [punkt] dort, wo die Schreibmarke steht, auf demselben Weg wie die Taste.
  @visibleForTesting
  static void tu(String punkt) {
    final hier = _hier;
    if (hier == null || !geht().contains(punkt)) return;
    const wie = SelectionChangedCause.keyboard;
    final Intent? was = switch (punkt) {
      'undo' => const UndoTextIntent(wie),
      'redo' => const RedoTextIntent(wie),
      'cut' => const CopySelectionTextIntent.cut(wie),
      'copy' => CopySelectionTextIntent.copy,
      'paste' => const PasteTextIntent(wie),
      // Mit einer Auswahl nimmt das die Auswahl weg.
      'delete' => const DeleteCharacterIntent(forward: false),
      'selectAll' => const SelectAllTextIntent(wie),
      _ => null,
    };
    if (was != null) Actions.maybeInvoke(hier, was);
  }
}
