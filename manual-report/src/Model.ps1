# Turns the saved records into simple rows that the rules and views use. The logic follows queries/workbook/WB-04-records.kql.

$script:Interruptions = '50055', '50058', '50072', '50074', '50076', '50079', '50125', '50133', '50140', '65001', '16000'
$script:PasswordOk = '0', '50055', '50072', '50074', '50076', '50079', '50140'   # the password was correct

function Read-Records([string]$Folder, [string]$Key) {
    $path = Join-Path $Folder 'data' "$Key.jsonl"
    if (Test-Path $path) { foreach ($line in [IO.File]::ReadLines($path)) { if ($line) { $line | ConvertFrom-Json -Depth 100 } } }
}
function Group-Rows($Rows, [scriptblock]$By) {
    # Keeps the order of the rows. Returns a list of {Key, Rows}.
    $map = [ordered]@{}
    foreach ($row in $Rows) { $_ = $row; $key = [string](& $By); if (-not $map.Contains($key)) { $map[$key] = [Collections.Generic.List[object]]::new() }; $map[$key].Add($row) }
    foreach ($key in @($map.Keys)) { [pscustomobject]@{ Key = $key; Rows = $map[$key] } }
}
function Select-Distinct($Values, [int]$Max = 1000000) {
    $seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($value in $Values) { if ("$value" -ne '' -and $seen.Add($(if ($value.Id) { $value.Id } else { "$value" }))) { $value; if ($seen.Count -ge $Max) { break } } }
}
function ConvertTo-Utc($Value) { if ($Value -is [datetime]) { $Value.ToUniversalTime() } elseif ($Value) { [datetimeoffset]::Parse("$Value", [cultureinfo]::InvariantCulture).UtcDateTime } }
$script:FlagOf = @{}
function Get-Flag([string]$Code) {
    if ($Code -cnotmatch '^[A-Z]{2}$') { return $Code }
    if (-not $script:FlagOf[$Code]) { $script:FlagOf[$Code] = [char]::ConvertFromUtf32(127397 + [int]$Code[0]) + [char]::ConvertFromUtf32(127397 + [int]$Code[1]) + " $Code" }
    $script:FlagOf[$Code]
}
function Get-Slot([datetime]$T, [datetime]$From, [datetime]$Until) {
    # The period is drawn as 24 squares. Slot is the square of a record.
    [Math]::Max(0, [Math]::Min(23, [int][Math]::Floor(24 * ($T - $From).TotalSeconds / ($Until - $From).TotalSeconds)))
}

function ConvertTo-SignIn($r, [string]$Kind) {
    $code = [string]$r.status.errorCode
    $user = $Kind -in 'User', 'Background'
    $mfa = $r.authenticationRequirement -eq 'multiFactorAuthentication'
    $status = if ($code -eq '0') { 'Success' } elseif ($user -and $code -in $script:Interruptions) { 'Needs a step' } else { 'Failed' }
    $result = switch ($code) {
        '0' { if (-not $user) { 'Signed in' } elseif ($r.authenticationRequirement -eq 'singleFactorAuthentication') { 'Signed in without MFA' } else { 'Signed in with MFA' } }
        { $_ -in '50072', '50079' } { 'Must register MFA' } { $_ -in '50074', '50076' } { 'MFA required' }
        '50055' { 'Password expired' } '50133' { 'Session expired after a password change' } '50140' { 'Asked to stay signed in' } '50126' { 'Wrong user name or password' }
        '50053' { 'Account locked or bad IP address' } '50057' { 'Account disabled' } '50034' { 'User does not exist' } '500121' { 'MFA failed' } '530035' { 'Blocked by security defaults' }
        { $_ -in '53000', '53001', '53002', '53003' } { 'Blocked by Conditional Access' } '7000215' { 'Wrong secret' } '7000222' { 'Secret expired' }
        default { "$code`: $($r.status.failureReason)" }
    }
    $device = $r.deviceDetail
    [pscustomobject]@{
        Slot = 0; T = ConvertTo-Utc $r.createdDateTime; Kind = $Kind; Code = $code; Status = $status; Result = $result; Mfa = $mfa; OneFactor = $r.authenticationRequirement -eq 'singleFactorAuthentication'
        Account = if ($user) { "$($r.userPrincipalName)".ToLower() } else { [string]($r.servicePrincipalName ? $r.servicePrincipalName : $r.appDisplayName) }
        App = [string]$r.appDisplayName; AppId = [string]$r.appId; Resource = [string]$r.resourceDisplayName; IP = [string]$r.ipAddress
        Country = [string]$r.location.countryOrRegion; City = [string]$r.location.city; Lat = $r.location.geoCoordinates.latitude; Lon = $r.location.geoCoordinates.longitude
        Asn = if ($r.autonomousSystemNumber) { [string]$r.autonomousSystemNumber } else { '' }; Client = [string]$r.clientAppUsed; Protocol = [string]$r.authenticationProtocol
        CaStatus = [string]$r.conditionalAccessStatus; Policies = $r.appliedConditionalAccessPolicies; System = [string]$device.operatingSystem; Browser = [string]$device.browser
        Managed = [bool]$device.isManaged; Compliant = [bool]$device.isCompliant; Join = [string]$device.trustType; Steps = $r.authenticationDetails; UserType = [string]$r.userType
        Credential = [string]$r.clientCredentialType; Id = [string]$r.id
    }
}

function Get-AuditView([string]$op) {
    if ($op -match 'conditional access policy|named location') { return 'ca' }
    if ($op -match 'cross-tenant') { return 'crosstenant' }
    if ($op -in 'Set domain authentication', 'Set federation settings on domain', 'Add unverified domain', 'Add verified domain', 'Verify domain', 'Update domain', 'Remove unverified domain', 'Remove verified domain', 'Promote domain', 'Force delete domain') { return 'domains' }
    if ($op -match 'security defaults|authentication methods policy|authorization policy|company settings|group settings|continuous access evaluation' -or $op -in 'Set Company Information', 'Update company', 'Set password policy', 'Set DirSyncEnabled flag', 'Set DirSync feature', 'Set directory feature on tenant', 'Add partner to company', 'Remove partner from company') { return 'settings' }
    if ($op -match 'PIM activation') { return 'pim' }
    if ($op -match 'member to role|member from role|eligible member' -and $op -notmatch 'requested') { return 'roles' }
    if ($op -in 'Invite external user', 'Redeem external user invite') { return 'guests' }
    if ($op -eq 'Add user') { return 'created' }
    if ($op -in 'Delete user', 'Hard Delete user', 'Disable account', 'Enable account', 'Restore user') { return 'removed' }
    if ($op -in 'Add group', 'Delete group', 'Hard Delete group', 'Restore group') { return 'group-changed' }
    if ($op -match 'Certificates and secrets management|service principal credentials') { return 'credentials' }
    if ($op -match 'owner (to|from) (application|service principal)') { return 'app-owners' }
    if ($op -in 'Add application', 'Delete application', 'Hard Delete application', 'Restore application', 'Add service principal', 'Remove service principal', 'Hard delete service principal', 'Restore service principal') { return 'app-changed' }
    if ($op -in 'Consent to application', 'Add app role assignment to service principal', 'Add delegated permission grant', 'Add app role assignment grant to user') { return 'permissions' }
    if ($op -in 'Remove app role assignment from service principal', 'Remove delegated permission grant', 'Remove app role assignment from user', 'Revoke consent') { return 'permissions-removed' }
    if ($op -in 'Add member to group', 'Remove member from group', 'Add owner to group', 'Remove owner from group') { return 'groups' }
    if ($op -in 'Set group license', 'Change user license') { return 'licenses' }
    if ($op -in 'Add device', 'Register device', 'Delete device', 'Read BitLocker key', 'Recover device local administrator password') { return 'devices' }
    if ($op -in 'Change user password', 'Change password (self-service)', 'Reset password (self-service)', 'Reset password (by admin)', 'Reset user password', 'Unlock user account (self-service)', 'Blocked from self-service password reset') { return 'password' }
    if ($op -match 'registered security info|deleted security info|strong authentication|Suspicious activity reported|Fraud reported|registered all required security info|^(Add|Delete) (Passkey|Windows Hello)') { return 'mfa' }
    if ($op -match '^(Add|Update|Delete|Remove|Set|Create|Restore|Enable|Disable|Hard|Force|Revoke|Assign|Import|Start|Finish) ') { return 'other' }
    return ''
}

function ConvertTo-Change($r) {
    $op = "$($r.activityDisplayName)".Trim(); $view = Get-AuditView $op
    $targets = @($r.targetResources); $first = $targets[0]
    $new = @{}; $old = @{}
    foreach ($target in $targets) { foreach ($p in $target.modifiedProperties) { if ($p.displayName) {
        if (-not $new[$p.displayName]) { $new[$p.displayName] = "$($p.newValue)".Trim('"') }; if (-not $old[$p.displayName]) { $old[$p.displayName] = "$($p.oldValue)".Trim('"') } } } }
    $upn = "$($r.initiatedBy.user.userPrincipalName)"; $by = if ($upn) { $upn.ToLower() } else { "$($r.initiatedBy.app.displayName)" }
    $targetUpn = "$($first.userPrincipalName)".ToLower(); $name = if ($targetUpn) { $targetUpn } else { "$($first.displayName)" }
    $person = $targets | Where-Object { $_.type -ne 'Role' } | Select-Object -First 1
    $roleTarget = ($targets | Where-Object { $_.type -eq 'Role' } | Select-Object -First 1).displayName
    $role = if ($new['Role.DisplayName']) { $new['Role.DisplayName'] } elseif ($old['Role.DisplayName']) { $old['Role.DisplayName'] } else { "$roleTarget" }
    $detailOf = @{}; foreach ($d in $r.additionalDetails) { $detailOf["$($d.key)"] = "$($d.value)" }
    $reason = "$($r.resultReason)"; if ($reason -eq 'None') { $reason = '' }
    $service = if ($new['ServicePrincipal.DisplayName']) { $new['ServicePrincipal.DisplayName'] } elseif ($old['ServicePrincipal.DisplayName']) { $old['ServicePrincipal.DisplayName'] } else { $name }
    $permission = (@(($new['AppRole.Value'] ? $new['AppRole.Value'] : $old['AppRole.Value']), $new['ConsentAction.Permissions'], $new['DelegatedPermissionGrant.Scope']) | Where-Object { $_ }) -join ' '
    $method = $detailOf['AuthenticationMethod']
    $method = if ("$method$op" -match 'Passkey' -or $reason -match 'Fido2') { 'Passkey' } elseif ($op -match 'Windows Hello') { 'Windows Hello for Business' } else { $method }
    $detail = switch ($view) {
        'mfa' { if ($method) { $method } else { $reason } } 'password' { '' } { $_ -in 'roles', 'pim' } { "$role`: $name" }
        'guests' { if ($detailOf['invitedUserEmailAddress']) { $detailOf['invitedUserEmailAddress'] } else { $name } }
        'groups' { "$name`: " + $(if ($op -like 'Remove*') { $old['Group.DisplayName'] } else { $new['Group.DisplayName'] }) }
        { $_ -in 'permissions', 'permissions-removed' } { $service + $(if ($permission) { ": $permission" }) }
        'ca' { $state = ''; $json = $new['ConditionalAccessPolicy'] ? $new['ConditionalAccessPolicy'] : $old['ConditionalAccessPolicy']; if ($json -match '"state"\s*:\s*"(\w+)"') { $state = ", state: $($Matches[1])" }; "$name$state" }
        default { $name }
    }
    [pscustomobject]@{
        Slot = 0; T = ConvertTo-Utc $r.activityDateTime; Op = $op; View = $view; Ok = $r.result -eq 'success'; Reason = $reason; By = $by; ByUser = [bool]$upn; IP = "$($r.initiatedBy.user.ipAddress)"
        Target = $name; TargetUpn = $targetUpn; TargetId = "$($first.id)"; TargetName = "$($first.displayName)"; Type = "$($first.type)"; Receiver = if ($person.userPrincipalName) { "$($person.userPrincipalName)".ToLower() } else { "$($person.displayName)" }; Second = "$($targets[1].displayName)"
        Upns = @($targets.userPrincipalName | Where-Object { $_ } | ForEach-Object { $_.ToLower() }); Role = $role; Service = $service; Permission = $permission; New = $new; Old = $old; Detail = $detail; Category = "$($r.category)"; Logged = "$($r.loggedByService)"; Id = "$($r.id)"
        Account = if ($view -in 'mfa', 'password', 'removed', 'created', 'roles', 'pim', 'groups', 'licenses' -and $name -like '*@*') { $name } elseif ($by -like '*@*') { $by } else { $name }
    }
}

function New-Event($T, $Views, $Account, $Name, $Status, $Result, $Country, $IP, $By, $Detail, $Id, $Source) {
    [pscustomobject]@{ Slot = 0; T = $T; Views = @($Views); Account = "$Account"; Event = "$Name"; Status = $Status; Result = "$Result"; Country = "$Country"; IP = "$IP"; By = "$By"; Detail = "$Detail"; Id = "$Id"; Source = $Source }
}

function Import-EntraData {
    param([string]$Folder, [string[]]$EmergencyAccounts, [string[]]$ExpectedCountries)
    $run = Get-Content (Join-Path $Folder 'data/run.json') -Raw | ConvertFrom-Json
    $from = ConvertTo-Utc $run.from; $until = ConvertTo-Utc $run.until
    $sources = @{}; foreach ($s in $run.sources) { $sources[$s.key] = $s }
    $split = { param($values) @($values | ForEach-Object { $_ -split '[,;\s]+' } | Where-Object { $_ }) }
    $m = @{ Run = $run; Folder = $Folder; From = $from; Until = $until; Sources = $sources
        Emergency = @((& $split $EmergencyAccounts) | ForEach-Object { $_.ToLower() }); Expected = @((& $split $ExpectedCountries) | ForEach-Object { $_.ToUpper() }) }
    $read = { param($key, $kind) @(Read-Records $Folder $key | ForEach-Object { ConvertTo-SignIn $_ $kind } | Sort-Object T) }
    $allUsers = & $read 'signins' 'User'; $allApps = @((& $read 'appsignins' 'App') + (& $read 'identitysignins' 'Identity') | Sort-Object T)
    $m.SignIns = @($allUsers | Where-Object T -ge $from); $m.SignInsBefore = @($allUsers | Where-Object T -lt $from)
    $m.Apps = @($allApps | Where-Object T -ge $from); $m.AppsBefore = @($allApps | Where-Object T -lt $from)
    $m.Background = @((& $read 'background' 'Background') | Where-Object T -ge $from)
    $allChanges = @(Read-Records $Folder 'audits' | ForEach-Object { ConvertTo-Change $_ } | Sort-Object T)
    $m.Changes = @($allChanges | Where-Object T -ge $from); $m.ChangesBefore = @($allChanges | Where-Object T -lt $from)
    $m.Risks = @(Read-Records $Folder 'riskdetections')
    foreach ($key in 'riskyusers', 'users', 'groups', 'managers', 'devices', 'licenses', 'mfa', 'roledefinitions', 'roles', 'eligible', 'policies', 'locations', 'defaults', 'authorization', 'methods', 'consentrequests', 'deviceregistration', 'groupsettings', 'domains', 'applications', 'principals', 'graphroles', 'appgrants', 'usergrants') { $m[$key] = @(Read-Records $Folder $key) }

    # Every event has one or more views, the same as in the workbook
    $events = [Collections.Generic.List[object]]::new()
    foreach ($s in $m.SignIns) {
        $views = [Collections.Generic.List[string]]::new()
        if ($s.Status -eq 'Success') { $views.AddRange([string[]]('signedin', 'app-used')); if ($s.OneFactor) { $views.Add('nomfa') } } elseif ($s.Status -eq 'Failed') { $views.AddRange([string[]]('failed', 'app-failed')) } else { $views.Add('interrupted') }
        if ($s.Code -in '50053', '50057') { $views.Add('locked') }; if ($s.Code -eq '500121') { $views.Add('mfa-denied') }; if ($s.Code -in '53000', '53001', '53002', '53003', '530035') { $views.Add('ca-blocked') }
        $events.Add((New-Event $s.T $views $s.Account "Sign-in to $($s.App)" $s.Status $s.Result $s.Country $s.IP '' ((@($s.System, $s.Browser, $s.Client) | Where-Object { $_ }) -join ', ') $s.Id 'Sign-in'))
    }
    foreach ($s in $m.Apps) { $events.Add((New-Event $s.T ($s.Status -eq 'Success' ? 'sp' : 'sp-failed') $s.Account "App sign-in to $($s.Resource)" $s.Status $s.Result $s.Country $s.IP '' $s.Credential $s.Id 'App sign-in')) }
    $blocked = 'Blocked from self-service password reset'
    foreach ($c in $m.Changes) {
        if (-not $c.View) { continue }
        if (-not $c.Ok -or $c.Op -eq $blocked) { $events.Add((New-Event $c.T ($c.View -eq 'password' ? @('password-failed', 'changes-failed') : 'changes-failed') $c.Account $c.Op 'Failed' ($c.Reason ? $c.Reason : 'Failed or denied') '' $c.IP $c.By $c.Detail $c.Id 'Change')) }
        elseif ($c.View -notin 'mfa', 'password') { $events.Add((New-Event $c.T $c.View $c.Account $c.Op 'Success' 'Done' '' $c.IP $c.By $c.Detail $c.Id 'Change')) }
    }
    # Entra ID logs one password change under two names within a few seconds. Keep the action, not the write by the "Microsoft password reset service".
    $passwords = [Collections.Generic.List[object]]::new()
    foreach ($group in Group-Rows ($m.Changes | Where-Object { $_.View -eq 'password' -and $_.Ok -and $_.Op -ne $blocked }) { "$($_.Account)|$($_.Op -like 'Unlock*' ? 'Unlock' : $_.Op -like 'Change*' ? 'Change' : 'Reset')" }) {
        $kind = $group.Key.Split('|')[-1]; $best = $null; $last = $null
        $rank = { param($c) if ($c.Op -match '\((by admin|self-service)\)') { 3 } elseif ($c.By -like '*@*') { 2 } else { 1 } }
        foreach ($c in $group.Rows + $null) {
            if ($best -and (-not $c -or ($c.T - $last).TotalSeconds -gt 10)) {
                $topic = if ($best.Op -match 'by admin' -or ($kind -eq 'Reset' -and $best.By -like '*@*' -and $best.By -ne $best.Account)) { 'password-admin' } elseif ($kind -eq 'Change') { 'password-user' } else { 'password-sspr' }
                $note = if ((& $rank $best) -eq 1 -and $kind -eq 'Reset') { 'No admin record, so most likely a self-service reset' } else { '' }
                $event = New-Event $best.T $topic $best.Account $best.Op 'Success' 'Done' '' $best.IP $best.By $note $best.Id 'Change'; $events.Add($event); $passwords.Add($event); $best = $null
            }
            if ($c) { if (-not $best -or (& $rank $c) -gt (& $rank $best)) { $best = $c }; $last = $c.T }
        }
    }
    $m.Passwords = $passwords
    # One MFA registration can write several records. Keep the ones that name the method.
    $m.MfaChanges = [Collections.Generic.List[object]]::new()
    foreach ($group in Group-Rows ($m.Changes | Where-Object { $_.View -eq 'mfa' -and $_.Ok }) { $_.Account }) {
        $session = [Collections.Generic.List[object]]::new(); $last = $null
        foreach ($c in $group.Rows + $null) {
            if ($session.Count -and (-not $c -or ($c.T - $last).TotalSeconds -gt 60)) {
                $named = @($session | Where-Object { $_.Detail -and $_.Detail -notmatch '^(User|Admin) registered' }); $keep = if ($named) { $named } else { $session }
                foreach ($same in Group-Rows $keep { "$($_.Op)|$($_.Detail)" }) { $x = $same.Rows[-1]; $view = if ($x.Op -match 'deleted|^Delete|^Disable') { 'mfa-removed' } else { 'mfa-added' }
                    $event = New-Event $x.T $view $x.Account $x.Op 'Success' 'Done' '' $x.IP $x.By $x.Detail $x.Id 'Change'; $events.Add($event); $m.MfaChanges.Add($event) }
                $session.Clear()
            }
            if ($c) { $session.Add($c); $last = $c.T }
        }
    }
    foreach ($r in $m.Risks) {
        $open = $r.riskState -in 'atRisk', 'confirmedCompromised'
        $events.Add((New-Event (ConvertTo-Utc ($r.activityDateTime ? $r.activityDateTime : $r.detectedDateTime)) 'risk' "$($r.userPrincipalName)".ToLower() "Risk: $($r.riskEventType)" ($open ? 'Check' : 'Info') ($open ? 'Still open' : "Closed: $($r.riskState)") $r.location.countryOrRegion $r.ipAddress '' ($r.riskLevel -eq 'hidden' ? 'Risk level hidden without Entra ID P2' : "Risk level $($r.riskLevel)") $r.id 'Risk'))
    }
    $m.Events = @($events | Sort-Object T)
    foreach ($key in 'Events', 'SignIns', 'Changes') { foreach ($row in $m[$key]) { $row.Slot = Get-Slot $row.T $from $until } }
    $oldest = { param($rows, $key) if ($rows.Count) { $rows[0].T } }
    # Was enough history read, and does it really go back 7 days?
    $m.HistoryUsers = $allUsers.Count -and (& $oldest $allUsers) -lt $from.AddDays(-7)
    $m.HistoryChanges = $allChanges.Count -and (& $oldest $allChanges) -lt $from.AddDays(-7)
    $m.HistoryApps = $allApps.Count -and (& $oldest $allApps) -lt $from.AddDays(-7)
    $m
}
