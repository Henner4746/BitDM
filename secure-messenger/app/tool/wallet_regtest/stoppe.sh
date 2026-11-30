#!/bin/bash
# stoppe.sh BITCOIN_BIN_ORDNER — beendet Regtest und Schnittstelle, loescht die Daten.
B=${1:?}
D=$(cat /tmp/bitdm-regtest.ordner)
kill "$(cat "$D/esplora.pid")" 2>/dev/null
"$B/bitcoin-cli" -regtest -datadir="$D" stop >/dev/null 2>&1
sleep 2; rm -rf "$D" /tmp/bitdm-regtest.ordner
echo gestoppt
