# Templates

| Template | What you get |
| --- | --- |
| [entra-analytics](entra-analytics) | Two connected workbooks. **Entra Analytics** has the tabs **Overview**, **Users**, **Locations**, **Apps** and **Changes**. **Entra Analytics: Investigate** has **Threats** and **Insights**. Each list filters the list below it, and every number has an explanation. Buttons open the selected account, place or rule on another tab or in the other workbook. See [what is monitored](../README.md#what-is-monitored). |

**You need:** a Log Analytics workspace with [Entra ID logs](../docs/required-logs.md), and Contributor on the resource group you deploy to. Viewers need read access to the workbook and the workspace. Queries run under the viewer's own account.

> **Saving needs Azure.** A workbook is an Azure resource, also when you open it in Entra ID. You choose a subscription, resource group and region for it. Without Azure, use the [manual report](../manual-report).

Choose one of four ways to deploy.

## Files

| File | What it is |
| --- | --- |
| [workbook.json](entra-analytics/workbook.json) | The main workbook: Overview, Users, Locations, Apps and Changes |
| [workbook-investigate.json](entra-analytics/workbook-investigate.json) | The second workbook: Threats and Insights |
| [tabs/overview.json](entra-analytics/tabs/overview.json) | Only the Overview tab |
| [tabs/users.json](entra-analytics/tabs/users.json) | Only the Users tab |
| [tabs/locations.json](entra-analytics/tabs/locations.json) | Only the Locations tab |
| [tabs/apps.json](entra-analytics/tabs/apps.json) | Only the Apps tab |
| [tabs/changes.json](entra-analytics/tabs/changes.json) | Only the Changes tab |
| [tabs/threats.json](entra-analytics/tabs/threats.json) | Only the Threats tab |
| [tabs/insights.json](entra-analytics/tabs/insights.json) | Only the Insights tab |

Each file in `tabs` is a complete workbook with its own time range. Use one if you need only a part, or if different people should see different tabs. Anyone who can read the workspace can still query all the logs.

Options 1 and 2 deploy and connect both workbooks. For a single tab, use option 3 or 4.

**Why two workbooks?** Azure saves a workbook only up to [about 2 MB including metadata](https://learn.microsoft.com/azure/azure-monitor/visualize/workbooks-limits), and text can take two bytes per character. As one file, all tabs were at that limit and some imports failed. The build now stops when a file gets close to it.

## Option 1: Deploy to Azure button

[![Deploy to Azure](https://aka.ms/deploytoazurebutton)](https://portal.azure.com/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2Fkasaj%2FEntra-analytics%2Fmain%2Ftemplates%2Fentra-analytics%2Fazuredeploy.json)

1. Select the button and sign in.
2. Choose a resource group.
3. Paste your workspace resource ID. To find it, open the workspace > **Overview** > **JSON View**.
4. Select **Review + create** > **Create**.
5. Open your workspace > **Workbooks**. In both workbooks, fill in **Emergency accounts** and **Expected countries** and save.

### What is behind the button

The button opens the Azure portal with one file from this repository: [azuredeploy.json](entra-analytics/azuredeploy.json). Nothing is created until you select **Create**.

| It creates | Azure resource type | Built from |
| --- | --- | --- |
| **Entra Analytics** | `Microsoft.Insights/workbooks` | [workbook.json](entra-analytics/workbook.json) |
| **Entra Analytics: Investigate** | `Microsoft.Insights/workbooks` | [workbook-investigate.json](entra-analytics/workbook-investigate.json) |

That is all: no permissions, no app, no script, and no change to your workspace or logs. The template also fills in your workspace and turns on the links between the two workbooks.

**To check it yourself:**

- **Easy to read:** [main.bicep](entra-analytics/main.bicep) is the source of the template.
- **In the portal:** select **Edit template** on the page that the button opens. You see the exact file that will be deployed.
- **Preview in your own Azure:** this shows the changes and creates nothing. Replace the two example values:

  ```bash
  az deployment group what-if -g my-resource-group --template-uri https://raw.githubusercontent.com/kasaj/Entra-analytics/main/templates/entra-analytics/azuredeploy.json -p workspaceResourceId=my-workspace-resource-id
  ```

> **Deploying again into the same resource group updates the same two workbooks.** It replaces your own changes, including **Emergency accounts** and **Expected countries**. Write them down first.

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

## Option 3: Import into the workspace

1. Open your workspace > **Workbooks** > **New**.
2. Open the **Advanced Editor** (`</>`).
3. On the **Gallery Template** tab, replace everything with the content of [workbook.json](entra-analytics/workbook.json), or of one file in [tabs](entra-analytics/tabs).
4. Select **Apply**, fill in **Emergency accounts** and **Expected countries**, then [save](../README.md#before-you-save).
5. Repeat the steps with [workbook-investigate.json](entra-analytics/workbook-investigate.json).

## Option 4: Import into Microsoft Entra ID

Choose this to see the workbook in Entra ID, next to the workbooks from Microsoft.

![Import step by step, then a walk through the workbook. Private data is covered.](../docs/images/import-workbook.gif)

1. Open **Microsoft Entra ID** > **Monitoring & health** > **Workbooks** > **New**.
2. Open the **Advanced Editor** (`</>`).
3. On the **Gallery Template** tab, replace everything with the content of [workbook.json](entra-analytics/workbook.json), or of one file in [tabs](entra-analytics/tabs).
4. Select **Apply**. If the lists are empty or show an error, edit one of them and check that it reads from your Log Analytics workspace.
5. Fill in **Emergency accounts** and **Expected countries**, then save it. Choose a title, subscription, resource group and location. See [Before you save](../README.md#before-you-save).
6. Repeat the steps with [workbook-investigate.json](entra-analytics/workbook-investigate.json).

After options 3 and 4, the two workbooks are not connected. Instead of a button, a text tells you what to open and which account to copy.

## Open the workbook

Where you find it depends on how you deployed it:

| Deployed with | Where it is |
| --- | --- |
| Options 1, 2 and 3 | Your Log Analytics workspace > **Workbooks** |
| Option 4 | **Microsoft Entra ID** > **Monitoring & health** > **Workbooks** |

**You do not see it in Entra ID?** A workbook belongs to one place. Options 1 to 3 connect it to the workspace, so Entra ID does not list it. Use option 4 as well.

Open **Entra Analytics** and pick a time range. Fill in **Emergency accounts** and **Expected countries** and save the workbook. Do the same in **Entra Analytics: Investigate**. Then follow the [monitoring checklist](../docs/monitoring-checklist.md).

## Update

Repeat option 1 or 2 with the same resource group. The workbooks are updated in place and links keep working. From version 0.7.0 or older, Threats and Insights move to the second workbook. **Your own edits are overwritten**, also Emergency accounts and Expected countries. Note them first. Options 3 and 4 create a new workbook. To update an existing one, open it, select **Edit** and paste the new content in the Advanced Editor.

## Change the workbook

In `entra-analytics/layout.json`, `{{WB-04 view=roles}}` inserts a query and sets its values. Never edit `workbook.json`, `workbook-investigate.json` or the files in `tabs`, the build writes them.

| To change | Edit |
| --- | --- |
| A rule or its threshold | Its file in [queries/threats](../queries/threats) |
| A topic on Users, Apps or Changes | The shared part of WB-04. The build copies it to WB-01 to 07. |
| What Insights shows | The object part of WB-12. The build copies it to WB-09 to 11. |
| The user lists in Insights | The user part of WB-13. The build copies it to WB-14 to 17. |
| Which tab is in which workbook | `PARTS` in [build.py](../scripts/build.py) |
| The order and look of lists | `entra-analytics/layout.json` |

Then raise `version` in `entra-analytics/main.bicep` and run `python3 scripts/build.py`.
