# pq-devnet-2 spec

:::info
:mega: pq-devnet-2 target launch date: 08.12.2026
:::

:::info
:checkered_flag: **Scope.** PQ from genesis, 65,536 validators on 182 nodes. Post-quantum keys come from the mnemonic (ERC-8517) instead of the BLS key, keystores are ERC-8519, and the committee count rotates (`X_COMMITTEE_COUNTS`).
:::

## Launch plan

Three networks on 08.12, a few hours apart. Same 65,536 validators, keys, node layout and spec targets each time; only the aggregate proof transport changes, one change per network.

| Network | Aggregate proof transport | Branch |
|---------|---------------------------|--------|
| pq-devnet-2 | gossipsub (baseline) | `pq-devnet-2` |
| pq-devnet-2-waggle | WOOF over waggle ([EIP-8529](https://github.com/ethereum/EIPs/pull/12792)) | `pq-devnet-2-waggle` |
| pq-devnet-2-waggle-announce-pull | WOOF + announce and pull | `pq-devnet-2-waggle-announce-pull` |

The later two branch from `pq-devnet-2` and keep the telemetry. All three run the identical network config (clients, node counts, validator split), so every client implements all three transports.

## Targets

| Component | Target |
|-----------|--------|
| Consensus spec | [`ethereum/consensus-specs@66f143ec`](https://github.com/ethereum/consensus-specs/commit/66f143ec87da07452e3059b0954584014043125e) (`pq` branch) ([reference tests](https://github.com/ethereum/consensus-specs/actions/runs/46771372083)) |
| Seed derivation | [ERC-8517 `@c431c065`](https://github.com/ethereum/ERCs/blob/c431c06599b67dc7cd8385339b930fef0dfad507/ERCS/erc-8517.md) |
| Keystore | [ERC-8519 `@c3874cb5`](https://github.com/ethereum/ERCs/blob/c3874cb53668850bddb0409aa4e27bfcfa0670e9/ERCS/erc-8519.md) |
| leanVM | v0.19.2 (0.19.0 is compatible) |
| Telemetry | [`ethDreamer/pq-measurement-spec@efdd060b`](https://github.com/ethDreamer/pq-measurement-spec/tree/efdd060bd5814c10c31f2d1bef6e9a2e7fa8843c), wire `eth.telemetry/0.5`, registry 0.10.0, behind `--telemetry-events=pq,cl` |
| Execution layer | [tests@v21.0.3](https://github.com/ethereum/execution-specs/releases/tag/tests%40v21.0.3) |

## Changes since pq-devnet-1

| Change | pq-devnet-1 | pq-devnet-2 |
|--------|-------------|-------------|
| Key derivation | `sha256("leanxmss-seed" \|\| bls_sk)`, `sha256("vrf-seed" \|\| bls_sk)` | ERC-8517: `m/5326/3600/<chain_id>/<role>/<i>`, `HKDF-Expand(account_seed, "leanXMSS key" \| "VRF key", 32)` |
| Keystore | BLS keystore (version 4) | ERC-8519 (version 5, scheme `leanxmss`, holds the account seed) |
| Committee count | Static, capped by `X_MAX_COMMITTEE_COUNT_PER_SLOT` | `X_COMMITTEE_COUNTS: [16, 8, 4, 2, 1]`, eight epochs per entry ([PR-5879](https://github.com/ethereum/consensus-specs/pull/5879)) |
| Preregistration expiry | `expiry_slot`, `PREREGISTRATION_EXPIRY_SLOTS` | `expiry_epoch`, `PREREGISTRATION_EXPIRY_EPOCHS = 8192` |
| Telemetry | Lighthouse only | Every client, wire 0.5 |
| Validators / nodes | 10,000 / 20 | 65,536 / 182 |

`chain_id` is the network's `DEPOSIT_CHAIN_ID`. Role `0` is a validator, `1` a builder (no VRF seed). SSZ sizes and the `.bin`, `.vrf`, `.xmss` file formats are unchanged.

## Network

| Class | Nodes | Validators per node | Custody groups | Down / up | Added latency |
|-------|:-----:|:-------------------:|:--------------:|:---------:|:-------------:|
| Supernode | 127 | 500 (one node 416) | 128 | 1 Gbit / 1 Gbit | None |
| Large | 30 | 64 | 64 | 100 / 50 Mbit | 15 ± 5 ms |
| Small | 25 | 8 | 8 | 50 / 15 Mbit | 40 ± 10 ms |

| Client | Supernode | Large | Small | Validators |
|--------|:---------:|:-----:|:-----:|-----------:|
| Lighthouse | 50 | 7 | 9 | 25,436 |
| Prysm | 30 | 4 | 6 | 15,304 |
| Nimbus | 11 | 9 | 1 | 6,084 |
| Teku | 7 | 2 | 4 | 3,660 |
| Lodestar | 7 | 2 | 2 | 3,644 |
| Grandine | 6 | 2 | 1 | 3,136 |
| ethlambda | 8 | 2 | 1 | 4,136 |
| Silver | 8 | 2 | 1 | 4,136 |

Every execution client is geth.

| Epochs (mod 40) | Committees per slot | Validators per committee |
|:---------------:|:-------------------:|:------------------------:|
| 0-7 | 16 | 128 |
| 8-15 | 8 | 256 |
| 16-23 | 4 | 512 |
| 24-31 | 2 | 1,024 |
| 32-39 | 1 | 2,048 |

## Tooling

| Tool | Pin |
|------|-----|
| Genesis generator | [`ethpandaops/ethereum-genesis-generator@7883808`](https://github.com/ethpandaops/ethereum-genesis-generator/commit/7883808) (`pq`), image `ethpandaops/ethereum-genesis-generator:pq` |
| Genesis state | [`ethpandaops/eth-beacon-genesis@3476158`](https://github.com/ethpandaops/eth-beacon-genesis/commit/34761583630ae42956a9378a92cc4d20b6221415) (`pq`) |
| go-eth2-client | [`pk910/pq-upstream-sync-v0.30.3@97971362`](https://github.com/ethpandaops/go-eth2-client/pull/76) |
| Key generator | `ghcr.io/ethpandaops/eth2-val-tools:master`, `pq-keys` |
| Kurtosis keys | `https://pq-keys.ethpandaops.io/public/v2/kurtosis/1000/`, first 1,000 keys of the default mnemonic on network ID `3151908` |

```sh
docker run --rm --gpus all -u "$(id -u):$(id -g)" -v ~/pq-keys:/out ghcr.io/ethpandaops/eth2-val-tools:master \
  pq-keys --mnemonic "<mnemonic>" --chain-id <chain_id> --source-min 0 --source-max <count> --out-loc /out
```

About 1.1 s per key on an RTX 5090, 19 h for 65,536 keys.

## Check values

Default ethereum-package mnemonic, chain ID `3151908`, validator role.

| Account | leanXMSS public key | VRF root |
|---------|---------------------|----------|
| 0 | `7af1834ab2c0d654f5f7a262e1c7d1422a57718cb03a1a437072a22087d08da1` | `6f3f2b849d7f825151764bf862b1b132b80cd2b6e38b7024002c1a23aeb4c9d6` |
| 1 | `dbd6d5a5e0ac91de2d96f48d3b0a4811dc549e671386e6854f6d8ca73e912ba4` | `57f59083c25b4e982c4641a897472105cac37f1b2ac6dc3445e17ae707a7353a` |

## Client images

Read from each `pq-devnet-2` branch on 03.12, not run. Lodestar, Nimbus and ethlambda report fixes since; not read again.

| Client | Image | Commit | Open against the targets |
|--------|-------|--------|--------------------------|
| Silver | `ethpandaops/silver:pq-devnet-2` | `ead85fb` | Telemetry wire 0.4. ERC-8519 with PBKDF2 only |
| Teku | `ethpandaops/teku:pq-devnet-2` | `b052fe6` | No ERC-8519 (mnemonic file). Telemetry wire 0.4. |
| Lodestar | `ethpandaops/lodestar:pq-devnet-2` | `bcd914f` | No ERC-8519 (mnemonic flag). |
| Nimbus | `ethpandaops/nimbus-eth2:pq-devnet-2` | `d69c673` | No ERC-8519. Falls back to the BLS derivation without a mnemonic. Validator client config parsing of `X_COMMITTEE_COUNTS`. Telemetry wire 0.4. |
| Grandine | `ethpandaops/grandine:pq-devnet-2` | `be63763` | No ERC-8519. No `pq.*` telemetry. Clamps `X_COMMITTEE_COUNTS` on minimal. |
| ethlambda | `ethpandaops/ethlambda:pq-devnet-2` | `5552e28` | Still `expiry_slot`. Spec target `4c296784`. Telemetry wire 0.4. |
| Lighthouse | `ethpandaops/lighthouse:pq-devnet-2` | `4c2f216` | Not read yet |
| Prysm | `ethpandaops/prysm-beacon-chain:pq-devnet-2`, `ethpandaops/prysm-validator:pq-devnet-2` | `2811635` | Still `expiry_slot` at `640683d` |

## PRs

- [PR-2214 - Add ERC: Post-Quantum Validator Seed Derivation](https://github.com/ethereum/ERCs/pull/2214) Merged :heavy_check_mark:
- [PR-2215 - Add ERC: Post-Quantum Validator and Builder Keystore](https://github.com/ethereum/ERCs/pull/2215) Merged :heavy_check_mark:
- [PR-5879 - Add X_COMMITTEE_COUNTS to rotate committee counts](https://github.com/ethereum/consensus-specs/pull/5879) Merged :heavy_check_mark:
- [PR-76 - Re-sync pq onto upstream v0.30.3](https://github.com/ethpandaops/go-eth2-client/pull/76) Open :exclamation:
- [PR-341 - feat: generate genesis for the consensus-specs pq fork](https://github.com/ethpandaops/ethereum-genesis-generator/pull/341) Open :exclamation:

## Local testing

Silver and Prysm with dora, 128 validators. At most 1,000 validators on the default keys.

```sh
kurtosis run --image-download always --enclave pq-devnet-2 github.com/ethpandaops/ethereum-package@pq --args-file https://raw.githubusercontent.com/ethpandaops/ethereum-package/pq/.github/tests/pq-devnet-2.yaml
```

---

Previous devnet: https://notes.ethereum.org/@ethpandaops/pq-devnet-1
