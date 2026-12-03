Import-Module -Name $PSScriptRoot/../Utility/Utility.psm1 -Function Invoke-GraphDirectly, Resolve-ScubaOrganization, ConvertFrom-GraphHashtable, Invoke-ScubaRestMethod

function Export-PowerPlatformProvider {
    <#
    .Description
    Gets the Power Platform settings that are relevant
    to the SCuBA Power Platform baselines using direct REST API calls.
    .Functionality
    Internal
    #>
    [CmdletBinding()]
    param (
        [Parameter(Mandatory = $true)]
        [string]
        $AccessToken,

        [Parameter(Mandatory = $true)]
        [string]
        $BaseUrl
    )

    $HelperFolderPath = Join-Path -Path $PSScriptRoot -ChildPath "ProviderHelpers"
    Import-Module (Join-Path -Path $HelperFolderPath -ChildPath "CommandTracker.psm1")
    Import-Module (Join-Path -Path $HelperFolderPath -ChildPath "PowerPlatformRestHelper.psm1")
    $Tracker = Get-CommandTracker

    $TenantDetails = Resolve-ScubaOrganization
    $TenantId = if ($TenantDetails.Id) { $TenantDetails.Id } else { "" }

    $DomainInfo = Get-TenantDomainInfo -TenantDetails $TenantDetails
    Test-CommercialTenantConfiguration -TenantDomain $DomainInfo.TenantDomain

    # MS.POWERPLATFORM.1.1v1, MS.POWERPLATFORM.1.2v1, MS.POWERPLATFORM.5.1v1, MS.POWERPLATFORM.6.1v1
    $TenantSettings = $Tracker.TryCommand("Get-PowerPlatformTenantSettingsRest", @{BaseUrl = $BaseUrl; AccessToken = $AccessToken})
    $EnvironmentCreation = ConvertTo-Json -Depth 10 @($TenantSettings)

    # MS.POWERPLATFORM.2.1v1, MS.POWERPLATFORM.2.2v1, MS.POWERPLATFORM.2.3v1
    $Environments = $Tracker.TryCommand("Get-PowerPlatformEnvironmentsRest", @{BaseUrl = $BaseUrl; AccessToken = $AccessToken})
    $EnvironmentList = ConvertTo-Json -Depth 4 @($Environments)

    # has to be tested manually because of http 403 errors
    $DlpResponse = $Tracker.TryCommand("Get-PowerPlatformDlpPoliciesRest", @{BaseUrl = $BaseUrl; AccessToken = $AccessToken})
    $DLPPolicies = ConvertTo-Json -Depth 10 @($DlpResponse)

    # MS.POWERPLATFORM.3.1v1
    # has to be tested manually because of http 403 errors
    $TenantIso = $Tracker.TryCommand("Get-PowerPlatformTenantIsolationRest", @{BaseUrl = $BaseUrl; AccessToken = $AccessToken; TenantId = $TenantId})
    $TenantIsolation = ConvertTo-Json -Depth 4 @($TenantIso)

    # MS.POWERPLATFORM.3.2v1 currently has no corresponding PowerShell Cmdlet

    # MS.POWERPLATFORM.4.1v1 currently has no corresponding PowerShell Cmdlet

    $PowerPlatformSuccessfulCommands = ConvertTo-Json @($Tracker.GetSuccessfulCommands())
    $PowerPlatformUnSuccessfulCommands = ConvertTo-Json @($Tracker.GetUnSuccessfulCommands())

    # tenant_id is used by MS.POWERPLATFORM.2.1v1
    # Note the spacing and the last comma in the json is important
    $json = @"
    "tenant_id": "$TenantID",
    "environment_creation": $EnvironmentCreation,
    "dlp_policies": $DLPPolicies,
    "tenant_isolation": $TenantIsolation,
    "environment_list": $EnvironmentList,
    "powerplatform_successful_commands": $PowerPlatformSuccessfulCommands,
    "powerplatform_unsuccessful_commands": $PowerPlatformUnSuccessfulCommands,
"@

    $json = $json -replace "[^\x00-\x7f]","" # remove all characters that are not utf-8
    $json
}

function Get-TenantDomainInfo {
    param (
        [Parameter(Mandatory = $true)]
        [ValidateNotNullOrEmpty()]
        [object]$TenantDetails
    )

    $TenantDomain = "Unretrievable"

    foreach ($Domain in $TenantDetails.VerifiedDomains) {
        $Name = $Domain.Name
        $IsInitial = $Domain.IsInitial
        $DomainChecker = $Name.EndsWith(".onmicrosoft.com") -and !$Name.EndsWith(".mail.onmicrosoft.com") -and $IsInitial
        if ($DomainChecker){
            $TenantDomain = $Name
        }
    }

    return @{
        TenantDomain = $TenantDomain;
    }
}

function Test-CommercialTenantConfiguration {
    <#
    .Description
    Fail-safe check that the tenant being scanned is a commercial cloud tenant. Only commercial
    Microsoft 365 tenants are supported, so a tenant whose OpenID configuration reports a regional
    sub scope (a sovereign or government cloud) is rejected rather than scanned with incorrect results.
    #>
    param (
        [Parameter(Mandatory = $true)]
        [ValidateNotNullOrEmpty()]
        [string]$TenantDomain
    )

    $TenantIdConfig = ""
    try {
        $Uri = "https://login.microsoftonline.com/$($TenantDomain)/.well-known/openid-configuration"
        $TenantIdConfig = (Invoke-WebRequest -Uri $Uri -UseBasicParsing -ErrorAction "Stop").Content
    }
    catch {
        $CloudCheckWarning = @"
    Power Platform Provider Warning: $($_). Unable to check that the tenant is a commercial cloud tenant. This MAY impact the output of the Power Platform Baseline report.
"@
        Write-Warning $CloudCheckWarning
    }

    # Commercial: "tenant_region_scope":"NA" with no tenant_region_sub_scope
    try {
        if ($TenantIdConfig -ne "") {
            $TenantIdConfigJson = ConvertFrom-Json $TenantIdConfig
            $RegionScope = $TenantIdConfigJson.tenant_region_scope
            $RegionSubScope = $TenantIdConfigJson.tenant_region_sub_scope
            if (-not $RegionSubScope) {
                $RegionSubScope = ""
            }

            if (($RegionScope -eq "USGov") -or ($RegionScope -eq "USG") -or ($RegionSubScope -ne "")) {
                throw "Power Platform Provider ERROR: Only commercial cloud tenants are supported. Your tenant's OpenId-Configuration: tenant_region_scope: $($RegionScope), tenant_region_sub_scope: $($RegionSubScope)"
            }
        }
    }
    catch {
        throw $_
    }
}
