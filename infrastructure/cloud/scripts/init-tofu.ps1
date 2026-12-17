# Initialize the OpenTofu root configuration and each module without
# configuring a backend, so dependencies are ready for local validation.
# Usage: Run `npm run tofu:init` from the repository root, or execute this file
# with PowerShell. Requires OpenTofu (`tofu`) on PATH.

$repositoryPath = Split-Path $PSScriptRoot -Parent
$infrastructurePath = Join-Path $repositoryPath 'infrastructure/cloud'
$modulesPath = Join-Path $infrastructurePath 'modules'

if (-not (Test-Path (Join-Path $infrastructurePath '*.tf'))) {
    throw "No OpenTofu configuration files found in $infrastructurePath"
}
if (-not (Test-Path $modulesPath -PathType Container)) {
    throw "Modules directory not found: $modulesPath"
}

Write-Host "Initializing infrastructure root: $infrastructurePath"
& tofu -chdir="$infrastructurePath" init -backend=false
if ($LASTEXITCODE -ne 0) {
    exit $LASTEXITCODE
}

Get-ChildItem -Path $modulesPath -Directory | ForEach-Object {
    Write-Host "Initializing module: $($_.Name)"
    & tofu -chdir="$($_.FullName)" init -backend=false
    if ($LASTEXITCODE -ne 0) {
        exit $LASTEXITCODE
    }
}
