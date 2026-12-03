<#
.SYNOPSIS
    Builds installer\Output\HolePuncher-Setup-<version>.exe with Inno Setup (free).

.DESCRIPTION
    1. Builds the vendor folder if it does not exist (Build-Vendor.ps1).
    2. Runs the dependency self-check against it.
    3. Compiles HolePuncher.iss with ISCC.exe.

    Requires Inno Setup 6:  winget install JRSoftware.InnoSetup
.PARAMETER RebuildVendor
    Rebuild the vendor folder even if it exists.
#>
[CmdletBinding()]
param([switch]$RebuildVendor)

$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path $PSScriptRoot -Parent
$Vendor = Join-Path $RepoRoot 'vendor'

$iscc = @(
    (Get-Command ISCC.exe -ErrorAction SilentlyContinue).Source
    "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe"
    "$env:ProgramFiles\Inno Setup 6\ISCC.exe"
    "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe"
) | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
if (-not $iscc) { throw 'Inno Setup 6 (ISCC.exe) was not found. Install it with: winget install JRSoftware.InnoSetup' }

if ($RebuildVendor -or -not (Test-Path (Join-Path $Vendor 'vendor-manifest.json'))) {
    & (Join-Path $PSScriptRoot 'Build-Vendor.ps1') -VendorPath $Vendor
}
& (Join-Path $PSScriptRoot 'Test-Dependencies.ps1')
if ($LASTEXITCODE) { throw 'Dependency self-check failed; not building the installer.' }

$version = (Import-PowerShellDataFile (Join-Path $RepoRoot 'PowerShell\HolePuncher\HolePuncher.psd1')).ModuleVersion
Push-Location $PSScriptRoot
try { & $iscc "/DAppVersion=$version" 'HolePuncher.iss'; if ($LASTEXITCODE) { throw "ISCC failed ($LASTEXITCODE)" } }
finally { Pop-Location }
Get-ChildItem (Join-Path $PSScriptRoot 'Output') -Filter *.exe | Select-Object Name, @{n = 'MB'; e = { [math]::Round($_.Length / 1MB, 1) } }
