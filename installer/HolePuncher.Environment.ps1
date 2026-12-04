<#
.SYNOPSIS
    Shared by the GUI and the command line: locates the install, points PowerShell at the bundled
    "vendor" folder ONLY, and runs a dependency self-check.

    Dot-source this file, then call Initialize-HolePuncherEnvironment and Test-HolePuncherDependency.
    Windows PowerShell 5.1 compatible.
#>

function Get-HolePuncherLayout {
    [CmdletBinding()]
    param([string]$ScriptDir = $PSScriptRoot)

    $Root = Split-Path $ScriptDir -Parent
    # Installed: <root>\HolePuncher (module) ; source checkout: <root>\PowerShell\HolePuncher
    $Module = @("$Root\HolePuncher", "$Root\PowerShell\HolePuncher") |
        Where-Object { Test-Path (Join-Path $_ 'HolePuncher.psd1') } | Select-Object -First 1
    [pscustomobject]@{
        Root      = $Root
        ModuleDir = $Module
        Vendor    = Join-Path $Root 'vendor'
    }
}

function Initialize-HolePuncherEnvironment {
    <#
    .SYNOPSIS
        Restricts module resolution for THIS process to the bundled vendor folder (plus Windows
        PowerShell's own built-in modules) and points MSAL at the bundled assemblies. Nothing is
        changed machine- or user-wide, and nothing is ever downloaded or installed at run time.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Layout)

    $env:PSModulePath = (Join-Path $Layout.Vendor 'Modules') + ';' + (Join-Path $PSHOME 'Modules')
    # The module's own start-up check looks for updates on the PowerShell Gallery and for modules in
    # user/default install folders. The bundle is self-contained and verified by our own self-check
    # below, so use the supported end-user switch to skip it (no network access, no changes to scan logic).
    $env:SCUBAGEAR_SKIP_VERSION_CHECK = '1'
    $manifestPath = Join-Path $Layout.Vendor 'vendor-manifest.json'
    if (Test-Path $manifestPath) {
        $m = Get-Content $manifestPath -Raw | ConvertFrom-Json
        $env:ScubaGearMsalPath = Join-Path $Layout.Vendor "MSAL\$($m.Pins.MSAL)\net462"
    }
}

function Test-HolePuncherDependency {
    <#
    .SYNOPSIS
        Verifies everything the tool needs is present, exactly the pinned version, and untampered.
        Returns one object per check: Name, Expected, Found, Ok, Message (plain language).
        A missing or mismatched dependency is reported, never thrown.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Layout)

    $results = New-Object System.Collections.Generic.List[object]
    $add = {
        param($Name, $Expected, $Found, $Ok, $Message)
        $results.Add([pscustomobject]@{ Name = $Name; Expected = $Expected; Found = $Found; Ok = [bool]$Ok; Message = $Message })
    }
    $reinstall = ' Reinstall Hole Puncher to fix this.'

    # Windows PowerShell 5.1
    $psv = $PSVersionTable.PSVersion
    $okPs = ($PSVersionTable.PSEdition -eq 'Desktop' -and $psv -ge [version]'5.1')
    & $add 'Windows PowerShell' '5.1+' "$psv ($($PSVersionTable.PSEdition))" $okPs `
        $(if ($okPs) { 'OK' } else { 'Hole Puncher needs Windows PowerShell 5.1, which ships with Windows 10 and 11.' })

    # Hole Puncher program files
    if ($Layout.ModuleDir) { & $add 'Hole Puncher program files' 'present' 'present' $true 'OK' }
    else { & $add 'Hole Puncher program files' 'present' 'missing' $false ('The program files are missing.' + $reinstall) }

    # Vendor manifest
    $manifestPath = Join-Path $Layout.Vendor 'vendor-manifest.json'
    if (-not (Test-Path $manifestPath)) {
        & $add 'Bundled components' 'vendor-manifest.json' 'missing' $false ('The list of bundled components is missing.' + $reinstall)
        return $results.ToArray()
    }
    $manifest = Get-Content $manifestPath -Raw | ConvertFrom-Json

    # Every bundled file exists and still matches the SHA-256 recorded at build time
    $bad = @()
    foreach ($f in $manifest.Files) {
        $p = Join-Path $Layout.Vendor $f.Path
        if (-not (Test-Path $p -PathType Leaf)) { $bad += "missing: $($f.Path)"; continue }
        if ((Get-FileHash $p -Algorithm SHA256).Hash -ne $f.Sha256) { $bad += "modified: $($f.Path)" }
    }
    $count = @($manifest.Files).Count
    if ($bad.Count -eq 0) { & $add 'Bundled files' "$count files" 'all match' $true 'OK' }
    else {
        $more = if ($bad.Count -gt 1) { " and $($bad.Count - 1) more" } else { '' }
        & $add 'Bundled files' "$count files" "$($bad.Count) problem(s)" $false ("Some bundled files are missing or changed ($($bad[0])$more)." + $reinstall)
    }

    # The bundle must match the versions this build of the code was written for (RequiredVersions.ps1)
    $ModuleList = $null; $MsalDependency = $null
    if ($Layout.ModuleDir) { . (Join-Path $Layout.ModuleDir 'RequiredVersions.ps1') }
    $yamlWant = $null
    if ($ModuleList) { $yamlWant = ([version]($ModuleList | Where-Object ModuleName -eq 'powershell-yaml').MaximumVersion).ToString() }
    $msalWant = $null
    if ($MsalDependency) { $msalWant = $MsalDependency.Version }

    # powershell-yaml
    $yamlPin = [string]$manifest.Pins.'powershell-yaml'
    $yamlPsd1 = Join-Path $Layout.Vendor "Modules\powershell-yaml\$yamlPin\powershell-yaml.psd1"
    $yamlFound = 'missing'
    if (Test-Path $yamlPsd1) { $yamlFound = [string](Import-PowerShellDataFile $yamlPsd1).ModuleVersion }
    # ...and PowerShell must actually resolve it from the vendor folder, not from anywhere else
    $yamlResolved = Get-Module -ListAvailable -Name powershell-yaml -ErrorAction SilentlyContinue | Select-Object -First 1
    $fromVendor = $yamlResolved -and $yamlResolved.Path.StartsWith($Layout.Vendor, [StringComparison]::OrdinalIgnoreCase)
    $okYaml = ($yamlFound -eq $yamlPin) -and (-not $yamlWant -or $yamlFound -eq $yamlWant) -and $fromVendor
    $expected = if ($yamlWant) { $yamlWant } else { $yamlPin }
    & $add 'powershell-yaml' $expected $yamlFound $okYaml $(if ($okYaml) { 'OK' } else { 'The bundled YAML component is missing or the wrong version.' + $reinstall })

    # MSAL
    $msalPin = [string]$manifest.Pins.MSAL
    $msalDll = Join-Path $Layout.Vendor "MSAL\$msalPin\net462\Microsoft.Identity.Client.dll"
    $msalThere = Test-Path $msalDll
    $okMsal = $msalThere -and (-not $msalWant -or $msalPin -eq $msalWant)
    $expected = if ($msalWant) { $msalWant } else { $msalPin }
    & $add 'Microsoft sign-in library (MSAL)' $expected $(if ($msalThere) { $msalPin } else { 'missing' }) $okMsal `
        $(if ($okMsal) { 'OK' } else { 'The bundled Microsoft sign-in library is missing or the wrong version.' + $reinstall })

    # OPA: present and reports the pinned version
    $opa = Join-Path $Layout.Vendor 'Tools\opa_windows_amd64.exe'
    $opaWant = [string]$manifest.Pins.OPA
    $opaFound = 'missing'
    if (Test-Path $opa) {
        try {
            $line = (& $opa version 2>&1) | Select-String '^Version:\s*(\S+)' | Select-Object -First 1
            $opaFound = if ($line) { $line.Matches[0].Groups[1].Value } else { 'unreadable' }
        }
        catch { $opaFound = 'unreadable' }
    }
    $okOpa = ($opaFound -eq $opaWant)
    & $add 'Open Policy Agent (OPA)' $opaWant $opaFound $okOpa `
        $(if ($okOpa) { 'OK' } else { 'The bundled policy engine is missing, blocked (for example by antivirus), or the wrong version.' + $reinstall })

    $results.ToArray()
}
