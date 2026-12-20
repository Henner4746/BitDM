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
  /// wissen soll, was Blockieren NICHT kann: es gilt nur auf diesem Geraet,
  /// und die Gegenseite kann am fehlenden "zugestellt" merken, dass etwas
  /// ist. [anfrage]: der Knopf an einer offenen Anfrage ("Ablehnen und
  /// blockieren") — dort gibt es keinen Chat, der verloren ginge.
  Future<void> _blockiereMitRueckfrage(String id, {bool anfrage = false}) async {
    Widget absatz(String k) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(t(k), style: mono(size: 12.5, color: p.muted, height: 1.5)),
        );
    final sicher = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.surf,
        title: Text(t(anfrage ? 'blockieren.anfrageTitel' : 'blockieren.titel'),
            style: mono(size: 15, weight: FontWeight.w500, color: p.ink)),
        // Scrollbar: vier Absaetze passen im Querformat nicht immer.
        content: SingleChildScrollView(
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                absatz('blockieren.wirkung'),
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

  Future<void> _hebeBlockierungAuf(String adresse) async {
    try {
      await st.hebeBlockierungAuf(adresse);
    } on MessengerException {
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(t('blockieren.aufgehoben'))));
  }

  /// "Ablehnen und blockieren" unter Annehmen/Ablehnen einer Anfrage.
  ///
  /// EIGENE ZEILE und nicht als dritter Knopf daneben: drei Beschriftungen
  /// in Grossbuchstaben passen auf einem schmalen Telefon nicht in eine Reihe.
  Widget anfrageBlockierenKnopf(Contact k) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: KeyedSubtree(
          key: ValueKey('anfrage-blockieren-${k.id}'),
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
                      style: mono(size: 12, color: p.ink)),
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
