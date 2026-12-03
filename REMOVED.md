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

## Judgment calls / still present (decide later)
- `-SilenceBODWarnings`, the Orchestrator OrgName BOD warning, the CreateReport
  "BOD 25-01 Requirement" indicator and CSS, and the New-ReleaseNotes BOD sections.
- The DMARC policy that reports to a dhs.gov mailbox (MS.EXO.4.3 etc.) is kept;
  its note now says it is optional via OmitPolicy.
- Government license SKUs remain in `MicrosoftLicenseToProductNameMappings.csv`.
- Baseline titles still read "CISA M365 Secure Configuration Baseline" (no rebrand yet).
- Sample-Reports still show some BOD columns; CreateReportStubs fixtures untouched.
- The Windows-only WPF ScubaConfigApp changes could not be run on macOS.

## Test status
- Rego: 970/970 pass.
- Pester (macOS): 151 baseline failures are Windows-/environment-only
  (C:\ paths, WPF, DNS); the failing set is identical to upstream's on this machine.
