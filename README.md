# Entra Analytics

![Three overlapping circles. Sign-ins: who got in? Changes: what is different? Settings: what is allowed? Between them: trace, who did it? Protection, with MFA? Exposure, is it still open? In the middle is the case: what happened and what to do? Around them are four questions. Users: who? Locations: from where? Apps: with what? Impact: what remains?](docs/images/overview.jpg)

This repository contains two tools that show sign-ins, changes, permissions and risks in Microsoft Entra ID:

- **Workbooks:** four Azure workbooks by [Jan Žák (honzabfu)](https://github.com/honzabfu). They read Entra ID logs that you store in an Azure Log Analytics workspace. Use them for regular monitoring.
- **Manual report:** a PowerShell script. It reads the logs once through Microsoft Graph and creates an HTML report on your computer. Use it for a one-time check, or when there is no Log Analytics workspace.

The picture shows what they look at. The circles are the sources of data, and the words around them are the questions: who came, from where, with what, and what remains after them. The workbooks read the logs: sign-ins and changes. The manual report also reads the current settings and joins related findings into cases.

The manual report and the workbook jz-EntraOverview use the same [detection rules](docs/rules.md), with [small differences](docs/rules.md#differences). Both tools only read data. They do not block anything and do not send alerts. A finding is a reason to check, not proof of an attack.

The repository also has [KQL queries](queries) that you can run one by one, and an optional [log collector](collector) for files, Teams, email and user details.

## Compare the two tools

| | Workbooks | Manual report |
| --- | --- | --- |
| **Must exist first** | Azure subscription, Log Analytics workspace, and Entra ID logs sent to it | PowerShell 7.2 and one Microsoft module on your computer |
| **License** | Entra ID P1 or P2 for sign-in logs | The same |
| **Role to set it up** | Security Administrator in Entra ID, and Contributor on an Azure resource group | An administrator who approves the permissions once (admin consent) |
| **Role to use it** | Read access to the workbooks and the workspace | Security Reader in Entra ID |
| **What it adds to your environment** | A workspace, a diagnostic setting and up to four workbooks | An approved app in Entra ID |
| **Cost** | Azure charges for the stored logs | No Azure cost |
| **Data starts** | When you turn the logs on. Older events are not added. | Immediately, with what Entra ID still keeps: 30 days with P1 or P2, 7 days without |
| **Where the data is** | In your Azure workspace | In files on your computer |
| **Result** | Interactive workbooks in the Azure portal or in Entra ID | HTML file and CSV tables |

## Set up the workbooks

The workbooks are the work of [Jan Žák (honzabfu)](https://github.com/honzabfu), MIT License. This repository has unchanged copies of them from [jz-scripts-pub](https://github.com/honzabfu/jz-scripts-pub/tree/main/EntraId/Workbooks), and a template that deploys all four at once. New versions appear there first.

| Workbook | The question it answers |
| --- | --- |
| [jz-EntraOverview](templates/jz-EntraOverview) | What happened in Entra ID? Sign-ins, changes and threats, with 42 detection rules |
| [jz-AppSecurity](templates/jz-AppSecurity) | What do applications and managed identities do? Sign-ins, secrets, permissions and changes |
| [jz-CAEvaluation](templates/jz-CAEvaluation) | What do Conditional Access policies do, and what would report-only policies do? |
| [jz-MfaGaps](templates/jz-MfaGaps) | Who signs in without MFA, and to which apps? |

![jz-EntraOverview: summary and detection rules. Anonymized lab data, picture by Jan Žák.](templates/jz-EntraOverview/screenshot.png)

Do the steps in this order. Without steps 1 and 2 the workbooks open, but they have no data.

| Step | What to do | Who can do it |
| --- | --- | --- |
| 1 | [Create a Log Analytics workspace](docs/required-logs.md#1-create-a-workspace) in your Azure subscription. Skip this if you already have one. | Contributor or Log Analytics Contributor on the resource group |
| 2 | [Send Entra ID logs to the workspace](docs/required-logs.md#2-turn-on-the-logs) | Security Administrator in Entra ID |
| 3 | Wait for data. The first records can take up to 90 minutes. [Check that they arrive](docs/required-logs.md#3-check-your-data). | Read access to the workspace |
| 4 | Deploy the workbooks with the button below, or [manually](#deploy-a-workbook-manually) | Contributor on the resource group |
| 5 | Fill in [emergency accounts and expected countries](#two-settings-of-jz-entraoverview) for jz-EntraOverview | Contributor or Workbook Contributor |

[![Deploy to Azure](https://aka.ms/deploytoazurebutton)](https://portal.azure.com/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2Fkasaj%2FEntra-Analytics%2Fmain%2Ftemplates%2Fazuredeploy.json)

You can choose which workbooks to deploy and fill in the settings from step 5 on the same page. See [what is behind the button](templates/README.md#what-is-behind-the-button).

**Where the workbooks appear:** the button saves them in your workspace, under **Workbooks**. Entra ID does not list them there. To have them in Entra ID > **Monitoring & health** > **Workbooks**, deploy them manually.

### Deploy a workbook manually

Use this if you want a workbook in Entra ID, or if you cannot use the button. Repeat it for every workbook you want.

![Import into Entra ID step by step, then a walk through a workbook. Private data is covered.](docs/images/import-workbook.gif)

The animation shows an earlier workbook from this repository. The steps are the same.

1. Open the `.workbook` file in its folder in [templates](templates) and copy all of its content. The **Copy raw file** button on GitHub does this.
2. In the portal, choose where the workbook should appear:
   - **In Entra ID:** Microsoft Entra ID > **Monitoring & health** > **Workbooks** > **New**
   - **In the workspace:** your Log Analytics workspace > **Workbooks** > **New**
3. Open the **Advanced Editor** (`</>`).
4. On the **Gallery Template** tab, replace everything with the content you copied, then select **Apply**.
5. Select **Done Editing**, then the save icon. Choose a title, subscription, resource group and location. A workbook that is not saved is lost when you close the page.

To save, you need the role Contributor or Workbook Contributor on the resource group. The location decides where the workbook is stored. The logs stay in the region of the workspace.

### Two settings of jz-EntraOverview

| Field | What to fill in | Why |
| --- | --- | --- |
| **Emergency accounts** | Break-glass accounts that nobody should use on a normal day. Full sign-in names, separated by commas. | Every use of them is reported. |
| **Expected countries** | Two-letter codes, for example `CZ, SK, DE` | Sign-ins from all other countries are reported. |

Fill them in when you deploy, or in the workbook, and save it. Until then, the two rules that use them show **Not set up**. The other workbooks do not need any settings.

For the Azure CLI and updates, see [Templates](templates/README.md). The [log collector](collector/README.md) is optional and has its own steps.

## Manual report

The script runs on your computer. It needs no Azure subscription and no workspace.

| Step | What to do | Who can do it |
| --- | --- | --- |
| 1 | Install [PowerShell 7.2 or later](https://learn.microsoft.com/powershell/scripting/install/installing-powershell) and the module: `Install-Module Microsoft.Graph.Authentication -Scope CurrentUser` | You, on your computer |
| 2 | Download this repository and open the folder `manual-report` in PowerShell 7 | You |
| 3 | Try the script with made-up data. It does not sign in anywhere. | You |
| 4 | Approve six read-only permissions for the organization, once. This is called [admin consent](manual-report/README.md#admin-consent). | Cloud Application Administrator or higher |
| 5 | Run the script, type a name for the report and sign in. The report opens in the browser. | Security Reader |

```powershell
./New-EntraAnalytics.ps1 -Demo               # step 3: made-up data, no sign-in
./New-EntraAnalytics.ps1 -HistoryDays 14     # step 5: the last 24 hours, and 14 earlier days to compare with
```

**What the consent means:** you sign in through an app from Microsoft, **Microsoft Graph Command Line Tools**. The administrator allows this app to read logs and settings for the person who is signed in. The app cannot do more than that person's role allows. The approval stays in Entra ID until somebody removes it. You can also [use your own app](manual-report/README.md#use-your-own-app-with-only-these-permissions).

**The report contains personal data:** names, IP addresses, places, jobs, managers, groups and devices. It is saved only on your computer. Delete it when you no longer need it.

The report has two main parts: **Operations** shows what to check regularly, compares the period with earlier days and checks the settings against a baseline. **Investigation** finds a user, group, app or IP address, connects findings into cases, shows events on a timeline, and has a profile of every user, app and IP address. **Data** has the lists behind both, and the report opens on an overview. Options, limits and all pages are in the [guide](manual-report/README.md).

![The overview, impact, regular checks, trends, baseline, search, an identity, a case, the timeline, the connections and a profile, with made-up data](docs/images/report-tour.gif)

## What is monitored

This section describes the workbooks. The manual report has its own [list of pages](manual-report/README.md#what-you-get).

The first seven parts are the tabs of **jz-EntraOverview**. Lists filter each other, and buttons open the selected account, place or rule on another tab. The other three workbooks are [below](#the-other-three-workbooks).

**[C]** needs the [log collector](collector). Everything else works with Entra ID logs only.

### Overview

Made to be read at a glance. It joins sign-ins, changes, MFA, passwords, risks and the results of the rules. Details are on the other tabs.

| View | List | The question it answers |
| --- | --- | --- |
| Summary | At a glance | How many users, sign-ins with MFA, failures, countries and changes, compared with the period before? |
| Summary | Rules | Where is a problem? One square is one rule: 🟥 critical or high finding, 🟧 medium, 🟨 low, 🟩 nothing found, ⬜ could not run |
| Summary | How well are sign-ins protected? | What share used MFA, a strong method, Conditional Access, a managed device and a safe protocol, and who did not? |
| Activity | Accounts and their story | Who needs attention, and what happened to them in which order? |
| Activity | Pulse | What happened at the same time? Kinds of events on one time axis, with the busiest moment and who was mostly behind it |
| Activity | What appeared for the first time? | Which countries, networks, apps, users and kinds of changes are new? Needs logs from before the time range. |
| Activity | Who changed whom and what | A graph of people and what they changed, shown on request |
| Data | Do the logs arrive? | The last record and the number of records in every table |

Example of a story, with made-up data:

> 01-15 09:02 ⛔ failed sign-in ×6 → +25 min 🌍 signed in from 🇳🇬 NG → 🔓 signed in without MFA → +12 min 🔑 MFA added → +18 min 🔐 changed an app credential

Each event alone is easy to miss. Together they look like an account takeover. Events close in time are a reason to look, not a proof that one caused the other.

Missing data is white or gray and never looks like a good result.

### Users

<!-- users: built by scripts/build.py -->
| Section | What | What the number means |
| --- | --- | --- |
| Passwords | 🙋✏️ Password changed by the user | The user knew the old password and set a new one. |
| Passwords | 🙋🔑 Password reset by the user | Self-service password reset, and accounts the user unlocked. Entra ID sometimes logs only the final write. Such a reset without an admin record is counted here. |
| Passwords | 👮🔑 Password reset by an admin | An admin set a new password for somebody else. Confirm that the user asked for it. |
| Passwords | 🚧 Failed or blocked password changes | Password changes and resets that did not succeed, or were blocked after too many attempts. |
| MFA and methods | 📱✏️ MFA registered or changed | New or changed MFA methods. An attacker also adds one after a takeover, so check unexpected ones. |
| MFA and methods | 📱➖ MFA removed | Deleted MFA methods. Check that the user or the help desk did it. |
| MFA and methods | ✋📱 Users who failed MFA | Different users who denied, missed or failed an MFA prompt. |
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
| Applications | ⛔ Apps with failed sign-ins | Different apps with at least one failed sign-in of a user. |
| Service principals | 🤖 Service principals signed in | Different apps and managed identities that signed in without a user. |
| Service principals | ⛔ Service principals with failed sign-ins | Different apps that could not sign in, for example because of an expired secret. |
| Service principals | 🧩 Apps added, deleted or restored | App registrations and enterprise apps. Microsoft adds some enterprise apps by itself. |
| Service principals | 🔐 Secrets and certificates | Credentials added to apps or removed from them. Anyone who has one can sign in as the app. |
| Service principals | 👤 Owners of apps | Owners added or removed. An owner can add a secret and take over the app. |
| Permissions | 📜➕ Permissions and consents granted | Permissions given to apps by users and admins. |
| Permissions | 📜➖ Permissions removed | Permissions taken away from apps. |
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

Two last lists show the results of every Conditional Access policy, and who the selected policy stops or would stop. For more detail, use [jz-CAEvaluation](#the-other-three-workbooks).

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

The lists show what happened in the selected time range, not the full current state. For example, not all members of a group.

### The other three workbooks

| Workbook | Tabs |
| --- | --- |
| **jz-AppSecurity** | **Apps**, **Credentials** (kind of credential, added and removed secrets), **Permissions** (permissions in tokens, grants, consents and roles), **Changes** (owners, redirect addresses and more), **Data** |
| **jz-CAEvaluation** | **Report-only** and **Enabled policies** (a table of policies with a verdict and the causes), **Plans** (rules of CA Policy plans), **Data and changes** |
| **jz-MfaGaps** | **Gaps** (apps, then users, then records without MFA), **Breakdown** (resource, client, system, country), **Data** |

A verdict in jz-CAEvaluation is only information. The administrator decides whether to turn on a policy. Every workbook has a guide by its author in English and Czech, with prerequisites and limits: see its folder in [templates](templates).

## Where to find more

| I want to... | Go to |
| --- | --- |
| See every detection rule | [Rules](docs/rules.md) |
| Do a daily, weekly or monthly check | [Monitoring checklist](docs/monitoring-checklist.md) |
| Run a single query | [Queries](queries) |
| Deploy with the Azure CLI, or update | [Templates](templates) |
| Add files, Teams, email and user details | [Log collector](collector) |
| See what is covered and what is not | [Coverage](docs/coverage.md) |

## What is in this repository

Every folder has one purpose. You need only `templates` **or** `manual-report` to start.

| Folder | What is inside | When you need it |
| --- | --- | --- |
| [templates](templates) | The four workbooks by [Jan Žák (honzabfu)](https://github.com/honzabfu), ready to import or deploy | You have Log Analytics and want continuous monitoring |
| [manual-report](manual-report) | PowerShell script that builds a local HTML report | You have no Azure, or need a one-time check |
| [manual-report/src](manual-report/src) | The parts of the script, the page and made-up data | You want to read or change the script |
| [queries](queries) | KQL queries, one file per use case, in folders by area | You want to run or change a single query |
| [docs](docs) | Rules, coverage, required logs and the monitoring checklist | You want to know what is checked and what to do |
| [docs/images](docs/images) | Pictures for the documentation. Made-up or covered data only. | – |
| [collector](collector) | Optional app in Azure Automation that adds files, Teams, email and user posture | The Entra ID logs are not enough |
| [scripts](scripts) | `build.py` builds the deployment templates, and the lists and texts that come from the queries | You changed a query or a rule |

`README.md` in a folder explains its files. `LICENSE` is MIT. The workbooks have their own [license](templates/LICENSE), also MIT. `.gitignore` keeps reports and local files out of the repository.

## Test status

| What | Made-up data | Real events |
| --- | --- | --- |
| Rules in [queries/threats](queries/threats) | Every rule finds its case. Most also have a similar harmless case that they must leave out. | Seen in a small test tenant: THR-23, 38, 43, 52 and 56. The others ran without errors and found nothing, or had no data. |
| Workbooks | Not tested with made-up data here | All 67 queries of the four workbooks run without errors in a small test tenant, with Entra ID logs only. Not every list had data, for example there are no CA Policy plans. |
| Queries for Entra ID logs | Passed | Run without errors. Not all events have occurred yet. |
| Queries marked **[C]** | Passed | Not yet |
| Manual report | 40 of 42 rules are included. Each one finds its case, with no false finding in the similar harmless cases. | Runs in two small tenants. The findings match the queries for the same 24 hours. Trends and profiles were recalculated from the raw records with the same result. Sign-in with your own app (`-ClientId`) follows the documentation from Microsoft, but was not tried yet. |
| Log collector | Passed | Local dry run of AppCredentials, Users and MfaMethods only |

## Contributing

- Change a query in [queries](queries), then run `python3 scripts/build.py`.
- Do not change the files in `templates/jz-*`. They are copies. Suggest changes in [jz-scripts-pub](https://github.com/honzabfu/jz-scripts-pub).
- When you change the logic of a rule, change it in [Rules.ps1](manual-report/src/Rules.ps1) too. The texts of the rules are copied automatically.
- Never commit query results, user names, IP addresses, or tenant, subscription or workspace IDs.

## Thanks

The workbooks were made by [Jan Žák (honzabfu)](https://github.com/honzabfu). More tools are at [tools.jan-zak.cz](https://tools.jan-zak.cz) and in [jz-scripts-pub](https://github.com/honzabfu/jz-scripts-pub).

## License

[MIT](LICENSE). The workbooks in [templates](templates): [MIT](templates/LICENSE), Copyright (c) 2026 honzabfu.
