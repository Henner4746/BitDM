// apple_woerter.dart — das Thema "Liquid Glass" auf dem iPhone: ein Schritt mit Feldern und
// festem Fuss, und darin das Eingeben der zwoelf Woerter. Der Einstieg (einstieg.dart) nimmt
// denselben Aufbau.
//
// AUFGEBAUT WIE "KONTAKT HINZUFUEGEN": Zurueck auf Glas, eine grosse Ueberschrift, Felder als
// weisse Gruppen, der eine Knopf fest unten, auch ueber der Tastatur. Texte, Schluessel und Ablauf sind die von wiederherstellung.dart.
//
// Teil von home.dart (part).
part of '../home.dart';

extension _AppleWoerter on _HomeState {
  /// Ein Schritt mit Inhalt, der von oben anfaengt. [fuss] bleibt stehen; quer steht er daneben.
  /// Wo [zurueck] fehlt, gibt es mit Absicht keinen Weg zurueck. [davor] steht ueber dem Titel.
  Widget _handSchritt({
    Key? laufKey,
    List<Widget> davor = const [],
    required String titel,
    ({String name, VoidCallback tun, Key? key})? zurueck,
    required List<Widget> kinder,
    required List<Widget> fuss,
  }) {
    final r = _handRand, tippt = _handTastatur > 0, quer = r.quer && !tippt;
    final inhalt = RolltMitRand(
      child: SingleChildScrollView(
        key: laufKey,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ...davor,
          h2(titel),
          const SizedBox(height: 10),
          ...kinder,
        ]),
      ),
    );
    final unten = Padding(
      padding: EdgeInsets.fromLTRB(
          16, 8, 16, tippt ? 8 : math.max(14, MediaQuery.viewPaddingOf(context).bottom)),
      child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: fuss),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (zurueck case final z?)
        Padding(
          padding: EdgeInsets.fromLTRB(16, r.quer ? 16 : 0, 16, 2),
          child: Align(
            alignment: Alignment.centerLeft,
            child: _appleRundknopf('chevron.left', z.name, z.tun, key: z.key),
          ),
        ),
      // DERSELBE BAUM HOCHKANT UND QUER, wie in [_handSchirm]: sonst verloere das Feld den Fokus.
      Expanded(
        child: Flex(
          direction: quer ? Axis.horizontal : Axis.vertical,
          crossAxisAlignment: quer ? CrossAxisAlignment.end : CrossAxisAlignment.stretch,
          children: [
            Expanded(child: inhalt),
            // GROSSE SCHRIFT AUF EINEM KLEINEN SCHIRM: dann rollt auch, was unten steht.
            quer
                ? SizedBox(width: 330, child: SingleChildScrollView(child: unten))
                : ConstrainedBox(
                    constraints:
                        BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .5),
                    child: SingleChildScrollView(clipBehavior: Clip.none, child: unten)),
          ],
        ),
      ),
    ]);
  }

  Widget _handAbsatz(String s, {Key? key}) =>
      Text(s, key: key, style: systemschrift(16, genau: true, farbe: p.muted, hoehe: 1.35));

  /// [wiederherstellenScreen] in diesem Aufbau.
  Widget _handWiederherstellen() {
    final liegtNochHier = st.alteDaten || st.schluesselspeicherZu;
    final tippt = _handTastatur > 0;
    return _handSchritt(
      laufKey: const ValueKey('wiederherstellen-lauf'),
      titel: t('restoreTitle'),
      zurueck: (
        name: t('barrierefreiheit_semantik.zurueck'),
        tun: _verlasseWiederherstellung,
        key: null
      ),
      kinder: [
        // MIT DER TASTATUR GLEICH DAS FELD: auf dem kleinen iPhone laege es sonst dahinter.
        if (!tippt && !liegtNochHier) ...[
          _handAbsatz(t('n_einstieg.wiederherstellen')),
          const SizedBox(height: 14),
        ],
        if (liegtNochHier) ...[
          _hinweisKasten(t('n_sicher.alteDatenWoerter'), warnend: false),
          const SizedBox(height: 14),
        ],
        ..._phrasenEingabe(_stelleWieder),
        if (!tippt) ...[const SizedBox(height: 6), _mehrDazuImFenster(context, 'wechsel')],
      ],
      fuss: [_appleBuehnenKnopf(t('restoreDo'), _stelleWieder, haupt: true)],
    );
  }
}
