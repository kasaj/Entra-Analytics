# Entra analytics

Ready-to-use KQL queries, two Azure Workbooks and a log collector for checking Microsoft Entra ID and Microsoft 365 in Log Analytics.

| I want to... | Go to |
| --- | --- |
| See what is monitored | [What is monitored](#what-is-monitored) |
| Do a daily, weekly or monthly check | [Monitoring checklist](docs/monitoring-checklist.md) |
| Run a single query | [Queries](queries) |
| Deploy a workbook | [Templates](templates) |
| Add files, Teams, email and user posture | [Log collector](collector) |
| Check which logs I need | [Required logs](docs/required-logs.md) |
| See what else can be monitored | [Scenario catalog](docs/scenario-catalog.md) |

## Quick start

1. **Check your data.** You need Entra ID logs in a Log Analytics workspace. See [Required logs](docs/required-logs.md).
2. **Try a query.** Open your workspace > **Logs**, paste [ACCOUNT-08](queries/ACCOUNT-08-new-users-and-groups.kql) and select **Run**. It lists new users and groups, newest first.
3. **Deploy a workbook.** Start with Entra Analytics. The second one is optional. See [what is monitored](#what-is-monitored).

   | Workbook | Use it to | Deploy |
   | --- | --- | --- |
   | Entra Analytics | See what happened with accounts, changes and places, and investigate one user, group or service principal | [![Deploy to Azure](https://aka.ms/deploytoazurebutton)](https://portal.azure.com/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2Fkasaj%2FEntra-analytics%2Fmain%2Ftemplates%2Fentra-analytics%2Fazuredeploy.json) |
   | Entra ID and Microsoft 365 overview (optional) | Work through the [monitoring checklist](docs/monitoring-checklist.md) topic by topic | [![Deploy to Azure](https://aka.ms/deploytoazurebutton)](https://portal.azure.com/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2Fkasaj%2FEntra-analytics%2Fmain%2Ftemplates%2Fentra-overview%2Fazuredeploy.json) |

### Deploy a workbook manually

Use this if you cannot use the button. You only need the Azure portal.

1. Open the workbook file and copy all of its content: [Entra Analytics](templates/entra-analytics/workbook.json), or the optional [Entra ID and Microsoft 365 overview](templates/entra-overview/workbook.json). The **Copy raw file** button on GitHub does this.
2. In the Azure portal, open your Log Analytics workspace > **Workbooks** > **New**.
3. Open the **Advanced Editor** (`</>`).
4. On the **Gallery Template** tab, replace everything with the content you copied.
5. Select **Apply**, then save the workbook. Choose a name and a resource group.

For the Azure CLI and updates, see [Templates](templates/README.md). The [log collector](collector/README.md) is optional and has its own steps.

## What is monitored

**Entra Analytics** is the main workbook. Start with it. **Entra ID and Microsoft 365 overview** is an optional second workbook with one table per check. Use it for the [monitoring checklist](docs/monitoring-checklist.md), and for checks that Entra Analytics does not have, such as users without MFA, inactive accounts and expiring app secrets.

**[C]** needs the [log collector](collector). Everything else works with Entra ID logs only.

### Entra Analytics: Identity

What happened with accounts. Select a topic to see its accounts, then the records.

| What | What the number means |
| --- | --- |
| ⚠️ Unusual sign-ins | Sign-in attempts from two countries within an hour, or 5 or more failed sign-ins in an hour. Often a VPN. Ask the user. |
| ⚠️ Possible account takeover | A new MFA method within a day after an admin reset the password, or a user reported a sign-in as suspicious. Confirm with the user. |
| ✅ Users signed in | Different users with at least one successful interactive sign-in. Background sign-ins of apps are not counted. |
| 💤 Users who did not sign in **[C]** | Enabled accounts with no successful sign-in in this period. Consider disabling accounts that nobody uses. |
| ⛔ Users with failed sign-ins | Different users with at least one failed sign-in: wrong password, blocked by policy or disabled account. |
| ⏸️ Users asked for another step | Different users who had to do something more, for example MFA or a new password. Not an error by itself. |
| 🔓 Users signed in without MFA | Different users who signed in with a password or another single factor only. Aim for 0. |
| 🤖 Service principals signed in | Different apps and managed identities that signed in without a user. |
| 🔑 MFA registered or changed | New or changed MFA methods. An attacker also adds one after a takeover, so check unexpected ones. |
| 🗑️ MFA removed | Deleted MFA methods. Check that the user or the help desk did it. |
| 🔁 Password changed or reset | Password changes by users and resets by admins. |
| ➕ New users and groups | New user accounts and groups. |
| ➖ Deleted or disabled | Users or groups that were deleted, and accounts that were disabled. |
| ✉️ Guest invitations | Invitations sent to guests and invitations accepted. |

### Entra Analytics: Audit

What changed in the organization. Select a topic to see its events, then the records with who made the change.

| What | What the number means |
| --- | --- |
| ⚠️ Sign-in protection changed | Security defaults changed, or a Conditional Access policy deleted or no longer enabled. Confirm that it was planned. |
| ⚠️ Powerful access granted | A powerful admin role or app permission was given, for example Global Administrator or Mail.ReadWrite. Confirm who needs it. |
| ⚠️ Failed or denied changes | Changes that did not succeed, often because of missing rights. Many from one account can mean somebody is trying. |
| 🚦 Conditional Access and named locations | New, changed and deleted Conditional Access policies and named locations. |
| ⚙️ Tenant settings | Changes of settings for the whole organization: security defaults, domains, authentication methods, company settings. |
| 👑 Admin roles | Admin roles given or removed, including eligible roles in PIM. |
| 👥 Group membership | Members and owners added to groups or removed from them. |
| 🎫 Licenses | License changes for users and groups. One change can write several records. |
| 🧩 App registrations and permissions | New and deleted apps, permissions, consents, secrets and certificates. |
| 💻 Devices | Devices added or deleted, and recovery keys or local admin passwords that somebody read. |
| 📁 SharePoint and OneDrive **[C]** | File and sharing activity in SharePoint and OneDrive. |
| 📧 Email **[C]** | Mailbox and mail rule activity in Exchange. |
| 💬 Teams and other services **[C]** | Activity in Teams and other Microsoft 365 services. |

### Entra Analytics: Locations

Where events came from. Select a place to see its records.

| What | What it shows |
| --- | --- |
| Places | Country and city with successful and failed sign-ins, MFA and password changes, audit changes, accounts and IP addresses |
| Records of a place | Every event, with **Place found from**. Only sign-ins log a place. Others get it from a sign-in with the same IP address, or from the last sign-in of that person. |
| Map | The same places on a map, shown on request |

### Entra Analytics: Insights

Everything about one user, group or service principal. Select it in the list, or open it from another tab.

| Object | What it shows |
| --- | --- |
| User | Successful and failed sign-ins, countries, IP addresses, apps used, MFA methods, password changes, groups, roles, licenses, and changes made by the user |
| Group | Members and owners added or removed, licenses, and who made each change |
| Service principal | Its sign-ins and the services it uses, users who signed in to it, permissions added or removed, secrets and certificates, owners |

The lists show what happened in the selected time range, not the full current state.

### Entra ID and Microsoft 365 overview

| Tab | What it shows |
| --- | --- |
| Overview | All checks compared with the previous period, sign-ins over time, whether data still arrives, Microsoft 365 alerts **[C]** |
| Identity changes | Admin roles, Conditional Access and named locations, tenant settings, app permissions, new apps, new and deleted accounts, guests, groups, licenses, devices |
| Sign-ins | Failed sign-ins, password spray, several countries or IP addresses in one day, sign-ins without MFA, blocks by policy, MFA and password changes, methods used |
| Files and Teams **[C]** | File downloads and deletions, external sharing, changes in Teams |
| Email **[C]** | Inbox rules and forwarding, mailbox access, mail flow rules, message trace |
| Posture **[C]** | Users without MFA, registered MFA methods, inactive accounts, expiring app secrets and certificates |
| Investigate an account | Timeline of one user or app |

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
