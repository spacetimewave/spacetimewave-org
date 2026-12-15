$repositoryPath = Split-Path $PSScriptRoot -Parent
$infrastructurePath = Join-Path $repositoryPath 'infrastructure'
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
