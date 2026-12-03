# Uninstall

To uninstall HolePuncher, follow these steps:

* Run the `UninstallModules.ps1` script in the `utils` folder to remove the modules that were installed.

```powershell
# Uninstall modules
.\UninstallModules.ps1
```

* Uninstall HolePuncher itself.

```powershell
# Uninstall HolePuncher
Uninstall-Module -Name HolePuncher 
```

* Uninstall OPA by deleting the `.scubagear` folder in the user's home directory.

```powershell
# Delete .scubagear folder
Remove-Item C:\Users\johndoe\.scubagear
```

* If HolePuncher was [downloaded from GitHub](github.md), delete the HolePuncher folder that was extracted from the zip file.
