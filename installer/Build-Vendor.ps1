<#
.SYNOPSIS
    Builds the "vendor" folder that the installer ships: every external dependency Hole Puncher
    needs, pinned to an exact version and verified, so an admin's PC never has to download or
    install anything.

.DESCRIPTION
    Pins are taken from the repo itself (single source of truth):
      * powershell-yaml  - the maximum version in PowerShell\HolePuncher\RequiredVersions.ps1
      * MSAL (+ closure) - the $MsalDependency manifest in RequiredVersions.ps1 (SHA-256 + Authenticode)
      * OPA              - defaults.OPAVersion in schemas\ScubaConfigDefaults.json (SHA-256 from the publisher)

    Hole Puncher talks to Microsoft 365 through MSAL + REST, so it does not use the Graph /
    ExchangeOnlineManagement / Teams / PnP PowerShell modules; there is nothing else to bundle.

    Output layout (all relative to -VendorPath):
      Modules\powershell-yaml\<ver>\   PowerShell module (loaded via a vendor-only PSModulePath)
      MSAL\<ver>\net462\               signed MSAL assemblies (used via $env:ScubaGearMsalPath)
      Tools\opa_windows_amd64.exe      Open Policy Agent
      vendor-manifest.json             what was bundled, with SHA-256 of every file

    Run from Windows PowerShell 5.1 or PowerShell 7.
.PARAMETER VendorPath
    Output folder. Defaults to <repo>\vendor. Existing contents are replaced.
#>
[CmdletBinding()]
param(
    [string]$VendorPath
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
Add-Type -AssemblyName System.IO.Compression.FileSystem

function Get-WebFile {
    # Download with retries; the PowerShell Gallery and CDNs occasionally return transient 5xx errors.
    param([string]$Uri, [string]$OutFile)
    for ($i = 1; $i -le 5; $i++) {
        try { Invoke-WebRequest -Uri $Uri -OutFile $OutFile -UseBasicParsing; return }
        catch { if ($i -eq 5) { throw }; Write-Host "  retry $i after: $($_.Exception.Message.Split("`n")[0])"; Start-Sleep -Seconds (5 * $i) }
    }
}

$RepoRoot   = Split-Path $PSScriptRoot -Parent
$ModuleRoot = Join-Path $RepoRoot 'PowerShell\HolePuncher'
if (-not $VendorPath) { $VendorPath = Join-Path $RepoRoot 'vendor' }

# --- read pins from the repo -------------------------------------------------------------
$ModuleList = $null; $MsalDependency = $null
. (Join-Path $ModuleRoot 'RequiredVersions.ps1')
$YamlPin = $ModuleList | Where-Object ModuleName -eq 'powershell-yaml'
if (-not $YamlPin) { throw 'powershell-yaml is not listed in RequiredVersions.ps1' }
$YamlVersion = ([version]$YamlPin.MaximumVersion).ToString()
$Defaults = (Get-Content (Join-Path $ModuleRoot 'schemas\ScubaConfigDefaults.json') -Raw | ConvertFrom-Json).defaults
$OpaVersion = $Defaults.OPAVersion
$OpaExe     = $Defaults.OPAExecutable.Windows

Write-Host "Pins: powershell-yaml $YamlVersion | MSAL $($MsalDependency.Version) | OPA $OpaVersion"

if (Test-Path $VendorPath) { Remove-Item $VendorPath -Recurse -Force }
New-Item -ItemType Directory -Path $VendorPath | Out-Null
$VendorPath = (Resolve-Path $VendorPath).Path
$Temp = Join-Path ([IO.Path]::GetTempPath()) "hp-vendor-$([guid]::NewGuid().ToString('N'))"
New-Item -ItemType Directory -Path $Temp | Out-Null

try {
    # --- 1. powershell-yaml: exact version from the PowerShell Gallery package ------------
    Write-Host "[1/3] powershell-yaml $YamlVersion"
    $Nupkg = Join-Path $Temp 'powershell-yaml.zip'
    Get-WebFile -Uri "https://www.powershellgallery.com/api/v2/package/powershell-yaml/$YamlVersion" -OutFile $Nupkg
    $YamlDest = Join-Path $VendorPath "Modules\powershell-yaml\$YamlVersion"
    New-Item -ItemType Directory -Path $YamlDest -Force | Out-Null
    [IO.Compression.ZipFile]::ExtractToDirectory($Nupkg, $YamlDest)
    # drop NuGet packaging metadata that is not part of the module
    foreach ($junk in '_rels','package','[Content_Types].xml','powershell-yaml.nuspec') {
        Remove-Item -LiteralPath (Join-Path $YamlDest $junk) -Recurse -Force -ErrorAction SilentlyContinue
    }
    $Psd1 = Import-PowerShellDataFile (Join-Path $YamlDest 'powershell-yaml.psd1')
    if ([string]$Psd1.ModuleVersion -ne $YamlVersion) { throw "powershell-yaml version mismatch: got $($Psd1.ModuleVersion)" }

    # --- 2. MSAL closure: reuse the repo's own hash + Authenticode verified downloader ----
    Write-Host "[2/3] MSAL $($MsalDependency.Version) (+ dependency closure)"
    Import-Module (Join-Path $ModuleRoot 'Modules\Connection\ConnectHelpers.psm1') -Force
    $MsalDest = Join-Path $VendorPath "MSAL\$($MsalDependency.Version)\net462"
    $null = Install-ScubaMsalDependency -LibraryPath $MsalDest -Force

    # --- 3. OPA: download and verify against the publisher's SHA-256 -----------------------
    Write-Host "[3/3] OPA $OpaVersion"
    $ToolsDest = Join-Path $VendorPath 'Tools'
    New-Item -ItemType Directory -Path $ToolsDest -Force | Out-Null
    $OpaUrl  = "https://openpolicyagent.org/downloads/v$OpaVersion/$OpaExe"
    $OpaFile = Join-Path $ToolsDest $OpaExe
    Get-WebFile -Uri $OpaUrl -OutFile $OpaFile
    $ShaFile = Join-Path $Temp 'opa.sha256'
    Get-WebFile -Uri "$OpaUrl.sha256" -OutFile $ShaFile
    $Expected = ((Get-Content $ShaFile -Raw).Trim() -split '\s+')[0]
    $Actual = (Get-FileHash $OpaFile -Algorithm SHA256).Hash
    if ($Actual -ne $Expected) { throw "OPA SHA-256 mismatch (expected $Expected, got $Actual)" }

    # --- manifest --------------------------------------------------------------------------
    $Files = Get-ChildItem $VendorPath -Recurse -File | ForEach-Object {
        [pscustomobject]@{ Path = $_.FullName.Substring($VendorPath.Length + 1); Sha256 = (Get-FileHash $_.FullName -Algorithm SHA256).Hash }
    }
    [pscustomobject]@{
        Built    = (Get-Date).ToString('s')
        Pins     = [pscustomobject]@{ 'powershell-yaml' = $YamlVersion; MSAL = $MsalDependency.Version; OPA = $OpaVersion }
        Files    = @($Files)
    } | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $VendorPath 'vendor-manifest.json') -Encoding UTF8
    Write-Host "Vendor folder ready: $VendorPath ($(@($Files).Count) files)"
}
finally {
    Remove-Item $Temp -Recurse -Force -ErrorAction SilentlyContinue
}
