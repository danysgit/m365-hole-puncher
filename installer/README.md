# Windows installer and guided GUI

Admins install one `setup.exe`, open **Hole Puncher for Microsoft 365** from the Start Menu, and follow the
wizard. They never open PowerShell. Nothing is downloaded at install or run time.

| File | Purpose |
| --- | --- |
| `Build-Vendor.ps1` | Builds `vendor\`: powershell-yaml, the MSAL assembly set and OPA, at the exact versions pinned in the repo, hash/signature verified. |
| `HolePuncher.Environment.ps1` | Limits module loading to `vendor\` for the process and runs the dependency self-check. |
| `Test-Dependencies.ps1` | Command-line self-check (exit code 1 on any failure). |
| `HolePuncher.Gui.ps1` | WPF wizard on Windows PowerShell 5.1. Runs `Invoke-SCuBA` unchanged in a background runspace. |
| `HolePuncher.iss` | Inno Setup script. |
| `Build-Installer.ps1` | Builds vendor (if missing), self-checks it, compiles `Output\HolePuncher-Setup-<version>.exe`. |

## Build

```powershell
winget install JRSoftware.InnoSetup
.\installer\Build-Installer.ps1
```

## Notes for deployment

- The installer is per-user by default (no admin rights); the setup wizard offers an all-users install.
- The wizard has no tenant picker: sign-in is the existing browser flow and the review runs against the
  organization of whichever account signs in.
- **Application Control / Smart App Control / WDAC** block unsigned executables. Code-sign
  `HolePuncher-Setup-*.exe` (and the bundled `opa_windows_amd64.exe` is publisher-built) with a certificate your
  organization trusts before rolling out to managed PCs.
- Endpoint protection may flag the hidden-console PowerShell launch or the bundled OPA binary; allow-list the
  install folder if needed.
