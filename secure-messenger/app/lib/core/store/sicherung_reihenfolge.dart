// sicherung_reihenfolge.dart — wo eingespielte Nachrichten im Verlauf stehen.
//
// Der Verlauf sortiert nach `seq`, der Reihenfolge des Eintreffens HIER (siehe
// das Schema). Beim Einspielen einer Sicherung stimmt die nicht: was Monate alt
// ist, trifft jetzt ein. Bis 22.12.2026 standen die alten Nachrichten deshalb
// UNTER allem, was auf dem neuen Handy schon angekommen war, und zaehlten alle
// als ungelesen. Wer den Chat oeffnete, sah die neueste Nachricht nicht mehr.
//
// Hier wird nur die Reihenfolge ausgerechnet; geschrieben wird sie in
// ChatRepository.spieleSicherungEin.

/// Eine Nachricht: ihre Nummer im Verlauf und wann sie ankam (ms).
typedef VerlaufStelle = ({int seq, int zeit});

/// Mischt [eingespielt] unter [vorhanden]. Beide kommen in ihrer eigenen
/// Reihenfolge, und die bleibt: gemischt wird nur, wer VOR wem kommt.
///
/// DIE ZEIT EINER EINGESPIELTEN stammt vom Absender, und dessen Uhr kann
/// falsch gehen. Deshalb gilt sie nie spaeter als jede, die in der Sicherung
/// nach ihr kam — und nie spaeter als [gesichertUm], als die Sicherung
/// entstand. Eine Uhr, die ein Jahr vorgeht, zieht so nichts ans Ende.
///
/// Bei gleicher Zeit kommt das Eingespielte zuerst.
List<int> mischeVerlauf(
    List<VerlaufStelle> vorhanden, List<VerlaufStelle> eingespielt,
    {required int gesichertUm}) {
  List<int> zeiten(List<VerlaufStelle> l, int grenze) {
    final z = List.filled(l.length, 0);
    var hoechstens = grenze;
    for (var i = l.length - 1; i >= 0; i--) {
      if (l[i].zeit < hoechstens) hoechstens = l[i].zeit;
      z[i] = hoechstens;
    }
    return z;
  }

  const nie = 0x1FFFFFFFFFFFFF;
  final za = zeiten(vorhanden, nie);
  final zb = zeiten(eingespielt, gesichertUm);
  final aus = <int>[];
  var a = 0;
  for (var b = 0; b < eingespielt.length; b++) {
    while (a < vorhanden.length && za[a] < zb[b]) {
      aus.add(vorhanden[a++].seq);
    }
    aus.add(eingespielt[b].seq);
  }
  while (a < vorhanden.length) {
    aus.add(vorhanden[a++].seq);
  }
  return aus;
}
