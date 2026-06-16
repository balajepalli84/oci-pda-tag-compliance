#!/usr/bin/env python
import argparse
import json
import subprocess
import sys
from pathlib import Path


RESOURCE_COMMANDS = [
    ("compute.instance", ["compute", "instance", "list"]),
    ("block.volume", ["bv", "volume", "list"]),
    ("network.vcn", ["network", "vcn", "list"]),
    ("network.subnet", ["network", "subnet", "list"]),
    ("network.nsg", ["network", "nsg", "list"]),
    ("network.route_table", ["network", "route-table", "list"]),
    ("network.security_list", ["network", "security-list", "list"]),
    ("network.internet_gateway", ["network", "internet-gateway", "list"]),
    ("network.nat_gateway", ["network", "nat-gateway", "list"]),
    ("network.service_gateway", ["network", "service-gateway", "list"]),
    ("network.drg", ["network", "drg", "list"]),
    ("load_balancer.load_balancer", ["lb", "load-balancer", "list"]),
    ("api_gateway.gateway", ["api-gateway", "gateway", "list"]),
    ("functions.application", ["fn", "application", "list"]),
    ("streaming.stream", ["streaming", "admin", "stream", "list"]),
    ("ons.topic", ["ons", "topic", "list"]),
    ("kms.vault", ["kms", "management", "vault", "list"]),
]


def run_oci(base_args, command, allow_failure=False, all_pages=True):
    full_command = ["oci", *base_args, *command]
    if all_pages:
        full_command += ["--all"]
    full_command += ["--output", "json"]
    completed = subprocess.run(
        full_command,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    )
    if completed.returncode != 0:
        if allow_failure:
            print(f"WARN: skipped {' '.join(command)}: {completed.stderr.strip()}", file=sys.stderr)
            return None
        raise RuntimeError(completed.stderr.strip())
    return json.loads(completed.stdout or "{}")


def oci_base_args(args):
    base_args = []
    if args.profile:
        base_args += ["--profile", args.profile]
    if args.region:
        base_args += ["--region", args.region]
    return base_args


def get_compartments(base_args, root_compartment_id, include_subcompartments):
    compartments = [{"id": root_compartment_id, "name": "root"}]
    if not include_subcompartments:
        return compartments

    queue = [root_compartment_id]
    seen = {root_compartment_id}

    while queue:
        parent_id = queue.pop(0)
        data = run_oci(
            base_args,
            [
                "iam",
                "compartment",
                "list",
                "--compartment-id",
                parent_id,
                "--access-level",
                "ACCESSIBLE",
                "--lifecycle-state",
                "ACTIVE",
            ],
            allow_failure=True,
        )
        for item in (data or {}).get("data", []):
            compartment_id = item.get("id")
            if not compartment_id or compartment_id in seen:
                continue
            seen.add(compartment_id)
            queue.append(compartment_id)
            compartments.append({"id": compartment_id, "name": item.get("name", "")})

    return [c for c in compartments if c.get("id")]


def get_namespace(base_args):
    data = run_oci(base_args, ["os", "ns", "get"], allow_failure=True, all_pages=False)
    return (data or {}).get("data")


def list_items(base_args, command, compartment_id, namespace=None):
    cmd = [*command, "--compartment-id", compartment_id]
    if command[:3] == ["os", "bucket", "list"] and namespace:
        cmd += ["--namespace-name", namespace]
    data = run_oci(base_args, cmd, allow_failure=True)
    return (data or {}).get("data", [])


def resource_name(item):
    for key in ("display-name", "name", "bucket-name"):
        if item.get(key):
            return item[key]
    return item.get("id", "")


def lifecycle_state(item):
    return item.get("lifecycle-state") or item.get("state") or ""


def normalize(item, resource_type, compartment_id, region):
    return {
        "id": item.get("id", ""),
        "name": resource_name(item),
        "type": resource_type,
        "compartment_id": item.get("compartment-id") or compartment_id,
        "lifecycle_state": lifecycle_state(item),
        "region": region or "",
        "defined_tags": item.get("defined-tags") or item.get("defined_tags") or {},
        "freeform_tags": item.get("freeform-tags") or item.get("freeform_tags") or {},
    }


def collect(args):
    base_args = oci_base_args(args)
    root_compartment_id = args.compartment_id
    if not root_compartment_id:
        raise RuntimeError("Pass -CompartmentId/--compartment-id for the tenancy root or target compartment.")

    compartments = get_compartments(base_args, root_compartment_id, args.include_subcompartments)
    namespace = get_namespace(base_args)
    resources = []

    commands = [*RESOURCE_COMMANDS]
    if namespace:
        commands.append(("object_storage.bucket", ["os", "bucket", "list"]))

    for compartment in compartments:
        compartment_id = compartment["id"]
        for resource_type, command in commands:
            for item in list_items(base_args, command, compartment_id, namespace):
                resources.append(normalize(item, resource_type, compartment_id, args.region))

    return {
        "metadata": {
            "compartment_id": root_compartment_id,
            "include_subcompartments": args.include_subcompartments,
            "profile": args.profile or "",
            "region": args.region or "",
            "resource_count": len(resources),
        },
        "resources": resources,
    }


def main():
    parser = argparse.ArgumentParser(description="Collect OCI resources and normalize tag fields for OPA evaluation.")
    parser.add_argument("--compartment-id", required=True)
    parser.add_argument("--include-subcompartments", action="store_true")
    parser.add_argument("--profile")
    parser.add_argument("--region")
    parser.add_argument("--output", required=True)
    args = parser.parse_args()

    inventory = collect(args)
    output = Path(args.output)
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(inventory, indent=2), encoding="utf-8")
    print(f"Wrote {len(inventory['resources'])} resources to {output}")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        sys.exit(1)
