function Initialize-ScubaGearForTesting {
  <#
    .SYNOPSIS
      Initializes HolePuncher, which installs the necessary modules and tools to run HolePuncher.
  #>

  $RepoRootPath = Join-Path -Path $PSScriptRoot -ChildPath '..\..' -Resolve
  Import-Module (Join-Path -Path $RepoRootPath -ChildPath 'PowerShell/HolePuncher') -Function Install-ScubaDependencies
  Write-Debug 'Calling Initialize HolePuncher...'
  $Outputs = Install-ScubaDependencies
  return $Outputs
}
