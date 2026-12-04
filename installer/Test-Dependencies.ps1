<#
.SYNOPSIS
    Launch self-check: prints a pass/fail table for every bundled dependency.
    Exit code 1 if any check fails.
#>
[CmdletBinding()]
param()

. (Join-Path $PSScriptRoot 'HolePuncher.Environment.ps1')
$layout = Get-HolePuncherLayout -ScriptDir $PSScriptRoot
Initialize-HolePuncherEnvironment -Layout $layout
$r = @(Test-HolePuncherDependency -Layout $layout)
$r | Format-Table @{n = 'Result'; e = { if ($_.Ok) { 'PASS' } else { 'FAIL' } }}, Name, Expected, Found -AutoSize | Out-String | Write-Host
$failed = @($r | Where-Object { -not $_.Ok })
$failed | ForEach-Object { Write-Host "  - $($_.Name): $($_.Message)" -ForegroundColor Red }
if ($failed.Count) { exit 1 }
