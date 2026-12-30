Reframing this as a regression, because that is what it is.

In 2015 obscuren opened #248 with exactly this failure, in these words: "Unhandled point-at-infinity in public key recovery may lead to full-scale DoS and/or blockchain forks." It was fixed at the time by returning 0 from recovery (obscuren/secp256k1-go@20a95cb2d816bc641d95d2d9b5be46d574de47d5). That behaviour was lost when the wrapper changed: `crypto.Ecrecover` now errors out instead of returning the point, so `SigToPub` never gets a key and `types.Sender` fails. The risk obscuren described is unchanged; only the symptom moved from "unhandled" to "handled by refusing".

Two-command reproduction, no patched node needed, stock geth first and patched geth after: https://github.com/knarfy/infinity-recovery

Live transaction on mainnet, signed with the all-zero key, valid and unbroadcastable today:

    hash    0x9e8a13319e079ec6d03557debc7904a2fcfc50e8ff852dc07404556c8b10613e
    from    0x3f17f1962B36e491b30A40b2405849e597Ba5FB5  (10.4761 ETH)
    to      0x8ad1ed2f24582dff6d5deb15e56a2fd5ad2a240e
    chainId 1, nonce 0, gas 21000

Rejected by all 12 public endpoints and 5 clients tested (geth 1.16.7 / 1.17.9 / 1.17.12, reth 2.12.1, cloudflare), and by the two ETC nodes, with the same root cause. None tolerates it, so nothing is lost by accepting it.

EIP: ethereum/EIPs#13040
ETC twin with tests: etclabscore/core-geth#724
