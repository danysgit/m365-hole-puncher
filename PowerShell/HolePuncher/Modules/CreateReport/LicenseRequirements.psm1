<#
    License requirement checks for the report.
    Maps policy IDs to the license a tenant needs for the feature, checks the tenant's
    provisioned service plans, and produces a plain-text upgrade suggestion when missing.
    Suggestions are text only (no links).
#>

# Requirement key -> display name, the service plans that satisfy it, and plans that include it.
# Items marked Confidence = 'Verify' are best-effort and should be confirmed against Microsoft docs.
$script:LicenseRequirementDefs = @{
    EntraP1      = @{ Name = "Microsoft Entra ID P1";               Plans = @("AAD_PREMIUM","AAD_PREMIUM_P2"); Tier = "P1" }
    EntraP2      = @{ Name = "Microsoft Entra ID P2";               Plans = @("AAD_PREMIUM_P2");               Tier = "E5" }
    MDO1         = @{ Name = "Defender for Office 365 (Plan 1 or 2)"; Plans = @("ATP_ENTERPRISE","THREAT_INTELLIGENCE"); Tier = "P1" }
    AuditPremium = @{ Name = "Microsoft Purview Audit (Premium)";   Plans = @("M365_ADVANCED_AUDITING");      Tier = "E5" }
    EndpointDLP  = @{ Name = "Endpoint DLP (Microsoft 365 E5 Compliance)"; Plans = @("MICROSOFTENDPOINTDLP"); Tier = "E5" }
    AgentE7      = @{ Name = "Entra ID P2 plus Agent 365 or Microsoft 365 E7"; Plans = @("AGENT_365"); Tier = "E7" }
}

# Policy ID (version suffix ignored) -> requirement key. Verify = unsure mapping.
$script:LicenseRules = @(
    # Entra ID: Conditional Access based policies need P1
    @{ Ids = "MS.AAD.1.1","MS.AAD.3.1","MS.AAD.3.2","MS.AAD.3.6","MS.AAD.3.7"; Req = "EntraP1"; Verify = $false }
    @{ Ids = "MS.AAD.3.3","MS.AAD.3.8","MS.AAD.3.9"; Req = "EntraP1"; Verify = $true }
    # Identity Protection (risk-based) and PIM need P2
    @{ Ids = "MS.AAD.2.1","MS.AAD.2.2","MS.AAD.2.3"; Req = "EntraP2"; Verify = $false }
    @{ Ids = "MS.AAD.7.4","MS.AAD.7.5","MS.AAD.7.6","MS.AAD.7.7","MS.AAD.7.8","MS.AAD.7.9"; Req = "EntraP2"; Verify = $false }
    @{ Ids = "MS.AAD.9.1"; Req = "AgentE7"; Verify = $true }
    # Defender for Office 365: safe attachments, impersonation, safe links
    @{ Ids = "MS.SECURITYSUITE.2.1","MS.SECURITYSUITE.2.2","MS.SECURITYSUITE.2.3","MS.SECURITYSUITE.2.4"; Req = "MDO1"; Verify = $false }
    @{ Ids = "MS.SECURITYSUITE.7.1","MS.SECURITYSUITE.7.2","MS.SECURITYSUITE.7.3"; Req = "MDO1"; Verify = $false }
    @{ Ids = "MS.SECURITYSUITE.1.1","MS.SECURITYSUITE.1.2","MS.SECURITYSUITE.1.3","MS.SECURITYSUITE.1.4"; Req = "MDO1"; Verify = $true }
    # Purview
    @{ Ids = "MS.SECURITYSUITE.3.5"; Req = "EndpointDLP"; Verify = $false }
    @{ Ids = "MS.SECURITYSUITE.5.2"; Req = "AuditPremium"; Verify = $false }
)

function Get-TenantLicenseContext {
    <# Builds the tenant's license context from the settings export. #>
    param($SettingsExport)
    $Plans = @($SettingsExport.service_plans | Where-Object { $_ } | ForEach-Object { $_.ServicePlanName })
    $Skus  = @($SettingsExport.license_information | Where-Object { $_ } | ForEach-Object { $_.SkuPartNumber })
    $Users = 0
    if ($null -ne $SettingsExport.total_user_count) {
        [void][int]::TryParse(@($SettingsExport.total_user_count)[0].ToString(), [ref]$Users)
    }
    [pscustomobject]@{
        Plans = $Plans
        Skus  = $Skus
        Users = $Users
        # Without any SKU data we cannot tell, so never upsell on missing data.
        Known = ($Skus.Count -gt 0)
    }
}

function Test-LicenseRequirement {
    param($Context, [string]$ReqKey)
    $Def = $script:LicenseRequirementDefs[$ReqKey]
    foreach ($P in $Def.Plans) {
        if ($Context.Plans -contains $P -or $Context.Skus -contains $P) { return $true }
    }
    if ($ReqKey -eq "AgentE7") { return [bool]($Context.Skus | Where-Object { $_ -match "E7" }) }
    return $false
}

function Get-PlanSuggestion {
    <# Plain-text plan suggestion for a missing requirement, sized by user count. #>
    param($Context, [string]$ReqKey)
    switch ($script:LicenseRequirementDefs[$ReqKey].Tier) {
        "P1" {
            if ($Context.Users -gt 0 -and $Context.Users -le 300) {
                return "Microsoft 365 Business Premium (up to 300 users), or Microsoft 365 E3/E5"
            }
            return "Microsoft 365 E3 or E5 (Business Premium is limited to 300 users)"
        }
        "E5" { return "Microsoft 365 E5 or E7" }
        "E7" { return "Microsoft 365 E7" }
    }
}

function Get-LicenseRequirementForControl {
    param([string]$ControlId)
    $Base = $ControlId -replace 'v\d+$',''
    foreach ($R in $script:LicenseRules) {
        if ($R.Ids -contains $Base) { return $R }
    }
}

function Get-LicenseCell {
    <# Returns the text for the License column of a policy row. #>
    param($Context, [string]$ControlId)
    $Rule = Get-LicenseRequirementForControl -ControlId $ControlId
    if (-not $Rule) { return "No extra license needed" }
    $Def = $script:LicenseRequirementDefs[$Rule.Req]
    $Note = if ($Rule.Verify) { " (mapping unverified)" } else { "" }
    if (-not $Context.Known) { return "Requires $($Def.Name); tenant licenses could not be read$Note" }
    if (Test-LicenseRequirement -Context $Context -ReqKey $Rule.Req) {
        return "Licensed: $($Def.Name)$Note"
    }
    "Missing $($Def.Name). Consider: $(Get-PlanSuggestion -Context $Context -ReqKey $Rule.Req)$Note"
}

function Get-LicenseRecommendationHtml {
    <# Tenant-wide summary: which features are blocked by licensing and the best-fit plan. #>
    param($Context, [string[]]$ControlIds)
    if (-not $Context.Known) { return "" }
    $Missing = @{}
    foreach ($Id in $ControlIds) {
        $Rule = Get-LicenseRequirementForControl -ControlId $Id
        if ($Rule -and -not (Test-LicenseRequirement -Context $Context -ReqKey $Rule.Req)) {
            if (-not $Missing.ContainsKey($Rule.Req)) { $Missing[$Rule.Req] = 0 }
            $Missing[$Rule.Req]++
        }
    }
    if ($Missing.Count -eq 0) {
        return "<h2>License Recommendation</h2><p>This tenant holds the licenses needed for all checks in this report.</p>"
    }
    $Lines = foreach ($K in $Missing.Keys) {
        "<li>$($script:LicenseRequirementDefs[$K].Name): $($Missing[$K]) check(s) blocked</li>"
    }
    $Tiers = $Missing.Keys | ForEach-Object { $script:LicenseRequirementDefs[$_].Tier }
    $Best = if ($Tiers -contains "E7") { "Microsoft 365 E7 covers every gap found." }
            elseif ($Tiers -contains "E5") { "Microsoft 365 E5 covers every gap found (E7 includes E5 plus Agent 365)." }
            elseif ($Context.Users -gt 0 -and $Context.Users -le 300) { "Microsoft 365 Business Premium covers the gaps found for up to 300 users; E3 is the step up beyond that." }
            else { "Microsoft 365 E3 covers the gaps found; E5 adds advanced threat and compliance features." }
    "<h2>License Recommendation</h2><p>$Best</p><ul>$($Lines -join '')</ul>"
}

Export-ModuleMember -Function Get-TenantLicenseContext, Get-LicenseCell, Get-LicenseRecommendationHtml
