param(
  [Parameter(Mandatory = $true)]
  [string]$CompartmentId,
  [switch]$IncludeSubcompartments,
  [string]$Profile,
  [string]$Region,
  [string]$OutputDir = "$PSScriptRoot\..\out"
)

$ErrorActionPreference = "Stop"

$root = (Resolve-Path "$PSScriptRoot\..").Path
$collector = Join-Path $root "scripts\collect_oci_resources.py"
$policyDir = Join-Path $root "policies"
$policyData = Join-Path $root "data\tag_config.rego"
$resolvedOutputDir = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDir)

New-Item -ItemType Directory -Force -Path $resolvedOutputDir | Out-Null

$inventoryPath = Join-Path $resolvedOutputDir "oci-resources.json"
$findingsJsonPath = Join-Path $resolvedOutputDir "tag-findings.json"
$findingsCsvPath = Join-Path $resolvedOutputDir "tag-findings.csv"

$collectorArgs = @("--output", $inventoryPath)
if ($CompartmentId) { $collectorArgs += @("--compartment-id", $CompartmentId) }
if ($IncludeSubcompartments) { $collectorArgs += "--include-subcompartments" }
if ($Profile) { $collectorArgs += @("--profile", $Profile) }
if ($Region) { $collectorArgs += @("--region", $Region) }

python $collector @collectorArgs

$opaJson = opa eval --format json --data $policyDir --data $policyData --input $inventoryPath "data.oci.resource_tag_compliance.findings"
$result = $opaJson | ConvertFrom-Json
$findings = @($result.result[0].expressions[0].value)

$findings | ConvertTo-Json -Depth 20 | Set-Content -Encoding utf8 $findingsJsonPath
$findings |
  Select-Object type, name, lifecycle_state, code, message, compartment_id, region, id |
  Export-Csv -NoTypeInformation -Encoding utf8 $findingsCsvPath

if ($findings.Count -gt 0) {
  Write-Host "Found $($findings.Count) OCI tag compliance finding(s)." -ForegroundColor Red
  Write-Host "CSV: $findingsCsvPath"
  Write-Host "JSON: $findingsJsonPath"
  exit 1
}

Write-Host "All inventoried OCI resources are tag compliant." -ForegroundColor Green
Write-Host "Inventory: $inventoryPath"
