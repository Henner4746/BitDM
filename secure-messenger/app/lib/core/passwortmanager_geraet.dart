// passwortmanager_geraet.dart — der Passwortmanager ausserhalb des Browsers. Es gibt ihn
// nur auf Android ab 14; die Gegenstelle ist PasswortmanagerKanal.kt.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'passwortmanager.dart';

Passwortmanager passwortmanagerHier() => defaultTargetPlatform == TargetPlatform.android
    ? GeraetePasswortmanager()
    : const KeinPasswortmanager();

class GeraetePasswortmanager extends Passwortmanager {
  static const MethodChannel _kanal = MethodChannel('bitdm/passwortmanager');

  PmWeg _weg = PmWeg.keiner;
  @override
  PmWeg get weg => _weg;

  @override
  Future<void> frage() async {
    try {
      _weg = await _kanal.invokeMethod<bool>('geht') == true ? PmWeg.system : PmWeg.keiner;
    } on Object {
      _weg = PmWeg.keiner;
    }
  }

  /// Ob das Fenster des Systems gerade offen ist.
  bool _offen = false;

  /// Wartet auf nichts und wirft nichts: das Loeschen soll davon nicht laenger dauern. Ist kein
  /// Fenster offen, geschieht gar nichts.
  @override
  void brichAb({bool geloescht = false}) {
    if (!geloescht || !_offen) return;
    unawaited(_kanal.invokeMethod<void>('brichAb').then((_) {}, onError: (Object _) {}));
  }

  @override
  Future<PmStand> gibWeiter(String name, String woerter, {PmFormular? formular}) async {
    final a = await _frage('speichere', {'name': name, 'woerter': woerter});
    final stand = _stand(a);
    // Beim Speichern kann nichts "geholt" sein.
    return stand == PmStand.geholt ? PmStand.fehler : stand;
  }

  @override
  Future<({PmStand stand, String? text})> laesstWaehlen({PmFormular? formular}) async {
    final a = await _frage('hole');
    final text = a?['text'];
    return (stand: _stand(a), text: text is String ? text : null);
  }

  Future<Map<String, Object?>?> _frage(String was, [Map<String, String>? angaben]) async {
    _offen = true;
    try {
      return await _kanal.invokeMapMethod<String, Object?>(was, angaben);
    } finally {
      _offen = false;
    }
  }

  static PmStand _stand(Map<String, Object?>? a) => switch (a?['stand']) {
        'gespeichert' => PmStand.gespeichert,
        'geholt' => PmStand.geholt,
        'abgebrochen' => PmStand.abgebrochen,
        'nichtsDa' => PmStand.nichtsDa,
        _ => PmStand.fehler,
      };
}
