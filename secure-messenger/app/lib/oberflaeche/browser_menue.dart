// browser_menue.dart — kein Rechtsklickmenue des Browsers ueber dem eigenen.
//
// Ein Rechtsklick auf eine Nachricht oder eine Chatzeile oeffnet das Menue der
// App; der Browser legte seines obendrauf (Nachttest vom 22.12.2026).
//
// NUR UEBER DIESEN STELLEN, nicht ueberall: in den Eingabefeldern ist das
// Menue des Browsers das richtige (Einfuegen, Rechtschreibung,
// Passwortmanager). Deshalb schaltet der Zeiger es beim Darueberfahren ab und
// beim Verlassen wieder an.

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class OhneBrowserMenue extends StatefulWidget {
  const OhneBrowserMenue({
    super.key,
    required this.child,
    this.imBrowser = kIsWeb,
    this.aus = BrowserContextMenu.disableContextMenu,
    this.an = BrowserContextMenu.enableContextMenu,
  });

  final Widget child;

  /// Ausserhalb des Browsers gibt es das Menue nicht, und die Schalter dafuer
  /// werfen dort.
  final bool imBrowser;
  final Future<void> Function() aus, an;

  @override
  State<OhneBrowserMenue> createState() => _OhneBrowserMenueState();
}

class _OhneBrowserMenueState extends State<OhneBrowserMenue> {
  bool _darueber = false;

  void _setze(bool darueber) {
    if (_darueber == darueber) return;
    _darueber = darueber;
    darueber ? widget.aus() : widget.an();
  }

  @override
  void dispose() {
    // Verschwindet die Stelle unter dem Zeiger (der Chat geht auf), kommt kein
    // onExit mehr. Ohne das bliebe das Browser-Menue auch in den Feldern aus.
    _setze(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => !widget.imBrowser
      ? widget.child
      : MouseRegion(
          // NICHT `opaque: false`. Das heisst "ich bin nicht getroffen", und dann
          // erfaehrt auch alles DARUEBER nichts von der Beruehrung: nach rechts
          // wischen zum Antworten ging im Browser am Handy nie (Funktionstest vom
          // 25.12.2026, B-014).
          onEnter: (_) => _setze(true),
          onExit: (_) => _setze(false),
          child: widget.child,
        );
}
