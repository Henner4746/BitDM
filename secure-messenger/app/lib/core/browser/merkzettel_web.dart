// merkzettel_web.dart — der Vermerk aus store/merkzettel.dart im Browser.

import 'package:web/web.dart' as web;

import '../store/merkzettel.dart';

/// In localStorage, und wo das nicht mehr schreibt, in sessionStorage: das
/// uebersteht wenigstens das Neuladen dieses Tabs. Geht beides nicht, steht er in
/// [nurHier], und wer kann, bringt ihn von dort in IndexedDB unter
/// (dateien_zugang_web.dart).
class BrowserMerkzettel implements Merkzettel {
  const BrowserMerkzettel(this._name);

  final String _name;

  static final Map<String, String> nurHier = {};

  static final List<web.Storage Function()> _speicher = [
    () => web.window.localStorage,
    () => web.window.sessionStorage,
  ];

  @override
  String? lies() {
    for (final s in _speicher) {
      try {
        if (s().getItem(_name) case final wert?) return wert;
      } catch (_) {}
    }
    return nurHier[_name];
  }

  @override
  void schreibe(String wert) {
    for (final s in _speicher) {
      try {
        return s().setItem(_name, wert);
      } catch (_) {}
    }
    nurHier[_name] = wert;
  }

  @override
  void leere() {
    nurHier.remove(_name);
    for (final s in _speicher) {
      try {
        s().removeItem(_name);
      } catch (_) {}
    }
  }
}
