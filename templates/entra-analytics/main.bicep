// Deploys the Entra Analytics workbook on top of an existing Log Analytics workspace.
// workbook.json is built from layout.json and the files in queries/ by scripts/build.py.

@description('Resource ID of an existing Log Analytics workspace.')
param workspaceResourceId string

@description('Workbook name shown in the portal.')
param displayName string = 'Entra Analytics'

param location string = resourceGroup().location

var version = '0.7.0'

resource workbook 'Microsoft.Insights/workbooks@2022-04-01' = {
  // Stable GUID per resource group, so redeploying updates the same workbook. Do not change the seed text.
  name: guid(resourceGroup().id, 'overview-insights')
  location: location
  kind: 'shared'
  properties: {
    displayName: displayName
    category: 'workbook'
    sourceId: workspaceResourceId
    version: version
    serializedData: string(union(loadJsonContent('workbook.json'), {
      fallbackResourceIds: [workspaceResourceId]
    }))
  }
}

output workbookId string = workbook.id
