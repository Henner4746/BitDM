// app_state_update.dart — was der Updater (core/update/) mit dem Rest von BitDM zu tun hat: ob
// er ins Netz darf, wann ein Neustart gerade nicht geht, und wie BitDM davor alles zumacht.
//
// Teil von app_state.dart (part); die Felder stehen dort beim Update-Hinweis.
part of 'app_state.dart';

/// Warum BitDM gerade nicht neu starten soll. Die Worte dazu: `n_update.grund_<name>`.
enum UpdateHindernis {
  aufnahme,
  bearbeitung,
  versand,
  holt,
  sicherung,
  wallet,
  geraet,
  fernloeschung,
}

/// Was der Updater ueber der Chatliste zeigt.
enum UpdateKarte { hinweis, angeboten, laedt, bereit, misslungen, verworfen, fertig }

extension AppUpdate on AppState {
  /// ERST WENN DIE EINSTELLUNGEN DA SIND: vorher staende hier "kein Tor", und das Paket kaeme am
  /// Tor vorbei.
  bool get _updateDarfInsNetz =>
      _einstellungenBekannt &&
      hatIdentitaet &&
      !gesperrt &&
      !_loescht &&
      !_entsorgt &&
      !einstellungen.nurNahbereich;

  /// Welche Karte ueber der Chatliste steht, oder null.
  UpdateKarte? get updateKarte {
    if (ebenAktualisiert) return UpdateKarte.fertig;
    final u = _update;
    final hinweis = updateHinweis == null ? null : UpdateKarte.hinweis;
    if (u == null) return hinweis;
    // Der stille Lauf im Hintergrund ist keine Karte wert.
    if (u.weggelegt || u.still) return null;
    return switch (u.lage) {
      UpdateLage.nichts || UpdateLage.richtetEin => null,
      UpdateLage.hinweis => hinweis,
      // "Nur in der Naehe": dann waere "Laden" ein Knopf ohne Wirkung.
      UpdateLage.angeboten => _updateDarfInsNetz ? UpdateKarte.angeboten : null,
      UpdateLage.laedt => UpdateKarte.laedt,
      UpdateLage.bereit => UpdateKarte.bereit,
      UpdateLage.misslungen => UpdateKarte.misslungen,
      UpdateLage.verworfen => UpdateKarte.verworfen,
    };
  }

  /// "Okay" auf "BitDM ist jetzt 3.0.1."
  void updateGesehen() {
    ebenAktualisiert = false;
    notifyListeners();
  }

  /// Was ein Neustart gerade zerreissen wuerde, oder null.
  ///
  /// ES WIRD NICHTS VORGEMERKT: nach zehn Minuten Upload ploetzlich neu zu starten, haette
  /// niemand mehr erwartet.
  UpdateHindernis? get updateHindernis {
    final oben = updateHindernisOben?.call();
    if (oben != null) return oben;
    if (!versandFrei || offeneVersande.isNotEmpty) return UpdateHindernis.versand;
    if (fortschritt.isNotEmpty) return UpdateHindernis.holt;
    if (_sichert || sicherungLaeuftEin) return UpdateHindernis.sicherung;
    if (walletSendet) return UpdateHindernis.wallet;
    if (beitrittscode != null || geraeteStand == ListenStand.wartetAufBestaetigung) {
      return UpdateHindernis.geraet;
    }
    if (fernloeschung.faellig != null || _loescht) return UpdateHindernis.fernloeschung;
    return null;
  }

  /// "Neu starten". Kommt zurueck, wenn es nicht ging; sonst endet BitDM hier.
  Future<void> richteUpdateEin() async =>
      _update?.einrichten(schliesse: schliesseFuerUpdate, beende: beendeBitdm);

  /// Macht alles zu, bevor eine neue Fassung dieselben Daten oeffnet. Danach ist dieser Zustand
  /// tot, zurueck geht es nur ueber einen neuen Start.
  ///
  /// JEDER SCHRITT FUER SICH: scheitert einer, muessen die anderen trotzdem laufen, denn
  /// beendet wird jetzt auf jeden Fall.
  Future<void> schliesseFuerUpdate() async {
    Future<void> schritt(Future<void> Function() tu) async {
      try {
        await tu().timeout(const Duration(seconds: 10));
      } on Object {
        // Die Datenbank uebersteht auch ein hartes Ende (WAL).
      }
    }

    // DER ANGEFANGENE TEXT ZUERST, solange die Datenbank offen ist.
    await schritt(() => _entwurfLauf);
    dateien.vergissKlartext();
    await schritt(gibAb);
    // Gibt auch die Sperrdatei her. Ohne das wiese die neue Fassung sich selbst ab
    // (core/store/instanz_sperre.dart).
    await schritt(core.dispose);
  }

  /// Beendet BitDM, notfalls hart.
  Future<void> beendeBitdm() async {
    try {
      await ServicesBinding.instance
          .exitApplication(AppExitType.required)
          .timeout(const Duration(seconds: 3));
    } on Object {
      // Dann eben so:
    }
    exit(0);
  }
}
