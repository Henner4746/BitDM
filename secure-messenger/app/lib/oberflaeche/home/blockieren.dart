// blockieren.dart — Blockieren: Rueckfrage, Knopf an der Anfrage, Liste in
// den Einstellungen.
//
// Teil von home.dart (part). Paket "blockieren" (Dezember 2026,
// winget-Richtlinie 2.12). Verworfen wird im Kern (real_messenger_core.dart,
// _nimmUmschlagJetzt); hier steht nur, was der Nutzer davon sieht.
part of '../home.dart';

extension _Blockieren on _HomeState {
  /// Blockiert [id] — nach einer Rueckfrage, die sagt, was das bewirkt.
  ///
  /// MIT RUECKFRAGE, weil es den Verlauf mitnimmt, und weil der Nutzer
  /// wissen soll, was Blockieren NICHT kann: die Gegenseite kann am fehlenden
  /// "zugestellt" merken, dass etwas ist. [anfrage]: der Knopf an einer offenen Anfrage ("Ablehnen und
  /// blockieren") — dort gibt es keinen Chat, der verloren ginge.
  /// [nurMitglied]: jemand aus einer Gruppe, der kein Kontakt ist.
  Future<void> _blockiereMitRueckfrage(String id,
      {bool anfrage = false, bool nurMitglied = false}) async {
    Widget absatz(String k) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(t(k), style: mono(size: 12.5, color: p.muted, height: 1.5)),
        );
    final sicher = await showDialog<bool>(
      context: context,
      builder: (ctx) => Rueckfrage(
        warnend: true,
        backgroundColor: p.surf,
        title: Text(t(anfrage
                ? 'blockieren.anfrageTitel'
                : nurMitglied
                    ? 'n_gruppen.blockTitel'
                    : 'blockieren.titel'),
            style: mono(size: 15, weight: FontWeight.w500, color: p.ink)),
        // Scrollbar: vier Absaetze passen im Querformat nicht immer.
        content: SingleChildScrollView(
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                absatz('blockieren.wirkung'),
                if (!nurMitglied)
                  absatz(anfrage ? 'blockieren.anfrageWeg' : 'blockieren.chatWeg'),
                // Bei einer offenen Anfrage gibt es noch keine gemeinsame
                // Gruppe — neue Gruppen nimmt der Kern nur von aktiven
                // Kontakten an.
                if (!anfrage) absatz('blockieren.gruppen'),
                absatz('blockieren.ehrlich'),
              ]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(t('cancel'), style: mono(size: 12.5, color: p.muted)),
          ),
          TextButton(
            key: const ValueKey('blockieren-bestaetigen'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(t('blockieren.tun'),
                style: mono(size: 12.5, weight: FontWeight.w500, color: p.accLight)),
          ),
        ],
      ),
    );
    if (sicher != true || !mounted) return;
    try {
      await st.blockiere(id);
    } on MessengerException {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(content: Text(t('blockieren.fehler'))));
      }
      return;
    }
    if (!mounted) return;
    // ZURUECK ZUR LISTE, wenn genau diese Unterhaltung offen war — es gibt
    // sie nicht mehr (dieselbe Regel wie beim Entfernen eines Kontakts).
    if (chat == id) {
      setState(() {
        sheet = false;
        chat = null;
      });
      go('chats');
    }
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(t('blockieren.erledigt'))));
  }

  /// Vor "Anfrage senden": ist die ID blockiert, erst fragen. true heisst
  /// weitermachen (nicht blockiert, oder ausdruecklich bestaetigt).
  ///
  /// DER KERN HEBT DIE BLOCKIERUNG BEIM HINZUFUEGEN AUF (addContact), und bis
  /// zum 21.12.2026 geschah das still. Ein Einladungslink fuellt das Feld vor,
  /// und den kann auch die blockierte Person selbst schicken. Wer nur 56
  /// Zeichen sieht, erkennt sie nicht wieder: Kontakt und Spitzname sind seit
  /// dem Blockieren weg. Deshalb nennt die Frage den Namen von damals, wenn
  /// es einen gab.
  Future<bool> _darfBlockierteAnfragen(String eingabe) async {
    // Beide Seiten in derselben Schreibweise: im Feld darf die ID mit
    // Strichen, Leerzeichen oder in Grossbuchstaben stehen.
    final adresse = BitdmAddress.normalize(eingabe);
    final b = st.blockierte
        .where((x) => BitdmAddress.normalize(x.adresse) == adresse)
        .firstOrNull;
    if (b == null) return true;
    Widget absatz(String text) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(text, style: mono(size: 12.5, color: p.muted, height: 1.5)),
        );
    final name = b.name?.trim();
    final ja = await showDialog<bool>(
      context: context,
      builder: (ctx) => Rueckfrage(
        key: const ValueKey('blockiert-hinzufuegen-frage'),
        backgroundColor: p.surf,
        title: Text(t('blockieren.hinzufuegenTitel'),
            style: mono(size: 15, weight: FontWeight.w500, color: p.ink)),
        content: SingleChildScrollView(
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                absatz(t('blockieren.hinzufuegenText')),
                if (name != null && name.isNotEmpty)
                  absatz(t('blockieren.hinzufuegenName').replaceAll('{name}', name)),
              ]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(t('cancel'), style: mono(size: 12.5, color: p.muted)),
          ),
          TextButton(
            key: const ValueKey('blockiert-hinzufuegen-bestaetigen'),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(t('blockieren.hinzufuegenTun'),
                style: mono(size: 12.5, weight: FontWeight.w500, color: p.accLight)),
          ),
        ],
      ),
    );
    return ja == true && mounted;
  }

  /// Statt der Schreibzeile: diese Person ist auf einem ANDEREN eigenen
  /// Geraet blockiert worden. Der Chat steht hier noch (geloescht wird nur,
  /// wo man es tut), aber was man schriebe, bliebe ohne Antwort: von ihr
  /// kommt nichts mehr an.
  Widget blockiertZeile(String cid) => Container(
        key: const ValueKey('chat-blockiert'),
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(17, 12, 17, 14),
        decoration: _leistenDeko(border: Border(top: BorderSide(color: p.lineSoft))),
        child: SafeArea(
          top: false,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(t('n_geraete.chatBlockiert'),
                textAlign: TextAlign.center,
                style: mono(size: 12, color: p.muted, height: 1.45)),
            const SizedBox(height: 8),
            smallBtn(t('blockieren.aufheben'), () => _hebeBlockierungAuf(cid)),
          ]),
        ),
      );

  Future<void> _hebeBlockierungAuf(String adresse) async {
    try {
      await st.hebeBlockierungAuf(adresse);
    } on MessengerException {
      return;
    }
    if (!mounted) return;
    // STEHT DER CHAT NOCH DA (blockiert wurde auf einem anderen Geraet), waere
    // "Der alte Chat kommt nicht zurueck" falsch.
    final nochDa = st.kontakte.any((k) => k.id == adresse);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
        content: Text(t(nochDa ? 'n_geraete.wiederFrei' : 'blockieren.aufgehoben'))));
  }

  /// "Ablehnen und blockieren" unter Annehmen/Ablehnen einer Anfrage.
  ///
  /// EIGENE ZEILE und nicht als dritter Knopf daneben: drei Beschriftungen
  /// in Grossbuchstaben passen auf einem schmalen Telefon nicht in eine Reihe.
  Widget anfrageBlockierenKnopf(Contact k) => KeyedSubtree(
        key: ValueKey('anfrage-blockieren-${k.id}'),
        // Linksbuendig wie die Knoepfe darueber.
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: smallBtn(t('blockieren.ablehnenUndBlockieren'),
              () => _blockiereMitRueckfrage(k.id, anfrage: true)),
        ),
      );

  /// Einstellungen → Blockiert: wer blockiert ist, und "Aufheben".
  Widget blockiertKarte() => settingCard(
      child: Column(
          key: const ValueKey('blockiert-liste'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
        settingHead(t('blockieren.liste'), t('blockieren.listeSub')),
        const SizedBox(height: 8),
        if (st.blockierte.isEmpty)
          Text(t('blockieren.leer'),
              style: mono(size: 11, color: p.dim, height: 1.45))
        else
          for (final b in st.blockierte)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(children: [
                Identicon(b.adresse, 28, avp, 6),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                      b.name ?? shortId(adresseFormatiert(b.adresse)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _alsKennung(mono(size: 12, color: p.ink), wenn: b.name == null)),
                ),
                const SizedBox(width: 8),
                KeyedSubtree(
                  key: ValueKey('blockierung-aufheben-${b.adresse}'),
                  child: smallBtn(t('blockieren.aufheben'),
                      () => _hebeBlockierungAuf(b.adresse)),
                ),
              ]),
            ),
      ]));
}
