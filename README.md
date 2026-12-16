# Entra analytics

Ready-to-use KQL queries, two Azure Workbooks and a log collector for checking Microsoft Entra ID and Microsoft 365 in Log Analytics.

| I want to... | Go to |
| --- | --- |
| Do a daily, weekly or monthly check | [Monitoring checklist](docs/monitoring-checklist.md) |
| Run a single query | [Queries](queries) |
| Deploy a workbook | [Templates](templates) |
| Add files, Teams, email and user posture | [Log collector](collector) |
| Check which logs I need | [Required logs](docs/required-logs.md) |
| See what else can be monitored | [Scenario catalog](docs/scenario-catalog.md) |

## Quick start

1. **Check your data.** You need Entra ID logs in a Log Analytics workspace. See [Required logs](docs/required-logs.md).
2. **Try a query.** Open your workspace > **Logs**, paste [ACCOUNT-08](queries/ACCOUNT-08-new-users-and-groups.kql) and select **Run**. It lists new users and groups, newest first.
3. **Deploy a workbook.** You can use both.

   | Workbook | Use it to | Deploy |
   | --- | --- | --- |
   | Entra Analytics | See what happened with accounts, changes and places, and investigate one user, group or service principal | [![Deploy to Azure](https://aka.ms/deploytoazurebutton)](https://portal.azure.com/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2Fkasaj%2FEntra-analytics%2Fmain%2Ftemplates%2Fentra-analytics%2Fazuredeploy.json) |
   | Entra ID and Microsoft 365 overview | Work through the [monitoring checklist](docs/monitoring-checklist.md) topic by topic | [![Deploy to Azure](https://aka.ms/deploytoazurebutton)](https://portal.azure.com/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2Fkasaj%2FEntra-analytics%2Fmain%2Ftemplates%2Fentra-overview%2Fazuredeploy.json) |

### Deploy a workbook manually

Use this if you cannot use the button. You only need the Azure portal.

1. Open the workbook file and copy all of its content: [Entra Analytics](templates/entra-analytics/workbook.json) or [Entra ID and Microsoft 365 overview](templates/entra-overview/workbook.json). The **Copy raw file** button on GitHub does this.
2. In the Azure portal, open your Log Analytics workspace > **Workbooks** > **New**.
3. Open the **Advanced Editor** (`</>`).
4. On the **Gallery Template** tab, replace everything with the content you copied.
5. Select **Apply**, then save the workbook. Choose a name and a resource group.

For the Azure CLI and updates, see [Templates](templates/README.md). The [log collector](collector/README.md) is optional and has its own steps.

## Test status

| Item | Synthetic data | Real events |
| --- | --- | --- |
| OVERVIEW-01, 02, 03, USER-01 | Passed | Entra ID logs only |
| INSIGHTS-01 to 12 | Passed | Entra ID logs only, the rest with sample records |
| ACCOUNT-04, ACCOUNT-08, ACCOUNT-09, ADMIN-05, ADMIN-08, APP-06, AUTH-08, AUTH-09, AUTH-10, CA-02, GROUP-01, GUEST-01, LICENSE-01, OBJECT-01, SIGNIN-01 | Passed | Passed |
| ACCOUNT-06, ADMIN-01, ADMIN-06, AUTH-02, DEVICE-01 | Passed | Not yet |
| All queries marked **[C]** | Passed | Not yet |
| Log collector | Passed | Local dry run of AppCredentials, Users and MfaMethods only |

## Contributing

Never commit query results, user names, IP addresses, or tenant, subscription or workspace IDs.

## License

[MIT](LICENSE)
