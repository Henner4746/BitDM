// sendefehler.dart — wie eine Zahlung ausgehen kann, wenn sie nicht glatt
// durchging (Wallet.sendeRoh), und was die Antwort eines Knotens heisst.

import 'dart:convert';

import 'esplora.dart';

/// Es ging sicher nichts hinaus: keine Verbindung, oder der Server liess die
/// Anfrage gar nicht erst durch.
class ZahlungNichtGesendet extends EsploraFehler {
  ZahlungNichtGesendet(this.grund) : super(grund.text, grund.status);
  final EsploraFehler grund;
}

/// Der Server hat die Zahlung angesehen und nicht genommen.
class ZahlungAbgelehnt extends EsploraFehler {
  const ZahlungAbgelehnt(super.text, [super.status]);
}

/// Niemand weiss, ob sie ankam. Wer das sieht, darf NIE "nicht gesendet"
/// daraus machen.
class ZahlungUnklar extends EsploraFehler {
  const ZahlungUnklar(super.text, this.txid);
  final String txid;
}

/// Ob ein "Fehler" in Wahrheit heisst: die habe ich schon.
bool schonBekannt(String antwort) {
  final a = antwort.toLowerCase();
  return a.contains('txn-already-in-mempool') ||
      a.contains('txn-already-known') ||
      a.contains('already in block chain') ||
      a.contains('already in utxo set') ||
      a.contains('already in the mempool');
}

/// Warum ein Knoten eine Zahlung ablehnt, soweit es dem Nutzer hilft.
enum Ablehnung { gebuehr, schonAusgegeben, staub, kette, sonst }

Ablehnung ablehnungAus(String antwort) {
  final a = antwort.toLowerCase();
  // VOR DER GEBUEHR: "insufficient fee, rejecting replacement" heisst, dass
  // dieselben Muenzen schon in einer anderen Zahlung stecken. Der Rat "Waehle
  // eine schnellere" verdraengte die erste — wer sie bekommen sollte, ginge
  // leer aus.
  if (a.contains('replacement')) return Ablehnung.schonAusgegeben;
  if (a.contains('fee not met') || a.contains('insufficient fee') ||
      a.contains('min relay fee')) {
    return Ablehnung.gebuehr;
  }
  if (a.contains('missingorspent') || a.contains('mempool-conflict') ||
      a.contains('missing inputs') || a.contains('inputs-spent')) {
    return Ablehnung.schonAusgegeben;
  }
  if (a.contains('dust')) return Ablehnung.staub;
  if (a.contains('too-long-mempool-chain')) return Ablehnung.kette;
  return Ablehnung.sonst;
}

/// Die Meldung des Knotens in kurz — ohne den Rahmen, in dem sie steckt
/// ("sendrawtransaction RPC error: {…}"), und nie eine ganze Webseite.
String? knotenMeldung(String antwort) {
  final m = RegExp(r'"message"\s*:\s*("(?:[^"\\]|\\.)*")').firstMatch(antwort);
  var text = antwort;
  if (m != null) {
    try {
      text = jsonDecode(m.group(1)!) as String;
    } on FormatException {
      return null;
    }
  }
  text = text.replaceAll(RegExp(r'\s+'), ' ').trim();
  // Ein Tag, nicht jedes '<': "min relay fee not met, 0 < 141" ist eins ohne.
  if (text.isEmpty || RegExp(r'<[/!a-zA-Z]').hasMatch(text)) return null;
  return text.length > 120 ? '${text.substring(0, 120)}…' : text;
}
