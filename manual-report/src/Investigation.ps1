# The Investigation side of the report: one compact table of who used what, from where. The page builds every profile from it.

function New-EntraProfiles {
    param($Model, [int]$Max = 40000)
    $m = $Model; $from = $m.From
    $strings = [Collections.Generic.List[string]]::new(); $index = [Collections.Generic.Dictionary[string, int]]::new()
    $minute = { param($t) [long][Math]::Floor(($t - [datetime]::UnixEpoch).TotalMinutes) }
    $rows = [Collections.Generic.Dictionary[string, object]]::new(); $places = [Collections.Generic.Dictionary[string, object]]::new()
    $usual = [Collections.Generic.Dictionary[string, object]]::new()
    foreach ($set in $m.SignInsBefore, $m.SignIns, $m.Background, $m.AppsBefore, $m.Apps) { foreach ($r in $set) {
            if (-not $r) { continue }
            $kind = $r.Kind -eq 'User' ? 0 : $r.Kind -eq 'Background' ? 1 : 2
            $app = $kind -eq 2 ? $r.Resource : $r.App
            $device = if ($kind -eq 2) { $r.Kind -eq 'Identity' ? 'managed identity' : $r.Credential } else { (@($r.System, ($r.Browser -replace '(\d+)\.[\d.]+', '$1'), $(if ($r.Protocol -eq 'deviceCode') { 'device code' } elseif ($r.Protocol -eq 'ropc') { 'password sent by the app' } elseif ($r.Client -notin 'Browser', 'Mobile Apps and Desktop clients', '', 'Unknown') { "old protocol $($r.Client)" }), $(if ($r.Managed -or $r.Compliant) { 'managed' })) | Where-Object { $_ }) -join ', ' }
            # 0 signed in with MFA, 1 without MFA, 2 failed, 3 needs one more step
            $result = if ($r.Code -eq '0') { $kind -eq 0 -and $r.OneFactor ? 1 : 0 } elseif ($r.Status -eq 'Needs a step') { 3 } else { 2 }
            $key = "$kind`t$($r.Account)`t$app`t$($r.IP)`t$device`t$result"; $x = $null
            if (-not $rows.TryGetValue($key, [ref]$x)) { $x = [pscustomobject]@{ Kind = $kind; Account = $r.Account; App = $app; IP = $r.IP; Device = $device; Result = $result; Now = 0; Before = 0; First = $r.T; Last = $r.T }; $rows[$key] = $x }
            if ($r.T -ge $from) { $x.Now++ } else { $x.Before++ }
            if ($r.T -lt $x.First) { $x.First = $r.T }; if ($r.T -gt $x.Last) { $x.Last = $r.T }
            if ($r.IP) { $places[$r.IP] = @((Get-Flag $r.Country), $r.City, $r.Asn) }
            if ($kind -eq 0 -and $r.Code -eq '0') { $h = $null; if (-not $usual.TryGetValue($r.Account, [ref]$h)) { $h = @{}; $usual[$r.Account] = $h }; $slot = 24 * [int]$r.T.DayOfWeek + $r.T.Hour; $h[$slot] = 1 + $h[$slot] }
        } }
    $id = { param($t) $t = "$t"; $n = 0; if (-not $index.TryGetValue($t, [ref]$n)) { $n = $strings.Count; $strings.Add($t); $index[$t] = $n }; $n }
    # When there is too much, sign-ins of this period and the newest ones stay
    $keep = @($rows.Values); if ($keep.Count -gt $Max) { $keep = @($keep | Sort-Object { $_.Now -gt 0 ? 0 : 1 }, { -$_.Last.Ticks } | Select-Object -First $Max) }
    $uses = @(foreach ($x in $keep) { , @($x.Kind, (& $id $x.Account), (& $id $x.App), (& $id $x.IP), (& $id $x.Device), $x.Result, $x.Now, $x.Before, (& $minute $x.First), (& $minute $x.Last)) })
    $ips = [ordered]@{}; foreach ($x in $keep) { if ($x.IP) { $ips[$x.IP] = $places[$x.IP] } }
    $accounts = [Collections.Generic.HashSet[string]]::new(); foreach ($x in $keep) { $null = $accounts.Add($x.Account) }
    $hours = [ordered]@{}; foreach ($name in $usual.Keys) { if ($accounts.Contains($name)) { $hours[$name] = @(foreach ($slot in $usual[$name].Keys) { , @($slot, $usual[$name][$slot]) }) } }

    # Facts about people. In a large organization only of those who appear in the logs or in the lists.
    foreach ($e in $m.Events) { if ($e.Account) { $null = $accounts.Add($e.Account) }; if ($e.By) { $null = $accounts.Add($e.By) } }
    $mfa = @{}; foreach ($f in $m.mfa) { $mfa["$($f.id)"] = $f }
    $date = { param($t) if ($t) { (ConvertTo-Utc $t).ToString('yyyy-MM-ddTHH:mm:ssZ') } else { '' } }
    $people = [ordered]@{}
    foreach ($u in $m.users) {
        $name = "$($u.userPrincipalName)".ToLower(); if (-not $name -or ($m.users.Count -gt 3000 -and -not $accounts.Contains($name))) { continue }
        $f = $mfa["$($u.id)"]; $a = $u.signInActivity
        $people[$name] = [ordered]@{ name = "$($u.displayName)"; enabled = [bool]$u.accountEnabled; type = "$($u.userType)"; created = & $date $u.createdDateTime; password = & $date $u.lastPasswordChangeDateTime; last = & $date ($a.lastSuccessfulSignInDateTime ? $a.lastSuccessfulSignInDateTime : $a.lastSignInDateTime); mfa = $f ? [bool]$f.isMfaRegistered : $null; methods = @($f.methodsRegistered | Where-Object { $_ }) }
    }
    [ordered]@{ strings = $strings; uses = $uses; ips = $ips; hours = $hours; people = $people; left = $rows.Count - $keep.Count; emergency = @($m.Emergency) }
}
