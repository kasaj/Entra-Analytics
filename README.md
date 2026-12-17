# Entra analytics

**Who signed in, what changed, and does anything look like an attack?** Microsoft Entra ID records the answers, but they are spread over several logs. Entra analytics connects them and explains in simple English what they mean.

- **Find:** about 40 rules look for password attacks, account takeover, unusual places, risky admin changes and apps with too much access.
- **Understand:** go from a number to the user, app or IP address behind it, and see what else it did.
- **Fix:** every rule says what it means and what to do next.

The workbook and the report only read. Your data stays in your Azure subscription or on your computer. An optional [log collector](collector) adds files, Teams and email from Microsoft 365.

## Choose your way

Both ways use the same detection rules.

| | [Workbook](templates) | [Manual report](manual-report) |
| --- | --- | --- |
| **Best for** | Continuous monitoring | A one-time check, or an organization without Log Analytics |
| **You need** | An Azure subscription, and Entra ID logs in a Log Analytics workspace | PowerShell 7 and the role Security Reader. No Azure. |
| **Result** | An interactive workbook in Azure | An HTML file and CSV tables on your computer |
| **Time covered** | As long as the workspace keeps the logs | The last 24 hours, or up to 30 days |
| **Current state** (admins, users without MFA, policies) | Partly, with the log collector | Yes |
| **Files, Teams, email** | Yes, with the log collector | No |

## Find what you need

| I want to... | Go to |
| --- | --- |
| See what is monitored | [What is monitored](#what-is-monitored) |
| See every detection rule | [Rules](docs/rules.md) |
| Do a daily, weekly or monthly check | [Monitoring checklist](docs/monitoring-checklist.md) |
| Run a single query | [Queries](queries) |
| Make a report without Log Analytics | [Manual report](#manual-report) |
| Deploy the workbook | [Templates](templates) |
| Add files, Teams, email and user posture | [Log collector](collector) |
| Check which logs I need | [Required logs](docs/required-logs.md) |
| See what is covered and what is not | [Coverage](docs/coverage.md) |

## Quick start

> **The workbook depends on Azure.** The logs are in a Log Analytics workspace, and the workbook itself is saved in an Azure subscription, resource group and region. Storing the logs can cost money. **No Azure, or only a quick check?** Use the [manual report](#manual-report).

1. **Check your data.** You need Entra ID logs in a Log Analytics workspace. See [Required logs](docs/required-logs.md).
2. **Try a query.** Open your workspace > **Logs**, paste [USR-41](queries/users/USR-41-new-users-and-groups.kql) and select **Run**. It lists new users and groups, newest first.
3. **Deploy the workbook.** See [what is monitored](#what-is-monitored).

   [![Deploy to Azure](https://aka.ms/deploytoazurebutton)](https://portal.azure.com/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2Fkasaj%2FEntra-analytics%2Fmain%2Ftemplates%2Fentra-analytics%2Fazuredeploy.json)

   One click deploys both workbooks and connects them. See [what is behind the button](templates/README.md#what-is-behind-the-button) before you use it.

### Deploy the workbook manually

Use this if you cannot use the button. You only need the Azure portal.

![Import into Entra ID step by step, then a walk through the workbook. Private data is covered.](docs/images/import-workbook.gif)

1. Open [workbook.json](templates/entra-analytics/workbook.json) and copy all of its content. The **Copy raw file** button on GitHub does this.
2. In the Azure portal, choose where the workbook should appear:
   - **In Entra ID:** Microsoft Entra ID > **Monitoring & health** > **Workbooks** > **New**
   - **In the workspace:** your Log Analytics workspace > **Workbooks** > **New**
3. Open the **Advanced Editor** (`</>`).
4. On the **Gallery Template** tab, replace everything with the content you copied.
5. Select **Apply**.
6. Fill in **Emergency accounts** and **Expected countries**, see [below](#before-you-save).
7. Select the save icon. Choose a title, subscription, resource group and location, then **Save As**.
8. Repeat the steps with [workbook-investigate.json](templates/entra-analytics/workbook-investigate.json). It has the tabs Threats and Insights.

The button above also connects the two workbooks. After a manual import, a text tells you what to open and which account to copy.

The button and the Azure CLI save the workbooks in the workspace, so Entra ID does not list them. Import them manually to see them in Entra ID.

**Only one tab?** In step 1, copy one file from [tabs](templates/entra-analytics/tabs) instead: overview, users, locations, apps, changes, threats or insights.

### Before you save

![Fill in the two yellow fields, then save the workbook in Azure](docs/images/save-workbook.png)

| Field | What to fill in | Why |
| --- | --- | --- |
| **Emergency accounts** | Break-glass accounts that nobody should use on a normal day. Full sign-in names, separated by commas. | Every use of them is reported. |
| **Expected countries** | Two-letter codes, for example `CZ, SK, DE` | Sign-ins from all other countries are reported. |
| **Subscription, Resource group** | Where Azure keeps the workbook. You need the role Contributor or Workbook Contributor there. | Without it, you can import and view the workbook, but not save it. |
| **Location** | The Azure region that stores the workbook. Choose the same region as your workspace, if your company has no other rule. | It decides where the workbook is stored. The logs stay in the region of the workspace. |

The values are saved with the workbook. Do it in both workbooks. Until you fill in the two yellow fields, the rules that use them show **Not set up**.

For the Azure CLI and updates, see [Templates](templates/README.md). The [log collector](collector/README.md) is optional and has its own steps.

## Manual report

Reads the logs once through Microsoft Graph and builds a local HTML report. Nothing is installed or changed in the organization, except that an administrator approves read-only permissions once.

The report has two sides: **Operations** shows what to fix and what is different from a normal day. **Investigation** shows what happened, with a profile of every user, app and IP address.

```powershell
cd manual-report
./New-EntraReport.ps1 -Demo               # made-up data, no sign-in
./New-EntraReport.ps1 -HistoryDays 14     # asks for a name, then you sign in
```

![Operations side of the manual report with made-up data](docs/images/report-operations.png)

If the sign-in shows more permissions than documented, see [why](manual-report/README.md#why-do-i-see-more-permissions-even-read-and-write). Roles, options and limits are in the [guide](manual-report/README.md).

## What is monitored

This section describes the workbook. The manual report has its own [list of pages](manual-report/README.md#what-you-get).

There are two connected workbooks. Lists filter each other, and buttons open the selected account, place or rule on another tab or in the other workbook.

| Workbook | Tabs |
| --- | --- |
| **Entra Analytics** | Overview, Users, Locations, Apps, Changes |
| **Entra Analytics: Investigate** | Threats, Insights |

**[C]** needs the [log collector](collector). Everything else works with Entra ID logs only.

### Overview

Made to be read at a glance. It joins sign-ins, changes, MFA, passwords, risks and the results of the rules. Details are on the other tabs.

| View | The question it answers |
| --- | --- |
| At a glance | How many users, sign-ins with MFA, failures, countries and changes, compared with the period before? |
| Rule board | Where is a problem? One square is one rule: 🟥 critical or high finding, 🟧 medium, 🟨 low, 🟩 nothing found, ⬜ could not run |
| Accounts and their story | Who needs attention, and what happened to them in which order? |
| Pulse | What happened at the same time? Nine kinds of events on one time axis, with the busiest moment and who was mostly behind it |
| How well are sign-ins protected? | What share used MFA, a strong method, Conditional Access, a managed device and a safe protocol, and who did not? |
| What appeared for the first time? | Which countries, networks, apps, users and kinds of changes are new? Needs 7 days of logs before the time range. |
| Who changed whom and what | A graph of people and what they changed, shown on request |
| Do the logs arrive? | The last record and the number of records in every table |

Example of a story, with made-up data:

> 01-15 09:02 ⛔ failed sign-in ×6 → +25 min 🌍 signed in from 🇳🇬 NG → 🔓 signed in without MFA → +12 min 🔑 MFA added → +18 min 🔐 changed an app credential

Each event alone is easy to miss. Together they look like an account takeover. Events close in time are a reason to look, not a proof that one caused the other.

Missing data is white or gray and never looks like a good result.

### Users

<!-- users: built by scripts/build.py -->
| Section | What | What the number means |
| --- | --- | --- |
| Passwords | 🔁 Password changed by the user | The user knew the old password and set a new one. |
| Passwords | 🆘 Password reset by the user | Self-service password reset, and accounts the user unlocked. Entra ID sometimes logs only the final write. Such a reset without an admin record is counted here. |
| Passwords | 👮 Password reset by an admin | An admin set a new password for somebody else. Confirm that the user asked for it. |
| Passwords | 🚧 Failed or blocked password changes | Password changes and resets that did not succeed, or were blocked after too many attempts. |
| MFA and methods | 🔑 MFA registered or changed | New or changed MFA methods. An attacker also adds one after a takeover, so check unexpected ones. |
| MFA and methods | 🗑️ MFA removed | Deleted MFA methods. Check that the user or the help desk did it. |
| MFA and methods | 🙅 Users who failed MFA | Different users who denied, missed or failed an MFA prompt. |
| MFA and methods | 🔓 Users signed in without MFA | Different users who signed in with a password or another single factor only. Aim for 0. |
| Sign-ins | ✅ Users signed in | Different users with at least one successful interactive sign-in. Background sign-ins of apps are not counted. |
| Sign-ins | ⛔ Users with failed sign-ins | Different users with at least one failed sign-in: wrong password, blocked by policy or disabled account. |
| Sign-ins | ⏸️ Users asked for another step | Different users who had to do something more, for example MFA or a new password. Not an error by itself. |
| Sign-ins | 🔒 Locked or disabled accounts | Different accounts refused because they were locked, disabled or the IP address has a bad reputation. |
| Sign-ins | 🚩 Risks detected by Microsoft | Detections of Entra ID Protection, also the closed ones. Without Entra ID P2 the risk level is hidden. |
| Sign-ins | 💤 Users who did not sign in **[C]** | Enabled accounts with no successful sign-in in this period. Consider disabling accounts that nobody uses. |
| Accounts and guests | ➕ New users | New user accounts, including guests. |
| Accounts and guests | ➖ Deleted, disabled or restored users | Users that were deleted, disabled, enabled again or restored. |
| Accounts and guests | ✉️ Guest invitations | Invitations sent to guests and invitations accepted. |
| Accounts and guests | 🎫 Licenses | License changes for users and groups. One change can write several records. |
<!-- /users -->

### Locations

| List | What it shows |
| --- | --- |
| Places | Country and city with sign-ins, MFA and password changes, audit changes, accounts and IP addresses |
| Records of a place | Every event, with **Place found from**. Only sign-ins log a place. Others get it from a sign-in with the same IP address, or from the last sign-in of that person. |
| IP addresses | Users, apps, sign-ins and the number of the internet provider |
| Devices and clients | System, browser, whether the device is managed, and protocols that cannot ask for MFA |
| Map | The same places on a map, shown on request |

### Apps

<!-- apps: built by scripts/build.py -->
| Section | What | What the number means |
| --- | --- | --- |
| Applications | 📦 Apps used by people | Different apps that somebody signed in to. |
| Applications | ⚠️ Apps with failed sign-ins | Different apps with at least one failed sign-in of a user. |
| Service principals | 🤖 Service principals signed in | Different apps and managed identities that signed in without a user. |
| Service principals | ⛔ Service principals with failed sign-ins | Different apps that could not sign in, for example because of an expired secret. |
| Service principals | 🧩 Apps added, deleted or restored | App registrations and enterprise apps. Microsoft adds some enterprise apps by itself. |
| Service principals | 🔐 Secrets and certificates | Credentials added to apps or removed from them. Anyone who has one can sign in as the app. |
| Service principals | 👤 Owners of apps | Owners added or removed. An owner can add a secret and take over the app. |
| Permissions | 🤝 Permissions and consents granted | Permissions given to apps by users and admins. |
| Permissions | 🧹 Permissions removed | Permissions taken away from apps. |
| AI agents | 🧠 Activity of AI agents | Sign-ins and changes that Entra ID marks as made by, or made to, an AI agent. |
<!-- /apps -->

A last list shows calls to Microsoft Graph by app.

### Changes

<!-- changes: built by scripts/build.py -->
| Section | What | What the number means |
| --- | --- | --- |
| Admins and roles | 👑 Admin roles | Admin roles given or removed, including eligible roles in PIM. |
| Admins and roles | ⏱️ Role activations | Admins who activated an eligible role for a limited time in PIM, and activations that ended. |
| Environment | ⚙️ Organization settings | Settings for the whole organization: security defaults, sign-in methods, company settings. |
| Environment | 🌐 Domains and federation | Domains added, verified or removed, and changes of how they sign in. |
| Environment | 🏢 Access between organizations | Settings that decide which other organizations can work with yours. |
| Environment | 🗂️ Groups added, deleted or restored | Whole groups, not their members. |
| Environment | 👥 Group membership | Members and owners added to groups or removed from them. |
| Environment | 💻 Devices | Devices added or deleted, and recovery keys or local admin passwords that somebody read. |
| Conditional Access | 🚦 Policies and named locations | New, changed and deleted Conditional Access policies and named locations. |
| Conditional Access | 🛑 Users blocked by a policy | Different users blocked by Conditional Access or security defaults. |
| Other | ❌ Failed or denied changes | Changes that did not succeed, often because of missing rights. Many from one account can mean somebody is trying. |
| Other | 📄 Everything else | All other changes in the audit log. Many are technical side effects of the changes above. |
| Microsoft 365 | 📁 SharePoint and OneDrive **[C]** | File and sharing activity in SharePoint and OneDrive. |
| Microsoft 365 | 📧 Email **[C]** | Mailbox and mail rule activity in Exchange. |
| Microsoft 365 | 💬 Teams and other services **[C]** | Activity in Teams and other Microsoft 365 services. |
<!-- /changes -->

A last list shows the results of every Conditional Access policy, and what report-only policies would do.

### Threats

Every rule with its result, what it means and what to do. See [all rules](docs/rules.md).

<!-- threats: built by scripts/build.py -->
| Section | Rules | Examples |
| --- | --- | --- |
| Password attacks | 6 | Password spray, Many wrong passwords for one account, Signed in after many wrong passwords, Guessing of user names |
| MFA and account takeover | 8 | Many failed MFA prompts, User reported a suspicious MFA prompt, New MFA method after an admin reset the password, New MFA method after a sign-in from a new country |
| Unusual places and clients | 8 | Impossible travel, First sign-in from a new country, Sign-in from a country you do not expect, Sign-in with an old protocol |
| Admins and protection | 9 | Powerful admin role assigned, Admin role assigned outside PIM, Sign-in protection turned off, Domain or federation changed |
| Apps and permissions | 8 | Powerful app permission granted, New secret or certificate on an app, New app credential, then a sign-in from a new IP address, New owner of an app |
| Microsoft risk detections | 3 | Microsoft detected a risk for a user, Microsoft detected a risk for an app, Microsoft detected a risk for an AI agent |
<!-- /threats -->

A finding is a reason to look, not a proof of an attack.

### Insights

Everything about one user, group or service principal. Select it in the list, or open it from another tab.

| Object | What it shows |
| --- | --- |
| User | What the rules found, sign-ins, countries, IP addresses, apps used, MFA methods, password changes, groups, roles, licenses, and changes made by the user |
| Group | Members and owners added or removed, licenses, and who made each change |
| Service principal | What the rules found, its sign-ins and the services it uses, users who signed in to it, permissions, secrets and certificates, owners |

For a user there are five more lists:

| List | The question it answers |
| --- | --- |
| Latest facts | What was the last sign-in, IP address, device, failed sign-in, MFA method, password change, MFA change and admin role change? |
| Apps | Which apps does the user really use, how often, and which of them without MFA? |
| IP addresses | From where, since when, and who else uses the same address? |
| Devices | Which devices, browsers and protocols? |
| Usual time | On which days and hours does the user sign in? |

- **New** means that it was not seen before the time range. It needs 7 days of logs before the time range, otherwise it says **Needs history**.
- **Not in the logs** does not mean never. The latest facts and the usual time look back up to 90 days, but only as far as the workspace keeps the logs.
- Background sign-ins need the log AADNonInteractiveUserSignInLogs.

The other lists show what happened in the selected time range, not the full current state.

## What is in this repository

Every folder has one purpose. You need only `templates` **or** `manual-report` to start.

| Folder | What is inside | When you need it |
| --- | --- | --- |
| [templates](templates) | The two workbooks, ready to import or deploy | You have Log Analytics and want continuous monitoring |
| [templates/entra-analytics/tabs](templates/entra-analytics/tabs) | Every tab as its own workbook | You want only one tab |
| [manual-report](manual-report) | PowerShell script that builds a local HTML report | You have no Azure, or need a one-time check |
| [manual-report/src](manual-report/src) | The parts of the script, the page and made-up data | You want to read or change the script |
| [queries](queries) | KQL queries, one file per use case, in folders by area. The workbook is built from them. | You want to run or change a single query |
| [docs](docs) | Rules, coverage, required logs and the monitoring checklist | You want to know what is checked and what to do |
| [docs/images](docs/images) | Pictures for the documentation. Made-up or covered data only. | – |
| [collector](collector) | Optional app in Azure Automation that adds files, Teams, email and user posture | The Entra ID logs are not enough |
| [scripts](scripts) | `build.py` builds the workbooks, templates and generated texts from the queries | You changed a query or a rule |

`README.md` in a folder explains its files. `LICENSE` is MIT. `.gitignore` keeps reports and local files out of the repository.

## Test status

| What | Made-up data | Real events |
| --- | --- | --- |
| Rules | Every rule finds its case. Most also have a similar harmless case that they must leave out. | Seen in a small test tenant: THR-23, 38, 43, 52 and 56. The others ran without errors and found nothing, or had no data. |
| Workbook | Every number matches its records | Every query runs, with Entra ID logs only. The buttons between the two workbooks work in the portal. |
| Queries for Entra ID logs | Passed | Run without errors. Not all events have occurred yet. |
| Queries marked **[C]** | Passed | Not yet |
| Manual report | 40 of 42 rules are included. Each one finds its case, with no false finding in the similar harmless cases. | Runs in two small tenants. The findings match the queries for the same 24 hours. Trends and profiles were recalculated from the raw records with the same result. Sign-in with your own app (`-ClientId`) follows the documentation from Microsoft, but was not tried yet. |
| Log collector | Passed | Local dry run of AppCredentials, Users and MfaMethods only |

## Contributing

- Change a query in [queries](queries), then run `python3 scripts/build.py`.
- When you change the logic of a rule, change it in [Rules.ps1](manual-report/src/Rules.ps1) too. The texts of the rules are copied automatically.
- Never commit query results, user names, IP addresses, or tenant, subscription or workspace IDs.

## License

[MIT](LICENSE)
