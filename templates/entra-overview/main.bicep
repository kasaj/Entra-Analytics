// Deploys the Entra ID overview workbook on top of an existing Log Analytics workspace.

@description('Resource ID of an existing Log Analytics workspace.')
param workspaceResourceId string

@description('Workbook name shown in the portal.')
param displayName string = 'Entra ID and Microsoft 365 overview'

param location string = resourceGroup().location

var version = '0.7.1'

// Each key matches a "name" in layout.json.
var queries = {
  'OVERVIEW-01': loadTextContent('../../queries/OVERVIEW-01-control-summary.kql')
  'OVERVIEW-03': loadTextContent('../../queries/OVERVIEW-03-sign-in-trend.kql')
  'OVERVIEW-02': loadTextContent('../../queries/OVERVIEW-02-data-freshness.kql')
  'ALERT-01': loadTextContent('../../queries/ALERT-01-microsoft-365-alerts.kql')
  'ADMIN-01': loadTextContent('../../queries/ADMIN-01-role-assignments.kql')
  'ADMIN-05': loadTextContent('../../queries/ADMIN-05-policy-and-location-changes.kql')
  'ADMIN-06': loadTextContent('../../queries/ADMIN-06-tenant-setting-changes.kql')
  'ADMIN-08': loadTextContent('../../queries/ADMIN-08-app-permissions-granted.kql')
  'APP-06': loadTextContent('../../queries/APP-06-new-app-registrations.kql')
  'ACCOUNT-08': loadTextContent('../../queries/ACCOUNT-08-new-users-and-groups.kql')
  'ACCOUNT-06': loadTextContent('../../queries/ACCOUNT-06-deleted-or-disabled-accounts.kql')
  'GUEST-01': loadTextContent('../../queries/GUEST-01-invited-guests.kql')
  'GROUP-01': loadTextContent('../../queries/GROUP-01-group-membership-changes.kql')
  'LICENSE-01': loadTextContent('../../queries/LICENSE-01-license-changes.kql')
  'OBJECT-01': loadTextContent('../../queries/OBJECT-01-all-object-changes.kql')
  'DEVICE-01': loadTextContent('../../queries/DEVICE-01-device-changes.kql')
  'AUTH-09': loadTextContent('../../queries/AUTH-09-failed-sign-ins-by-user.kql')
  'AUTH-02': loadTextContent('../../queries/AUTH-02-password-spray.kql')
  'SIGNIN-01': loadTextContent('../../queries/SIGNIN-01-multiple-countries-or-ips.kql')
  'AUTH-08': loadTextContent('../../queries/AUTH-08-sign-ins-without-mfa.kql')
  'CA-02': loadTextContent('../../queries/CA-02-conditional-access-blocks.kql')
  'ACCOUNT-04': loadTextContent('../../queries/ACCOUNT-04-mfa-registrations.kql')
  'ACCOUNT-09': loadTextContent('../../queries/ACCOUNT-09-password-changes.kql')
  'AUTH-10': loadTextContent('../../queries/AUTH-10-sign-in-methods-used.kql')
  'DATA-01': loadTextContent('../../queries/DATA-01-file-downloads.kql')
  'DATA-02': loadTextContent('../../queries/DATA-02-file-deletions.kql')
  'SHARE-01': loadTextContent('../../queries/SHARE-01-external-sharing.kql')
  'TEAMS-01': loadTextContent('../../queries/TEAMS-01-teams-changes.kql')
  'MAIL-02': loadTextContent('../../queries/MAIL-02-inbox-rules-and-forwarding.kql')
  'MAIL-03': loadTextContent('../../queries/MAIL-03-mailbox-access-and-mail-flow.kql')
  'MAIL-01': loadTextContent('../../queries/MAIL-01-message-trace.kql')
  'POSTURE-01': loadTextContent('../../queries/POSTURE-01-users-without-mfa.kql')
  'POSTURE-03': loadTextContent('../../queries/POSTURE-03-registered-mfa-methods.kql')
  'POSTURE-02': loadTextContent('../../queries/POSTURE-02-inactive-accounts.kql')
  'APP-07': loadTextContent('../../queries/APP-07-expiring-credentials.kql')
  'USER-01': loadTextContent('../../queries/USER-01-user-timeline.kql')
}

var layout = json(loadTextContent('layout.json'))

// Insert the queries and connect them to the workbook's time range and user parameters.
var items = map(layout.items, i => contains(queries, i.name)
  ? union(i, { content: { query: replace(replace(queries[i.name], 'let lookback = 7d;', 'let lookback = {Lookback};'), 'let user = "";', 'let user = "{User}";') } })
  : i)

var content = union(layout, {
  items: items
  fallbackResourceIds: [workspaceResourceId]
})

resource workbook 'Microsoft.Insights/workbooks@2022-04-01' = {
  // Stable GUID per resource group, so redeploying updates the same workbook.
  // Do not change the seed text: existing deployments would get a second workbook.
  name: guid(resourceGroup().id, 'entra-prehled')
  location: location
  kind: 'shared'
  properties: {
    displayName: displayName
    category: 'workbook'
    sourceId: workspaceResourceId
    version: version
    serializedData: replace(string(content), '__VERSION__', version)
  }
}

output workbookId string = workbook.id
