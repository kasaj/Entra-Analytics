# Monitoring checklist

Manual checks for Entra ID and Microsoft 365. Start with the workbook [jz-EntraOverview](../templates/jz-EntraOverview). The linked [queries](../queries) show the same topics in more detail and also cover what it does not have. Queries marked **[C]** need the [log collector](../collector).

The frequencies are a suggestion. Check more often if you have many users or admins.

## Every day: Overview tab

1. **Do the logs arrive?** The view **Data**, or [OVR-01](../queries/overview/OVR-01-log-health.kql), should show **OK** for the logs you use. If a log has **No data**, its lists prove nothing. Fix that first.
2. **Any red or orange square?** Look at the view **Summary**. Open the rule on the Threats tab, or run [THR-01](../queries/threats/THR-01-rule-status.kql). The list says what the rule means and what to do.
3. **Who is affected?** Read the story of each account in the view **Activity**, or run [THR-03](../queries/threats/THR-03-accounts-to-review.kql). Select the account and open it in Insights.
4. **Any alerts?** Open each alert in [M365-41](../queries/microsoft-365/M365-41-microsoft-365-alerts.kql) **[C]** in the [Microsoft Defender portal](https://security.microsoft.com/alerts).

A finding is a reason to look, not a proof. Write down harmless findings too, so that the next person does not check them again.

## Every week

Set the time range to 7 days. On the Overview tab, look at **How well are sign-ins protected?** in the view **Summary** for a share that drops. In the view **Activity**, look at **Pulse** for unusual peaks and at **What appeared for the first time?**

The other workbooks answer three weekly questions: who signs in without MFA ([jz-MfaGaps](../templates/jz-MfaGaps)), what apps can do and what changed on them ([jz-AppSecurity](../templates/jz-AppSecurity)), and what a report-only policy would stop ([jz-CAEvaluation](../templates/jz-CAEvaluation)).

| Area | Query | Look for | If you find it |
| --- | --- | --- | --- |
| Identity | [CHG-11](../queries/changes/CHG-11-role-assignments.kql) | A role nobody requested, especially with Critical = Yes | Ask the person in AssignedBy. Remove the role if it is not confirmed. |
| Identity | [CHG-31](../queries/changes/CHG-31-policy-and-location-changes.kql) | State = Off or Report-only, a new exclusion, or a new trusted location | Compare with your change records and revert if needed |
| Identity | [CHG-21](../queries/changes/CHG-21-tenant-setting-changes.kql) | A new domain, or security defaults turned off | Compare with your change records |
| Identity | [USR-44](../queries/users/USR-44-license-changes.kql) | Result = failure, or a license removed from a whole group | Resolve the conflict in the Problem column |
| Identity | [CHG-23](../queries/changes/CHG-23-all-object-changes.kql) | Deleted objects, or object types you do not expect | Ask the person in ChangedBy |
| Identity | [APP-31](../queries/apps/APP-31-app-permissions-granted.kql) | HighImpact = Yes for an app you do not know | Disable the app, then review its permissions |
| Identity | [USR-43](../queries/users/USR-43-invited-guests.kql), [CHG-22](../queries/changes/CHG-22-group-membership-changes.kql) | Unknown guests, or new members in sensitive groups | Confirm with the person who made the change |
| Sign-ins | [THR-11](../queries/threats/THR-11-password-spray.kql) | Signed in from this address afterwards | Treat the account as compromised, see the example below |
| Sign-ins | [LOC-11](../queries/locations/LOC-11-multiple-countries-or-ips.kql) | Countries where the user is not | Ask the user. A VPN or mobile network is a common harmless cause. |
| Sign-ins | [USR-23](../queries/users/USR-23-sign-ins-without-mfa.kql) | Admins or important apps without MFA | Extend your Conditional Access policy |
| Sign-ins | [USR-21](../queries/users/USR-21-mfa-registrations.kql) | A new MFA method the user does not recognize | Remove the method and treat the account as compromised |
| Sign-ins | [USR-11](../queries/users/USR-11-password-changes.kql) | A password reset nobody asked for, followed by a new MFA method | Ask the user and the admin who made the reset |
| Identity | [LOC-32](../queries/locations/LOC-32-device-changes.kql) | A device the user does not own, or a recovery key read without a reason | Disable the device, ask the person in ChangedBy |
| Email | [M365-32](../queries/microsoft-365/M365-32-inbox-rules-and-forwarding.kql) **[C]** | Risk = Forwards mail to an external address | Remove the rule and investigate the user |
| Email | [M365-33](../queries/microsoft-365/M365-33-mailbox-access-and-mail-flow.kql) **[C]** | Full access to the mailbox of a manager or finance | Confirm the business reason |
| Files | [M365-13](../queries/microsoft-365/M365-13-external-sharing.kql) **[C]** | Anyone links to sensitive files | Ask the owner, then remove the link |
| Files | [M365-11](../queries/microsoft-365/M365-11-file-downloads.kql), [M365-12](../queries/microsoft-365/M365-12-file-deletions.kql) **[C]** | One user far above the others | Check for a sync, a leaving employee or ransomware |
| Teams | [M365-21](../queries/microsoft-365/M365-21-teams-changes.kql) **[C]** | HasGuest = Yes in an internal team, or unknown apps | Confirm with the team owner |

## Every month

| Query | Look for | What to do |
| --- | --- | --- |
| [INV-11](../queries/inventory/INV-11-users-without-mfa.kql) **[C]** | Users without MFA, admins first | Ask them to register |
| [INV-12](../queries/inventory/INV-12-registered-mfa-methods.kql) **[C]** | Weak methods such as phone, or old methods nobody uses | Replace with a passkey or Authenticator, remove the rest |
| [USR-22](../queries/users/USR-22-sign-in-methods-used.kql) | Users who sign in only with a password | Move them to MFA, ideally a passkey |
| [INV-21](../queries/inventory/INV-21-inactive-accounts.kql) **[C]** | Accounts and guests inactive for 90 days | Disable them, delete later. Keep emergency access accounts. |
| [INV-31](../queries/inventory/INV-31-expiring-credentials.kql) **[C]** | Secrets that expire within 30 days | Plan the renewal with the app owner |
| [APP-21](../queries/apps/APP-21-new-app-registrations.kql) | Apps nobody owns | Find an owner or remove the app |

Outside this kit, also check:

- [Microsoft Secure Score](https://security.microsoft.com/securescore) for recommended settings
- [Service health](https://admin.microsoft.com/#/servicehealth) for Microsoft 365 outages
- The list of current Global Administrators in the [Entra admin center](https://entra.microsoft.com). CHG-11 shows only changes, not who already has a role.

## Example: is this account compromised?

Made-up case: [THR-11](../queries/threats/THR-11-password-spray.kql) shows a possible spray from 203.0.113.10 with one successful sign-in by anna@contoso.com.

1. Set `user` to `anna@contoso.com` in [USR-01](../queries/users/USR-01-user-timeline.kql). For sign-ins and Entra changes, use the **Insights** tab of jz-EntraOverview.
2. Read the timeline from the first sign-in from that IP:

   | Time | Source | Event | Detail |
   | --- | --- | --- | --- |
   | 09:14 | Exchange | New-InboxRule | Forwards mail to an external address |
   | 09:06 | Entra audit | User registered security info | New authenticator app |
   | 09:02 | Sign-in | Office 365 Exchange Online | Success from 203.0.113.10 |

3. A sign-in from an unknown IP, then a new MFA method, then a forwarding rule is a typical account takeover. Act now:
   1. Disable the account and revoke its sessions.
   2. Reset the password and remove the unknown MFA method.
   3. Delete the inbox rule.
   4. Check [M365-11](../queries/microsoft-365/M365-11-file-downloads.kql), [M365-13](../queries/microsoft-365/M365-13-external-sharing.kql) and [APP-31](../queries/apps/APP-31-app-permissions-granted.kql) for what else the account did.
4. Search for 203.0.113.10 in [USR-31](../queries/users/USR-31-failed-sign-ins-by-user.kql) to find other affected users.

## Keep a record

Note the date, who checked, what was found and what was done. Keep this in your own system, never in this repository.
