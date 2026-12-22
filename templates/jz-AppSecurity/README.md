# jz-AppSecurity

[English](#english) · [Česky](#česky)

![Apps tab: applications with high permissions](screenshot.png)

*Anonymized lab data.*

## English

Applications and managed identities in Microsoft Entra ID: sign-ins, credential type, permissions and changes, with a filter for one application.

### What it shows

| Tab | Content |
| --- | --- |
| Apps | List of applications; for the selected one its own sign-ins and users |
| Credentials | Credential type of service principal sign-ins, added and removed secrets and certificates |
| Permissions | Permissions in tokens calling Microsoft Graph, grants, consents and roles |
| Changes | Changes of owners, credentials, redirect URIs, App ID URI and logout URL |
| Data | Arrival of each log in the last 30 days |

### Prerequisites

- Entra ID diagnostic settings sending to Log Analytics: `SigninLogs`, `AADNonInteractiveUserSignInLogs`, `AADServicePrincipalSignInLogs`, `AADManagedIdentitySignInLogs`, `AuditLogs`.
- Optional `MicrosoftGraphActivityLogs` (permissions from tokens). It needs Entra ID P1/P2 and produces a large volume of data, see [Microsoft Learn](https://learn.microsoft.com/graph/microsoft-graph-activity-logs-overview).
- Read access to the workspace.

### Deployment

1. Entra admin center > **Entra ID > Monitoring & health > Workbooks > New**.
2. **Advanced Editor** (`</>`), **Gallery Template**, paste the content of `jz-AppSecurity.workbook`, **Apply**.
3. **Done Editing > Save**. An unsaved workbook is discarded when you close the tab.

The workspace comes from the default resource of the workbook. To update, open the saved workbook, replace the content in the Advanced Editor and save.

### Usage

- Select `Time range` (30 days at most) and `Application`, or `All`.
- The hidden parameter `High-impact permissions` sets which permissions are highlighted (editable in edit mode).
- If a table shows nothing, the `Data` tab tells which log does not arrive.

### Keep in mind

- An application with no activity in the selected range is not listed.
- Some applications calling Microsoft Graph are shown only as a GUID because no sign-in log names them.
- Changes are matched to an application by name, not by ID.
- The logs do not contain expiry of secrets and certificates.
- If the selected application disappears after changing the range, select `Application` again.

## Česky

Texty workbooku jsou anglicky.

Aplikace a managed identity v Microsoft Entra ID: přihlášení, typ credentialu, oprávnění a změny, s filtrem na jednu aplikaci.

### Co ukazuje

| Záložka | Obsah |
| --- | --- |
| Apps | Seznam aplikací; u vybrané aplikace její vlastní přihlášení a uživatelé |
| Credentials | Typ credentialu u přihlášení service principalů, přidané a odebrané secrety a certifikáty |
| Permissions | Oprávnění v tokenech volajících Microsoft Graph, granty, consenty a role |
| Changes | Změny vlastníků, credentialů, redirect URI, App ID URI a logout URL |
| Data | Přicházení jednotlivých logů za posledních 30 dní |

### Předpoklady

- Diagnostic settings Entra ID do Log Analytics: `SigninLogs`, `AADNonInteractiveUserSignInLogs`, `AADServicePrincipalSignInLogs`, `AADManagedIdentitySignInLogs`, `AuditLogs`.
- Volitelně `MicrosoftGraphActivityLogs` (oprávnění z tokenů). Vyžaduje Entra ID P1/P2 a tvoří velký objem dat, viz [Microsoft Learn](https://learn.microsoft.com/graph/microsoft-graph-activity-logs-overview).
- Čtecí přístup k workspace.

### Nasazení

1. Entra admin center > **Entra ID > Monitoring & health > Workbooks > New**.
2. **Advanced Editor** (`</>`), šablona **Gallery Template**, vložit obsah `jz-AppSecurity.workbook`, **Apply**.
3. **Done Editing > Save**. Bez uložení se workbook po zavření karty zahodí.

Workspace se bere z výchozího zdroje workbooku. Při aktualizaci otevřít uložený workbook, nahradit obsah v Advanced Editoru a uložit.

### Použití

- Zvolit `Time range` (nejvýš 30 dní) a `Application`, případně `All`.
- Zvýrazněná oprávnění určuje skrytý parametr `High-impact permissions` (upravitelný v režimu úprav).
- Když tabulka nic neukazuje, záložka `Data` řekne, který log nepřichází.

### Na co myslet

- Aplikace, která ve zvoleném rozsahu nic nedělala, v seznamu není.
- Část aplikací volajících Microsoft Graph zůstává jen pod GUID, protože je žádný přihlašovací log nepojmenuje.
- Změny se k aplikaci párují podle názvu, ne podle ID.
- Expirace secretů a certifikátů v logách není.
- Pokud vybraná aplikace po změně rozsahu v seznamu chybí, znovu vybrat `Application`.
