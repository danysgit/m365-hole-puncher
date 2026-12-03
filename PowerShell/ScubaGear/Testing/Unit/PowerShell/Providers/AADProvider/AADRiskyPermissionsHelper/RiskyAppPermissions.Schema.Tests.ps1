Describe "RiskyAppPermissions schema" {
    BeforeAll {
        $SchemaPath = Join-Path -Path $PSScriptRoot -ChildPath "../../../../../../schemas/RiskyAppPermissions.json"

        [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', 'RiskyAppPermissions')]
        $RiskyAppPermissions = Get-Content -Path $SchemaPath -Raw | ConvertFrom-Json
    }

    It "keeps Name and RiskLevel populated for all permissions" {
        foreach ($Resource in $RiskyAppPermissions.permissions.PSObject.Properties) {
            foreach ($RoleType in $Resource.Value.PSObject.Properties) {
                if ($RoleType.Name.StartsWith("_")) {
                    continue
                }

                foreach ($Permission in $RoleType.Value.PSObject.Properties) {
                    $Permission.Value.Name | Should -Not -BeNullOrEmpty
                    $Permission.Value.RiskLevel | Should -Not -BeNullOrEmpty
                }
            }
        }
    }

    It "has no per-cloud Clouds metadata" {
        foreach ($Resource in $RiskyAppPermissions.permissions.PSObject.Properties) {
            foreach ($RoleType in $Resource.Value.PSObject.Properties) {
                if ($RoleType.Name.StartsWith("_")) {
                    continue
                }

                foreach ($Permission in $RoleType.Value.PSObject.Properties) {
                    $Permission.Value.PSObject.Properties.Name | Should -Not -Contain "Clouds"
                }
            }
        }
    }
}
