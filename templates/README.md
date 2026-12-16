# Templates

| Template | What you get |
| --- | --- |
| [entra-analytics](entra-analytics) | Seven tabs: **Overview**, **Users**, **Locations**, **Apps**, **Changes**, **Threats** and **Insights**. Each list filters the list below it, and every number has an explanation. Buttons open the selected account, place or rule on another tab. See [what is monitored](../README.md#what-is-monitored). |

**You need:** a Log Analytics workspace with [Entra ID logs](../docs/required-logs.md), and Contributor on the resource group you deploy to. Viewers need read access to the workbook and the workspace. Queries run under the viewer's own account.

Choose one of three ways to deploy.

## Option 1: Deploy to Azure button

[![Deploy to Azure](https://aka.ms/deploytoazurebutton)](https://portal.azure.com/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2Fkasaj%2FEntra-analytics%2Fmain%2Ftemplates%2Fentra-analytics%2Fazuredeploy.json)

1. Select the button and sign in.
2. Choose a resource group.
3. Paste your workspace resource ID. To find it, open the workspace > **Overview** > **JSON View**.
4. Select **Review + create** > **Create**.

## Option 2: Azure CLI

Replace the two example values, then run:

```bash
RG=my-resource-group
WORKSPACE=my-workspace

git clone https://github.com/kasaj/Entra-analytics.git
cd Entra-analytics
az login

WORKSPACE_ID=$(az resource show -g $RG -n $WORKSPACE \
  --resource-type Microsoft.OperationalInsights/workspaces --query id -o tsv)

# Preview only, nothing is deployed
az deployment group what-if -g $RG -f templates/entra-analytics/main.bicep \
  -p workspaceResourceId="$WORKSPACE_ID"

# Deploy
az deployment group create -g $RG -f templates/entra-analytics/main.bicep \
  -p workspaceResourceId="$WORKSPACE_ID"
```

## Option 3: Import in the portal

1. Open your workspace > **Workbooks** > **New**.
2. Open the **Advanced Editor** (`</>`).
3. On the **Gallery Template** tab, replace everything with the content of [workbook.json](entra-analytics/workbook.json).
4. Select **Apply**, then save.

## Open the workbook

Go to your workspace > **Workbooks** > **Entra Analytics** and pick a time range. Fill in **Emergency accounts** and **Expected countries** and save the workbook. Then follow the [monitoring checklist](../docs/monitoring-checklist.md).

## Update

Repeat option 1 or 2 with the same resource group. The workbook is updated in place and links keep working. **Your own edits are overwritten**, also Emergency accounts and Expected countries. Note them first. Option 3 always creates a new workbook.

## Change the workbook

In `entra-analytics/layout.json`, `{{WB-04 view=roles}}` inserts a query and sets its values. Never edit `workbook.json`, the build writes it.

| To change | Edit |
| --- | --- |
| A rule or its threshold | Its file in [queries/threats](../queries/threats) |
| A topic on Users, Apps or Changes | The shared part of WB-04. The build copies it to WB-01 to 07. |
| What Insights shows | The object part of WB-12. The build copies it to WB-09 to 11. |
| The order and look of lists | `entra-analytics/layout.json` |

Then raise `version` in `entra-analytics/main.bicep` and run `python3 scripts/build.py`.
