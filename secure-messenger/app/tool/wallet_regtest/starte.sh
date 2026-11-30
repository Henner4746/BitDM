#!/bin/bash
# starte.sh BITCOIN_BIN_ORDNER — bitcoind im Regtest + Esplora-Schnittstelle auf :3002.
# Wegwerf-Datenverzeichnis; danach stoppe.sh.
set -e
B=${1:?Ordner mit bitcoind und bitcoin-cli}
D=$(mktemp -d /tmp/bitdm-regtest.XXXX)
echo "$D" > /tmp/bitdm-regtest.ordner
"$B/bitcoind" -regtest -daemon -datadir="$D" -fallbackfee=0.0002 -txindex -server
export BITCOIN_CLI="$B/bitcoin-cli"
cli() { "$B/bitcoin-cli" -regtest -datadir="$D" "$@"; }
for i in $(seq 1 50); do cli getblockcount >/dev/null 2>&1 && break; sleep 0.2; done
cli createwallet probe >/dev/null
cli generatetoaddress 101 "$(cli getnewaddress)" >/dev/null
# Die Schnittstelle ruft bitcoin-cli ohne -datadir: ueber eine kleine Huelle.
cat > "$D/cli" <<X
#!/bin/bash
exec "$B/bitcoin-cli" -datadir="$D" "\$@"
X
chmod +x "$D/cli"
BITCOIN_CLI="$D/cli" setsid nohup python3 "$(dirname "$0")/esplora_regtest.py" 3002 > "$D/esplora.log" 2>&1 < /dev/null &
echo $! > "$D/esplora.pid"
sleep 1
echo "Regtest bereit: Hoehe $(cli getblockcount), Esplora http://127.0.0.1:3002, Daten $D"
