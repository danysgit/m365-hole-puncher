# Microsoft Graph

HolePuncher uses Graph to assess Entra ID and Sharepoint, and one of the following errors can be thrown:

## Infinite Entra ID Signin Loop

Sometimes the Entra ID sign-in prompt will get stuck in a loop when using interactive mode. Close the current PowerShell session to clear HolePuncher's in-memory account and token cache, then run HolePuncher again.

## Key not valid for use in specified state.

This error can be seen when running HolePuncher. It is due to a [bug](https://github.com/microsoftgraph/msgraph-sdk-powershell/issues/554) in the Microsoft Authentication Library. The workaround is to delete broken configuration information by running this command:

```powershell
# Delete folder with Graph tokens and configuration info.
rm -r C:\Users\johndoe\.graph
```

After deleting the `.graph` folder in your home directory, re-run HolePuncher, and the error should disappear.

## Could not load a Microsoft.Identity.Client assembly

This indicates that another module loaded an incompatible MSAL assembly before HolePuncher, or that a bundled file failed validation. Start a new Windows PowerShell session and import HolePuncher before other Microsoft 365 modules. If the error continues, reinstall HolePuncher so the signed dependency files and lock manifest are restored.
