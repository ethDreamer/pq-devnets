# Brakebear observation pilot on devnet-1

This default-off pilot adds **infrastructure observations only** on two existing hosts:

| Host | Existing role | Region |
| --- | --- | --- |
| `lighthouse-geth-1` | Lighthouse BN + VC, 500 validator keys | DigitalOcean `tor1` |
| `lighthouse-geth-observe-1` | Lighthouse observation BN, no VC | DigitalOcean `tor1` |

The `pq_bandwidth_pilot_*` variable names are retained from the original pilot.
Lighthouse flags, images and export settings are no longer part of this change.
Merged [#24](https://github.com/ethpandaops/pq-devnets/pull/24) and
[#25](https://github.com/ethpandaops/pq-devnets/pull/25) already configure gossip
metrics and the 100ms `lighthouse-geth-1` pilot. Enabling or disabling Brakebear
observation must leave those settings, VC settings and local observer experiments
unchanged. The second host does not gain client bandwidth or CL exports here.

## Dependencies and activation gate

Leave `pq_bandwidth_pilot_enabled: false` until:

1. [Brakebear #37](https://github.com/ethpandaops/brakebear/pull/37) is available in
   a verified immutable image, with its actual source revision recorded.
2. Xatu supports **`eth.infra.network_context` and `eth.infra.network_samples`**
   throughout sentry conversion, downstream dispatch, storage and query consumers.
   The old [Xatu #1008](https://github.com/ethpandaops/xatu/pull/1008) is closed.
   Its merged replacements #1011/#1012 cover CL events and client metrics but
   **do not ingest Brakebear events**. Separate infrastructure ingestion is required.
3. Deploy those downstream tables/writers/consumers before the new local sentry
   image and before Brakebear producers. Use the final reviewed migration order;
   no old PR migration number is a rollout instruction. Include both infrastructure
   event variants in any downstream output allowlists.

No Lighthouse rebuild or image override is required by this pilot. No image digest
is fabricated. Set these variables in the persisted deployment inventory:

- `pq_bandwidth_pilot_xatu_image` and `pq_bandwidth_pilot_brakebear_image`:
  verified `repository@sha256:<digest>` references.
- `pq_bandwidth_pilot_brakebear_revision`: the collector image's full source commit.
- `pq_bandwidth_pilot_deployment_ref`: immutable inventory/deployment record for
  those pins and settings.
- `pq_bandwidth_pilot_receiver_ready: true`: only after verifying infrastructure
  ingestion and storage. Existing client metrics support alone is insufficient.
- Finally, `pq_bandwidth_pilot_enabled: true`.

The preflight rejects enabled collection with missing pins/readiness and restricts
selection to the two hosts above. It makes no host connections and is not proof of
persistence. If using an extra-vars file initially, pass it on every deployment
stage and subsequent run until the same settings are saved in inventory.

## Collection and identities

- Existing shaping remains enabled (`collect_only: false`), with exactly the same
  rates and exemptions. The observer samples every100ms and exports batches once
  per second, as configured by the collector implementation.
- Services select exact `beacon` and `execution` container names. Empty interface
  lists discover non-loopback interfaces and their IFBs. The host uplink comes
  from Ansible's default IPv4 route interface, with an explicit override for
  bonded, tunneled, multiple-uplink or IPv6-only hosts.
- Brakebear uses host networking; its endpoint is `http://127.0.0.1:14317`.
  The selected sentry publishes gRPC port4317 only on host loopback14317. Existing
  BN/VC Docker connections remain unchanged. The sentry's existing OTLP receiver
  and unfiltered output stay enabled; infrastructure intake must exist in its image.
- Health binds to the private Docker bridge at `172.17.0.1:9106`, scraped every30s.
  Verify that bridge address/firewall on the hosts. No public listener is added.
- `host.id` is `pq-devnet-1-<inventory_hostname>`, matching Chrony/Prometheus
  instance identity. Service `node_id` values use the bare inventory hostname.
  Each process retains its own UUID; do not equate Brakebear and BN process IDs.
- Provider/region come from inventory. Instance ID/type remain unknown unless
  supplied. Provider bandwidth caps must not be inferred from NIC speed or Linux
  shaping limits.

The existing Brakebear and Xatu Ansible roles already expose config, environment,
ports and necessary access. No role API or privilege change is required. Record
actual deployed role revisions with the rollout.

## Staged deployment

Use normal repository setup and operator secrets. These are rollout instructions,
not actions performed by this PR. From `ansible/`, with the pins/gates saved:

```sh
ansible-playbook -i inventories/devnet-1/inventory.ini bandwidth_pilot_preflight.yaml --check --limit lighthouse-geth-1,lighthouse-geth-observe-1
```

After downstream Xatu infrastructure support is verified, update only local
sentries, verify the loopback receiver, then enable collector and health scraping:

```sh
ansible-playbook playbook.yaml --limit lighthouse-geth-1,lighthouse-geth-observe-1 --tags ethereum_node_xatu_sentry
ansible-playbook playbook.yaml --limit lighthouse-geth-1,lighthouse-geth-observe-1 --tags brakebear,prometheus
```

Inspect `--list-tasks`/`--check` with the installed collection before applying.
Persisted normal-deployment facts are expected. Do not redeploy BNs/VCs or the whole
network for this pilot. Restarting Brakebear may briefly reapply its existing
shaping rules even though configured limits remain unchanged.

## Acceptance and rollback

1. Verify actual collector/sentry image digests and source revisions. Confirm
   Lighthouse commands, metrics settings, VC and observer flags did not change.
2. Verify private receiver/health connectivity and new infrastructure records in
   storage, not merely successful OTLP acknowledgements.
3. Join context/samples and resolve container/host interfaces, namespaces, limits,
   process identities, genesis identity and Chrony mapping. Missing provider/queue
   facts remain missing, never zero.
4. Check collector and downstream rejection/drop/export counters. Measure CPU,
   memory and export volume; use actual sample intervals and counter generations.
5. On `lighthouse-geth-1`, compare infrastructure observations with existing OTel
   gossip metrics while retaining their distinct byte boundaries. They are not
   interchangeable or additive traffic sources. Keep counter resets/gaps explicit.
6. Only after this passes, separately authorize any controlled bandwidth change.

Disable the pilot and apply the same selected-host roles to roll back. This removes
Brakebear observation, private receiver binding and health scrape and restores
normal collector/sentry images. **It does not disable Sam's client metrics pilot.**
Keep rollout times and check shaping rules after collector restarts.

## Offline validation

```sh
python scripts/tests/test-bandwidth-pilot.py
```

The test uses actual inventory with synthetic credentials: cohort selection,
on/off templates, shaping preservation, private endpoints, genesis identity and
unchanged Lighthouse/VC settings (including Sam's100ms host override). It neither
connects to hosts nor decrypts secrets. Preflight is separately syntax checked and
exercised for disabled, incomplete and complete fixture configurations. Runtime
connectivity, image provenance and storage joins remain deployment checks.
