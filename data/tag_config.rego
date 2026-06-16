package oci.tag_config

import rego.v1

required_defined_tags := [
	"Operations.Owner",
	"Operations.CostCenter",
	"Operations.Environment",
	"Operations.Application",
]

allowed_values := {
	"Operations.Environment": [
		"dev",
		"test",
		"stage",
		"prod",
	],
}

allow_freeform_tags := false

ignored_lifecycle_states := [
	"DELETED",
	"DELETING",
	"TERMINATED",
	"TERMINATING",
]
