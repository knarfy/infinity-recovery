# Sender recovery of a transaction signed with the zero private key

The private key `0x00...00` (32 zero bytes) has a well known, publicly spendable
address: `0x3f17f1962B36e491b30A40b2405849e597Ba5FB5`, because with `d = 0` the
public key is the point at infinity and `keccak256(0x00 * 64)[12:]` is exactly
that address. The account holds ETH on mainnet and ETC on Ethereum Classic.

Every transaction signed with that key is rejected by every client:

| client | error |
|---|---|
| geth 1.16.7 / 1.17.9 / 1.17.12 | `recovered pubkey is the point at infinity` / `recovery failed` |
| reth 2.12.1 | `invalid transaction signature` |
| cloudflare | `recovering sender from signature: recovery failed` |
| core-geth (ETC) | `invalid sender` |

The signature is mathematically sound. With `d = 0` the relation `s * R == e * G`
holds, recovery returns the identity, and the clients refuse to turn it into an
address. It is an implementation gap, not a cryptographic one.

## Reproduce

    ./repro.sh

The script builds stock geth, shows the rejection, applies `0001-infinity-sender.patch`,
rebuilds, and shows the same transaction accepted and mined.

## Patch

`0001-infinity-sender.patch` makes `crypto.Ecrecover`, `crypto.SigToPub` and
`types.Sender` return the infinity point as a valid result, with `X` and `Y` as
non nil `big.Int` so that `PubkeyToAddress` does not panic. The recovered sender
is the address above.

Upstream: https://github.com/ethereum/go-ethereum/pull/36564
ETC twin: https://github.com/etclabscore/core-geth/pull/724
