// vorlesen.dart — was TalkBack zu einer Nachricht sagt, die Ansage neuer
// Nachrichten im offenen Chat und die Zahl am Reiter CHATS.
//
// Teil von home.dart (part).
//
// DER NACHTTEST VOM 22.12.2026 (t12): eigene und fremde Nachrichten klangen im
// Zweierchat gleich, neue Nachrichten meldete niemand, und der Reiter war
// weder Knopf noch "ausgewaehlt".
part of '../home.dart';

extension _Vorlesen on _HomeState {
  /// Wie die Vorlesefunktion den Absender nennt.
  ///
  /// OHNE EIGENEN NAMEN IM ZWEIERCHAT "Gegenüber": die Kurz-ID ("UBLF…5DR5")
  /// vor jeder Nachricht buchstabiert zu hoeren, sagt nichts, was der Kopf des
  /// Chats nicht schon sagt. In einer Gruppe ist sie die einzige Auskunft.
  String _werSagt(String cid, Message m) => m.isMine
      ? t('n_vorlesen.du')
      : st.spitznameVon(m.senderId) ??
          (Gruppe.istGruppenId(cid)
              ? kurzId(m.senderId)
              : t('n_vorlesen.gegenueber'));

  /// Eine Blase als EIN Halt: wer, was, wann, wie weit.
  ///
  /// Der Absender steht vorn, alles Uebrige (Text, Zeit, Haken) laeuft aus
  /// [blase] in diesen Knoten hinein. Was sich antippen laesst (Zitat, Link,
  /// "Öffnen", Abspielen), bleibt ein eigener Halt gleich dahinter. Nur das
  /// Aufdecken eines Spoilers gehoert zur Nachricht selbst: doppelt tippen.
  Widget _alsNachricht(String cid, Message m, Widget blase) => Semantics(
        key: ValueKey('ansage-${m.id}'),
        container: true,
        label: _werSagt(cid, m),
        onLongPress: () => nachrichtMenue(cid, m),
        // AM MAC GEHOERT DEM MENUE AUCH DAS DRUECKEN: langes Halten und eigene Aktionen reicht
        // Flutter dort nicht weiter, und Antworten oder Loeschen waren mit VoiceOver nicht zu
        // finden (AP-033). Ein Spoiler wird dadurch ein eigener Halt.
        onTap: _amMac ? () => nachrichtMenue(cid, m) : null,
        onLongPressHint: t('n_vorlesen.menue'),
        // In einer Gruppe fuehrt der Name oben in der Blase zum Mitglied. Als
        // eigener Halt stuende er doppelt da, deshalb hier als Aktion.
        customSemanticsActions: m.isMine || !Gruppe.istGruppenId(cid)
            ? null
            : {
                CustomSemanticsAction(label: t('n_vorlesen.werIstDas')): () =>
                    mitgliedBlatt(m.senderId),
              },
        child: blase,
      );

  /// "ausgewählt" als Wort, nur am Mac: Flutter reicht `selected` dort nicht an macOS weiter, und
  /// Reiter, Themen, Fristen und Filter klangen alle gleich (AP-031). Der WERT eines Knopfs kommt
  /// an, deshalb gehoert `button: true` dazu.
  String? _gewaehltAmMac(bool an) => _amMac && an ? t('n_vorlesen.gewaehlt') : null;

  /// Eine Laenge zum Anhoeren: "0:10" klaenge wie eine Uhrzeit.
  String _dauerAnsage(Duration d) => d.inMinutes == 0
      ? t('n_vorlesen.sekunden').replaceFirst('{n}', '${d.inSeconds}')
      : t('n_vorlesen.minuten')
          .replaceFirst('{m}', '${d.inMinutes}')
          .replaceFirst('{n}', '${d.inSeconds % 60}');

  /// Eine Zeile "+ Neue Gruppe" am Ende der Chatliste: ein Knopf, und das "+"
  /// ist nur fuers Auge.
  Widget _plusText(String text) => Semantics(
        button: true,
        child: Text('+ $text',
            semanticsLabel: text, style: mono(size: 12, color: p.accLight)),
      );

  /// Ein Text mit Adressen darin: der Satz gehoert zur Nachricht, jede Adresse
  /// ist ein eigener Halt.
  ///
  /// Flutter zerlegt einen Text mit antippbaren Stellen sonst in lauter
  /// Stuecke, und die Nachricht selbst sagte nur noch "Du, 3:37".
  ///
  /// NICHT, SOLANGE EIN SPOILER DARIN STECKT: dann stuende er im Klartext da,
  /// und der erste Tipp muss aufdecken ([FormatierterText]).
  Widget _mitLinkHalten(Message m, Widget text) {
    final teile = Formatierung.zerlege(m.text);
    final links = {for (final a in teile) if (a.link) a.text};
    if (links.isEmpty || teile.any((a) => a.spoiler)) return text;
    var kind = ExcludeSemantics(child: text) as Widget;
    // Von hinten: der erste Link liegt aussen und wird zuerst vorgelesen.
    for (final l in links.toList().reversed) {
      kind = Semantics(
          container: true,
          link: true,
          label: l,
          onTap: () => _linkAngetippt(l),
          child: kind);
    }
    return Semantics(label: Formatierung.schlicht(m.text), child: kind);
  }

  /// Sagt eine Nachricht an, die gerade in den offenen Chat kam. Sonst nichts:
  /// nicht beim Oeffnen, nicht die eigene, und jede nur einmal.
  List<Widget> _neuAnsage(String cid, Message m) {
    final neu = st.neuImOffenenChat;
    if (m.isMine || neu == null || neu.id != m.id) return const [];
    // Wer erst spaeter zu ihr hinunterscrollt, hat sie schon am Knopf "nach
    // unten" gehoert.
    if (DateTime.now().difference(neu.um) > _NeuAnsage.dauer) return const [];
    return [
      _NeuAnsage(
        key: ValueKey('neu-ansage-${m.id}'),
        text: '${_werSagt(cid, m)}: ${auszug(m)}',
        fertig: () {
          if (st.neuImOffenenChat?.id == m.id) st.neuImOffenenChat = null;
        },
      ),
    ];
  }

  /// Wie viele Chats Ungelesenes haben, plus die Anfragen, die auf eine
  /// Antwort warten. OHNE STUMME, wie beim Namen des Browser-Tabs
  /// ([AppState.ungelesenGesamt]); archivierte zaehlen dort und hier mit.
  int get _neuesInChats {
    bool neu(String id, bool stumm) =>
        !stumm &&
        !(screen == 'chat' && chat == id) &&
        st.ungelesenIn(id) > 0;
    return st.offeneAnfragen.length +
        st.aktiveKontakte.where((k) => neu(k.id, k.stumm)).length +
        st.gruppen.where((g) => neu(g.id, g.stumm)).length;
  }

  /// Die Zahl neben dem Wort im Reiter. Waechst mit der Schrift, macht die
  /// Leiste aber nicht hoeher.
  Widget _reiterZahl(int n) => Container(
        key: const ValueKey('reiter-zahl'),
        margin: const EdgeInsets.only(left: 5),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
        constraints: const BoxConstraints(minWidth: 13),
        alignment: Alignment.center,
        decoration: _deko(
            color: _apple?.blase ?? p.accent, borderRadius: BorderRadius.circular(99)),
        child: Text(n > 99 ? '99+' : '$n',
            style: mono(size: 9, weight: FontWeight.w700, color: p.onAcc, height: 1.1)),
      );

  /// Ein Reiter fuer die Vorlesefunktion: Name, was dort neu ist, und ob er
  /// gerade gilt.
  Widget _reiterAnsage(String name, {required bool gewaehlt, required int neu, required Widget knopf}) =>
      Semantics(
        container: true,
        button: true,
        enabled: true,
        selected: gewaehlt,
        value: _gewaehltAmMac(gewaehlt),
        label: neu == 0
            ? name
            : '$name, ${t('n_vorlesen.reiterNeu').replaceFirst('{n}', '$neu')}',
        child: knopf,
      );
}

/// Ein Punkt, der nichts zeigt und keinen Platz nimmt, aber von der
/// Vorlesefunktion gesprochen wird (`liveRegion`). Nach [dauer] ist er weg.
///
/// EIN EIGENER KNOTEN UND NICHT DIE BLASE: deren Text aendert sich, solange ein
/// Anhang laedt oder die Restzeit laeuft, und jede Aenderung wuerde neu
/// gesprochen. Und nicht `SemanticsService`: Android nimmt solche Ansagen
/// nicht mehr an und verweist auf genau diesen Weg.
class _NeuAnsage extends StatefulWidget {
  const _NeuAnsage({super.key, required this.text, required this.fertig});

  final String text;
  final VoidCallback fertig;

  static const dauer = Duration(seconds: 4);

  @override
  State<_NeuAnsage> createState() => _NeuAnsageState();
}

class _NeuAnsageState extends State<_NeuAnsage> {
  Timer? _ende;
  bool _da = true;

  @override
  void initState() {
    super.initState();
    _ende = Timer(_NeuAnsage.dauer, () {
      widget.fertig();
      if (mounted) setState(() => _da = false);
    });
  }

  @override
  void dispose() {
    _ende?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => !_da
      ? const SizedBox.shrink()
      : SizedBox(
          width: 0,
          height: 0,
          child: OverflowBox(
            minWidth: 0,
            minHeight: 0,
            maxWidth: 1,
            maxHeight: 1,
            child: Semantics(
              container: true,
              liveRegion: true,
              label: widget.text,
              child: const SizedBox(width: 1, height: 1),
            ),
          ),
        );
}
