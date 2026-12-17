# Writes report.html and one CSV file per use case

function Export-Table([string]$Path, [string[]]$Header, $Rows) {
    $lines = [Collections.Generic.List[string]]::new()
    foreach ($row in @(, $Header) + @($Rows)) {
        $cells = foreach ($value in $row) {
            $text = "$value"
            # A name that starts like a formula must not run when somebody opens the CSV in Excel
            if ($value -is [string] -and $text -match '^[=+\-@\t\r]') { $text = "'$text" }
            '"' + $text.Replace('"', '""') + '"'
        }
        $lines.Add($cells -join ',')
    }
    [IO.File]::WriteAllLines($Path, $lines, [Text.UTF8Encoding]::new($true))
}
function Export-EntraHtml {
    param([string]$Folder, $Report)
    $tables = Join-Path $Folder 'tables'; $null = New-Item -ItemType Directory -Path $tables -Force; Get-ChildItem $tables -Filter *.csv | Remove-Item
    foreach ($c in $Report.cases) { if ($c.total) { Export-Table (Join-Path $tables "$($c.id.TrimEnd('*'))-$(($c.title.ToLower() -replace '[^a-z0-9]+', '-').Trim('-')).csv") $c.columns.label $c.rows } }
    Export-Table (Join-Path $tables 'THR-02-findings.csv') ('Severity', 'Rule', 'Title', 'Account', 'Finding', 'Detail', 'IP address', 'Country', 'Count', 'First seen (UTC)', 'Last seen (UTC)', 'Record IDs') @($Report.findings | ForEach-Object { $f = $_; $r = $Report.rules | Where-Object { $_.id -eq $f.rule }; , @($r.severity, $f.rule, $r.title, $f.account, $f.finding, $f.detail, $f.ip, $f.country, $f.count, $f.first, $f.last, ($f.ids -join ' ')) })
    Export-Table (Join-Path $tables 'OPS-01-checks.csv') ('State', 'Area', 'Check', 'Now', 'What to do', 'Related CIS control', 'Who') @($Report.checks | ForEach-Object { , @($_.state, $_.area, $_.title, $_.text, $_.action, $_.cis, (($_.who -join ', ') + ($_.more ? ", and $($_.more) more" : ''))) })
    Export-Table (Join-Path $tables 'all-records.csv') ('Time (UTC)', 'Log', 'Status', 'Account', 'Event', 'Result', 'Country', 'IP address', 'Done by', 'Detail', 'Record ID') $Report.records
    $json = $Report | ConvertTo-Json -Depth 12 -Compress
    # Names from the logs must not end the script block. Every risky character becomes a JSON escape.
    $json = [regex]::Replace($json, '[<>&\u2028\u2029]', { param($found) '\u{0:x4}' -f [int][char]$found.Value })
    $page = (Get-Content (Join-Path $PSScriptRoot 'report.html') -Raw -Encoding utf8).Replace('__DATA__', $json)
    $path = Join-Path $Folder 'report.html'; [IO.File]::WriteAllText($path, $page, [Text.UTF8Encoding]::new($false)); $path
}
