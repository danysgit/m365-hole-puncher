# What was removed from upstream ScubaGear, and why

This fork targets commercial Microsoft 365 tenants only. Starting point:
cisagov/ScubaGear at commit dfbaa89 (CC0).

## 1. Government cloud support (GCC, GCC High, DoD)
- `-M365Environment` parameter and the `commercial|gcc|gcchigh|dod` values removed
  from the Orchestrator, Connection, ConnectHelpers, every provider, ScubaConfig,
  JSON schemas, sample configs, and the ScubaConfigApp UI (psm1, XAML, control JSONs).
- Endpoints hard-coded to commercial (`graph.microsoft.com`,
  `login.microsoftonline.com`); `.us` hosts and dod-graph removed. The
  `supportedEnv` field was dropped from `ScubaGearApiCatalog.json`.
- Removed helpers: `Get-ScubaGearSupportedEnvironment`, `Get-M365EnvironmentByDomain`,
  `Connect-GraphHelper -Discovery` path, `ScubaConfig` environment members.
- Power Platform provider now throws a clear error if the tenant is a US
  Government cloud tenant.
- `RiskyAppPermissions.json`: removed the `"Clouds": ["GCCHigh"]` entries.
- Rego: the "not applicable to GCC/GCC High/DoD" branches and their tests
  (987 -> 970 tests). All checks that apply to commercial tenants are kept.
- Tests, functional test plans (teams.gcc), CI jobs, issue/PR templates, docs and
  sample reports cleaned of the same.

## 2. Federal-specific baseline content
- BOD 25-01 badges, FedRAMP High mapping lines, TLP note, OMB M-22-09 / CLAW /
  PIV / agency wording removed or reworded neutrally in `baselines/*.md` and
  `schemas/ScubaBaselines.json`. All policy IDs retained (109).
- The `scuba-to-nist-sp-800-53-r5-fedramp-high.csv` mapping file is kept
  (NIST control mapping is still useful).

## 3. BOD-specific features (removed)
- `-SilenceBODWarnings` parameter (Orchestrator, schema, ScubaConfigApp, docs, tests),
  the OrgName BOD warning and the undocumented-failures warning.
- The report "BOD 25-01 Requirement" indicator and its CSS.
- The BOD 25-01 sections in `utils/workflow/New-ReleaseNotes.ps1`.

## 4. Rebrand to "Hole Puncher for Microsoft 365"
- Module/folder/manifest renamed ScubaGear -> HolePuncher (`PowerShell/HolePuncher/HolePuncher.psd1`).
  Internal function names (e.g. `Get-ScubaGearContext`) and `Invoke-SCuBA` are unchanged;
  `Invoke-HolePuncher` and `Invoke-HolePuncherCached` aliases were added.
- CISA logo, CISA/SCuBA links and agency wording removed from the HTML report templates.
  Baseline titles now read "Hole Puncher M365 Secure Configuration ... Baseline".
- Parent report gained a branded cover and an executive summary (per-product
  pass/warning/fail/manual counts and top risks).
- NOTICE still credits CISA ScubaGear (CC0).

## Still present
- The DMARC policy that reports to a dhs.gov mailbox (MS.EXO.4.3 etc.) is kept;
  its note says it is optional via OmitPolicy.
- Government license SKUs remain in `MicrosoftLicenseToProductNameMappings.csv`.
- The FedRAMP-named NIST mapping CSV is kept.
- Sample-Reports (older output) may still show some old BOD/CISA values; CreateReportStubs fixtures untouched.
- Factual citations of CISA publications inside baselines are kept.
- Update-from-PSGallery/GitHub helpers still point at upstream-style sources and are not meaningful for this private fork.
- The Windows-only WPF ScubaConfigApp changes could not be run on macOS.

## Test status
- Rego: 970/970 pass.
- Pester (macOS): 151 baseline failures are Windows-/environment-only
  (C:\ paths, WPF, DNS); the failing set is identical to upstream's on this machine.
