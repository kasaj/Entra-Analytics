# Builds everything the report shows. IDs match the files in queries, so both can be compared. IDs marked * exist only here.

function New-Case {
    # One use case: a title, what it means, and a table. Columns are 'Property:type:Label', types are text, time, num, account, list and level.
    param($Model, [string]$Id, [string]$Tab, [string]$Title, [string]$Meaning, [string[]]$Columns, $Rows, [string[]]$Needs, [string]$Note = '')
    $parts = @($Columns | ForEach-Object { $p = $_.Split(':'); [ordered]@{ key = $p[0]; type = $p[1]; label = $p[2] } })
    $sources = @($Needs | ForEach-Object { $Model.Sources[$_] } | Where-Object { $_ })
    $missing = @($sources | Where-Object { $_.status -in 'Not available', 'Skipped' }); $cut = @($sources | Where-Object { $_.status -eq 'Cut short' })
    $state = if ($missing -and $missing.Count -eq $sources.Count) { 'Not available' } elseif ($missing -or $cut) { 'Incomplete' } else { 'OK' }
    $reason = (@($missing) + @($cut) | ForEach-Object { "$($_.title): $($_.reason.TrimEnd('.'))" }) -join '. '
    $Rows = @($Rows | Where-Object { $_ })
    [ordered]@{ id = $Id; tab = $Tab; title = $Title; meaning = $Meaning; note = $Note; state = $state; reason = $reason; columns = $parts; total = $Rows.Count
        rows = @($Rows | ForEach-Object { $row = $_; , @($parts | ForEach-Object { $v = $row.($_.key); if ($v -is [datetime]) { $v.ToString('yyyy-MM-ddTHH:mm:ssZ') } elseif ($_.type -eq 'list') { @($v | Where-Object { "$_" -ne '' }) -join ', ' } elseif ($v -is [bool]) { $v ? 'Yes' : 'No' } else { $v } }) }) }
}

function New-EntraViews {
    param($Model, $RuleResult)
    $m = $Model; $from = $m.From; $until = $m.Until
    $uniq = { param($v, $n = 20) Select-Distinct $v $n }
    $ok = @($m.SignIns | Where-Object Code -eq '0'); $failed = @($m.SignIns | Where-Object Status -eq 'Failed'); $events = $m.Events
    $byView = @{}; foreach ($e in $events) { foreach ($v in $e.Views) { if (-not $byView[$v]) { $byView[$v] = [Collections.Generic.List[object]]::new() }; $byView[$v].Add($e) } }
    $flags = { param($codes) @($codes | ForEach-Object { Get-Flag $_ }) }
    $cases = [Collections.Generic.List[object]]::new(); $case = { param([hashtable]$h) $cases.Add((New-Case -Model $m @h)) }
    $last = { param($rows) $rows[-1].T }
    $down = { param($rows, $key = 'Last') @($rows | Sort-Object $key -Descending) }

    # ---------- Users ----------
    & $case @{ Id = 'USR-11'; Tab = 'users'; Title = 'Password changes and resets'; Needs = 'audits'; Meaning = 'Who changed or reset a password. Confirm resets made by an admin: attackers also call the help desk.'
        Columns = 'T:time:Time', 'What:text:What', 'Account:account:User', 'By:account:Done by', 'IP:text:IP address', 'Detail:text:Note'
        Rows = & $down ($m.Passwords | ForEach-Object { [pscustomobject]@{ T = $_.T; What = $_.Event; Account = $_.Account; By = $_.By; IP = $_.IP; Detail = $_.Detail } }) 'T' }
    & $case @{ Id = 'USR-21'; Tab = 'users'; Title = 'MFA methods added or removed'; Needs = 'audits'; Meaning = 'An attacker adds an own method after a takeover. Ask the user about every method they do not expect.'
        Columns = 'T:time:Time', 'What:text:What', 'Account:account:User', 'Detail:text:Method', 'By:account:Done by', 'IP:text:IP address'
        Rows = & $down ($m.MfaChanges | ForEach-Object { [pscustomobject]@{ T = $_.T; What = $_.Event; Account = $_.Account; By = $_.By; IP = $_.IP; Detail = $_.Detail } }) 'T' }
    & $case @{ Id = 'USR-31'; Tab = 'users'; Title = 'Users with failed sign-ins'; Needs = 'signins'; Meaning = 'Wrong passwords, blocked sign-ins and failed MFA. Many countries or addresses for one user are worth a look.'
        Columns = 'Last:time:Last', 'Account:account:User', 'Failed:num:Failed', 'AtMfa:num:Failed at MFA', 'Addresses:num:IP addresses', 'Countries:list:Countries', 'Why:list:Reasons'
        Rows = & $down (Group-Rows $failed { $_.Account } | ForEach-Object { [pscustomobject]@{ Last = & $last $_.Rows; Account = $_.Key; Failed = $_.Rows.Count; AtMfa = @($_.Rows | Where-Object Code -eq '500121').Count; Addresses = (& $uniq $_.Rows.IP).Count; Countries = & $flags (& $uniq $_.Rows.Country); Why = & $uniq $_.Rows.Result 5 } }) }
    & $case @{ Id = 'USR-23'; Tab = 'users'; Title = 'Sign-ins without MFA'; Needs = 'signins'; Meaning = 'A password alone was enough. Extend your Conditional Access policies, administrators first.'
        Columns = 'Last:time:Last', 'Account:account:User', 'App:text:App', 'Client:text:Client', 'SignIns:num:Sign-ins', 'Addresses:list:IP addresses', 'Countries:list:Countries'
        Rows = & $down (Group-Rows ($ok | Where-Object OneFactor) { "$($_.Account)|$($_.App)|$($_.Client)" } | ForEach-Object { $x = $_.Rows[-1]; [pscustomobject]@{ Last = $x.T; Account = $x.Account; App = $x.App; Client = $x.Client; SignIns = $_.Rows.Count; Addresses = & $uniq $_.Rows.IP 5; Countries = & $flags (& $uniq $_.Rows.Country) } }) }
    $steps = foreach ($s in $m.SignIns) { foreach ($step in $s.Steps) { if ($step.authenticationMethod -and $step.authenticationMethod -ne 'Previously satisfied') { [pscustomobject]@{ T = $s.T; Account = $s.Account; Method = $step.authenticationMethod; Ok = [bool]$step.succeeded } } } }
    & $case @{ Id = 'USR-22'; Tab = 'users'; Title = 'Methods that people really use'; Needs = 'signins'; Meaning = 'Passkeys, security keys, Windows Hello and certificates resist fake sign-in pages. Text messages and calls are weak. Most sign-ins reuse an earlier MFA and are not listed.'
        Columns = 'Last:time:Last', 'Account:account:User', 'Method:text:Method', 'Strength:text:Strength', 'Good:num:Worked', 'Bad:num:Failed'
        Rows = & $down (Group-Rows $steps { "$($_.Account)|$($_.Method)" } | ForEach-Object { $x = $_.Rows[-1]; [pscustomobject]@{ Last = $x.T; Account = $x.Account; Method = $x.Method; Good = @($_.Rows | Where-Object Ok).Count; Bad = @($_.Rows | Where-Object { -not $_.Ok }).Count
                Strength = if ($x.Method -match 'Passkey|FIDO|Windows Hello|certificate') { 'Resists phishing' } elseif ($x.Method -match 'Password' -and $x.Method -notmatch 'less') { 'Password' } elseif ($x.Method -match 'Text message|SMS|Phone call|Voice') { 'Weak MFA' } else { 'MFA' } } }) }
    $list = { param($views) & $down (@($views | ForEach-Object { $byView[$_] } | Where-Object { $_ }) | ForEach-Object { [pscustomobject]@{ T = $_.T; What = $_.Event; Account = $_.Account; By = $_.By; IP = $_.IP; Detail = $_.Detail; Result = $_.Result } }) 'T' }
    $change = 'T:time:Time', 'What:text:What', 'Detail:text:Object', 'By:account:Done by', 'IP:text:IP address'
    & $case @{ Id = 'USR-41'; Tab = 'users'; Title = 'Accounts created, deleted, disabled or invited'; Needs = 'audits'; Meaning = 'Every new account needs an owner. Compare with requests from HR or the help desk.'; Columns = 'T:time:Time', 'What:text:What', 'Account:account:User', 'Detail:text:Object', 'By:account:Done by', 'IP:text:IP address'; Rows = & $list ('created', 'removed', 'guests') }
    & $case @{ Id = 'USR-44'; Tab = 'users'; Title = 'License changes'; Needs = 'audits'; Meaning = 'One change can write several records.'; Columns = 'T:time:Time', 'What:text:What', 'Account:account:User', 'By:account:Done by'; Rows = & $list 'licenses' }

    # ---------- Locations ----------
    & $case @{ Id = 'LOC-12*'; Tab = 'locations'; Title = 'Places'; Needs = 'signins', 'appsignins'; Meaning = 'Where sign-ins came from. The place belongs to the IP address, so a VPN or a mobile network changes it.'
        Columns = 'Last:time:Last', 'Country:text:Country', 'City:text:City', 'Users:num:Users', 'Good:num:Signed in', 'Bad:num:Failed', 'Apps:num:App sign-ins', 'Who:list:Who'
        Rows = & $down (Group-Rows (@($m.SignIns) + @($m.Apps) | Where-Object Country | Sort-Object T) { "$($_.Country)|$($_.City)" } | ForEach-Object { $u = @($_.Rows | Where-Object Kind -eq 'User'); [pscustomobject]@{ Last = & $last $_.Rows; Country = Get-Flag $_.Rows[0].Country; City = $_.Rows[0].City; Users = (& $uniq $u.Account).Count; Good = @($u | Where-Object Code -eq '0').Count; Bad = @($u | Where-Object Status -eq 'Failed').Count; Apps = $_.Rows.Count - $u.Count; Who = & $uniq $_.Rows.Account 5 } }) }
    & $case @{ Id = 'LOC-11'; Tab = 'locations'; Title = 'Users with more countries or addresses'; Needs = 'signins'; Meaning = 'Users who signed in from two or more countries or IP addresses. Ask about countries that make no sense.'
        Columns = 'Last:time:Last', 'Account:account:User', 'N:num:Countries', 'Countries:list:Which', 'Addresses:num:IP addresses', 'Which:list:Addresses', 'SignIns:num:Sign-ins'
        Rows = @(Group-Rows $ok { $_.Account } | ForEach-Object { $c = & $uniq $_.Rows.Country; $ip = & $uniq $_.Rows.IP; if ($c.Count -gt 1 -or $ip.Count -gt 1) { [pscustomobject]@{ Last = & $last $_.Rows; Account = $_.Key; N = $c.Count; Countries = & $flags $c; Addresses = $ip.Count; Which = $ip; SignIns = $_.Rows.Count } } } | Sort-Object N, Addresses -Descending) }
    & $case @{ Id = 'LOC-21'; Tab = 'locations'; Title = 'IP addresses'; Needs = 'signins', 'background', 'appsignins'; Meaning = 'Network is the number of the internet provider (ASN). Background sign-ins happen without the user.'
        Columns = 'Last:time:Last', 'IP:text:IP address', 'Country:text:Country', 'City:text:City', 'Asn:text:Network', 'Users:num:Users', 'Good:num:Signed in', 'Bad:num:Failed', 'Back:num:Background', 'Apps:num:App sign-ins', 'Who:list:Who'
        Rows = & $down (Group-Rows (@($m.SignIns) + @($m.Background) + @($m.Apps) | Where-Object IP | Sort-Object T) { $_.IP } | ForEach-Object { $r = $_.Rows; $people = @($r | Where-Object { $_.Kind -in 'User', 'Background' }); [pscustomobject]@{ Last = & $last $r; IP = $_.Key; Country = Get-Flag (& $uniq $r.Country 1); City = "$(& $uniq $r.City 1)"; Asn = "$(& $uniq $r.Asn 1)"; Users = (& $uniq $people.Account).Count
                Good = @($r | Where-Object { $_.Kind -eq 'User' -and $_.Code -eq '0' }).Count; Bad = @($r | Where-Object Status -eq 'Failed').Count; Back = @($r | Where-Object { $_.Kind -eq 'Background' -and $_.Code -eq '0' }).Count; Apps = @($r | Where-Object { $_.Kind -in 'App', 'Identity' -and $_.Code -eq '0' }).Count; Who = & $uniq $r.Account 5 } }) }
    & $case @{ Id = 'LOC-31'; Tab = 'locations'; Title = 'Devices, browsers and protocols'; Needs = 'signins'; Meaning = 'Old protocols cannot ask for MFA. Device code is often misused in phishing.'
        Columns = 'Check:level:Check', 'Last:time:Last', 'System:text:System', 'Browser:text:Browser', 'Protocol:text:Protocol', 'Device:text:Device', 'Users:num:Users', 'Good:num:Signed in', 'Bad:num:Failed', 'Who:list:Who'
        Rows = & $down (Group-Rows ($m.SignIns | ForEach-Object { $_ | Add-Member -Force -PassThru NoteProperty Way $(if ($_.Protocol -eq 'deviceCode') { 'Device code' } elseif ($_.Protocol -eq 'ropc') { 'Password sent by the app' } elseif ($_.Client -notin 'Browser', 'Mobile Apps and Desktop clients', '', 'Unknown') { "Old protocol: $($_.Client)" } else { 'Modern' }) }) { "$($_.System)|$($_.Browser)|$($_.Way)|$($_.Compliant)$($_.Managed)$($_.Join)" } | ForEach-Object { $x = $_.Rows[-1]; [pscustomobject]@{ Check = $x.Way -ne 'Modern' ? 'Check' : ''; Last = $x.T; System = $x.System; Browser = $x.Browser; Protocol = $x.Way; Device = $x.Compliant ? 'Compliant' : $x.Managed ? 'Managed' : $x.Join ? $x.Join : 'Not managed'; Users = (& $uniq $_.Rows.Account).Count; Good = @($_.Rows | Where-Object Code -eq '0').Count; Bad = @($_.Rows | Where-Object Status -eq 'Failed').Count; Who = & $uniq $_.Rows.Account 5 } }) }
    & $case @{ Id = 'LOC-32'; Tab = 'locations'; Title = 'Device changes and recovery keys'; Needs = 'audits'; Meaning = 'Devices added or deleted, and BitLocker keys or local admin passwords that somebody read.'; Columns = $change; Rows = & $list 'devices' }

    # ---------- Apps ----------
    & $case @{ Id = 'APP-31'; Tab = 'apps'; Title = 'Permissions granted to apps'; Needs = 'audits'; Meaning = 'Powerful permissions can read or change mail, files, users or roles. Disable the app if nobody knows it.'
        Columns = 'Check:level:Check', 'T:time:Time', 'What:text:What', 'App:text:App', 'Permission:text:Permissions', 'By:account:Done by', 'IP:text:IP address'
        Rows = & $down (@($m.Changes | Where-Object { $_.Ok -and $_.View -in 'permissions', 'permissions-removed' }) | ForEach-Object { [pscustomobject]@{ Check = ($_.View -eq 'permissions' -and (Test-Permission $_.Permission)) ? 'Powerful' : ''; T = $_.T; What = $_.Op; App = $_.Service; Permission = ($_.Permission -replace '\[\] => \[\]; ?', ''); By = $_.By; IP = $_.IP } }) 'T' }
    & $case @{ Id = 'APP-21'; Tab = 'apps'; Title = 'Apps, owners and secrets changed'; Needs = 'audits'; Meaning = 'Whoever has a secret can sign in as the app. Microsoft adds some enterprise apps by itself.'; Columns = $change; Rows = & $list ('app-changed', 'credentials', 'app-owners') }
    & $case @{ Id = 'APP-22'; Tab = 'apps'; Title = 'Apps that signed in without a user'; Needs = 'appsignins', 'identitysignins'; Meaning = 'Service principals and managed identities. Watch for failures and unexpected addresses.'
        Columns = 'Last:time:Last', 'App:account:App', 'Service:text:Service', 'Credential:text:Credential', 'Good:num:Signed in', 'Bad:num:Failed', 'Why:list:Errors', 'Addresses:list:IP addresses', 'Countries:list:Countries'
        Rows = & $down (Group-Rows $m.Apps { "$($_.Account)|$($_.Resource)|$($_.Credential)" } | ForEach-Object { $x = $_.Rows[-1]; [pscustomobject]@{ Last = $x.T; App = $x.Account; Service = $x.Resource; Credential = $x.Kind -eq 'Identity' ? 'managed identity' : $x.Credential; Good = @($_.Rows | Where-Object Code -eq '0').Count; Bad = @($_.Rows | Where-Object Code -ne '0').Count; Why = & $uniq ($_.Rows | Where-Object Code -ne '0').Result 5; Addresses = & $uniq $_.Rows.IP 5; Countries = & $flags (& $uniq $_.Rows.Country) } }) }
    & $case @{ Id = 'APP-11'; Tab = 'apps'; Title = 'Apps that people use'; Needs = 'signins'; Meaning = 'An app nobody knows is worth a question.'
        Columns = 'Last:time:Last', 'App:text:App', 'Users:num:Users', 'Good:num:Signed in', 'NoMfa:num:Without MFA', 'Bad:num:Failed'
        Rows = & $down (Group-Rows $m.SignIns { "$($_.App)|$($_.AppId)" } | ForEach-Object { $g = @($_.Rows | Where-Object Code -eq '0'); [pscustomobject]@{ Last = & $last $_.Rows; App = $_.Rows[0].App; Users = (& $uniq $g.Account).Count; Good = $g.Count; NoMfa = @($g | Where-Object OneFactor).Count; Bad = @($_.Rows | Where-Object Status -eq 'Failed').Count } }) }

    # ---------- Changes ----------
    & $case @{ Id = 'CHG-11'; Tab = 'changes'; Title = 'Admin roles given, removed or activated'; Needs = 'audits'; Meaning = 'Confirm every new role with the person who gave it.'
        Columns = 'Check:level:Check', 'T:time:Time', 'What:text:What', 'Who:account:Who got it', 'Role:text:Role', 'By:account:Done by', 'IP:text:IP address'
        Rows = & $down (@($m.Changes | Where-Object { $_.Ok -and $_.View -in 'roles', 'pim' }) | ForEach-Object { [pscustomobject]@{ Check = ($_.Role -in $script:PowerfulRoles -and $_.Op -like 'Add*') ? 'Powerful' : ''; T = $_.T; What = $_.Op; Who = $_.Receiver; Role = $_.Role; By = $_.By; IP = $_.IP } }) 'T' }
    & $case @{ Id = 'CHG-31'; Tab = 'changes'; Title = 'Conditional Access policies and named locations'; Needs = 'audits'; Meaning = 'Look for policies turned off, new exclusions and new trusted locations.'; Columns = $change; Rows = & $list 'ca' }
    & $case @{ Id = 'CHG-21'; Tab = 'changes'; Title = 'Organization settings, domains and partners'; Needs = 'audits'; Meaning = 'These changes affect everybody and should be rare.'; Columns = $change; Rows = & $list ('settings', 'domains', 'crosstenant') }
    & $case @{ Id = 'CHG-22'; Tab = 'changes'; Title = 'Groups and members'; Needs = 'audits'; Meaning = 'A group can give access to apps, files or roles.'; Columns = $change; Rows = & $list ('groups', 'group-changed') }
    $policy = [ordered]@{}
    foreach ($s in $m.SignIns) { foreach ($p in $s.Policies) { if ($p.displayName) {
                $x = $policy[$p.displayName]; if (-not $x) { $x = $policy[$p.displayName] = @{ Count = @{}; Users = [Collections.Generic.HashSet[string]]::new() } }
                $result = "$($p.result)"; $x.Count[$result] = 1 + $x.Count[$result]; $x.Last = $result; if ($result -in 'failure', 'reportOnlyFailure') { $null = $x.Users.Add($s.Account) } } } }
    $hidden = -not $policy.Count -and @($m.SignIns | Where-Object { $_.CaStatus -in 'success', 'failure' }).Count
    & $case @{ Id = 'CHG-33'; Tab = 'changes'; Title = 'What every policy did'; Needs = 'signins'; Note = $hidden ? 'Policies were used, but Microsoft did not return their names. The account needs the role Security Reader or Global Reader and the permission Policy.Read.All.' : ''; Meaning = 'Not passed means that the policy stopped the sign-in, often only until the user did MFA. Report-only policies stop nobody. Would block shows what happens when you turn them on.'
        Columns = 'Policy:text:Policy', 'Mode:text:Mode', 'Passed:num:Passed', 'NotMet:num:Not passed', 'Users:num:Users not passed', 'WouldPass:num:Would pass', 'WouldBlock:num:Would block', 'WouldAsk:num:Would ask', 'NotApplied:num:Did not apply'
        Rows = @(foreach ($title in @($policy.Keys)) { $x = $policy[$title]; $n = { param($names) [int]($names | ForEach-Object { $x.Count[$_] } | Measure-Object -Sum).Sum }
                [pscustomobject]@{ Policy = $title; Mode = $x.Last -like 'reportOnly*' ? 'Report-only' : 'On'; Passed = & $n 'success'; NotMet = & $n 'failure'; Users = $x.Users.Count; WouldPass = & $n 'reportOnlySuccess'; WouldBlock = & $n 'reportOnlyFailure'; WouldAsk = & $n 'reportOnlyInterrupted'; NotApplied = & $n @('notApplied', 'reportOnlyNotApplied', 'notEnabled') } }) | Sort-Object NotMet, WouldBlock -Descending }
    & $case @{ Id = 'CHG-24*'; Tab = 'changes'; Title = 'Failed or denied changes'; Needs = 'audits'; Meaning = 'Many failures from one account can mean that somebody tries what they can do.'; Columns = 'T:time:Time', 'What:text:What', 'Detail:text:Object', 'Result:text:Reason', 'By:account:Done by', 'IP:text:IP address'; Rows = & $list ('changes-failed') }
    & $case @{ Id = 'CHG-23'; Tab = 'changes'; Title = 'All other changes'; Needs = 'audits'; Meaning = 'Mostly technical side effects of the changes above.'; Columns = $change; Rows = & $list 'other' }

    # ---------- Right now ----------
    $userOf = @{}; foreach ($u in $m.users) { $userOf[$u.id] = $u }; $mfaOf = @{}; foreach ($u in $m.mfa) { $mfaOf[$u.id] = $u }
    $roleName = @{}; foreach ($r in $m.roledefinitions) { $roleName[$r.id] = $r.displayName }
    $lastIn = { param($u) $a = $u.signInActivity; $t = $a.lastSuccessfulSignInDateTime ? $a.lastSuccessfulSignInDateTime : $a.lastSignInDateTime; if ($t) { ConvertTo-Utc $t } }
    $hasActivity = [bool]($m.users | Where-Object { $_.signInActivity } | Select-Object -First 1)
    $admins = foreach ($set in @{ Rows = $m.roles; How = 'Active' }, @{ Rows = $m.eligible; How = 'Eligible' }) { foreach ($a in $set.Rows) {
            $type = "$($a.principal.'@odata.type')" -replace '.*\.'; $u = $userOf[$a.principalId]; $f = $mfaOf[$a.principalId]; $role = $roleName[$a.roleDefinitionId]; $isUser = $type -eq 'user' -or $u
            [pscustomobject]@{ Id = $a.principalId; Account = if ($a.principal.userPrincipalName) { $a.principal.userPrincipalName.ToLower() } else { "$($a.principal.displayName)" }; Type = $isUser ? 'User' : $type -eq 'group' ? 'Group' : $type -eq 'servicePrincipal' ? 'App' : $type; Role = $role ? $role : $a.roleDefinitionId; How = $set.How; Powerful = $role -in $script:PowerfulRoles
                Mfa = if (-not $isUser) { '' } elseif (-not $f) { 'Unknown' } elseif ($f.isMfaRegistered) { 'Yes' } else { 'No' }; Enabled = if ($u) { $u.accountEnabled ? 'Yes' : 'No' } else { '' }; Last = if ($u) { & $lastIn $u }
                Check = if ($isUser -and $f -and -not $f.isMfaRegistered) { 'No MFA' } elseif ($role -in $script:PowerfulRoles) { 'Powerful' } else { '' } } } }
    & $case @{ Id = 'INV-41*'; Tab = 'now'; Title = 'Who is an admin'; Needs = 'roles', 'eligible', 'roledefinitions'; Meaning = 'Microsoft recommends fewer than five Global Administrators. Members of groups are not listed one by one.'
        Columns = 'Check:level:Check', 'Account:account:Who', 'Role:text:Role', 'How:text:Role is', 'Type:text:Type', 'Mfa:text:MFA registered', 'Enabled:text:Enabled', 'Last:time:Last sign-in'
        Rows = @($admins | Sort-Object @{ e = { $_.Check -eq 'No MFA' ? 0 : $_.Powerful ? 1 : 2 } }, Role, Account) }
    $noMfa = foreach ($f in $m.mfa) { if (-not $f.isMfaRegistered) { $u = $userOf[$f.id]; if ($u -and -not $u.accountEnabled) { continue }; [pscustomobject]@{ Check = $f.isAdmin ? 'Admin' : ''; Account = "$($f.userPrincipalName)".ToLower(); Type = "$($f.userType)"; Admin = [bool]$f.isAdmin; Methods = $f.methodsRegistered; Last = if ($u) { & $lastIn $u } } } }
    & $case @{ Id = 'INV-11'; Tab = 'now'; Title = 'Enabled users without MFA'; Needs = 'mfa'; Meaning = 'They have no method for MFA. Whoever knows the password can register one first. Guests can use MFA of their own organization.'
        Columns = 'Check:level:Check', 'Account:account:User', 'Type:text:Type', 'Admin:text:Admin', 'Methods:list:Registered methods', 'Last:time:Last sign-in'; Rows = @($noMfa | Sort-Object @{ e = 'Admin'; Descending = $true }, Type, Account) }
    $limit = $until.AddDays(-90); $inactive = if ($hasActivity) { foreach ($u in $m.users) { if (-not $u.accountEnabled) { continue }; $t = & $lastIn $u; $made = ConvertTo-Utc $u.createdDateTime; if (($t -and $t -lt $limit) -or (-not $t -and $made -and $made -lt $limit)) { [pscustomobject]@{ Account = $u.userPrincipalName.ToLower(); Type = $u.userType; Last = $t; Days = $t ? [int]($until - $t).TotalDays : $null; Created = $made; Password = if ($u.lastPasswordChangeDateTime) { ConvertTo-Utc $u.lastPasswordChangeDateTime } } } } }
    & $case @{ Id = 'INV-21'; Tab = 'now'; Title = 'Enabled accounts without a sign-in for 90 days'; Needs = 'users'; Meaning = 'Disable accounts that nobody uses. An empty last sign-in means that none is known.'; Note = $hasActivity ? '' : 'The last sign-in is not available. It needs Entra ID P1.'
        Columns = 'Account:account:User', 'Type:text:Type', 'Last:time:Last sign-in', 'Days:num:Days ago', 'Created:time:Created', 'Password:time:Password changed'; Rows = @($inactive | Sort-Object Last) }
    & $case @{ Id = 'INV-13*'; Tab = 'now'; Title = 'Users at risk'; Needs = 'riskyusers'; Meaning = 'Microsoft thinks that these accounts can be in the wrong hands. Confirm or dismiss the risk in Entra ID Protection.'
        Columns = 'Updated:time:Updated', 'Account:account:User', 'Level:text:Level', 'State:text:State', 'Detail:text:Detail'; Rows = @($m.riskyusers | ForEach-Object { [pscustomobject]@{ Updated = ConvertTo-Utc $_.riskLastUpdatedDateTime; Account = "$($_.userPrincipalName)".ToLower(); Level = $_.riskLevel; State = $_.riskState; Detail = $_.riskDetail } }) }
    $secrets = foreach ($a in $m.applications) { foreach ($kind in 'passwordCredentials', 'keyCredentials') { foreach ($c in $a.$kind) { $end = ConvertTo-Utc $c.endDateTime; $days = [int][Math]::Floor(($end - $until).TotalDays)
                [pscustomobject]@{ Check = $days -lt 0 ? 'Expired' : $days -le 30 ? 'Soon' : ''; App = $a.displayName; Kind = $kind -eq 'keyCredentials' ? 'Certificate' : 'Secret'; Name = $c.displayName; End = $end; Days = $days; Created = if ($c.startDateTime) { ConvertTo-Utc $c.startDateTime }; Owners = @($a.owners | Where-Object { $_ }).Count } } } }
    & $case @{ Id = 'INV-31'; Tab = 'now'; Title = 'Secrets and certificates of apps'; Needs = 'applications'; Meaning = 'Renew what expires soon, remove what is expired. An app without an owner has nobody to ask.'
        Columns = 'Check:level:Check', 'App:account:App', 'Kind:text:Type', 'Name:text:Name', 'End:time:Expires', 'Days:num:Days left', 'Created:time:Created', 'Owners:num:Owners'; Rows = @($secrets | Sort-Object End) }
    $appRole = @{}; foreach ($r in $m.graphroles[0].appRoles) { $appRole[$r.id] = $r.value }; $principal = @{}; foreach ($p in $m.principals) { $principal[$p.id] = $p }
    $rights = @(foreach ($g in Group-Rows $m.appgrants { $_.principalId }) { [pscustomobject]@{ App = $g.Rows[0].principalDisplayName; How = 'On its own'; List = @($g.Rows | ForEach-Object { $appRole[$_.appRoleId] }) } }
        foreach ($g in Group-Rows ($m.usergrants | Where-Object consentType -eq 'AllPrincipals') { $_.clientId }) { [pscustomobject]@{ App = $principal[$g.Key] ? $principal[$g.Key].displayName : $g.Key; How = 'For every user'; List = & $uniq ($g.Rows.scope -split ' ') } })
    & $case @{ Id = 'INV-32*'; Tab = 'now'; Title = 'What apps are allowed to do'; Needs = 'appgrants', 'usergrants', 'principals'; Meaning = 'On its own: the app uses the permission without any user. For every user: an admin agreed for the whole organization. Includes apps from Microsoft. Application permissions are listed for Microsoft Graph only.'
        Columns = 'Check:level:Check', 'App:account:App', 'How:text:Works', 'N:num:Permissions', 'Powerful:list:Powerful ones', 'All:list:All'; Rows = @($rights | ForEach-Object { $p = Test-Permission ($_.List -join ' '); [pscustomobject]@{ Check = $p ? 'Powerful' : ''; App = $_.App; How = $_.How; N = @($_.List).Count; Powerful = $p; All = $_.List } } | Sort-Object @{ e = { $_.Powerful.Count }; Descending = $true }, App) }
    $names = { param($ids) @($ids | Where-Object { $_ } | ForEach-Object { if ($userOf[$_]) { $userOf[$_].userPrincipalName } elseif ($roleName[$_]) { $roleName[$_] } else { $_ } }) }
    & $case @{ Id = 'INV-42*'; Tab = 'now'; Title = 'Conditional Access policies'; Needs = 'policies'; Meaning = 'Check that an enabled policy requires MFA for everybody, and that every exception has a reason.'
        Columns = 'State:text:State', 'Name:text:Policy', 'Who:list:Applies to', 'Out:list:Excluded', 'Apps:list:Apps', 'Does:list:Requires', 'Changed:time:Changed'
        Rows = @($m.policies | ForEach-Object { $c = $_.conditions; [pscustomobject]@{ State = @{ enabled = 'On'; disabled = 'Off'; enabledForReportingButNotEnforced = 'Report-only' }["$($_.state)"]; Name = $_.displayName; Who = @(& $names $c.users.includeUsers) + @(& $names $c.users.includeRoles) + @($c.users.includeGroups | Where-Object { $_ } | ForEach-Object { "group $_" }); Out = @(& $names $c.users.excludeUsers) + @(& $names $c.users.excludeRoles) + @($c.users.excludeGroups | Where-Object { $_ } | ForEach-Object { "group $_" }); Apps = @($c.applications.includeApplications) + @($c.applications.includeUserActions); Does = @($_.grantControls.builtInControls) + @($_.grantControls.authenticationStrength.displayName); Changed = ConvertTo-Utc ($_.modifiedDateTime ? $_.modifiedDateTime : $_.createdDateTime) } } | Sort-Object State, Name) }
    & $case @{ Id = 'INV-43*'; Tab = 'now'; Title = 'Named locations'; Needs = 'locations'; Meaning = 'Policies can skip MFA in trusted locations. Keep them few and small.'
        Columns = 'Trusted:text:Trusted', 'Name:text:Name', 'What:list:Addresses or countries', 'Changed:time:Changed'; Rows = @($m.locations | ForEach-Object { [pscustomobject]@{ Trusted = $_.isTrusted ? 'Yes' : 'No'; Name = $_.displayName; What = @($_.ipRanges.cidrAddress) + @($_.countriesAndRegions); Changed = ConvertTo-Utc ($_.modifiedDateTime ? $_.modifiedDateTime : $_.createdDateTime) } }) }
    $a = $m.authorization[0]; $d = $a.defaultUserRolePermissions; $yes = { param($v) if ($null -eq $v) { 'Unknown' } elseif ($v) { 'Yes' } else { 'No' } }
    $settings = @(
        if ($m.defaults) { [pscustomobject]@{ Name = 'Security defaults'; Value = $m.defaults[0].isEnabled ? 'On' : 'Off'; Why = 'Basic protection for everybody. Off is normal when Conditional Access policies replace them.' } }
        if ($a) {
            [pscustomobject]@{ Name = 'Users can register apps'; Value = & $yes $d.allowedToCreateApps; Why = 'No is safer.' }
            [pscustomobject]@{ Name = 'Users can allow apps to read their data'; Value = (@($d.permissionGrantPoliciesAssigned | Where-Object { $_ -like 'ManagePermissionGrantsForSelf*' }) -replace '.*\.' -join ', ') ; Why = 'Empty means no. "legacy" allows any app, "low" only harmless permissions, "recommended" follows the current advice of Microsoft.' }
            [pscustomobject]@{ Name = 'Users can create new tenants'; Value = & $yes $d.allowedToCreateTenants; Why = 'No is safer.' }
            [pscustomobject]@{ Name = 'Who can invite guests'; Value = $a.allowInvitesFrom; Why = '"everyone" includes guests themselves.' }
        }
        foreach ($x in $m.methods[0].authenticationMethodConfigurations) { [pscustomobject]@{ Name = "Sign-in method: $($x.id)"; Value = $x.state -eq 'enabled' ? 'On' : 'Off'; Why = $x.id -in 'Sms', 'Voice' ? 'Weak, easy to intercept.' : $x.id -in 'Fido2', 'X509Certificate' ? 'Strong, resists phishing.' : '' } }
        foreach ($x in $m.domains) { [pscustomobject]@{ Name = "Domain: $($x.id)"; Value = "$($x.authenticationType)$($x.isVerified ? '' : ', not verified')"; Why = $x.authenticationType -eq 'Federated' ? 'Another system signs users in. Check that you know it.' : '' } })
    & $case @{ Id = 'INV-44*'; Tab = 'now'; Title = 'Settings of the organization'; Needs = 'defaults', 'authorization', 'methods', 'domains'; Meaning = 'The current values, with a hint what is safer.'; Columns = 'Name:text:Setting', 'Value:text:Value', 'Why:text:Good to know'; Rows = $settings }

    # ---------- Overview ----------
    $levels = @{ Critical = 1; High = 2; Medium = 3; Low = 4 }
    $findings = @(foreach ($r in $RuleResult) { foreach ($f in $r.Findings) { [ordered]@{ rule = $r.Id; level = $levels[$r.Severity]; account = $f.Account; finding = $f.Finding; detail = $f.Detail; ip = $f.IP; country = Get-Flag $f.Country; count = $f.Count; first = $f.First.ToString('yyyy-MM-ddTHH:mm:ssZ'); last = $f.Last.ToString('yyyy-MM-ddTHH:mm:ssZ'); ids = $f.Ids } } }) | Sort-Object { $_.level }, { -[datetime]::Parse($_.last).Ticks }

    $name = @{ risk = 'risk detected'; 'mfa-denied' = 'failed MFA'; locked = 'locked or disabled'; 'ca-blocked' = 'blocked by a policy'; failed = 'failed sign-in'; nomfa = 'signed in without MFA'; 'password-admin' = 'password reset by an admin', 'reset a password'; 'password-sspr' = 'reset own password'; 'password-user' = 'changed password'
        'mfa-added' = 'MFA added', 'added MFA for a user'; 'mfa-removed' = 'MFA removed', 'removed MFA of a user'; created = 'account created', 'created a user'; removed = 'account deleted, disabled or restored', 'deleted, disabled or restored a user'; guests = 'guest invitation', 'invited a guest'; roles = 'admin role changed', 'changed an admin role'; pim = 'role activated', ''
        credentials = 'app credential changed', 'changed an app credential'; 'app-owners' = 'app owner changed', 'changed an app owner'; permissions = 'app permission granted', 'granted an app permission'; ca = 'changed a policy or location', 'changed a policy or location'; settings = 'changed organization settings', 'changed organization settings'; domains = 'changed a domain', 'changed a domain'; crosstenant = 'changed access between organizations', 'changed access between organizations'; 'changes-failed' = 'failed change' }
    $onApps = 'credentials', 'app-owners', 'permissions'; $acts = @{}; $add = { param($who, $e, $text, $mark, $shown) if ("$who") { $key = "$who".ToLower(); if (-not $acts[$key]) { $acts[$key] = [Collections.Generic.List[object]]::new() }; $acts[$key].Add([pscustomobject]@{ T = $e.T; Slot = $e.Slot; Text = $text; Mark = $mark; Name = $shown }) } }
    $country = @{}
    foreach ($e in $events) {
        $view = foreach ($v in 'mfa-denied', 'locked', 'ca-blocked', 'nomfa') { if ($v -in $e.Views) { $v; break } }; if (-not $view) { $view = $e.Views[0] }
        $texts = @($name[$view]); $mark = if ($view -in 'failed', 'mfa-denied', 'locked', 'ca-blocked', 'risk', 'sp-failed') { 3 } elseif ($view -in 'signedin', 'nomfa', 'sp') { 1 } elseif ($texts[0] -and $view -ne 'changes-failed') { 2 } else { 0 }
        if ($e.Source -eq 'Sign-in' -and $e.Status -eq 'Success' -and $e.Country -and $country[$e.Account] -ne $e.Country) { $country[$e.Account] = $e.Country; & $add $e.Account $e "signed in from $(Get-Flag $e.Country)" 1 $e.Account }
        if ($view -in $onApps) { & $add $e.Account $e $texts[-1] $mark $e.Account; $app = $e.Detail.Split(': ')[0]; & $add $app $e $texts[0] $mark $app }
        else { & $add $e.Account $e $texts[0] $mark $e.Account; if ($e.By -like '*@*' -and $e.By -ne $e.Account) { & $add $e.By $e ($texts.Count -gt 1 ? $texts[1] : '') ($texts.Count -gt 1 -and $texts[1] ? 2 : 0) $e.By } }
    }
    $foundBy = @{}; foreach ($f in $findings) { if ($f.account) { $k = $f.account.ToLower(); if (-not $foundBy[$k]) { $foundBy[$k] = @() }; $foundBy[$k] += $f } }
    $title = @{}; foreach ($r in $RuleResult) { $title[$r.Id] = $r.Title }
    $stories = foreach ($key in @(@($acts.Keys) + @($foundBy.Keys) | Select-Object -Unique)) {
        $all = @($acts[$key] | Where-Object { $_ } | Sort-Object T); $told = @($all | Where-Object Text); $kinds = @($told.Text | Where-Object { $_ -notlike 'signed in from*' } | Select-Object -Unique).Count; $mine = @($foundBy[$key] | Where-Object { $_ })
        if (-not $mine -and $kinds -lt 3) { continue }
        $runs = [Collections.Generic.List[object]]::new(); foreach ($x in $told) { if ($runs.Count -and $runs[-1].x -eq $x.Text) { $runs[-1].n++; $runs[-1].e = $x.T.ToString('o') } else { $runs.Add([ordered]@{ t = $x.T.ToString('o'); e = $x.T.ToString('o'); x = $x.Text; n = 1 }) } }
        $marks = [int[]]::new(24); foreach ($x in $all) { $i = $x.Slot; $marks[$i] = [Math]::Max($marks[$i], $x.Mark) }; foreach ($f in $mine) { $marks[(Get-Slot ([datetime]::Parse($f.last).ToUniversalTime()) $from $until)] = 4 }
        [ordered]@{ account = $mine ? $mine[0].account : $all[-1].Name; level = $mine ? ($mine.level | Measure-Object -Minimum).Minimum : 9; kinds = $kinds; rules = @($mine | ForEach-Object { $title[$_.rule] } | Select-Object -Unique); marks = $marks; skipped = [Math]::Max(0, $runs.Count - 12); steps = @($runs | Select-Object -Last 12); last = $all ? $all[-1].T.ToString('yyyy-MM-ddTHH:mm:ssZ') : $mine[0].last }
    }
    $stories = @($stories | Sort-Object { $_.level }, { -$_.kinds } | Select-Object -First 100)

    $lanes = @(@('Successful sign-ins', $false, @('signedin')), @('Failed sign-ins and risks', $true, @('failed', 'sp-failed', 'risk')), @('Passwords and MFA', $false, @('password-user', 'password-sspr', 'password-admin', 'mfa-added', 'mfa-removed')), @('Accounts, groups and devices', $false, @('created', 'removed', 'guests', 'licenses', 'groups', 'group-changed', 'devices')),
        @('Apps and permissions', $false, @('credentials', 'app-owners', 'app-changed', 'permissions', 'permissions-removed')), @('Roles, policies and settings', $false, @('roles', 'pim', 'ca', 'settings', 'domains', 'crosstenant')), @('Failed changes', $true, @('changes-failed', 'password-failed')), @('Sign-ins of apps', $false, @('sp')))
    $pulse = foreach ($lane in $lanes) {
        $rows = @($events | Where-Object { $_.Views[0] -in $lane[2] }); $counts = [int[]]::new(24); foreach ($e in $rows) { $counts[$e.Slot]++ }
        $top = ($counts | Measure-Object -Maximum).Maximum; $at = $counts.IndexOf([int]$top); $behind = ''
        if ($top) { $who = @($rows | Where-Object { $_.Slot -eq $at } | ForEach-Object { $_.By ? $_.By : $_.Account } | Group-Object | Sort-Object Count -Descending)[0]; $behind = "$($who.Name) ($([int](100 * $who.Count / $top)) %)" }
        [ordered]@{ lane = $lane[0]; bad = $lane[1]; counts = $counts; number = $rows.Count; people = (& $uniq ($rows | ForEach-Object { $_.By ? $_.By : $_.Account })).Count; behind = $behind }
    }
    $check = { param($label, $why, $base, [scriptblock]$test) $all = @($base).Count; $bad = @($base | Where-Object { -not (& $test $_) }); $u = & $uniq $bad.Account 1000
        [ordered]@{ check = $label; meaning = $why; share = $all ? [int][Math]::Floor(100 * ($all - $bad.Count) / $all) : $null; good = $all - $bad.Count; all = $all; users = $u.Count; who = @($u | Select-Object -First 5) } }
    $named = @($ok | Where-Object { $_.Steps | Where-Object { $_.authenticationMethod -and $_.authenticationMethod -ne 'Previously satisfied' } })
    $protection = @(
        & $check 'With MFA' 'The sign-in needed MFA, now or earlier in the same session. Aim for 100 %.' $ok { param($s) $s.Mfa }
        & $check 'With a strong method' 'Passkey, security key, Windows Hello or certificate. Counts only sign-ins where the log names the method.' $named { param($s) ($s.Steps.authenticationMethod -join ' ') -match 'Passkey|FIDO2|Windows Hello|X\.509|Certificate' }
        & $check 'Checked by Conditional Access' 'At least one enabled policy applied and passed. Security defaults do not count here.' $ok { param($s) $s.CaStatus -eq 'success' }
        & $check 'From a managed device' '0 % is normal if you do not manage devices.' $ok { param($s) $s.Managed -or $s.Compliant }
        & $check 'Without a risky protocol' 'No old protocol, device code or password sent by the app. Aim for 100 %.' $ok { param($s) $s.Client -in 'Browser', 'Mobile Apps and Desktop clients', '', 'Unknown' -and $s.Protocol -notin 'deviceCode', 'ropc' })
    $trend = { param($rows) $c = [int[]]::new(24); foreach ($r in $rows) { $c[$r.Slot]++ }; , $c }
    $has = { param($key) $m.Sources[$key].status -notin 'Not available', 'Skipped' -and $m.Sources[$key] }
    $people = @($m.Changes | Where-Object ByUser); $ga = @($admins | Where-Object { $_.Role -eq 'Global Administrator' -and $_.Type -eq 'User' } | Select-Object -ExpandProperty Id -Unique)
    $adminNoMfa = @($admins | Where-Object Check -eq 'No MFA' | Select-Object -ExpandProperty Id -Unique); $bad = @($secrets | Where-Object Check); $on = @($m.policies | Where-Object state -eq 'enabled').Count
    $tile = { param($group, $label, $value, $note, $go, $trend = $null, [switch]$warn) [ordered]@{ group = $group; title = $label; value = "$value"; note = $note; go = $go; trend = $trend; warn = [bool]$warn } }
    $no = '–'; $gone = 'not available, see Logs'
    $tiles = @(
        if (& $has 'signins') {
            & $tile 'period' 'Users signed in' (& $uniq $ok.Account 1000000).Count "$($ok.Count) sign-ins" 'APP-11' (& $trend $ok)
            & $tile 'period' 'Sign-ins with MFA' ($ok.Count ? "$([int][Math]::Floor(100 * @($ok | Where-Object Mfa).Count / $ok.Count)) %" : $no) "$(@($ok | Where-Object { -not $_.Mfa }).Count) without MFA" 'USR-23' (& $trend ($ok | Where-Object Mfa))
            & $tile 'period' 'Failed sign-ins' $failed.Count "$((& $uniq $failed.Account 1000000).Count) users" 'USR-31' (& $trend $failed)
            & $tile 'period' 'Countries' (& $uniq $ok.Country 1000).Count ((& $flags (& $uniq $ok.Country 5)) -join '  ') 'LOC-12*'
        } else { & $tile 'period' 'Sign-ins' $no $gone 'logs' }
        if (& $has 'audits') { & $tile 'period' 'Changes made by people' $people.Count "by $((& $uniq $people.By 1000000).Count) accounts" 'CHG-23' (& $trend $people) } else { & $tile 'period' 'Changes' $no $gone 'logs' }
        if (& $has 'roles') { & $tile 'now' 'Global Administrators' $ga.Count 'fewer than five is recommended' 'INV-41*' -warn:($ga.Count -ge 5)
            if (& $has 'mfa') { & $tile 'now' 'Admins without MFA' $adminNoMfa.Count ($adminNoMfa.Count ? 'fix this first' : 'all registered') 'INV-41*' -warn:([bool]$adminNoMfa.Count) } }
        if (& $has 'mfa') { & $tile 'now' 'Users without MFA' @($noMfa).Count 'enabled accounts' 'INV-11' }
        if (& $has 'applications') { & $tile 'now' 'App secrets to renew' $bad.Count "$(@($bad | Where-Object Check -eq 'Expired').Count) expired, the rest within 30 days" 'INV-31' }
        if ((& $has 'policies') -and (& $has 'defaults')) { $sd = [bool]$m.defaults[0].isEnabled; & $tile 'now' 'Protection of sign-ins' ($sd ? 'Security defaults' : "$on policies on") ($sd -or $on ? 'check who is excluded' : 'nothing is enforced') 'INV-42*' -warn:(-not $sd -and -not $on) })

    $max = 20000
    [ordered]@{
        meta = [ordered]@{ name = $m.Run.name; tenant = $m.Run.tenantName; tenantId = $m.Run.tenantId; account = $m.Run.account; from = $m.From.ToString('o'); until = $m.Until.ToString('o'); hours = $m.Run.hours; historyDays = $m.Run.historyDays; records = $events.Count; shown = [Math]::Min($max, $events.Count) }
        sources = @($m.Run.sources); tiles = $tiles; findings = @($findings); stories = $stories; pulse = @($pulse); protection = $protection; cases = $cases
        rules = @($RuleResult | ForEach-Object { [ordered]@{ id = $_.Id; severity = $_.Severity; section = $_.Section; title = $_.Title; meaning = $_.Meaning; action = $_.Action; status = $_.Status; note = $_.Note; count = $_.Findings.Count } })
        records = @($events | Select-Object -Last $max | ForEach-Object { , @($_.T.ToString('yyyy-MM-ddTHH:mm:ssZ'), $_.Source, $_.Status, $_.Account, $_.Event, $_.Result, (Get-Flag $_.Country), $_.IP, $_.By, $_.Detail, $_.Id) })
    }
}
