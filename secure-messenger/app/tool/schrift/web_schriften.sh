#!/usr/bin/env bash
# Legt in einen fertigen Web-Bau die Schriften, die nicht im Repo liegen
# (Chinesisch, Japanisch, Koreanisch und seltene Schriften, rund 18 MB).
#
#   flutter build web …
#   bash tool/schrift/web_schriften.sh build/web/fontfallback
#
# Was hineingehoert, steht mit Pruefsumme in web/fontfallback/SHA256SUMS.
# Vorhandene Dateien bleiben, fehlende kommen von fonts.gstatic.com, und am
# Ende muss JEDE Datei stimmen, auch die aus dem Repo — sonst Status 1.
# Der Abruf passiert nur hier beim Bauen; die Web-Fassung selbst fragt Google
# nie. Warum das sein muss, steht in web/fontfallback/README.md.
set -euo pipefail
cd "${1:?Aufruf: web_schriften.sh <ordner fontfallback im Web-Bau>}"

# Eine curl-Konfiguration statt eines Aufrufs je Datei: so laufen alle 682
# Dateien ueber dieselbe Verbindung, und ein Aussetzer wird wiederholt.
abrufe=$(while read -r _ pfad; do
  [[ -s "$pfad" ]] ||
    printf 'url = "https://fonts.gstatic.com/s/%s"\noutput = "%s"\n' "$pfad" "$pfad"
done < SHA256SUMS)
if [[ -n "$abrufe" ]]; then
  curl -fsS --parallel --parallel-max 16 --retry 5 --retry-all-errors \
    --create-dirs --remove-on-error -K - <<< "$abrufe"
fi

sha256sum -c --quiet SHA256SUMS
# curl legt Ordner nur fuer den eigenen Benutzer an (0750), und tar nimmt das
# mit: auf dem Server saehe nginx sie nicht, obwohl jede Pruefsumme stimmt.
chmod -R a+rX .
echo "Schriften vollständig: $(wc -l < SHA256SUMS) Dateien, $(du -sh . | cut -f1)"
