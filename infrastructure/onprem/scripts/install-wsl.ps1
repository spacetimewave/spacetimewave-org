#Requires -RunAsAdministrator
[CmdletBinding()]
param(
    [string]$Distribution = "Ubuntu"
)

$ErrorActionPreference = "Stop"
wsl.exe --install --no-launch -d $Distribution
if ($LASTEXITCODE -ne 0) {
    throw "WSL installation failed with exit code $LASTEXITCODE. Re-run from elevated PowerShell and check Windows feature support."
}
Write-Host "WSL2 and $Distribution installation requested. Reboot if prompted, then launch the distribution and create its Linux user."
