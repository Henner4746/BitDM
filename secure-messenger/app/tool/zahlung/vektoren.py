# Erzeugt die unabhaengigen Pruefvektoren in test/support/zahlung_hilfe.dart.
#
# Lief am 30.11.2026 in CT 107 (Python 3.13) in einem Wegwerf-venv:
#   python3 -m venv venv && ./venv/bin/pip install bech32==1.2.0 base58==2.1.1 \
#       monero==1.1.1 pycryptodomex embit==0.8.0
#   ./venv/bin/python -I vektoren.py
#
# ACHTUNG bech32 1.2.0 kennt kein Bech32m: fuer Witness v1 (Taproot) kodiert es
# mit der alten Pruefsumme und liefert damit eine nach BIP350 ungueltige
# Adresse. Taproot deshalb mit embit. Die falsche steht als Negativbeispiel in
# zahlung_hilfe.dart (btcP2trAltePruefsumme).
import hashlib, json
import base58, bech32
from monero import base58 as xb58
from monero.address import address as xmr_address
from Cryptodome.Hash import keccak

def h(tag, n=32):
    return hashlib.sha256(tag.encode()).digest()[:n]

out = {}
# Bitcoin Base58Check
h160 = h('bitdm-p2pkh', 20)
out['p2pkh'] = base58.b58encode_check(b'\x00' + h160).decode()
out['p2sh'] = base58.b58encode_check(b'\x05' + h('bitdm-p2sh', 20)).decode()
out['p2pkh_test'] = base58.b58encode_check(b'\x6f' + h160).decode()
out['p2sh_test'] = base58.b58encode_check(b'\xc4' + h160).decode()
out['wiki_p2pkh_ok'] = base58.b58decode_check('1BvBMSEYstWetqTFn5Au4m4GFg7xJaNVN2').hex()
out['wiki_p2sh_ok'] = base58.b58decode_check('3J98t1WpEZ73CNmQviecrnyiWrnqRhWNLy').hex()
# Bech32 (Referenz von sipa)
out['p2wpkh'] = bech32.encode('bc', 0, list(h('bitdm-wpkh', 20)))
out['p2wsh'] = bech32.encode('bc', 0, list(h('bitdm-wsh', 32)))
out['p2tr'] = bech32.encode('bc', 1, list(h('bitdm-tr', 32)))
out['p2tr_test'] = bech32.encode('tb', 1, list(h('bitdm-tr', 32)))
out['regtest'] = bech32.encode('bcrt', 0, list(h('bitdm-wpkh', 20)))
for k in ('p2wpkh','p2wsh','p2tr'):
    hrp = 'bc'
    assert bech32.decode(hrp, out[k])[0] is not None

def xmr(netbyte, spend, view, pid=b''):
    data = bytes([netbyte]) + spend + view + pid
    k = keccak.new(digest_bits=256); k.update(data)
    return xb58.encode((data + k.digest()[:4]).hex())

spend, view = h('bitdm-spend'), h('bitdm-view')
out['xmr_haupt'] = xmr(18, spend, view)
out['xmr_unter'] = xmr(42, spend, view)
out['xmr_integriert'] = xmr(19, spend, view, h('bitdm-pid', 8))
out['xmr_testnet'] = xmr(53, spend, view)
out['xmr_stagenet'] = xmr(24, spend, view)
out['xmr_stagenet_unter'] = xmr(36, spend, view)
# Gegenprobe mit der Monero-Bibliothek (Netz + Pruefsumme)
for k in ('xmr_haupt','xmr_unter','xmr_integriert','xmr_testnet','xmr_stagenet'):
    a = xmr_address(out[k])
    out[k + '_typ'] = type(a).__name__ + ':' + a.net
gf = '44AFFq5kSiGBoZ4NMDwYtN18obc8AemS33DBLWs3H7otXft3XjrpDtQGv7SqSsaBYBb98uNbr2VBBEt7f2wfn3RVGQBEP3A'
try:
    a = xmr_address(gf); out['xmr_spendenkonto'] = gf; out['xmr_spendenkonto_typ'] = type(a).__name__ + ':' + a.net
except Exception as e:
    out['xmr_spendenkonto_fehler'] = repr(e)
# Keccak-256 leer (Ethereum-Wert), SHA3 zum Vergleich
k = keccak.new(digest_bits=256); k.update(b''); out['keccak_leer'] = k.hexdigest()
out['sha3_leer'] = hashlib.sha3_256(b'').hexdigest()
print(json.dumps(out, indent=1))

# Taproot mit Bech32m (embit)
from embit import bech32 as eb
print('p2tr', eb.encode('bc', 1, list(h('bitdm-tr', 32))))
print('p2tr_test', eb.encode('tb', 1, list(h('bitdm-tr', 32))))
