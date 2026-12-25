// glas_wunsch_native.dart — siehe glas_wunsch.dart. Auf dem Geraet fragt niemand den Browser.

({bool ohneTransparenz, bool mehrKontrast}) glasWunsch() =>
    (ohneTransparenz: false, mehrKontrast: false);

void glasWunschHorche(void Function() neu) {}
