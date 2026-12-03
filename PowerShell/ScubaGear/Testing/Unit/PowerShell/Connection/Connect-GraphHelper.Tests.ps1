using module '..\..\..\..\Modules\ScubaConfig\ScubaConfig.psm1'

[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidGlobalVars', '')]
param()
BeforeDiscovery {
    $ModuleRootPath = Join-Path -Path $PSScriptRoot -ChildPath '..\..\..\..\Modules\Connection' -Resolve
    Import-Module (Join-Path -Path $ModuleRootPath -ChildPath 'ConnectHelpers.psm1') -Function 'Connect-GraphHelper' -Force
}

InModuleScope ConnectHelpers {
    Describe -Tag 'Connection' -Name 'Connect-GraphHelper' {
        BeforeEach { $Global:ScubaGearState.Session = $null }
        BeforeAll {
            function Get-MsalAccessToken {
                [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', '', Justification = 'Mock signature must match the command parameters.')]
                param($Scope, $ClientId, $Tenant, $CertificateThumbprint, $AppID, [switch]$PassThru, [switch]$ForceRefresh)
                throw 'this will be mocked'
            }
            Mock -ModuleName ConnectHelpers Get-MsalAccessToken {'plain-text-token'}
        }
        context 'Without Service Principal'{
            It 'reads the Graph client ID from configuration defaults' {
                $ClientIds = [ScubaConfig]::GetConfigDefaults().AuthenticationClientIdHashtable
                $SavedClientId = $ClientIds.aad
                try {
                    $ClientIds.aad = '11111111-2222-3333-4444-555555555555'
                    # The client ID table is cached in the shared state; clear it so this call reads the changed defaults.
                    $Global:ScubaGearState.ClientIds = $null

                    Connect-GraphHelper

                    $Global:ScubaGearState.Session.TokenParameters.ClientId | Should -Be $ClientIds.aad
                    Should -Invoke Get-MsalAccessToken -Times 1 -Exactly -ParameterFilter {
                        $ClientId -eq '11111111-2222-3333-4444-555555555555'
                    }
                }
                finally {
                    $ClientIds.aad = $SavedClientId
                    $Global:ScubaGearState.ClientIds = $null
                }
            }

            It 'connects to the commercial Graph endpoint and the organizations authority by default' {
                Connect-GraphHelper
                $Global:ScubaGearState.Session.GraphEndpoint | Should -Be 'https://graph.microsoft.com'
                Should -Invoke Get-MsalAccessToken -Times 1 -Exactly -ParameterFilter { $Tenant -eq 'organizations' }
            }

            It 'pins an explicit tenant' {
                Connect-GraphHelper -TenantId '305102d0-7ccc-4007-83bb-ac1f44f8d620'
                $Global:ScubaGearState.Session.TokenParameters.Tenant | Should -Be '305102d0-7ccc-4007-83bb-ac1f44f8d620'
                Should -Invoke Get-MsalAccessToken -Times 1 -Exactly -ParameterFilter {
                    $Tenant -eq '305102d0-7ccc-4007-83bb-ac1f44f8d620'
                }
            }
        }
        context 'Session publication' {
            It 'uses the current tenant when another Graph caller requests additional scopes without TenantId' {
                $Global:ScubaGearState.Session = @{
                    TokenParameters = @{
                        ClientId = '14d82eec-204b-4c2f-b7e8-296a70dab67e'
                        Tenant = 'discovered-tenant'
                    }
                }

                Connect-GraphHelper -Scopes @('Application.Read.All')

                Should -Invoke Get-MsalAccessToken -Times 1 -Exactly -ParameterFilter {
                    $Tenant -eq 'discovered-tenant' -and
                    $Scope -contains 'Application.Read.All'
                }
            }
            It 'publishes the complete session only after token acquisition succeeds' {
                $Global:ScubaGearState.Session = @{ Account = 'previous-account' }
                Mock Get-MsalAccessToken {
                    $Global:ScubaGearState.Session.Account | Should -Be 'previous-account'
                    [pscustomobject]@{
                        AccessToken = 'test-token'
                        Account = [pscustomobject]@{ Username = 'user@example.com' }
                    }
                }

                Connect-GraphHelper -TenantId 'test-tenant'

                $Global:ScubaGearState.Session.GraphEndpoint | Should -Be 'https://graph.microsoft.com'
                $Global:ScubaGearState.Session.TokenParameters.Tenant | Should -Be 'test-tenant'
                $Global:ScubaGearState.Session.Account.Username | Should -Be 'user@example.com'
                Should -Invoke Get-MsalAccessToken -Times 1 -Exactly -ParameterFilter { $PassThru }
            }

            It 'uses the explicitly requested tenant instead of the existing session tenant' {
                $Global:ScubaGearState.Session = @{
                    TokenParameters = @{ Tenant = 'existing-tenant' }
                }

                Connect-GraphHelper -TenantId 'explicit-tenant'

                $Global:ScubaGearState.Session.TokenParameters.Tenant | Should -Be 'explicit-tenant'
                Should -Invoke Get-MsalAccessToken -Times 1 -Exactly -ParameterFilter { $Tenant -eq 'explicit-tenant' }
            }

            It 'preserves the prior session after authentication fails (existing session: <ExistingSession>)' -TestCases @(
                @{ ExistingSession = $false },
                @{ ExistingSession = $true }
            ) {
                param($ExistingSession)
                $Global:ScubaGearState.Session = if ($ExistingSession) { @{ Account = 'previous-account' } } else { $null }
                $SavedSession = $Global:ScubaGearState.Session
                $SavedAppCache = $Global:ScubaGearState.MsalAppCache
                Mock Get-MsalAccessToken {
                    throw 'Authentication failed'
                }

                { Connect-GraphHelper } | Should -Throw '*Authentication failed*'

                [object]::ReferenceEquals($Global:ScubaGearState.Session, $SavedSession) | Should -BeTrue
                [object]::ReferenceEquals($Global:ScubaGearState.MsalAppCache, $SavedAppCache) | Should -BeTrue
            }
        }
        context 'With Service Principal'{
            It 'Invoke with Service Principal parameters'{
                $sp = @{
                    CertThumbprintParams = @{
                        CertificateThumbprint = 'A thumbprint';
                        AppID = 'My Id';
                        Organization = 'My Organization';
                    }
                }
                Connect-GraphHelper -ServicePrincipalParams $sp
                Should -Invoke -ModuleName ConnectHelpers -CommandName Get-MsalAccessToken -Times 1 -ParameterFilter {
                    $CertificateThumbprint -eq 'A thumbprint' -and
                    $AppID -eq 'My Id' -and
                    $Tenant -eq 'My Organization'
                }
            }

            It 'requests the commercial Graph .default scope and publishes the commercial Graph endpoint' {
                $sp = @{
                    CertThumbprintParams = @{
                        CertificateThumbprint = 'A thumbprint';
                        AppID = 'My Id';
                        Organization = 'My Organization';
                    }
                }
                Connect-GraphHelper -ServicePrincipalParams $sp
                Should -Invoke -ModuleName ConnectHelpers -CommandName Get-MsalAccessToken -Times 1 -Exactly -ParameterFilter {
                    $Scope -eq 'https://graph.microsoft.com/.default'
                }
                $Global:ScubaGearState.Session.TokenParameters.Scope | Should -Be 'https://graph.microsoft.com/.default'
                $Global:ScubaGearState.Session.GraphEndpoint | Should -Be 'https://graph.microsoft.com'
            }
        }
    }

    Describe -Tag 'Connection' -Name 'Invoke-ScubaGraphRequest' {
        BeforeEach {
            $Global:ScubaGearState.Session = @{
                GraphEndpoint = 'https://graph.microsoft.com'
                TokenParameters = @{
                    Scope = @('Organization.Read.All')
                    ClientId = 'test-client'
                    Tenant = 'organizations'
                    }
            }
            Mock Get-MsalAccessToken { 'test-token' }
        }

        It 'requires an active Graph session' {
            $Global:ScubaGearState.Session = $null
            { Invoke-ScubaGraphRequest -Uri '/v1.0/organization' } | Should -Throw '*not connected*'
        }

        It 'adds a bearer token and resolves relative Graph URIs' {
            Mock Invoke-RestMethod { [pscustomobject]@{ id = 'tenant-id' } }

            $result = Invoke-ScubaGraphRequest -Uri '/v1.0/organization'

            $result.id | Should -Be 'tenant-id'
            Should -Invoke Get-MsalAccessToken -Times 1 -Exactly -ParameterFilter { $ClientId -eq 'test-client' }
            Should -Invoke Invoke-RestMethod -Times 1 -ParameterFilter {
                $Uri -eq 'https://graph.microsoft.com/v1.0/organization' -and
                $Headers.Authorization -eq 'Bearer test-token'
            }
        }

        It 'aggregates Graph collection pages' {
            Mock Invoke-RestMethod {
                if ($Uri -eq 'https://graph.microsoft.com/page2') {
                    return [pscustomobject]@{ value = @([pscustomobject]@{ id = '2' }) }
                }
                [pscustomobject]@{
                    value = @([pscustomobject]@{ id = '1' })
                    '@odata.nextLink' = 'https://graph.microsoft.com/page2'
                }
            }

            $result = Invoke-ScubaGraphRequest -Uri '/v1.0/users'

            @($result.value.id) | Should -Be @('1', '2')
            Should -Invoke Invoke-RestMethod -Times 2
        }

        It 'retries a transient transport failure' {
            $Script:RequestCount = 0
            Mock Start-Sleep
            Mock Invoke-RestMethod {
                $Script:RequestCount++
                if ($Script:RequestCount -eq 1) {
                    throw [System.Net.Http.HttpRequestException]::new('Temporary Graph connection failure')
                }
                [pscustomobject]@{ id = 'tenant-id' }
            }

            $result = Invoke-ScubaGraphRequest -Uri '/v1.0/organization'

            $result.id | Should -Be 'tenant-id'
            Should -Invoke Invoke-RestMethod -Times 2
            Should -Invoke Start-Sleep -Times 1 -ParameterFilter { $Seconds -eq 1 }
        }

        It 'recovers from a 401 by refreshing the Graph token without clearing product caches' {
            $SavedCache = @{ 'PUB:other-product' = [pscustomobject]@{} }
            $Global:ScubaGearState.MsalAppCache = $SavedCache
            $Script:RequestCount = 0
            Mock Invoke-RestMethod {
                $Script:RequestCount++
                if ($Script:RequestCount -eq 1) {
                    $Failure = [System.Exception]::new('Unauthorized')
                    $Failure | Add-Member NoteProperty Response ([pscustomobject]@{ StatusCode = 401 })
                    throw $Failure
                }
                [pscustomobject]@{ id = 'tenant-id' }
            }

            (Invoke-ScubaGraphRequest -Uri '/v1.0/organization').id | Should -Be 'tenant-id'
            Should -Invoke Get-MsalAccessToken -Times 1 -Exactly -ParameterFilter { $ForceRefresh -and $ClientId -eq 'test-client' }
            Should -Invoke Get-MsalAccessToken -Times 1 -Exactly -ParameterFilter { -not $ForceRefresh }
            [object]::ReferenceEquals($Global:ScubaGearState.MsalAppCache, $SavedCache) | Should -BeTrue
            $Global:ScubaGearState.Session.TokenParameters.ContainsKey('ForceRefresh') | Should -BeFalse
        }
    }
}
AfterAll {
    Remove-Module ConnectHelpers -ErrorAction SilentlyContinue
}