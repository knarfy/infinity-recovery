#!/bin/bash
set -e
W=$(mktemp -d); cd "$W"
git clone --depth 1 https://github.com/ethereum/go-ethereum src
cd src
echo "== 1/4 compilando geth de fabrica =="
make geth >/dev/null 2>&1
./build/bin/geth version | head -1
echo "== 2/4 rechazo con el binario de fabrica =="
cat > /tmp/tx.hex <<'TX'
$(cat /tmp/raw_eth_final.hex)
TX
./build/bin/geth --dev --dev.period 0 --http --http.port 18545 >/dev/null 2>&1 &
GPID=$!; sleep 8
RAW=$(cat /tmp/tx.hex)
curl -s -X POST -H 'Content-Type: application/json' \
  --data "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"eth_sendRawTransaction\",\"params\":[\"$RAW\"]}" \
  http://127.0.0.1:18545; echo
kill $GPID 2>/dev/null || true
echo "== 3/4 aplicando el parche =="
git apply /tmp/kit/0001-infinity-sender.patch
make geth >/dev/null 2>&1
echo "== 4/4 misma tx, ahora aceptada =="
./build/bin/geth --dev --dev.period 0 --http --http.port 18546 >/dev/null 2>&1 &
GPID=$!; sleep 8
curl -s -X POST -H 'Content-Type: application/json' \
  --data "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"eth_sendRawTransaction\",\"params\":[\"$RAW\"]}" \
  http://127.0.0.1:18546; echo
kill $GPID 2>/dev/null || true
echo "hecho"
