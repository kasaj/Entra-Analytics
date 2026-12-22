# jz-EntraOverview

[English](#english) · [Česky](#česky)

![Overview tab: summary tiles and detection rules](screenshot.png)

*Anonymized lab data.*

## English

Overview of sign-ins, changes and threats in Microsoft Entra ID with 42 detection rules.

### What it shows

| Tab | Content |
| --- | --- |
| Overview | Summary, accounts and timeline (`Activity`), log arrival (`Data`) |
| Users | What happened with user accounts: passwords, MFA, sign-ins, accounts and guests |
| Locations | Where sign-ins came from and what happened from each place |
| Apps | Applications, service principals, permissions and AI agents |
| Changes | Tenant changes: roles, settings, groups, devices, Conditional Access |
| Threats | Results of the detection rules and their findings |
| Insights | Details of one user, group or application |

### Prerequisites

- Entra ID diagnostic settings sending to Log Analytics: `SigninLogs`, `AADNonInteractiveUserSignInLogs`, `AuditLogs`.
- Optional (without them the related rules report nothing): `AADServicePrincipalSignInLogs`, `AADManagedIdentitySignInLogs`, `AADUserRiskEvents`, `AADRiskyUsers`, `AADRiskyServicePrincipals`, `AADRiskyAgents`, `MicrosoftGraphActivityLogs`.
- Retention longer than the selected time range, otherwise rules that compare with history show `Needs history`.
- Read access to the workspace.

### Deployment

1. Entra admin center > **Entra ID > Monitoring & health > Workbooks > New**.
2. **Advanced Editor** (`</>`), **Gallery Template**, paste the content of `jz-EntraOverview.workbook`, **Apply**.
3. **Done Editing > Save**. An unsaved workbook is discarded when you close the tab.

The workspace comes from the default resource of the workbook. To update, open the saved workbook, replace the content in the Advanced Editor and save.

### Usage

- Fill in `Emergency accounts` and `Expected countries` and save the workbook; without them two rules show `Not set up`.
- Select a row in a list and use the button below it to open the related tab.
- `Insights` shows details after you select an object in the list or type a name in `Investigate` (a group as `group:<name>`).

### Keep in mind

- A finding is a reason to check, not proof of an attack.
- `Nothing found` means the rule ran on data. `Log is empty`, `No events`, `Needs history` and `Not set up` mean the rule cannot tell you anything.
- The `vs before` comparison is computed from the logs when the workbook opens. If a log started to be collected recently, the previous period can be incomplete.
- Places are approximate and a VPN changes them.

## Česky

Texty workbooku jsou anglicky.

Přehled přihlášení, změn a hrozeb v Microsoft Entra ID se 42 detekčními pravidly.

### Co ukazuje

| Záložka | Obsah |
| --- | --- |
| Overview | Souhrn (`Summary`), účty a časový průběh (`Activity`), přicházení logů (`Data`) |
| Users | Co se dělo s uživatelskými účty: hesla, MFA, přihlášení, účty a hosté |
| Locations | Odkud se přihlašovalo a co se z kterého místa dělo |
| Apps | Aplikace, service principals, oprávnění a AI agenti |
| Changes | Změny v tenantu: role, nastavení, skupiny, zařízení, Conditional Access |
| Threats | Výsledky detekčních pravidel a jejich nálezy |
| Insights | Detail jednoho uživatele, skupiny nebo aplikace |

### Předpoklady

- Diagnostic settings Entra ID do Log Analytics: `SigninLogs`, `AADNonInteractiveUserSignInLogs`, `AuditLogs`.
- Volitelně (bez nich příslušná pravidla nic neřeknou): `AADServicePrincipalSignInLogs`, `AADManagedIdentitySignInLogs`, `AADUserRiskEvents`, `AADRiskyUsers`, `AADRiskyServicePrincipals`, `AADRiskyAgents`, `MicrosoftGraphActivityLogs`.
- Retence delší než zvolený časový rozsah, jinak pravidla porovnávající s historií hlásí `Needs history`.
- Čtecí přístup k workspace.

### Nasazení

1. Entra admin center > **Entra ID > Monitoring & health > Workbooks > New**.
2. **Advanced Editor** (`</>`), šablona **Gallery Template**, vložit obsah `jz-EntraOverview.workbook`, **Apply**.
3. **Done Editing > Save**. Bez uložení se workbook po zavření karty zahodí.

Workspace se bere z výchozího zdroje workbooku. Při aktualizaci otevřít uložený workbook, nahradit obsah v Advanced Editoru a uložit.

### Použití

- Vyplnit `Emergency accounts` a `Expected countries` a workbook uložit; bez nich dvě pravidla hlásí `Not set up`.
- V seznamech vybrat řádek a tlačítkem pod ním přejít na navazující záložku.
- `Insights` ukáže detail po výběru objektu v seznamu nebo po zadání jména do `Investigate` (skupina jako `group:<název>`).

### Na co myslet

- Nález je důvod k prověření, ne důkaz útoku.
- `Nothing found` znamená, že pravidlo proběhlo nad daty. `Log is empty`, `No events`, `Needs history` a `Not set up` znamenají, že pravidlo nemá co říct.
- Srovnání `vs before` se počítá z logů při zobrazení. Když se některý log začal sbírat nedávno, může být předchozí období neúplné.
- Místa jsou přibližná a VPN je mění.
