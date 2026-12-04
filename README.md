<p align="center"><img src="images/logo/logo-1260.png" alt="Hole Puncher for Microsoft 365" width="420"></p>

# Hole Puncher for Microsoft 365

Hole Puncher is a Windows tool that reviews the security configuration of a **client's Microsoft 365 tenant** and produces a clear, action-oriented posture report. It is built for consultants and IT providers who need to assess commercial tenants quickly and hand the client something readable.

## How it works

1. **Collect.** It reads the tenant's configuration through Microsoft APIs (read-only).
2. **Evaluate.** [Open Policy Agent](https://www.openpolicyagent.org) checks the settings against the Rego policies in this repo.
3. **Report.** It writes an HTML report, plus JSON and CSV results.

Services covered: Microsoft Entra, Defender (security suite), Exchange Online, SharePoint, Teams, Power BI and Power Platform. Commercial tenants only.

## Install and run

Requirements: Windows 10/11 and an account that can sign in to the client tenant with the needed admin roles. No PowerShell knowledge is needed.

1. Run `HolePuncher-Setup-<version>.exe`. It installs per user by default and downloads nothing.
2. Open **Hole Puncher for Microsoft 365** from the Start Menu.
3. Follow the guided wizard and sign in with the browser prompt. The review runs against the organization of the account that signs in (there is no tenant picker yet).
4. When it finishes, open the HTML report.

The installer is currently unsigned. Windows Defender or Smart App Control may block it until it is allowed or code-signed. See [installer/README.md](installer/README.md).

## The report

- Service logos and a cover page with an overall score.
- One result per control, with plain labels: **Compliant**, **Fix required**, **Fix recommended**, **Check manually**, **Could not check**, **Needs license**, **Excluded**, **Marked incorrect**.
- **Missing License** and **Suggested License** columns for controls that need a license the tenant lacks. Suggestions are bundled plans only (Business Premium, E3, E5, E7).
- An admin checklist of the roles and steps needed to complete the review.
- Local dates and the tenant's domains.

Sample output: [sample-report](sample-report/README.md).

## For developers

- Build the installer with Windows PowerShell 5.1 (it fails on PowerShell 7): `winget install JRSoftware.InnoSetup`, then `.\installer\Build-Installer.ps1`. Details in [installer/README.md](installer/README.md).
- The PowerShell module lives in `PowerShell/HolePuncher`, the Rego policies in `PowerShell/HolePuncher/Rego`, and the policy descriptions in [baselines](baselines/README.md).
- Further technical docs: [docs](docs/execution/execution.md), [what was removed](REMOVED.md), [contributing](CONTRIBUTING.md).

## Credits and license

Based on [CISA ScubaGear](https://github.com/cisagov/ScubaGear), which is released under CC0. Modifications and new code are MIT licensed. See [LICENSE](LICENSE), [LICENSE-UPSTREAM-CC0](LICENSE-UPSTREAM-CC0) and [NOTICE](NOTICE).

## Code signing policy

Free code signing provided by [SignPath.io](https://signpath.io), certificate by [SignPath Foundation](https://signpath.org).

- **Authors, reviewers and approvers:** the repository owner ([@danysgit](https://github.com/danysgit)). Every release is approved manually before signing.
- **Build:** installers are built from this repository by the GitHub Actions workflow `.github/workflows/build-installer.yml`.
- **Privacy:** the installer and the tool send nothing to the project or to SignPath. The tool only talks to the Microsoft 365 tenant you point it at, using your own sign-in, and reports are written to your local disk.
- **Not signed yet:** until the SignPath application is approved, released installers are unsigned.
