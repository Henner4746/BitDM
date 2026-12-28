// Der Zweig fuer den Browser. Warum es ihn gibt: browser_zugang.dart.

import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../lock/fach_ablage.dart';
import 'home_hinweis.dart';
import 'merkzettel_web.dart';

/// Die Fachdatei der App-Sperre in localStorage.
///
/// WAS DARIN STEHT, IST NICHT GEHEIM — genau wie die Datei auf der Platte:
/// die Nutzlast jedes Fachs ist mit einem Schluessel aus dem Passwort
/// (Argon2id) verschluesselt, der Rest sind Einstellungen. localStorage ist
/// fuer jedes Skript derselben Herkunft lesbar, und das ist hier in Ordnung,
/// weil es fuer die Datei auf der Platte genauso gilt: wer sie hat, hat
/// Rauschen, solange er das Passwort nicht hat.
///
/// localStorage und nicht IndexedDB: synchron, und `setItem` ersetzt den
/// Wert als Ganzes — die Zusage "kein halber Inhalt" haelt der Browser
/// selbst, ohne Nebendatei.
FachAblage browserFachAblage(String schluessel) => EintragFachAblage(
      hole: () => web.window.localStorage.getItem(schluessel),
      setze: (wert) => web.window.localStorage.setItem(schluessel, wert),
      entferne: () => web.window.localStorage.removeItem(schluessel),
      zettel: BrowserMerkzettel('$schluessel$fachZettel'),
    );

/// So endet der Name des Vermerks zu einem Eintrag, der weg soll.
const String fachZettel = '-fach-rest';

/// Bietet [daten] als Download unter [name] an.
///
/// Der Browser entscheidet, wohin — meist ins Download-Verzeichnis, ohne
/// Rueckfrage. Die Sicherung ist mit einem Schluessel aus den zwoelf Woertern
/// verschluesselt (store/sicherung.dart); was hier hinausgeht, ist also
/// dasselbe, was die App auf dem Telefon in einen gewaehlten Ordner legt.
Future<void> browserDownload(Uint8List daten, String name) async {
  final blob = web.Blob(
    [daten.toJS].toJS,
    web.BlobPropertyBag(type: 'application/octet-stream'),
  );
  final adresse = web.URL.createObjectURL(blob);
  final a = web.document.createElement('a') as web.HTMLAnchorElement
    ..href = adresse
    ..download = name
    ..style.display = 'none';
  web.document.body!.append(a);
  a.click();
  a.remove();
  // Nicht sofort freigeben: manche Browser lesen den Blob erst nach dem
  // Klick. Eine Minute ist grosszuegig und haelt nichts Geheimes fest — der
  // Inhalt ist verschluesselt.
  Timer(const Duration(minutes: 1), () => web.URL.revokeObjectURL(adresse));
}

/// Laesst eine Datei waehlen und liefert ihren Inhalt, oder null bei Abbruch.
///
/// [annehmen] ist das accept-Attribut: was die Auswahl anbietet. '.bitdm' fuer
/// eine Sicherung, 'image/*' fuer ein QR-Bild (kontakt_neu.dart).
Future<Uint8List?> browserDateiLesen({String annehmen = '.bitdm'}) async {
  final wahl = web.document.createElement('input') as web.HTMLInputElement
    ..type = 'file'
    ..accept = annehmen
    ..style.display = 'none';
  web.document.body!.append(wahl);
  final fertig = Completer<Uint8List?>();
  wahl.onchange = ((web.Event _) {
    final datei = wahl.files?.item(0);
    if (datei == null) {
      if (!fertig.isCompleted) fertig.complete(null);
      return;
    }
    datei.arrayBuffer().toDart.then(
      (puffer) {
        if (!fertig.isCompleted) fertig.complete(puffer.toDart.asUint8List());
      },
      onError: (Object e) {
        if (!fertig.isCompleted) fertig.completeError(e);
      },
    );
  }).toJS;
  // "cancel" kennen Chrome und Firefox seit 2023; ein Browser ohne es laesst
  // den Future offen — das haelt nichts fest ausser diesem einen Aufruf.
  wahl.oncancel = ((web.Event _) {
    if (!fertig.isCompleted) fertig.complete(null);
  }).toJS;
  wahl.click();
  try {
    return await fertig.future;
  } finally {
    wahl.remove();
  }
}

/// Laedt die Seite neu — fuer den Update-Hinweis: im Browser IST das
/// Aktualisieren, der Server liefert die neue Fassung aus.
void browserNeuLaden() => web.window.location.reload();

/// Wo der arbeitende Tab vermerkt, dass es seine Identitaet nur in seinem
/// Arbeitsspeicher gibt (kein App-Passwort). Ein zweiter Tab warnt daran,
/// bevor er uebernimmt. Nur diese eine Tatsache, kein Name und keine Kennung.
const String _nurHierSchluessel = 'bitdm-tab-nur-hier';

/// Die Rueckfrage des Browsers beim Verlassen ("Website verlassen?"). Den
/// Wortlaut bestimmt er selbst. Ein festes Objekt, damit das Abmelden dasselbe
/// trifft wie das Anmelden.
final JSFunction _verlassenFrage = ((web.BeforeUnloadEvent e) {
  e.preventDefault();
  // Chrome vor 119 und Safari fragen nur, wenn das hier gesetzt ist.
  e.returnValue = 'BitDM';
}).toJS;

/// Vermerkt, ob es die Identitaet nur in diesem Tab gibt — fuer andere Tabs und
/// fuer die Rueckfrage beim Verlassen.
///
/// NUR DANN ANGEMELDET, nicht immer: mit App-Passwort geht beim Neuladen
/// nichts verloren, und eine Seite, die jedes Mal fragt, klickt man weg. In
/// Safari auf dem iPhone fragt der Browser trotz allem nie.
void browserNurHier(bool nurHier) {
  if (nurHier) {
    web.window.addEventListener('beforeunload', _verlassenFrage);
  } else {
    web.window.removeEventListener('beforeunload', _verlassenFrage);
  }
  try {
    final speicher = web.window.localStorage;
    if (nurHier) {
      speicher.setItem(_nurHierSchluessel, '1');
    } else {
      speicher.removeItem(_nurHierSchluessel);
    }
  } catch (_) {
    // Kein localStorage: dann warnt der andere Tab eben nicht.
  }
}

/// Was [browserNurHier] zuletzt vermerkt hat, auch in einem anderen Tab.
bool browserNurHierGemerkt() {
  try {
    return web.window.localStorage.getItem(_nurHierSchluessel) != null;
  } catch (_) {
    return false;
  }
}

/// Bittet den Browser, die Daten von BitDM nicht von selbst wegzuraeumen.
///
/// Ohne die Bitte darf er das, wenn der Platz knapp wird. Chrome und Safari
/// entscheiden still, Firefox FRAGT den Menschen: dort nur, wenn gerade ein
/// App-Passwort festgelegt wurde ([eingerichtet]) — wer ablehnt, soll die
/// Frage nicht bei jedem Start wiedersehen.
///
/// Rueckgabe: ob er es zugesagt hat. Das steht unter Einstellungen > Zugriff —
/// ein Browser, der ablehnt, darf die Daten loeschen, und das soll man wissen.
/// null, wenn er die Frage gar nicht kennt.
Future<bool?> browserSpeicherBehalten({required bool eingerichtet}) async {
  try {
    final nav = web.window.navigator;
    if ((await nav.storage.persisted().toDart).toDart) return true;
    if (!eingerichtet && nav.userAgent.contains('Firefox/')) return false;
    return (await nav.storage.persist().toDart).toDart;
  } catch (_) {
    return null;
  }
}

/// Wo gemerkt wird, dass der "Zum Home-Bildschirm"-Hinweis geschlossen wurde.
/// Nur diese eine Tatsache, kein Name und keine Kennung.
const String _homeHinweisSchluessel = 'bitdm-home-hinweis';

/// Setzt den Namen des Tabs.
void browserTitel(String titel) {
  if (web.document.title != titel) web.document.title = titel;
}

/// Zeigt das Symbol des Tabs mit oder ohne Punkt. Viele Tabs sind so schmal,
/// dass vom Namen (und der Zahl darin) nichts zu sehen ist.
void browserSymbol({required bool neu}) {
  final ziel = neu ? 'favicon-neu.png' : 'favicon.png';
  final link = web.document.querySelector('link[rel="icon"]');
  if (link != null && link.getAttribute('href') != ziel) {
    link.setAttribute('href', ziel);
  }
}

/// Meldet, wenn der Rechner sein Netz verliert (false) oder wieder hat (true).
void browserNetzHorchen(void Function(bool da) beiWechsel) {
  web.window
    ..addEventListener('offline', ((web.Event _) => beiWechsel(false)).toJS)
    ..addEventListener('online', ((web.Event _) => beiWechsel(true)).toJS);
}

/// Ob das hier Safari am Mac ist (dort heisst es "Zum Dock hinzufuegen").
bool browserSafariAmMac() {
  final nav = web.window.navigator;
  return safariAmMac(
      userAgent: nav.userAgent, beruehrpunkte: nav.maxTouchPoints);
}

/// Ob BitDM vom Home-Bildschirm oder als eigenes Fenster geoeffnet wurde.
bool browserAlsApp() {
  try {
    return web.window.matchMedia('(display-mode: standalone)').matches;
  } catch (_) {
    return false;
  }
}

/// Ob der Hinweis "Zum Home-Bildschirm hinzufuegen" jetzt erscheinen soll:
/// nur in Safari, nicht in der schon hinzugefuegten App und nur, bis er
/// geschlossen wurde. Es geht nichts ueber das Netz.
bool browserHomeHinweisNoetig() {
  try {
    final nav = web.window.navigator;
    return homeHinweisNoetig(
      userAgent: nav.userAgent,
      beruehrpunkte: nav.maxTouchPoints,
      alsApp: browserAlsApp(),
      geschlossen: web.window.localStorage.getItem(_homeHinweisSchluessel) != null,
    );
  } catch (_) {
    return false;
  }
}

/// Merkt, dass der Hinweis geschlossen wurde (bis zum Loeschen).
void browserHomeHinweisMerken() {
  try {
    web.window.localStorage.setItem(_homeHinweisSchluessel, '1');
  } catch (_) {
    // Kein localStorage (privater Tab): der Hinweis kommt beim naechsten
    // Besuch wieder, das ist harmlos.
  }
}

/// Vergisst das wieder: nach dem Loeschen soll nichts daran erinnern, dass hier
/// schon einmal jemand war (AppState.allesLoeschen).
void browserHomeHinweisVergessen() {
  try {
    web.window.localStorage.removeItem(_homeHinweisSchluessel);
  } catch (_) {
    // Kein localStorage: dann steht dort auch nichts.
  }
}
