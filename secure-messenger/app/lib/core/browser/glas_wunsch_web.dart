// glas_wunsch_web.dart — siehe glas_wunsch.dart.
import 'dart:js_interop';

import 'package:web/web.dart' as web;

const _durchsicht = '(prefers-reduced-transparency: reduce)', _kontrast = '(prefers-contrast: more)';

bool _gilt(String frage) => web.window.matchMedia(frage).matches;

({bool ohneTransparenz, bool mehrKontrast}) glasWunsch() =>
    (ohneTransparenz: _gilt(_durchsicht), mehrKontrast: _gilt(_kontrast));

// DIE ABFRAGEN FESTHALTEN: Safari raeumt sie sonst weg, und niemand meldet mehr etwas.
final _fragen = <web.MediaQueryList>[];

void glasWunschHorche(void Function() neu) {
  final horcher = ((web.Event _) => neu()).toJS;
  for (final f in const [_durchsicht, _kontrast]) {
    _fragen.add(web.window.matchMedia(f)..addEventListener('change', horcher));
  }
}
