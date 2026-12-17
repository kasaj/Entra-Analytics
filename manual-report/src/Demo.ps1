# Made-up data in the same shape as Microsoft Graph. Addresses come from ranges reserved for documentation.
function New-DemoData([string]$Folder) {
    $random = [Random]::new(7); $until = [datetime]::UtcNow; $from = $until.AddHours(-24); $first = $from.AddDays(-14)
    $script:demoId = 0; $id = { $script:demoId++; '00000000-0000-4000-8000-{0:d12}' -f $script:demoId }
    $at = { param($hoursAgo) $until.AddHours(-$hoursAgo).ToString('yyyy-MM-ddTHH:mm:ssZ') }
    $places = @{ CZ = 'Prague', 50.08, 14.43; DE = 'Berlin', 52.52, 13.4; US = 'New York', 40.71, -74.0; BR = 'Sao Paulo', -23.55, -46.63 }
    $data = @{}; $put = { param($key, $row) if (-not $data[$key]) { $data[$key] = [Collections.Generic.List[object]]::new() }; $data[$key].Add($row) }
    $signIn = { param($user, $ago, $o = @{}, $key = 'signins')
        $c = $o.c ?? 'CZ'; $code = $o.code ?? 0; $mfa = $o.mfa ?? $true
        & $put $key @{ id = & $id; createdDateTime = & $at $ago; userPrincipalName = "$user@contoso.example"; userType = 'member'; appDisplayName = $o.app ?? 'Microsoft Teams'; appId = $o.app ?? 'Microsoft Teams'; resourceDisplayName = 'Microsoft Graph'; ipAddress = $o.ip ?? '192.0.2.10'; autonomousSystemNumber = $c -eq 'BR' ? 64511 : 64500
            location = @{ countryOrRegion = $c; city = $places[$c][0]; geoCoordinates = @{ latitude = $places[$c][1]; longitude = $places[$c][2] } }; status = @{ errorCode = $code; failureReason = $o.why ?? 'Other.' }; clientAppUsed = $o.client ?? 'Browser'; authenticationProtocol = $o.proto ?? 'none'
            authenticationRequirement = $mfa ? 'multiFactorAuthentication' : 'singleFactorAuthentication'; authenticationDetails = @(@{ authenticationMethod = $o.method ?? 'Previously satisfied'; succeeded = $code -eq 0 }); conditionalAccessStatus = $mfa ? 'success' : 'notApplied'
            appliedConditionalAccessPolicies = @(@{ displayName = 'Require MFA for everybody'; result = $mfa ? 'success' : 'notApplied' }, @{ displayName = 'Block old protocols'; result = ($o.client -and $code -eq 0) ? 'reportOnlyFailure' : 'reportOnlyNotApplied' })
            deviceDetail = @{ operatingSystem = $o.os ?? 'Windows11'; browser = $o.browser ?? 'Edge'; isManaged = $o.managed ?? $true; isCompliant = $o.managed ?? $true; trustType = '' } } }
    $audit = { param($op, $by, $target, $ago, $props = @{}, $reason = '', $type = 'User', $targetId = '')
        $upn = $type -eq 'User' ? "$target@contoso.example" : $null
        & $put 'audits' @{ id = & $id; activityDateTime = & $at $ago; activityDisplayName = $op; category = 'Demo'; loggedByService = 'Core Directory'; result = 'success'; resultReason = $reason; initiatedBy = @{ user = @{ userPrincipalName = "$by@contoso.example"; ipAddress = $by -eq 'eva' ? '203.0.113.50' : '192.0.2.10' } }
            targetResources = @(@{ id = $targetId ? $targetId : $target; displayName = $target; type = $type; userPrincipalName = $upn; modifiedProperties = @($props.Keys | ForEach-Object { @{ displayName = $_; oldValue = $props[$_][0]; newValue = $props[$_][1] } }) }); additionalDetails = @() } }
    $people = 'anna', 'ben', 'carla', 'david', 'eva', 'frank', 'greta', 'hugo', 'ines', 'jan', 'karin', 'leo'; $apps = 'Microsoft Teams', 'Outlook', 'SharePoint Online', 'Azure Portal'
    # Hours ago of a moment on day $d, mostly between 6 and 16 UTC
    $work = { param($d) foreach ($try in 1..12) { $ago = 24 * $d + $random.NextDouble() * 23.5 + 0.2; if ($until.AddHours(-$ago).Hour -in 6..16 -or -not $random.Next(12)) { break } }; $ago }
    foreach ($d in 1..14) { if ($until.AddDays(-$d).DayOfWeek -in 'Saturday', 'Sunday') { continue }
        foreach ($n in 1..$random.Next(2, 6)) { & $audit 'Add member to group' 'anna' $people[$random.Next(12)] (& $work $d) @{ 'Group.DisplayName' = $null, '"Project"' } }
        if ($d % 4 -eq 1) { & $audit 'Change password (self-service)' $people[$d % 12] $people[$d % 12] (& $work $d) } }
    foreach ($p in $people) {
        # Earlier days: office hours, quiet weekends, now and then a wrong password
        foreach ($d in 1..14) { $weekend = $until.AddDays(-$d).DayOfWeek -in 'Saturday', 'Sunday'; if ($weekend -and $random.Next(4)) { continue }
            foreach ($n in 1..($weekend ? 1 : $random.Next(3, 10))) { & $signIn $p (& $work $d) @{ ip = "192.0.2.$($random.Next(10, 20))"; app = $apps[$random.Next(4)]; mfa = $p -ne 'leo'; managed = $p -notin 'ines', 'jan' } }
            if (-not $random.Next(9)) { & $signIn $p (& $work $d) @{ ip = '192.0.2.10'; code = 50126; mfa = $false } } }
        foreach ($n in 1..$random.Next(4, 12)) { & $signIn $p (& $work 0) @{ ip = "192.0.2.$($random.Next(10, 20))"; app = $apps[$random.Next(4)]; mfa = $p -ne 'leo'; method = $n -eq 1 ? (@{ anna = 'Windows Hello for Business'; ben = 'Passkey (Microsoft Authenticator)'; carla = 'Text message' }[$p] ?? 'Mobile app notification') : $null; managed = $p -notin 'ines', 'jan' }
            & $signIn $p ($random.NextDouble() * 23.5 + 0.2) @{ ip = '192.0.2.10' } 'background' }
    }
    # The story: many accounts tried from one address, one works, then changes
    foreach ($i in 0..11) { & $signIn $people[$i] (6 - $i / 60) @{ c = 'BR'; ip = '203.0.113.50'; code = 50126; mfa = $false; os = 'Linux'; browser = 'Chrome'; managed = $false } }
    foreach ($i in 0..5) { & $signIn 'eva' (5.7 - $i / 60) @{ c = 'BR'; ip = '203.0.113.50'; code = 50126; mfa = $false; os = 'Linux'; browser = 'Chrome'; managed = $false } }
    & $signIn 'eva' 5.5 @{ c = 'BR'; ip = '203.0.113.50'; mfa = $false; os = 'Linux'; browser = 'Chrome'; managed = $false; app = 'Azure Portal' }
    & $audit 'User registered security info' 'eva' 'eva' 5.4 @{} 'User registered Authenticator App with Notification and Code'
    $role = @{ 'Role.DisplayName' = $null, '"Global Administrator"' }
    & $audit 'Add member to role' 'eva' 'support-temp' 5.1 $role; & $audit 'Add user' 'eva' 'support-temp' 5.2 @{} '' 'User' 'u-temp'; & $audit 'Delete user' 'eva' 'support-temp' 1.1 @{} '' 'User' 'u-temp'
    & $audit 'Update conditional access policy' 'eva' 'Require MFA for everybody' 5 @{ ConditionalAccessPolicy = '{"state":"enabled"}', '{"state":"disabled"}' } '' 'Policy'
    & $audit 'Add app role assignment to service principal' 'eva' 'Microsoft Graph' 4.8 @{ 'AppRole.Value' = $null, '"Mail.ReadWrite"'; 'ServicePrincipal.DisplayName' = $null, '"Backup Helper"' } '' 'ServicePrincipal'
    $key = '[KeyIdentifier=00000000-0000-4000-8000-00000000000a,KeyType=Password,KeyUsage=Verify,DisplayName=demo]'
    & $audit 'Update application – Certificates and secrets management ' 'eva' 'Backup Helper' 4.7 @{ KeyDescription = '[]', "[`"$key`"]" } '' 'Application'
    & $audit 'Reset password (by admin)' 'anna' 'hugo' 9; & $audit 'User registered security info' 'hugo' 'hugo' 8.5 @{} 'User registered Phone Sign-in'
    & $audit 'Change password (self-service)' 'greta' 'greta' 14; & $audit 'Add member to group' 'anna' 'ines' 11 @{ 'Group.DisplayName' = $null, '"Finance"' }; & $audit 'Set group license' 'anna' 'Finance' 11 @{} '' 'Group'
    & $signIn 'scanner' 3 @{ client = 'IMAP4'; mfa = $false; app = 'Office 365 Exchange Online' } ; & $signIn 'frank' 2 @{ proto = 'deviceCode'; app = 'Microsoft Azure CLI' }
    foreach ($h in (1..23) + (25..340 | Where-Object { $_ % 12 -eq 0 })) { & $put 'appsignins' @{ id = & $id; createdDateTime = & $at $h; servicePrincipalName = 'Backup Helper'; appDisplayName = 'Backup Helper'; resourceDisplayName = 'Microsoft Graph'; ipAddress = $h -eq 4 ? '203.0.113.50' : '198.51.100.7'; location = @{ countryOrRegion = $h -eq 4 ? 'BR' : 'DE'; city = $h -eq 4 ? 'Sao Paulo' : 'Berlin' }; status = @{ errorCode = 0 }; clientCredentialType = 'clientSecret' }
        if ($h -lt 6) { & $put 'appsignins' @{ id = & $id; createdDateTime = & $at $h; servicePrincipalName = 'Old Sync'; appDisplayName = 'Old Sync'; resourceDisplayName = 'Microsoft Graph'; ipAddress = '198.51.100.8'; location = @{ countryOrRegion = 'DE'; city = 'Berlin' }; status = @{ errorCode = 7000222 }; clientCredentialType = 'clientSecret' } } }
    & $put 'riskdetections' @{ id = & $id; userPrincipalName = 'eva@contoso.example'; riskEventType = 'unfamiliarFeatures'; riskState = 'atRisk'; riskLevel = 'high'; activityDateTime = & $at 5.5; detectedDateTime = & $at 5.4; ipAddress = '203.0.113.50'; location = @{ countryOrRegion = 'BR' } }
    & $put 'riskyusers' @{ id = 'eva'; userPrincipalName = 'eva@contoso.example'; riskLevel = 'high'; riskState = 'atRisk'; riskDetail = 'none'; riskLastUpdatedDateTime = & $at 5.4 }
    foreach ($p in $people + 'scanner', 'former') {
        & $put 'users' @{ id = $p; displayName = $p; userPrincipalName = "$p@contoso.example"; accountEnabled = $true; userType = 'Member'; createdDateTime = & $at 9000; lastPasswordChangeDateTime = & $at 4000; onPremisesSyncEnabled = $p -eq 'leo' ? $true : $null; signInActivity = @{ lastSuccessfulSignInDateTime = & $at ($p -eq 'former' ? 4800 : 3) } }
        & $put 'mfa' @{ id = $p; userPrincipalName = "$p@contoso.example"; userType = 'member'; isAdmin = $p -in 'anna', 'eva', 'leo'; isMfaRegistered = $p -notin 'leo', 'scanner', 'former'; methodsRegistered = $p -in 'leo', 'scanner', 'former' ? @() : @('microsoftAuthenticatorPush') } }
    & $put 'roledefinitions' @{ id = 'ga'; displayName = 'Global Administrator' }; & $put 'roledefinitions' @{ id = 'ua'; displayName = 'User Administrator' }; & $put 'roledefinitions' @{ id = 'sr'; displayName = 'Security Reader' }
    foreach ($r in ('anna', 'ga'), ('eva', 'ua'), ('leo', 'ga')) { & $put 'roles' @{ principalId = $r[0]; roleDefinitionId = $r[1]; principal = @{ '@odata.type' = '#microsoft.graph.user'; userPrincipalName = "$($r[0])@contoso.example" } } }
    & $put 'eligible' @{ principalId = 'ben'; roleDefinitionId = 'sr'; principal = @{ '@odata.type' = '#microsoft.graph.user'; userPrincipalName = 'ben@contoso.example' } }
    & $put 'policies' @{ displayName = 'Require MFA for everybody'; state = 'disabled'; createdDateTime = & $at 3000; modifiedDateTime = & $at 5; conditions = @{ users = @{ includeUsers = @('All'); excludeUsers = @('scanner', 'leo') }; applications = @{ includeApplications = @('All') } }; grantControls = @{ builtInControls = @('mfa') } }
    & $put 'policies' @{ displayName = 'Block old protocols'; state = 'enabledForReportingButNotEnforced'; createdDateTime = & $at 2000; conditions = @{ users = @{ includeUsers = @('All') }; applications = @{ includeApplications = @('All') } }; grantControls = @{ builtInControls = @('block') } }
    & $put 'locations' @{ displayName = 'Office'; isTrusted = $true; ipRanges = @(@{ cidrAddress = '192.0.2.0/24' }); createdDateTime = & $at 3000 }
    & $put 'defaults' @{ isEnabled = $false }
    & $put 'authorization' @{ allowInvitesFrom = 'adminsAndGuestInviters'; guestUserRoleId = '10dae51f-b6af-4016-8d66-8c2a99b929b3'; defaultUserRolePermissions = @{ allowedToCreateApps = $false; allowedToCreateTenants = $true; permissionGrantPoliciesAssigned = @('ManagePermissionGrantsForSelf.microsoft-user-default-legacy') } }
    & $put 'methods' @{ authenticationMethodConfigurations = @(@{ id = 'Fido2'; state = 'enabled' }, @{ id = 'MicrosoftAuthenticator'; state = 'enabled' }, @{ id = 'Sms'; state = 'enabled' }) }
    & $put 'consentrequests' @{ isEnabled = $true }
    & $put 'deviceregistration' @{ azureADJoin = @{ allowedToJoin = @{ '@odata.type' = '#microsoft.graph.allDeviceRegistrationMembership' }; localAdmins = @{ registeringUsers = @{ '@odata.type' = '#microsoft.graph.noDeviceRegistrationMembership' } } } }
    & $put 'groupsettings' @{ templateId = '5cf42378-d67d-4f36-ba46-e8b86229381d'; values = @(@{ name = 'EnableBannedPasswordCheck'; value = 'True' }, @{ name = 'BannedPasswordList'; value = '2 words' }) }
    & $put 'domains' @{ id = 'contoso.example'; authenticationType = 'Managed'; isVerified = $true }
    & $put 'applications' @{ id = 'a1'; appId = 'a1'; displayName = 'Backup Helper'; passwordCredentials = @(@{ displayName = 'demo'; startDateTime = & $at 4.7; endDateTime = & $at -17000 }); keyCredentials = @(); owners = @(@{ id = 'anna' }) }
    & $put 'applications' @{ id = 'a2'; appId = 'a2'; displayName = 'Old Sync'; passwordCredentials = @(@{ displayName = 'sync'; startDateTime = & $at 9000; endDateTime = & $at 30 }, @{ displayName = 'next'; startDateTime = & $at 900; endDateTime = & $at -400 }); keyCredentials = @(); owners = @() }
    & $put 'principals' @{ id = 's1'; displayName = 'Backup Helper' }; & $put 'graphroles' @{ id = 'graph'; appRoles = @(@{ id = 'r1'; value = 'Mail.ReadWrite' }, @{ id = 'r2'; value = 'User.Read.All' }) }
    & $put 'appgrants' @{ principalId = 's1'; principalDisplayName = 'Backup Helper'; appRoleId = 'r1' }; & $put 'appgrants' @{ principalId = 's1'; principalDisplayName = 'Backup Helper'; appRoleId = 'r2' }
    & $put 'usergrants' @{ clientId = 's1'; consentType = 'AllPrincipals'; scope = 'User.Read openid' }

    $titles = [ordered]@{ signins = 'Sign-ins of users'; background = 'Background sign-ins'; appsignins = 'Sign-ins of apps'; identitysignins = 'Sign-ins of managed identities'; audits = 'Changes (audit log)'; riskdetections = 'Risks detected by Microsoft'; riskyusers = 'Risky users'; users = 'Users'; mfa = 'MFA registration'; roledefinitions = 'Admin roles'; roles = 'Active admins'; eligible = 'Eligible admins (PIM)'; policies = 'Conditional Access policies'
        locations = 'Named locations'; defaults = 'Security defaults'; authorization = 'Rights of users and guests'; methods = 'Allowed sign-in methods'; consentrequests = 'Requests for admin consent'; deviceregistration = 'Joining of devices'; groupsettings = 'Password protection'; domains = 'Domains'; applications = 'App registrations'; principals = 'Enterprise apps'; graphroles = 'Microsoft Graph permissions'; appgrants = 'App permissions for Graph'; usergrants = 'Consents' }
    $sources = foreach ($key in $titles.Keys) { $rows = @($data[$key] | Where-Object { $_ }); [IO.File]::WriteAllLines((Join-Path $Folder 'data' "$key.jsonl"), [string[]]@($rows | ForEach-Object { $_ | ConvertTo-Json -Depth 20 -Compress })); [ordered]@{ key = $key; title = $titles[$key]; status = $rows ? 'OK' : 'Empty'; records = $rows.Count; reason = '' } }
    [ordered]@{ name = 'Demo'; tenantName = 'Contoso (made-up data)'; tenantId = '00000000-0000-0000-0000-000000000000'; account = 'reader@contoso.example'; from = $from.ToString('yyyy-MM-ddTHH:mm:ssZ'); until = $until.ToString('yyyy-MM-ddTHH:mm:ssZ'); first = $first.ToString('yyyy-MM-ddTHH:mm:ssZ'); hours = 24; historyDays = 14; sources = $sources } | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $Folder 'data/run.json')
}
