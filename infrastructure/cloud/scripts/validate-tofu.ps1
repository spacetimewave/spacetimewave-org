# Validate the OpenTofu root configuration and every module, stopping
# at the first validation failure and returning its exit code.
# Usage: Run `npm run tofu:validate` from the repository root, or execute this
# file with PowerShell. Initialize first with `npm run tofu:init`; requires
# OpenTofu (`tofu`) on PATH.

$repositoryPath = Split-Path $PSScriptRoot -Parent
$infrastructurePath = Join-Path $repositoryPath 'infrastructure/cloud'
$modulesPath = Join-Path $infrastructurePath 'modules'

if (-not (Test-Path (Join-Path $infrastructurePath '*.tf'))) {
    throw "No OpenTofu configuration files found in $infrastructurePath"
}
if (-not (Test-Path $modulesPath -PathType Container)) {
    throw "Modules directory not found: $modulesPath"
}

$targets = @($infrastructurePath) + @(
    Get-ChildItem -Path $modulesPath -Directory |
        Sort-Object Name |
        Select-Object -ExpandProperty FullName
)

foreach ($target in $targets) {
    Write-Host "Validating: $target"
    & tofu -chdir="$target" validate
    if ($LASTEXITCODE -ne 0) {
        exit $LASTEXITCODE
    }
}
