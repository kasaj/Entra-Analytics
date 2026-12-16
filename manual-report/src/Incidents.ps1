# Connects findings that belong together into one case and compares them with the settings right now.
# Two findings are connected when, at most 48 hours apart:
#   1. they are about the same account or app,
#   2. an account with a finding made the change that the other finding is about, or
#   3. they share an IP address, at least one is an unusual sign-in, and at most 3 accounts use the address. A shared office or VPN address proves nothing.

$script:Stages = [ordered]@{
    'Unusual sign-in'   = 11, 12, 13, 14, 15, 16, 21, 22, 31, 32, 33, 34, 35, 36, 37, 38, 48, 61
    'New way in'        = 23, 24, 25, 28, 52, 53, 54, 55, 57
    'More power'        = 41, 42, 49, 51, 56
    'Weaker protection' = 26, 43, 44, 45
    'Deleted or reset'  = 27, 46, 47
}
# How an IP address is connected to an account. The first that fits is shown.
$script:FromAddress = [ordered]@{ 13 = 'signed in after many wrong passwords'; 11 = 'tried many accounts'; 21 = 'sent many MFA prompts'; 12 = 'tried many passwords'; 48 = 'used the emergency account'; 61 = 'Microsoft sees a risk'; 53 = 'signed in as the app'; 57 = 'signed in as the app'; 24 = 'signed in from a new country'; 32 = 'signed in from a new country'; 33 = 'signed in from an unexpected country'; 35 = 'signed in with a device code'; 34 = 'signed in with an old protocol'; 36 = 'the app sent the password' }

function New-EntraIncidents {
    param($Model, $RuleResult, $Admins, $Secrets, $Rights)
    $m = $Model; $gap = [timespan]::FromHours(48)
    $has = { param($key) $m.Sources[$key] -and $m.Sources[$key].status -in 'OK', 'Empty' }
    $rank = @{ Critical = 1; High = 2; Medium = 3; Low = 4 }
    $accountKey = { param($name) 'a:' + "$name".ToLower() }

    $findings = @(foreach ($r in $RuleResult) { $n = [int]$r.Id.Substring(4); foreach ($f in $r.Findings) {
                $stage = @($script:Stages.Keys | Where-Object { $n -in $script:Stages[$_] })[0]
                [pscustomobject]@{ N = $n; Rule = $r; F = $f; Level = $rank[$r.Severity]; Stage = $stage; Key = $f.Account ? (& $accountKey $f.Account) : "i:$($f.IP)"; Case = 0 } } })
    if (-not $findings) { return }

    # Addresses that people share are not a connection
    $usersOf = @{}; foreach ($s in @($m.SignIns) + @($m.Background) + @($m.Apps)) { if ($s.IP -and $s.Code -eq '0') { if (-not $usersOf[$s.IP]) { $usersOf[$s.IP] = [Collections.Generic.HashSet[string]]::new() }; $null = $usersOf[$s.IP].Add($s.Account.ToLower()) } }
    $signInAddress = [Collections.Generic.HashSet[string]]::new(); foreach ($s in @($m.SignIns) + @($m.Apps)) { if ($s.IP) { $null = $signInAddress.Add($s.IP) } }
    $private = { param($ip) $ip -and $signInAddress.Contains($ip) -and (-not $usersOf[$ip] -or $usersOf[$ip].Count -le 3) }

    # Findings with the same key, close in time, get the same case
    $parent = [int[]](0..($findings.Count - 1)); $top = { param($i) while ($parent[$i] -ne $i) { $i = $parent[$i] }; $i }
    $subjects = [Collections.Generic.HashSet[string]]::new([string[]]$findings.Key)
    $shared = @{}; $join = { param($key, $i) if (-not $shared.ContainsKey($key)) { $shared[$key] = [Collections.Generic.List[int]]::new() }; $shared[$key].Add($i) }
    for ($i = 0; $i -lt $findings.Count; $i++) {
        $x = $findings[$i]; & $join $x.Key $i
        foreach ($by in $x.F.By) { $key = & $accountKey $by; if ($key -ne $x.Key -and $subjects.Contains($key)) { & $join $key $i } }
        if ($x.N -notin 31, 37, 38) { foreach ($ip in $x.F.IPs) { if (& $private $ip) { & $join "i:$ip" $i } } }
    }
    foreach ($key in $shared.Keys) {
        $list = @($shared[$key] | Sort-Object -Unique | Sort-Object { $findings[$_].F.First })   # 0 is a valid index
        if ($key -like 'i:*' -and $findings[$list].Stage -notcontains 'Unusual sign-in') { continue }
        $until = $null; $last = -1
        foreach ($i in $list) {
            if ($last -ge 0 -and $findings[$i].F.First - $until -le $gap) { $parent[(& $top $i)] = & $top $last }
            $last = $i; if (-not $until -or $findings[$i].F.Last -gt $until) { $until = $findings[$i].F.Last }
        }
    }
    for ($i = 0; $i -lt $findings.Count; $i++) { $findings[$i].Case = & $top $i }

    # ---------- Right now ----------
    $userOf = @{}; foreach ($u in $m.users) { $userOf["$($u.userPrincipalName)".ToLower()] = $u }
    $policyOf = @{}; foreach ($p in $m.policies) { $policyOf["$($p.displayName)"] = $p }
    $appNames = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase); foreach ($p in $m.principals) { $null = $appNames.Add("$($p.displayName)") }; foreach ($p in $m.applications) { $null = $appNames.Add("$($p.displayName)") }
    $registered = @{}; foreach ($p in $m.applications) { $registered["$($p.displayName)"] = $true }
    $atRisk = @($m.riskyusers | ForEach-Object { "$($_.userPrincipalName)".ToLower() })
    $noMfa = @($m.mfa | Where-Object { -not $_.isMfaRegistered } | ForEach-Object { "$($_.userPrincipalName)".ToLower() })
    $now = { param($text, $tone, $do = '') [pscustomobject]@{ Text = $text; Tone = $tone; Do = $do } }   # tone: open, done or info

    $stateOfAccount = { param($name, $mine)
        $user = $userOf[$name.ToLower()]
        if (-not $user) { if (& $has 'users') { & $now 'The account no longer exists' 'done' }; return }
        if (-not $user.accountEnabled) { & $now 'The account is disabled' 'done'; return }
        $roles = @($Admins | Where-Object { $_.Account -eq $name -and $_.How -eq 'Active' -and $_.Powerful } | ForEach-Object Role | Select-Object -Unique)
        $given = @($mine | Where-Object N -in 41, 42 | ForEach-Object { $_.F.Finding } | Select-Object -Unique)
        if ($roles) { & $now "Still has the role $($roles -join ', ')" 'open' $(if ($given | Where-Object { $_ -in $roles }) { "Remove the role $(($given | Where-Object { $_ -in $roles }) -join ', ') from $name" }) }
        if ((& $has 'roles') -and (& $has 'roledefinitions')) { $gone = @($given | Where-Object { $_ -in $script:PowerfulRoles -and $_ -notin $roles }); if ($gone) { & $now "No longer has the role $($gone -join ', ')" 'done' } }
        if ($name -in $atRisk) { & $now 'Microsoft still sees a risk' 'open' }
        if ($name -in $noMfa) { & $now 'Has no MFA method' 'open' }
    }
    $stateOfApp = { param($name, $mine)
        if (-not $appNames.Contains($name)) { if ((& $has 'principals') -and (& $has 'applications')) { & $now 'The app no longer exists' 'done' }; return }
        $granted = @($mine | Where-Object N -eq 51 | ForEach-Object { $_.F.Finding -split ', ' } | Select-Object -Unique)
        if ($granted -and (& $has 'appgrants') -and (& $has 'usergrants')) {
            $still = @($Rights | Where-Object App -eq $name | ForEach-Object { $_.List } | Where-Object { $_ -in $granted } | Select-Object -Unique)
            if ($still) { & $now "Still has the permission $($still -join ', ')" 'open' "Remove $($still -join ', ') from the app $name" }
            # Only Microsoft Graph permissions can be read, so a missing one is not proof that it was removed
        }
        if (($mine | Where-Object N -in 52, 53) -and $registered[$name]) {
            $fresh = @($Secrets | Where-Object { $_.App -eq $name -and $_.Created -ge $m.From -and $_.Days -ge 0 })
            if ($fresh) { $what = $fresh[0].Kind.ToLower(); & $now "The new $what still works" 'open' "Remove the new $what from the app $name" } else { & $now 'The new secret or certificate is gone' 'done' }
        }
    }
    $stateOfPolicy = { param($name, $finding)
        if ($finding -eq 'Security defaults turned off') {
            if (-not (& $has 'defaults') -or -not $m.defaults) { return }
            $on = @($m.policies | Where-Object state -eq 'enabled').Count
            if ($m.defaults[0].isEnabled) { & $now 'On again' 'done' } elseif ($on) { & $now "Still off, but $on Conditional Access policies are on" 'info' 'Check that the policies require MFA for everybody' } else { & $now 'Still off and no policy is on' 'open' 'Turn on security defaults or a policy that requires MFA' }
            return
        }
        if (-not (& $has 'policies')) { return }
        $p = $policyOf[$name]
        if (-not $p) { & $now 'The policy no longer exists' 'info' "Check that another policy replaces `"$name`"" } elseif ($p.state -eq 'enabled') { & $now 'On again' 'done' } else { & $now ($p.state -eq 'disabled' ? 'Still off' : 'Still report-only, it stops nobody') 'open' "Turn on the policy `"$name`" again" }
    }

    foreach ($group in $findings | Group-Object Case) {
        $mine = @($group.Group | Sort-Object { $_.F.First }); $nodes = [ordered]@{}; $edges = [Collections.Generic.List[object]]::new()
        $node = { param($key, $type, $name) if (-not $nodes.Contains($key)) { $nodes[$key] = [pscustomobject]@{ Key = $key; Type = $type; Name = $name; Parent = ''; Text = ''; T = $null; Also = @(); State = @() } }; $key }
        $who = { param($name) & $node (& $accountKey $name) ($name -like '*@*' ? 'Account' : 'App') $name }
        $edge = { param($a, $b, $text, $t, $order = 50) if ($a -ne $b) { $edges.Add([pscustomobject]@{ From = $a; To = $b; Text = $text; T = $t; Order = $order }) } }
        foreach ($x in $mine) {
            $f = $x.F; $self = if ($f.Account) { & $who $f.Account } else { & $node "i:$($f.IP)" 'IP address' $f.IP }
            if ($script:FromAddress.Contains([object]$x.N) -and $f.IP) { $a = & $node "i:$($f.IP)" 'IP address' $f.IP; & $edge $a $self $script:FromAddress[[object]$x.N] $f.Last (@($script:FromAddress.Keys).IndexOf($x.N)) }
            foreach ($by in $f.By) {
                $text = switch ($x.N) { 23 { 'reset the password' } 25 { 'created a temporary pass' } 26 { 'turned off MFA' } { $_ -in 41, 42 } { "$($by -match 'PIM' ? 'activated' : 'gave') the role $($f.Finding)" } 47 { 'created or deleted the account' } 51 { "gave the permission $($f.Finding)" } { $_ -in 52, 53 } { 'added a secret or certificate' } 54 { 'added an owner' } 55 { 'added an unsafe address' } 56 { 'agreed to its permissions' } default { '' } }
                if ($text) { & $edge (& $who $by) $self $text $f.First }
            }
            switch ($x.N) {
                { $_ -in 23, 24 } { & $edge $self (& $node "m:$($x.Key)" 'MFA method' 'New MFA method') 'added' $f.Last }
                43 { & $edge $self (& $node "p:$($f.Detail)" 'Protection' $f.Detail) $f.Finding.ToLower() $f.Last; $nodes["p:$($f.Detail)"].State = @(& $stateOfPolicy $f.Detail $f.Finding) }
                44 { & $edge $self (& $node "d:$($f.Detail)" 'Domain' $f.Detail) $f.Finding.ToLower() $f.Last }
                45 { & $edge $self (& $node "x:$($f.Detail)" 'Other organization' ($f.Detail ? $f.Detail : 'Access settings')) 'changed the access' $f.Last }
                { $_ -in 27, 46 } { & $edge $self (& $node "o:$($x.Key)$($x.N)" 'Many objects' $f.Finding) 'in one hour' $f.Last }
            }
        }
        # Each object hangs on the first thing that led to it. Other connections are written under it.
        foreach ($key in @($nodes.Keys)) {
            $in = @($edges | Where-Object To -eq $key | Group-Object From | ForEach-Object { $best = @($_.Group | Sort-Object Order, T); [pscustomobject]@{ From = $_.Name; T = $best[0].T; Text = @($best.Text | Select-Object -Unique -First 100)[0..1] -join ', ' -replace ', $' } } | Sort-Object T)
            foreach ($e in $in) {
                $loop = $false; $up = $e.From; while ($up) { if ($up -eq $key) { $loop = $true; break }; $up = $nodes[$up].Parent }
                if (-not $nodes[$key].Parent -and -not $loop) { $nodes[$key].Parent = $e.From; $nodes[$key].Text = $e.Text; $nodes[$key].T = $e.T }
                else { $nodes[$key].Also += "$($nodes[$e.From].Name): $($e.Text)" }
            }
            $own = @($mine | Where-Object Key -eq $key)
            if ($nodes[$key].Type -eq 'Account') { $nodes[$key].State = @(& $stateOfAccount $nodes[$key].Name $own) } elseif ($nodes[$key].Type -eq 'App' -and $own) { $nodes[$key].State = @(& $stateOfApp $nodes[$key].Name $own) }
            if ($nodes[$key].Type -eq 'IP address') { $from = @($m.SignIns | Where-Object { $_.IP -eq $nodes[$key].Name -and $_.Country } | Select-Object -First 1); if ($from) { $nodes[$key].State = @(& $now "$(Get-Flag $from[0].Country)$($from[0].City ? ", $($from[0].City)" : '')" 'info') } }
        }

        # The main account: who did most, then who has most findings
        $main = @($nodes.Values | Where-Object { $_.Key -in $mine.Key } | Sort-Object { -@($edges | Where-Object From -eq $_.Key).Count }, { $k = $_.Key; - @($mine | Where-Object Key -eq $k).Count } | Where-Object { $_.Type -ne 'IP address' })[0]
        if (-not $main) { $main = $nodes[$mine[0].Key] }
        $stages = @($mine | Where-Object Stage | Group-Object Stage | ForEach-Object { [ordered]@{ name = $_.Name; t = ($_.Group.F.Last | Measure-Object -Minimum).Minimum.ToString('o') } } | Sort-Object { $_.t })
        # Takeover is said only when the sign-in itself was suspicious and something sensitive followed
        $strong = @($mine | Where-Object { $_.Key -eq $main.Key -and ($_.N -in 13, 24, 31, 32, 33, 61, 48 -or ($_.N -eq 11 -and $_.F.Account) -or ($_.N -eq 21 -and $_.F.Finding -match 'then signed in')) })
        $later = if ($strong) { $start = ($strong.F.First | Measure-Object -Minimum).Minimum; @($mine | Where-Object { $_.Stage -and $_.Stage -ne 'Unusual sign-in' -and $_.F.Last -ge $start }) }
        $others = @($nodes.Values | Where-Object { $_.Key -ne $main.Key -and $_.Key -in $mine.Key -and $_.Type -ne 'IP address' } | ForEach-Object Name)
        $kind = if ($later) { 'takeover' } elseif (@($edges | Where-Object From -eq $main.Key).Count -ge 2) { 'changes' } else { 'other' }
        $title = switch ($kind) { 'takeover' { "Possible takeover of $($main.Name)" } 'changes' { "Sensitive changes by $($main.Name)" } default { $mine.Count -eq 1 ? $mine[0].Rule.Title : "$(@($mine.N | Select-Object -Unique).Count) signs about $($main.Name)" } }
        $open = @($nodes.Values | ForEach-Object { $_.State } | Where-Object Tone -eq 'open'); $done = @($nodes.Values | ForEach-Object { $_.State } | Where-Object Tone -eq 'done')

        # What to do, the most urgent first and every step once
        $do = [Collections.Generic.List[string]]::new()
        if ($kind -eq 'takeover') {
            $do.Add($main.Type -eq 'App' ? "Ask the owner of $($main.Name) whether this was planned. If not, or if you cannot reach them:" : "Call $($main.Name) on a number you already know. If it was not them, or if you cannot reach them:")
            if ($main.Type -eq 'Account' -and ($userOf[$main.Name.ToLower()] -or -not (& $has 'users'))) { $do.Add("Reset the password of $($main.Name) and revoke its sessions") }
            if ($mine | Where-Object { $_.N -in 23, 24 }) { $do.Add('Remove MFA methods that the user did not add') }
        }
        elseif ($kind -eq 'changes') { $do.Add("Ask $($main.Name) whether these changes were planned. If not:"); if ($mine | Where-Object N -eq 23) { $do.Add('Ask the users whose password was reset whether they asked for it and added the new MFA method') } }
        else { foreach ($x in $mine | Sort-Object Level) { $do.Add($x.Rule.Action) } }
        foreach ($s in $nodes.Values | ForEach-Object { $_.State } | Where-Object Do) { $do.Add($s.Do) }
        $bare = @($nodes.Values | Where-Object { $_.State | Where-Object Text -eq 'Has no MFA method' } | ForEach-Object Name)
        if ($bare) { $do.Add("Set up MFA for $(@($bare | Select-Object -First 3) -join ', ')$($bare.Count -gt 3 ? " and $($bare.Count - 3) more" : '')") }
        if ($kind -ne 'other') { foreach ($ip in $mine | Where-Object { $_.N -in 11, 13 -and $_.F.IP } | ForEach-Object { $_.F.IP } | Select-Object -Unique) { $do.Add("Block the IP address $ip") } }

        $why = [Collections.Generic.List[string]]::new()
        foreach ($e in $edges | Where-Object { $_.From -in $mine.Key -and $_.To -in $mine.Key -and $_.From -notlike 'i:*' } | Group-Object From, To) { $why.Add("$($nodes[$e.Group[0].From].Name) changed $($nodes[$e.Group[0].To].Name)") }
        foreach ($ip in $shared.Keys | Where-Object { $_ -like 'i:*' }) { $on = @(Select-Distinct ($shared[$ip] | Where-Object { $findings[$_].Case -eq $group.Group[0].Case } | ForEach-Object { $findings[$_].F.Account })); if ($on.Count -gt 1) { $why.Add("The IP address $($ip.Substring(2)) appears at $($on -join ' and ')") } }
        $index = @($nodes.Keys)
        [ordered]@{
            level = ($mine.Level | Measure-Object -Minimum).Minimum; kind = $kind; title = $title; main = $main.Name; others = $others; first = ($mine.F.First | Measure-Object -Minimum).Minimum.ToString('o'); last = ($mine.F.Last | Measure-Object -Maximum).Maximum.ToString('o')
            stages = $stages; open = $open.Count; done = $done.Count; why = @($why | Select-Object -Unique); actions = @($do | Select-Object -Unique)
            nodes = @($nodes.Values | ForEach-Object { [ordered]@{ type = $_.Type; name = $_.Name; parent = $_.Parent ? $index.IndexOf($_.Parent) : -1; text = $_.Text; t = $_.T ? $_.T.ToString('o') : ''; found = $_.Key -in $mine.Key; also = @($_.Also); state = @($_.State | Where-Object { $_ } | ForEach-Object { [ordered]@{ text = $_.Text; tone = $_.Tone } }) } })
            findings = @($mine | ForEach-Object { [ordered]@{ rule = $_.Rule.Id; level = $_.Level; account = $_.F.Account; finding = $_.F.Finding; t = $_.F.Last.ToString('o') } })
        }
    }
}
