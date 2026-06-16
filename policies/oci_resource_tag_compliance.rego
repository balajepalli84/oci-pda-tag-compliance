package oci.resource_tag_compliance

import rego.v1

findings contains finding if {
	resource := input.resources[_]
	should_evaluate(resource)
	required := data.oci.tag_config.required_defined_tags[_]
	not has_defined_tag(resource.defined_tags, required)
	finding := finding_for(resource, "missing_defined_tag", sprintf("Missing required defined tag %q", [required]))
}

findings contains finding if {
	resource := input.resources[_]
	should_evaluate(resource)
	tag_path := object.keys(data.oci.tag_config.allowed_values)[_]
	value := defined_tag_value(resource.defined_tags, tag_path)
	value != ""
	allowed := {v | v := data.oci.tag_config.allowed_values[tag_path][_]}
	not allowed[value]
	finding := finding_for(resource, "invalid_tag_value", sprintf("Invalid %s value %q", [tag_path, value]))
}

findings contains finding if {
	resource := input.resources[_]
	should_evaluate(resource)
	not data.oci.tag_config.allow_freeform_tags
	count(object.keys(resource.freeform_tags)) > 0
	finding := finding_for(resource, "freeform_tags_present", "Freeform tags are present; use governed defined tags")
}

should_evaluate(resource) if {
	not ignored_lifecycle_state(resource.lifecycle_state)
}

ignored_lifecycle_state(state) if {
	data.oci.tag_config.ignored_lifecycle_states[_] == state
}

finding_for(resource, code, message) := {
	"id": object.get(resource, "id", ""),
	"name": object.get(resource, "name", ""),
	"type": object.get(resource, "type", ""),
	"compartment_id": object.get(resource, "compartment_id", ""),
	"lifecycle_state": object.get(resource, "lifecycle_state", ""),
	"region": object.get(resource, "region", ""),
	"code": code,
	"message": message,
}

has_defined_tag(tags, tag_path) if {
	defined_tag_value(tags, tag_path) != ""
}

defined_tag_value(tags, tag_path) := value if {
	value := object.get(tags, tag_path, "")
	value != ""
}

defined_tag_value(tags, tag_path) := value if {
	object.get(tags, tag_path, "") == ""
	parts := split(tag_path, ".")
	namespace := parts[0]
	key := parts[1]
	value := object.get(object.get(tags, namespace, {}), key, "")
}
