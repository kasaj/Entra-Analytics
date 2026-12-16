// Deploys the log collector: custom tables, a data collection rule and an Automation runbook.
// Deploy to the resource group that contains the Log Analytics workspace.

@description('Name of the existing Log Analytics workspace in this resource group.')
param workspaceName string

@description('Region. Must match the workspace region.')
param location string = resourceGroup().location

@description('Name of the new Automation account.')
param automationAccountName string = 'entra-log-collector'

@description('Collect the last sign-in date and MFA registration of every user once a day.')
param collectUsers bool = true

@description('Collect the registration date and last use of every MFA method once a day. Needs permission to read authentication methods.')
param collectMfaMethods bool = false

@description('Collect selected Exchange, SharePoint, OneDrive, Teams and alert events every hour.')
param collectM365Audit bool = true

@description('Collect email message trace every hour. Contains sender and recipient addresses.')
param collectMessageTrace bool = false

@description('Set to false when you redeploy. Keeps the existing schedules and collection progress.')
param firstDeployment bool = true

@description('Where to download the runbook from.')
param runbookUri string = 'https://raw.githubusercontent.com/kasaj/Entra-analytics/main/collector/Collect-Logs.ps1'

@description('Do not change. Used to start the schedules shortly after deployment.')
param deploymentTime string = utcNow()

var runbookVersion = '1.0.0'

var tables = {
  EntraAppCredentials_CL: [
    { name: 'TimeGenerated', type: 'datetime' }
    { name: 'AppId', type: 'string' }
    { name: 'AppName', type: 'string' }
    { name: 'CredentialType', type: 'string' }
    { name: 'CredentialName', type: 'string' }
    { name: 'KeyId', type: 'string' }
    { name: 'StartDate', type: 'datetime' }
    { name: 'EndDate', type: 'datetime' }
  ]
  EntraUsers_CL: [
    { name: 'TimeGenerated', type: 'datetime' }
    { name: 'UserId', type: 'string' }
    { name: 'UserPrincipalName', type: 'string' }
    { name: 'DisplayName', type: 'string' }
    { name: 'UserType', type: 'string' }
    { name: 'Enabled', type: 'boolean' }
    { name: 'Licensed', type: 'boolean' }
    { name: 'Created', type: 'datetime' }
    { name: 'LastSuccessfulSignIn', type: 'datetime' }
    { name: 'LastSignInAttempt', type: 'datetime' }
    { name: 'IsAdmin', type: 'boolean' }
    { name: 'IsMfaRegistered', type: 'boolean' }
    { name: 'MfaMethods', type: 'string' }
  ]
  EntraMfaMethods_CL: [
    { name: 'TimeGenerated', type: 'datetime' }
    { name: 'UserId', type: 'string' }
    { name: 'UserPrincipalName', type: 'string' }
    { name: 'Method', type: 'string' }
    { name: 'MethodId', type: 'string' }
    { name: 'DeviceName', type: 'string' }
    { name: 'Created', type: 'datetime' }
    { name: 'LastUsed', type: 'datetime' }
  ]
  M365Audit_CL: [
    { name: 'TimeGenerated', type: 'datetime' }
    { name: 'EventTime', type: 'datetime' }
    { name: 'Workload', type: 'string' }
    { name: 'Operation', type: 'string' }
    { name: 'UserId', type: 'string' }
    { name: 'ClientIP', type: 'string' }
    { name: 'ObjectId', type: 'string' }
    { name: 'SiteUrl', type: 'string' }
    { name: 'FileName', type: 'string' }
    { name: 'UserAgent', type: 'string' }
    { name: 'ResultStatus', type: 'string' }
    { name: 'Details', type: 'dynamic' }
    { name: 'RecordId', type: 'string' }
  ]
  MessageTrace_CL: [
    { name: 'TimeGenerated', type: 'datetime' }
    { name: 'EventTime', type: 'datetime' }
    { name: 'Sender', type: 'string' }
    { name: 'Recipient', type: 'string' }
    { name: 'Status', type: 'string' }
    { name: 'SizeBytes', type: 'long' }
    { name: 'FromIP', type: 'string' }
    { name: 'ToIP', type: 'string' }
    { name: 'MessageId', type: 'string' }
    { name: 'TraceId', type: 'string' }
  ]
}

var dailySources = join(concat(['AppCredentials'], collectUsers ? ['Users'] : [], collectMfaMethods ? ['MfaMethods'] : []), ',')
var hourlySources = join(concat(collectM365Audit ? ['M365Audit'] : [], collectMessageTrace ? ['MessageTrace'] : []), ',')

resource workspace 'Microsoft.OperationalInsights/workspaces@2022-10-01' existing = {
  name: workspaceName
}

resource customTables 'Microsoft.OperationalInsights/workspaces/tables@2022-10-01' = [for table in items(tables): {
  parent: workspace
  name: table.key
  properties: {
    schema: {
      name: table.key
      columns: table.value
    }
  }
}]

resource rule 'Microsoft.Insights/dataCollectionRules@2023-03-11' = {
  name: '${automationAccountName}-dcr'
  location: location
  kind: 'Direct'
  properties: {
    streamDeclarations: toObject(items(tables), t => 'Custom-${t.key}', t => { columns: t.value })
    destinations: {
      logAnalytics: [{ name: 'workspace', workspaceResourceId: workspace.id }]
    }
    dataFlows: [for table in items(tables): {
      streams: ['Custom-${table.key}']
      destinations: ['workspace']
      outputStream: 'Custom-${table.key}'
      transformKql: 'source'
    }]
  }
  dependsOn: [customTables]
}

resource account 'Microsoft.Automation/automationAccounts@2024-10-23' = {
  name: automationAccountName
  location: location
  identity: { type: 'SystemAssigned' }
  properties: {
    sku: { name: 'Basic' }
    disableLocalAuth: true
  }
}

// Lets the collector write through this rule only.
resource writeLogs 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(rule.id, account.id, 'Monitoring Metrics Publisher')
  scope: rule
  properties: {
    principalId: account.identity.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', '3913510d-42f4-4e42-8a64-420c390055eb')
  }
}

resource endpoint 'Microsoft.Automation/automationAccounts/variables@2024-10-23' = {
  parent: account
  name: 'DcrEndpoint'
  properties: { value: '"${rule.properties.endpoints.logsIngestion}"', isEncrypted: false }
}

resource ruleId 'Microsoft.Automation/automationAccounts/variables@2024-10-23' = {
  parent: account
  name: 'DcrImmutableId'
  properties: { value: '"${rule.properties.immutableId}"', isEncrypted: false }
}

resource progress 'Microsoft.Automation/automationAccounts/variables@2024-10-23' = [for name in ['LastAuditSharePoint', 'LastAuditExchange', 'LastAuditGeneral', 'LastMessageTrace']: if (firstDeployment) {
  parent: account
  name: name
  properties: { value: '""', isEncrypted: false }
}]

resource runtime 'Microsoft.Automation/automationAccounts/runtimeEnvironments@2024-10-23' = {
  parent: account
  name: 'PowerShell-74'
  location: location
  properties: {
    runtime: { language: 'PowerShell', version: '7.4' }
  }
}

resource runbook 'Microsoft.Automation/automationAccounts/runbooks@2024-10-23' = {
  parent: account
  name: 'Collect-Logs'
  location: location
  properties: {
    runbookType: 'PowerShell'
    runtimeEnvironment: runtime.name
    publishContentLink: { uri: runbookUri, version: runbookVersion }
  }
}

resource daily 'Microsoft.Automation/automationAccounts/schedules@2024-10-23' = if (firstDeployment) {
  parent: account
  name: 'Daily'
  properties: { frequency: 'Day', interval: 1, startTime: dateTimeAdd(deploymentTime, 'PT1H'), timeZone: 'Etc/UTC' }
}

resource hourly 'Microsoft.Automation/automationAccounts/schedules@2024-10-23' = if (firstDeployment && !empty(hourlySources)) {
  parent: account
  name: 'Hourly'
  properties: { frequency: 'Hour', interval: 1, startTime: dateTimeAdd(deploymentTime, 'PT1H'), timeZone: 'Etc/UTC' }
}

resource dailyJob 'Microsoft.Automation/automationAccounts/jobSchedules@2024-10-23' = if (firstDeployment) {
  parent: account
  name: guid(account.id, 'Daily')
  properties: { runbook: { name: runbook.name }, schedule: { name: daily.name }, parameters: { Sources: dailySources } }
}

resource hourlyJob 'Microsoft.Automation/automationAccounts/jobSchedules@2024-10-23' = if (firstDeployment && !empty(hourlySources)) {
  parent: account
  name: guid(account.id, 'Hourly')
  properties: { runbook: { name: runbook.name }, schedule: { name: hourly.name }, parameters: { Sources: hourlySources } }
}

@description('Pass this to Grant-Permissions.ps1.')
output collectorPrincipalId string = account.identity.principalId
