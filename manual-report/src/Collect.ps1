# Signs in and saves the logs and settings. Only reads: every request is a GET.

$script:Scopes = 'AuditLog.Read.All', 'Directory.Read.All', 'Policy.Read.All', 'RoleManagement.Read.Directory', 'IdentityRiskEvent.Read.All', 'IdentityRiskyUser.Read.All'

function Compare-Permissions([string[]]$Granted, [string[]]$Needed = $script:Scopes) {
    # The sign-in contains everything that was ever approved for the app, not only what this script asks for
    $always = 'openid', 'profile', 'email', 'offline_access', 'User.Read'
    $extra = @($Granted | Where-Object { $_ -and $_ -notin $Needed -and $_ -notin $always } | Sort-Object -Unique)
    [ordered]@{
        needed  = @($Needed)
        missing = @($Needed | Where-Object { $_ -notin $Granted })
        extra   = $extra
        write   = @($extra | Where-Object { $_ -notmatch '\.(Read|ReadBasic)(\.|$)' })   # can change or send something
    }
}

function Connect-EntraAnalytics {
    param([string]$TenantId, [string]$ClientId, [switch]$UseDeviceCode, [switch]$UseCurrentConnection)
    if (-not (Get-Module -ListAvailable Microsoft.Graph.Authentication)) {
        throw 'The module Microsoft.Graph.Authentication is missing. Install it with: Install-Module Microsoft.Graph.Authentication -Scope CurrentUser'
    }
    Import-Module Microsoft.Graph.Authentication
    if (-not $UseCurrentConnection) {
        Write-Host 'Sign in with an account that has the role Security Reader.'
        $options = @{ Scopes = $script:Scopes; ContextScope = 'Process'; NoWelcome = $true }   # Process: the sign-in is not saved on this computer
        if ($TenantId) { $options.TenantId = $TenantId }
        if ($ClientId) { $options.ClientId = $ClientId }
        if ($UseDeviceCode) { $options.UseDeviceCode = $true }
        Connect-MgGraph @options
    }
    $context = Get-MgContext
    if (-not $context) { throw 'Not signed in.' }
    $tenant = $null
    try { $tenant = (Invoke-MgGraphRequest -Uri 'v1.0/organization?$select=id,displayName' -OutputType PSObject).value[0] } catch { Write-Verbose $_ }
    Write-Host "Organization: $($tenant.displayName)  Account: $($context.Account)" -ForegroundColor Cyan
    $permissions = Compare-Permissions $context.Scopes
    $permissions.app = "$($context.AppName)"; $permissions.clientId = "$($context.ClientId)"
    if ($permissions.missing) { Write-Host "Permissions not approved: $($permissions.missing -join ', '). Some parts of the report will be missing." -ForegroundColor Yellow }
    if ($permissions.extra) {
        Write-Host "This sign-in has $($permissions.extra.Count) permissions that the report does not need, $($permissions.write.Count) of them can change something." -ForegroundColor Yellow
        Write-Host 'This script did not ask for them. Somebody approved them earlier for the same app. The script only reads.'
        Write-Host 'To avoid them, use your own app with -ClientId. See "Permissions" in README.md.'
    }
    [ordered]@{ tenantName = "$($tenant.displayName)"; tenantId = "$($tenant.id ?? $context.TenantId)"; account = "$($context.Account)"; permissions = $permissions }
}

function Get-GraphError($ErrorRecord) {
    $text = "$($ErrorRecord.ErrorDetails.Message) $($ErrorRecord.Exception.Message)"
    $code = [int]($ErrorRecord.Exception.Response.StatusCode ?? 0)
    if ($text -match 'NonPremiumTenant|premium license|not licensed|AadPremiumLicenseRequired') { return 'Needs a license the organization does not have, usually Entra ID P1 or P2' }
    if ($text -match 'scopes are missing|Insufficient privileges|Authorization_RequestDenied|UnknownError|Authorization failed|AccessDenied' -or $code -in 401, 403) { return 'No access. Check the role of the account and the approved permissions.' }
    $short = if ($text -match '"message"\s*:\s*"([^"]+)"') { $Matches[1] } else { $ErrorRecord.Exception.Message }
    return $short.Substring(0, [Math]::Min(200, $short.Length))
}

function Save-GraphList {
    # Reads all pages and saves one record per line
    param([string]$Key, [string]$Title, [string]$Uri, [string]$Folder, [int]$Max, [switch]$Single)
    $path = Join-Path $Folder 'data' "$Key.jsonl"
    $writer = [IO.StreamWriter]::new($path, $false, [Text.UTF8Encoding]::new($false))
    $count = 0; $status = 'OK'; $reason = ''
    try {
        $next = $Uri
        while ($next) {
            $page = Invoke-MgGraphRequest -Method GET -Uri $next -OutputType Json | ConvertFrom-Json -Depth 100
            $items = if ($Single) { , $page } else { $page.value }
            foreach ($item in $items) {
                if ($count -ge $Max) { $status = 'Cut short'; $reason = "Stopped after $Max records. Use a shorter time or a higher -MaxRecords."; break }
                $writer.WriteLine(($item | ConvertTo-Json -Depth 100 -Compress)); $count++
            }
            if ($status -eq 'Cut short') { break }
            $next = $page.'@odata.nextLink'
            Write-Progress -Activity 'Reading from Microsoft Graph' -Status "$Title`: $count"
        }
        if ($count -eq 0) { $status = 'Empty' }
    }
    catch {
        $reason = Get-GraphError $_
        $status = if ($count) { 'Cut short' } else { 'Not available' }
        Write-Verbose "$Key`: $_"
    }
    finally { $writer.Dispose() }
    $color = switch ($status) { 'OK' { 'Gray' } 'Empty' { 'Gray' } default { 'Yellow' } }
    Write-Host ('  {0,-34} {1,8}  {2} {3}' -f $Title, $count, $status, $reason) -ForegroundColor $color
    [ordered]@{ key = $Key; title = $Title; status = $status; records = $count; reason = $reason }
}

function Complete-GroupMembers([string]$Folder, $Source, [int]$MaxGroups = 200) {
    # The list of groups shows at most 20 members of each. Larger groups are read one by one.
    $path = Join-Path $Folder 'data' 'groups.jsonl'; $left = 0; $done = 0
    $lines = @(foreach ($line in Get-Content $path) {
            $g = $line | ConvertFrom-Json -Depth 100
            if (@($g.members).Count -ge 20) {
                if ($done -ge $MaxGroups) { $left++; $g | Add-Member membersCut $true }
                else {
                    $done++; Write-Progress -Activity 'Reading from Microsoft Graph' -Status "Members of large groups: $done"
                    $all = [Collections.Generic.List[object]]::new(); $next = "beta/groups/$($g.id)/members?`$select=id,displayName,userPrincipalName&`$top=999"
                    try { while ($next) { $page = Invoke-MgGraphRequest -Method GET -Uri $next -OutputType Json | ConvertFrom-Json -Depth 100; $all.AddRange([object[]]@($page.value)); $next = $page.'@odata.nextLink' }; $g.members = $all }
                    catch { $left++; $g | Add-Member membersCut $true; Write-Verbose "members of a group: $_" }
                }
            }
            $g | ConvertTo-Json -Depth 100 -Compress
        })
    [IO.File]::WriteAllLines($path, [string[]]$lines)
    if ($left) { $Source.status = 'Cut short'; $Source.reason = "Large groups where only a part of the members was read: $left" }
}

function Export-EntraData {
    param([string]$Folder, $Run, [string]$Name, [int]$Hours, [int]$HistoryDays, [int]$MaxRecords, [switch]$SkipBackground, [switch]$SkipDirectory)
    $until = [datetime]::UtcNow; $from = $until.AddHours(-$Hours); $first = $from.AddDays(-$HistoryDays)
    $iso = { param($t) $t.ToString('yyyy-MM-ddTHH:mm:ssZ') }
    $signIns = { param($type, $start) "beta/auditLogs/signIns?`$top=1000&`$filter=createdDateTime ge $(& $iso $start) and createdDateTime le $(& $iso $until) and signInEventTypes/any(t: t eq '$type')" }
    $user = 'id,displayName,userPrincipalName,accountEnabled,userType,createdDateTime,lastPasswordChangeDateTime,onPremisesSyncEnabled,onPremisesLastSyncDateTime,jobTitle,department,companyName,officeLocation,usageLocation,mail,assignedLicenses,externalUserState'
    Write-Host "Reading $Hours hours$(if ($HistoryDays) { " and $HistoryDays earlier days" }):"
    $sources = [Collections.Generic.List[object]]::new()
    $save = { param($key, $title, $uri, [switch]$single) $sources.Add((Save-GraphList -Key $key -Title $title -Uri $uri -Folder $Folder -Max $MaxRecords -Single:$single)) }
    & $save 'signins' 'Sign-ins of users' (& $signIns 'interactiveUser' $first)
    if ($SkipBackground) { $sources.Add([ordered]@{ key = 'background'; title = 'Background sign-ins'; status = 'Skipped'; records = 0; reason = 'Left out with -SkipBackground' }) }
    else { & $save 'background' 'Background sign-ins' (& $signIns 'nonInteractiveUser' $from) }
    & $save 'appsignins' 'Sign-ins of apps' (& $signIns 'servicePrincipal' $first)
    & $save 'identitysignins' 'Sign-ins of managed identities' (& $signIns 'managedIdentity' $first)
    & $save 'audits' 'Changes (audit log)' "v1.0/auditLogs/directoryAudits?`$top=999&`$filter=activityDateTime ge $(& $iso $first) and activityDateTime le $(& $iso $until)"
    & $save 'riskdetections' 'Risks detected by Microsoft' "v1.0/identityProtection/riskDetections?`$filter=detectedDateTime ge $(& $iso $from)"
    & $save 'riskyusers' 'Risky users' "v1.0/identityProtection/riskyUsers?`$filter=riskState eq 'atRisk' or riskState eq 'confirmedCompromised'"
    & $save 'users' 'Users' "v1.0/users?`$top=500&`$select=$user,signInActivity"
    if ($sources[-1].status -eq 'Not available') {   # the last sign-in needs a license, the rest does not
        $why = $sources[-1].reason; $sources.RemoveAt($sources.Count - 1)
        & $save 'users' 'Users' "v1.0/users?`$top=999&`$select=$user"
        $sources[-1].reason = "Without the last sign-in: $why"
    }
    # What else Entra ID knows about people. Used on the page Identities.
    $details = [ordered]@{
        groups   = 'Groups and members', 'v1.0/groups?$select=id,displayName,description,groupTypes,securityEnabled,mailEnabled,membershipRule,onPremisesSyncEnabled,isAssignableToRole,createdDateTime&$expand=members($select=id,displayName,userPrincipalName)'
        managers = 'Managers', 'v1.0/users?$top=999&$select=id&$expand=manager($select=id,displayName,userPrincipalName)'
        devices  = 'Devices', 'v1.0/devices?$select=id,displayName,operatingSystem,operatingSystemVersion,trustType,isManaged,isCompliant,accountEnabled,approximateLastSignInDateTime&$expand=registeredOwners($select=id,userPrincipalName)'
        licenses = 'Licenses', 'v1.0/subscribedSkus?$select=skuId,skuPartNumber'
    }
    foreach ($key in $details.Keys) {
        if ($SkipDirectory) { $sources.Add([ordered]@{ key = $key; title = $details[$key][0]; status = 'Skipped'; records = 0; reason = 'Left out with -SkipDirectory' }); continue }
        & $save $key $details[$key][0] $details[$key][1]
        if ($key -eq 'groups' -and $sources[-1].records) { Complete-GroupMembers $Folder $sources[-1] }
    }
    & $save 'mfa' 'MFA registration' 'v1.0/reports/authenticationMethods/userRegistrationDetails'
    & $save 'roledefinitions' 'Admin roles' 'v1.0/roleManagement/directory/roleDefinitions?$select=id,displayName,isPrivileged'
    & $save 'roles' 'Active admins' 'v1.0/roleManagement/directory/roleAssignments?$expand=principal'
    & $save 'eligible' 'Eligible admins (PIM)' 'v1.0/roleManagement/directory/roleEligibilityScheduleInstances?$expand=principal'
    & $save 'policies' 'Conditional Access policies' 'v1.0/identity/conditionalAccess/policies'
    & $save 'locations' 'Named locations' 'v1.0/identity/conditionalAccess/namedLocations'
    & $save 'defaults' 'Security defaults' 'v1.0/policies/identitySecurityDefaultsEnforcementPolicy' -single
    & $save 'authorization' 'Rights of users and guests' 'v1.0/policies/authorizationPolicy' -single
    & $save 'methods' 'Allowed sign-in methods' 'v1.0/policies/authenticationMethodsPolicy' -single
    & $save 'consentrequests' 'Requests for admin consent' 'v1.0/policies/adminConsentRequestPolicy' -single
    & $save 'deviceregistration' 'Joining of devices' 'v1.0/policies/deviceRegistrationPolicy' -single
    & $save 'groupsettings' 'Password protection' 'v1.0/groupSettings'
    # The forbidden words are sensitive. Only their number stays on the disk.
    $path = Join-Path $Folder 'data' 'groupsettings.jsonl'
    $lines = @(Get-Content $path | ForEach-Object { $x = $_ | ConvertFrom-Json -Depth 100; foreach ($v in $x.values) { if ($v.name -eq 'BannedPasswordList' -and $v.value) { $v.value = "$(@($v.value -split '\t' -ne '').Count) words" } }; $x | ConvertTo-Json -Depth 100 -Compress })
    [IO.File]::WriteAllLines($path, [string[]]$lines)
    & $save 'domains' 'Domains' 'v1.0/domains'
    & $save 'applications' 'App registrations' 'v1.0/applications?$top=999&$select=id,appId,displayName,createdDateTime,passwordCredentials,keyCredentials&$expand=owners($select=id,displayName)'
    & $save 'principals' 'Enterprise apps' 'v1.0/servicePrincipals?$top=999&$select=id,appId,displayName,accountEnabled,servicePrincipalType,appOwnerOrganizationId'
    & $save 'graphroles' 'Microsoft Graph permissions' "v1.0/servicePrincipals(appId='00000003-0000-0000-c000-000000000000')?`$select=id,appRoles" -single
    & $save 'appgrants' 'App permissions for Graph' "v1.0/servicePrincipals(appId='00000003-0000-0000-c000-000000000000')/appRoleAssignedTo?`$top=999"
    & $save 'usergrants' 'Consents' 'v1.0/oauth2PermissionGrants?$top=999'
    Write-Progress -Activity 'Reading from Microsoft Graph' -Completed
    $info = [ordered]@{ name = $Name } + $Run + [ordered]@{ from = & $iso $from; until = & $iso $until; first = & $iso $first; hours = $Hours; historyDays = $HistoryDays; sources = $sources }
    $info | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $Folder 'data/run.json') -Encoding utf8
}
