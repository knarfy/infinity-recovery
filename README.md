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
