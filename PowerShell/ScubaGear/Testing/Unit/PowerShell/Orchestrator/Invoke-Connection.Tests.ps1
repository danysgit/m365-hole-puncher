$OrchestratorPath = '../../../../Modules/Orchestrator.psm1'
Import-Module (Join-Path -Path $PSScriptRoot -ChildPath $OrchestratorPath) -Function 'Invoke-Connection' -Force

InModuleScope Orchestrator {
    Describe -Tag 'Orchestrator' -Name 'Invoke-Connection' {
        BeforeAll {
            function Connect-Tenant {
                [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', '', Justification = 'Mock signature must match the command parameters.')]
                [CmdletBinding()]
                param($ProductNames, $ServicePrincipalParams)
                throw 'this will be mocked'
            }
            Mock -ModuleName Orchestrator Connect-Tenant {$null}
            function Get-ServicePrincipalParams {throw 'this will be mocked'}
            Mock -ModuleName Orchestrator Get-ServicePrincipalParams { @{CertThumbprintParams = @{AppID="a"; CertificateThumbprint="b"; Organization="c"}} }
        }
        It 'Basic connection without AppID'{
                $ScubaConfig = [PSCustomObject]@{
                    ProductNames = @('aad')
                }
                {Invoke-Connection -ScubaConfig $ScubaConfig} | Should -Not -Throw
        }
        It 'Connection with all required parameters'{
                $ScubaConfig = [PSCustomObject]@{
                    ProductNames = @('aad')
                }
                {Invoke-Connection -ScubaConfig $ScubaConfig} | Should -Not -Throw
        }
        It 'Has AppId - Service Principal Auth'{
                $ScubaConfig = [PSCustomObject]@{
                    ProductNames = @('aad')
                    LogIn = $true
                    AppID = "a"
                    CertificateThumbprint = "b"
                    Organization = "c"
                }
                Invoke-Connection -ScubaConfig $ScubaConfig
                Should -Invoke -CommandName Connect-Tenant -Exactly -Times 1 -Scope It
        }
        It 'passes the requested products to Connect-Tenant' {
            $ScubaConfig = [pscustomobject]@{
                ProductNames = @('aad')
                LogIn = $true
            }
            Invoke-Connection -ScubaConfig $ScubaConfig
            Should -Invoke Connect-Tenant -Times 1 -Exactly -ParameterFilter { $ProductNames -contains 'aad' }
        }
        It 'preserves verbose authentication messages across the connection module boundary' {
            $ScubaConfig = [pscustomobject]@{
                ProductNames = @('aad'); LogIn = $true
            }
            Mock Connect-Tenant { Write-Verbose 'Authentication boundary reached' }
            $Messages = @(Invoke-Connection -ScubaConfig $ScubaConfig -Verbose 4>&1)
            @($Messages | Where-Object { $_ -is [System.Management.Automation.VerboseRecord] }).Message |
                Should -Contain 'Authentication boundary reached'
        }
    }
}
