; Inno Setup script for Hole Puncher for Microsoft 365
; Build with installer\Build-Installer.ps1 (passes AppVersion and the repo paths).

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#define AppName "Hole Puncher for Microsoft 365"
#define RepoRoot ".."

[Setup]
AppId={{6B0F7D52-3C0B-4C5E-9B5B-2E7C1D8A4F11}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=Hole Puncher for Microsoft 365
VersionInfoVersion={#AppVersion}.0
VersionInfoProductName={#AppName}
VersionInfoProductVersion={#AppVersion}
VersionInfoCompany=Hole Puncher for Microsoft 365
VersionInfoDescription={#AppName} installer
DefaultDirName={autopf}\HolePuncher
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
OutputDir=Output
OutputBaseFilename=HolePuncher-Setup-{#AppVersion}
Compression=lzma2
SolidCompression=yes
; Per-user by default (no admin rights needed); the wizard offers an all-users install.
PrivilegesRequired=lowest
PrivilegesRequiredOverridesAllowed=dialog
ArchitecturesInstallIn64BitMode=x64compatible
WizardStyle=modern
SetupIconFile=HolePuncher.ico
UninstallDisplayIcon={app}\gui\HolePuncher.ico
UninstallDisplayName={#AppName}
LicenseFile={#RepoRoot}\LICENSE

[Files]
; Module (scan logic, baselines, report templates) - test suites are not shipped
Source: "{#RepoRoot}\PowerShell\HolePuncher\*"; DestDir: "{app}\HolePuncher"; Excludes: "Testing\*"; Flags: recursesubdirs createallsubdirs ignoreversion
; Pinned, verified dependencies (built by Build-Vendor.ps1)
Source: "{#RepoRoot}\vendor\*"; DestDir: "{app}\vendor"; Flags: recursesubdirs createallsubdirs ignoreversion
; GUI + environment/self-check
Source: "HolePuncher.Gui.ps1"; DestDir: "{app}\gui"; Flags: ignoreversion
Source: "HolePuncher.Environment.ps1"; DestDir: "{app}\gui"; Flags: ignoreversion
Source: "Test-Dependencies.ps1"; DestDir: "{app}\gui"; Flags: ignoreversion
Source: "HolePuncher.ico"; DestDir: "{app}\gui"; Flags: ignoreversion

[Icons]
; Windows PowerShell 5.1, STA (required by WPF), console hidden
Name: "{group}\{#AppName}"; Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; \
  Parameters: "-NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File ""{app}\gui\HolePuncher.Gui.ps1"""; \
  WorkingDir: "{app}"; IconFilename: "{app}\gui\HolePuncher.ico"; Flags: runminimized
Name: "{group}\Uninstall {#AppName}"; Filename: "{uninstallexe}"

[Run]
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; \
  Parameters: "-NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File ""{app}\gui\HolePuncher.Gui.ps1"""; \
  WorkingDir: "{app}"; Description: "Start {#AppName} now"; Flags: postinstall nowait skipifsilent runhidden

