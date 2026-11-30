# Gegenprobe fuer lib/core/wallet/: Adressen und eine signierte Transaktion mit embit.
import json
from embit import bip39, bip32, script
from embit.networks import NETWORKS
from embit.transaction import Transaction, TransactionInput, TransactionOutput
W = 'abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about'
seed = bip39.mnemonic_to_seed(W)
root = bip32.HDKey.from_seed(seed)
out = {}
def adr(pfad, netz):
    k = root.derive(pfad)
    return script.p2wpkh(k.key).address(NETWORKS[netz])
out['main_0_0'] = adr("m/84h/0h/0h/0/0", 'main')
out['main_0_1'] = adr("m/84h/0h/0h/0/1", 'main')
out['main_1_0'] = adr("m/84h/0h/0h/1/0", 'main')
out['test_0_0'] = adr("m/84h/1h/0h/0/0", 'test')
out['regtest_0_0'] = adr("m/84h/1h/0h/0/0", 'regtest')
# Transaktion: zwei Eingaenge (testnet-Schluessel 0/0 und 0/1), drei Ausgaenge
k0 = root.derive("m/84h/1h/0h/0/0"); k1 = root.derive("m/84h/1h/0h/0/1")
eing = [('aa'*32, 1, 150000, k0), ('0123456789abcdef'*4, 0, 50000, k1)]
tx = Transaction(version=2, locktime=0)
for txid, vout, wert, k in eing:
    tx.vin.append(TransactionInput(bytes.fromhex(txid), vout, sequence=0xfffffffd))
ziele = [
  (script.p2wpkh(root.derive("m/84h/1h/0h/0/7").key), 120000),
  (script.Script(bytes.fromhex('5120' + '11'*32)), 30000),
  (script.Script(bytes.fromhex('76a914' + '22'*20 + '88ac')), 40000),
]
for sc, w in ziele:
    tx.vout.append(TransactionOutput(w, sc))
for i, (txid, vout, wert, k) in enumerate(eing):
    sc = script.p2pkh(k.key)  # scriptCode fuer P2WPKH
    h = tx.sighash_segwit(i, sc, wert)
    sig = k.key.sign(h)
    tx.vin[i].witness = script.Witness([sig.serialize() + bytes([1]), k.key.sec()])
out['tx_hex'] = tx.serialize().hex()
out['tx_id'] = tx.txid().hex()
out['ziel_skripte'] = [sc.data.hex() for sc, w in ziele]
out['ziel_werte'] = [w for sc, w in ziele]
out['eingaenge'] = [[t, v, w] for t, v, w, k in eing]
print(json.dumps(out, indent=1))
