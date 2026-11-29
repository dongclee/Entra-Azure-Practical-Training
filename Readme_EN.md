# Microsoft Entra ID + Azure Practical Demo Launcher

**A menu-driven PowerShell training lab for Microsoft Entra ID and Azure**  
Version: **v2.5.9.2 Final** · Language: **English** · 

> **Training and testing only.** This launcher creates, changes, and deletes real objects in a Microsoft Entra tenant and Azure subscription. Use an isolated lab, not a production tenant.

<img width="1536" height="1024" alt="Entra-Azure-Practical-Training" src="https://github.com/user-attachments/assets/15fb7ce9-c196-4e3e-8da5-2fce92fca6a4" />

## Overview

This project brings identity administration, authentication policies, device scenarios, privileged access, application assignment, Azure role-based access control (RBAC), Key Vault, and cost management into one interactive PowerShell launcher. Each menu provides console output and guidance for checking results in the Azure portal and Microsoft Entra admin center.

**Learning objectives**
- Understand tenant, user, group, license, and subscription boundaries.
- Explore multifactor authentication (MFA) and Conditional Access evaluation.
- Inspect self-service password reset (SSPR) readiness.
- Compare Windows 11 Azure VM sign-in extensions and Entra device status.
- Practice Privileged Identity Management (PIM) eligible role assignment.
- Examine App Registrations, Enterprise Applications, app roles, and App Service authentication.
- Explore Key Vault, managed identities, private endpoints, and Azure RBAC.
- Query costs, create an educational budget, and review cleanup operations.

## Prerequisites

| Area | Requirement |
|---|---|
| PowerShell | Windows PowerShell 5.1 or PowerShell 7.x; a Windows lab is recommended |
| Microsoft Entra | Lab tenant, appropriate admin roles and Graph consent for user/group/app/CA/PIM operations |
| Azure | Enabled subscription and permissions to create, assign roles to, query, and delete resources |
| Licensing | Verify feature-specific entitlements, such as Entra ID P1 for Conditional Access and P2 or Entra ID Governance for PIM |
| Modules | Az.Accounts, Az.Resources, Az.Compute, Az.Network, Az.KeyVault, Az.PrivateDns, Az.Websites, Microsoft.Graph.Authentication |
| Cost | Charges may apply for Windows 11 VMs, public IPs, App Service, Key Vault, private endpoints, and related resources |

The launcher can prompt to install missing PowerShell modules for the current user. Its Microsoft Graph delegated scopes include `User.ReadWrite.All`, `Group.ReadWrite.All`, `Application.ReadWrite.All`, `AppRoleAssignment.ReadWrite.All`, `Directory.Read.All`, `Policy.ReadWrite.ConditionalAccess`, `RoleManagement.ReadWrite.Directory`, `AuditLog.Read.All`, and `Organization.Read.All`. Consent and execution depend on tenant policy and administrator privileges.

## Quick start

1. Download the launcher and save it with a `.ps1` extension. If distributed as `.ps1.txt`, **rename the file** first.
2. Open PowerShell in the directory containing the script.
3. Replace the example tenant, subscription, and domain values with your own lab values.

```powershell
$Launcher = '.\Entra-Azure-Practical-Demo-Launcher-v2.5.9.2-Final_Github.ps1'
& $Launcher -TenantId '<YOUR-TENANT-ID>' -SubscriptionId '<YOUR-SUBSCRIPTION-ID>' -UserDomain 'contoso.onmicrosoft.com' -Location 'koreacentral' -DemoPrefix 'kt-entra-demo'
```

4. Select menu `1` for prerequisites and menu `2` to sign in to Azure and Microsoft Graph.
5. Use menu `4` to inspect the tenant, subscription, and licensing before proceeding.

> Values in angle brackets are placeholders. `contoso.onmicrosoft.com` is an example domain. An existing state file can cause earlier resources to be reused; verify the tenant, subscription, and resource group before running any changes.

## Menu reference

| Menu | Scenario | What to verify |
|---|---|---|
| 1 | Prerequisites | PowerShell, modules, environment |
| 2 | Azure + Microsoft Graph sign-in | Tenant and subscription context |
| 3 | State Refresh | Rediscovery of previous demo objects |
| 4 | Tenant, users, subscription, licenses | Identity vs resource boundaries |
| 5 | Three test users and groups | Allowed, Denied, PIM Operator identities |
| 6 | MFA + Conditional Access | **Report-only** policy, What If, sign-in logs |
| 7 | Three Windows 11 VMs | Shared VNet/subnet, AADLoginForWindows, VM login role |
| 8 | SSPR | Pilot group, registration report, manual portal configuration |
| 81 | Legacy single Windows 11 VM | Optional, separate from the three-VM path |
| 9 | Device registration/join | Entra Devices and `dsregcmd /status` |
| 10 | PIM | User Administrator eligible/active/pending states |
| 11 | App Service + Enterprise Application | Registration, Easy Auth, User.Read, admin consent |
| 12 | Application ALLOW/DENY | **Assignment-model check**, not an automated live sign-in test |
| 13 | Key Vault | Azure RBAC, secrets, and optionally private endpoint + managed identity |
| 14 | Azure RBAC scopes | Entra roles versus Azure RBAC |
| 15 | Cost Management | Month-to-date cost, USD 10 monthly lab budget, 80% alert |
| 89 | Cleanup Preview | Review deletion targets without deleting them |
| 90 | Cleanup | Attempt deletion after explicit confirmation |
| 0 | Exit | Close launcher |

**Suggested lab sequence:** `1 → 2 → 4 → 5 → 6 → 7 → 8 → 9 → 10 → 11 → 12 → 13 → 14 → 15 → 89 → 90`. Menu `81` is an optional legacy path. The private endpoint path in menu 13 depends on the `win11allow` VM and shared VNet created by menu 7.

## Important implementation details

- **Conditional Access:** Menu 6 creates an MFA policy with `enabledForReportingButNotEnforced`; it does not enforce MFA.
- **SSPR:** Menu 8 reads registration information and provides portal instructions. Selecting the SSPR policy scope is a manual portal step.
- **PIM:** Menu 10 checks existing active, eligible, and pending states before attempting an eligible assignment request. Activation is a separate action.
- **Application access:** A PASS in menu 12 compares app-role assignment state; it does not prove browser sign-in success or failure.
- **Key Vault:** Menu 13 branches based on Public Network Access and may use a private endpoint plus VM managed identity. Results depend on network, policy, and permission prerequisites.
- **Budgets:** Azure budgets alert; they do not automatically stop resources or cap spending.

## State, logs, and cleanup

The launcher writes `KT-Entra-Demo-State.json` and timestamped `KT-Entra-Demo-*.log` files next to the script. These can contain tenant, subscription, account, and resource identifiers and **must not be committed**. The design avoids writing passwords and Key Vault secret values to the state file.

- `3`: Rediscover existing demo objects. Recovery is not guaranteed to be complete; back up the state file before using it.
- `89`: Preview deletion targets without changing them.
- `90`: After entering `YES`, attempt deletion of state-tracked users, groups, app objects, Conditional Access policy, PIM eligibility, budget, and demo resource group.
- Some Graph deletion failures are logged as warnings, while the state file can still be archived as `.deleted-...`. **A cleanup-complete message does not prove zero remaining objects.** Verify in both portals.

Suggested `.gitignore`:

```gitignore
KT-Entra-Demo-State.json
KT-Entra-Demo-State.json.deleted-*
KT-Entra-Demo-*.log
*.secret
*.pfx
```

## Public release notes and limitations

1. Scan the **entire source**, including the `.NOTES` header, for real tenant IDs, UPNs, subscription IDs, customer names, and environment identifiers before publishing.
2. `kt-entra-demo` and `KT Demo` are currently hard-coded in several places. Changing `-DemoPrefix` does not rename every reference.
3. Menu 3 may rebuild user state with keys different from the original `allow`/`deny`/`pim` keys. Verify recovered IDs before continuing.
4. Menu 11 may reuse an existing Web App from the same resource group. Run only in a dedicated lab resource group.
5. Some creation menus, including 5 and 6, can create duplicate objects when rerun. End-to-end idempotency is not guaranteed.
6. VM image availability, regional quotas, licensing, consent, and organizational policy may prevent some scenarios from completing.
7. Never publish real customer data, screenshots, state files, logs, or credentials.

## Scope and disclaimer

This is a learning sample, not a production automation product. The documentation is based on a **static review of the supplied v2.5.9.2 Final source**, not on a fresh end-to-end execution in every Azure environment. Successful execution and complete cleanup are not guaranteed. This is not an official Microsoft product or support tool. The repository owner should select and add a license file separately.

---

**Language:** [한국어](README.md) · **Technologies:** PowerShell · Microsoft Graph · Azure PowerShell · Microsoft Entra ID · Azure
