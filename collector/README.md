# Log collector

A small app that collects data missing from Entra ID logs and sends it to your Log Analytics workspace. It runs on a schedule in Azure Automation and has no user interface. View the data in the workbook [jz-EntraOverview](../templates/jz-EntraOverview) or with the [queries](../queries).

| Source | What it collects | Table | Schedule | Default |
| --- | --- | --- | --- | --- |
| AppCredentials | Expiry dates of app registration secrets and certificates | EntraAppCredentials_CL | Daily | On |
| Users | Last sign-in, MFA registration, admin and license flags of each user | EntraUsers_CL | Daily | On |
| MfaMethods | Type, registration date and last use of each MFA method | EntraMfaMethods_CL | Daily | Off |
| M365Audit | Selected SharePoint, OneDrive, Exchange, Teams and alert events | M365Audit_CL | Hourly | On |
| MessageTrace | Email sender, recipient and delivery status | MessageTrace_CL | Hourly | Off |

It never collects secret values, file contents, or email subjects and bodies. Inbox rules are stored with their settings, which can include words the rule searches for. It signs in with a managed identity, so there is no password to store.

> User details, audit events and message trace are personal data. Check your privacy rules before you turn them on.

## Try it locally first

This prints app credentials and users without sending anything. You need PowerShell 7 and the Azure CLI.

```bash
az login
pwsh collector/Collect-Logs.ps1 -Sources AppCredentials,Users -DryRun
```

The other two sources need permissions that only the deployed collector has.

## Deploy

**You need:** Owner on the resource group that contains your workspace, and Privileged Role Administrator or Global Administrator in Entra ID for step 2. For M365Audit, [auditing must be on](https://learn.microsoft.com/en-us/purview/audit-log-enable-disable).

**1. Deploy the resources.** Replace the two example values:

```bash
RG=my-resource-group
WORKSPACE=my-workspace

az deployment group create -g $RG -n log-collector -f collector/main.bicep -p workspaceName=$WORKSPACE
```

To add message trace, append `collectMessageTrace=true`. To add MFA methods, append `collectMfaMethods=true`. To leave a source out, append `collectUsers=false` or `collectM365Audit=false`.

**2. Grant read-only permissions.** Use the same sources as in step 1:

```bash
PRINCIPAL_ID=$(az deployment group show -g $RG -n log-collector --query properties.outputs.collectorPrincipalId.value -o tsv)

pwsh -Command "./collector/Grant-Permissions.ps1 -PrincipalId $PRINCIPAL_ID -Sources AppCredentials,Users,M365Audit"
```

| Source | Permission |
| --- | --- |
| AppCredentials | Microsoft Graph, Application.Read.All |
| Users | Microsoft Graph, User.Read.All and AuditLog.Read.All. The last sign-in date needs Entra ID P1. |
| MfaMethods | Microsoft Graph, UserAuthenticationMethod.Read.All and AuditLog.Read.All |
| M365Audit | Office 365 Management APIs, ActivityFeed.Read |
| MessageTrace | Microsoft Graph, ExchangeMessageTrace.Read.All |

**3. Check that it works.** The first run starts about an hour after deployment. To run it now, open the Automation account > **Runbooks** > **Collect-Logs** > **Start**, then check the job output.

M365Audit takes longer: the first run only turns on the feeds, and the first data can take up to 12 hours.

## Why MFA methods are off by default

The permission UserAuthenticationMethod.Read.All also lets the collector read phone numbers. The script does not store phone numbers or email addresses, but decide whether you want to grant it. It also makes one request per user, so it can run long in a large tenant.

Without it, [USR-21](../queries/users/USR-21-mfa-registrations.kql) still shows registrations from the audit log.

## Choose which events to collect

M365Audit stores only the operations listed in `$auditOperations` in [Collect-Logs.ps1](Collect-Logs.ps1). Add or remove names from the [list of audit activities](https://learn.microsoft.com/en-us/purview/audit-log-activities). To use your own version, host the script and pass its address in `runbookUri`.

## Update

Run step 1 again with `firstDeployment=false`. This keeps the schedules and continues where the last run ended.

## Remove

Delete the Automation account `entra-log-collector` and the data collection rule `entra-log-collector-dcr`. Collected data stays in the workspace until its retention ends.

## Cost

You pay for Log Analytics ingestion of the collected records and for Automation job minutes above the monthly free amount. M365Audit can be large in big organizations because of file downloads, so check the `Usage` table after a week.

## Use your own app registration (optional)

To test the collector locally with an app registration instead of the managed identity, let the script set its permissions. Run the preview first:

```powershell
./Configure-App.ps1 -AppId <client ID> -TenantId <tenant ID> -SingleTenant -WhatIf
```

Run it again without `-WhatIf` to apply the changes. The script removes every application permission that the collector does not use, so do not run it on an app that has another purpose.

## Fix common errors

| Error | Cause and fix |
| --- | --- |
| M365Audit: `Tenant ... does not exist` | Auditing is off in Microsoft 365. [Turn it on](https://learn.microsoft.com/en-us/purview/audit-log-enable-disable), wait up to 60 minutes and run the collector again. It is off by default with Microsoft 365 Business licenses. |
| `Set-AdminAuditLogConfig` asks for `Enable-OrganizationCustomization` | Run that command once, then try again later. It can take several hours before Exchange accepts the change. |
| M365Audit: `AF10001` | The `ActivityFeed.Read` permission is missing or not active yet. It belongs to Office 365 Management APIs, not to Microsoft Graph. |
| MessageTrace: `Service principal-less Authentication failed` | Microsoft is still preparing the message trace service in your tenant. Try again in a few hours. |
