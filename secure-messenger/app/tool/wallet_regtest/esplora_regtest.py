# esplora_regtest.py — eine winzige Esplora-Schnittstelle vor einem bitcoind
# im REGTEST, nur fuer Tests der eingebauten Wallet (test/wallet/wallet_regtest_test.dart).
#
# Kein Ersatz fuer Esplora: bei jeder Anfrage liest sie alle Bloecke und den
# Mempool neu. Im Regtest sind das ein paar hundert Transaktionen.
#
#   bitcoind -regtest -daemon -fallbackfee=0.0002 -txindex
#   python3 esplora_regtest.py 3002
#
# Zusaetzlich (nur hier): POST /_regtest/fund  {"adresse": "...", "btc": 0.5}
# schickt Geld aus der bitcoind-Wallet und baut einen Block; POST
# /_regtest/mine baut einen Block. RPC ueber bitcoin-cli, damit kein Passwort
# im Code steht (Cookie-Datei im Datenverzeichnis).

import json, subprocess, sys, os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

CLI = [os.environ.get('BITCOIN_CLI', 'bitcoin-cli'), '-regtest']

def rpc(*args):
    out = subprocess.run(CLI + [str(a) for a in args], capture_output=True, text=True)
    if out.returncode != 0:
        raise RuntimeError(out.stderr.strip())
    t = out.stdout.strip()
    try:
        return json.loads(t)
    except ValueError:
        return t

def sat(btc):
    return int(round(float(btc) * 100_000_000))

def esplora_tx(t, hoehe=None, zeit=None):
    vin = []
    rein = 0
    for i in t['vin']:
        if 'coinbase' in i:
            vin.append({'is_coinbase': True}); continue
        p = i.get('prevout') or {}
        w = sat(p.get('value', 0)); rein += w
        vin.append({'txid': i['txid'], 'vout': i['vout'], 'prevout': {
            'scriptpubkey_address': p.get('scriptPubKey', {}).get('address'), 'value': w}})
    vout = [{'scriptpubkey_address': o['scriptPubKey'].get('address'), 'value': sat(o['value'])}
            for o in t['vout']]
    raus = sum(o['value'] for o in vout)
    st = {'confirmed': hoehe is not None}
    if hoehe is not None:
        st.update({'block_height': hoehe, 'block_time': zeit})
    return {'txid': t['txid'], 'vin': vin, 'vout': vout, 'status': st,
            'fee': max(rein - raus, 0) if vin and not vin[0].get('is_coinbase') else 0}

def alle_txs():
    txs = []
    hoehe = rpc('getblockcount')
    for h in range(hoehe + 1):
        b = rpc('getblock', rpc('getblockhash', h), 3)
        for t in b['tx']:
            txs.append(esplora_tx(t, h, b['time']))
    for txid in rpc('getrawmempool'):
        roh = rpc('getrawtransaction', txid, 2)
        # Mempool: prevout selbst nachschlagen
        for i in roh['vin']:
            if 'coinbase' not in i:
                vor = rpc('getrawtransaction', i['txid'], 1)
                i['prevout'] = vor['vout'][i['vout']]
        txs.append(esplora_tx(roh))
    return txs

class H(BaseHTTPRequestHandler):
    def log_message(self, *a): pass

    def antworte(self, code, body):
        b = body if isinstance(body, bytes) else (body if isinstance(body, str) else json.dumps(body)).encode()
        self.send_response(code); self.send_header('Content-Length', str(len(b))); self.end_headers()
        self.wfile.write(b)

    def do_GET(self):
        try:
            teile = self.path.strip('/').split('/')
            if teile == ['blocks', 'tip', 'height']:
                return self.antworte(200, str(rpc('getblockcount')))
            if teile == ['fee-estimates']:
                return self.antworte(200, {'1': 3.0, '6': 2.0, '144': 1.0})
            if teile[0] == 'tx' and len(teile) == 2:
                for t in alle_txs():
                    if t['txid'] == teile[1]: return self.antworte(200, t)
                return self.antworte(404, 'Transaction not found')
            if teile[0] == 'address':
                a = teile[1]
                txs = [t for t in alle_txs()
                       if any(o['scriptpubkey_address'] == a for o in t['vout'])
                       or any((i.get('prevout') or {}).get('scriptpubkey_address') == a for i in t['vin'])]
                if len(teile) == 2:
                    best = sum(1 for t in txs if t['status']['confirmed'])
                    return self.antworte(200, {'address': a, 'chain_stats': {'tx_count': best},
                                               'mempool_stats': {'tx_count': len(txs) - best}})
                if teile[2] == 'txs':
                    return self.antworte(200, list(reversed(txs)))
                if teile[2] == 'utxo':
                    alle = alle_txs()
                    ausgegeben = {(i['txid'], i['vout']) for t in alle for i in t['vin'] if 'txid' in i}
                    u = [{'txid': t['txid'], 'vout': n, 'value': o['value'], 'status': t['status']}
                         for t in txs for n, o in enumerate(t['vout'])
                         if o['scriptpubkey_address'] == a and (t['txid'], n) not in ausgegeben]
                    return self.antworte(200, u)
            self.antworte(404, 'nicht da')
        except Exception as e:
            self.antworte(500, str(e))

    def do_POST(self):
        laenge = int(self.headers.get('Content-Length', 0))
        body = self.rfile.read(laenge).decode()
        try:
            if self.path == '/tx':
                return self.antworte(200, rpc('sendrawtransaction', body.strip()))
            if self.path == '/_regtest/fund':
                j = json.loads(body)
                txid = rpc('sendtoaddress', j['adresse'], j['btc'])
                rpc('generatetoaddress', 1, rpc('getnewaddress'))
                return self.antworte(200, txid)
            if self.path == '/_regtest/mine':
                rpc('generatetoaddress', 1, rpc('getnewaddress'))
                return self.antworte(200, 'ok')
            if self.path == '/_regtest/neue_adresse':
                return self.antworte(200, rpc('getnewaddress', '', 'bech32'))
            self.antworte(404, 'nicht da')
        except Exception as e:
            # Esplora meldet Ablehnungen als 400 mit dem Grund von bitcoind
            self.antworte(400, str(e))

if __name__ == '__main__':
    ThreadingHTTPServer(('127.0.0.1', int(sys.argv[1]) if len(sys.argv) > 1 else 3002), H).serve_forever()
