# Queries

Each file is one query that you can paste into Log Analytics as is. The newest records are at the top.

Queries marked **[C]** need the [log collector](../collector). Until you deploy it, they return no rows.

Not sure where to start? Follow the [monitoring checklist](../docs/monitoring-checklist.md).

## Overview and investigation

| Query | Question it answers | Table |
| --- | --- | --- |
| [OVERVIEW-01](OVERVIEW-01-control-summary.kql) | What happened in this period, and is it more than before? | All |
| [OVERVIEW-02](OVERVIEW-02-data-freshness.kql) | Is the data still arriving? | All |
| [OVERVIEW-03](OVERVIEW-03-sign-in-trend.kql) | How do successful and failed sign-ins change over time? | SigninLogs |
| [USER-01](USER-01-user-timeline.kql) | What did this user or app do? Enter the name at the top of the query. | All |
| [INSIGHTS-01](INSIGHTS-01-topics.kql) | What are the main numbers in identity or audit, and how did they change? | All |
| [INSIGHTS-02](INSIGHTS-02-accounts.kql) | Which accounts are behind a number? | All |
| [INSIGHTS-03](INSIGHTS-03-records.kql) | Which records are behind a number? | All |
| [INSIGHTS-04](INSIGHTS-04-places.kql) | Where did sign-ins, MFA changes and audit changes come from? | All |
| [INSIGHTS-05](INSIGHTS-05-map.kql) | Where are those places on a map? | All |
| [INSIGHTS-06](INSIGHTS-06-object-numbers.kql) | What are the main numbers for one user, group or service principal? | SigninLogs, AuditLogs, AADServicePrincipalSignInLogs |
| [INSIGHTS-07](INSIGHTS-07-events.kql) | Which events happened, how often and when? | All |
| [INSIGHTS-08](INSIGHTS-08-place-records.kql) | Which records are behind a place? | All |
| [INSIGHTS-09](INSIGHTS-09-object-activity.kql) | What happened to one user, group or service principal, and how often? | SigninLogs, AuditLogs, AADServicePrincipalSignInLogs |
| [INSIGHTS-10](INSIGHTS-10-object-related.kql) | Which members, groups, roles, permissions and apps are connected to it? | SigninLogs, AuditLogs, AADServicePrincipalSignInLogs |
| [INSIGHTS-11](INSIGHTS-11-object-timeline.kql) | What is its full timeline? | SigninLogs, AuditLogs, AADServicePrincipalSignInLogs |
| [INSIGHTS-12](INSIGHTS-12-objects.kql) | Which users, groups and service principals are in the logs? | SigninLogs, AuditLogs, AADServicePrincipalSignInLogs |
| [ALERT-01](ALERT-01-microsoft-365-alerts.kql) | Which Microsoft 365 alerts were raised? | M365Audit_CL **[C]** |

## Identity changes

| Query | Question it answers | Table |
| --- | --- | --- |
| [ACCOUNT-08](ACCOUNT-08-new-users-and-groups.kql) | Which users and groups were created, and by whom? | AuditLogs |
| [ACCOUNT-06](ACCOUNT-06-deleted-or-disabled-accounts.kql) | Which accounts were deleted, disabled or restored? | AuditLogs |
| [GUEST-01](GUEST-01-invited-guests.kql) | Which guests were invited, and by whom? | AuditLogs |
| [GROUP-01](GROUP-01-group-membership-changes.kql) | Who was added to or removed from groups? | AuditLogs |
| [ADMIN-01](ADMIN-01-role-assignments.kql) | Who was given an admin role, and by whom? | AuditLogs |
| [ADMIN-05](ADMIN-05-policy-and-location-changes.kql) | Which Conditional Access policies and named locations changed, and how? | AuditLogs |
| [ADMIN-06](ADMIN-06-tenant-setting-changes.kql) | Who changed domains, security defaults or other tenant settings? | AuditLogs |
| [LICENSE-01](LICENSE-01-license-changes.kql) | Which groups and users got or lost a license? Did an assignment fail? | AuditLogs |
| [DEVICE-01](DEVICE-01-device-changes.kql) | Which devices were added or removed? Who read a recovery key? | AuditLogs |
| [OBJECT-01](OBJECT-01-all-object-changes.kql) | What else was created, changed or deleted? Lists every object type. | AuditLogs |
| [ADMIN-08](ADMIN-08-app-permissions-granted.kql) | Which apps were given permissions, and are they risky? | AuditLogs |
| [APP-06](APP-06-new-app-registrations.kql) | Which apps were registered or added? | AuditLogs |

## Sign-ins

| Query | Question it answers | Table |
| --- | --- | --- |
| [AUTH-09](AUTH-09-failed-sign-ins-by-user.kql) | Who fails to sign in: how often, from which IPs, single-factor or MFA? | SigninLogs |
| [SIGNIN-01](SIGNIN-01-multiple-countries-or-ips.kql) | Who signs in from several IPs or countries in one day? | SigninLogs |
| [AUTH-02](AUTH-02-password-spray.kql) | Is someone guessing passwords, and did they get in? | SigninLogs, AADNonInteractiveUserSignInLogs |
| [AUTH-08](AUTH-08-sign-ins-without-mfa.kql) | Who signs in without MFA, and to which app? | SigninLogs |
| [CA-02](CA-02-conditional-access-blocks.kql) | Which policy blocks whom? | SigninLogs |
| [ACCOUNT-04](ACCOUNT-04-mfa-registrations.kql) | Who registered or removed an MFA method or passkey, and which one? | AuditLogs |
| [ACCOUNT-09](ACCOUNT-09-password-changes.kql) | Whose password was changed or reset, and by whom? | AuditLogs |
| [AUTH-10](AUTH-10-sign-in-methods-used.kql) | Which methods do users really sign in with? | SigninLogs |

## Files, Teams and email

| Query | Question it answers | Table |
| --- | --- | --- |
| [DATA-01](DATA-01-file-downloads.kql) | Who downloads files from SharePoint and OneDrive? | M365Audit_CL **[C]** |
| [DATA-02](DATA-02-file-deletions.kql) | Who deletes many files? | M365Audit_CL **[C]** |
| [SHARE-01](SHARE-01-external-sharing.kql) | What is shared by anonymous links or with external users? | M365Audit_CL **[C]** |
| [TEAMS-01](TEAMS-01-teams-changes.kql) | Which teams, members, owners and apps changed? | M365Audit_CL **[C]** |
| [MAIL-02](MAIL-02-inbox-rules-and-forwarding.kql) | Does an inbox rule forward or hide mail? | M365Audit_CL **[C]** |
| [MAIL-03](MAIL-03-mailbox-access-and-mail-flow.kql) | Who got access to a mailbox? Did mail flow rules change? | M365Audit_CL **[C]** |
| [MAIL-01](MAIL-01-message-trace.kql) | Who sent email to whom, and was it delivered? | MessageTrace_CL **[C]** |

## Posture

These show the current state, not events.

| Query | Question it answers | Table |
| --- | --- | --- |
| [POSTURE-01](POSTURE-01-users-without-mfa.kql) | Which users have no MFA method? Admins first. | EntraUsers_CL **[C]** |
| [POSTURE-03](POSTURE-03-registered-mfa-methods.kql) | Which MFA methods does each user have, since when, and when was each last used? | EntraMfaMethods_CL **[C]** |
| [POSTURE-02](POSTURE-02-inactive-accounts.kql) | Which accounts and guests have been inactive for 90 days? | EntraUsers_CL **[C]** |
| [APP-07](APP-07-expiring-credentials.kql) | Which app secrets and certificates expire soon? Earliest first. | EntraAppCredentials_CL **[C]** |

## Example: see who was created this week

1. In the Azure portal, open your Log Analytics workspace > **Logs**. Switch to **KQL mode** if needed.
2. Paste the content of [ACCOUNT-08](ACCOUNT-08-new-users-and-groups.kql) and select **Run**.
3. Read the result. Example with made-up data:

   | TimeGenerated | Type | Name | CreatedBy |
   | --- | --- | --- | --- |
   | 2026-01-15 10:30 | User | Test User | admin@contoso.com |
   | 2026-01-14 08:12 | Group | Finance | admin@contoso.com |

## Example: find a password spray

Run [AUTH-02](AUTH-02-password-spray.kql). Example with made-up data:

| Assessment | IPAddress | Accounts | Attempts | SuccessesAfterFailure |
| --- | --- | --- | --- | --- |
| Possible spray | 203.0.113.10 | 12 | 24 | 1 |
| Failed passwords | 198.51.100.7 | 1 | 3 | 1 |

- **First row:** one IP tried 12 accounts, then signed in successfully. Investigate this first.
- **Second row:** one user mistyped a password, then signed in. Usually harmless.

## Example: change the time range or sensitivity

Edit the values at the top of a query:

```kusto
let lookback = 30d;          // was 7d
let minSprayAccounts = 10;   // was 5, fewer false alarms
```

The thresholds are starting points. Tune them to your environment.

## No results?

Either nothing matched or the table has no data. Run the check in [Required logs](../docs/required-logs.md#check-your-data).

## Add a query

1. Pick an ID from the [scenario catalog](../docs/scenario-catalog.md) and name the file `<ID>-<short-name>.kql`.
2. Include the line `let lookback = 7d;`. The workbook replaces it with its time range picker.
3. To show it in the workbook, see [Templates](../templates#add-a-query-to-the-workbook).
