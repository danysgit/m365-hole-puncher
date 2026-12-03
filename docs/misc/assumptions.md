# Assumptions

## M365 Product License Assumption

HolePuncher has been tested against tenants that have an M365 E3 and E5 license bundle. It may still function for tenants that do not have one of these bundles.

Some of the policy checks in the baselines rely on the following licenses, which are included by default in M365 E5:
* Microsoft Entra ID P2
* Microsoft Defender for Office 365 Plan 1 or 2

All controls that require a license beyond E3 note the required license in its respective "License Requirements" section. In almost all cases, the requirement for controls that require an additional license can be met using a third-party service. In order to prevent HolePuncher from reporting failures for any controls you implement using a third-party service, you will need to document that you use a third-party service by configuring HolePuncher to omit the relevant controls. See [Omit Policies](https://github.com/danysgit/m365-hole-puncher/blob/main/docs/configuration/configuration.md#omit-policies) for more details.
