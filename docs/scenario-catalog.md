# Scenario catalog

What to monitor in Entra ID and Microsoft 365, and which table holds the signal. Linked IDs have a ready query. The rest are ideas: no query exists yet and the signal has not been tested.

## Sign-ins and locations

| ID | Scenario | Signal | Tables |
| --- | --- | --- | --- |
| [SIGNIN-01](../queries/SIGNIN-01-multiple-countries-or-ips.kql) | Multiple IPs or countries | Distinct IPAddress and countryOrRegion values per user per day | SigninLogs |
| SIGNIN-02 | Impossible travel | Two successful sign-ins from distant countries, too close in time to travel | SigninLogs |
| SIGNIN-03 | New country or IP | Country or IP the user has not used in the baseline period | SigninLogs |
| SIGNIN-04 | Anonymizing IP, Tor, hosting | RiskEventTypes contains anonymizedIPAddress, or the IP belongs to a VPS provider | SigninLogs, AADUserRiskEvents |
| SIGNIN-05 | Outside working hours | TimeGenerated outside 7:00-19:00 or on a weekend | SigninLogs |
| SIGNIN-06 | New device, OS or browser | DeviceDetail and UserAgent the user has not used before | SigninLogs |
| SIGNIN-07 | Legacy authentication | ClientAppUsed is not Browser or Mobile Apps and Desktop clients | SigninLogs, AADNonInteractiveUserSignInLogs |
| SIGNIN-08 | Hidden app sign-ins | Non-interactive success from an IP the user never uses interactively | AADNonInteractiveUserSignInLogs |

## Password and MFA attacks

Most of these rely on ResultType, the sign-in error code.

| ID | Scenario | Signal | Tables |
| --- | --- | --- | --- |
| AUTH-01 | Wrong password | ResultType 50126 | SigninLogs |
| [AUTH-02](../queries/AUTH-02-password-spray.kql) | Password spray | One IP, many accounts with 50126, few attempts per account | SigninLogs, AADNonInteractiveUserSignInLogs |
| AUTH-03 | Brute force | Many attempts on one account in a short time | SigninLogs |
| AUTH-04 | Locked accounts (Smart Lockout) | ResultType 50053 | SigninLogs |
| AUTH-05 | Second factor failed | ResultType 500121, details in AuthenticationDetails | SigninLogs |
| AUTH-06 | MFA fatigue | Series of denied or unanswered push notifications for one user | SigninLogs |
| AUTH-07 | Correct password, MFA failed | MFA prompt (50074, 50076) with no later success, or 500121. The password may be compromised. | SigninLogs |
| [AUTH-08](../queries/AUTH-08-sign-ins-without-mfa.kql) | Sign-in without MFA | AuthenticationRequirement is singleFactorAuthentication on a successful sign-in | SigninLogs |
| [AUTH-09](../queries/AUTH-09-failed-sign-ins-by-user.kql) | Failed sign-ins by user | ResultType other than 0 without normal prompts, AuthenticationRequirement | SigninLogs |
| [AUTH-10](../queries/AUTH-10-sign-in-methods-used.kql) | Sign-in methods really used | authenticationMethod in AuthenticationDetails | SigninLogs |

## Conditional Access

Policy results for each sign-in are in ConditionalAccessPolicies.

| ID | Scenario | Signal | Tables |
| --- | --- | --- | --- |
| CA-01 | Blocked by policy | ResultType 53003, ConditionalAccessStatus is failure | SigninLogs |
| [CA-02](../queries/CA-02-conditional-access-blocks.kql) | Which policies block whom | Expanded ConditionalAccessPolicies with result failure, by policy and user | SigninLogs |
| CA-03 | Report-only impact | Result is reportOnlyFailure: what the policy would block if enabled | SigninLogs |
| CA-04 | Device does not meet requirements | ResultType 53000 (not compliant) or 53001 (not domain joined) | SigninLogs |
| CA-05 | Blocked by location | ResultType 53003 for policies with named locations, compared with country | SigninLogs |
| CA-06 | Disabled account | ResultType 50057 | SigninLogs |
| CA-07 | Sensitive apps without coverage | ConditionalAccessStatus is notApplied for admin portals and critical apps | SigninLogs |

## Risk (ID Protection)

Requires Entra ID P2.

| ID | Scenario | Signal | Tables |
| --- | --- | --- | --- |
| RISK-01 | High or medium risk users | RiskLevel high or medium, RiskState atRisk | AADRiskyUsers |
| RISK-02 | Detection types | RiskEventType, for example leakedCredentials or unfamiliarFeatures | AADUserRiskEvents |
| RISK-03 | Risky but successful sign-ins | RiskLevelDuringSignIn medium or high with ResultType 0 | SigninLogs |
| RISK-04 | Risky admin sign-ins | Risky sign-in by an account with a privileged role | SigninLogs, AuditLogs |
| RISK-05 | Time to resolve risk | Time from detection to RiskState remediated or dismissed | AADRiskyUsers, AADUserRiskEvents |
| RISK-06 | Manually dismissed risk | RiskState dismissed, who dismissed it and when | AADRiskyUsers, AuditLogs |

## Accounts and passwords

Most of these rely on OperationName.

| ID | Scenario | Signal | Tables |
| --- | --- | --- | --- |
| [ACCOUNT-01](../queries/ACCOUNT-09-password-changes.kql) | Password changed by user | Change user password, Change password (self-service) | AuditLogs |
| [ACCOUNT-02](../queries/ACCOUNT-09-password-changes.kql) | Password reset by admin | Reset user password, initiated by an admin | AuditLogs |
| [ACCOUNT-03](../queries/ACCOUNT-09-password-changes.kql) | Self-service password reset | Reset password (self-service), including failed attempts | AuditLogs |
| [ACCOUNT-04](../queries/ACCOUNT-04-mfa-registrations.kql) | New MFA method | User registered security info | AuditLogs |
| [ACCOUNT-05](../queries/ACCOUNT-04-mfa-registrations.kql) | MFA method removed | User deleted security info, Admin deleted security info | AuditLogs |
| [ACCOUNT-06](../queries/ACCOUNT-06-deleted-or-disabled-accounts.kql) | Account deleted, disabled or restored | Delete user, Disable account, Enable account, Restore user | AuditLogs |
| ACCOUNT-07 | Inactive account is back | First successful sign-in after more than 60 days. Needs retention longer than 60 days. | SigninLogs |
| [ACCOUNT-08](../queries/ACCOUNT-08-new-users-and-groups.kql) | New users and groups | Add user, Add group, InitiatedBy | AuditLogs |
| [ACCOUNT-09](../queries/ACCOUNT-09-password-changes.kql) | All password changes | The operations from ACCOUNT-01 to ACCOUNT-03 in one list | AuditLogs |
| [GROUP-01](../queries/GROUP-01-group-membership-changes.kql) | Group membership changes | Add member to group, Remove member from group | AuditLogs |
| [LICENSE-01](../queries/LICENSE-01-license-changes.kql) | License changes on groups and users | Set group license, Change user license, Licensing Error Message | AuditLogs |
| [DEVICE-01](../queries/DEVICE-01-device-changes.kql) | Device changes and recovery keys | Add device, Delete device, Read BitLocker key | AuditLogs |
| [OBJECT-01](../queries/OBJECT-01-all-object-changes.kql) | Every object created, changed or deleted | The verb at the start of OperationName | AuditLogs |

## Admins and privileged roles

| ID | Scenario | Signal | Tables |
| --- | --- | --- | --- |
| [ADMIN-01](../queries/ADMIN-01-role-assignments.kql) | Role assignment | Add member to role, especially Global Administrator | AuditLogs |
| ADMIN-02 | PIM activation | Add member to role completed (PIM activation), duration and justification | AuditLogs |
| ADMIN-03 | Admin sign-in from a new country | Location baseline for privileged accounts only | SigninLogs, AuditLogs |
| ADMIN-04 | Admins without phishing-resistant MFA | AuthenticationDetails without FIDO2, Windows Hello or certificate | SigninLogs |
| [ADMIN-05](../queries/ADMIN-05-policy-and-location-changes.kql) | Conditional Access and named location changes | Add, Update or Delete conditional access policy or named location | AuditLogs |
| [ADMIN-06](../queries/ADMIN-06-tenant-setting-changes.kql) | Tenant setting changes | Set Company Information, Update authorization policy, domain federation changes | AuditLogs |
| ADMIN-07 | New apps and secrets | Add application, Add service principal credentials | AuditLogs |
| [ADMIN-08](../queries/ADMIN-08-app-permissions-granted.kql) | App permissions granted | Consent to application, Add app role assignment to service principal | AuditLogs |

## Guests (B2B)

Guests have UserType Guest.

| ID | Scenario | Signal | Tables |
| --- | --- | --- | --- |
| [GUEST-01](../queries/GUEST-01-invited-guests.kql) | New guests and who invited them | Invite external user, InitiatedBy | AuditLogs |
| GUEST-02 | Invitation accepted | Redeem external user invite | AuditLogs |
| GUEST-03 | Guest activity | Guest sign-ins by app, country and home tenant | SigninLogs |
| [GUEST-04](../queries/POSTURE-02-inactive-accounts.kql) | Guests inactive for 90 days | Last successful sign-in older than 90 days. Uses the date stored on the user, so short retention is enough. | EntraUsers_CL |
| GUEST-05 | Guests in privileged groups and roles | Add member to group or Add member to role where the target is a guest | AuditLogs |
| GUEST-06 | Guests from unexpected tenants | HomeTenantId is not a known partner | SigninLogs |

## Apps and service principals

| ID | Scenario | Signal | Tables |
| --- | --- | --- | --- |
| APP-01 | Service principal from unexpected IP | IPAddress outside the app's known ranges | AADServicePrincipalSignInLogs |
| APP-02 | Failed app sign-ins | ResultType other than 0, for example 7000215 (invalid secret) | AADServicePrincipalSignInLogs |
| [APP-03](../queries/ADMIN-08-app-permissions-granted.kql) | OAuth consent phishing | User consent to risky permissions such as Mail.Read or Files.ReadWrite.All | AuditLogs |
| APP-04 | New credentials on an existing app | Add service principal credentials outside planned rotation | AuditLogs |
| APP-05 | Unusual Graph API calls | One app reading users or mail in bulk | MicrosoftGraphActivityLogs |
| [APP-06](../queries/APP-06-new-app-registrations.kql) | New app registrations and enterprise apps | Add application, Add service principal | AuditLogs |
| [APP-07](../queries/APP-07-expiring-credentials.kql) | Expiring app credentials | EndDate of secrets and certificates | EntraAppCredentials_CL |

## Files, sharing, Teams and email

Requires the [log collector](../collector).

| ID | Scenario | Signal | Tables |
| --- | --- | --- | --- |
| [DATA-01](../queries/DATA-01-file-downloads.kql) | File downloads by user | FileDownloaded, FileSyncDownloadedFull | M365Audit_CL |
| [DATA-02](../queries/DATA-02-file-deletions.kql) | Mass file deletion | Many FileDeleted or FileRecycled events in one hour | M365Audit_CL |
| [SHARE-01](../queries/SHARE-01-external-sharing.kql) | External sharing | AnonymousLinkCreated, SharingInvitationCreated, guest AddedToSecureLink | M365Audit_CL |
| [TEAMS-01](../queries/TEAMS-01-teams-changes.kql) | Teams changes | TeamCreated, TeamDeleted, MemberAdded, MemberRoleChanged, AppInstalled | M365Audit_CL |
| [MAIL-01](../queries/MAIL-01-message-trace.kql) | Email message trace | Sender, recipient, delivery status | MessageTrace_CL |
| [MAIL-02](../queries/MAIL-02-inbox-rules-and-forwarding.kql) | Inbox rules and forwarding | New-InboxRule, UpdateInboxRules, Set-Mailbox with a forwarding address | M365Audit_CL |
| [MAIL-03](../queries/MAIL-03-mailbox-access-and-mail-flow.kql) | Mailbox access and mail flow | Add-MailboxPermission, New-TransportRule | M365Audit_CL |
| [ALERT-01](../queries/ALERT-01-microsoft-365-alerts.kql) | Microsoft 365 alerts | AlertTriggered | M365Audit_CL |

## Posture

Current state instead of events. Requires the [log collector](../collector).

| ID | Scenario | Signal | Tables |
| --- | --- | --- | --- |
| [POSTURE-01](../queries/POSTURE-01-users-without-mfa.kql) | Users without MFA | Enabled members with no registered MFA method | EntraUsers_CL |
| [POSTURE-02](../queries/POSTURE-02-inactive-accounts.kql) | Inactive accounts | Enabled accounts with no successful sign-in for 90 days | EntraUsers_CL |
| [POSTURE-03](../queries/POSTURE-03-registered-mfa-methods.kql) | Registered MFA methods | Registration date and last use of each method | EntraMfaMethods_CL |

## Overview

| ID | Scenario | Signal | Tables |
| --- | --- | --- | --- |
| [OVERVIEW-01](../queries/OVERVIEW-01-control-summary.kql) | Control summary | Number of events per check, this period and the previous one | All |
| [OVERVIEW-02](../queries/OVERVIEW-02-data-freshness.kql) | Data freshness | Newest record in each table | All |
| [OVERVIEW-03](../queries/OVERVIEW-03-sign-in-trend.kql) | Sign-in trend | Successful, failed and interrupted sign-ins per hour | SigninLogs |
| [USER-01](../queries/USER-01-user-timeline.kql) | User timeline | Everything one account did, in one list | SigninLogs, AuditLogs, M365Audit_CL |
| [INSIGHTS-01 to 12](../queries/README.md) | Entra Analytics | Identity, audit, places, and one user, group or service principal | All |

## Correlations

Chains of events for one account or IP in a short time.

| ID | Scenario | Signal | Tables |
| --- | --- | --- | --- |
| CORR-01 | Account takeover | Risky sign-in, then new MFA method, then password change or mailbox rule within 24 hours | SigninLogs, AuditLogs, M365Audit_CL |
| CORR-02 | Successful password spray | Spray from an IP, then a successful sign-in from the same IP | SigninLogs |
| CORR-03 | Successful MFA fatigue | Series of denied pushes, then an approved push from an unknown location | SigninLogs |
| CORR-04 | Privilege escalation | Admin in a new country, then role activation or assignment, then policy change | SigninLogs, AuditLogs |
| CORR-05 | Persistence through an app | Compromised user, then consent or new app, then service principal sign-in | AuditLogs, AADServicePrincipalSignInLogs |
| CORR-06 | Abused guest | New guest, then added to a sensitive group, then app access | AuditLogs, SigninLogs |
