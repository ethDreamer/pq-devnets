#!/usr/bin/env python3
"""Offline inventory/template regression checks; no SSH, Docker, or secret decryption.

Run with the repository's Ansible dependencies installed:
  python scripts/tests/test-bandwidth-pilot.py
"""
import json
import os
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
TMP = tempfile.TemporaryDirectory(prefix="pq-bandwidth-render-")
config = Path(TMP.name) / "ansible.cfg"
config.write_text("[defaults]\nvars_plugins_enabled=host_group_vars\nstrategy=linear\n")
os.environ["ANSIBLE_CONFIG"] = str(config)
os.environ["ANSIBLE_LOCAL_TEMP"] = str(Path(TMP.name) / "local")

import yaml  # noqa: E402
from ansible.inventory.manager import InventoryManager  # noqa: E402
from ansible.parsing.dataloader import DataLoader  # noqa: E402
from ansible.template import Templar  # noqa: E402
from ansible.vars.manager import VariableManager  # noqa: E402

loader = DataLoader()
inventory = InventoryManager(loader=loader, sources=[str(ROOT / "ansible/inventories/devnet-1/inventory.ini")])
manager = VariableManager(loader=loader, inventory=inventory)
PILOT = {"lighthouse-geth-1", "lighthouse-geth-observe-1"}
FIXTURE_PINS = {
    "pq_bandwidth_pilot_receiver_ready": True,
    "pq_bandwidth_pilot_brakebear_image": "fixture/brakebear@sha256:" + "2" * 64,
    "pq_bandwidth_pilot_xatu_image": "fixture/xatu@sha256:" + "3" * 64,
    "pq_bandwidth_pilot_brakebear_revision": "4" * 40,
    "pq_bandwidth_pilot_deployment_ref": "fixture-only-not-a-deployment",
}


def render(hostname, enabled):
    values = manager.get_vars(host=inventory.get_host(hostname))
    values.update(FIXTURE_PINS)
    values.update({
        "pq_bandwidth_pilot_enabled": enabled,
        "brakebear_container_name": "brakebear",
        "xatu_sentry_config_beacon_uri": "http://beacon:5052",
        "xatu_sentry_config_server_tls_enabled": True,
        "ansible_default_ipv4": {"interface": "ens3"},
        "ethereum_cl_bootnodes": ["enr:fixture"],
        "secret_prometheus_remote_write": {"password": "fixture-only"},
        "secret_xatu_sentry": {"user": "fixture", "password": "fixture-only"},
    })
    values["vars"] = dict(values)
    templar = Templar(loader=loader, variables=values)
    keys = ["pq_bandwidth_pilot_active", "brakebear_config", "brakebear_container_env",
            "brakebear_container_image", "xatu_sentry_container_image", "xatu_sentry_container_ports",
            "prometheus_config"]
    if hostname.startswith("lighthouse-"):
        keys += ["lighthouse_container_image", "lighthouse_container_command_extra_args",
                 "lighthouse_validator_container_command_extra_args", "lighthouse_container_env",
                 "lighthouse_validator_container_env", "xatu_sentry_config"]
    # Some VC args reference existing cache-path lookups irrelevant to this test.
    values.update({"pq_vrf_state_path": "fixture-vrf", "pq_xmss_cache_path": "fixture-xmss"})
    templar.available_variables = values
    result = {key: templar.template(values[key]) for key in keys}
    for key in ["brakebear_config", "prometheus_config", "xatu_sentry_config"]:
        if key in result:
            result[key] = yaml.safe_load(result[key])
    return result


count = 0
for host in inventory.groups["ethereum_node"].get_hosts():
    # Actual inventory cohort resolution, including all non-Lighthouse nodes.
    values = manager.get_vars(host=host)
    values["pq_bandwidth_pilot_enabled"] = True
    templar = Templar(loader=loader, variables=values)
    assert templar.template(values["pq_bandwidth_pilot_active"]) == (host.name in PILOT)
    count += 1

for host in ["lighthouse-geth-1", "lighthouse-geth-observe-1", "lighthouse-geth-2", "prysm-geth-1"]:
    off, on = render(host, False), render(host, True)
    assert "observation" not in off["brakebear_config"]
    assert off["brakebear_container_env"] == {}
    assert off["xatu_sentry_container_ports"] == []
    assert off["brakebear_container_image"] == "ghcr.io/ethpandaops/brakebear:latest"
    assert not any(job["job_name"] == "brakebear_observation" for job in off["prometheus_config"]["scrape_configs"])
    if host not in PILOT:
        assert off == on, host
        continue
    assert on["brakebear_config"]["docker_containers"] == off["brakebear_config"]["docker_containers"]
    obs = on["brakebear_config"]["observation"]
    assert obs["collect_only"] is False and obs["enabled"] is True
    assert obs["host_id"] == "pq-devnet-1-" + host
    assert obs["host_interfaces"] == ["ens3"]  # No hardcoded external eth0.
    assert obs["host_namespace"] == "/proc/1/ns/net"
    assert [(s["role"], s["container_name"], s["node_id"]) for s in obs["services"]] == [
        ("beacon", "beacon", host), ("execution", "execution", host)]
    assert obs["instance_id"] == obs["instance_type"] == ""
    assert "provider_caps" not in obs
    assert on["xatu_sentry_container_ports"] == ["127.0.0.1:14317:4317"]
    assert on["brakebear_container_env"]["OTEL_EXPORTER_OTLP_LOGS_ENDPOINT"] == "http://127.0.0.1:14317"
    assert on["brakebear_container_env"]["OTEL_EXPORTER_OTLP_LOGS_PROTOCOL"] == "grpc"
    args = on["lighthouse_container_command_extra_args"]
    assert args == off["lighthouse_container_command_extra_args"]
    assert on["lighthouse_container_image"] == off["lighthouse_container_image"]
    assert len([arg for arg in args if arg.startswith("--telemetry-events=")]) == 1
    expected = "pq,bandwidth" if host == "lighthouse-geth-1" else "pq"
    assert "--telemetry-events=" + expected in args
    if host == "lighthouse-geth-1":
        assert on["lighthouse_container_env"]["OTEL_METRIC_EXPORT_INTERVAL"] == "100"
        assert on["lighthouse_container_env"]["OTEL_EXPORTER_OTLP_METRICS_ENDPOINT"] == "http://xatu-sentry:4317"
    assert on["lighthouse_validator_container_command_extra_args"] == off["lighthouse_validator_container_command_extra_args"]
    assert "--telemetry-events=pq" in on["lighthouse_validator_container_command_extra_args"]
    assert on["lighthouse_container_env"] == off["lighthouse_container_env"]
    assert on["lighthouse_validator_container_env"] == off["lighthouse_validator_container_env"]
    assert on["xatu_sentry_config"] == off["xatu_sentry_config"]
    assert on["xatu_sentry_config"]["otlp"]["enabled"] is True
    assert "filter" not in on["xatu_sentry_config"]["outputs"][0]
    jobs = on["prometheus_config"]["scrape_configs"]
    new = [job for job in jobs if job["job_name"] == "brakebear_observation"]
    assert len(new) == 1 and new[0]["static_configs"][0]["targets"] == ["172.17.0.1:9106"]
    assert [job for job in jobs if job not in new] == off["prometheus_config"]["scrape_configs"]
    assert on["prometheus_config"]["global"]["scrape_interval"] == "30s"
    if "observe" in host:
        assert "--pq-measurement" in args and "--pq-timing-output=/pq-timing" in args
        assert not any(job["job_name"] == "validator_client" for job in jobs)
    else:
        assert any(job["job_name"] == "validator_client" for job in jobs)

# Existing genesis pin, not a fabricated chain identity.
with (ROOT / "network-configs/devnet-1/parsed/parsedConsensusGenesis.json").open() as stream:
    genesis = json.load(stream)["genesis_validators_root"]
assert render("lighthouse-geth-1", True)["brakebear_config"]["observation"]["genesis_validators_root"] == genesis
print(f"PASS: {count}-host cohort, four-host on/off rendering, preserved shaping/VC/observer flags, private endpoints and genesis identity")
TMP.cleanup()
