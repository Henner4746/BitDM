// lager_zugang.dart — welcher Weg zum Zwischenlager hier gilt: `fetch` im
// Browser, HttpClient sonst.
//
// Fuer sich und nicht in dateien_zugang.dart, weil der Kern ihn braucht und von
// der Dateiauswahl nichts wissen soll.
export 'lager_zugang_web.dart' if (dart.library.io) 'lager_zugang_native.dart';
