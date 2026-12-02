# Lighthouse bandwidth pilot on devnet-1

This is a **default-off, two-host integration pilot**, not a network-wide rollout:

| Host | Existing role | Region |
| --- | --- | --- |
| `lighthouse-geth-1` | Lighthouse BN + VC, 500 validator keys | DigitalOcean `tor1` |
| `lighthouse-geth-observe-1` | Lighthouse observation BN, no VC | DigitalOcean `tor1` |

These two hosts can establish that the collection path works. They are not a
representative client, geographic or bandwidth cohort. No consensus configuration,
validator assignment, gossip subscription or shaping rate changes are introduced.
The observer's existing local PQ experiments remain enabled.

## Dependencies and activation gate

The checked-in configuration is inert until `pq_bandwidth_pilot_enabled: true`.
Keep it false until all of the following are available and verified:

1. Xatu server, sinks, storage and query support for
   [bandwidth/infrastructure ingestion #1008](https://github.com/ethpandaops/xatu/pull/1008)
   and [CL publication/readiness #1004](https://github.com/ethpandaops/xatu/pull/1004).
   Apply migrations in their **final reviewed order**, not by copying PR filenames
   into production. At preparation time, size provenance occupied `032`, the
   timestamp PR still needed ordering review, CL work used `033`/`035`, and new
   traffic/infrastructure work used `036`. The platform deployment is outside
   this Ansible repository. Update downstream readers before sentries/producers.
2. A verified Xatu sentry image containing both feature sets. This pilot preserves
   `otlp.enabled: true` and the existing unfiltered output. If an external server
   allowlist exists, add the new client traffic and infrastructure context/sample
   event variants plus the CL lifecycle/stage variants; do not silently filter them.
3. A Lighthouse image containing
   [`bc35acd80794ac95866d884f695ec390ab475fba`](https://github.com/sigp/lighthouse/commit/bc35acd80794ac95866d884f695ec390ab475fba)
   or a verified descendant with the same feature set.
4. A released/built Brakebear image containing
   [observation support #37](https://github.com/ethpandaops/brakebear/pull/37). The current mutable `latest` tag is **not evidence**
   of that support. Record the exact source commit used by the image.

No fake image digest is supplied. In
`ansible/inventories/devnet-1/group_vars/all/bandwidth-pilot.yaml`, set:

- `pq_bandwidth_pilot_lighthouse_image`, `pq_bandwidth_pilot_xatu_image` and
  `pq_bandwidth_pilot_brakebear_image` to verified `repository@sha256:<digest>` refs.
- `pq_bandwidth_pilot_brakebear_revision` to the image's full source commit.
- `pq_bandwidth_pilot_deployment_ref` to an immutable inventory/deployment manifest
  reference recording these pins and settings.
- `pq_bandwidth_pilot_receiver_ready: true` only after checking downstream schema,
  writer and query readiness. This is an operator acknowledgement, not an automated
  proof that the collector persists every accepted event.
- Finally, `pq_bandwidth_pilot_enabled: true`.

Commit these intended settings to the deployment inventory so a later normal
Ansible run does not revert the pilot. If initially using an extra-vars file,
pass the same file on **every** stage and subsequent run until settings are saved.
The preflight rejects an enabled pilot without pins/readiness and restricts the
cohort to the two hosts above. Changing the cohort requires a reviewed edit.

## Configured paths and identities

- Selected BNs use `--telemetry-events=pq,cl,bandwidth`. Their existing local
  endpoint remains `http://xatu-sentry:4317` (gRPC), and `eth.node.id` stays the
  inventory hostname. VC flags and image remain at their existing settings (`pq`).
- Brakebear continues normal shaping (`collect_only: false`), with the **same**
  existing `docker_containers` rates and exemptions. The observer samples every
  100 ms and batches once per second, as fixed by the implementation.
- `beacon` and `execution` are exact container selectors. Empty service-interface
  lists ask discovery to inspect their non-loopback interfaces and associated
  IFBs; this does not assume a container interface is named `eth0`.
- The host uplink is selected from Ansible's actual default IPv4 route interface.
  `pq_bandwidth_pilot_host_interfaces` can override this with an explicitly reviewed
  list for bonded, tunneled, multi-uplink or IPv6-only hosts. Confirm this selection
  in exported context before interpreting rates.
- Brakebear already uses host PID/network access. Its OTLP endpoint is
  `http://127.0.0.1:14317`: Docker publishes **only host loopback** port14317 to the
  selected sentry's gRPC port4317. It does not depend on host resolution of the
  Docker-only `xatu-sentry` name. Standard BN/VC container connections are unchanged.
- Brakebear health binds to `172.17.0.1:9106`, matching the existing private Docker
  bridge approach used by node/Chrony exporters. Prometheus scrapes it every30s,
  not at the 100 ms sampling rate. Check the bridge address and firewall on the
  actual host before activation; this is not a public metrics listener.
- Infrastructure `host.id` is `pq-devnet-1-<inventory_hostname>`, matching the
  existing Chrony/Prometheus `instance` label. Service mappings use the bare client
  `eth.node.id`. Each emitter retains its own process identity; never join by
  pretending Brakebear and Lighthouse share a process UUID.
- Provider and region come from inventory. Instance ID/type default to unknown
  until supplied via `pq_bandwidth_pilot_instance_id`/`_instance_type`. No provider
  bandwidth cap is inferred from NIC speed or the configured Linux limits.

The existing `ethpandaops.general` Brakebear and Xatu roles already expose the
required config/environment/ports and permissions. **No collection-role change is
required for this pilot.** Pinning the deployed role revision in rollout records
is still advisable. No cloud API credentials or additional host privileges are added.

## Staged deployment

Use the normal repository setup and operator secrets. These commands are a plan;
preparing this PR did not run them against any host. From `ansible/`, after setting
all gates/pins, first validate without connecting to the hosts:

```sh
ansible-playbook -i inventories/devnet-1/inventory.ini bandwidth_pilot_preflight.yaml --check --limit lighthouse-geth-1,lighthouse-geth-observe-1
```

After the **external downstream Xatu rollout** is verified, update only the local
sentries and verify their loopback receiver. Then enable the producing services:

```sh
ansible-playbook playbook.yaml --limit lighthouse-geth-1,lighthouse-geth-observe-1 --tags ethereum_node_xatu_sentry
ansible-playbook playbook.yaml --limit lighthouse-geth-1,lighthouse-geth-observe-1 --tags ethereum_node_cl,brakebear,prometheus
```

Inspect `--list-tasks`/`--check` with the installed collection version before
applying. Persisted node facts from the normal deployment are expected. Do not
run a whole-network redeployment merely to enable this pilot. Updating Brakebear
restarts its existing shaping service and can transiently reapply the same rules;
schedule the restart accordingly even though the configured limits do not change.

## End-to-end acceptance

1. Inspect running image IDs/digests and commands on both hosts. Verify the BN has
   exactly one `pq,cl,bandwidth` selector; VC settings and observer flags remain.
2. Verify local loopback14317 reaches the upgraded sentry and private9106 exposes
   Brakebear health. Confirm no new public port binding.
3. Query client traffic context/windows and infrastructure context/samples for
   both hosts. Resolve contexts and verify `beacon`/`execution`, the actual host
   uplink, namespace relationships, source limits and clock identities.
4. Verify `pq-devnet-1` genesis identity and Chrony mapping. Missing provider facts,
   queue fields or unsupported classifiers remain explicitly missing, not zero.
5. Reconcile aggregate traffic with legacy PQ buckets at matching boundaries,
   selecting one canonical source rather than summing compatibility mirrors.
6. Check generated/dropped/rejected/export-failure counters in clients, Brakebear
   and every Xatu downstream stage. Receiver acceptance alone is not durability.
7. Measure enabled/disabled CPU, memory and actual export volume. Use real read
   intervals, missing buckets and counter resets; do not assume every poll is100ms.
8. Only after this baseline passes, separately authorize a controlled restriction
   on one pilot host and inspect queue growth against arrival/readiness timing.
   This PR does not change the limits or perform that experiment.

For rollback, disable the pilot in the same persisted inventory and apply the same
selected-host roles. That removes the additional BN selector, Brakebear observer,
loopback OTLP mapping and health scrape, and returns image references to normal
inventory defaults. Receiver/storage support can stay deployed. Retain rollout
activation times for analysis; inspect shaping rules after any Brakebear restart.

## Offline checks

With the repository's Ansible dependencies installed:

```sh
python scripts/tests/test-bandwidth-pilot.py
```

This renders actual inventory templates with synthetic credentials, verifies the
22-node selection, checks selected/nonselected on/off behavior, existing shaping,
VC/observer preservation, private endpoints and genesis identity. It neither
connects to nodes nor decrypts secrets. The rendered Brakebear YAML also passes the implementation's real
`config.LoadConfig`/`Validate` test (retained as a fixture in Brakebear #37).
The preflight playbook is separately syntax checked and exercised for disabled, incomplete and complete fixture configurations.
Linux connectivity, role application, actual image provenance and runtime storage
coverage still require the deployment acceptance checks above.
