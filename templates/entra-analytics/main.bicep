// Deploys the two Entra Analytics workbooks on top of an existing Log Analytics workspace and connects them.
// Both files are built from layout.json and the files in queries/ by scripts/build.py.

@description('Resource ID of an existing Log Analytics workspace.')
param workspaceResourceId string

@description('Name of the main workbook in the portal. The second one has the same name and : Investigate.')
param displayName string = 'Entra Analytics'

param location string = resourceGroup().location

var version = '0.8.0'

// Stable GUIDs per resource group, so redeploying updates the same workbooks. Do not change the seed texts.
var mainName = guid(resourceGroup().id, 'overview-insights')
var investigateName = guid(resourceGroup().id, 'investigate')

// The second item of each file holds the parameters. Two of them turn on the buttons that open the other workbook.
// replace() on the whole text does not work: Azure limits such a text to 131,072 characters.
var mainContent = loadJsonContent('workbook.json')
var investigateContent = loadJsonContent('workbook-investigate.json')
var mainParameters = union(mainContent.items[1], {
  content: {
    parameters: map(mainContent.items[1].content.parameters, p => p.name == 'OtherWorkbook' ? union(p, { value: resourceId('Microsoft.Insights/workbooks', investigateName) }) : p.name == 'OtherWorkbookLink' ? union(p, { value: 'link-is-on' }) : p)
  }
})
var investigateParameters = union(investigateContent.items[1], {
  content: {
    parameters: map(investigateContent.items[1].content.parameters, p => p.name == 'OtherWorkbook' ? union(p, { value: resourceId('Microsoft.Insights/workbooks', mainName) }) : p.name == 'OtherWorkbookLink' ? union(p, { value: 'link-is-on' }) : p)
  }
})

resource investigate 'Microsoft.Insights/workbooks@2022-04-01' = {
  name: investigateName
  location: location
  kind: 'shared'
  properties: {
    displayName: '${displayName}: Investigate'
    category: 'workbook'
    sourceId: workspaceResourceId
    version: version
    serializedData: string(union(investigateContent, {
      items: concat(take(investigateContent.items, 1), [investigateParameters], skip(investigateContent.items, 2))
      fallbackResourceIds: [workspaceResourceId]
    }))
  }
}

resource workbook 'Microsoft.Insights/workbooks@2022-04-01' = {
  name: mainName
  location: location
  kind: 'shared'
  properties: {
    displayName: displayName
    category: 'workbook'
    sourceId: workspaceResourceId
    version: version
    serializedData: string(union(mainContent, {
      items: concat(take(mainContent.items, 1), [mainParameters], skip(mainContent.items, 2))
      fallbackResourceIds: [workspaceResourceId]
    }))
  }
}

output workbookId string = workbook.id
output investigateWorkbookId string = investigate.id
