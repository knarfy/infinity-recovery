#!/bin/bash
set -e
BASE=e20b3e9fa0fc833197f95a8962ccf48e5945c603
W=$(mktemp -d); cd "$W"
git clone https://github.com/ethereum/go-ethereum src
cd src
git checkout --quiet "$BASE"
RAW=$(cat /tmp/kit/tx_infinity.hex)
probar(){
  local puerto=$1 etiqueta=$2
  ./build/bin/geth --dev --dev.period 1 --http --http.port "$puerto" --http.api eth >/dev/null 2>&1 &
  local GP=$!; sleep 6
  local DEV
  DEV=$(curl -s -X POST -H 'Content-Type: application/json' --data '{"jsonrpc":"2.0","id":1,"method":"eth_accounts","params":[]}' http://127.0.0.1:$puerto | sed -n 's/.*"\(0x[0-9a-fA-F]\{40\}\)".*/\1/p')
  curl -s -X POST -H 'Content-Type: application/json' --data "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"eth_sendTransaction\",\"params\":[{\"from\":\"$DEV\",\"to\":\"0x3f17f1962B36e491b30A40b2405849e597Ba5FB5\",\"value\":\"0x8AC7230489E80000\"}]}" http://127.0.0.1:$puerto >/dev/null
  sleep 3
  echo "-- $etiqueta: envio de la tx del infinito --"
  curl -s -X POST -H 'Content-Type: application/json' --data "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"eth_sendRawTransaction\",\"params\":[\"$RAW\"]}" http://127.0.0.1:$puerto; echo
  sleep 3
  curl -s -X POST -H 'Content-Type: application/json' --data '{"jsonrpc":"2.0","id":1,"method":"eth_getBalance","params":["0x3f17f1962B36e491b30A40b2405849e597Ba5FB5","latest"]}' http://127.0.0.1:$puerto; echo
  kill $GP 2>/dev/null || true; sleep 2
}
echo "== 1/4 compilando geth de fabrica en $BASE =="
make geth >/dev/null 2>&1
./build/bin/geth version | sed -n 2p
echo "== 2/4 geth de fabrica =="
probar 18545 "SIN PARCHE"
echo "== 3/4 aplicando el parche =="
git apply /tmp/kit/0001-infinity-sender.patch
make geth >/dev/null 2>&1
echo "== 4/4 mismo envio con el parche =="
probar 18546 "CON PARCHE"
echo "hecho"
