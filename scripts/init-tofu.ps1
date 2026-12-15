$repositoryPath = Split-Path $PSScriptRoot -Parent
$infrastructurePath = Join-Path $repositoryPath 'infrastructure'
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
