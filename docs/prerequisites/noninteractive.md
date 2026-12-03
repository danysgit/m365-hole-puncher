# Non-interactive Permissions

Running HolePuncher in a non-interactive (automated) fashion requires an application with a service principal identity that has been assigned various permissions and roles, depending upon which M365 products are being tested, and associated with a certificate.

> [!NOTE]
> While there are many ways to authenticate with a service principal, HolePuncher only authenticates via a certificate identified by its certificate thumbprint.<br>

## Overview

The table below lists the minimum permissions and roles required for HolePuncher to read configuration data for each supported product.

> [!IMPORTANT]
> Permissions that have "write" privileges are included in the [Power Platform](https://learn.microsoft.com/en-us/power-platform/admin/powershell-create-service-principal#limitations-of-service-principals) and [SharePoint](https://learn.microsoft.com/en-us/graph/permissions-selected-overview?tabs=http#what-permissions-do-i-need-to-manage-permissions) permissions list below. Those permissions are the minimum required by HolePuncher to be able to read admin center configurations for those two services and is a limitation of the underlying APIs of these services.<br> HolePuncher itself **never uses these write privileges** for its assessments.

| Product                 | API Permissions                                 | Role          | API Name                              | API APPID                             |
| ----------------------- | ----------------------------------------------- | ------------- | ------------------------------------- | ------------------------------------- |
| Entra ID                | Directory.Read.All                              |               | Microsoft.Graph                       | 00000003-0000-0000-c000-000000000000  |
|                         | Policy.Read.All                                 |               |                                       |                                       |
|                         | PrivilegedAccess.Read.AzureADGroup              |               |                                       |                                       |
|                         | PrivilegedEligibilitySchedule.Read.AzureADGroup |               |                                       |                                       |
|                         | RoleManagement.Read.Directory                   |               |                                       |                                       |
|                         | RoleManagementPolicy.Read.AzureADGroup          |               |                                       |                                       |
|                         | User.Read.All                                   |               |                                       |                                       |
| Security Suite          | Exchange.ManageAsApp                            | Global Reader | Office 365 Exchange Online            | 00000002-0000-0ff1-ce00-000000000000  |
| Exchange Online         | Exchange.ManageAsApp                            | Global Reader | Office 365 Exchange Online            | 00000002-0000-0ff1-ce00-000000000000  |
| Power BI                | Tenant setting required <sup>2</sup>            |               |                                       |                                       |
| Power Platform          | Registration required <sup>1</sup>                                     |               |                                       |                                       |
| SharePoint Online       | Sites.FullControl.All                           |               | SharePoint                            | 00000003-0000-0ff1-ce00-000000000000  |
| Microsoft Teams         |                                                 | Global Reader |                                       |                                       |

> [!NOTE]
> Power Platform service principals require an additional one-time registration step via interactive login, detailed in [this section](#power-platform-registration).<sup>1</sup><br>
> Power BI does **not** require any API permissions on the App Registration. Instead, it requires a Power BI Admin portal tenant setting, detailed in [this section](#power-bi-tenant-setting). Adding `Tenant.Read.All` to the App Registration will cause errors (HTTP 500).<sup>2</sup>

## Service Principal Setup

HolePuncher supports two setup approaches:
- **Automated**: Custom PowerShell functions handle all configuration automatically
- **Manual**: You configure permissions, certificates, and roles yourself

### 1. Automated Setup (Recommended)
> [!NOTE]
> The custom PowerShell functions were **created exclusively for HolePuncher**. They configure service principals with the exact permissions and roles needed for HolePuncher assessments.

**Get started with automated setup:**
- [Service Principal Workflows](serviceprincipal-workflows.md#initial-setup-workflow) - Step-by-step guide
- [Service Principal Troubleshooting](serviceprincipal-troubleshooting.md) - Solutions to common issues

---

### 2. Manual Setup (Alternative)

#### Step 1: Create the Service Principal

Microsoft provides documentation for manual service principal creation:
* [Create a service principal](https://learn.microsoft.com/en-us/entra/identity-platform/howto-create-service-principal-portal) in the Microsoft Entra admin center.

#### Step 2: Assign Permissions

Assign the API permissions and roles listed in the [table above](#overview) based on which products you plan to assess.

> [!IMPORTANT]
> Ensure you grant admin consent for all API permissions after adding them.

#### Step 3: Configure Certificate Authentication
> [!IMPORTANT]
> Certificates must be stored in `Cert:\CurrentUser\My` due to Power Platform requirements.

1. Generate a certificate or use an existing one
   ```powershell
    # Example: Create a self-signed certificate for HolePuncher
    $cert = New-SelfSignedCertificate -Subject "CN=HolePuncher-$(Get-Date -Format 'yyyyMMdd')" -CertStoreLocation "Cert:\CurrentUser\My" -KeyExportPolicy Exportable -KeyLength 2048 -NotAfter (Get-Date).AddDays(180)
    ```
2. [Associate the certificate with the service principal](https://learn.microsoft.com/en-us/entra/identity-platform/howto-create-service-principal-portal#option-2-testing-only-create-and-upload-a-self-signed-certificate)
3. Get the certificate thumbprint:
   ```powershell
   # List certificates in the correct location
   Get-ChildItem Cert:\CurrentUser\My | Where-Object {$_.Subject -like "*HolePuncher*"} | Select-Object Thumbprint,Subject,NotBefore,NotAfter
   ```

#### Step 4: Note Required Values

Save these values for running HolePuncher:
- **Application (client) ID**
- **Certificate thumbprint**

Continue to the [Power Platform Registration](#power-platform-registration) section below if you're assessing Power Platform.

## Power BI Tenant Setting

The Power BI Admin portal must be configured to allow service principal access before HolePuncher can retrieve Power BI settings.

> [!WARNING]
> Do **not** add the `Tenant.Read.All` permission from the Power BI Service API to the App Registration. This permission conflicts with the tenant setting approach and will result in HTTP 500 errors. The security group and tenant setting described below is the only required configuration.

> [!IMPORTANT]
> Power BI does not allow adding service principals directly to this setting — the SP must be a member of a security group, and that group must be added to the setting.

### Step 1: Create a Security Group

Create a plain security group in Entra ID (without role assignment) and add the service principal as a member.

### Step 2: Enable Read-Only Admin API Access

In the **Power BI Admin portal**:
1. Navigate to **Tenant settings** → **Admin API settings**
2. Enable **"Service principals can access read-only admin APIs"**
3. Under **Apply to**, select **Specific security groups** and add the security group from Step 1

> [!NOTE]
> This setting only supports "Specific security groups" — the "Entire organization" option is not available.

### Step 3: Verify Access

After enabling the setting, confirm the SP can reach the API:

```powershell
Invoke-SCuBA -ProductNames powerbi -AppID <app-id> -CertificateThumbprint <thumbprint> -Organization <tenant>.onmicrosoft.com
```

## Power Platform Registration

> [!NOTE]
> This section applies to **manual setup methods**. Power Platform requires an additional one-time registration step regardless of how you created your service principal.<br>
> If you used the automated setup, you can skip to the verification step at the end of this section [Verify Registration](#step-3-verify-registration).

The Service Principal must be registered with Power Platform using interactive authentication **before** running HolePuncher. This is a [limitation of Power Platform service principals](https://learn.microsoft.com/en-us/power-platform/admin/powershell-create-service-principal#limitations-of-service-principals).

### Registration Steps

#### Step 1: Interactive Login

```powershell
# Login interactively with a Power Platform admin account
Add-PowerAppsAccount -Endpoint prod -TenantID "your-tenant-id"
```

#### Step 2: Register the Service Principal

```powershell
# Register the service principal with Power Platform admin permissions
New-PowerAppManagementApp -ApplicationId "your-app-id"
```

> [!IMPORTANT]
> - Replace `your-app-id` with your actual Application ID
> - This command requires **Power Platform Administrator** or **Global Administrator** role
> - This registration only needs to be done once per service principal

#### Step 3: Verify Registration

After registration, verify Power Platform permissions:

```powershell
# Should return your AppID under 'applicationId'
Get-PowerAppManagementApp -ApplicationId "your-app-id"
```
