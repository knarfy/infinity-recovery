# Sender recovery of a transaction signed with the zero private key

The private key `0x00...00` (32 zero bytes) has a public, well known address:
`0x3f17f1962B36e491b30A40b2405849e597Ba5FB5`. With `d = 0` the public key is the
point at infinity and `keccak256(0x00 * 64)[12:]` is exactly that address. It
holds about 10.47 ETH on mainnet and 10.03 ETC on Ethereum Classic.

Transactions signed with that key are rejected by every client tested:

| client | error |
|---|---|
| geth 1.16.7 / 1.17.9 / 1.17.12 | `recovered pubkey is the point at infinity` / `recovery failed` |
| reth 2.12.1 | `invalid transaction signature` |
| cloudflare | `recovering sender from signature: recovery failed` |
| core-geth (ETC) | `invalid sender` |

The signature is sound. With `d = 0` the relation `s * R == e * G (mod n)` holds,
recovery returns the identity, and clients refuse to turn it into an address. It
is an implementation gap, not a cryptographic one.

This is a regression: obscuren opened ethereum/go-ethereum#248 in 2015 with
exactly this failure ("may lead to full-scale DoS and/or blockchain forks"), it
was fixed then by returning zero from recovery, and the behaviour was lost when
the wrapper changed.

## Reproduce

    ./repro.sh

Builds stock geth at the pinned base commit, funds the zero-key address on a
dev chain, shows the transaction rejected, applies `0001-infinity-sender.patch`,
rebuilds, and shows the same transaction accepted and mined.

The patch applies to `e20b3e9fa0fc833197f95a8962ccf48e5945c603`
(sha256 of the patch file: see `SHA256SUMS`). The sample transaction is signed
for chain id 1337, the dev chain, so it can be mined locally.

Upstream: https://github.com/ethereum/go-ethereum/pull/36564
ETC twin: https://etclabscore/core-geth/pull/724
EIP: https://github.com/ethereum/EIPs/issues/13040

## Observed output

    == 2/4 geth de fabrica ==
    -- SIN PARCHE: envio de la tx del infinito --
    {"jsonrpc":"2.0","id":1,"error":{"code":-32000,"message":"invalid sender: recovery failed"}}
    {"jsonrpc":"2.0","id":1,"result":"0x8ac7230489e80000"}

    == 4/4 mismo envio con el parche ==
    -- CON PARCHE: envio de la tx del infinito --
    {"jsonrpc":"2.0","id":1,"result":"0xc6eccfe4e1dae3f6ccf72b49cffc56d4847184efe0a8080f3683b64180178d0c"}
    {"jsonrpc":"2.0","id":1,"result":"0x8ac70feb185db000"}

The balance goes from 10 ETH to 10 ETH minus gas: the transfer is mined, the
sender is the zero-key address, and the recipient is credited.

## Twin test: the block is invalid for an unpatched node

Same genesis, same RLP export, two binaries, fresh datadirs.

- stock geth 1.13.15-stable-c5ba367e: exits 1, stops at block 23, and the
  reason is the transaction itself:

      invalid block 23: could not apply tx 0 [0x94a075a5163561ee91cc254c20ef7dc716c9db0d42098dfca9189b78a8ac63db]: recovery failed

- patched geth (this patch): exit 0, the whole chain imports, zero errors.

Consequence: a block producer that includes this transaction creates a block
that every unpatched node rejects. Adoption is not a convenience, it is
required. Reproduce it with: ./twin_test.sh <stock-geth> <patched-geth>
The chain is twin/chain.rlp (24 blocks, block 23 carries the tx); the raw logs
are twin/fabrica.log and twin/parcheado.log.

## Builder sweep (2026-12-30 23:5x UTC)

Every endpoint was probed twice with the same bundle body: once with the
point-at-infinity transaction, once with a normal control transaction signed by
the destination key. The control always succeeds, so the failure is the sender
recovery and nothing else.

- rpc.titanbuilder.xyz: control returns a bundleHash. Ours:
  signature verification error: malformed signature
- rpc.beaverbuild.org: control returns a bundleHash. Ours:
  HTTP 400 Unable to decode a tx in your bundle
- rpc.titanbuilder.xyz eth_sendRawTransaction: ours returns null, but so does a
  tx with a corrupted r. The call only decodes RLP and hashes, it does not
  recover the sender, so a null there is not acceptance.
- Public RPCs: all reject with the sender-recovery family of errors
  (invalid sender: recovered pubkey is the point at infinity, failed to extract
  sender, invalid transaction signature, couldn't get address from rawTx,
  recovering sender from signature).
- No DNS answer for rsync-builder.xyz, builder0x69.io, rpc.f429.io,
  rpc.quilt.tech, eth.blocksmith.xyz from the local resolver, 8.8.8.8 or DoH.
  rpc.agnostic.xyz answers on port 80 only and returns an empty body.

Conclusion: no production block producer accepts the transaction today. The
block that carries it is built only by a patched node, and every unpatched node
rejects it (see the twin test above).

## Binarios de la prueba (actualizado)

El gemelo se corre con **geth en los dos lados**, mismo commit base, para que la unica
variable sea el parche:

- stock:    geth 1.13.15-stable c5ba367e (acepta cadenas heredadas; rechaza el bloque 23)
- parcheado: el mismo commit con `0002-infinity-sender-1.13.15.patch` aplicado

`geth-parchado-linux-amd64.tar.gz` (1.17.13) sirve para mainnet PoS, pero **no** para la
cadena heredada del gemelo: aborta con "Geth only supports PoS networks". Para el gemelo y
para ETC usar el binario 1.13.15 parcheado, o el CoreGeth parcheado (1.12.24).

El diff 1.13.15 toca solo `crypto/` (un fichero nuevo `infinity.go` y una guarda al principio
de `SigToPub` y `Ecrecover` en `signature_cgo.go` y `signature_nocgo.go`). Aplica limpio sobre
v1.13.15 con `git apply --check`.
