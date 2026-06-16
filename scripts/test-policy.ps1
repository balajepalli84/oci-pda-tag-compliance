$ErrorActionPreference = "Stop"

$root = (Resolve-Path "$PSScriptRoot\..").Path
$policyDir = Join-Path $root "policies"
$policyData = Join-Path $root "data\tag_config.rego"

opa test $policyDir $policyData --verbose
