# OCI Tag Compliance Scanner

This project checks live Oracle Cloud Infrastructure resources and reports which resources are not compliant with the required tag standard.

It uses:

- OCI CLI to inventory resources
- OPA/Rego to evaluate tag compliance
- CSV and JSON output for review or evidence

## Required Tags

The default required defined tags are configured in `data/tag_config.rego`:

- `Operations.Owner`
- `Operations.CostCenter`
- `Operations.Environment`
- `Operations.Application`

Allowed `Operations.Environment` values:

- `dev`
- `test`
- `stage`
- `prod`

Freeform tags are denied by default.

## Quick Start

Run against a compartment:

```powershell
.\scripts\check-oci-tags.ps1 -CompartmentId ocid1.compartment.oc1..example
```

Run against a specific compartment and its children:

```powershell
.\scripts\check-oci-tags.ps1 -CompartmentId ocid1.compartment.oc1..example -IncludeSubcompartments
```

Use a non-default OCI profile:

```powershell
.\scripts\check-oci-tags.ps1 -CompartmentId ocid1.compartment.oc1..example -Profile CUSTOMER
```

Outputs are written to `out` by default:

- `oci-resources.json`: normalized resource inventory
- `tag-findings.json`: OPA findings
- `tag-findings.csv`: readable non-compliance report

## What Gets Checked

The scanner currently inventories common taggable resources:

- Compute instances
- Block volumes
- VCNs, subnets, NSGs, route tables, security lists, gateways, DRGs
- Load balancers
- Object Storage buckets
- API gateways
- Functions applications
- Streaming streams
- Notifications topics
- KMS vaults

Each resource is normalized to this shape before OPA runs:

```json
{
  "id": "ocid1...",
  "name": "resource-name",
  "type": "compute.instance",
  "compartment_id": "ocid1.compartment...",
  "lifecycle_state": "RUNNING",
  "defined_tags": {},
  "freeform_tags": {}
}
```

## Run Policy Tests

```powershell
.\scripts\test-policy.ps1
```

## Customize

Edit `data/tag_config.rego` to change:

- required defined tags
- allowed values
- freeform tag behavior
- ignored lifecycle states

Edit `scripts\collect_oci_resources.py` to add more OCI resource inventory commands.
