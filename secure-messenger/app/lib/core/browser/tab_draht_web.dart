// Der Zweig fuer den Browser: der eine Platz ueber Web Locks, der Draht ueber
// BroadcastChannel. Der Ablauf dazu steht in tab_waechter.dart.
//
// NUR INNERHALB DIESER HERKUNFT. Web Locks, BroadcastChannel und localStorage
// gelten je Herkunft und Profil; ein privates Fenster ist ein eigenes.

import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math';

import 'package:web/web.dart' as web;

import 'browser_zugang_web.dart';
import 'tab_waechter.dart';

const String _platzName = 'bitdm-tab';
const String _postSchluessel = 'bitdm-tab-post';
const String _abgabeSchluessel = 'bitdm-tab-abgegeben';

/// Der Zettel fuer die neu geladene Seite. sessionStorage gilt nur in diesem
/// Tab und uebersteht das Neuladen; darin steht nichts als eine Eins.
void _merkeAbgabe() {
  try {
    web.window.sessionStorage.setItem(_abgabeSchluessel, '1');
  } catch (_) {
    // Gesperrter Speicher: dann wie vorher, nur eben manchmal langsamer.
  }
}

/// Liest den Zettel und wirft ihn weg: er gilt fuer genau einen Start.
bool _nimmAbgabe() {
  try {
    final da = web.window.sessionStorage.getItem(_abgabeSchluessel) != null;
    if (da) web.window.sessionStorage.removeItem(_abgabeSchluessel);
    return da;
  } catch (_) {
    return false;
  }
}

TabWaechter browserTabWaechter() {
  // "ZURUECK" KANN DIE SEITE SO WIEDERBRINGEN, WIE SIE WAR (Safari; Chrome tat
  // es im Versuch nicht, es laesst sie bei offener Leitung fallen). Den Platz
  // hat dann vielleicht laengst ein anderer Tab, und dieser hier arbeitete auf
  // seiner alten Kopie der Datenbank weiter. Also von vorn. NICHT, wenn es die
  // Identitaet nur in diesem Arbeitsspeicher gibt: das Neuladen kostete sie.
  web.window.addEventListener(
      'pageshow',
      ((web.PageTransitionEvent e) {
        if (e.persisted && !browserNurHierGemerkt()) browserNeuLaden();
      }).toJS);
  return TabWaechter(
    platz: _platz(),
    funk: _funk(),
    neuLaden: () {
      _merkeAbgabe();
      browserNeuLaden();
    },
    ebenAbgegeben: _nimmAbgabe,
    sichtbar: () => web.document.visibilityState == 'visible',
    liesNurDort: browserNurHierGemerkt,
  );
}

TabPlatz _platz() {
  // Nur in einem sicheren Kontext da (https oder localhost) und erst ab
  // Chrome 69, Firefox 96, Safari 15.4.
  if ((web.window.navigator as JSObject)['locks'] != null) return _WebLocks();
  final platz = HerzschlagPlatz(
    // NICHT 1 << 32: das ist in JavaScript 0, und nextInt(0) wirft.
    ich: '${Random.secure().nextInt(0x7fffffff)}',
    lies: () => web.window.localStorage.getItem(_platzName),
    schreibe: (w) => web.window.localStorage.setItem(_platzName, w),
    loesche: () => web.window.localStorage.removeItem(_platzName),
    jetzt: () => DateTime.now().millisecondsSinceEpoch,
  );
  web.window.addEventListener(
      'storage',
      ((web.StorageEvent e) {
        if (e.key == _platzName) platz.pruefe();
      }).toJS);
  // Beim Schliessen und Neuladen gleich frei machen.
  web.window
      .addEventListener('pagehide', ((web.Event _) => platz.gibFrei()).toJS);
  return platz;
}

class _WebLocks implements TabPlatz {
  /// Solange er offen ist, gehoert der Platz diesem Tab: der Browser gibt ihn
  /// her, sobald das Versprechen erfuellt ist — oder der Tab weg ist.
  Completer<JSAny?>? _halten;

  @override
  void Function()? beiVerlust;

  @override
  Future<bool> nimm({bool mitGewalt = false}) async {
    final antwort = Completer<bool>();
    final halten = Completer<JSAny?>();

    JSAny? bekommen(web.Lock? platz) {
      if (platz == null) {
        antwort.complete(false);
        return null;
      }
      _halten = halten;
      antwort.complete(true);
      return halten.future.toJS;
    }

    web.window.navigator.locks
        .request(
          _platzName,
          mitGewalt
              ? web.LockOptions(steal: true)
              : web.LockOptions(ifAvailable: true),
          bekommen.toJS,
        )
        .toDart
        .then((_) {}, onError: (Object _) {
      if (!antwort.isCompleted) {
        // Der Browser gibt die Sperre gar nicht her (gesperrter Speicher).
        // Dann arbeiten wie vor der Tab-Sperre, statt BitDM auszusperren.
        antwort.complete(true);
      } else if (identical(_halten, halten)) {
        // AbortError: ein anderer Tab hat ihn mit Gewalt genommen.
        _halten = null;
        beiVerlust?.call();
      }
    });
    return antwort.future;
  }

  @override
  void gibFrei() {
    final halten = _halten;
    _halten = null;
    halten?.complete(null);
  }
}

TabFunk _funk() => (web.window as JSObject).has('BroadcastChannel')
    ? _KanalFunk()
    : _SpeicherFunk();

Map<String, String>? _lies(String? roh) {
  if (roh == null) return null;
  try {
    return (jsonDecode(roh) as Map).cast<String, String>();
  } catch (_) {
    return null;
  }
}

class _KanalFunk implements TabFunk {
  final _kanal = web.BroadcastChannel(_platzName);

  @override
  void sende(Map<String, String> nachricht) =>
      _kanal.postMessage(jsonEncode(nachricht).toJS);

  @override
  void horche(void Function(Map<String, String>) beiNachricht) {
    _kanal.onmessage = ((web.MessageEvent e) {
      final daten = e.data;
      final n = _lies(daten.isA<JSString>() ? (daten as JSString).toDart : null);
      if (n != null) beiNachricht(n);
    }).toJS;
  }
}

/// Ohne BroadcastChannel: ein Eintrag in localStorage, der gleich wieder
/// verschwindet. Die anderen Tabs sehen ihn als storage-Ereignis.
class _SpeicherFunk implements TabFunk {
  @override
  void sende(Map<String, String> nachricht) {
    web.window.localStorage.setItem(_postSchluessel, jsonEncode(nachricht));
    web.window.localStorage.removeItem(_postSchluessel);
  }

  @override
  void horche(void Function(Map<String, String>) beiNachricht) {
    web.window.addEventListener(
        'storage',
        ((web.StorageEvent e) {
          if (e.key != _postSchluessel) return;
          final n = _lies(e.newValue);
          if (n != null) beiNachricht(n);
        }).toJS);
  }
}
