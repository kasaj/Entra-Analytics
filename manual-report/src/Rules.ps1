# The detection rules. Same IDs, thresholds and logic as queries/threats. Texts come from texts.json, which scripts/build.py writes from those files.
# Every rule returns findings. Change a threshold here and in the query of the same ID.

$script:PowerfulRoles = 'Global Administrator', 'Privileged Role Administrator', 'Privileged Authentication Administrator', 'Security Administrator', 'Conditional Access Administrator', 'Application Administrator', 'Cloud Application Administrator', 'Authentication Administrator', 'User Administrator', 'Exchange Administrator', 'SharePoint Administrator', 'Intune Administrator', 'Hybrid Identity Administrator', 'Domain Name Administrator'
$script:PowerfulPermissions = 'Mail.Read', 'Mail.ReadWrite', 'Mail.Send', 'MailboxSettings.ReadWrite', 'Files.Read.All', 'Files.ReadWrite.All', 'Sites.Read.All', 'Sites.ReadWrite.All', 'Sites.FullControl.All', 'User.ReadWrite.All', 'Directory.ReadWrite.All', 'Directory.AccessAsUser.All', 'Group.ReadWrite.All', 'Application.ReadWrite.All', 'AppRoleAssignment.ReadWrite.All', 'RoleManagement.ReadWrite.Directory', 'Policy.ReadWrite.ConditionalAccess', 'UserAuthenticationMethod.ReadWrite.All', 'full_access_as_app', 'Exchange.ManageAsApp'

function New-Finding($Rows, $Account, $Finding, $Detail, $Last = $null, $Count = 0, $First = $null, $By = $null) {
    # Rows are the records behind the finding, oldest first
    $Rows = @($Rows); $end = $Last ? $Last : $Rows[-1]
    [pscustomobject]@{ Account = "$Account"; Finding = "$Finding"; Detail = "$Detail"; IP = "$($end.IP)"; Country = "$($end.Country)"; Count = $Count ? $Count : $Rows.Count
        First = $First ? $First : $Rows[0].T; Last = $end.T; Ids = @($Rows.Id | Select-Object -Last 10)
        By = @(Select-Distinct ($By ? $By : $Rows.By) | Where-Object { $_ -ne $Account }); IPs = @(Select-Distinct (@($end.IP) + @($Rows.IP)) 20) }   # who did it and from where, used to connect findings
}
function Test-Permission([string]$Text) { @($script:PowerfulPermissions | Where-Object { $Text -match "(?<![A-Za-z0-9])$([regex]::Escape($_))(?![A-Za-z0-9])" }) }
function Get-Km($a, $b) {
    $r = [Math]::PI / 180; $x = [Math]::Sin(($b.Lat - $a.Lat) * $r / 2); $y = [Math]::Sin(($b.Lon - $a.Lon) * $r / 2)
    12742 * [Math]::Asin([Math]::Sqrt([Math]::Min(1.0, $x * $x + [Math]::Cos($a.Lat * $r) * [Math]::Cos($b.Lat * $r) * $y * $y)))
}
function Get-Hour($Row) { $Row.T.ToString('yyyyMMddHH') }
function Get-Burst($Rows, [int]$Size, [timespan]$Window) {
    # Every place where the last <Size> rows fit into the time window
    for ($i = $Size - 1; $i -lt $Rows.Count; $i++) { if ($Rows[$i].T - $Rows[$i - $Size + 1].T -le $Window) { [pscustomobject]@{ From = $Rows[$i - $Size + 1].T; To = $Rows[$i].T; Row = $Rows[$i] } } }
}
function Get-NewKeys($c) {
    $ids = { param($text) @([regex]::Matches("$text", 'KeyIdentifier=([0-9a-fA-F-]{36})') | ForEach-Object { $_.Groups[1].Value }) }
    $before = & $ids $c.Old['KeyDescription']; @((& $ids $c.New['KeyDescription']) | Where-Object { $_ -notin $before })
}

function Invoke-EntraRules($Model) {
    $m = $Model; $users = $m.SignIns; $done = @($m.Changes | Where-Object Ok); $day = [timespan]::FromDays(1); $hour = [timespan]::FromHours(1)
    # User sign-ins including background, only the codes that the password rules need
    $attempts = @(@($users) + @($m.Background) | Sort-Object T)
    $wrong = @($attempts | Where-Object { $_.Code -in '50126', '50053' }); $good = @($attempts | Where-Object Code -eq '0')
    $success = @($users | Where-Object Code -eq '0')
    $goodBy = @{}; foreach ($g in Group-Rows $good { $_.Account }) { $goodBy[$g.Key] = $g.Rows }
    $reset = @($done | Where-Object { $_.Op -eq 'Reset password (by admin)' -or ($_.Op -eq 'Reset user password' -and $_.ByUser) })
    $registered = @($done | Where-Object { $_.Op -in 'User registered security info', 'User registered all required security info' -or $_.Op -match '^Add (Passkey|Windows Hello)' })
    $newKeys = @($done | Where-Object { $_.Op -match 'Certificates and secrets management' -or $_.Op -eq 'Add service principal credentials' } | ForEach-Object { if (Get-NewKeys $_) { $_ } })
    $kind = { param($c) if ($c.New['KeyDescription'] -match 'X509') { 'Certificate' } else { 'Secret' } }
    $knownCountries = @{}; foreach ($g in Group-Rows ($m.SignInsBefore | Where-Object { $_.Code -eq '0' -and $_.Country }) { $_.Account }) { $knownCountries[$g.Key] = Select-Distinct $g.Rows.Country }
    $appGood = @($m.Apps | Where-Object { $_.Code -eq '0' -and $_.IP -and $_.Kind -eq 'App' }); $appBefore = @($m.AppsBefore | Where-Object { $_.Code -eq '0' -and $_.IP -and $_.Kind -eq 'App' })
    $method = { param($c) if ($c.Reason) { $c.Reason } else { $c.Op } }
    $byPerson = { param($rows, $what) foreach ($g in Group-Rows $rows { "$($_.By)|$($_.Op)|$($_.Target)" }) { $x = $g.Rows[-1]; New-Finding $g.Rows $x.By ($what ? $what : $x.Op) $x.Target } }

    $code = [ordered]@{
        'THR-11' = {
            foreach ($ip in Group-Rows ($attempts | Where-Object { $_.Code -in '50126', '50053', '50034' -and $_.IP }) { $_.IP }) {
                $hot = @(Group-Rows $ip.Rows { Get-Hour $_ } | Where-Object { (Select-Distinct $_.Rows.Account).Count -ge 10 }); if (-not $hot) { continue }
                $most = ($hot | ForEach-Object { (Select-Distinct $_.Rows.Account).Count } | Measure-Object -Maximum).Maximum; $rows = @($hot | ForEach-Object { $_.Rows })
                $in = @(Select-Distinct ($good | Where-Object { $_.IP -eq $ip.Key -and $_.T -gt $rows[0].T }).Account 20)
                New-Finding $rows $in[0] "Up to $most accounts tried in one hour" ($in ? "Signed in from this address afterwards: $($in -join ', ')" : 'No successful sign-in from this address afterwards')
            } }
        'THR-12' = { foreach ($g in Group-Rows $wrong { $_.Account }) { if (Get-Burst $g.Rows 20 $hour) { New-Finding $g.Rows $g.Key "$($g.Rows.Count) wrong passwords" "From $((Select-Distinct $g.Rows.IP).Count) IP addresses, apps: $((Select-Distinct $g.Rows.App 10) -join ', ')" } } }
        'THR-13' = {
            foreach ($g in Group-Rows $wrong { $_.Account }) {
                foreach ($burst in Get-Burst $g.Rows 5 $hour) {
                    $in = $goodBy[$g.Key] | Where-Object { $_.T -ge $burst.To -and $_.T -le $burst.To + $hour } | Select-Object -First 1
                    if ($in) { $n = @($g.Rows | Where-Object { $_.T -ge $burst.From -and $_.T -le $in.T }).Count
                        New-Finding (@($burst.Row) + $in) $g.Key "Signed in after $n wrong passwords" "Signed in to $($in.App)$($in.IP -eq $burst.Row.IP ? ', same IP address as the failures' : ", the failures came from $($burst.Row.IP)")" $in $n $burst.From; break }
                }
            } }
        'THR-14' = {
            foreach ($ip in Group-Rows ($attempts | Where-Object { $_.Code -eq '50034' -and $_.IP }) { $_.IP }) {
                $hot = @(Group-Rows $ip.Rows { Get-Hour $_ } | Where-Object { (Select-Distinct $_.Rows.Account).Count -ge 10 }); if (-not $hot) { continue }
                $most = ($hot | ForEach-Object { (Select-Distinct $_.Rows.Account).Count } | Measure-Object -Maximum).Maximum; $rows = @($hot | ForEach-Object { $_.Rows })
                New-Finding $rows '' "Up to $most unknown user names in one hour" "For example $((Select-Distinct $rows.Account 3) -join ', ')"
            } }
        'THR-15' = { foreach ($g in Group-Rows ($attempts | Where-Object Code -eq '50053') { $_.Account }) { New-Finding $g.Rows $g.Key "Refused $($g.Rows.Count)x" "From $((Select-Distinct $g.Rows.IP).Count) IP addresses, last app $($g.Rows[-1].App)" } }
        'THR-16' = { foreach ($g in Group-Rows ($attempts | Where-Object Code -eq '50057') { $_.Account }) { New-Finding $g.Rows $g.Key "Tried $($g.Rows.Count)x" "Last app $($g.Rows[-1].App)" } }
        'THR-21' = {
            foreach ($g in Group-Rows ($users | Where-Object Code -eq '500121') { $_.Account }) {
                $bursts = @(Get-Burst $g.Rows 5 ([timespan]::FromMinutes(10))); if (-not $bursts) { continue }
                $rows = @($g.Rows | Where-Object { $_.T -ge $bursts[0].From -and $_.T -le $bursts[-1].To }); $in = $success | Where-Object { $_.Account -eq $g.Key -and $_.T -ge $bursts[0].From -and $_.T -le $bursts[-1].To + $hour } | Select-Object -First 1
                New-Finding $rows $g.Key "$($rows.Count) failed MFA prompts$($in ? ', then signed in' : '')" ($in ? "Signed in at $($in.T.ToString('yyyy-MM-dd HH:mm')) UTC from $($in.IP)" : "No successful sign-in within the next hour, app $($rows[-1].App)")
            } }
        'THR-22' = { foreach ($g in Group-Rows ($done | Where-Object { $_.Op -match 'Suspicious activity reported|Fraud reported' }) { $_.Target -like '*@*' ? $_.Target : $_.By }) { New-Finding $g.Rows $g.Key $g.Rows[-1].Op '' } }
        'THR-23' = {
            foreach ($g in Group-Rows $registered { $_.TargetUpn }) {
                $pairs = @(foreach ($a in $g.Rows) { foreach ($r in $reset) { if ($r.TargetUpn -eq $g.Key -and $a.T -ge $r.T -and $a.T -le $r.T + $day) { [pscustomobject]@{ A = $a; R = $r } } } }); if (-not $pairs) { continue }
                $x = $pairs[-1]; New-Finding (Select-Distinct $pairs.A) $g.Key "MFA added $(($x.A.T - $x.R.T).ToString('hh\:mm')) h after a reset by $($x.R.By)" (& $method $x.A) $x.A (Select-Distinct ($pairs.A | ForEach-Object { & $method $_ })).Count $pairs[0].R.T $x.R.By
            } }
        'THR-24' = {
            foreach ($g in Group-Rows ($users | Where-Object { $_.Code -in $script:PasswordOk -and $_.Country -and $knownCountries[$_.Account] -and $_.Country -notin $knownCountries[$_.Account] }) { $_.Account }) {
                $pairs = @(foreach ($a in $registered) { if ($a.TargetUpn -eq $g.Key) { foreach ($s in $g.Rows) { if ($a.T -ge $s.T -and $a.T -le $s.T + $day) { [pscustomobject]@{ A = $a; S = $s } } } } }); if (-not $pairs) { continue }
                $x = $pairs[-1]; New-Finding $pairs[0].S $g.Key "MFA added after a sign-in from $($x.S.Country)" "$(& $method $x.A). Countries before: $($knownCountries[$g.Key] -join ', ')" ([pscustomobject]@{ T = $x.A.T; IP = $x.S.IP; Country = $x.S.Country }) (Select-Distinct ($pairs.A | ForEach-Object { & $method $_ })).Count
            } }
        'THR-25' = { foreach ($g in Group-Rows ($done | Where-Object { "$($_.Op) $($_.Reason)" -match 'temporary access pass' }) { "$($_.Target)|$($_.By)" }) { $x = $g.Rows[-1]; New-Finding $g.Rows $x.Target "By $($x.By)" (& $method $x) } }
        'THR-26' = { foreach ($g in Group-Rows ($done | Where-Object Op -eq 'Disable Strong Authentication') { "$($_.Target)|$($_.By)" }) { $x = $g.Rows[-1]; New-Finding $g.Rows $x.Target "By $($x.By)" 'Per-user MFA' } }
        'THR-27' = {
            foreach ($g in Group-Rows $reset { $_.By }) {
                $hot = @(Group-Rows $g.Rows { Get-Hour $_ } | Where-Object { (Select-Distinct $_.Rows.Target).Count -ge 10 }); if (-not $hot) { continue }
                $most = ($hot | ForEach-Object { (Select-Distinct $_.Rows.Target).Count } | Measure-Object -Maximum).Maximum; $rows = @($hot | ForEach-Object { $_.Rows })
                New-Finding $rows $g.Key "Up to $most accounts reset in one hour" "For example $((Select-Distinct $rows.Target 3) -join ', ')"
            } }
        'THR-28' = {
            foreach ($g in Group-Rows ($done | Where-Object { $_.Op -in 'Reset password (by admin)', 'Reset password (self-service)', 'Reset user password' }) { $_.TargetUpn }) {
                $rows = [Collections.Generic.List[object]]::new(); $last = $null; foreach ($r in $g.Rows) { if (-not $last -or ($r.T - $last).TotalMinutes -gt 2) { $rows.Add($r) }; $last = $r.T }
                if (Get-Burst $rows 3 ([timespan]::FromDays(7))) { New-Finding $rows $g.Key "$($rows.Count) resets" '' }
            } }
        'THR-31' = {
            foreach ($g in Group-Rows ($users | Where-Object { $_.Code -in $script:PasswordOk -and $null -ne $_.Lat -and $null -ne $_.Lon }) { $_.Account }) {
                $hits = @(for ($i = 1; $i -lt $g.Rows.Count; $i++) { $a = $g.Rows[$i - 1]; $b = $g.Rows[$i]; if ($a.IP -eq $b.IP) { continue }; $km = Get-Km $a $b; $h = ($b.T - $a.T).TotalHours; if ($km -gt 500 -and $km / [Math]::Max($h, 1 / 60) -gt 900) { [pscustomobject]@{ A = $a; B = $b; Km = $km; H = $h } } }); if (-not $hits) { continue }
                $x = $hits[-1]; New-Finding $hits.B $g.Key "$($x.A.City), $($x.A.Country) -> $($x.B.City), $($x.B.Country)" "$([int]$x.Km) km in $([Math]::Floor($x.H * 60)) minutes, changed $($hits.Count)x"
            } }
        'THR-32' = { foreach ($g in Group-Rows ($success | Where-Object { $_.Country -and $knownCountries[$_.Account] -and $_.Country -notin $knownCountries[$_.Account] }) { "$($_.Account)|$($_.Country)" }) { $x = $g.Rows[-1]; New-Finding $g.Rows $x.Account "New country $($x.Country)" "Countries before: $($knownCountries[$x.Account] -join ', '). Last app $($x.App)" } }
        'THR-33' = { foreach ($g in Group-Rows ($success | Where-Object { $_.Country -and $_.Country -notin $m.Expected }) { "$($_.Account)|$($_.Country)" }) { $x = $g.Rows[-1]; New-Finding $g.Rows $x.Account "Signed in from $($x.Country)" "Last app $($x.App)" } }
        'THR-34' = { foreach ($g in Group-Rows ($good | Where-Object { $_.Client -and $_.Client -notin 'Browser', 'Mobile Apps and Desktop clients', 'Unknown' }) { $_.Account }) { New-Finding $g.Rows $g.Key ((Select-Distinct $g.Rows.Client 10) -join ', ') "Apps: $((Select-Distinct $g.Rows.App 10) -join ', ')" } }
        'THR-35' = { foreach ($g in Group-Rows ($good | Where-Object Protocol -eq 'deviceCode') { $_.Account }) { New-Finding $g.Rows $g.Key 'Device code used' "Apps: $((Select-Distinct $g.Rows.App 10) -join ', ')" } }
        'THR-36' = { foreach ($g in Group-Rows ($good | Where-Object Protocol -eq 'ropc') { $_.Account }) { New-Finding $g.Rows $g.Key 'Password sent by the app (ROPC)' "Apps: $((Select-Distinct $g.Rows.App 10) -join ', ')" } }
        'THR-37' = {
            foreach ($g in Group-Rows ($success | Where-Object IP) { $_.Account }) {
                $hot = @(Group-Rows $g.Rows { Get-Hour $_ } | Where-Object { (Select-Distinct $_.Rows.IP).Count -ge 5 }); if (-not $hot) { continue }
                $most = ($hot | ForEach-Object { (Select-Distinct $_.Rows.IP).Count } | Measure-Object -Maximum).Maximum; $rows = @($hot | ForEach-Object { $_.Rows })
                New-Finding $rows $g.Key "Up to $most IP addresses in one hour" "Countries: $((Select-Distinct $rows.Country 10) -join ', ')"
            } }
        'THR-38' = {
            foreach ($g in Group-Rows ($users | Where-Object { $_.Code -in $script:PasswordOk -and $_.Country }) { $_.Account }) {
                $hits = @(for ($i = 1; $i -lt $g.Rows.Count; $i++) { $a = $g.Rows[$i - 1]; $b = $g.Rows[$i]; if ($a.Country -ne $b.Country -and $b.T - $a.T -lt $hour) { [pscustomobject]@{ A = $a; B = $b } } }); if (-not $hits) { continue }
                $x = $hits[-1]; New-Finding $hits.B $g.Key "$($x.A.Country) -> $($x.B.Country)" "Changed $($hits.Count)x, previous address $($x.A.IP)"
            } }
        'THR-41' = { foreach ($g in Group-Rows ($done | Where-Object { $_.Op -match '^Add.*(member to role|eligible member)' -and $_.Op -notmatch 'requested|denied|canceled|expired|PIM activation' -and $_.Role -in $script:PowerfulRoles }) { "$($_.Receiver)|$($_.Role)" }) { $x = $g.Rows[-1]; New-Finding $g.Rows $x.Receiver $x.Role "Assigned by $($x.By), $($x.Op -match 'eligible' ? 'eligible in PIM' : 'active role')" } }
        'THR-42' = { foreach ($g in Group-Rows ($done | Where-Object { $_.Op -match 'outside of PIM' }) { "$($_.Receiver)|$($_.Role)" }) { $x = $g.Rows[-1]; New-Finding $g.Rows $x.Receiver ($x.Role ? $x.Role : 'Permanent role') "Assigned by $($x.By)" } }
        'THR-43' = {
            $off = foreach ($c in $done | Where-Object { $_.Op -in 'Update conditional access policy', 'Delete conditional access policy', 'Update security defaults' }) {
                $read = { param($bag) $json = $bag.Values | Where-Object { "$_" -like '{*' } | Select-Object -First 1; if ($json) { try { $json | ConvertFrom-Json } catch { $null } } }
                $a = & $read $c.Old; $b = & $read $c.New
                $what = if ($c.Op -eq 'Update security defaults') { if ("$($a.isEnabled)" -eq 'true' -and "$($b.isEnabled)" -eq 'false') { 'Security defaults turned off' } }
                elseif ($a.state -ne 'enabled') { } elseif ($c.Op -like 'Delete*') { 'Enabled policy deleted' } elseif ($b.state -eq 'disabled') { 'Policy turned off' } elseif ($b.state -and $b.state -ne 'enabled') { 'Policy set to report-only' }
                if ($what) { [pscustomobject]@{ What = $what; C = $c } }
            }
            foreach ($g in Group-Rows $off { "$($_.C.By)|$($_.What)|$($_.C.Target)" }) { New-Finding $g.Rows.C $g.Rows[-1].C.By $g.Rows[-1].What $g.Rows[-1].C.Target } }
        'THR-44' = { & $byPerson ($done | Where-Object { $_.Op -in 'Add unverified domain', 'Verify domain', 'Remove verified domain', 'Set domain authentication', 'Set federation settings on domain', 'Add verified domain', 'Promote domain', 'Force delete domain' }) }
        'THR-45' = { & $byPerson ($done | Where-Object { $_.Op -match 'cross-tenant' }) }
        'THR-46' = {
            foreach ($g in Group-Rows ($done | Where-Object { $_.Op -in 'Delete user', 'Hard Delete user', 'Delete group', 'Delete application', 'Remove service principal', 'Delete device' }) { $_.By }) {
                $hot = @(Group-Rows $g.Rows { Get-Hour $_ } | Where-Object { (Select-Distinct $_.Rows.TargetId).Count -ge 10 }); if (-not $hot) { continue }
                $n = ($hot | ForEach-Object { (Select-Distinct $_.Rows.TargetId).Count } | Measure-Object -Sum).Sum; $rows = @($hot | ForEach-Object { $_.Rows })
                New-Finding $rows $g.Key "$n objects deleted" ((Select-Distinct $rows.Op 10) -join ', ') $null $n
            } }
        'THR-47' = {
            $made = @($done | Where-Object Op -eq 'Add user')
            foreach ($d in $done | Where-Object Op -eq 'Delete user') { $c = $made | Where-Object { $_.TargetId -and $_.TargetId -eq $d.TargetId -and $d.T -ge $_.T -and $d.T -le $_.T + $day } | Select-Object -Last 1
                if ($c) { New-Finding @($c, $d) $c.TargetUpn "Existed for $([Math]::Floor(($d.T - $c.T).TotalMinutes)) minutes" "Created by $($c.By), deleted by $($d.By)" $null 1 } } }
        'THR-48' = {
            $used = @(foreach ($s in $users) { if ($s.Account -in $m.Emergency) { [pscustomobject]@{ T = $s.T; Who = $s.Account; Did = $s.Code -eq '0' ? 'Signed in' : 'Sign-in attempt'; What = $s.App; IP = $s.IP; Country = $s.Country; Id = $s.Id } } }
                foreach ($c in $m.Changes) { $t = $c.TargetUpn -in $m.Emergency; if ($t -or $c.By -in $m.Emergency) { [pscustomobject]@{ T = $c.T; Who = $t ? $c.TargetUpn : $c.By; Did = $t ? 'Account changed' : 'Made a change'; What = $c.Op; IP = $c.IP; Country = ''; Id = $c.Id } } })
            foreach ($g in Group-Rows $used { "$($_.Who)|$($_.Did)" }) { New-Finding $g.Rows $g.Rows[0].Who $g.Rows[0].Did ((Select-Distinct $g.Rows.What 10) -join ', ') } }
        'THR-49' = {
            $given = @($done | Where-Object { $_.Op -match '^Add.*member to role' -and $_.Op -notmatch 'requested|denied|canceled|expired' })
            $did = @(foreach ($c in $done | Where-Object { $_.ByUser -and ($_.Op -match 'conditional access policy|security defaults|named location' -or $_.Op -eq 'Add user') }) { $r = $given | Where-Object { $c.By -in $_.Upns -and $c.T -ge $_.T -and $c.T -le $_.T + $day } | Select-Object -First 1; if ($r) { [pscustomobject]@{ C = $c; R = $r } } })
            foreach ($g in Group-Rows $did { $_.C.By }) { New-Finding $g.Rows.C $g.Key "$($g.Rows.Count) sensitive changes after a new role" "$((Select-Distinct $g.Rows.C.Op 10) -join ', '). Role assigned by $($g.Rows[-1].R.By)" $null 0 $g.Rows[0].R.T } }
        'THR-51' = {
            $powerful = foreach ($c in $done | Where-Object { $_.Op -in 'Consent to application', 'Add app role assignment to service principal', 'Add delegated permission grant' }) { $p = Test-Permission $c.Permission; if ($p) { [pscustomobject]@{ C = $c; P = $p; App = $c.New['ServicePrincipal.DisplayName'] ? $c.New['ServicePrincipal.DisplayName'] : $c.Target } } }
            foreach ($g in Group-Rows $powerful { "$($_.App)|$($_.C.By)" }) { New-Finding $g.Rows.C $g.Rows[0].App ((Select-Distinct $g.Rows.P) -join ', ') "Granted by $($g.Rows[0].C.By)" } }
        'THR-52' = { foreach ($g in Group-Rows $newKeys { "$($_.TargetName)|$($_.By)" }) { New-Finding $g.Rows $g.Rows[0].TargetName "$((Select-Distinct ($g.Rows | ForEach-Object { & $kind $_ })) -join ' and ') added" "By $($g.Rows[0].By)" } }
        'THR-53' = {
            $all = @($appBefore + $appGood)
            $hits = @(foreach ($c in $newKeys) { $own = @($all | Where-Object Account -eq $c.TargetName); $known = Select-Distinct ($own | Where-Object T -lt $c.T).IP; if (-not $known) { continue }
                foreach ($s in $own) { if ($s.T -ge $c.T -and $s.T -le $c.T.AddDays(7) -and $s.IP -notin $known) { [pscustomobject]@{ C = $c; S = $s } } } })
            foreach ($g in Group-Rows $hits { $_.C.TargetName }) { $x = $g.Rows[-1]; New-Finding (Select-Distinct $g.Rows.S) $g.Key "$(& $kind $x.C) added, then a sign-in from a new address" "Added by $($x.C.By)" $x.S 0 $g.Rows[0].C.T $x.C.By } }
        'THR-54' = { foreach ($g in Group-Rows ($done | Where-Object { $_.Op -in 'Add owner to application', 'Add owner to service principal' }) { $n = $_.New['Application.DisplayName'] ? $_.New['Application.DisplayName'] : $_.New['ServicePrincipal.DisplayName'] ? $_.New['ServicePrincipal.DisplayName'] : $_.Second; "$n|$($_.Target)|$($_.By)" }) { $x = $g.Rows[-1]; New-Finding $g.Rows $g.Key.Split('|')[0] "New owner $($x.Target)" "Added by $($x.By)" } }
        'THR-55' = {
            $bad = foreach ($c in $done | Where-Object { $_.Op -in 'Update application', 'Add application', 'Update service principal' -and $_.New['AppAddress'] }) {
                $list = { param($text) @([regex]::Matches("$text", '"Address"\s*:\s*"([^"]+)"') | ForEach-Object { $_.Groups[1].Value }) }; $before = & $list $c.Old['AppAddress']
                $new = @((& $list $c.New['AppAddress']) | Where-Object { $_ -notin $before -and (($_ -like 'http://*' -and $_ -notmatch '^http://(localhost|127\.0\.0\.1|\[::1\])') -or $_.Contains('*')) }); if ($new) { [pscustomobject]@{ C = $c; A = $new } } }
            foreach ($g in Group-Rows $bad { "$($_.C.Target)|$($_.C.By)" }) { New-Finding $g.Rows.C $g.Rows[0].C.Target ((Select-Distinct $g.Rows.A 10) -join ', ') "Added by $($g.Rows[0].C.By)" } }
        'THR-56' = { foreach ($g in Group-Rows ($done | Where-Object { $_.Op -eq 'Consent to application' -and $_.New['ConsentContext.IsAdminConsent'] -eq 'True' }) { "$($_.Service)|$($_.By)" }) { $x = $g.Rows[-1]; $text = ((Select-Distinct ($g.Rows | ForEach-Object { ($_.Permission -replace '\[\] => \[\]; ?', '').Trim() }) 5) -join ' '); New-Finding $g.Rows $x.Service "Consent by $($x.By)" ($text ? $text.Substring(0, [Math]::Min(300, $text.Length)) : 'The record lists no new permissions') } }
        'THR-57' = {
            $known = @{}; foreach ($g in Group-Rows $appBefore { $_.Account }) { $known[$g.Key] = Select-Distinct $g.Rows.IP }
            foreach ($g in Group-Rows ($appGood | Where-Object { $known[$_.Account] -and $_.IP -notin $known[$_.Account] }) { "$($_.Account)|$($_.IP)" }) { $x = $g.Rows[-1]; New-Finding $g.Rows $x.Account "New address $($x.IP)" "Used $($known[$x.Account].Count) addresses before. Services: $((Select-Distinct $g.Rows.Resource 10) -join ', ')" } }
        'THR-58' = { foreach ($g in Group-Rows ($m.Apps | Where-Object { $_.Code -in '7000215', '7000222', '700027' }) { $_.Account }) { if ($g.Rows.Count -ge 3) { $x = $g.Rows[-1]; New-Finding $g.Rows $g.Key ($x.Code -eq '7000222' ? 'Secret expired' : $x.Code -eq '7000215' ? 'Wrong secret' : 'Wrong or expired certificate') "Failed $($g.Rows.Count)x, last error $($x.Code)" } } }
        'THR-61' = { foreach ($g in Group-Rows ($m.Events | Where-Object { $_.Source -eq 'Risk' -and $_.Status -eq 'Check' }) { $_.Account }) { New-Finding $g.Rows $g.Key ((Select-Distinct $g.Rows.Event) -replace '^Risk: ' -join ', ') ((Select-Distinct $g.Rows.Detail) -join ', ') } }
    }

    $texts = (Get-Content (Join-Path $PSScriptRoot 'texts.json') -Raw -Encoding utf8 | ConvertFrom-Json).rules
    # What each rule reads
    $reads = { param($id) $n = [int]$id.Substring(4); if ($n -lt 20 -or $n -in 21 -or ($n -gt 30 -and $n -lt 40)) { 'signins' } elseif ($n -eq 24) { 'signins', 'audits' } elseif ($n -in 53) { 'appsignins', 'audits' } elseif ($n -in 57, 58) { 'appsignins' } elseif ($n -eq 61) { 'riskdetections' } elseif ($n -eq 48) { 'signins', 'audits' } else { 'audits' } }
    foreach ($text in $texts) {
        $found = @(); $note = ''
        $missing = @(foreach ($key in & $reads $text.id) { $s = $m.Sources[$key]; if ($s.status -in 'Not available', 'Skipped') { "$($s.title): $($s.reason)" } })
        $empty = @(foreach ($key in & $reads $text.id) { $s = $m.Sources[$key]; if ($s.status -eq 'Empty' -and $key -ne 'riskdetections') { $s.title } })
        $also = if ([int]$text.id.Substring(4) -in 11, 12, 13, 14, 15, 16, 34, 35, 36) { 'background' }   # useful, but the rule works without it
        $cut = @(foreach ($key in @(& $reads $text.id) + $also) { $s = $key ? $m.Sources[$key] : $null; if ($s.status -eq 'Cut short' -or ($key -and $key -eq $also -and $s.status -in 'Not available', 'Skipped')) { $s.title } })
        $status = if (-not $code.Contains($text.id)) { $note = 'This report does not read the log that the rule needs'; 'Not covered' }
        elseif ($missing) { $note = $missing -join '. '; 'Not available' }
        elseif ($text.id -eq 'THR-48' -and -not $m.Emergency) { $note = 'Run again with -EmergencyAccounts'; 'Not set up' }
        elseif ($text.id -eq 'THR-33' -and -not $m.Expected) { $note = 'Run again with -ExpectedCountries'; 'Not set up' }
        elseif (($text.id -in 'THR-24', 'THR-32' -and -not $m.HistoryUsers) -or ($text.id -eq 'THR-57' -and -not $m.HistoryApps)) { $note = 'Run again with -HistoryDays 14. The logs must go back at least 7 days before the period.'; 'Needs history' }
        elseif ($empty) { $note = "No records in: $($empty -join ', ')"; 'Log is empty' }
        else {
            try { $found = @(& $code[$text.id] | Where-Object { $_ } | Sort-Object Last -Descending); $found ? 'Found' : 'Nothing found' }
            catch { Write-Warning "$($text.id): $_"; $note = "The rule failed: $_"; 'Error' }
        }
        if ($cut -and $status -in 'Found', 'Nothing found') { $note = "Not read, or only in part: $($cut -join ', ')" ; if ($status -eq 'Nothing found') { $status = 'Incomplete' } }
        [pscustomobject]@{ Id = $text.id; Severity = $text.severity; Section = $text.section; Title = $text.title; Meaning = $text.meaning; Action = $text.action; Status = $status; Note = $note; Findings = $found }
    }
}
