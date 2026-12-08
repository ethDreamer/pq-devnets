########################################################################################
#                                    NODE DEFINITIONS
#
# Define your fleet as a list of node entries. Each entry supports:
#
#   Required:
#     - name            : Node type (e.g., "lighthouse-geth-super", "bootnode")
#     - count           : Number of instances
#     - cloud           : "digitalocean" or "hetzner"
#
#   Optional:
#     - validator_start : First validator index (default: 0)
#     - validator_end   : Last validator index (default: 0)
#     - size            : Instance size override (provider-specific)
#     - region          : Region override (digitalocean) or location (hetzner)
#     - supernode       : Force supernode=true/false (auto-detected from name)
#     - builder_start   : First builder index (buildoor nodes only). Exposes a
#                         builder_index=N server tag and inventory var per instance.
#     - bandwidth_tier  : Shaping tier, "small", "large" or "supernode" (default: from
#                         the instance's validator count; supernode without validators)
#     - telemetry       : Telemetry for every instance of the entry:
#                           resolution   : How often Brakebear and the client export
#                                          metrics, e.g. "100ms" (default: "1s")
#                           extra_events : Event families added to the beacon node's
#                                          --telemetry-events, e.g. ["bandwidth"]
#                         Split an entry to give only some of its instances other
#                         settings; instance numbers continue across entries with the
#                         same name.
#
# Examples:
#   { name = "bootnode", count = 1, cloud = "digitalocean" }
#   { name = "lighthouse-geth-super", count = 2, cloud = "hetzner", validator_start = 0, validator_end = 200 }
#   { name = "mev-relay", count = 1, cloud = "hetzner", size = "ccx53" }
#   { name = "lighthouse-geth", count = 2, cloud = "digitalocean", telemetry = { resolution = "100ms", extra_events = ["bandwidth"] } }
#
########################################################################################

variable "nodes" {
  description = "List of node definitions for the devnet"
  default = [
    { name = "bootnode", count = 1, cloud = "digitalocean" },
    { name = "lighthouse-geth", count = 2, cloud = "digitalocean", validator_start = 0, validator_end = 1000, telemetry = { resolution = "100ms", extra_events = ["bandwidth"] } },
    { name = "lighthouse-geth", count = 1, cloud = "digitalocean", validator_start = 1000, validator_end = 1500, telemetry = { extra_events = ["bandwidth"] } },
    { name = "lighthouse-geth", count = 1, cloud = "digitalocean", validator_start = 1500, validator_end = 2000 },
    { name = "lighthouse-geth", count = 1, cloud = "digitalocean", validator_start = 2000, validator_end = 2500, telemetry = { extra_events = ["bandwidth"] } },
    { name = "lighthouse-geth", count = 44, cloud = "digitalocean", validator_start = 2500, validator_end = 24500 },
    { name = "lighthouse-geth", count = 1, cloud = "digitalocean", validator_start = 24500, validator_end = 24916 },
    { name = "prysm-geth", count = 2, cloud = "digitalocean", validator_start = 24916, validator_end = 25916, telemetry = { resolution = "100ms" } },
    { name = "prysm-geth", count = 28, cloud = "digitalocean", validator_start = 25916, validator_end = 39916 },
    { name = "nimbus-geth", count = 2, cloud = "digitalocean", validator_start = 39916, validator_end = 40916, telemetry = { resolution = "100ms" } },
    { name = "nimbus-geth", count = 9, cloud = "digitalocean", validator_start = 40916, validator_end = 45416 },
    { name = "teku-geth", count = 2, cloud = "digitalocean", validator_start = 45416, validator_end = 46416, telemetry = { resolution = "100ms" } },
    { name = "teku-geth", count = 5, cloud = "digitalocean", validator_start = 46416, validator_end = 48916 },
    { name = "lodestar-geth", count = 2, cloud = "digitalocean", validator_start = 48916, validator_end = 49916, telemetry = { resolution = "100ms" } },
    { name = "lodestar-geth", count = 5, cloud = "digitalocean", validator_start = 49916, validator_end = 52416 },
    { name = "grandine-geth", count = 2, cloud = "digitalocean", validator_start = 52416, validator_end = 53416, telemetry = { resolution = "100ms" } },
    { name = "grandine-geth", count = 4, cloud = "digitalocean", validator_start = 53416, validator_end = 55416 },
    { name = "ethlambda-geth", count = 2, cloud = "digitalocean", validator_start = 55416, validator_end = 56416, telemetry = { resolution = "100ms" } },
    { name = "ethlambda-geth", count = 6, cloud = "digitalocean", validator_start = 56416, validator_end = 59416 },
    { name = "silver-geth", count = 2, cloud = "digitalocean", validator_start = 59416, validator_end = 60416, telemetry = { resolution = "100ms" } },
    { name = "silver-geth", count = 6, cloud = "digitalocean", validator_start = 60416, validator_end = 63416 },
    { name = "lighthouse-geth", count = 2, cloud = "digitalocean", validator_start = 63416, validator_end = 63544, size = "s-8vcpu-16gb", telemetry = { resolution = "100ms", extra_events = ["bandwidth"] } },
    { name = "lighthouse-geth", count = 2, cloud = "digitalocean", validator_start = 63544, validator_end = 63672, size = "s-8vcpu-16gb", telemetry = { extra_events = ["bandwidth"] } },
    { name = "lighthouse-geth", count = 3, cloud = "digitalocean", validator_start = 63672, validator_end = 63864, size = "s-8vcpu-16gb" },
    { name = "prysm-geth", count = 2, cloud = "digitalocean", validator_start = 63864, validator_end = 63992, size = "s-8vcpu-16gb", telemetry = { resolution = "100ms" } },
    { name = "prysm-geth", count = 2, cloud = "digitalocean", validator_start = 63992, validator_end = 64120, size = "s-8vcpu-16gb" },
    { name = "nimbus-geth", count = 2, cloud = "digitalocean", validator_start = 64120, validator_end = 64248, size = "s-8vcpu-16gb", telemetry = { resolution = "100ms" } },
    { name = "nimbus-geth", count = 7, cloud = "digitalocean", validator_start = 64248, validator_end = 64696, size = "s-8vcpu-16gb" },
    { name = "teku-geth", count = 2, cloud = "digitalocean", validator_start = 64696, validator_end = 64824, size = "s-8vcpu-16gb", telemetry = { resolution = "100ms" } },
    { name = "lodestar-geth", count = 2, cloud = "digitalocean", validator_start = 64824, validator_end = 64952, size = "s-8vcpu-16gb", telemetry = { resolution = "100ms" } },
    { name = "grandine-geth", count = 2, cloud = "digitalocean", validator_start = 64952, validator_end = 65080, size = "s-8vcpu-16gb", telemetry = { resolution = "100ms" } },
    { name = "ethlambda-geth", count = 2, cloud = "digitalocean", validator_start = 65080, validator_end = 65208, size = "s-8vcpu-16gb", telemetry = { resolution = "100ms" } },
    { name = "silver-geth", count = 2, cloud = "digitalocean", validator_start = 65208, validator_end = 65336, size = "s-8vcpu-16gb", telemetry = { resolution = "100ms" } },
    { name = "lighthouse-geth", count = 2, cloud = "digitalocean", validator_start = 65336, validator_end = 65352, size = "s-4vcpu-8gb", telemetry = { resolution = "100ms", extra_events = ["bandwidth"] } },
    { name = "lighthouse-geth", count = 2, cloud = "digitalocean", validator_start = 65352, validator_end = 65368, size = "s-4vcpu-8gb", telemetry = { extra_events = ["bandwidth"] } },
    { name = "lighthouse-geth", count = 5, cloud = "digitalocean", validator_start = 65368, validator_end = 65408, size = "s-4vcpu-8gb" },
    { name = "prysm-geth", count = 1, cloud = "digitalocean", validator_start = 65408, validator_end = 65416, size = "s-4vcpu-8gb", telemetry = { resolution = "100ms" } },
    { name = "prysm-geth", count = 1, cloud = "digitalocean", validator_start = 65416, validator_end = 65424, size = "s-4vcpu-8gb" },
    { name = "prysm-geth", count = 1, cloud = "digitalocean", validator_start = 65424, validator_end = 65432, size = "s-4vcpu-8gb", telemetry = { resolution = "100ms" } },
    { name = "prysm-geth", count = 3, cloud = "digitalocean", validator_start = 65432, validator_end = 65456, size = "s-4vcpu-8gb" },
    { name = "nimbus-geth", count = 1, cloud = "digitalocean", validator_start = 65456, validator_end = 65464, size = "s-4vcpu-8gb", telemetry = { resolution = "100ms" } },
    { name = "teku-geth", count = 2, cloud = "digitalocean", validator_start = 65464, validator_end = 65480, size = "s-4vcpu-8gb", telemetry = { resolution = "100ms" } },
    { name = "teku-geth", count = 2, cloud = "digitalocean", validator_start = 65480, validator_end = 65496, size = "s-4vcpu-8gb" },
    { name = "lodestar-geth", count = 2, cloud = "digitalocean", validator_start = 65496, validator_end = 65512, size = "s-4vcpu-8gb", telemetry = { resolution = "100ms" } },
    { name = "grandine-geth", count = 1, cloud = "digitalocean", validator_start = 65512, validator_end = 65520, size = "s-4vcpu-8gb", telemetry = { resolution = "100ms" } },
    { name = "ethlambda-geth", count = 1, cloud = "digitalocean", validator_start = 65520, validator_end = 65528, size = "s-4vcpu-8gb", telemetry = { resolution = "100ms" } },
    { name = "silver-geth", count = 1, cloud = "digitalocean", validator_start = 65528, validator_end = 65536, size = "s-4vcpu-8gb", telemetry = { resolution = "100ms" } },
    { name = "lighthouse-geth-observe", count = 1, cloud = "digitalocean", supernode = true, telemetry = { resolution = "100ms", extra_events = ["bandwidth"] } },
    { name = "prysm-geth-observe", count = 1, cloud = "digitalocean", supernode = true },
    { name = "lighthouse-geth-control-large", count = 1, cloud = "digitalocean", size = "s-8vcpu-16gb", bandwidth_tier = "large", telemetry = { resolution = "100ms", extra_events = ["bandwidth"] } },
    { name = "lighthouse-geth-control-small", count = 1, cloud = "digitalocean", size = "s-4vcpu-8gb", bandwidth_tier = "small", telemetry = { resolution = "100ms", extra_events = ["bandwidth"] } },
  ]

  validation {
    condition = alltrue([
      for n in var.nodes :
      try(n.validator_start, 0) >= 0 && try(n.validator_start, 0) <= try(n.validator_end, 0)
    ])
    error_message = "Each node must satisfy 0 <= validator_start <= validator_end. Omit both fields (or set both to 0) for nodes without validators."
  }

  validation {
    condition = alltrue(flatten([
      for i, a in var.nodes : [
        for j, b in var.nodes :
        i >= j ||
        try(a.validator_end, 0) == 0 ||
        try(b.validator_end, 0) == 0 ||
        try(a.validator_end, 0) <= try(b.validator_start, 0) ||
        try(b.validator_end, 0) <= try(a.validator_start, 0)
      ]
    ]))
    error_message = "Validator ranges overlap between nodes. Each [validator_start, validator_end) interval must be disjoint from every other node's interval."
  }

  validation {
    condition = alltrue([
      for n in var.nodes :
      contains(["small", "large", "supernode"], try(n.bandwidth_tier, "supernode")) &&
      can(regex("^[0-9]+(ms|s)$", try(n.telemetry.resolution, "1s"))) &&
      alltrue([for e in try(n.telemetry.extra_events, []) : can(regex("^[a-z0-9-]+$", e))])
    ])
    error_message = "bandwidth_tier must be small, large or supernode; telemetry.resolution a duration such as \"100ms\" or \"1s\"; telemetry.extra_events lowercase event family names."
  }
}
