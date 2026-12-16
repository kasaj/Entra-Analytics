# Monitoring checklist

Manual checks for Entra ID and Microsoft 365. Run the linked [queries](../queries) in Log Analytics. The [workbook](../templates) covers many of the same topics and is the quickest way to look into one account. Queries marked **[C]** need the [log collector](../collector).

The frequencies are a suggestion. Check more often if you have many users or admins.

## Every day

1. **Is data arriving?** [OVERVIEW-02](../queries/OVERVIEW-02-data-freshness.kql) should show **OK** for the logs you use. If a log is **Silent** or has **No data**, its checks prove nothing. Fix that first.
2. **What needs attention?** Read the Attention column in [OVERVIEW-01](../queries/OVERVIEW-01-control-summary.kql):

   | Attention | What to do |
   | --- | --- |
   | Review | Open the query in the last column and look at every record |
   | Increase | More than double the previous period. Find out why. |
   | Info | Normal activity. No action needed. |
   | OK | Nothing happened |
   | No data | The log is empty. The check could not run. |

3. **Any alerts?** Open each alert in [ALERT-01](../queries/ALERT-01-microsoft-365-alerts.kql) **[C]** in the [Microsoft Defender portal](https://security.microsoft.com/alerts).

## Every week

Set the time range to 7 days.

| Area | Query | Look for | If you find it |
| --- | --- | --- | --- |
| Identity | [ADMIN-01](../queries/ADMIN-01-role-assignments.kql) | A role nobody requested, especially with Critical = Yes | Ask the person in AssignedBy. Remove the role if it is not confirmed. |
| Identity | [ADMIN-05](../queries/ADMIN-05-policy-and-location-changes.kql) | State = Off or Report-only, a new exclusion, or a new trusted location | Compare with your change records and revert if needed |
| Identity | [ADMIN-06](../queries/ADMIN-06-tenant-setting-changes.kql) | A new domain, or security defaults turned off | Compare with your change records |
| Identity | [LICENSE-01](../queries/LICENSE-01-license-changes.kql) | Result = failure, or a license removed from a whole group | Resolve the conflict in the Problem column |
| Identity | [OBJECT-01](../queries/OBJECT-01-all-object-changes.kql) | Deleted objects, or object types you do not expect | Ask the person in ChangedBy |
| Identity | [ADMIN-08](../queries/ADMIN-08-app-permissions-granted.kql) | HighImpact = Yes for an app you do not know | Disable the app, then review its permissions |
| Identity | [GUEST-01](../queries/GUEST-01-invited-guests.kql), [GROUP-01](../queries/GROUP-01-group-membership-changes.kql) | Unknown guests, or new members in sensitive groups | Confirm with the person who made the change |
| Sign-ins | [AUTH-02](../queries/AUTH-02-password-spray.kql) | Possible spray with SuccessesAfterFailure above 0 | Treat the account as compromised, see the example below |
| Sign-ins | [SIGNIN-01](../queries/SIGNIN-01-multiple-countries-or-ips.kql) | Countries where the user is not | Ask the user. A VPN or mobile network is a common harmless cause. |
| Sign-ins | [AUTH-08](../queries/AUTH-08-sign-ins-without-mfa.kql) | Admins or important apps without MFA | Extend your Conditional Access policy |
| Sign-ins | [ACCOUNT-04](../queries/ACCOUNT-04-mfa-registrations.kql) | A new MFA method the user does not recognize | Remove the method and treat the account as compromised |
| Sign-ins | [ACCOUNT-09](../queries/ACCOUNT-09-password-changes.kql) | A password reset nobody asked for, followed by a new MFA method | Ask the user and the admin who made the reset |
| Identity | [DEVICE-01](../queries/DEVICE-01-device-changes.kql) | A device the user does not own, or a recovery key read without a reason | Disable the device, ask the person in ChangedBy |
| Email | [MAIL-02](../queries/MAIL-02-inbox-rules-and-forwarding.kql) **[C]** | Risk = Forwards mail to an external address | Remove the rule and investigate the user |
| Email | [MAIL-03](../queries/MAIL-03-mailbox-access-and-mail-flow.kql) **[C]** | Full access to the mailbox of a manager or finance | Confirm the business reason |
| Files | [SHARE-01](../queries/SHARE-01-external-sharing.kql) **[C]** | Anyone links to sensitive files | Ask the owner, then remove the link |
| Files | [DATA-01](../queries/DATA-01-file-downloads.kql), [DATA-02](../queries/DATA-02-file-deletions.kql) **[C]** | One user far above the others | Check for a sync, a leaving employee or ransomware |
| Teams | [TEAMS-01](../queries/TEAMS-01-teams-changes.kql) **[C]** | HasGuest = Yes in an internal team, or unknown apps | Confirm with the team owner |

## Every month

| Query | Look for | What to do |
| --- | --- | --- |
| [POSTURE-01](../queries/POSTURE-01-users-without-mfa.kql) **[C]** | Users without MFA, admins first | Ask them to register |
| [POSTURE-03](../queries/POSTURE-03-registered-mfa-methods.kql) **[C]** | Weak methods such as phone, or old methods nobody uses | Replace with a passkey or Authenticator, remove the rest |
| [AUTH-10](../queries/AUTH-10-sign-in-methods-used.kql) | Users who sign in only with a password | Move them to MFA, ideally a passkey |
| [POSTURE-02](../queries/POSTURE-02-inactive-accounts.kql) **[C]** | Accounts and guests inactive for 90 days | Disable them, delete later. Keep emergency access accounts. |
| [APP-07](../queries/APP-07-expiring-credentials.kql) **[C]** | Secrets that expire within 30 days | Plan the renewal with the app owner |
| [APP-06](../queries/APP-06-new-app-registrations.kql) | Apps nobody owns | Find an owner or remove the app |

Outside this kit, also check:

- [Microsoft Secure Score](https://security.microsoft.com/securescore) for recommended settings
- [Service health](https://admin.microsoft.com/#/servicehealth) for Microsoft 365 outages
- The list of current Global Administrators in the [Entra admin center](https://entra.microsoft.com). ADMIN-01 shows only changes, not who already has a role.

## Example: is this account compromised?

Made-up case: [AUTH-02](../queries/AUTH-02-password-spray.kql) shows a possible spray from 203.0.113.10 with one successful sign-in by anna@contoso.com.

1. Set `user` to `anna@contoso.com` in [USER-01](../queries/USER-01-user-timeline.kql). For sign-ins and Entra changes, you can also use the **Insights** tab of the workbook.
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
   4. Check [DATA-01](../queries/DATA-01-file-downloads.kql), [SHARE-01](../queries/SHARE-01-external-sharing.kql) and [ADMIN-08](../queries/ADMIN-08-app-permissions-granted.kql) for what else the account did.
4. Search for 203.0.113.10 in [AUTH-09](../queries/AUTH-09-failed-sign-ins-by-user.kql) to find other affected users.

## Keep a record

Note the date, who checked, what was found and what was done. Keep this in your own system, never in this repository.
