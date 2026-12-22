// Deploys the workbooks by Jan Žák (honzabfu) on top of an existing Log Analytics workspace.
// The .workbook files are exact copies from https://github.com/honzabfu/jz-scripts-pub, MIT License, see LICENSE in this folder.

@description('Resource ID of an existing Log Analytics workspace.')
param workspaceResourceId string

@description('Optional: break-glass accounts for jz-EntraOverview. Full sign-in names, separated by commas.')
param emergencyAccounts string = ''

@description('Optional: countries you expect sign-ins from, for jz-EntraOverview. Two-letter codes, separated by commas.')
param expectedCountries string = ''

param deployEntraOverview bool = true
param deployAppSecurity bool = true
param deployCAEvaluation bool = true
param deployMfaGaps bool = true

param location string = resourceGroup().location

var overview = loadJsonContent('jz-EntraOverview/jz-EntraOverview.workbook')
var appSecurity = loadJsonContent('jz-AppSecurity/jz-AppSecurity.workbook')
var caEvaluation = loadJsonContent('jz-CAEvaluation/jz-CAEvaluation.workbook')
var mfaGaps = loadJsonContent('jz-MfaGaps/jz-MfaGaps.workbook')

// Fills in the two settings of jz-EntraOverview. Its second item holds the parameters.
var overviewParameters = union(overview.items[1], {
  content: {
    parameters: map(overview.items[1].content.parameters, p => p.name == 'EmergencyAccounts' ? union(p, { value: emergencyAccounts }) : p.name == 'ExpectedCountries' ? union(p, { value: expectedCountries }) : p)
  }
})

// Stable GUIDs per resource group, so redeploying updates the same workbooks. Do not change the names in guid().
resource overviewWorkbook 'Microsoft.Insights/workbooks@2022-04-01' = if (deployEntraOverview) {
  name: guid(resourceGroup().id, 'jz-EntraOverview')
  location: location
  kind: 'shared'
  properties: {
    displayName: 'jz-EntraOverview'
    category: 'workbook'
    sourceId: workspaceResourceId
    serializedData: string(union(overview, {
      items: concat(take(overview.items, 1), [overviewParameters], skip(overview.items, 2))
      fallbackResourceIds: [workspaceResourceId]
    }))
  }
}

resource appSecurityWorkbook 'Microsoft.Insights/workbooks@2022-04-01' = if (deployAppSecurity) {
  name: guid(resourceGroup().id, 'jz-AppSecurity')
  location: location
  kind: 'shared'
  properties: {
    displayName: 'jz-AppSecurity'
    category: 'workbook'
    sourceId: workspaceResourceId
    serializedData: string(union(appSecurity, { fallbackResourceIds: [workspaceResourceId] }))
  }
}

resource caEvaluationWorkbook 'Microsoft.Insights/workbooks@2022-04-01' = if (deployCAEvaluation) {
  name: guid(resourceGroup().id, 'jz-CAEvaluation')
  location: location
  kind: 'shared'
  properties: {
    displayName: 'jz-CAEvaluation'
    category: 'workbook'
    sourceId: workspaceResourceId
    serializedData: string(union(caEvaluation, { fallbackResourceIds: [workspaceResourceId] }))
  }
}

resource mfaGapsWorkbook 'Microsoft.Insights/workbooks@2022-04-01' = if (deployMfaGaps) {
  name: guid(resourceGroup().id, 'jz-MfaGaps')
  location: location
  kind: 'shared'
  properties: {
    displayName: 'jz-MfaGaps'
    category: 'workbook'
    sourceId: workspaceResourceId
    serializedData: string(union(mfaGaps, { fallbackResourceIds: [workspaceResourceId] }))
  }
}
