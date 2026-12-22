# Coverage

What this project monitors, what it does not, and why. Use it to decide what to add next.

| Mark | Meaning |
| --- | --- |
| ✅ | In a workbook. Without another name it is [jz-EntraOverview](../templates/jz-EntraOverview). |
| 🔎 | Only as a query |
| **[C]** | Needs the [log collector](../collector) |
| ❌ | Not covered |

## Users

| What | Covered | Where, or why not |
| --- | --- | --- |
| Password changes and resets, who did them | ✅ | Users, [USR-11](../queries/users/USR-11-password-changes.kql) |
| Many or repeated resets | ✅ | THR-27, THR-28 |
| Step where users give up a reset | ❌ | The log has many technical steps. Only blocked and failed resets are counted. |
| Passwords rejected as weak | ❌ | Not tested. No such record seen yet. |
| Old passwords | ❌ | The date is in the directory, not in the logs. The collector does not read it. |
| MFA added, removed, failed | ✅ | Users, THR-21 to 26 |
| Methods that users really sign in with | 🔎 | [USR-22](../queries/users/USR-22-sign-in-methods-used.kql) |
| Users without MFA | 🔎 **[C]** | [INV-11](../queries/inventory/INV-11-users-without-mfa.kql) |
| Failed, locked and disabled accounts | ✅ | Users, THR-11 to 16 |
| Sign-ins at unusual hours | ❌ | Needs normal working hours of every user |
| New, deleted, short-lived accounts | ✅ | Users, THR-47 |
| Inactive accounts and guests | 🔎 **[C]** | [INV-21](../queries/inventory/INV-21-inactive-accounts.kql) |
| Account active again after 90 days | ❌ | Needs more than 90 days of logs |
| Licenses on inactive accounts | ❌ | Needs prices and a list of licenses |

## Locations

| What | Covered | Where, or why not |
| --- | --- | --- |
| Places, map, IP addresses, devices | ✅ | Locations |
| New or unexpected country, impossible travel | ✅ | THR-31 to 33, THR-38 |
| Old protocols, device code, ROPC | ✅ | Locations, THR-34 to 36 |
| New device of a user | ❌ | Most browsers do not send a device ID, so the result would be mostly noise |
| Providers where you do not expect people | ❌ | The number of the provider is shown. A list of data centers would need regular updates. |

## Apps

| What | Covered | Where, or why not |
| --- | --- | --- |
| App use, service principals, consents | ✅ | Apps |
| New credentials, owners, permissions, redirect addresses | ✅ | Apps, THR-51 to 56 |
| App from a new IP address, app backdoor | ✅ | THR-53, THR-57 |
| Secrets that expire soon | 🔎 **[C]** | [INV-31](../queries/inventory/INV-31-expiring-credentials.kql) |
| Apps without an owner, unused permissions | ❌ | Needs a regular export of all apps and permissions |
| AI agents: sign-ins and changes | ✅ | Apps, THR-63. Tested with made-up records only. |
| AI agents: list, sponsor, normal volume | ❌ | Needs a regular export of agents |
| Microsoft Graph: calls by app | ✅ | Apps. Tested without real records. |
| Microsoft Graph: unusual mass reading | ❌ | Needs a normal volume to compare with |

## Changes

| What | Covered | Where, or why not |
| --- | --- | --- |
| Admin roles, PIM | ✅ | Changes, THR-41, THR-42, THR-49 |
| Emergency accounts | ✅ | THR-48, after you fill in the accounts |
| Number of Global Administrators, unused roles | ❌ | The log shows changes, not who has a role. Check the Entra admin center. |
| Policies, named locations, settings, domains, partners | ✅ | Changes, THR-43 to 45 |
| Results of policies, report-only impact | ✅ | Changes, [jz-CAEvaluation](../templates/jz-CAEvaluation), [CHG-33](../queries/changes/CHG-33-policy-results.kql) |
| Accounts excluded from policies | ❌ | Needs an export of the policies |
| Changes in groups you mark as sensitive | ❌ | All groups are shown, without a mark |
| Many deletions at once | ✅ | THR-46 |
| Files, sharing, Teams, email | 🔎 **[C]** | Numbers are in Changes, details in [Microsoft 365 queries](../queries/microsoft-365) |

## Threats

| What | Covered | Where, or why not |
| --- | --- | --- |
| Risks detected by Microsoft | ✅ | Users, THR-61 to 63 |
| Account takeover after a help desk reset | ✅ | THR-23 |
| Account takeover from a new country | ✅ | THR-24 |
| App backdoor, misuse of a new role | ✅ | THR-53, THR-49 |
| Events of one account in order, across logs | ✅ | Overview, [THR-03](../queries/threats/THR-03-accounts-to-review.kql) |
| Malicious app that reads data in bulk | ❌ | Needs Microsoft Graph activity and a normal volume |
| Alerts by email or chat | ❌ | A workbook only shows data. Create alert rules in Azure Monitor from the [rules](rules.md). |

## Manual report

The [manual report](../manual-report) uses the same rules, except THR-62 and THR-63. It reads the current state directly, so it also shows what the workbooks do not have or need the collector for:

| What | Where |
| --- | --- |
| Who is an admin, number of Global Administrators | Impact |
| Accounts excluded from policies | Impact. Groups are shown by ID. |
| Users without MFA, unused accounts | Impact |
| Expiring secrets, number of owners of every app | Impact |
| What every app is allowed to do | Impact. Application permissions for Microsoft Graph only. |

It also checks 28 settings, lists what to look at every day, week and month, compares the period with earlier days, shows events on a timeline and in a map of connections, and has a profile of every user, app and IP address.

It does not read files, Teams, email or calls to Microsoft Graph.

## Limits

- **An empty list is not proof.** Check the status of the rule and whether the log arrives.
- **Same time is not the same cause.** Stories and the pulse put events next to each other. A person has to decide if they belong together.
- **Places are approximate.** VPNs, mobile networks and cloud services change them.
- **Audit records often have the IP address of a Microsoft service**, not of the person.
- **Personal data.** The workbooks show where people sign in and what they do. Limit who can open the workspace.
