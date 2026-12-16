<#
.SYNOPSIS
Collects data that Entra ID diagnostic settings do not provide and sends it to Log Analytics.

.DESCRIPTION
Sources:
  AppCredentials  App registration secrets and certificates (Microsoft Graph). Secret values are never readable or collected.
  Users           Last sign-in date, MFA registration, admin and license flags for each user (Microsoft Graph).
  MfaMethods      Type, registration date and last use of each MFA method. Phone numbers and email addresses are not stored (Microsoft Graph).
  M365Audit       Selected Exchange, SharePoint, OneDrive, Teams and alert events (Office 365 Management Activity API).
  MessageTrace    Email message trace without subjects (Microsoft Graph).

Runs in Azure Automation with a managed identity. Locally it uses your Azure CLI sign-in.

.EXAMPLE
./Collect-Logs.ps1 -Sources AppCredentials -DryRun
Prints the records without sending anything.
#>
param(
    [string] $Sources = 'AppCredentials',
    [int] $BackfillHours = 24,
    [switch] $DryRun
)

$ErrorActionPreference = 'Stop'
$inAzure = [bool] $env:IDENTITY_ENDPOINT
$graph = 'https://graph.microsoft.com'
$office = 'https://manage.office.com'

function Get-Token([string] $Resource) {
    if ($inAzure) {
        $uri = "$($env:IDENTITY_ENDPOINT)?resource=$([uri]::EscapeDataString($Resource))&api-version=2019-08-01"
        return (Invoke-RestMethod -Uri $uri -Headers @{ 'X-IDENTITY-HEADER' = $env:IDENTITY_HEADER }).access_token
    }
    $token = az account get-access-token --resource $Resource --query accessToken -o tsv
    if ($LASTEXITCODE -ne 0) { throw "Could not get a token for $Resource. Run 'az login' first." }
    return $token
}

function Invoke-Api([string] $Uri, [string] $Token, [string] $Method = 'Get', $Body) {
    $request = @{
        Uri = $Uri; Method = $Method; Headers = @{ Authorization = "Bearer $Token" }
        MaximumRetryCount = 5; RetryIntervalSec = 10; ResponseHeadersVariable = 'responseHeaders'
    }
    if ($null -ne $Body) { $request.Body = $Body; $request.ContentType = 'application/json; charset=utf-8' }
    $data = Invoke-RestMethod @request
    return [pscustomobject]@{ Data = $data; Headers = $responseHeaders }
}

function Get-GraphItems([string] $Uri, [string] $Token) {
    while ($Uri) {
        $page = (Invoke-Api $Uri $Token).Data
        $page.value
        $Uri = $page.'@odata.nextLink'
    }
}

function Send-Records([string] $Table, [object[]] $Records) {
    Write-Output "${Table}: $($Records.Count) records"
    if ($Records.Count -eq 0) { return }
    if ($DryRun) { $Records | ConvertTo-Json -Depth 8 | Write-Output; return }
    $endpoint = Get-AutomationVariable -Name 'DcrEndpoint'
    $rule = Get-AutomationVariable -Name 'DcrImmutableId'
    $token = Get-Token 'https://monitor.azure.com'
    $uri = "$endpoint/dataCollectionRules/$rule/streams/Custom-${Table}?api-version=2023-01-01"
    for ($i = 0; $i -lt $Records.Count; $i += 300) {    # the API accepts up to 1 MB per call
        $batch = @($Records[$i..([Math]::Min($i + 299, $Records.Count - 1))])
        Invoke-Api $uri $token 'Post' (ConvertTo-Json -InputObject $batch -Depth 8 -Compress) | Out-Null
    }
}

# Returns where the last successful run ended, so each run continues from there.
function Get-WindowStart([string] $Name, [datetime] $End) {
    $oldest = $End.AddHours(-$BackfillHours)
    if ($DryRun) { return $oldest }
    $saved = Get-AutomationVariable -Name $Name
    if (-not $saved) { return $oldest }
    $start = [datetime]::Parse($saved, [cultureinfo]::InvariantCulture, 'AdjustToUniversal, AssumeUniversal')
    $limit = $End.AddDays(-6.9)    # the Activity API keeps content for 7 days
    if ($start -lt $limit) { Write-Warning "$Name is older than 7 days. Some records are lost."; return $limit }
    return $start
}

function Save-WindowEnd([string] $Name, [datetime] $End) {
    if (-not $DryRun) { Set-AutomationVariable -Name $Name -Value $End.ToString('o') }
}

function Invoke-AppCredentials {
    $token = Get-Token $graph
    $now = [datetime]::UtcNow.ToString('o')    # the same time on every record marks one snapshot
    $apps = Get-GraphItems "$graph/v1.0/applications?`$select=appId,displayName,passwordCredentials,keyCredentials&`$top=100" $token
    $records = foreach ($app in $apps) {
        $credentials = @($app.passwordCredentials | Where-Object { $_ } | ForEach-Object { @{ Type = 'Secret'; Item = $_ } }) +
                       @($app.keyCredentials | Where-Object { $_ } | ForEach-Object { @{ Type = 'Certificate'; Item = $_ } })
        foreach ($credential in $credentials) {
            [ordered]@{
                TimeGenerated = $now; AppId = $app.appId; AppName = $app.displayName
                CredentialType = $credential.Type; CredentialName = $credential.Item.displayName; KeyId = $credential.Item.keyId
                StartDate = $credential.Item.startDateTime; EndDate = $credential.Item.endDateTime
            }
        }
    }
    Send-Records 'EntraAppCredentials_CL' @($records | Where-Object { $_ })
}

function Invoke-Users {
    $token = Get-Token $graph
    $now = [datetime]::UtcNow.ToString('o')
    $registration = @{}
    foreach ($item in (Get-GraphItems "$graph/v1.0/reports/authenticationMethods/userRegistrationDetails" $token)) { $registration[$item.id] = $item }
    $fields = 'id,userPrincipalName,displayName,userType,accountEnabled,createdDateTime,signInActivity,assignedLicenses'
    $records = foreach ($user in (Get-GraphItems "$graph/v1.0/users?`$select=$fields&`$top=500" $token)) {
        $details = $registration[$user.id]    # empty for disabled users
        [ordered]@{
            TimeGenerated = $now; UserId = $user.id; UserPrincipalName = $user.userPrincipalName; DisplayName = $user.displayName
            UserType = $user.userType; Enabled = $user.accountEnabled; Licensed = (@($user.assignedLicenses | Where-Object { $_ }).Count -gt 0); Created = $user.createdDateTime
            LastSuccessfulSignIn = $user.signInActivity.lastSuccessfulSignInDateTime; LastSignInAttempt = $user.signInActivity.lastSignInDateTime
            IsAdmin = $details.isAdmin; IsMfaRegistered = $details.isMfaRegistered; MfaMethods = ($details.methodsRegistered -join ', ')
        }
    }
    Send-Records 'EntraUsers_CL' @($records | Where-Object { $_ })
}

function Invoke-MfaMethods {
    $token = Get-Token $graph
    $now = [datetime]::UtcNow.ToString('o')
    $users = Get-GraphItems "$graph/v1.0/reports/authenticationMethods/userRegistrationDetails" $token | Where-Object { $_.methodsRegistered }
    $failedUsers = 0
    $records = foreach ($user in $users) {    # Graph has no bulk call, so this makes one request per user
        try { $methods = (Invoke-Api "$graph/v1.0/users/$($user.id)/authentication/methods" $token).Data.value }
        catch {
            if ($_.Exception.Response.StatusCode -ne 404) { throw }    # the report can still list a deleted user
            $failedUsers++
            continue
        }
        foreach ($item in $methods) {
            $type = $item.'@odata.type' -replace '^#?microsoft\.graph\.' -replace 'AuthenticationMethod$'
            if ($type -eq 'password') { continue }
            [ordered]@{
                TimeGenerated = $now; UserId = $user.id; UserPrincipalName = $user.userPrincipalName; Method = $type; MethodId = $item.id
                DeviceName = if ($type -in 'phone', 'email') { $null } else { $item.displayName }
                Created = $item.createdDateTime ?? $item.creationDateTime; LastUsed = $item.lastUsedDateTime
            }
        }
    }
    if ($failedUsers) { Write-Output "Skipped $failedUsers users that no longer exist." }
    Send-Records 'EntraMfaMethods_CL' @($records | Where-Object { $_ })
}

# Only these operations are stored. Add or remove names to change what is collected.
$auditOperations = [ordered]@{
    'Audit.SharePoint' = 'FileDownloaded', 'FileSyncDownloadedFull', 'FileDeleted', 'FileRecycled', 'AnonymousLinkCreated', 'AnonymousLinkUpdated', 'AnonymousLinkUsed',
        'SharingInvitationCreated', 'SharingInvitationAccepted', 'AddedToSecureLink', 'SharingPolicyChanged', 'SiteCollectionAdminAdded'
    'Audit.Exchange'   = 'New-InboxRule', 'Set-InboxRule', 'UpdateInboxRules', 'Set-Mailbox', 'Add-MailboxPermission', 'Remove-MailboxPermission', 'Add-RecipientPermission',
        'New-TransportRule', 'Set-TransportRule', 'Remove-TransportRule', 'Disable-TransportRule'
    'Audit.General'    = 'TeamCreated', 'TeamDeleted', 'MemberAdded', 'MemberRoleChanged', 'AppInstalled', 'AppPublishedToCatalog', 'TeamsTenantSettingChanged', 'AlertTriggered'
}
# Service-specific fields kept in the Details column.
$auditDetails = 'Parameters', 'OperationProperties', 'ModifiedProperties', 'TargetUserOrGroupName', 'TargetUserOrGroupType', 'TeamName', 'Members', 'AddOnName',
    'Name', 'Severity', 'Category', 'Status', 'Source', 'AlertId'

function Invoke-M365Audit {
    $token = Get-Token $office
    $payload = $token.Split('.')[1].Replace('-', '+').Replace('_', '/')
    $payload = $payload.PadRight([Math]::Ceiling($payload.Length / 4) * 4, '=')
    $tenant = ([Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($payload)) | ConvertFrom-Json).tid
    $feed = "$office/api/v1.0/$tenant/activity/feed/subscriptions"
    $active = @((Invoke-Api "$feed/list" $token).Data | Where-Object { $_.status -eq 'enabled' }).contentType
    $end = [datetime]::UtcNow

    foreach ($contentType in $auditOperations.Keys) {
        if ($contentType -notin $active) {
            if ($DryRun) { Write-Output "$contentType is not started. A normal run starts it."; continue }
            try {
                Invoke-Api "$feed/start?contentType=$contentType" $token 'Post' | Out-Null
                Write-Output "Started $contentType. The first data can take up to 12 hours."
            }
            catch { Write-Warning "Could not start $contentType. The next run tries again. $($_.Exception.Message)" }
            continue
        }
        $progress = 'Last' + $contentType.Replace('.', '')
        $start = Get-WindowStart $progress $end
        while ($start -lt $end) {    # one listing can cover at most 24 hours
            $stop = if ($start.AddHours(24) -lt $end) { $start.AddHours(24) } else { $end }
            $uri = "$feed/content?contentType=$contentType&startTime=$($start.ToString('yyyy-MM-ddTHH:mm:ss'))&endTime=$($stop.ToString('yyyy-MM-ddTHH:mm:ss'))"
            $records = [System.Collections.Generic.List[object]]::new()
            while ($uri) {
                $page = Invoke-Api $uri $token
                foreach ($blob in $page.Data) {
                    foreach ($entry in (Invoke-Api $blob.contentUri $token).Data) {
                        if ($entry.Operation -notin $auditOperations[$contentType]) { continue }
                        $time = ([datetime] $entry.CreationTime).ToString('yyyy-MM-ddTHH:mm:ss') + 'Z'
                        $details = [ordered]@{}
                        foreach ($name in $auditDetails) { if ($null -ne $entry.$name) { $details[$name] = $entry.$name } }
                        $records.Add([ordered]@{
                            TimeGenerated = $time; EventTime = $time; Workload = $entry.Workload; Operation = $entry.Operation; UserId = $entry.UserId
                            ClientIP = $entry.ClientIP; ObjectId = $entry.ObjectId; SiteUrl = $entry.SiteUrl; FileName = $entry.SourceFileName
                            UserAgent = $entry.UserAgent; ResultStatus = "$($entry.ResultStatus)"; Details = $details; RecordId = $entry.Id
                        })
                    }
                }
                $uri = [string] ($page.Headers.NextPageUri | Select-Object -First 1)
            }
            Write-Output "$contentType until $($stop.ToString('u'))"
            Send-Records 'M365Audit_CL' $records.ToArray()
            Save-WindowEnd $progress $stop
            $start = $stop
        }
    }
}

function Invoke-MessageTrace {
    $token = Get-Token $graph
    $end = [datetime]::UtcNow
    $start = Get-WindowStart 'LastMessageTrace' $end
    $filter = "receivedDateTime ge $($start.ToString('yyyy-MM-ddTHH:mm:ssZ')) and receivedDateTime le $($end.ToString('yyyy-MM-ddTHH:mm:ssZ'))"
    $items = Get-GraphItems "$graph/v1.0/admin/exchange/tracing/messageTraces?`$filter=$([uri]::EscapeDataString($filter))" $token
    $records = foreach ($item in $items) {
        [ordered]@{
            TimeGenerated = $item.receivedDateTime; EventTime = $item.receivedDateTime; Sender = $item.senderAddress; Recipient = $item.recipientAddress
            Status = $item.status; SizeBytes = $item.size; FromIP = $item.fromIP; ToIP = $item.toIP; MessageId = $item.messageId; TraceId = $item.id
        }
    }
    Send-Records 'MessageTrace_CL' @($records | Where-Object { $_ })
    Save-WindowEnd 'LastMessageTrace' $end
}

$failed = @()
foreach ($source in ($Sources -split ',').Trim()) {
    try {
        switch ($source) {
            'AppCredentials' { Invoke-AppCredentials }
            'Users' { Invoke-Users }
            'MfaMethods' { Invoke-MfaMethods }
            'M365Audit' { Invoke-M365Audit }
            'MessageTrace' { Invoke-MessageTrace }
            default { throw "Unknown source '$source'. Use AppCredentials, Users, MfaMethods, M365Audit or MessageTrace." }
        }
    }
    catch { $failed += "${source}: $($_.Exception.Message) $($_.ErrorDetails.Message)" }
}
if ($failed) { throw ($failed -join "`n") }
