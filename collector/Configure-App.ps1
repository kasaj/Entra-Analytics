<#
.SYNOPSIS
Signs you in and gives an app registration exactly the read-only permissions the log collector needs.

.DESCRIPTION
Use it when you run the collector with your own app registration instead of the managed identity.
The script adds missing application permissions, grants admin consent for them and removes all other
application permissions from the app. Delegated permissions stay as they are.
You need PowerShell 7, the Azure CLI and the Privileged Role Administrator or Global Administrator role.

.EXAMPLE
./Configure-App.ps1 -AppId <client ID> -TenantId <tenant ID> -WhatIf
Shows what would change. Changes nothing.

.EXAMPLE
./Configure-App.ps1 -AppId <client ID> -TenantId <tenant ID> -SingleTenant
Configures the app and limits sign-in to your own tenant.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)] [guid] $AppId,
    [Parameter(Mandatory)] [guid] $TenantId,
    [switch] $SingleTenant
)

$ErrorActionPreference = 'Stop'
$graph = 'https://graph.microsoft.com/v1.0'
$messageTraceApp = '8bd644d1-64a1-4d4b-ae52-2e0cbf64e373'    # Microsoft service that the message trace API needs in your tenant
$wanted = [ordered]@{
    '00000003-0000-0000-c000-000000000000' = @(    # Microsoft Graph
        'Directory.Read.All', 'AuditLog.Read.All', 'UserAuthenticationMethod.Read.All', 'ExchangeMessageTrace.Read.All',
        'Reports.Read.All', 'ReportSettings.Read.All', 'Organization.Read.All')
    'c5393580-f805-4401-95e8-94b7a6ef2fc2' = @('ActivityFeed.Read')    # Office 365 Management APIs
}

# Sign in, unless the Azure CLI already uses this tenant
$signedIn = az account show --query "[tenantId, user.type]" -o tsv 2>$null
if ($signedIn -notcontains "$TenantId" -or $signedIn -notcontains 'user') {
    az login --tenant $TenantId --allow-no-subscriptions --output none
    if ($LASTEXITCODE -ne 0) { throw 'Sign-in failed.' }
}
$token = az account get-access-token --tenant $TenantId --resource https://graph.microsoft.com --query accessToken -o tsv
if ($LASTEXITCODE -ne 0) { throw 'Could not get a token for Microsoft Graph.' }

function Invoke-Graph([string] $Path, [string] $Method = 'Get', $Body) {
    $request = @{ Uri = "$graph/$Path"; Method = $Method; Headers = @{ Authorization = "Bearer $token" } }
    if ($null -ne $Body) { $request.Body = ConvertTo-Json $Body -Depth 6; $request.ContentType = 'application/json' }
    Invoke-RestMethod @request
}
function Get-ServicePrincipal([string] $Id) {
    (Invoke-Graph "servicePrincipals?`$filter=appId eq '$Id'&`$select=id,appId,displayName,appRoles").value | Select-Object -First 1
}

$app = Invoke-Graph "applications(appId='$AppId')?`$select=id,displayName,signInAudience,requiredResourceAccess"
$principal = Get-ServicePrincipal $AppId
if (-not $principal) { throw "The app has no service principal in this tenant. Open it once under Enterprise applications." }
Write-Output "App: $($app.displayName)"

# The APIs and the IDs of the wanted permissions
$apis = foreach ($id in $wanted.Keys) {
    $api = Get-ServicePrincipal $id
    if (-not $api) { throw "API $id was not found in this tenant." }
    foreach ($name in $wanted[$id]) {
        $role = $api.appRoles | Where-Object { $_.value -eq $name -and $_.allowedMemberTypes -contains 'Application' }
        if (-not $role) { throw "Permission $name was not found in $($api.displayName)." }
        [pscustomobject]@{ ApiAppId = $id; ApiId = $api.id; ApiName = $api.displayName; Name = $name; RoleId = $role.id }
    }
}

# 1. Grant missing permissions with admin consent
$granted = @((Invoke-Graph "servicePrincipals/$($principal.id)/appRoleAssignments?`$top=999").value)
foreach ($item in $apis) {
    if ($granted | Where-Object { $_.appRoleId -eq $item.RoleId -and $_.resourceId -eq $item.ApiId }) { Write-Output "Already granted: $($item.Name)"; continue }
    if ($PSCmdlet.ShouldProcess("$($item.ApiName): $($item.Name)", 'Grant permission')) {
        Invoke-Graph "servicePrincipals/$($principal.id)/appRoleAssignments" 'Post' @{ principalId = $principal.id; resourceId = $item.ApiId; appRoleId = $item.RoleId } | Out-Null
        Write-Output "Granted: $($item.Name)"
    }
}

# 2. Save the same list in the app registration, so the portal shows it. Delegated permissions are kept.
$apiIds = @($wanted.Keys) + @($app.requiredResourceAccess.resourceAppId) | Where-Object { $_ } | Select-Object -Unique
$access = foreach ($id in $apiIds) {
    $roles = @($apis | Where-Object ApiAppId -eq $id | ForEach-Object { @{ id = $_.RoleId; type = 'Role' } })
    $scopes = @(($app.requiredResourceAccess | Where-Object resourceAppId -eq $id).resourceAccess | Where-Object { $_.type -eq 'Scope' } | ForEach-Object { @{ id = $_.id; type = 'Scope' } })
    if ($roles.Count + $scopes.Count) { @{ resourceAppId = $id; resourceAccess = @($roles + $scopes) } }
}
$change = @{ requiredResourceAccess = @($access) }
if ($SingleTenant) { $change.signInAudience = 'AzureADMyOrg' }
if ($PSCmdlet.ShouldProcess($app.displayName, "Save the permission list$(if ($SingleTenant) { ' and limit sign-in to this tenant' })")) {
    Invoke-Graph "applications/$($app.id)" 'Patch' $change | Out-Null
    Write-Output 'Saved the permission list.'
}

# 3. Remove application permissions the collector does not use
foreach ($assignment in $granted) {
    if ($apis | Where-Object { $_.RoleId -eq $assignment.appRoleId -and $_.ApiId -eq $assignment.resourceId }) { continue }
    $resource = Invoke-Graph "servicePrincipals/$($assignment.resourceId)?`$select=displayName,appRoles"
    $name = ($resource.appRoles | Where-Object id -eq $assignment.appRoleId).value
    if ($PSCmdlet.ShouldProcess("$($resource.displayName): $name", 'Remove permission')) {
        Invoke-Graph "servicePrincipals/$($principal.id)/appRoleAssignments/$($assignment.id)" 'Delete' | Out-Null
        Write-Output "Removed: $name"
    }
}

# 4. The message trace API needs this Microsoft service in the tenant
if (-not (Get-ServicePrincipal $messageTraceApp)) {
    if ($PSCmdlet.ShouldProcess("Microsoft message trace service ($messageTraceApp)", 'Add to the tenant')) {
        Invoke-Graph 'servicePrincipals' 'Post' @{ appId = $messageTraceApp } | Out-Null
        Write-Output 'Added the message trace service. It can take a few hours before the API works.'
    }
}
if (-not $WhatIfPreference) { Write-Output 'Done. New permissions can take a few minutes to work.' }
