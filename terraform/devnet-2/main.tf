////////////////////////////////////////////////////////////////////////////////////////
//                            TERRAFORM PROVIDERS & BACKEND
////////////////////////////////////////////////////////////////////////////////////////
terraform {
  required_providers {
    digitalocean = {
      source  = "digitalocean/digitalocean"
      version = "~> 2.28"
    }
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 3.0"
    }
    hcloud = {
      source  = "hetznercloud/hcloud"
      version = "~> 1.42.1"
    }
  }
}

terraform {
  # The merge-testnets bucket is shared by every devnet repo: keep the key
  # <name>-devnet-N. Backend blocks cannot read variables, so rename it by hand.
  backend "s3" {
    skip_credentials_validation = true
    skip_metadata_api_check     = true
    endpoints                   = { s3 = "https://fra1.digitaloceanspaces.com" }
    skip_requesting_account_id  = true
    skip_s3_checksum            = true
    region                      = "us-east-1"
    bucket                      = "merge-testnets"
    key                         = "infrastructure/pq-devnet-2/terraform.tfstate"
  }
}

provider "digitalocean" {
  http_retry_max = 20
}

provider "cloudflare" {
  api_token = var.cloudflare_api_token
}

provider "hcloud" {
  token = coalesce(var.pq_hcloud_token, join("", [for i in range(64) : "0"]))
}

////////////////////////////////////////////////////////////////////////////////////////
//                                        VARIABLES
////////////////////////////////////////////////////////////////////////////////////////
variable "cloudflare_api_token" {
  type        = string
  sensitive   = true
  description = "Cloudflare API Token"
}

variable "pq_hcloud_token" {
  type        = string
  sensitive   = true
  default     = ""
  description = "Hetzner Cloud API Token (optional if not using Hetzner)"
}


variable "base_cidr_blocks" {
  description = "VPC range per network directory. DigitalOcean refuses overlapping VPCs and reserves some ranges per region (10.47.0.0/16 in BLR1), see https://docs.digitalocean.com/products/networking/vpc/concepts/plan-your-network/"
  default = {
    "devnet-2"        = "10.51.0.0/16"
    "devnet-2-waggle" = "10.52.0.0/16"
    "devnet-2-wap"    = "10.53.0.0/16"
  }
}

////////////////////////////////////////////////////////////////////////////////////////
//                                        LOCALS
////////////////////////////////////////////////////////////////////////////////////////
locals {
  ethereum_network = "pq-${local.devnet_dir}"
  devnet_dir       = basename(abspath(path.module))
  base_cidr_block  = var.base_cidr_blocks[local.devnet_dir]

  # Normalize node entries with defaults and calculate starting index for continuous numbering
  nodes_normalized = [
    for idx, node in var.nodes : {
      name            = node.name
      count           = node.count
      cloud           = node.cloud
      validator_start = try(node.validator_start, 0)
      validator_end   = try(node.validator_end, 0)
      builder_start   = try(node.builder_start, null)
      bandwidth_tier  = try(node.bandwidth_tier, null)
      telemetry_extra = try(node.telemetry.extra_events, [])
      telemetry_interval = try(node.telemetry.resolution, null) == null ? null : (
        endswith(node.telemetry.resolution, "ms") ? tonumber(trimsuffix(node.telemetry.resolution, "ms")) : tonumber(trimsuffix(node.telemetry.resolution, "s")) * 1000
      )
      size         = try(node.size, null)
      region       = try(node.region, null)
      location     = try(node.location, try(node.region, null))
      supernode    = try(node.supernode, null)
      ipv6         = try(node.ipv6, true)
      ipv4_enabled = try(node.ipv4_enabled, true)
      ipv6_enabled = try(node.ipv6_enabled, true)
      # Calculate starting index: sum of counts from all previous entries with same name
      start_index = sum(concat([for i, n in var.nodes : n.count if i < idx && n.name == node.name], [0]))
    }
  ]

  # Filter by cloud provider (only nodes with count > 0)
  digitalocean_nodes = [for n in local.nodes_normalized : n if n.cloud == "digitalocean" && n.count > 0]
  hetzner_nodes      = [for n in local.nodes_normalized : n if n.cloud == "hetzner" && n.count > 0]
}
