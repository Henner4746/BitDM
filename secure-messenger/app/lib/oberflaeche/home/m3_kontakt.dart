// m3_kontakt.dart — das Thema "Material": "Meine ID", "Kontakt hinzufügen" und die eigene offene
// Anfrage.
//
// Teil von home.dart (part). NUR DAS AUSSEHEN: was die Knoepfe tun, steht in identitaet.dart,
// kontakt_neu.dart und kontaktweg.dart.
part of '../home.dart';

extension _M3Kontakt on _HomeState {
  /// [smallBtn], in Material mit [zeichen] davor.
  Widget _knopfMitZeichen(String text, VoidCallback tun, String zeichen) =>
      _m3 != null ? _m3BlattKnopf(text, tun, zeichen) : smallBtn(text, tun);

  /// Das runde Bild in einer Zeile. In den anderen Themen eckig und so gross, wie der Rufer sagt.
  Widget _personBild(String id, double groesse, double rund) =>
      _m3 != null ? _m3Bild(id, 40) : Identicon(id, groesse, avp, rund);

  // ---- Meine ID ----

  /// EINE KARTE, die man hinhaelt: der Code, darunter die ID und was man mit ihr tut.
  Widget _m3MeineId() {
    final f = _m3!, s = f.s;
    final bloecke = meineAdresseAnzeige.split('-');
    // Vier gleich lange Zeilen: so passt sie unter den Code, und man vergleicht sie Block fuer Block.
    final je = (bloecke.length / 4).ceil();
    final leise = M3Schrift.textMittel(s.onSurfaceVariant);
    final kopieren = M3Knopf(gross(t(copied ? 'copied' : 'copy')), copyId,
        ansage: t(copied ? 'copied' : 'copy'),
        art: M3Art.getoent,
        breit: true,
        zeichen: copied ? 'checkmark' : 'doc.on.doc');
    return SingleChildScrollView(
      padding: _seitenRand(const EdgeInsets.fromLTRB(16, 8, 16, 24)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
          child: Text(t('myIdSub'), style: leise),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
          decoration:
              BoxDecoration(color: f.karte, borderRadius: BorderRadius.circular(M3Ecke.sehrGross)),
          child: Column(children: [
            _m3QrKarte(
              QrBild(
                st.meineAdresse,
                vordergrund: const Color(0xFF0B0B10),
                hintergrund: Colors.white,
                kante: 240,
                ansage: t('n_vorlesen.qrMeineId'),
              ),
              rand: 4,
            ),
            const SizedBox(height: 20),
            // EINE BESCHRIFTUNG FUER DIE GANZE ADRESSE, nicht vierzehn (siehe [idScreen]).
            Semantics(
              container: true,
              label: adresseFormatiert(st.meineAdresse),
              excludeSemantics: true,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(children: [
                  for (var i = 0; i < bloecke.length; i += je)
                    // IMMER VON LINKS NACH RECHTS: gespiegelt staenden die Gruppen in falscher Folge.
                    Row(mainAxisSize: MainAxisSize.min, textDirection: TextDirection.ltr, children: [
                      for (final b in bloecke.skip(i).take(je))
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          child: Text(b,
                              style: M3Schrift.titelMittel(s.onSurface).copyWith(
                                  fontSize: 18, letterSpacing: 1.6, fontFeatures: const [FontFeature.tabularFigures()])),
                        ),
                    ]),
                ]),
              ),
            ),
            const SizedBox(height: 16),
            // TEILEN NUR AUF ANDROID UND IPHONE: nur dort gibt es den Dialog.
            if (!_teilenDialogDa)
              kopieren
            else
              _knopfPaar(
                kopieren,
                M3Knopf(gross(t('share')), () async {
                  // GETEILT WIRD DER LINK, "Kopieren" nebenan gibt die ID (siehe [idScreen]).
                  final ok =
                      await FremdeApp.teile(einladungsLink(st.meineAdresse), titel: t('share'));
                  if (!ok && mounted) _hinweis(t('shareFailed'));
                }, ansage: t('share'), art: M3Art.getoent, breit: true, zeichen: 'square.and.arrow.up'),
              ),
            const SizedBox(height: 8),
            Text(t('n_einladen.nurFuerNutzer'), textAlign: TextAlign.center, style: leise),
          ]),
        ),
        const SizedBox(height: 16),
        M3Knopf(gross(t('freund_einladen.knopf')), freundEinladen,
            key: const ValueKey('freund-einladen'),
            ansage: t('freund_einladen.knopf'),
            klein: false,
            breit: true,
            zeichen: 'person.badge.plus'),
        const SizedBox(height: 24),
        _m3Ueberschrift(t('keyArt')),
        _m3Zeile(
            Row(children: [
              SchluesselbildAnsicht(
                  schluessel: st.meineAdresse,
                  farbe: p.accLight,
                  leer: p.line,
                  punkt: 6,
                  beschriftung: t('keyArtLabel')),
              const SizedBox(width: 16),
              Expanded(child: Text(t('keyArtSelf'), style: leise)),
            ]),
            null),
        const SizedBox(height: 20),
        if (st.geraeteZahl != null || st.hatGeraeteliste) ...[
          GeraeteKachel(st: st, stil: _geraeteStil),
          const SizedBox(height: 16),
        ],
        Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(t('idNote'), style: leise)),
      ]),
    );
  }

  // ---- Kontakt hinzufuegen ----

  /// Warum die Anfrage nicht hinausging: gleich unter dem Feld, um das es geht.
  Widget _m3AdressFehler(String text) => Padding(
        padding: const EdgeInsets.only(left: 16, right: 16, top: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ExcludeSemantics(
              child: M3Zeichen('exclamationmark.triangle.fill', kasten: 20, farbe: _m3!.warnText)),
          const SizedBox(width: 8),
          Expanded(
              child: Text(text,
                  key: const ValueKey('adress-fehler'), style: M3Schrift.textMittel(_m3!.warnText))),
        ]),
      );

  /// Was aus der Anfrage geworden ist ([_KontaktNeu._anfrageKarte]).
  Widget _m3AnfrageKarte(String id, String satz, Hinzugefuegt art, {required bool offen}) {
    final s = _m3!.s;
    final (grund, auf) =
        offen ? (s.secondaryContainer, s.onSecondaryContainer) : (s.primaryContainer, s.onPrimaryContainer);
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: grund, borderRadius: BorderRadius.circular(M3Ecke.sehrGross)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          ExcludeSemantics(child: _m3Bild(id, 48)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(kontaktEinzeilig(id),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: M3Schrift.titelMittel(auf)),
              // Der Stand nur, wo etwas angefragt war.
              if (art != Hinzugefuegt.schonKontakt)
                Text(gross(t(offen ? 'pending' : 'reqAccepted')), style: M3Schrift.textMittel(auf)),
            ]),
          ),
          const SizedBox(width: 12),
          ExcludeSemantics(child: M3Zeichen(offen ? 'clock' : 'checkmark.circle.fill', farbe: auf)),
        ]),
        const SizedBox(height: 12),
        // Vorgelesen, wenn er wechselt: die Zusage kommt, ohne dass jemand etwas gedrueckt hat.
        Semantics(liveRegion: true, child: Text(satz, style: M3Schrift.textMittel(auf))),
        if (!offen) ...[
          const SizedBox(height: 8),
          M3Knopf(gross(t('openChat')), () => _zumNeuenChat(id),
              ansage: t('openChat'), breit: true, zeichen: 'message'),
        ],
      ]),
    );
  }

  /// "Noch nicht bei BitDM?": eine Zeile fuer sich, unter dem Formular.
  Widget _m3NochNicht() => Padding(
        padding: const EdgeInsets.only(top: 24),
        child: KeyedSubtree(
          key: const ValueKey('add-einladen'),
          child: _m3Zeile(
              Row(children: [
                M3Zeichen('person.badge.plus', farbe: _m3!.s.onSurfaceVariant),
                const SizedBox(width: 16),
                Expanded(child: Text(gross(t('n_einladen.nochNicht')), style: _zeilenTitel)),
              ]),
              () => unawaited(freundEinladen())),
        ),
      );

  // ---- Eigene offene Anfrage ----

  /// Das Blatt dahinter: an wen, seit wann, und was man jetzt tun kann. [weiter] schliesst es und
  /// tut dann, was gewaehlt wurde.
  Widget _m3AnfrageInhalt(Contact k, void Function(Future<void> Function()) weiter) {
    final s = _m3!.s, id = k.id;
    final platz = st.anfrageWartetAufPlatz(k), fremd = st.serverKenntNicht(id);
    return SingleChildScrollView(
      key: const ValueKey('anfrage-blatt'),
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _m3InfoKopf(_m3Bild(id, 80), kontaktTitel(id), titelIstId: st.spitznameVon(id) == null, unter: [
          const SizedBox(height: 4),
          Text(platz ? t('n_kontaktweg.nochNichtGesendet') : _wartetSeit(k),
              textAlign: TextAlign.center, style: M3Schrift.textMittel(s.onSurfaceVariant)),
        ]),
        if (fremd) ...[
          _hinweisKasten(_unbekanntText),
          const SizedBox(height: 20),
        ],
        _m3InfoGruppe(
          titel: t('n_kontaktweg.anfrageTitel'),
          // Mit "nur in der Naehe" ging sie noch gar nicht hinaus.
          fuss: fremd
              ? null
              : t(st.einstellungen.nurNahbereich
                  ? 'reqWaitsNote'
                  : platz
                      ? 'n_kontaktweg.wartetAufPlatz'
                      : 'n_kontaktweg.anfrageHilfe'),
          // DIE GANZE ADRESSE: hier faellt auf, dass man die falsche genommen hat.
          zeilen: [
            _m3Zeile(
                Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: markierbar(adresseFormatiert(id), style: _m3IdStil)),
                null,
                farbe: _m3BlattKarte),
          ],
        ),
        _m3InfoGruppe(zeilen: [
          _m3InfoZeile(gross(t('n_kontaktweg.nochEinladen')),
              zeichen: 'square.and.arrow.up', tun: () => weiter(freundEinladen)),
          _m3InfoZeile(gross(t(st.spitznameVon(id) == null ? 'spitznamen.geben' : 'spitznamen.aendern')),
              zeichen: 'pencil', tun: () => unawaited(_spitznamenDialog(id))),
          _m3InfoZeile(gross(t('n_kontaktweg.zurueckziehen')),
              zeichen: 'xmark.circle.fill', warnend: true, tun: () => weiter(() => _zieheAnfrageZurueck(id))),
        ]),
      ]),
    );
  }
}
