// app_state_wallet.dart — Zahlungen aus der eingebauten Wallet: senden, was
// darueber vermerkt wird, und ob eine Anfrage schon bezahlt ist.
//
// WARUM EIN EIGENER VERMERK (core/wallet/vermerk.dart): bis 2.2.0 liess sich
// dieselbe Anfrage beliebig oft bezahlen, ohne ein Wort (Nachttest vom
// 22.12.2026, t03 Fund 1), und eine ausgebliebene Antwort sah aus wie "nicht
// gesendet". Beides kostet Geld.
//
// Teil von app_state.dart (part); die Felder stehen dort bei der Wallet.
part of 'app_state.dart';

/// Was ueber die eigene Zahlung zu einer Anfrage bekannt ist.
class Bezahlt {
  const Bezahlt(this.zeit, this.sat, {required this.sicher, this.unklar});
  final DateTime zeit;
  final int sat;

  /// false: es ging etwas hinaus, aber niemand hat es bestaetigt.
  final bool sicher;

  /// Die unklare Zahlung, falls es eine gibt.
  final WalletVermerk? unklar;
}

/// Geworfen, wenn eine Anfrage schon bezahlt ist und niemand gesagt hat, dass
/// es noch einmal sein soll — auch wenn der Beleg vom Zweitgeraet erst kam,
/// als die Rueckfrage schon offen war.
class SchonBezahltException implements Exception {
  const SchonBezahltException(this.stand);
  final Bezahlt stand;
}

/// Die Zahlung ging nicht hinaus, weil sie sich nicht vermerken liess.
class NichtVermerktException implements Exception {
  const NichtVermerktException();
}

/// Es geht schon eine Zahlung hinaus; diese hier hat nicht angefangen.
class ZahlungLaeuftException implements Exception {
  const ZahlungLaeuftException();
}

extension WalletZahlungen on AppState {
  /// Ob ICH die Anfrage [anfrageId] schon bezahlt habe. Aus den eigenen
  /// Belegen im Chat (auch vom Zweitgeraet) und aus den Vermerken hier.
  ///
  /// NUR EIGENE BELEGE: in einer Gruppe zahlt jeder fuer sich, und ein
  /// fremder Beleg darf nicht behaupten, ich haette bezahlt.
  Bezahlt? bezahltStand(String chatId, String anfrageId) {
    DateTime? wann;
    var sat = 0;
    void nimm(DateTime zeit, int s) {
      if (wann != null && !zeit.isAfter(wann!)) return;
      wann = zeit;
      sat = s;
    }

    for (final m in verlaufVon(chatId)) {
      if (!m.isMine || m.kind != MessageKind.zahlungsbeleg) continue;
      final b = Zahlungsbeleg.lies(m.text);
      if (b != null && b.anfrage == anfrageId) nimm(m.timestamp, b.sat);
    }
    WalletVermerk? unklar;
    for (final v in walletVermerke) {
      if (v.chat != chatId || v.anfrage != anfrageId) continue;
      v.unklar ? unklar = v : nimm(v.zeit, v.sat);
    }
    final w = wann;
    if (w != null) return Bezahlt(w, sat, sicher: true, unklar: unklar);
    return unklar == null
        ? null
        : Bezahlt(unklar.zeit, unklar.sat, sicher: false, unklar: unklar);
  }

  /// Zahlungen im Netz dieser Wallet, von denen niemand weiss, ob sie ankamen.
  List<WalletVermerk> get unklareZahlungen => [
        for (final v in walletVermerke)
          if (v.unklar && v.netz == wallet?.netz.code) v,
      ];

  Future<void> _ladeVermerke() async {
    final epoche = _walletEpoche;
    try {
      final v = WalletVermerk.liesAlle(await core.walletVermerke());
      if (epoche == _walletEpoche) walletVermerke = v;
    } on Object {
      // Gesperrt. Geschrieben wird immer auf dem, was in der Datenbank steht
      // ([_aendereVermerke]); verloren geht hier nichts.
    }
  }

  /// Liest, aendert und schreibt die Vermerke — nacheinander: Senden und
  /// Nachsehen laufen zugleich, und einer ueberschriebe sonst den anderen.
  Future<void> _aendereVermerke(
      List<WalletVermerk> Function(List<WalletVermerk>) aendere) {
    final lauf = _vermerkKette.then((_) async {
      final neu = aendere(WalletVermerk.liesAlle(await core.walletVermerke()));
      await core.setzeWalletVermerke(WalletVermerk.alsJson(neu));
      if (!gesperrt) walletVermerke = neu;
      notifyListeners();
    });
    _vermerkKette = lauf.catchError((Object _) {});
    return lauf;
  }

  static List<WalletVermerk> _ohne(List<WalletVermerk> l, String txid) =>
      [for (final v in l) if (v.txid != txid) v];

  /// Vergisst eine unklare Zahlung. Nur auf ausdruecklichen Wunsch.
  Future<void> vergissZahlung(WalletVermerk v) =>
      _aendereVermerke((l) => _ohne(l, v.txid));

  /// Schickt [zahlung] ins Netz und, wenn [chatId] gesetzt ist, den Beleg in
  /// den Chat (Stufe 4). Liefert die txid.
  ///
  /// Wirft [ZahlungNichtGesendet], [ZahlungAbgelehnt] oder [WalletOhneNetz],
  /// wenn sicher nichts gilt, und [ZahlungUnklar], wenn es niemand weiss. Eine
  /// schon bezahlte Anfrage nur mit [nochmal].
  Future<String> sendeAusWallet(GebauteZahlung zahlung,
      {String? chatId, String? zielAdresse, String? anfrageId, bool nochmal = false}) async {
    final w = wallet!;
    if (walletSendet) throw const ZahlungLaeuftException();
    if (!nochmal && chatId != null && anfrageId != null) {
      final b = bezahltStand(chatId, anfrageId);
      if (b != null) throw SchonBezahltException(b);
    }
    walletSendet = true;
    try {
      final v = WalletVermerk(
          txid: zahlung.txid,
          ziel: zielAdresse ?? '',
          sat: zahlung.betrag,
          netz: w.netz.code,
          zeit: DateTime.now().toUtc(),
          chat: chatId,
          anfrage: anfrageId,
          hex: zahlung.hex);
      // Dieselbe Transaktion kann schon unklar dastehen (gleiche Muenzen,
      // gleicher Betrag ergeben dieselbe): dann bleibt sie es auch.
      final vorher = walletVermerke.any((x) => x.txid == v.txid);
      try {
        await _aendereVermerke((l) => [..._ohne(l, v.txid), v]);
      } on Object {
        throw const NichtVermerktException();
      }
      try {
        await w.sende(zahlung);
      } on ZahlungUnklar {
        rethrow;
      } on Object catch (e) {
        final sicherNicht =
            e is ZahlungNichtGesendet || e is ZahlungAbgelehnt || e is WalletOhneNetz;
        // "Nichts gesendet" gilt nur fuer DIESEN Versuch: was aus dem frueheren
        // mit derselben Transaktion wurde, weiss weiter niemand.
        if (!sicherNicht || vorher) throw ZahlungUnklar('$e', v.txid);
        try {
          await vergissZahlung(v);
        } on Object {
          // Gesperrt: dann steht "unklar" da, bis die Wallet nachsieht.
        }
        rethrow;
      }
      if (identical(w, wallet)) walletStand = w.stand;
      await _schliesseAb(v);
    } finally {
      walletSendet = false;
      notifyListeners();
    }
    _frageDanach();
    return zahlung.txid;
  }

  /// Schickt eine unklare Zahlung noch einmal: DIESELBE Transaktion, also nie
  /// eine zweite. Wirft wie [sendeAusWallet]; der Vermerk bleibt dann stehen.
  Future<void> sendeNochmal(WalletVermerk v) async {
    final hex = v.hex;
    if (hex == null) return;
    if (walletSendet) throw const ZahlungLaeuftException();
    walletSendet = true;
    notifyListeners();
    try {
      await wallet!.sendeRoh(hex, v.txid);
      await _schliesseAb(v);
    } finally {
      walletSendet = false;
      notifyListeners();
    }
    _frageDanach();
  }

  /// Fragt den Stand neu ab — erst, wenn eine laufende Abfrage fertig ist:
  /// die kennt die Zahlung noch nicht.
  void _frageDanach() {
    final laeuft = _walletLauf?.$2 ?? Future<void>.value();
    unawaited(laeuft.then((_) => aktualisiereWallet(schnell: true)));
  }

  /// [v] ist angekommen: erst das festhalten, dann der Beleg. Scheitert der
  /// Beleg, ist die Zahlung trotzdem gesendet — er wird nachgeholt.
  Future<void> _schliesseAb(WalletVermerk v) async {
    if (!_schliesstGerade.add(v.txid)) return;
    try {
      Future<void> halteFest({required bool beleg}) async {
        try {
          await _aendereVermerke((l) => [
                ..._ohne(l, v.txid),
                if (v.anfrage != null) v.angekommen(beleg: beleg),
              ]);
        } on Object {
          // Gesperrt: es bleibt "unklar" stehen, und das naechste Nachsehen
          // loest es auf.
        }
      }

      final chat = v.chat;
      if (chat == null) return await halteFest(beleg: false);
      final da = verlaufVon(chat).any((m) =>
          m.isMine &&
          m.kind == MessageKind.zahlungsbeleg &&
          Zahlungsbeleg.lies(m.text)?.txid == v.txid);
      if (da) return await halteFest(beleg: true);
      await halteFest(beleg: false);
      final beleg = Zahlungsbeleg.baue(
          adresse: v.ziel,
          sat: v.sat,
          txid: v.txid,
          testnetz: v.netz == BitcoinNetz.mainnet.code ? null : v.netz,
          anfrage: v.anfrage);
      // Taugt er nicht, wird er auch spaeter keiner.
      if (beleg == null) return await halteFest(beleg: true);
      try {
        final m = await core.sendeZahlungsbeleg(chat, beleg, antwortAuf: v.anfrage);
        _haengeEigeneAn(chat, m);
      } on Object {
        return;
      }
      await halteFest(beleg: true);
    } finally {
      _schliesstGerade.remove(v.txid);
    }
  }

  /// Sieht nach, was aus unklaren Zahlungen wurde, und holt fehlende Belege
  /// nach.
  Future<void> _pruefeOffene(Wallet w) async {
    for (final v in walletVermerke) {
      if (v.netz != w.netz.code || walletSendet) continue;
      if (v.unklar) {
        try {
          if (await w.zugang.transaktion(v.txid) == null) continue;
        } on Object {
          return;
        }
        if (!walletSendet) await _schliesseAb(v);
      } else if (!v.beleg && v.chat != null) {
        await _schliesseAb(v);
      }
    }
  }
}
