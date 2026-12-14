$modulesPath = Join-Path (Split-Path $PSScriptRoot -Parent) 'modules'

Get-ChildItem -Path $modulesPath -Directory | ForEach-Object {
    tofu -chdir="$($_.FullName)" init -backend=false
}