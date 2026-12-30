#!/usr/bin/env bash
# Twin test: a block carrying the point-at-infinity transaction is rejected by a
# stock node and accepted by a patched one. Same genesis, same RLP, two binaries.
# usage: twin_test.sh <stock-geth> <patched-geth> [datadir]
set -u
STOCK=$1; PATCHED=$2; D=${3:-/tmp/twin_$$}
HERE=$(cd "$(dirname "$0")" && pwd)
rm -rf "$D"; mkdir -p "$D/ns" "$D/np"
"$STOCK"   --datadir "$D/ns" init "$HERE/twin/genesis.json" >/dev/null 2>&1
"$PATCHED" --datadir "$D/np" init "$HERE/twin/genesis.json" >/dev/null 2>&1
echo "== stock node (expects rejection at block 23) =="
"$STOCK" --datadir "$D/ns" import "$HERE/twin/chain.rlp" > "$D/ns.log" 2>&1
echo "  exit=$?"
grep -iE 'invalid block|recovery failed' "$D/ns.log" | tail -2
echo "== patched node (expects a clean import) =="
"$PATCHED" --datadir "$D/np" import "$HERE/twin/chain.rlp" > "$D/np.log" 2>&1
echo "  exit=$?"
grep -icE 'invalid block|recovery failed' "$D/np.log" | sed 's/^/  errors: /'
grep -c 'Imported new chain segment' "$D/np.log" | sed 's/^/  segments: /'
echo "== done =="
