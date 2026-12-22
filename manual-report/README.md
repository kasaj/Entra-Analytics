# Manual report

A local HTML report about sign-ins, changes and settings in Microsoft Entra ID. Use it when there is **no Log Analytics workspace**.

The script signs you in, reads the last 24 hours from Microsoft Graph, saves the data on your computer and builds one HTML file from it. It only reads and changes nothing in the organization. The file works without internet.

| | **Operations** | **Investigation** |
| --- | --- | --- |
| **Question** | Is it healthy, and what should we fix? | What happened, who was it and from where? |
| **When** | From time to time: every day, week or month | When something happens |
| **For** | Administrators and operations | Security team and technicians |
| **Start on the page** | Overview, then Regular checks | Search, then Cases |

The menu also has **Data**, the lists behind both: users, locations, apps, changes and settings. **Report** at the bottom has all records and information about the data. The report always opens on **Overview**, the page with the house.

![The overview, impact, regular checks, trends, baseline, search, an identity, a case, the timeline, the connections and a profile, with made-up data](../docs/images/report-tour.gif)

**In this guide:** [Before you start](#before-you-start) · [Make a report](#make-a-report) · [Use the report](#use-the-report) · [All pages](#what-you-get) · [How the results are made](#how-the-results-are-made) · [Permissions](#permissions) · [Good to know](#good-to-know) · [If something does not work](#if-something-does-not-work)

## Before you start

| You need | Details |
| --- | --- |
| PowerShell 7.2 or later | Windows, macOS or Linux. Windows PowerShell 5.1 does not work. |
| One module | `Install-Module Microsoft.Graph.Authentication -Scope CurrentUser` |
| Role **Security Reader** | Reads the logs and most settings. Two settings need **Global Reader** in addition: the allowed sign-in methods, and whether users can ask an admin for an app. Without it, their checks end as Unknown. Global Reader alone can miss the audit log. |
| Approval, once | The first time, an administrator must approve six read-only permissions. See [Admin consent](#admin-consent). |
| Entra ID P1 | Needed for sign-in logs and detected risks. Changes and most settings work without it. |
| Entra ID P2 | Needed only for the list of users at risk, the risk level, eligible admins in PIM and the check of risk policies |

## Make a report

1. Open PowerShell 7 in this folder.
2. Try it with made-up data first. You do not need to sign in:

   ```powershell
   ./New-EntraAnalytics.ps1 -Demo
   ```

3. Make the real report. The 14 earlier days are for trends:

   ```powershell
   ./New-EntraAnalytics.ps1 -HistoryDays 14
   ```

   Leave out `-HistoryDays` if you need only the last 24 hours quickly.

4. Type a name, for example the name of the customer.
5. Sign in in the browser. The report opens when it is ready.

### Useful options

| Option | What it does |
| --- | --- |
| `-TenantId contoso.onmicrosoft.com` | Signs in to this organization. Use it when your account can open more than one. |
| `-ClientId 00000000-0000-…` | Signs in with [your own app](#use-your-own-app-with-only-these-permissions) instead of the shared one from Microsoft |
| `-HistoryDays 14` | Also reads 14 earlier days. Trends, the mark **New** and the rules about new countries and new addresses need it. |
| `-EmergencyAccounts admin1@contoso.com` | Reports every use of these accounts. Use full sign-in names, separated by commas. |
| `-ExpectedCountries CZ,SK` | Reports sign-ins from all other countries |
| `-Hours 168` | Covers more time, here one week. Useful for the weekly and monthly checks. Microsoft keeps logs for 30 days with P1 or P2, and 7 days without. |
| `-SkipBackground` | Leaves out background sign-ins, the largest log. Faster, but some password rules are then incomplete. |
| `-SkipDirectory` | Leaves out groups, managers, devices and licenses. Faster in a large organization, but the page Identities then shows less. |
| `-UseDeviceCode` | Signs in with a code on another device. Some organizations block this. |
| `-MaxRecords 500000` | Reads more than 200,000 records from one log |
| `-FromFolder reports/Contoso/2026-01-15_093000` | Builds the report again from saved data, without signing in. Use it also to open an older report in the newest design, or to add emergency accounts and expected countries. |

## Use the report

Select any name, app or IP address to open its details at the side: short answers, findings and the last events. `Esc` closes them. Press `/` to search from any page. The button at the top right switches between local time and UTC.

### From time to time

1. Open **Overview**. The first sentence says how many people signed in, how many checks need work and how many cases wait. The [diagram](#the-diagram-on-the-overview) shows who signed in, who changed something and whose settings need work. Look at **All three** first.
2. Open **Regular checks**. Every check that found something has a small tile: the number, the first name, how many more names there are, and bars that show when it happened. Red means look first. Point at a tile to see more names and the question to ask. Select it to see the whole list. Checks that found nothing are in one line under the tiles.
3. Once a week and once a month, make a report with more time, for example `-Hours 168`, and go through the other two parts.
4. Open **Baseline**. Start with **Fix first**. Select a check to see what to do, which attacks it helps against and the related advice from Microsoft.

![Regular checks with made-up data](../docs/images/report-regular-checks.png)

![Overview with made-up data](../docs/images/report-operations.png)

### When something happens

1. Open **Search** and write a name, group, app or IP address. A part of the name, a department or a city is enough. You do not know whom to look for? Choose what you see below, for example "An account may be stolen". It shows the steps, the findings that match and the protection that is missing.
2. Open the result and read the **Quick answers**: new address, failed attempts, sign-in without MFA, changed password or MFA, changes the account made, others on the same address. **Identity** shows what Entra ID stores about the user: manager, groups, roles, devices and licenses.
3. Open **Cases** to see how findings are connected, what is still open and what to do. **Copy summary** makes a text for a ticket. It contains names and addresses.
4. Open **Timeline** to see the order. Drag in the upper chart to choose a time. Select a mark to see its events.
5. Open **Connections** to see who else used the address, and what they opened or changed.

![Cases with made-up data](../docs/images/report-cases.png)

![Timeline with made-up data](../docs/images/report-timeline.png)

![Connections with made-up data](../docs/images/report-connections.png)

## What you get

```text
reports/<name>/<date>/
  report.html   the report, works without internet
  tables/       one CSV file per list, for Excel
  data/         the records from Microsoft Graph
```

The report is dark on the screen and light on paper.

**Data**

The lists behind Operations and Investigation. The dots in the menu have the colors of the [diagram](#the-diagram-on-the-overview).

| Page | What it shows |
| --- | --- |
| **Users** | Passwords, MFA methods, failed sign-ins, sign-ins without MFA, new and deleted accounts |
| **Locations** | Countries, IP addresses, devices and protocols |
| **Apps** | Permissions, secrets, apps that signed in without a user |
| **Impact** | What was changed and how it is set now, side by side: admins, policies and locations, accounts and groups, permissions and secrets of apps, settings of the organization |

**Operations**

| Page | What it shows |
| --- | --- |
| **Overview** | The state in one sentence, the [diagram](#the-diagram-on-the-overview), the main numbers, when things happened, what to investigate and what to fix |
| **Regular checks** | What to look at every day, week and month. Small tiles show the number, the first name and the time. What found nothing takes one line. |
| **Trends** | 14 numbers compared with earlier days, what was seen for the first time and when people sign in |
| **Baseline** | [28 checks of settings](#how-the-checks-work) by area, with the next step and a link to the related advice from Microsoft |

**Investigation**

| Page | What it shows |
| --- | --- |
| **Search** | Finds users, groups, apps and IP addresses. Below it are seven common situations, for example "An account may be stolen", with the steps, matching findings and missing protection. |
| **Identities** | What Entra ID stores about a [user or group](#profile-or-identity) |
| **Cases** | [Connected findings](#how-findings-are-connected), what is still open, what to do, missing protection and the records behind. **Copy summary** makes a text for a ticket. |
| **Timeline** | All events by account, address or app. Drag in the upper chart to choose a time. |
| **Connections** | Which address was used by whom, and what they opened or changed. Below it are [records that belong together](#how-records-are-connected). |
| **Rules** | All [detection rules](../docs/rules.md): what was checked, what was found, what it means and what to do |
| **Profiles** | What one user, app or IP address did in this period |

**Report**

| Page | What it shows |
| --- | --- |
| **Records** | All events in one list with filters |
| **About the data** | What was read, what is missing and which permissions the sign-in had |

### The diagram on the Overview

Three circles show what the report knows about accounts and apps in this period. Every number counts users, and apps that work on their own. Each of them is counted in exactly one part.

| Part | What it means |
| --- | --- |
| **Sign-ins** | The whole circle: signed in successfully. Its own number counts those who only signed in. Background sign-ins are not counted. |
| **Changes** | Changed something, according to the audit log |
| **Settings** | Something about the account or app needs work: it is in one of the [checks](#how-the-checks-work), or a case shows that something is still open |
| **Trace** (sign-ins and changes) | Signed in and changed something. Nothing about it needs work. |
| **Protection** (sign-ins and settings) | Signed in although something needs work, for example a missing MFA method |
| **Exposure** (changes and settings) | Changed something and needs work, without a successful sign-in in this period |
| **All three** | Look here first. It is not proof of an attack. |

The four words around the circles open the lists in Data. Their numbers count something else:

| Word | Question | Number |
| --- | --- | --- |
| **Users** | Who? | People who signed in |
| **Locations** | From where? | IP addresses they used |
| **Apps** | With what? | Apps that people used |
| **Impact** | What remains? | Things from the [cases](#how-findings-are-connected) that are still open, for example a new admin role |

Select a part to see who is in it, with the number of findings, sign-ins and changes and what needs work. Select a name to open its details. Profiles show the same three circles in small, so you see at once which parts apply. Names that are in none of the circles are not in the diagram.

In the timeline and connections, sign-ins are blue, changes green and failed attempts orange. Numbers compared with earlier days have the color of their list: users, locations, apps or impact. The light at the top right of every page has the color of its part of the menu: Operations blue, Investigation purple, Report gray, and in Data the color of the list.

### Profile or identity?

| | **Profiles** | **Identities** |
| --- | --- | --- |
| **Question** | What did they do? | Who are they, and what can they reach? |
| **From** | Logs of sign-ins and changes | Details stored in Entra ID when the report was made |
| **For** | Users, apps, IP addresses | Users and groups |
| **Shows** | Findings, quick answers, apps, addresses, devices, changes | Account, job and manager, MFA methods, admin roles (also through a group), policies that leave them out, licenses, groups, devices, owned apps |

![Identity of a user with made-up data](../docs/images/report-identity.png)

Only direct members of groups are read. A group inside another group is not followed. In a report with more than 3,000 users, only those from the logs have a page. **Open in Entra** opens the same user or group in the Microsoft Entra admin center.

### What a profile shows

![Profile of a user with made-up data](../docs/images/report-profile.png)

Every profile starts with findings, facts and quick answers.

| Profile | Content |
| --- | --- |
| User | Account state, password change, MFA methods, admin roles, risk, last sign-in and last failure, usual days and hours, what happened step by step, apps, IP addresses and who else uses them, devices, changes made by the user and by others |
| App | How it works, secrets, owners, permissions, who signs in to it, services and addresses it uses on its own, changes |
| IP address | Place, network, all accounts and apps behind it, devices, findings and changes |

**New** means that it was not seen in the earlier days. **Not in the logs that were read** does not mean never.

## How the results are made

### How the checks work

The report compares 28 settings with common advice, for example: admins without MFA, device code sign-in not blocked, app secrets that expire soon, unused accounts. Each check ends as:

| Result | Meaning |
| --- | --- |
| Fix first, Fix soon, Improve | Something to do, the most important first |
| Fine | The setting was read and it is in order |
| Unknown | The setting could not be read completely. It never counts as fine. |

<details>
<summary>All 28 checks</summary>

| Area | What is checked | Related CIS control |
| --- | --- | --- |
| Sign-in | Security defaults or a Conditional Access policy is on | |
| Sign-in | One policy requires MFA for everybody | 5.2.2.2 |
| Sign-in | Old protocols are blocked | 5.2.2.3 |
| Sign-in | Device code sign-in is blocked | 5.2.2.12 |
| Sign-in | Policies react to risky users and risky sign-ins | 5.2.2.6, 5.2.2.7 |
| Sign-in | MFA can be registered only from a managed device | 5.2.2.10 |
| Sign-in | No policy waits in report-only mode | |
| Sign-in | Text messages and calls are off for MFA | 5.2.3.5 |
| Sign-in | Own forbidden passwords are set | 5.2.3.2 |
| Admins | Every admin has an MFA method | 5.2.3.4 |
| Admins | Admins need phishing-resistant MFA | 5.2.2.5 |
| Admins | Admin sessions are short | 5.2.2.4 |
| Admins | Admin accounts are only in the cloud | 1.1.1 |
| Admins | At least two Global Administrators | 1.1.3 |
| Admins | Fewer than five Global Administrators | 1.1.3 |
| Accounts | Nobody is marked as at risk | |
| Accounts | Every enabled account has an MFA method | 5.2.3.4 |
| Accounts | Every enabled account was used in the last 90 days | |
| Accounts | Guests cannot invite guests | 5.1.6.3 |
| Accounts | Guests do not see the whole directory | 5.1.6.2 |
| Accounts | Users cannot create tenants | 5.1.2.3 |
| Accounts | Joining of devices is limited | 5.1.4.1, 5.1.4.4 |
| Apps | Users cannot give apps any access | 5.1.5.1 |
| Apps | Users can ask an admin for an app | 5.1.5.2 |
| Apps | Users cannot register apps | 5.1.2.2 |
| Apps | No app outside Microsoft has powerful permissions on its own | |
| Apps | No secret or certificate expires within 30 days | |
| Apps | No secret or certificate is already expired | |

</details>

A check reads settings, not intentions. Some exceptions are right, for example an emergency account that a policy leaves out. A check of a policy wants one policy for everybody, or for admin roles. Several smaller policies can give the same protection, and the check does not see it.

Some checks show the number of a related control in the CIS Microsoft 365 Foundations Benchmark 6.0.1, so that you can find more about it. The report covers only a small part of the benchmark and the conditions are not always the same. It is not a CIS audit and does not prove compliance.

Checks end as Unknown when the role or the license does not allow to read the setting, or when the data was saved by an older version of the script. Make a new report in that case.

### Where the advice comes from

| Source | In this report |
| --- | --- |
| [Configure Microsoft Entra for increased security](https://learn.microsoft.com/entra/fundamentals/configure-security) by Microsoft | 17 checks link to a related item |
| CIS Microsoft 365 Foundations Benchmark 6.0.1 | 21 checks show the number of a related control |
| [Security baseline for Microsoft 365 Apps](https://learn.microsoft.com/microsoft-365-apps/security/security-baseline) | Not checked. It sets Office on computers, for example macros, with policies for devices. Entra ID does not know these settings. |
| [Baseline security mode](https://learn.microsoft.com/microsoft-365/baseline-security-mode/baseline-security-mode-settings) in the Microsoft 365 admin center | Not checked. It also covers Exchange, SharePoint and Teams. |

Related means the same topic. The check here can be simpler than the advice, so open the link before you change something.

### How trends are compared

Each bar is the same time on one day. For the last 24 hours it is 24 hours, for `-Hours 6` the same six hours every day. A longer period is split into whole days. **Highest** or **Lowest** appears only if there are at least 7 earlier days. Weekends are part of the comparison, so a low number on a Sunday is normal. A dotted line means that the log does not go back so far, not zero.

### How findings are connected

The page Cases shows findings that belong together as one case: where it started, who it went through, what it touched and what is still open. Two findings are connected when they are at most 48 hours apart and one of these is true:

- They are about the same account or app.
- An account with a finding made the change that the other finding is about.
- They share an IP address, at least one of them is an unusual sign-in, and at most three accounts signed in from the address. An office or VPN address that many people share does not connect anything.

"Possible takeover" means that a suspicious sign-in came first and a sensitive change followed. It is a reason to ask, not proof.

The marks compare the case with the settings when the report was made: **!** is still open, **✓** is already fixed. No mark means that the report could not check it.

**Missing protection** lists the checks that need work and make such a finding easier. It does not mean that they were the cause.

### How records are connected

**What belongs together** shows simple facts, also when no rule found anything:

| Fact | When it appears |
| --- | --- |
| One address tried many accounts | Failed sign-ins of at least three accounts from one address |
| Failed first, then signed in | At least two failures, then a success of the same account from the same address |
| New address, then changes | The first sign-in from an address and a change from it within 2 hours. Needs `-HistoryDays`. |
| One account, more countries | Sign-ins from at least two countries |
| An app and a person share an address | An app works on its own from an address where also a person signed in |

They are a place to start. A shared office address or a VPN often explains them.

### How to read the rules

| Status | Meaning |
| --- | --- |
| Found | Look at it. A finding is a reason to ask, not proof of an attack. |
| Nothing found | The log was read and nothing matched in this time |
| Incomplete | A part of the log is missing, so something can be missing too |
| Not available | The log could not be read. The reason is next to it. |
| Log is empty | The log has no records in this time |
| Needs history | Run again with `-HistoryDays 14` |
| Not set up | Add `-EmergencyAccounts` or `-ExpectedCountries` |
| Not covered | The report does not read this log |

IDs such as `USR-23` match the files in [queries](../queries).

## Permissions

The script asks for these six permissions. All of them only read.

| Permission | What for |
| --- | --- |
| `AuditLog.Read.All` | Sign-ins, changes, MFA registration of every user |
| `Directory.Read.All` | Users, apps, domains, consents, password protection |
| `Policy.Read.All` | Conditional Access, named locations, sign-in methods, rights of users and guests, requests for apps, joining of devices |
| `RoleManagement.Read.Directory` | Who is an admin |
| `IdentityRiskEvent.Read.All` | Risks that Microsoft detected |
| `IdentityRiskyUser.Read.All` | Users at risk |

### Admin consent

These permissions cover data about the whole organization, so a normal user cannot approve them. An administrator does it once:

1. Sign in with the role **Cloud Application Administrator**, **Application Administrator**, **Privileged Role Administrator** or **Global Administrator**.
2. Run `./New-EntraAnalytics.ps1`. The sign-in page lists the permissions.
3. Check the list, select **Consent on behalf of your organization** and then **Accept**.

After that, people with the role Security Reader can make reports and are not asked again. If the administrator does not select the box, the approval is valid only for the administrator's own account.

| Question | Answer |
| --- | --- |
| What changes in the organization? | The app **Microsoft Graph Command Line Tools** appears in **Enterprise applications** with these permissions. Nothing else. |
| Can everybody now read the logs? | No. The app works with the rights of the person who signs in. Without a role such as Security Reader, the logs stay closed. |
| How long is it valid? | Until somebody [removes it](#clean-up-the-shared-app) |

Source: [Grant tenant-wide admin consent](https://learn.microsoft.com/entra/identity/enterprise-apps/grant-admin-consent)

### Why do I see more permissions, even read and write?

Without other settings, you sign in through **Microsoft Graph Command Line Tools**. This app from Microsoft is shared by all scripts that use Microsoft Graph PowerShell. Entra ID gives a sign-in everything that was **ever approved** for the app, not only what this script asks for. If somebody approved `Policy.ReadWrite.AuthenticationMethod` for another script, your sign-in has it too.

- The script never uses the extra permissions. Every request only reads.
- After you sign in, it tells you how many there are. The report lists them in **About the data**.
- An extra permission does not give you more than your role allows. With Security Reader you still cannot change MFA methods.

To get exactly the six permissions, use your own app. Microsoft [recommends the same](https://learn.microsoft.com/powershell/microsoftgraph/authentication-commands#use-delegated-access-with-a-custom-application-for-microsoft-graph-powershell).

### Use your own app with only these permissions

You do this once per organization. For step 4 you need one of the roles listed in [Admin consent](#admin-consent).

1. In the [Microsoft Entra admin center](https://entra.microsoft.com), open **App registrations** > **New registration**. Name it, for example, `Entra report (read only)` and choose only this organization. Under **Redirect URI**, choose **Public client/native** and enter `http://localhost`. Select **Register**.
2. Windows only: open **Authentication** and add the redirect URI `ms-appx-web://Microsoft.AAD.BrokerPlugin/<application ID>` for mobile and desktop applications.
3. Open **API permissions** > **Add a permission** > **Microsoft Graph** > **Delegated permissions** and add the six permissions above.
4. Select **Grant admin consent**.
5. Copy **Application (client) ID** from **Overview** and run:

   ```powershell
   ./New-EntraAnalytics.ps1 -TenantId contoso.onmicrosoft.com -ClientId <application ID>
   ```

The app has no secret, so there is nothing to store or leak. To limit who can use it, open it in **Enterprise applications** > **Properties**, set **Assignment required** to **Yes** and assign the people. For `-UseDeviceCode`, also turn on **Allow public client flows** in **Authentication**.

### Clean up the shared app

Approvals stay in the organization after the report. To review them, open **Enterprise applications** > **Microsoft Graph Command Line Tools** > **Permissions**. Before you remove one, check that no other script needs it.

## Good to know

- **The folder contains personal data:** names, IP addresses, places, jobs, managers, groups and devices. Store it safely, share it only with people who need it, and delete it when you are done. Git ignores the `reports` folder.
- **Forbidden passwords are not saved.** From your own list, the report keeps only the number of words.
- **It is a snapshot.** Nobody is warned between two reports. For continuous monitoring, use the [workbooks](../README.md#set-up-the-workbooks).
- **The last minutes can be missing.** Microsoft writes some records with a delay.
- **Large organizations take longer.** In a test, 95,000 records took between one and two minutes to calculate, plus the time to download them.
- **Timeline and Records show at most the last 20,000 events,** without background sign-ins. All records are in the `data` folder.
- **Not included:** mail, files, Teams, and risks of apps and AI agents.
- **Sign-ins come from the beta version of Microsoft Graph.** The stable version does not list background sign-ins and sign-ins of apps. Microsoft can change the beta version.

## How it works

| File | What it does |
| --- | --- |
| [New-EntraAnalytics.ps1](New-EntraAnalytics.ps1) | Asks for the name and runs the steps below |
| [Collect.ps1](src/Collect.ps1) | Signs in and saves the records. Every request only reads. |
| [Model.ps1](src/Model.ps1) | Turns the records into simple rows |
| [Rules.ps1](src/Rules.ps1) | The detection rules, the same as in [queries/threats](../queries/threats) |
| [Incidents.ps1](src/Incidents.ps1) | Connects findings into cases and compares them with the settings right now |
| [Operations.ps1](src/Operations.ps1) | The checks and the trends |
| [Investigation.ps1](src/Investigation.ps1) | Who used which app, from where and on which device. The profiles are built from it. |
| [Views.ps1](src/Views.ps1) | The lists of every page, and puts everything together |
| [Html.ps1](src/Html.ps1), [report.html](src/report.html) | Write the report and the CSV files |
| [Demo.ps1](src/Demo.ps1) | Made-up data |
| [texts.json](src/texts.json) | Texts of the rules. Generated by [build.py](../scripts/build.py), do not edit. |

Folders: `src` has the parts of the script. `reports` is created by the script and stays only on your computer.

The report loads nothing from the internet and sends nothing. The sign-in is not saved on the computer.

## If something does not work

| Problem | What to do |
| --- | --- |
| **Need admin approval** | An administrator must approve the permissions. See [Admin consent](#admin-consent). |
| The script says that the sign-in has **permissions that the report does not need** | Nothing is broken. See [why](#why-do-i-see-more-permissions-even-read-and-write). |
| Sign-in with `-ClientId` fails on Windows | Check the second redirect URI in step 2 of [your own app](#use-your-own-app-with-only-these-permissions) |
| Trends say **No earlier days to compare with** | Run again with `-HistoryDays 14` |
| Some logs say **No access** | Check that the account has the role, then sign in again. A role activated in PIM can need a few minutes. |
| The script **cannot be loaded** or is **not digitally signed** | Read the script, then run `Unblock-File` on the files in this folder |
| The wrong organization opens | Add `-TenantId` |
| A check says that the **data was saved before the check existed** | Make a new report. Old data cannot answer it. |
| An old report has the old design | Run `./New-EntraAnalytics.ps1 -FromFolder reports/<name>/<date>` |
