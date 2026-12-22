# Queries

Each file is one query that you can paste into Log Analytics as is. The newest records are at the top.

Queries marked **[C]** need the [log collector](../collector). Until you deploy it, they return no rows.

Not sure where to start? Follow the [monitoring checklist](../docs/monitoring-checklist.md).

## How the names work

`USR-21-mfa-registrations.kql`

| Part | Meaning |
| --- | --- |
| `USR` | The area. It matches the folder and a tab of the workbook jz-EntraOverview. |
| `2` | The section in the area, see below |
| `1` | The order in the section |

| Area | Sections |
| --- | --- |
| **OVR** Overview | 0 Health and trend, 1 Views that join several logs |
| **USR** Users | 0 Everything about one user, 1 Passwords, 2 MFA and methods, 3 Sign-ins, 4 Accounts and guests |
| **LOC** Locations | 1 Places, 2 IP addresses, 3 Devices and clients |
| **APP** Apps | 1 Applications, 2 Service principals, 3 Permissions, 5 Microsoft Graph |
| **CHG** Changes | 1 Admins and roles, 2 Environment, 3 Conditional Access |
| **THR** Threats | 0 Summary of all rules, 1 Password attacks, 2 MFA and account takeover, 3 Unusual places and clients, 4 Admins and protection, 5 Apps and permissions, 6 Microsoft risk detections |
| **M365** Microsoft 365 | 1 Files, 2 Teams, 3 Email, 4 Alerts |
| **INV** Inventory | 1 MFA, 2 Inactive accounts, 3 App secrets. These show the current state, not events. |
| **WB** Workbook | Longer queries that join several logs. The lists in [jz-EntraOverview](../templates/jz-EntraOverview) are similar and newer. |

## All queries

<!-- queries: built by scripts/build.py -->

### Overview

| Query | What it shows | Tables |
| --- | --- | --- |
| [OVR-01](overview/OVR-01-log-health.kql) | Do the logs arrive? Check this before you trust an empty list. | all tables used by this project |
| [OVR-02](overview/OVR-02-sign-in-trend.kql) | Successful, failed and interrupted sign-ins over time | SigninLogs |
| [OVR-11](overview/OVR-11-at-a-glance.kql) | Six numbers to start with | SigninLogs, AuditLogs |
| [OVR-12](overview/OVR-12-pulse.kql) | The pulse of the organization: what happened when, and what happened at the same time | Several, see the file |
| [OVR-13](overview/OVR-13-sign-in-protection.kql) | How well are sign-ins protected? | SigninLogs |
| [OVR-14](overview/OVR-14-what-is-new.kql) | What appeared for the first time? | SigninLogs, AuditLogs, AADServicePrincipalSignInLogs |
| [OVR-15](overview/OVR-15-who-changed-what.kql) | Who changed whom and what, as a graph | AuditLogs |

### Users

| Query | What it shows | Tables |
| --- | --- | --- |
| [USR-01](users/USR-01-user-timeline.kql) | Everything one user or app did, newest first. Use it to investigate an account. | SigninLogs, AuditLogs, AADServicePrincipalSignInLogs, M365Audit_CL (optional) |
| [USR-11](users/USR-11-password-changes.kql) | Password changes and resets, newest first | AuditLogs |
| [USR-21](users/USR-21-mfa-registrations.kql) | MFA methods and passkeys registered, changed and removed, newest first | AuditLogs |
| [USR-22](users/USR-22-sign-in-methods-used.kql) | Which methods users really sign in with, latest use first | SigninLogs |
| [USR-23](users/USR-23-sign-ins-without-mfa.kql) | Successful sign-ins that did not require MFA, latest first | SigninLogs |
| [USR-31](users/USR-31-failed-sign-ins-by-user.kql) | Users with failed sign-ins: counts, IPs, single-factor vs MFA. Latest failure first. | SigninLogs |
| [USR-41](users/USR-41-new-users-and-groups.kql) | New users and groups, newest first | AuditLogs |
| [USR-42](users/USR-42-deleted-or-disabled-accounts.kql) | Deleted, disabled, enabled and restored accounts, newest first | AuditLogs |
| [USR-43](users/USR-43-invited-guests.kql) | Invited guests and who invited them, newest first | AuditLogs |
| [USR-44](users/USR-44-license-changes.kql) | Licenses assigned to or removed from groups and users, newest first | AuditLogs |

### Locations

| Query | What it shows | Tables |
| --- | --- | --- |
| [LOC-11](locations/LOC-11-multiple-countries-or-ips.kql) | Users who signed in from several countries or IP addresses in one day (UTC), latest first | SigninLogs |
| [LOC-21](locations/LOC-21-ip-addresses.kql) | IP addresses that people and apps signed in from, latest first | SigninLogs, AADNonInteractiveUserSignInLogs, AADServicePrincipalSignInLogs |
| [LOC-31](locations/LOC-31-devices-and-clients.kql) | Devices, browsers and protocols used to sign in, latest first | SigninLogs |
| [LOC-32](locations/LOC-32-device-changes.kql) | Devices added, removed or no longer compliant, and recovery keys read, newest first | AuditLogs |

### Apps

| Query | What it shows | Tables |
| --- | --- | --- |
| [APP-11](apps/APP-11-app-usage.kql) | Which apps do people use? Latest first | SigninLogs |
| [APP-21](apps/APP-21-new-app-registrations.kql) | New app registrations and enterprise apps, newest first | AuditLogs |
| [APP-22](apps/APP-22-service-principal-sign-ins.kql) | Apps and managed identities that signed in without a user, latest first | AADServicePrincipalSignInLogs, AADManagedIdentitySignInLogs |
| [APP-31](apps/APP-31-app-permissions-granted.kql) | Permissions granted to apps, by users and admins, newest first | AuditLogs |
| [APP-51](apps/APP-51-microsoft-graph-activity.kql) | Which apps call Microsoft Graph, what they change and what is refused | MicrosoftGraphActivityLogs, SigninLogs, AADNonInteractiveUserSignInLogs, AADServicePrincipalSignInLogs |

### Changes

| Query | What it shows | Tables |
| --- | --- | --- |
| [CHG-11](changes/CHG-11-role-assignments.kql) | Entra ID role assignments, including PIM, newest first | AuditLogs |
| [CHG-21](changes/CHG-21-tenant-setting-changes.kql) | Changes to domains, security defaults, authentication methods and other tenant settings, newest first | AuditLogs |
| [CHG-22](changes/CHG-22-group-membership-changes.kql) | Who was added to or removed from groups, newest first | AuditLogs |
| [CHG-23](changes/CHG-23-all-object-changes.kql) | Every object created, changed or deleted in Entra ID, newest first | AuditLogs |
| [CHG-31](changes/CHG-31-policy-and-location-changes.kql) | Conditional Access policies and named locations: created, changed and deleted, newest first | AuditLogs |
| [CHG-32](changes/CHG-32-conditional-access-blocks.kql) | Sign-ins blocked by Conditional Access or security defaults, by policy and user, latest first | SigninLogs |
| [CHG-33](changes/CHG-33-policy-results.kql) | What every Conditional Access policy did, and what report-only policies would do | SigninLogs |

### Threats

| Query | What it shows | Tables |
| --- | --- | --- |
| [THR-01](threats/THR-01-rule-status.kql) | All rules on one page: what each one found, and which ones could not run | all tables used by the rules |
| [THR-02](threats/THR-02-findings.kql) | Everything the rules found, the most severe first | all tables used by the rules |
| [THR-03](threats/THR-03-accounts-to-review.kql) | Accounts and apps worth a look, with everything that happened to them in one line | all tables used by the rules, M365Audit_CL (optional) |
| [THR-04](threats/THR-04-rule-board.kql) | All rules as a board: one row is a section, one square is a rule | all tables used by the rules |
| THR-11 to 63 | 42 rules, one file each | See [Rules](../docs/rules.md) |

### Microsoft 365

| Query | What it shows | Tables |
| --- | --- | --- |
| [M365-11](microsoft-365/M365-11-file-downloads.kql) | Users downloading files from SharePoint and OneDrive, latest download first | M365Audit_CL (filled by the log collector) |
| [M365-12](microsoft-365/M365-12-file-deletions.kql) | Users deleting files in SharePoint and OneDrive, latest deletion first | M365Audit_CL (filled by the log collector) |
| [M365-13](microsoft-365/M365-13-external-sharing.kql) | Anonymous links, external sharing and sharing settings, newest first | M365Audit_CL (filled by the log collector) |
| [M365-21](microsoft-365/M365-21-teams-changes.kql) | New and deleted teams, members, owners, apps and settings, newest first | M365Audit_CL (filled by the log collector) |
| [M365-31](microsoft-365/M365-31-message-trace.kql) | Email message trace: sender, recipient and delivery status, newest first | MessageTrace_CL (filled by the log collector, optional source) |
| [M365-32](microsoft-365/M365-32-inbox-rules-and-forwarding.kql) | Inbox rules and mailbox forwarding, newest first | M365Audit_CL (filled by the log collector) |
| [M365-33](microsoft-365/M365-33-mailbox-access-and-mail-flow.kql) | Mailbox permissions and mail flow rules, newest first | M365Audit_CL (filled by the log collector) |
| [M365-41](microsoft-365/M365-41-microsoft-365-alerts.kql) | Alerts raised by Microsoft 365 alert policies, newest first | M365Audit_CL (filled by the log collector) |

### Inventory

| Query | What it shows | Tables |
| --- | --- | --- |
| [INV-11](inventory/INV-11-users-without-mfa.kql) | Enabled users with no MFA method registered, admins first | EntraUsers_CL (filled by the log collector, one snapshot a day) |
| [INV-12](inventory/INV-12-registered-mfa-methods.kql) | Every registered MFA method with its registration date and last use, newest registration first | EntraMfaMethods_CL (filled by the log collector, one snapshot a day) |
| [INV-21](inventory/INV-21-inactive-accounts.kql) | Enabled accounts and guests that have not signed in for a long time, longest first | EntraUsers_CL (filled by the log collector, one snapshot a day) |
| [INV-31](inventory/INV-31-expiring-credentials.kql) | App registration secrets and certificates that expired or expire soon, earliest expiry first | EntraAppCredentials_CL (filled by the log collector, one snapshot a day) |

### Longer queries

| Query | What it shows | Tables |
| --- | --- | --- |
| [WB-01](workbook/WB-01-topics.kql) | The topics of one area, with the number, the trend and the change from the previous period | Several, see the file |
| [WB-02](workbook/WB-02-accounts.kql) | The accounts behind an area or topic, each with its trend, latest first | Several, see the file |
| [WB-03](workbook/WB-03-events.kql) | The events of an area or topic as a list, each with its trend, latest first | Several, see the file |
| [WB-04](workbook/WB-04-records.kql) | The records behind an area, a topic, an account or one event, newest first | Several, see the file |
| [WB-05](workbook/WB-05-places.kql) | Places where sign-ins, MFA changes and audit changes came from, latest first | Several, see the file |
| [WB-06](workbook/WB-06-place-records.kql) | The records behind a place, newest first | Several, see the file |
| [WB-07](workbook/WB-07-map.kql) | The same places as WB-05, for a map | Several, see the file |
| [WB-08](workbook/WB-08-objects.kql) | All users, groups and service principals in the logs, latest first | SigninLogs, AuditLogs, AADServicePrincipalSignInLogs, AADManagedIdentitySignInLogs |
| [WB-09](workbook/WB-09-object-numbers.kql) | The main numbers for one user, group or service principal | SigninLogs, AuditLogs, AADServicePrincipalSignInLogs, AADManagedIdentitySignInLogs, M365Audit_CL (optional) |
| [WB-10](workbook/WB-10-object-activity.kql) | What happened to one user, group or service principal, each event with its trend, latest first | SigninLogs, AuditLogs, AADServicePrincipalSignInLogs, AADManagedIdentitySignInLogs, M365Audit_CL (optional) |
| [WB-11](workbook/WB-11-object-related.kql) | Members, groups, roles, permissions and apps connected to one user, group or service principal | SigninLogs, AuditLogs, AADServicePrincipalSignInLogs, AADManagedIdentitySignInLogs, M365Audit_CL (optional) |
| [WB-12](workbook/WB-12-object-timeline.kql) | Everything about one user, group or service principal, newest first | SigninLogs, AuditLogs, AADServicePrincipalSignInLogs, AADManagedIdentitySignInLogs, M365Audit_CL (optional) |
| [WB-13](workbook/WB-13-user-latest.kql) | The latest facts about one user: sign-in, IP address, password, MFA and admin role | SigninLogs, AADNonInteractiveUserSignInLogs, AuditLogs |
| [WB-14](workbook/WB-14-user-apps.kql) | Apps that one user signed in to, the most used first | SigninLogs, AADNonInteractiveUserSignInLogs |
| [WB-15](workbook/WB-15-user-addresses.kql) | IP addresses that one user signed in from, latest first | SigninLogs, AADNonInteractiveUserSignInLogs |
| [WB-16](workbook/WB-16-user-devices.kql) | Devices, browsers and protocols of one user, latest first | SigninLogs, AADNonInteractiveUserSignInLogs |
| [WB-17](workbook/WB-17-user-hours.kql) | When one user usually signs in, by day and hour in UTC | SigninLogs |

<!-- /queries -->

## Example: see who was created this week

1. In the Azure portal, open your Log Analytics workspace > **Logs**. Switch to **KQL mode** if needed.
2. Paste the content of [USR-41](users/USR-41-new-users-and-groups.kql) and select **Run**.
3. Read the result. Example with made-up data:

   | TimeGenerated | Type | Name | CreatedBy |
   | --- | --- | --- | --- |
   | 2026-01-15 10:30 | User | Test User | admin@contoso.com |
   | 2026-01-14 08:12 | Group | Finance | admin@contoso.com |

## Example: find a password spray

Run [THR-11](threats/THR-11-password-spray.kql). Example with made-up data:

| Account | Finding | Detail | IPAddress | Count |
| --- | --- | --- | --- | --- |
| anna@contoso.com | Up to 12 accounts tried in one hour | Signed in from this address afterwards: anna@contoso.com | 203.0.113.10 | 24 |
| | Up to 10 accounts tried in one hour | No successful sign-in from this address afterwards | 198.51.100.7 | 10 |

- **First row:** somebody tried 12 accounts and then got into one. Act now.
- **Second row:** an attack without success. Block the address.

## Example: change the time range or sensitivity

Edit the values at the top of a query:

```kusto
let lookback = 30d;      // was 7d
let minAccounts = 20;    // was 10, fewer false alarms
```

The thresholds are starting points. Tune them to your environment.

## No results?

Either nothing matched or the table has no data. Run [OVR-01](overview/OVR-01-log-health.kql) to see which logs arrive.

## Add a query

1. Pick the area and section above and name the file `<ID>-<short-name>.kql`.
2. Start it with `// <ID>: <title>` and `// Tables: <tables>`.
3. Include the line `let lookback = 7d;`. It is the time range.
4. Run `python3 scripts/build.py`. It adds the query to the list above.

## Add a rule

1. Copy a similar file in [threats](threats) and give it a new number.
2. Fill in the header: Severity, Section, Tables, Meaning and What to do.
3. Keep the last two lines. All rules return the same columns.
4. Run `python3 scripts/build.py`. The rule appears in [Rules](../docs/rules.md). The workbooks do not change, they are copies of [another project](../templates/README.md#where-the-workbooks-come-from).
5. Test it with a case it must find and a similar case it must leave out.
