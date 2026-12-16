# Required logs

## Turn on the logs

1. Open the [Entra admin center](https://entra.microsoft.com) > **Entra ID** > **Monitoring & health** > **Diagnostic settings**. You need the Security Administrator role.
2. Add a setting, select the categories below and send them to your Log Analytics workspace.
3. Wait about 15 minutes. Past events are not backfilled.

**The queries need only these three categories.** Files, Teams, email, user posture and app credentials come from the [log collector](../collector) instead.

| Category | Table | License |
| --- | --- | --- |
| SignInLogs | SigninLogs | Entra ID P1 or P2 |
| NonInteractiveUserSignInLogs | AADNonInteractiveUserSignInLogs | Entra ID P1 or P2 |
| AuditLogs | AuditLogs | None |

## Check your data

Run this in your workspace > **Logs**:

```kusto
union withsource=LogTable isfuzzy=true
    SigninLogs, AADNonInteractiveUserSignInLogs, AuditLogs
| where TimeGenerated > ago(30d)
| summarize Records=count(), Oldest=min(TimeGenerated), Newest=max(TimeGenerated) by LogTable
```

A table missing from the result has no data from the last 30 days.

## Other categories

Used by other scenarios in the [catalog](scenario-catalog.md).

| Category | Table | Covers | License |
| --- | --- | --- | --- |
| RiskyUsers | AADRiskyUsers | Current state of risky users | P2 |
| UserRiskEvents | AADUserRiskEvents | Individual risk detections | P2 |
| ServicePrincipalSignInLogs | AADServicePrincipalSignInLogs | App and service principal sign-ins | P1 or P2 |
| ManagedIdentitySignInLogs | AADManagedIdentitySignInLogs | Managed identity sign-ins | P1 or P2 |
| RiskyServicePrincipals, ServicePrincipalRiskEvents | AADRiskyServicePrincipals, AADServicePrincipalRiskEvents | Risky app identities | Workload ID Premium |
| ProvisioningLogs | AADProvisioningLogs | Account provisioning to and from apps | P1 or P2 |
| MicrosoftGraphActivityLogs | MicrosoftGraphActivityLogs | Calls to Microsoft Graph | P1 or P2 |
| ADFSSignInLogs | ADFSSignInLogs | AD FS sign-ins | P1 or P2 |

If you use Microsoft Sentinel, its Microsoft 365 connector also provides file downloads and mailbox events in the OfficeActivity table.

## Good to know

- **Cost:** non-interactive sign-ins and Graph activity usually produce the most data. Check the `Usage` table after a week.
- **Column types:** in AADNonInteractiveUserSignInLogs, columns such as LocationDetails and DeviceDetail are text. Use `parse_json()` first.

Sources: [log categories](https://learn.microsoft.com/en-us/entra/identity/monitoring-health/concept-diagnostic-settings-logs-options), [risk data export](https://learn.microsoft.com/en-us/entra/id-protection/howto-export-risk-data)
