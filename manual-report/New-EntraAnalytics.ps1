#Requires -Version 7.2

<#
.SYNOPSIS
Creates a local HTML report from Microsoft Entra ID logs. No Log Analytics needed.

.DESCRIPTION
You name the report, sign in, and the script reads the logs and settings through Microsoft Graph.
It only reads. Everything stays in the folder reports/<name>/<date> on this computer.

.EXAMPLE
./New-EntraAnalytics.ps1
Asks for a name and reports the last 24 hours.

.EXAMPLE
./New-EntraAnalytics.ps1 -Name Contoso -TenantId contoso.onmicrosoft.com -Hours 24 -HistoryDays 14
Also reads 14 earlier days, so that rules about new countries and new addresses can work.

.EXAMPLE
./New-EntraAnalytics.ps1 -FromFolder ./reports/Contoso/2026-01-15_093000
Builds the report again from saved data, without signing in.

.EXAMPLE
./New-EntraAnalytics.ps1 -Demo
Shows the report with made-up data.
#>
[CmdletBinding(DefaultParameterSetName = 'Online')]
param(
    # Name of the report folder, for example the name of the customer
    [Parameter(Position = 0)][string]$Name,
    # Tenant to sign in to. Use it when your account can open more than one.
    [Parameter(ParameterSetName = 'Online')][string]$TenantId,
    # Application ID of your own app registration with only the read permissions. See "Permissions" in README.md.
    [Parameter(ParameterSetName = 'Online')][ValidatePattern('^[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$')][string]$ClientId,
    # How many hours the report covers
    [Parameter(ParameterSetName = 'Online')][ValidateRange(1, 720)][int]$Hours = 24,
    # Earlier days to compare with. Rules about something new need at least 7.
    [Parameter(ParameterSetName = 'Online')][ValidateRange(0, 29)][int]$HistoryDays = 0,
    # Emergency accounts that nobody should use on a normal day
    [string[]]$EmergencyAccounts = @(),
    # Two-letter codes of countries where people normally sign in
    [string[]]$ExpectedCountries = @(),
    # Stop reading one log after this many records. The report says when this happened.
    [Parameter(ParameterSetName = 'Online')][ValidateRange(1000, 5000000)][int]$MaxRecords = 200000,
    # Leave out background sign-ins. They are the largest log.
    [Parameter(ParameterSetName = 'Online')][switch]$SkipBackground,
    # Leave out groups, managers, devices and licenses. The page Identities then shows less.
    [Parameter(ParameterSetName = 'Online')][switch]$SkipDirectory,
    # Sign in with a code on another device
    [Parameter(ParameterSetName = 'Online')][switch]$UseDeviceCode,
    # Use the Microsoft Graph connection that is already open in this session
    [Parameter(ParameterSetName = 'Online')][switch]$UseCurrentConnection,
    # Build the report again from a folder that this script created
    [Parameter(ParameterSetName = 'Folder', Mandatory)][string]$FromFolder,
    # Use made-up data
    [Parameter(ParameterSetName = 'Demo', Mandatory)][switch]$Demo,
    # Where reports are saved
    [string]$OutputRoot = (Join-Path $PSScriptRoot 'reports'),
    # Do not open the report at the end
    [switch]$NoOpen
)
Set-StrictMode -Off
$ErrorActionPreference = 'Stop'
[cultureinfo]::CurrentCulture = [cultureinfo]::InvariantCulture   # the same dates and numbers on every computer
foreach ($file in 'Collect', 'Model', 'Rules', 'Incidents', 'Operations', 'Investigation', 'Views', 'Html') { . (Join-Path $PSScriptRoot "src/$file.ps1") }

if ($PSCmdlet.ParameterSetName -eq 'Folder') {
    $folder = (Resolve-Path $FromFolder).Path
    if (-not (Test-Path (Join-Path $folder 'data/run.json'))) { throw "No saved data in $folder. Choose a folder that contains data/run.json." }
}
else {
    if ($Demo -and -not $Name) { $Name = 'Demo' }
    while (-not $Name) { $Name = (Read-Host 'Name of the report folder, for example Contoso').Trim() }
    $safe = ($Name -replace '[^\p{L}\p{Nd} ._-]', '-').Trim(' ', '.')
    if (-not $safe) { throw 'The name must contain at least one letter or number.' }
    $folder = Join-Path $OutputRoot $safe (Get-Date -Format 'yyyy-MM-dd_HHmmss')
    $null = New-Item -ItemType Directory -Path (Join-Path $folder 'data') -Force
    if (-not $IsWindows) { chmod 700 $folder }   # only the current user can open it

    if ($Demo) {
        . (Join-Path $PSScriptRoot 'src/Demo.ps1')
        New-DemoData -Folder $folder
    }
    else {
        $run = Connect-EntraAnalytics -TenantId $TenantId -ClientId $ClientId -UseDeviceCode:$UseDeviceCode -UseCurrentConnection:$UseCurrentConnection
        try { Export-EntraData -Folder $folder -Run $run -Name $Name -Hours $Hours -HistoryDays $HistoryDays -MaxRecords $MaxRecords -SkipBackground:$SkipBackground -SkipDirectory:$SkipDirectory }
        finally { if (-not $UseCurrentConnection) { $null = Disconnect-MgGraph -ErrorAction SilentlyContinue } }
    }
}

Write-Host 'Calculating...'
$model = Import-EntraData -Folder $folder -EmergencyAccounts $EmergencyAccounts -ExpectedCountries $ExpectedCountries
$rules = Invoke-EntraRules -Model $model
$report = New-EntraViews -Model $model -RuleResult $rules
$html = Export-EntraHtml -Folder $folder -Report $report

Write-Host ''
Write-Host "Report: $html" -ForegroundColor Green
Write-Host "Tables: $(Join-Path $folder 'tables')"
Write-Host 'The folder contains names, IP addresses and places of people. Delete it when you no longer need it.' -ForegroundColor Yellow
if ($model.Run.historyDays -lt 8) { Write-Host 'Trends and "new" need earlier days. Add -HistoryDays 14 next time.' }
if (-not $NoOpen) { Invoke-Item $html }
