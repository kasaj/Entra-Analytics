# Manual report

A local HTML report about sign-ins and changes in Microsoft Entra ID. Use it when there is **no Log Analytics workspace**.

You name the report and sign in. The script reads the last 24 hours from Microsoft Graph, saves the data on your computer and builds the report from it. It only reads and changes nothing in the organization.

![Overview with made-up data](../docs/images/manual-report.png)

## Before you start

| You need | Details |
| --- | --- |
| PowerShell 7.2 or later | Windows, macOS or Linux. Windows PowerShell 5.1 does not work. |
| One module | `Install-Module Microsoft.Graph.Authentication -Scope CurrentUser` |
| Role **Security Reader** | Reads everything except the list of allowed sign-in methods. Add **Global Reader** if you want that too. Global Reader alone can miss the audit log. |
| Approval, once | The first time, an administrator must approve the permissions below for the app **Microsoft Graph Command Line Tools**. |
| Entra ID P1 | Needed for sign-in logs and detected risks. Changes and most settings work without it. |
| Entra ID P2 | Needed only for the list of users at risk, the risk level and eligible admins in PIM |

<details>
<summary>Permissions, all read-only</summary>

| Permission | What for |
| --- | --- |
| `AuditLog.Read.All` | Sign-ins, changes, MFA registration |
| `Directory.Read.All` | Users, apps, domains, consents |
| `Policy.Read.All` | Conditional Access, named locations, security settings |
| `RoleManagement.Read.Directory` | Who is an admin |
| `IdentityRiskEvent.Read.All` | Risks that Microsoft detected |
| `IdentityRiskyUser.Read.All` | Users at risk |

The approval stays in the organization after the report. To remove it, open **Enterprise applications** > **Microsoft Graph Command Line Tools** > **Permissions**. Check first that nobody else uses the app.

</details>

## Make a report

1. Open PowerShell 7 in this folder.
2. Try it with made-up data first. You do not need to sign in:

   ```powershell
   ./New-EntraReport.ps1 -Demo
   ```

3. Make the real report:

   ```powershell
   ./New-EntraReport.ps1
   ```

4. Type a name, for example the name of the customer.
5. Sign in in the browser. The report opens when it is ready.

### Useful options

| Option | What it does |
| --- | --- |
| `-TenantId contoso.onmicrosoft.com` | Signs in to this organization. Use it when your account can open more than one. |
| `-HistoryDays 14` | Also reads 14 earlier days. The rules about new countries and new addresses need it. |
| `-EmergencyAccounts admin1@contoso.com` | Reports every use of these accounts. Use full sign-in names, separated by commas. |
| `-ExpectedCountries CZ,SK` | Reports sign-ins from all other countries |
| `-Hours 72` | Covers more time. Microsoft keeps logs for 30 days with P1 or P2, and 7 days without. |
| `-SkipBackground` | Leaves out background sign-ins, the largest log. Faster, but some password rules are then incomplete. |
| `-UseDeviceCode` | Signs in with a code on another device. Some organizations block this. |
| `-MaxRecords 500000` | Reads more than 200,000 records from one log |
| `-FromFolder reports/Contoso/2026-01-15_093000` | Builds the report again from saved data, without signing in. You can add emergency accounts and expected countries. |

## What you get

```text
reports/<name>/<date>/
  report.html   the report, works without internet
  tables/       one CSV file per use case, for Excel
  data/         the records from Microsoft Graph
```

| Tab | What it shows |
| --- | --- |
| **Overview** | Main numbers, what needs attention and what to do, what was checked, when things happened, how well sign-ins are protected |
| **Threats** | [Detection rules](../docs/rules.md): what was found, what it means and what to do |
| **Users** | Passwords, MFA methods, failed sign-ins, sign-ins without MFA, new and deleted accounts |
| **Locations** | Countries, IP addresses, devices and protocols |
| **Apps** | Permissions, secrets, apps that signed in without a user |
| **Changes** | Admin roles, Conditional Access, settings, groups |
| **Right now** | Admins, users without MFA, unused accounts, expiring secrets, app permissions, policies and settings |
| **Investigate** | All events in one list. Select an account anywhere to open it here. |
| **Logs** | What was read and what is missing |

### How findings are connected

The Overview shows findings that belong together as one case: where it started, who it went through, what it touched and what is still open. Two findings are connected when they are at most 48 hours apart and one of these is true:

- They are about the same account or app.
- An account with a finding made the change that the other finding is about.
- They share an IP address, at least one of them is an unusual sign-in, and at most three accounts signed in from the address. An office or VPN address that many people share does not connect anything.

"Possible takeover" means that a suspicious sign-in came first and a sensitive change followed. It is a reason to ask, not proof.

The marks compare the case with the settings when the report was made: **!** is still open, **✓** is already fixed. No mark means that the report could not check it.

IDs such as `USR-23` match the files in [queries](../queries).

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

## Good to know

- **The folder contains personal data:** names, IP addresses and places. Store it safely, share it only with people who need it, and delete it when you are done. Git ignores the `reports` folder.
- **It is a snapshot.** Nobody is warned between two reports. For continuous monitoring, use the [workbook](../README.md).
- **The last minutes can be missing.** Microsoft writes some records with a delay.
- **Large organizations take longer.** In a test, 95,000 records took about one minute to calculate, plus the time to download them.
- **Not included:** mail, files, Teams, and risks of apps and AI agents.
- **Sign-ins come from the beta version of Microsoft Graph.** The stable version does not list background sign-ins and sign-ins of apps. Microsoft can change the beta version.

## How it works

| File | What it does |
| --- | --- |
| [New-EntraReport.ps1](New-EntraReport.ps1) | Asks for the name and runs the steps below |
| [Collect.ps1](src/Collect.ps1) | Signs in and saves the records. Every request only reads. |
| [Model.ps1](src/Model.ps1) | Turns the records into simple rows |
| [Rules.ps1](src/Rules.ps1) | The detection rules, the same as in [queries/threats](../queries/threats) |
| [Incidents.ps1](src/Incidents.ps1) | Connects findings into cases and compares them with the settings right now |
| [Views.ps1](src/Views.ps1) | The overview and the use cases |
| [Html.ps1](src/Html.ps1), [report.html](src/report.html) | Write the report and the CSV files |
| [Demo.ps1](src/Demo.ps1) | Made-up data |
| [texts.json](src/texts.json) | Texts of the rules. Generated by [build.py](../scripts/build.py), do not edit. |

The report loads nothing from the internet and sends nothing. The sign-in is not saved on the computer.

## If something does not work

| Problem | What to do |
| --- | --- |
| **Need admin approval** | An administrator must approve the permissions. See [Before you start](#before-you-start). |
| Some logs say **No access** | Check that the account has the role, then sign in again. A role activated in PIM can need a few minutes. |
| The script **cannot be loaded** or is **not digitally signed** | Read the script, then run `Unblock-File` on the files in this folder |
| The wrong organization opens | Add `-TenantId` |
