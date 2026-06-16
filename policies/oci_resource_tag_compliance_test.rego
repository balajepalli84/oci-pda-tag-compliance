package oci.resource_tag_compliance

import rego.v1

valid_resource := {
	"id": "ocid1.instance.oc1..good",
	"name": "good-instance",
	"type": "compute.instance",
	"compartment_id": "ocid1.compartment.oc1..demo",
	"lifecycle_state": "RUNNING",
	"defined_tags": {
		"Operations": {
			"Owner": "platform-team",
			"CostCenter": "CC-1001",
			"Environment": "dev",
			"Application": "payments",
		},
	},
	"freeform_tags": {},
}

inventory_with(resource) := {"resources": [resource]}

test_allows_compliant_resource if {
	result := findings with input as inventory_with(valid_resource)
	count(result) == 0
}

test_denies_missing_defined_tag if {
	resource := {
		"id": "ocid1.instance.oc1..missing",
		"name": "missing-app",
		"type": "compute.instance",
		"compartment_id": "ocid1.compartment.oc1..demo",
		"lifecycle_state": "RUNNING",
		"defined_tags": {
			"Operations": {
				"Owner": "platform-team",
				"CostCenter": "CC-1001",
				"Environment": "dev",
			},
		},
		"freeform_tags": {},
	}
	some finding in findings with input as inventory_with(resource)
	finding.code == "missing_defined_tag"
	finding.message == "Missing required defined tag \"Operations.Application\""
}

test_denies_invalid_environment if {
	resource := {
		"id": "ocid1.instance.oc1..badenv",
		"name": "bad-env",
		"type": "compute.instance",
		"compartment_id": "ocid1.compartment.oc1..demo",
		"lifecycle_state": "RUNNING",
		"defined_tags": {
			"Operations": {
				"Owner": "platform-team",
				"CostCenter": "CC-1001",
				"Environment": "production",
				"Application": "payments",
			},
		},
		"freeform_tags": {},
	}
	some finding in findings with input as inventory_with(resource)
	finding.code == "invalid_tag_value"
	finding.message == "Invalid Operations.Environment value \"production\""
}

test_denies_freeform_tags if {
	resource := object.union(valid_resource, {"freeform_tags": {"owner": "platform-team"}})
	some finding in findings with input as inventory_with(resource)
	finding.code == "freeform_tags_present"
}

test_allows_flat_defined_tag_shape if {
	resource := {
		"id": "ocid1.instance.oc1..flat",
		"name": "flat",
		"type": "compute.instance",
		"compartment_id": "ocid1.compartment.oc1..demo",
		"lifecycle_state": "RUNNING",
		"defined_tags": {
			"Operations.Owner": "platform-team",
			"Operations.CostCenter": "CC-1001",
			"Operations.Environment": "prod",
			"Operations.Application": "payments",
		},
		"freeform_tags": {},
	}
	result := findings with input as inventory_with(resource)
	count(result) == 0
}

test_ignores_terminated_resource if {
	resource := object.union(valid_resource, {
		"lifecycle_state": "TERMINATED",
		"defined_tags": {},
	})
	result := findings with input as inventory_with(resource)
	count(result) == 0
}
