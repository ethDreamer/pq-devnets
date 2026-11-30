# Clock tracking for pq-devnet-1

The `chrony_exporter` role observes the host Chrony daemon already installed by
bootstrap. It does not change time sources, NTP polling or clock discipline.
The exporter is enabled on the 22 geth full nodes (including both observers) and
bootnode. Other inventories remain opt-in.

## Rollout

1. Merge the reusable `ethpandaops.general.chrony_exporter` role upstream first.
2. Refresh the installed `ethpandaops.general` collection from the existing
   upstream `master` requirement (`ansible-galaxy collection install -r
   requirements.yaml --force` from `ansible/`). Do not deploy with an older
   cached collection: it will not know the new role.
3. Confirm Docker's existing host bridge is `172.17.0.1`, reachable from the
   Prometheus container, and `chronyc -h 127.0.0.1 tracking` works on a canary.
   A host with `cmdport 0` needs separate operator review; this change does not
   open Chrony's monitoring port or grant new access.
4. Apply `--tags chrony_exporter,prometheus` to one canary, then the remaining
   full nodes and bootnode using the normal deployment procedure. This starts
   only the exporter and reloads/restarts Prometheus through its existing role;
   no beacon, validator or Chrony restart is needed.
5. Check both Prometheus `up{job="chrony"}` and `chrony_up`, leap status, and
   source/reference freshness in the remote metrics store.

HTTP metrics bind only to `172.17.0.1:9123`, the same private host bridge used by
the existing node-exporter job. Host networking lets the exporter query Chrony
at `127.0.0.1:323`. No public port, privileged socket mount, or clock-setting
capability is added. Do not add port 9123/UDP 323 to a public firewall allowlist.
If the private bridge changes, update `chrony_exporter_listen_address`; both the
exporter and the scrape target use that variable.

The dedicated `chrony` job scrapes every 10 seconds with a 5-second timeout.
Existing jobs remain at their original intervals (global 30 seconds). Existing
node `instance` labels are preserved, including the bootnode's convention;
`network`, `testnet`, client and IP metadata come from the existing external
labels. Join clock observations to node data using these labels and time.

## Interpretation

See the collection role's README for the pinned exporter's metric mapping.
`chrony_tracking_system_time_seconds` is the **current correction**, positive
when the host clock is slow (reference minus local). Negate it for a
local-minus-reference convention. It is not the last-offset metric and is not
`node_timex_offset_seconds`.

`chrony_up == 1` means the queries succeeded, not that the clock is synchronized.
Check the one-hot `chrony_tracking_leap_status` and reference timestamp/source
status. Preserve the raw gauges; do not silently correct historical event
timestamps or claim an absolute clock-accuracy guarantee from these values.

## Validation performed before deployment

- Effective Ansible inventory and Prometheus templates rendered for all 23 hosts
  with synthetic secret/client defaults: exactly one new private 10-second job,
  matching existing node instance labels; every previous job/setting unchanged.
- Prometheus `promtool check config` passed for all 23 rendered configurations.
- Collection-pinned Ansible 13.4.0/ansible-lint 26.2.0 passed role syntax/lint;
  devnet-pinned ansible-lint 24.6.0 passed the changed inventory files.
- Pinned exporter exercised against isolated Chrony 4.6.1 with clock control
  disabled (`-x`, no `CAP_SYS_TIME`) and an offline test source. Tracking,
  sources and sourcestats were exported successfully, including unsynchronized
  status; no real clock was adjusted.
- Exporter ran non-root with a read-only rootfs and all capabilities dropped.
  A separate container could scrape the private listener, while Chrony's UDP
  endpoint remained loopback-only. Administrative UDP commands were rejected.

This does not verify live hosts' Chrony config or firewall routing. Canary checks
above are still required. No live deployment was performed for this change.
