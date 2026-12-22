# Rules

<!-- Built by scripts/build.py from queries/threats. Do not edit. -->

There are 42 rules. Each one is a [query](../queries/threats) that you can run on its own. Thresholds are starting values: change them at the top of the query. The workbook [jz-EntraOverview](../templates/jz-EntraOverview) and the [manual report](../manual-report) use rules with the same IDs, see [differences](#differences).

A rule can end in these ways:

| Status | Meaning |
| --- | --- |
| Found | Something matched. It is a reason to look, not a proof of an attack. |
| Nothing found | The rule ran on real data and nothing matched |
| Log is empty | A table it needs has no records in the time range. Either nothing happened, or the log is not collected. |
| Needs history | The rule compares with the past and needs 7 days of logs before the time range |
| Not set up | Fill in **Emergency accounts** or **Expected countries** at the top of the workbook |
| No events | Only in the workbook: the log has older records, but none in the time range |

## Differences

- **The workbook has newer versions of some rules.** Its THR-43 also reports a new exclusion or a weaker grant control in a policy that is on. Rules that compare with the past always read the 30 days before the time range.
- **The manual report** does not have THR-62 and THR-63.

## Password attacks

| Rule | Severity | When it reports | What to do |
| --- | --- | --- | --- |
| [THR-11](../queries/threats/THR-11-password-spray.kql) Password spray | High | One IP address failed with a wrong password, a locked account or an unknown user name on 10 or more accounts within one clock hour. | Block the IP address. Reset the password of every account that signed in from it afterwards. |
| [THR-12](../queries/threats/THR-12-brute-force.kql) Many wrong passwords for one account | Medium | 20 or more sign-ins to one account failed with a wrong password or a locked account within one hour. | Ask the user. An old password saved in an app or a phone is a common harmless cause. |
| [THR-13](../queries/threats/THR-13-success-after-failures.kql) Signed in after many wrong passwords | High | 5 or more wrong passwords within one hour, then a successful sign-in to the same account within the next hour. | Ask the user whether it was them. If not, reset the password and revoke sessions. |
| [THR-14](../queries/threats/THR-14-user-name-guessing.kql) Guessing of user names | Medium | One IP address tried 10 or more user names that do not exist, within one clock hour. | Block the IP address if it is not yours. No account is at risk yet. |
| [THR-15](../queries/threats/THR-15-locked-accounts.kql) Locked account or blocked IP address | Low | Entra ID refused a sign-in with error 50053: too many wrong passwords, or an IP address with bad reputation. | Check whether the attempts came from the user. Smart Lockout unlocks the account by itself. |
| [THR-16](../queries/threats/THR-16-disabled-accounts.kql) Sign-in attempts to a disabled account | Low | Somebody tried to sign in to a disabled account (error 50057). | Check for a former employee, or a service that still uses the account. |

## MFA and account takeover

| Rule | Severity | When it reports | What to do |
| --- | --- | --- | --- |
| [THR-21](../queries/threats/THR-21-mfa-fatigue.kql) Many failed MFA prompts | High | 5 or more MFA prompts of one user were denied, missed or failed (error 500121) within 10 minutes. An attacker who knows the password can send prompts until the user approves one. | Ask the user. If they did not start the sign-ins, reset the password. Act at once if a prompt was approved. |
| [THR-22](../queries/threats/THR-22-user-reported-sign-in.kql) User reported a suspicious MFA prompt | Critical | A user marked an MFA prompt as not theirs. Somebody else knows the password. | Reset the password, revoke sessions and check the latest sign-ins of the user. |
| [THR-23](../queries/threats/THR-23-mfa-after-admin-reset.kql) New MFA method after an admin reset the password | High | The user registered an MFA method within 24 hours after an admin reset the password. An attacker who tricks the help desk does the same. | Confirm with the user, on a phone number you already know, that they asked for the reset. |
| [THR-24](../queries/threats/THR-24-mfa-after-new-country.kql) New MFA method after a sign-in from a new country | High | A sign-in with the correct password came from a country the user did not use before, and an MFA method was added within the next 24 hours. Needs 7 days of history. | Confirm with the user. If it was not them, remove the method, reset the password and revoke sessions. |
| [THR-25](../queries/threats/THR-25-temporary-access-pass.kql) Temporary Access Pass created | Medium | An admin created a Temporary Access Pass. Whoever has it can sign in as the user and add MFA methods. | Confirm that the user asked for it. |
| [THR-26](../queries/threats/THR-26-mfa-turned-off.kql) MFA turned off for a user | High | Per-user MFA was turned off. Conditional Access or security defaults can still ask for MFA. | Confirm the reason with the person who did it. |
| [THR-27](../queries/threats/THR-27-bulk-password-resets.kql) One admin reset many passwords | High | One admin reset the passwords of 10 or more accounts within one clock hour. | Confirm that it was planned. If not, disable the admin account. |
| [THR-28](../queries/threats/THR-28-repeated-password-resets.kql) Password reset again and again | Low | The password of one account was reset 3 or more times within 7 days, by an admin or by the user. | Ask the user what goes wrong. It can also be somebody who tries to take over the account. |

## Unusual places and clients

| Rule | Severity | When it reports | What to do |
| --- | --- | --- | --- |
| [THR-31](../queries/threats/THR-31-impossible-travel.kql) Impossible travel | Medium | Two sign-ins with the correct password, more than 500 km apart, at a speed above 900 km/h. The place comes from the IP address, so a VPN is the most common cause. | Ask the user about a VPN. If they do not use one, reset the password and revoke sessions. |
| [THR-32](../queries/threats/THR-32-new-country.kql) First sign-in from a new country | Medium | A user signed in from a country they did not use in the 30 days of logs before the time range. Users without earlier sign-ins are left out. Needs 7 days of history. | Ask the user whether they travel or use a VPN. |
| [THR-33](../queries/threats/THR-33-unexpected-country.kql) Sign-in from a country you do not expect | Medium | A successful sign-in from a country that is not in your list of expected countries. Needs expected countries. | Ask the user. Consider a Conditional Access policy that blocks the country. |
| [THR-34](../queries/threats/THR-34-legacy-authentication.kql) Sign-in with an old protocol | Medium | A successful sign-in with IMAP, POP, SMTP or another old protocol. These protocols cannot ask for MFA. | Move the user or device to a modern app, then block legacy authentication. |
| [THR-35](../queries/threats/THR-35-device-code-flow.kql) Sign-in with a device code | Medium | A successful sign-in where the user typed a code on another device. Attackers send such codes by email or chat. | Ask the user where the code came from. Block device code flow if nobody needs it. |
| [THR-36](../queries/threats/THR-36-password-sent-to-app.kql) App handles the password directly | Low | A successful sign-in with the ROPC flow: the app gets the password and sends it on, so MFA is not possible. | Ask the owner of the app to use a modern sign-in. |
| [THR-37](../queries/threats/THR-37-many-ip-addresses.kql) Many IP addresses within one hour | Low | One user signed in from 5 or more IP addresses within one clock hour. Mobile networks and VPNs do this too. | Check the places in Locations. Look for addresses the user does not know. |
| [THR-38](../queries/threats/THR-38-two-countries.kql) Two countries within one hour | Low | A user passed the password check from two countries within one hour. Close to a border or with a VPN this is normal. | Ask the user about a VPN. |

## Admins and protection

| Rule | Severity | When it reports | What to do |
| --- | --- | --- | --- |
| [THR-41](../queries/threats/THR-41-powerful-role.kql) Powerful admin role assigned | High | Somebody got a role that can take over the organization or weaken its protection, for example Global Administrator. Includes eligible roles in PIM. | Confirm with the person who assigned it. Remove the role if nobody asked for it. |
| [THR-42](../queries/threats/THR-42-role-outside-pim.kql) Admin role assigned outside PIM | Medium | A permanent role was given directly although the organization uses Privileged Identity Management (PIM). Only organizations with PIM log this event. | Replace it with an eligible role, or confirm the exception. |
| [THR-43](../queries/threats/THR-43-protection-weakened.kql) Sign-in protection turned off | High | An enabled Conditional Access policy was deleted, disabled or set to report-only, or security defaults were turned off. Turning off security defaults is normal when Conditional Access policies replace them. | Confirm that it was planned and that another policy still requires MFA. |
| [THR-44](../queries/threats/THR-44-domain-or-federation.kql) Domain or federation changed | High | A domain was added, verified or removed, or its sign-in method changed. Attackers use a federated domain to sign in as anyone. | Confirm the change with the person who made it. Check the sign-in method of every domain. |
| [THR-45](../queries/threats/THR-45-cross-tenant-access.kql) Cross-tenant access changed | Medium | Settings that decide which other organizations can work with yours, or whose MFA you trust, were changed. | Confirm the change and check which organization it concerns. |
| [THR-46](../queries/threats/THR-46-bulk-deletion.kql) Many objects deleted at once | High | One account deleted 10 or more users, groups, apps or devices within one clock hour. | Confirm that it was planned. Deleted users, Microsoft 365 groups and apps can be restored for 30 days. |
| [THR-47](../queries/threats/THR-47-short-lived-account.kql) Account created and deleted within a day | Medium | A user account existed for less than 24 hours. Attackers do this to hide. Tests do it too. | Ask the person who created it. Check what the account did. |
| [THR-48](../queries/threats/THR-48-emergency-account.kql) Emergency account used or changed | Critical | An emergency (break-glass) account signed in, failed to sign in or was changed. Nobody should touch it on a normal day. Needs emergency accounts. | Find out who used it and why. If nobody knows, treat it as an attack. |
| [THR-49](../queries/threats/THR-49-new-admin-changes-protection.kql) New admin changed protection or created accounts | High | An account got an admin role and within 24 hours changed Conditional Access or security defaults, or created another user. | Confirm with the person and with whoever assigned the role. |

## Apps and permissions

| Rule | Severity | When it reports | What to do |
| --- | --- | --- | --- |
| [THR-51](../queries/threats/THR-51-powerful-app-permission.kql) Powerful app permission granted | High | An app got a permission that can read or change mail, files, users or roles, for example Mail.ReadWrite or Directory.ReadWrite.All. | Confirm who needs the app. Remove the permission if nobody does. |
| [THR-52](../queries/threats/THR-52-new-app-credential.kql) New secret or certificate on an app | Medium | A secret or certificate was added to an app. Anyone who has it can sign in as the app. | Confirm with the owner of the app that the change was planned. |
| [THR-53](../queries/threats/THR-53-app-backdoor.kql) New app credential, then a sign-in from a new IP address | High | An app that already signed in before got a new secret or certificate, and within 7 days it signed in from an IP address it had not used. | Confirm with the owner. If nobody knows, remove the credential and check what the app did. |
| [THR-54](../queries/threats/THR-54-app-owner.kql) New owner of an app | Medium | Somebody became an owner of an app. An owner can add a secret and then sign in as the app. | Confirm with the previous owner. |
| [THR-55](../queries/threats/THR-55-insecure-redirect.kql) Unsafe redirect address on an app | Medium | An app got a redirect address without HTTPS or with a wildcard. An attacker could receive its sign-in tokens there. Addresses of the local computer are left out. | Ask the owner of the app to correct the address. |
| [THR-56](../queries/threats/THR-56-admin-consent.kql) Admin consent for the whole organization | Medium | An admin allowed an app for all users. Nobody will be asked again. | Confirm that the app is approved and check its permissions. |
| [THR-57](../queries/threats/THR-57-app-new-ip.kql) App signed in from a new IP address | Medium | An app signed in from an IP address it did not use in the 30 days of logs before the time range. Cloud services change addresses often. Apps without earlier sign-ins are left out. Needs 7 days of history. | Compare the address with the place where the app runs. |
| [THR-58](../queries/threats/THR-58-app-credential-fails.kql) App uses a wrong or expired secret | Low | An app failed to sign in 3 or more times because its secret or certificate is wrong or expired. | Renew the credential. If the app should not exist any more, remove it. |

## Microsoft risk detections

| Rule | Severity | When it reports | What to do |
| --- | --- | --- | --- |
| [THR-61](../queries/threats/THR-61-risky-user.kql) Microsoft detected a risk for a user | High | Entra ID Protection found something suspicious, for example a leaked password or an anonymous IP address, and the risk is still open. Without Entra ID P2 the risk level is hidden. | Open the user in Entra ID Protection. Confirm the risk or dismiss it. |
| [THR-62](../queries/threats/THR-62-risky-app.kql) Microsoft detected a risk for an app | High | Entra ID Protection marked an app as risky and the risk is still open. Needs Workload ID Premium for full details. | Open the app in Entra ID Protection. Replace its credentials if the risk is real. |
| [THR-63](../queries/threats/THR-63-risky-agent.kql) Microsoft detected a risk for an AI agent | High | Entra ID Protection marked an AI agent as risky and the risk is still open. | Open the agent in Entra ID Protection. Disable it if the risk is real. |
