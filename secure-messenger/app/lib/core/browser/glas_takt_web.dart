// glas_takt_web.dart — siehe glas_takt.dart.
import 'dart:js_interop';

import 'package:web/web.dart' as web;

const _gerechnet = ['swiftshader', 'llvmpipe', 'softpipe', 'basic render', 'software'];

/// Ob hier der Prozessor zeichnet statt einer Grafikkarte. Wer seine Karte nicht nennt, gilt
/// als einer mit Karte: dann zeigt es die Messung.
bool browserOhneGrafik() {
  try {
    final c = web.document.createElement('canvas') as web.HTMLCanvasElement;
    final g = c.getContext('webgl2', {'failIfMajorPerformanceCaveat': true}.jsify());
    if (g == null) return true;
    final gl = g as web.WebGL2RenderingContext;
    var name = _wort(gl.getParameter(web.WebGLRenderingContext.RENDERER));
    // Chrome und Safari nennen dort nur sich selbst. Firefox nennt die Karte und warnt vor der
    // Erweiterung: gefragt wird sie also nur, wo es noetig ist.
    if (name.contains('webkit') && gl.getExtension('WEBGL_debug_renderer_info') != null) {
      name = _wort(gl.getParameter(web.WEBGL_debug_renderer_info.UNMASKED_RENDERER_WEBGL));
    }
    // Ein Browser haelt nur wenige davon zugleich, und Flutter braucht selbst welche.
    (gl.getExtension('WEBGL_lose_context') as web.WEBGL_lose_context?)?.loseContext();
    return _gerechnet.any(name.contains);
  } catch (_) {
    return false;
  }
}

String _wort(JSAny? x) => x.isA<JSString>() ? (x! as JSString).toDart.toLowerCase() : '';

/// Die Uhr, nach der auch Flutter im Browser seine Bilder zaehlt, in Mikrosekunden.
int browserJetzt() => (web.window.performance.now() * 1000).round();

// NICHT ZU SEHEN HEISST: es kommt kein Bild, solange auch immer. Das sagt nichts ueber das Glas.
var _wechsel = 0;
final _horcht = () {
  web.document.addEventListener('visibilitychange', ((web.Event _) => _wechsel++).toJS);
  return true;
}();

/// Ruft [dann], sobald der Browser das naechste Bild annaehme: so lange war er mit dem letzten
/// beschaeftigt. Null, wenn die Seite zwischendurch nicht zu sehen war.
void browserWiederFrei(void Function(int? wann) dann) {
  final vorher = _horcht ? _wechsel : 0;
  web.window.requestAnimationFrame(
      ((JSNumber _) => dann(vorher == _wechsel ? browserJetzt() : null)).toJS);
}
