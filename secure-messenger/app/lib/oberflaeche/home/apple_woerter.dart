// apple_woerter.dart — das Thema "Liquid Glass" auf dem iPhone: die zwoelf Woerter. Eingeben,
// aufschreiben, nachpruefen.
//
// AUFGEBAUT WIE "KONTAKT HINZUFUEGEN": Zurueck auf Glas, eine grosse Ueberschrift, Felder als
// weisse Gruppen, der eine Knopf fest unten, auch ueber der Tastatur. Lange Erklaerungen stehen
// hinter "Mehr erfahren". Texte, Schluessel und Ablauf sind die von wiederherstellung.dart und
// identitaet.dart.
//
// Teil von home.dart (part).
part of '../home.dart';

extension _AppleWoerter on _HomeState {
  /// Ein Schritt mit Inhalt, der von oben anfaengt. [fuss] bleibt stehen; quer steht er daneben.
  /// Wo [zurueck] fehlt, gibt es mit Absicht keinen Weg zurueck.
  Widget _handSchritt({
    Key? laufKey,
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
            quer ? SizedBox(width: 330, child: SingleChildScrollView(child: unten)) : unten,
          ],
        ),
      ),
    ]);
  }

  Widget _handAbsatz(String s, {Key? key}) =>
      Text(s, key: key, style: systemschrift(16, genau: true, farbe: p.muted, hoehe: 1.35));

  /// "Mehr erfahren", und danach das Lange. Bleibt offen, solange der Schritt offen ist.
  List<Widget> _handMehr(List<String> absaetze) => [
        if (!_woerterMehr)
          Align(
            alignment: Alignment.centerLeft,
            // Der Knopf traegt zwoelf Punkt Luft in sich.
            child: Transform.translate(
              offset: const Offset(-12, 0),
              child: _appleTextKnopf(
                  t('einstieg.mehrErfahren'), () => setState(() => _woerterMehr = true),
                  key: const ValueKey('woerter-mehr')),
            ),
          )
        else
          for (final s in absaetze) ...[
            Text(s, style: systemschrift(14, genau: true, farbe: p.muted, hoehe: 1.4)),
            const SizedBox(height: 10),
          ],
      ];

  /// [wiederherstellenScreen] in diesem Aufbau.
  Widget _handWiederherstellen() {
    final absaetze = t('restoreIntro').split('\n\n');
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
        if (!tippt) ...[_handAbsatz(absaetze.first), const SizedBox(height: 14)],
        if (liegtNochHier) ...[
          _hinweisKasten(t('n_sicher.alteDatenWoerter'), warnend: false),
          const SizedBox(height: 14),
        ],
        ..._phrasenEingabe(_stelleWieder),
        if (!tippt) ...[
          const SizedBox(height: 14),
          if (!liegtNochHier) ...[_handAbsatz(absaetze[1]), const SizedBox(height: 6)],
          ..._handMehr([
            t('restoreParts'),
            ...absaetze.skip(2),
            // WAS NICHT ZURUECKKOMMT, steht kurz schon darueber.
            if (!liegtNochHier) t('restoreNote'),
          ]),
        ],
      ],
      fuss: [_appleBuehnenKnopf(t('restoreDo'), _stelleWieder, haupt: true)],
    );
  }

  /// Die Liste der zwoelf Woerter ([phraseScreen]). OHNE ZURUECK: sie stehen nur einmal da.
  Widget _handWoerter(List<String> woerter) => _handSchritt(
        laufKey: const ValueKey('woerter-lauf'),
        titel: t('phraseTitle'),
        kinder: [
          if (_probeFalsch.isNotEmpty) ...[
            Semantics(liveRegion: true, child: _hinweisKasten(_probeFalschText(_probeFalsch))),
            const SizedBox(height: 14),
          ],
          _handAbsatz(t('n_einstieg.woerterSub')),
          const SizedBox(height: 14),
          _woerterListe(woerter),
          const SizedBox(height: 14),
          _hinweisKasten(t('phraseWarn')),
          const SizedBox(height: 14),
          ..._woerterKopierknopf(woerter, woerterKopiert, 
              () => setState(() => woerterKopiert = Home.jetzt())),
          const SizedBox(height: 10),
          ..._handMehr([t('phraseSub')]),
        ],
        fuss: [_appleBuehnenKnopf(t('phraseDone'), _woerterNotiert, haupt: true)],
      );

  /// Die Kontrolle ([_probeScreen]). Zurueck heisst: die Woerter noch einmal zeigen.
  Widget _handProbe(WoerterProbe probe) => _handSchritt(
        laufKey: const ValueKey('probe-lauf'),
        titel: t('einstieg.probeTitel'),
        zurueck: (
          name: t('einstieg.probeListe'),
          tun: _probeZurListe,
          key: const ValueKey('probe-liste')
        ),
        kinder: [
          _handAbsatz(t('einstieg.probeSub')),
          const SizedBox(height: 18),
          _probeFragen(probe, setState),
          const SizedBox(height: 16),
          Text(t('einstieg.probeSpaeterSub'),
              style: systemschrift(13, genau: true, farbe: p.muted, hoehe: 1.35)),
        ],
        fuss: [
          KeyedSubtree(
            key: const ValueKey('probe-pruefen'),
            child: _appleBuehnenKnopf(
                t('einstieg.probePruefen'), probe.vollstaendig ? _probePruefen : null,
                haupt: true),
          ),
          const SizedBox(height: 4),
          Center(
              child: _appleTextKnopf(t('einstieg.probeSpaeter'), _probeSpaeter,
                  key: const ValueKey('probe-spaeter'))),
        ],
      );

  /// Alles richtig ([_probeGeschafftScreen]).
  Widget _handProbeGut() => _handSchritt(
        titel: t('einstieg.probeTitel'),
        kinder: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ExcludeSemantics(
                child: Zeichen('checkmark.circle.fill', groesse: 24, genau: true, farbe: _apple!.gruen)),
            const SizedBox(width: 12),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(t('einstieg.probeGut'),
                    key: const ValueKey('probe-gut'),
                    style: systemschrift(16, genau: true, farbe: p.ink, hoehe: 1.35)),
              ),
            ),
          ]),
          const SizedBox(height: 20),
          _vertrauenHinweis(),
        ],
        fuss: [
          KeyedSubtree(
            key: const ValueKey('probe-weiter'),
            child: _appleBuehnenKnopf(t('einstieg.weiter'), _probeWeiter, haupt: true),
          ),
        ],
      );
}
