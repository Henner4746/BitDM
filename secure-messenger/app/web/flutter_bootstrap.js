{{flutter_js}}
{{flutter_build_config}}

// SCHRIFT-ERSATZ VON HIER, NICHT VON GOOGLE (seit 25.09.2026).
// Ohne diese Zeile holt die Flutter-Engine Roboto und fuer jedes Zeichen, das
// keine geladene Schrift hat, eine Noto-Schrift von fonts.gstatic.com. Die
// CSP auf bitdm.net/app/ blockt das ohnehin — dann fehlten die Zeichen, und
// jede Seite verriete Google zumindest den Versuch. Roboto, Emoji und die
// Noto-Schriften liegen unter web/fontfallback/ im selben Pfadschema wie bei
// gstatic und laden erst, wenn ein Zeichen daraus gebraucht wird (siehe
// README.md dort; ein Teil kommt erst beim Ausliefern dazu). Die eigenen
// Sonderzeichen (✓ ◷ ★ …) bringt die App seit 17.10.2026 selbst mit, siehe
// symbolSchriften in lib/themen.dart.
//
// DER START MELDET SICH BEIM LADEBILDSCHIRM (lade.js). Ohne das hing der Balken
// endlos, wenn die Leitung riss: Flutter selbst sagt in dem Fall gar nichts.
{
  const lade = window.bitdmLade || { schritt() {}, fehler() {} };
  const einstellung = { fontFallbackBaseUrl: "fontfallback/" };
  _flutter.loader
    .load({
      config: einstellung,
      onEntrypointLoaded: async (start) => {
        lade.schritt("app");
        try {
          const app = await start.initializeEngine(einstellung);
          lade.schritt("bereit");
          await app.runApp();
        } catch (e) {
          lade.fehler();
          throw e;
        }
      },
    })
    .catch((e) => {
      lade.fehler();
      throw e;
    });
  // Den Zeichenmotor holt der Lader nebenher und legt sein Versprechen hier ab.
  Promise.resolve(window.flutterCanvasKitLoaded).then(
    () => lade.schritt("motor"),
    () => lade.fehler(),
  );
}
