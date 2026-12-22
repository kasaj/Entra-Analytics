# jz-CAEvaluation

[English](#english) · [Česky](#česky)

![Conditional Access policy matrix with verdicts](screenshot.png)

*Anonymized lab data.*

## English

Evaluation of Conditional Access policies (report-only and enabled) in Microsoft Entra ID, including rules from CA Policy plans.

### What it shows

| Tab | Content |
| --- | --- |
| Report-only | Policy matrix with an informative verdict, causes, new impact and overlaps |
| Enabled policies | The same for enabled policies, including failed sign-ins |
| Plans | Rules of CA Policy plans and their state according to audit records |
| Data and changes | Data coverage in the selected period and CA policy changes |

### Prerequisites

- Entra ID diagnostic settings sending to Log Analytics: `SigninLogs`, `AADNonInteractiveUserSignInLogs`, `AuditLogs`.
- Read access to the workspace.

### Deployment

1. Entra admin center > **Entra ID > Monitoring & health > Workbooks > New**.
2. **Advanced Editor** (`</>`), **Gallery Template**, paste the content of `jz-CAEvaluation.workbook`, **Apply**.
3. **Done Editing > Save**. An unsaved workbook is discarded when you close the tab.

The workspace comes from the default resource of the workbook. To update, open the saved workbook, replace the content in the Advanced Editor and save.

### Usage

- Select `Time range`, `Sign-in type` and optionally `Exclusions` (comma-separated UPNs).
- Select a row in the matrix to see causes of the policy. On `Report-only`, all sign-ins behind the failures and required actions are listed below the causes.
- On `Enabled policies`, select a row in `Sign-ins with an unsatisfied policy` to see the sign-ins of that application and error code; `Details show` switches to all sign-ins of the policy.
- `Sign-in error code` and its description belong to the whole sign-in, not to the selected policy.
- A table shows at most 10000 rows; narrow `Time range` if a detail reaches the limit.

### Keep in mind

- The verdict is informative; the administrator decides whether to enable a policy.
- A plan with no creation or change record in the retained `AuditLogs` is not shown.
- Policies scoped to **User actions** are not evaluated in report-only mode.

## Česky

Texty workbooku jsou anglicky.

Vyhodnocení Conditional Access politik (report-only i zapnutých) v Microsoft Entra ID, včetně pravidel z CA Policy plans.

### Co ukazuje

| Záložka | Obsah |
| --- | --- |
| Report-only | Matice politik s informativním verdiktem, příčiny, nový dopad a překryvy |
| Enabled policies | Totéž pro zapnuté politiky, včetně neúspěšných přihlášení |
| Plans | Pravidla CA Policy plans a jejich stav podle auditních záznamů |
| Data and changes | Pokrytí dat ve zvoleném období a změny CA politik |

### Předpoklady

- Diagnostic settings Entra ID do Log Analytics: `SigninLogs`, `AADNonInteractiveUserSignInLogs`, `AuditLogs`.
- Čtecí přístup k workspace.

### Nasazení

1. Entra admin center > **Entra ID > Monitoring & health > Workbooks > New**.
2. **Advanced Editor** (`</>`), šablona **Gallery Template**, vložit obsah `jz-CAEvaluation.workbook`, **Apply**.
3. **Done Editing > Save**. Bez uložení se workbook po zavření karty zahodí.

Workspace se bere z výchozího zdroje workbooku. Při aktualizaci otevřít uložený workbook, nahradit obsah v Advanced Editoru a uložit.

### Použití

- Zvolit `Time range`, `Sign-in type` a případně `Exclusions` (UPN oddělené čárkou).
- Výběrem řádku v matici se zobrazí příčiny politiky. Na `Report-only` jsou pod příčinami vypsána všechna přihlášení se selháním nebo požadovanou akcí.
- Na `Enabled policies` výběr řádku v `Sign-ins with an unsatisfied policy` zobrazí přihlášení dané aplikace a chybového kódu; `Details show` přepne na všechna přihlášení politiky.
- `Sign-in error code` a jeho popis patří celému přihlášení, ne vybrané politice.
- Tabulka zobrazí nejvýše 10000 řádků; při dosažení limitu zúžit `Time range`.

### Na co myslet

- Verdikt je informativní; rozhodnutí o zapnutí politiky zůstává na správci.
- Plán bez záznamu o vytvoření nebo změně v uchovávaných `AuditLogs` se nezobrazí.
- Politiky se scope **User actions** report-only nevyhodnotí.
