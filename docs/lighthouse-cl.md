# Lighthouse CL measurements on devnet-1

The Lighthouse image at `5a37d8b` contains block/envelope publication, receipt,
processing and readiness hooks. This configuration enables `cl` on the four
Lighthouse beacon nodes. All Lighthouse BNs use `--telemetry-events=pq,cl,bandwidth`
and export OTLP metrics to the local sentry every 1s
(`lighthouse_otel_metric_export_interval`); the bandwidth pilot on lighthouse-geth-1
keeps its 100ms interval. Validator clients retain `pq`. The observer's local
experiments remain enabled separately.

Xatu #1011 supplies the CL tables and #1021 supports wire 0.4. Both must be
deployed before these senders are enabled. No new Xatu migration, Brakebear
configuration or client build is introduced here.

## Publication attribution

By default, Lighthouse calls HTTP API publications `api_submission`. Setting
`eth.cl.producer.ref` changes **all applicable API publications** to `originator`;
it does not authenticate or identify the caller per request.

The local VC normally submits to its paired `http://beacon:5052`, but the same BN
API is exposed through shared devnet access. That alone does not establish that
every submission originates at the local VC. Consequently this PR deliberately
does not set a producer reference on any host. Receipt, processing, readiness and
API-handoff timestamps are still collected.

After verifying exclusive producer routing/access for a validator BN, an operator
can set this in that host's inventory file:

```yaml
lighthouse_cl_producer_ref: "deployment:verified-validator-to-beacon-association"
```

Use a stable reference to the actual deployment association, with no comma or
credential in the value. Confirm all applicable block **and envelope** API
sources, including external builder and fallback paths. Do not enable this merely
because the host has validator keys. Leave shared/relay APIs unasserted. Hosts
without validator duties (including the observer) never receive the attribute
from this configuration, even if the variable is accidentally inherited.

The common resource expression is shared by every Lighthouse BN so the metrics
exporter cannot silently discard a verified association. VC resources are unchanged.

## Rollout and checks

Deploy the configuration to a Lighthouse validator BN and observer first. Confirm
exactly one `--telemetry-events` argument, the OTLP endpoints and metric
interval, then inspect the CL events. Expand after collection is healthy.

Start with this bounded population query in the devnet's raw ClickHouse database:

```sql
SELECT node_id, schema_version, count() AS events, max(event_date_time) AS latest
FROM `pq-devnet-1`.otel_cl_object_received
WHERE meta_network_name = 'pq-devnet-1'
  AND event_date_time > now() - INTERVAL 15 MINUTE
GROUP BY node_id, schema_version;
```

Resolve contexts by `(process_id, context_id)` across process startup, and join
receipts to processing and native stage records using their explicit process-local
references. Deduplicate `(process_id, event_seq)`. Allow a completion buffer after
the observation window. Require actual originating publications before claiming
publisher-to-receiver coverage; `api_submission` is not originator evidence.

Check both Teku-to-Lighthouse and, after verified producer attribution,
Lighthouse-to-Teku block/envelope delivery. An envelope may initially be deferred
and later report readiness. Count uninstrumented nodes as unknown, not missing
delivery. Check sender, sentry and downstream loss counters before interpreting
gaps. A quiet proposer window is not proof of a broken emitter.

Compare combined readiness first: Teku's DA work can run alongside EL, while
Lighthouse's measured DA resolver is post-EL. These are not identical isolated DA
timers. Use monotonic clocks within a process and account for source clock
uncertainty across nodes.
