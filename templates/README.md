# Templates

Four workbooks by [Jan Žák (honzabfu)](https://github.com/honzabfu), and one template that deploys them.

| Workbook | The question it answers |
| --- | --- |
| [jz-EntraOverview](jz-EntraOverview) | What happened in Entra ID? Sign-ins, changes and threats, with 42 detection rules |
| [jz-AppSecurity](jz-AppSecurity) | What do applications and managed identities do? Sign-ins, secrets, permissions and changes |
| [jz-CAEvaluation](jz-CAEvaluation) | What do Conditional Access policies do, and what would report-only policies do? |
| [jz-MfaGaps](jz-MfaGaps) | Who signs in without MFA, and to which apps? |

**You need:** a Log Analytics workspace with [Entra ID logs](../docs/required-logs.md), and Contributor on the resource group you deploy to. Viewers need read access to the workbooks and the workspace. Queries run under the viewer's own account.

> **Saving needs Azure.** A workbook is an Azure resource, also when you open it in Entra ID. You choose a subscription, resource group and region for it. Without Azure, use the [manual report](../manual-report).

## Where the workbooks come from

The folders `jz-*` are unchanged copies from [jz-scripts-pub](https://github.com/honzabfu/jz-scripts-pub/tree/main/EntraId/Workbooks), commit [13762de](https://github.com/honzabfu/jz-scripts-pub/commit/13762de) from 2026-12-22. They have the [MIT License](LICENSE), Copyright (c) 2026 honzabfu. The filters of jz-MfaGaps are based on a [template from Microsoft](jz-MfaGaps/README.md#origin), also MIT.

| Workbook | Version | Guide by the author |
| --- | --- | --- |
| jz-EntraOverview | 10 | [English and Czech](jz-EntraOverview/README.md) |
| jz-AppSecurity | 3 | [English and Czech](jz-AppSecurity/README.md) |
| jz-CAEvaluation | 11 | [English and Czech](jz-CAEvaluation/README.md) |
| jz-MfaGaps | 4 | [English and Czech](jz-MfaGaps/README.md) |

A newer version can already be in the original repository. The version is at the top of every workbook.

## Option 1: Deploy to Azure button

[![Deploy to Azure](https://aka.ms/deploytoazurebutton)](https://portal.azure.com/#create/Microsoft.Template/uri/https%3A%2F%2Fraw.githubusercontent.com%2Fkasaj%2FEntra-Analytics%2Fmain%2Ftemplates%2Fazuredeploy.json)

1. Select the button and sign in.
2. Choose a resource group.
3. Paste your workspace resource ID. To find it, open the workspace > **Overview** > **JSON View**.
4. Optional: fill in **Emergency Accounts** and **Expected Countries** for jz-EntraOverview. Set **false** for a workbook you do not want.
5. Select **Review + create** > **Create**.
6. Open your workspace > **Workbooks**.

### What is behind the button

The button opens the Azure portal with one file from this repository: [azuredeploy.json](azuredeploy.json). Nothing is created until you select **Create**.

It creates up to four resources of the type `Microsoft.Insights/workbooks`, one for each `.workbook` file. That is all: no permissions, no app, no script, and no change to your workspace or logs. The template only connects the workbooks to your workspace and fills in the two optional settings.

**To check it yourself:**

- **Easy to read:** [main.bicep](main.bicep) is the source of the template.
- **In the portal:** select **Edit template** on the page that the button opens. You see the exact file that will be deployed.
- **Preview in your own Azure:** this shows the changes and creates nothing. Replace the two example values:

  ```bash
  az deployment group what-if -g my-resource-group --template-uri https://raw.githubusercontent.com/kasaj/Entra-Analytics/main/templates/azuredeploy.json -p workspaceResourceId=my-workspace-resource-id
  ```

## Option 2: Azure CLI

Replace the example values, then run:

```bash
RG=my-resource-group
WORKSPACE=my-workspace

git clone https://github.com/kasaj/Entra-Analytics.git
cd Entra-Analytics
az login

WORKSPACE_ID=$(az resource show -g $RG -n $WORKSPACE \
  --resource-type Microsoft.OperationalInsights/workspaces --query id -o tsv)

# Preview only, nothing is deployed
az deployment group what-if -g $RG -f templates/main.bicep \
  -p workspaceResourceId="$WORKSPACE_ID"

# Deploy. The last two values are optional.
az deployment group create -g $RG -f templates/main.bicep \
  -p workspaceResourceId="$WORKSPACE_ID" \
  -p emergencyAccounts="emergency1@contoso.com" -p expectedCountries="CZ, SK"
```

To leave a workbook out, add for example `-p deployMfaGaps=false`.

## Option 3: Import by hand

Choose this to see a workbook in Entra ID, next to the workbooks from Microsoft. The steps and an animation are in the [main guide](../README.md#deploy-a-workbook-manually).

## Open the workbooks

| Deployed with | Where they are |
| --- | --- |
| Options 1 and 2 | Your Log Analytics workspace > **Workbooks** |
| Option 3 | Where you created them: **Microsoft Entra ID** > **Monitoring & health** > **Workbooks**, or the workspace |

**You do not see them in Entra ID?** A workbook belongs to one place. Options 1 and 2 connect it to the workspace, so Entra ID does not list it. Use option 3 as well.

Start with **jz-EntraOverview** and follow the [monitoring checklist](../docs/monitoring-checklist.md).

## Update

Repeat option 1 or 2 with the same resource group. The workbooks are updated in place and links keep working. **Your own edits are overwritten**, also Emergency accounts and Expected countries. Enter the two settings again when you deploy. After option 3, open the workbook, select **Edit**, paste the new content in the Advanced Editor and save.

**Did you use Entra Analytics 0.8.0 or older from this repository?** These workbooks replace it. The old ones stay in your Azure until you delete them, and nothing changes in them. The old files are in the [history](https://github.com/kasaj/Entra-Analytics/tree/08598f2d873cf98baa71c3eb07be2b8687a11599/templates/entra-analytics).

## Take over a new version

1. Copy the folder of the workbook from [jz-scripts-pub](https://github.com/honzabfu/jz-scripts-pub/tree/main/EntraId/Workbooks) without changes.
2. Update the commit and the version in this file.
3. Run `python3 scripts/build.py`. It builds azuredeploy.json and the lists in the main guide.
4. Deploy it to a test resource group and open every tab.
