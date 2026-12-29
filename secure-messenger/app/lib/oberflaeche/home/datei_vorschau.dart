// datei_vorschau.dart — was hinausgeht, und an wen, bevor es hinausgeht.
//
// Teil von home.dart (part), gerufen von anhangWaehlen (anhaenge.dart).
//
// FUER FOTOS GAB ES DAS SCHON (fotos.dart), fuer "Datei anhaengen" und das
// Einmal-Foto nicht: dort war mit dem Antippen im Dateiwaehler alles
// entschieden. Ein verrutschter Daumen schickte die falsche Datei, und
// zurueckholen laesst sie sich nicht mehr (Nachttest vom 22.12.2026).
part of '../home.dart';

extension _DateiVorschau on _HomeState {
  /// true: senden. Wer daneben tippt, sperrt oder zurueckgeht, sendet nicht.
  Future<bool> _dateiVorschau(String cid, GewaehlteDatei g, {required bool einmal}) async {
    if (!mounted) return false;
    final passt = AppState.passtInsLager(g.groesse);
    final wer = st.gruppeZu(cid)?.name ??
        (st.istNotizen(cid) ? t('notes') : kontaktEinzeilig(cid));
    // NUR BILDER, und nur bis zu der Groesse, die auch das Bereinigen in den
    // Speicher nimmt: zum Zeigen liegt die Datei einmal ganz darin.
    final bild = istBildName(g.name) && g.groesse <= AppState.bildGrenze;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Rueckfrage(
        key: const ValueKey('datei-vorschau'),
        backgroundColor: p.surf,
        title: Text(t(einmal ? 'n_rest.einmalTitel' : 'n_rest.dateiTitel'),
            style: mono(size: 15, weight: FontWeight.w600, color: p.ink)),
        content: SizedBox(
          width: 380,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (bild) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(_m3 != null ? M3Ecke.groesser : 6),
                    child: Container(
                      height: 220,
                      color: p.surf2,
                      alignment: Alignment.center,
                      child: Image(
                          image: ResizeImage(GeprueftesDateibild(g.datei), width: 760),
                          key: const ValueKey('datei-vorschau-bild'),
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => endungsKaestchen(g.name)),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                anhangKopf(g.name, g.groesse),
                const SizedBox(height: 10),
                _m3AnWen(
                    cid,
                    Text(t('n_rest.gehtAn').replaceFirst('{wer}', wer),
                        key: const ValueKey('datei-vorschau-an'),
                        style: mono(size: 12, color: p.ink, height: 1.45))),
                if (einmal) ...[
                  const SizedBox(height: 6),
                  Text(t('n_rest.einmalHinweis'),
                      style: mono(size: 11, color: p.dim, height: 1.45)),
                ],
                if (!passt) ...[
                  const SizedBox(height: 6),
                  Text(t('n_rest.dateiZuGross').replaceFirst('{grenze}', fotoGrenzeText()),
                      style: mono(size: 11.5, color: p.tintInk, height: 1.45)),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
              key: const ValueKey('datei-abbrechen'),
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(t('cancel'))),
          TextButton(
              key: const ValueKey('datei-senden'),
              onPressed: passt ? () => Navigator.pop(ctx, true) : null,
              child: Text(t('send'))),
        ],
      ),
    );
    return ok == true;
  }
}
