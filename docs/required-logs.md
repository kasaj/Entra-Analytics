# Required logs

The workbooks and the queries read Entra ID logs from a Log Analytics workspace in Azure. Entra ID does not send them there by itself, so you set it up once. The [manual report](../manual-report) does not need any of this.

## 1. Create a workspace

Skip this if you already have a workspace for security logs. You need an Azure subscription and the role Contributor or Log Analytics Contributor on the resource group.

1. In the [Azure portal](https://portal.azure.com), open **Log Analytics workspaces** > **Create**.
2. Choose a subscription and a resource group, type a name and choose a region. The logs are stored in this region.
3. Select **Review + Create** > **Create**.

An empty workspace costs nothing. Azure charges for the data that arrives, see [prices](https://azure.microsoft.com/pricing/details/monitor/). By default, logs are kept for 30 days. To change it, open the workspace > **Usage and estimated costs** > **Data Retention**.

## 2. Turn on the logs

You need the role Security Administrator in Entra ID.

1. Open the [Entra admin center](https://entra.microsoft.com) > **Entra ID** > **Monitoring & health** > **Diagnostic settings** > **Add diagnostic setting**.
2. Type a name and select the categories from the table below.
3. Select **Send to Log Analytics workspace**, choose your workspace and select **Save**.
4. Wait. The first records can take up to 90 minutes. Events from before this moment are not added.

**Start with the first three categories.** Without them most lists are empty. Files, Teams, email, inventory of users and app secrets come from the [log collector](../collector) instead.

| Category | Table | Used for | License |
| --- | --- | --- | --- |
| SignInLogs | SigninLogs | Users, Locations, most rules | Entra ID P1 or P2 |
| NonInteractiveUserSignInLogs | AADNonInteractiveUserSignInLogs | IP addresses, password rules, user lists in Insights | Entra ID P1 or P2 |
| AuditLogs | AuditLogs | Changes, Apps, MFA and passwords | None |
| ServicePrincipalSignInLogs | AADServicePrincipalSignInLogs | Apps, app rules | Entra ID P1 or P2 |
| ManagedIdentitySignInLogs | AADManagedIdentitySignInLogs | Apps | Entra ID P1 or P2 |
| UserRiskEvents | AADUserRiskEvents | Risks of users | P2 for full details. With P1, records arrive but the risk level is hidden. |
| RiskyUsers | AADRiskyUsers | Shown in the log check only | Same as above |
| RiskyServicePrincipals | AADRiskyServicePrincipals | Risky apps | Workload ID Premium |
| RiskyAgents | AADRiskyAgents | Risky AI agents | See Microsoft documentation |
| MicrosoftGraphActivityLogs | MicrosoftGraphActivityLogs | Calls to Microsoft Graph | Entra ID P1 or P2 |

## 3. Check your data

Run [OVR-01](../queries/overview/OVR-01-log-health.kql) in your workspace > **Logs**, or open the last list on the Overview tab.

| Status | Meaning |
| --- | --- |
| OK | New records arrive |
| Quiet | No new records for longer than usual. Normal at night or in a small organization. |
| Few events | This log can be quiet for days |
| No data | Nothing in the last 30 days: either nothing happened, or the log is not collected |

## How much history you need

- **Comparing with the period before** needs twice the time range. For 7 days, keep at least 14 days.
- **Rules about new countries and addresses** need 7 days of logs before the time range. They look back 30 days at most.
- With 30 days of retention, use a time range of 14 days or less for these rules.

If you use Microsoft Sentinel, its Microsoft 365 connector also provides file downloads and mailbox events in the OfficeActivity table.

## Good to know

- **Cost:** non-interactive sign-ins and Graph activity usually produce the most data. Check the `Usage` table after a week.
- **Column types:** in AADNonInteractiveUserSignInLogs, columns such as LocationDetails and DeviceDetail are text. Use `parse_json()` first.

Sources: [log categories](https://learn.microsoft.com/en-us/entra/identity/monitoring-health/concept-diagnostic-settings-logs-options), [risk data export](https://learn.microsoft.com/en-us/entra/id-protection/howto-export-risk-data), [create a workspace](https://learn.microsoft.com/azure/azure-monitor/logs/quick-create-workspace), [diagnostic settings](https://learn.microsoft.com/azure/azure-monitor/data-collection/diagnostic-settings)
