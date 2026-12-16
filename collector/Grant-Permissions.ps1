<#
.SYNOPSIS
Gives the collector's managed identity read-only access to the sources you choose.

.DESCRIPTION
Run once after deployment, signed in with 'az login' as a Privileged Role Administrator or Global Administrator.

.EXAMPLE
./Grant-Permissions.ps1 -PrincipalId <collectorPrincipalId> -Sources AppCredentials,Users,M365Audit
#>
param(
    [Parameter(Mandatory)] [guid] $PrincipalId,
    [ValidateSet('AppCredentials', 'Users', 'MfaMethods', 'M365Audit', 'MessageTrace')] [string[]] $Sources = @('AppCredentials', 'Users', 'M365Audit')
)
$ErrorActionPreference = 'Stop'
$graph = 'https://graph.microsoft.com/v1.0'
$graphApp = '00000003-0000-0000-c000-000000000000'
$officeApp = 'c5393580-f805-4401-95e8-94b7a6ef2fc2'    # Office 365 Management APIs
$permissions = @{
    AppCredentials = @{ AppId = $graphApp; Roles = @('Application.Read.All') }
    Users          = @{ AppId = $graphApp; Roles = @('User.Read.All', 'AuditLog.Read.All') }
    MfaMethods     = @{ AppId = $graphApp; Roles = @('UserAuthenticationMethod.Read.All', 'AuditLog.Read.All') }
    M365Audit      = @{ AppId = $officeApp; Roles = @('ActivityFeed.Read') }
    MessageTrace   = @{ AppId = $graphApp; Roles = @('ExchangeMessageTrace.Read.All') }
}

$token = az account get-access-token --resource https://graph.microsoft.com --query accessToken -o tsv
if ($LASTEXITCODE -ne 0) { throw "Run 'az login' first." }
$headers = @{ Authorization = "Bearer $token" }

function Get-OrAddServicePrincipal([string] $AppId) {
    $found = (Invoke-RestMethod "$graph/servicePrincipals?`$filter=appId eq '$AppId'" -Headers $headers).value
    if ($found) { return $found[0] }
    Invoke-RestMethod "$graph/servicePrincipals" -Method Post -Headers $headers -ContentType 'application/json' -Body (@{ appId = $AppId } | ConvertTo-Json)
}

$current = (Invoke-RestMethod "$graph/servicePrincipals/$PrincipalId/appRoleAssignments" -Headers $headers).value
foreach ($source in $Sources) {
    $permission = $permissions[$source]
    $api = Get-OrAddServicePrincipal $permission.AppId
    foreach ($name in $permission.Roles) {
        $role = $api.appRoles | Where-Object { $_.value -eq $name -and $_.allowedMemberTypes -contains 'Application' }
        if (-not $role) { throw "Permission $name was not found." }
        if ($current | Where-Object { $_.appRoleId -eq $role.id -and $_.resourceId -eq $api.id }) {
            Write-Output "${source}: $name already granted"
            continue
        }
        $body = @{ principalId = "$PrincipalId"; resourceId = $api.id; appRoleId = $role.id } | ConvertTo-Json
        Invoke-RestMethod "$graph/servicePrincipals/$PrincipalId/appRoleAssignments" -Method Post -Headers $headers -ContentType 'application/json' -Body $body | Out-Null
        Write-Output "${source}: granted $name"
    }
    # The message trace API also needs this Microsoft app in the tenant.
    if ($source -eq 'MessageTrace') { Get-OrAddServicePrincipal '8bd644d1-64a1-4d4b-ae52-2e0cbf64e373' | Out-Null }
}
