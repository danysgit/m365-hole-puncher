# Install from PSGallery

Although HolePuncher can be [downloaded from GitHub](github.md), the recommended way to install it is from PSGallery. To install the latest version of HolePuncher, open a PowerShell 5 terminal and run the following commands:

```powershell
# Install HolePuncher
Install-Module -Name HolePuncher
```

> **Note**: PowerShell 5 is required because some of the SharePoint modules are incompatible with PowerShell 7.  This may be fixed in a future version.

To install a specific version of HolePuncher, use the `-RequiredVersion` parameter:

```powershell
# Install HolePuncher 2.0.0
Install-Module -Name HolePuncher `
  -RequiredVersion 2.0.0
```

The set of published versions can be found on [PSGallery](https://www.powershellgallery.com/packages/HolePuncher/).

Once PowerShell is installed, the required [dependencies](../prerequisites/dependencies.md) can be installed.
