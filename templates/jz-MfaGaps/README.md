# jz-MfaGaps

[English](#english) · [Česky](#česky)

![Gaps tab: summary and applications without MFA](screenshot.png)

*Anonymized lab data.*

## English

Successful user sign-ins without MFA by application, user, resource, client, operating system and country.

### What it shows

| Tab | Content |
| --- | --- |
| Gaps | Summary; applications → users → the newest 500 records with the applied CA policies |
| Breakdown | Resource, client and protocol, operating system, country |
| Data | Arrival of both logs in the last 30 days |

### Prerequisites

- Entra ID diagnostic settings sending to Log Analytics: `SigninLogs`, `AADNonInteractiveUserSignInLogs`.
- Read access to the workspace.

### Deployment

1. Entra admin center > **Entra ID > Monitoring & health > Workbooks > New**.
2. **Advanced Editor** (`</>`), **Gallery Template**, paste the content of `jz-MfaGaps.workbook`, **Apply**.
3. **Done Editing > Save**. An unsaved workbook is discarded when you close the tab.

The workspace comes from the default resource of the workbook. To update, open the saved workbook, replace the content in the Advanced Editor and save.

### Usage

- Select `Time range` and the filters `Users`, `Client`, `Network`, `Device`, `Resources`.
- Selecting an application and a user filters the tables below; click again to clear the selection.

### Keep in mind

- Counted are successful sign-ins to resources in your own tenant, including guests.
- `singleFactorAuthentication` does not mean the session never passed MFA earlier, see [Microsoft Learn](https://learn.microsoft.com/entra/identity/authentication/howto-mfa-reporting).
- Interactive and non-interactive sign-ins are counted separately.
- Sign-ins of your users to other tenants are not shown.
- Tables are limited to 1000 rows.

### Origin

The filters are based on the Microsoft template [MultiFactorAuthenticationGaps](https://github.com/microsoft/Application-Insights-Workbooks/tree/master/Workbooks/Azure%20Active%20Directory/MultiFactorAuthenticationGaps) (MIT License, Copyright (c) Microsoft Corporation); the queries are rewritten.

## Česky

Texty workbooku jsou anglicky.

Úspěšná přihlášení uživatelů bez MFA podle aplikace, uživatele, resource, klienta, operačního systému a země.

### Co ukazuje

| Záložka | Obsah |
| --- | --- |
| Gaps | Souhrn; aplikace → uživatelé → posledních 500 záznamů s použitými CA politikami |
| Breakdown | Resource, klient a protokol, operační systém, země |
| Data | Přicházení obou logů za posledních 30 dní |

### Předpoklady

- Diagnostic settings Entra ID do Log Analytics: `SigninLogs`, `AADNonInteractiveUserSignInLogs`.
- Čtecí přístup k workspace.

### Nasazení

1. Entra admin center > **Entra ID > Monitoring & health > Workbooks > New**.
2. **Advanced Editor** (`</>`), šablona **Gallery Template**, vložit obsah `jz-MfaGaps.workbook`, **Apply**.
3. **Done Editing > Save**. Bez uložení se workbook po zavření karty zahodí.

Workspace se bere z výchozího zdroje workbooku. Při aktualizaci otevřít uložený workbook, nahradit obsah v Advanced Editoru a uložit.

### Použití

- Zvolit `Time range` a filtry `Users`, `Client`, `Network`, `Device`, `Resources`.
- Výběr aplikace a uživatele filtruje navazující tabulky; dalším kliknutím se výběr zruší.

### Na co myslet

- Počítají se úspěšná přihlášení k resource ve vlastním tenantu, včetně hostů.
- `singleFactorAuthentication` neznamená, že relace neprošla MFA dříve, viz [Microsoft Learn](https://learn.microsoft.com/entra/identity/authentication/howto-mfa-reporting).
- Interaktivní a neinteraktivní přihlášení se počítají zvlášť.
- Přihlášení vašich uživatelů do cizích tenantů workbook neukazuje.
- Tabulky mají limit 1000 řádků.

### Původ

Filtry vycházejí z Microsoft šablony [MultiFactorAuthenticationGaps](https://github.com/microsoft/Application-Insights-Workbooks/tree/master/Workbooks/Azure%20Active%20Directory/MultiFactorAuthenticationGaps) (MIT License, Copyright (c) Microsoft Corporation); dotazy jsou přepsané.
