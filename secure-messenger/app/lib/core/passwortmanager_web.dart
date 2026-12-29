// passwortmanager_web.dart — der Passwortmanager im Browser. Die Arbeit macht
// web/passwortmanager.js; dort steht, warum es zwei Wege gibt.
import 'dart:js_interop';

import 'passwortmanager.dart';

@JS('bitdmPasswortmanager')
external _Js? get _js;

extension type _Js._(JSObject _) implements JSObject {
  external bool knopfWeg();
  external JSPromise<_Antwort> speichere(String name, String woerter);
  external JSPromise<_Antwort> hole();
  external JSPromise<_Antwort> formularSpeichern(_Texte t, String name, String woerter);
  external JSPromise<_Antwort> formularHolen(_Texte t);
  external void brichAb();
}

extension type _Antwort._(JSObject _) implements JSObject {
  external String get stand;
  external String? get text;
}

extension type _Texte._(JSObject _) implements JSObject {
  external factory _Texte(
      {String titel, String text, String name, String woerter, String ja, String nein});
}

Passwortmanager passwortmanagerHier() => BrowserPasswortmanager();

class BrowserPasswortmanager extends Passwortmanager {
  PmWeg _weg = PmWeg.keiner;
  @override
  PmWeg get weg => _weg;

  @override
  Future<void> frage() async {
    try {
      final js = _js;
      _weg = js == null
          ? PmWeg.keiner
          : js.knopfWeg()
              ? PmWeg.browser
              : PmWeg.formular;
    } on Object {
      _weg = PmWeg.keiner;
    }
  }

  @override
  void brichAb({bool geloescht = false}) => _js?.brichAb();

  @override
  Future<PmStand> gibWeiter(String name, String woerter, {PmFormular? formular}) async {
    final js = _js!;
    final a = await (formular == null
            ? js.speichere(name, woerter)
            : js.formularSpeichern(_texte(formular), name, woerter))
        .toDart;
    return switch (a.stand) {
      'browserFragt' => PmStand.browserFragt,
      'abgebrochen' => PmStand.abgebrochen,
      _ => PmStand.fehler,
    };
  }

  @override
  Future<({PmStand stand, String? text})> laesstWaehlen({PmFormular? formular}) async {
    final js = _js!;
    final a = await (formular == null ? js.hole() : js.formularHolen(_texte(formular))).toDart;
    return (
      stand: switch (a.stand) {
        'geholt' => PmStand.geholt,
        'abgebrochen' => PmStand.abgebrochen,
        'nichtsDa' => PmStand.nichtsDa,
        _ => PmStand.fehler,
      },
      text: a.text,
    );
  }

  static _Texte _texte(PmFormular f) => _Texte(
      titel: f.titel, text: f.text, name: f.name, woerter: f.woerter, ja: f.ja, nein: f.nein);
}
