<#
    Executive PDF report: a short, non-technical, business-facing summary (2 pages) built from a finished scan.
    The PDF is printed from an HTML page by Microsoft Edge (or Chrome) in headless mode, which ships with Windows,
    so nothing extra has to be installed.
    Licensing text reuses LicenseRequirements.psm1 (bundled plans only, text only, no links).
#>
Import-Module (Join-Path $PSScriptRoot 'LicenseRequirements.psm1') -Force -DisableNameChecking

$script:Areas = [ordered]@{
    AAD           = @{ Name = 'Identity and sign-in';          Logo = 'aad.svg';           Impact = 'Stolen or guessed passwords can give attackers access to company email and data.' }
    EXO           = @{ Name = 'Email protection';              Logo = 'exo.png';           Impact = 'Phishing, spoofed senders and malicious attachments are more likely to reach your staff.' }
    SecuritySuite = @{ Name = 'Threat and data protection';    Logo = 'securitysuite.png'; Impact = 'Attacks and accidental data leaks are harder to detect and to investigate afterwards.' }
    SharePoint    = @{ Name = 'File storage and sharing';      Logo = 'sharepoint.png';    Impact = 'Company files may be shared with outsiders more widely than intended.' }
    Teams         = @{ Name = 'Teams and collaboration';       Logo = 'teams.png';         Impact = 'External guests and apps may get more access to chats and meetings than intended.' }
    PowerPlatform = @{ Name = 'Business apps and automation';  Logo = 'powerplatform.svg'; Impact = 'Automations and apps can move company data to places nobody is watching.' }
    PowerBI       = @{ Name = 'Reporting and dashboards';      Logo = 'powerbi.svg';       Impact = 'Business reports may be published or shared outside the company.' }
}

# What each missing license unlocks, in business words (matched on the license name).
$script:Unlocks = @(
    @{ Match = 'Entra ID P1';       Text = 'Rules that require extra sign-in proof and block risky logins from unknown places or devices.' }
    @{ Match = 'Entra ID P2';       Text = 'Automatic response to risky sign-ins, and time-limited admin rights so powerful accounts are not always exposed.' }
    @{ Match = 'Office 365';        Text = 'Scanning of email attachments and links for hidden malware and phishing, plus protection against impersonation of your executives.' }
    @{ Match = 'Audit (Premium)';   Text = 'Longer, more detailed activity records, which are essential to investigate a breach.' }
    @{ Match = 'Endpoint DLP';      Text = 'Stops sensitive files from being copied to USB drives or personal cloud services from company PCs.' }
    @{ Match = 'Agent 365';         Text = 'Governance and security for AI agents that act on behalf of your staff.' }
)

function Esc([string]$s) { [System.Net.WebUtility]::HtmlEncode($s) }

function ConvertTo-DataUri([string]$Path) {
    $ext = [IO.Path]::GetExtension($Path).TrimStart('.').ToLower()
    $mime = if ($ext -eq 'svg') { 'image/svg+xml' } else { 'image/png' }
    "data:$mime;base64," + [Convert]::ToBase64String([IO.File]::ReadAllBytes($Path))
}

function Read-Json([string]$Path) { Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json }

function Find-Browser {
    $c = @(
        "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
        "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe",
        "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
        "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
        "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe"
    )
    $c | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
}

function Get-ExecutiveReportModel {
    param([string]$ResultsPath, [string]$SettingsPath)
    $res = Read-Json $ResultsPath
    # A normal scan merges the provider settings into the results file (Raw) and deletes the standalone export.
    $set = if ($res.Raw) { $res.Raw } elseif ($SettingsPath) { Read-Json $SettingsPath } else { throw 'The scan results do not include the tenant settings needed for the PDF.' }
    $ctx = Get-TenantLicenseContext -SettingsExport $set
    $areas = @(); $gaps = @{}; $unchecked = 0
    foreach ($key in $script:Areas.Keys) {
        $groups = $res.Results.$key
        if (-not $groups) { continue }
        $ok = 0; $fix = 0; $lic = 0
        foreach ($g in $groups) { foreach ($c in $g.Controls) {
            $r = $c.Result
            if ($r -eq 'Pass') { $ok++; continue }
            if ($r -like 'Error*') { $unchecked++; continue }   # could not be evaluated: reported, never counted as protected
            if ($r -notin @('Fail', 'Warning', 'Not licensed')) { continue }  # manual / omitted checks are not counted
            $status = Get-LicenseStatusCell -Context $ctx -ControlId $c.'Control ID'
            if ($status -like 'Your tenant does not have a license for *') {
                $lic++
                $name = ($status -replace '^Your tenant does not have a license for ', '' -replace '\.( \(mapping unverified\))?$', '')
                if (-not $gaps.ContainsKey($name)) { $gaps[$name] = @{ Count = 0; Plans = (Get-SuggestedLicenseCell -Context $ctx -ControlId $c.'Control ID') } }
                $gaps[$name].Count++
            } elseif ($r -in @('Fail', 'Warning')) { $fix++ }
        } }
        if (($ok + $fix + $lic) -gt 0) { $areas += [pscustomobject]@{ Key = $key; Ok = $ok; Fix = $fix; Lic = $lic } }
    }
    [pscustomobject]@{
        Tenant = $res.MetaData.DisplayName; Domain = $res.MetaData.DomainName
        Date = ([datetime]$res.MetaData.TimestampZulu).ToString('MMMM d, yyyy')
        Areas = $areas; Gaps = $gaps; Users = $ctx.Users; Unchecked = $unchecked; LicenseKnown = $ctx.Known
    }
}

function Get-RecommendedPlan($Gaps) {
    $tiers = 'Business Premium', 'E3', 'E5', 'E7'
    $common = $null
    foreach ($g in $Gaps.Values) {
        $t = $g.Plans
        $opts = @()
        if ($t -match 'Business Premium') { $opts += 'Business Premium' }
        if ($t -match '\bE3\b') { $opts += 'E3' }
        if ($t -match '\bE5\b') { $opts += 'E5' }
        if ($t -match '\bE7\b') { $opts += 'E7' }
        $common = if ($null -eq $common) { $opts } else { @($common | Where-Object { $opts -contains $_ }) }
    }
    $pick = $tiers | Where-Object { $common -contains $_ } | Select-Object -First 1
    if (-not $pick) { $pick = 'E7' }   # no single plan overlaps: the highest bundle covers everything
    if ($pick -eq 'Business Premium') { 'Microsoft 365 Business Premium' } else { "Microsoft 365 $pick" }
}

function ConvertTo-ExecutiveHtml {
    param($Model, [string]$PageSize = 'Letter', [string]$PreparedBy)
    $m = $Model; $logos = Join-Path $PSScriptRoot 'images\logos'
    $ok = ($m.Areas | Measure-Object Ok -Sum).Sum; $fix = ($m.Areas | Measure-Object Fix -Sum).Sum; $lic = ($m.Areas | Measure-Object Lic -Sum).Sum
    $total = $ok + $fix + $lic
    $score = if ($total) { [int][math]::Round(100 * $ok / $total) } else { 0 }
    $rating, $color, $headline = if ($score -ge 90) { 'Strong protection', '#2e9e5b', 'Your environment follows nearly all recommended security practices.' }
        elseif ($score -ge 75) { 'Good, with gaps to close', '#7bc043', 'Most protections are in place, but the gaps below still leave openings for attackers.' }
        elseif ($score -ge 50) { 'Needs attention', '#f5a623', 'Important protections are missing. An attacker has several realistic ways in.' }
        else { 'At risk', '#d64545', 'Many key protections are missing. Your business is exposed to common attacks.' }

    if ($m.Unchecked) { $headline += " $($m.Unchecked) check$(if($m.Unchecked -ne 1){'s'}) could not be completed and $(if($m.Unchecked -ne 1){'are'}else{'is'}) not counted, so the real score may differ." }
    $areaHtml = foreach ($a in $m.Areas) {
        $def = $script:Areas[$a.Key]; $n = $a.Ok + $a.Fix + $a.Lic
        $logo = Join-Path $logos $def.Logo
        $img = if (Test-Path -LiteralPath $logo) { "<img src=`"$(ConvertTo-DataUri $logo)`" alt=`"`">" } else { '' }
        $gp = [math]::Round(100 * $a.Ok / $n, 1); $lp = [math]::Round(100 * $a.Lic / $n, 1)
        "<div class=`"area`">$img<div class=`"nm`">$(Esc $def.Name)</div><div class=`"bar`"><i class=`"g`" style=`"width:$gp%`"></i><i class=`"l`" style=`"width:$lp%`"></i></div><div class=`"ct`">$($a.Ok) of $n in place</div></div>"
    }

    $worst = @($m.Areas | Where-Object { ($_.Fix + $_.Lic) -gt 0 } | Sort-Object { -($_.Fix + $_.Lic) } | Select-Object -First 3)
    $riskHtml = if ($worst.Count) {
        foreach ($a in $worst) { $def = $script:Areas[$a.Key]; $c = $a.Fix + $a.Lic
            "<div class=`"risk`"><b>$(Esc $def.Name): $c protection$(if($c -ne 1){'s'}) missing</b><span>$(Esc $def.Impact)</span></div>" }
    } else { '<div class="ok">No gaps were found in the areas reviewed.</div>' }

    # Page 2
    if ($m.Gaps.Count) {
        $rows = foreach ($k in ($m.Gaps.Keys | Sort-Object { -$m.Gaps[$_].Count })) {
            $u = ($script:Unlocks | Where-Object { $k -match $_.Match } | Select-Object -First 1).Text
            if (-not $u) { $u = 'Additional protections recommended for businesses of your size.' }
            "<tr><td><b>$(Esc $k)</b></td><td>$(Esc $u)</td><td class=`"c`">$($m.Gaps[$k].Count)</td></tr>"
        }
        $plan = Get-RecommendedPlan $m.Gaps
        $p2 = @"
<h1>Unlock the protection you are missing</h1>
<p class="lead">$lic of the recommended protections cannot be switched on with your current Microsoft licenses. This is what they would add:</p>
<table><tr><th style="width:27%">Capability</th><th>What it does for your business</th><th style="width:.9in">Protections locked</th></tr>$($rows -join '')</table>
<div class="rec"><small>RECOMMENDED UPGRADE</small><b>$plan</b><p>One bundled plan that includes the capabilities above, instead of buying each one separately. It also simplifies licensing and renewals.</p></div>
"@
    } elseif (-not $m.LicenseKnown) {
        $p2 = '<h1>Licensing could not be assessed</h1><p class="lead">The review could not read which Microsoft licenses this organization owns, so no upgrade advice is given.</p><div class="ok">Run the review again with an account that can read license information to get a license recommendation.</div>'
    } else {
        $p2 = '<h1>Your licensing covers the recommended protections</h1><p class="lead">Every protection we checked can be used with the Microsoft licenses you already own.</p><div class="ok">No license upgrade is needed. The next steps below are about using what you already pay for.</div>'
    }
    $steps = @()
    if ($fix) { $steps += "<b>Close the $fix gap$(if($fix -ne 1){'s'}) that need no purchase.</b> These are settings your current licenses already support. Your IT team or Microsoft partner can usually complete them quickly." }
    if ($m.Gaps.Count) { $steps += "<b>Plan the upgrade to $plan.</b> Ask your Microsoft partner for a quote and a rollout plan for your number of users." }
    $steps += '<b>Review again in 3 to 6 months.</b> Microsoft settings drift as people and apps change. A repeat review keeps the score from slipping.'
    $stepHtml = '<h2>Recommended next steps</h2><ol class="steps">' + (($steps | ForEach-Object { "<li>$_</li>" }) -join '') + '</ol>'

    $tpl = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'ExecutiveReport.template.html') -Raw -Encoding UTF8
    $dims = if ($PageSize -eq 'A4') { @('A4', '210mm', '297mm') } else { @('Letter', '8.5in', '11in') }
    $map = @{
        PAGESIZE = $dims[0]; PAGEW = $dims[1]; PAGEH = $dims[2]
        LOGO = (ConvertTo-DataUri (Join-Path $PSScriptRoot 'images\brand\logo-1260.png'))
        PREPARED = $(if ($PreparedBy -and $PreparedBy.Trim()) { '<br>Prepared by ' + (Esc $PreparedBy.Trim()) } else { '' }); TENANT = (Esc $m.Tenant); DOMAIN = (Esc $m.Domain); DATE = (Esc $m.Date)
        SCORE = $score; DASH = [math]::Round(314 * $score / 100); SCORECOLOR = $color; RATING = $rating; HEADLINE = $headline
        PASS = $ok; FIX = $fix; LOCKED = $lic
        AREAS = ($areaHtml -join "`n"); RISKS = ($riskHtml -join "`n"); PAGE2 = ($p2 + $stepHtml)
    }
    foreach ($k in $map.Keys) { $tpl = $tpl.Replace("{{$k}}", [string]$map[$k]) }
    $tpl
}

function New-ExecutiveReport {
    <#
    .SYNOPSIS  Creates the 2-page executive PDF for a finished scan.
    .PARAMETER ReportFolder  The M365BaselineConformance_* folder of a finished run.
    .PARAMETER OutFile       Where to write the PDF (default: next to the report).
    #>
    param(
        [Parameter(Mandatory)][string]$ReportFolder,
        [string]$OutFile,
        [ValidateSet('Letter', 'A4')][string]$PageSize = 'Letter',
        [string]$PreparedBy
    )
    $results = Get-ChildItem -LiteralPath $ReportFolder -Filter 'ScubaResults*.json' -File | Select-Object -First 1
    $settings = Get-ChildItem -LiteralPath $ReportFolder -Filter 'ProviderSettingsExport*.json' -File | Select-Object -First 1
    if (-not $results) { throw 'This folder does not contain the scan results needed for the PDF.' }
    if (-not $OutFile) { $OutFile = Join-Path $ReportFolder 'Executive-Security-Summary.pdf' }
    $html = ConvertTo-ExecutiveHtml -Model (Get-ExecutiveReportModel -ResultsPath $results.FullName -SettingsPath $(if ($settings) { $settings.FullName })) -PageSize $PageSize -PreparedBy $PreparedBy
    $browser = Find-Browser
    if (-not $browser) { throw 'Microsoft Edge or Google Chrome is needed to create the PDF, and neither was found.' }

    $tmp = Join-Path ([IO.Path]::GetTempPath()) ('hp-pdf-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $tmp | Out-Null
    try {
        $page = Join-Path $tmp 'report.html'
        [IO.File]::WriteAllText($page, $html, (New-Object Text.UTF8Encoding($false)))
        if (Test-Path -LiteralPath $OutFile) { Remove-Item -LiteralPath $OutFile -Force }
        $args = @('--headless=new', '--disable-gpu', '--no-first-run', '--no-pdf-header-footer',
                  "--user-data-dir=`"$(Join-Path $tmp 'profile')`"", "--print-to-pdf=`"$OutFile`"", "`"file:///$($page -replace '\\','/')`"")
        $p = Start-Process -FilePath $browser -ArgumentList $args -PassThru -WindowStyle Hidden
        if (-not $p.WaitForExit(60000)) { try { $p.Kill() } catch { } }
        if (-not (Test-Path -LiteralPath $OutFile)) { throw 'The PDF could not be created.' }
        $OutFile
    } finally { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
}

Export-ModuleMember -Function New-ExecutiveReport, Get-ExecutiveReportModel, ConvertTo-ExecutiveHtml
