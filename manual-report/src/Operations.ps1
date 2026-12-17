# The Operations side of the report: checks of the settings right now, and trends against earlier days

# Related items of "Configure Microsoft Entra for increased security" by Microsoft, https://learn.microsoft.com/entra/fundamentals/configure-security
$script:MicrosoftItems = @{
    'protected' = 'Enable Microsoft Entra ID security defaults for free tenants', 'zero-trust-protect-identities#enable-microsoft-entra-id-security-defaults-for-free-tenants'
    'user-mfa' = 'Users have strong authentication methods configured', 'zero-trust-protect-identities#users-have-strong-authentication-methods-configured'
    'risk' = 'All high-risk users are triaged', 'zero-trust-monitor-detect#all-high-risk-users-are-triaged'
    'old-protocols' = 'Block legacy authentication policy is configured', 'zero-trust-protect-identities#block-legacy-authentication-policy-is-configured'
    'ga-many' = 'High Global Administrator to privileged user ratio', 'zero-trust-protect-identities#high-global-administrator-to-privileged-user-ratio'
    'consent' = 'User consent settings are restricted', 'zero-trust-protect-identities#user-consent-settings-are-restricted'
    'consent-request' = 'Admin consent workflow is enabled', 'zero-trust-protect-identities#admin-consent-workflow-is-enabled'
    'register-apps' = 'Creating new applications and service principals is restricted to privileged users', 'zero-trust-protect-engineering-systems#creating-new-applications-and-service-principals-is-restricted-to-privileged-users'
    'weak-mfa' = 'SMS and Voice Call authentication methods are disabled', 'zero-trust-protect-identities#sms-and-voice-call-authentication-methods-are-disabled'
    'guests-invite' = 'Guests can''t invite other guests', 'zero-trust-protect-tenants#guests-cant-invite-other-guests'
    'guest-access' = 'Guests have restricted access to directory objects', 'zero-trust-protect-tenants#guests-have-restricted-access-to-directory-objects'
    'tenants' = 'Permissions to create new tenants are limited to the Tenant Creator role', 'zero-trust-protect-tenants#permissions-to-create-new-tenants-are-limited-to-the-tenant-creator-role'
    'admin-strong' = 'Privileged Microsoft Entra built-in roles are targeted with Conditional Access policies to enforce phishing-resistant methods', 'zero-trust-protect-identities#privileged-microsoft-entra-built-in-roles-are-targeted-with-conditional-access-policies-to-enforce-phishing-resistant-methods'
    'risk-policy' = 'Restrict high risk sign-ins', 'zero-trust-response-remediation#restrict-high-risk-sign-ins'
    'admin-cloud' = 'Privileged accounts are cloud native identities', 'zero-trust-protect-identities#privileged-accounts-are-cloud-native-identities'
    'register-mfa' = 'Secure the MFA registration (My Security Info) page', 'zero-trust-protect-identities#secure-the-mfa-registration-my-security-info-page'
    'own-passwords' = 'Add organizational terms to the banned password list', 'zero-trust-protect-identities#add-organizational-terms-to-the-banned-password-list'
}

function New-EntraChecks {
    # cis = the related control of the CIS Microsoft 365 Foundations Benchmark 6.0.1. rules = findings that the missing setting makes easier.
    # Every check ends as fix, fine or unknown. Unknown means that the setting could not be read, never that it is fine.
    param($Model, $Admins, $NoMfa, $Inactive, $Secrets, $Rights, [bool]$HasActivity)
    $m = $Model; $checks = [Collections.Generic.List[object]]::new()
    $Inactive = @($Inactive | Where-Object { $_ })   # an empty list arrives as one empty value
    $read = { param($keys) -not @($keys | Where-Object { -not $m.Sources[$_] -or $m.Sources[$_].status -notin 'OK', 'Empty' }).Count }
    $check = { param($id, $cis, $area, $rules, $level, $title, $keys, $bad, $text, $fine, $action, $go, $who = @())
        $known = & $read $keys; $who = @(Select-Distinct $who)
        $checks.Add([ordered]@{ id = $id; cis = $cis; ms = @($script:MicrosoftItems[$id] | Where-Object { $_ }); area = $area; rules = @($rules -split ' ' -ne ''); level = $level; title = $title.Split('|')[-not $known -or $bad ? 0 : 1]; state = -not $known ? 'unknown' : $bad ? 'fix' : 'fine'; text = -not $known ? (@($keys | Where-Object { $_ -ne 'nothing' -and -not $m.Sources[$_] }).Count ? 'This data was saved before the check existed. Make a new report to know it.' : 'The setting could not be read completely. See About the data.') : $bad ? $text : $fine; action = $action; go = $go; who = $known -and $bad ? @($who | Select-Object -First 5) : @(); more = [Math]::Max(0, $who.Count - 5); names = $known -and $bad ? @($who | Select-Object -First 3000) : @() }) }
    $count = { param($n, $one, $many) "$n $($n -eq 1 ? $one : $many)" }

    $defaults = [bool]$m.defaults[0].isEnabled; $on = @($m.policies | Where-Object state -eq 'enabled'); $test = @($m.policies | Where-Object state -eq 'enabledForReportingButNotEnforced')
    $adminNoMfa = @($Admins | Where-Object Check -eq 'No MFA'); $ga = @($Admins | Where-Object { $_.Role -eq 'Global Administrator' -and $_.Type -eq 'User' } | Select-Object -ExpandProperty Account -Unique)
    $everybody = @($on | Where-Object { $c = $_.conditions; $c.users.includeUsers -contains 'All' -and $c.applications.includeApplications -contains 'All' -and ($_.grantControls.builtInControls -contains 'mfa' -or $_.grantControls.authenticationStrength) -and
            -not ($_.grantControls.operator -eq 'OR' -and @($_.grantControls.builtInControls).Count -gt 1) -and -not $c.platforms -and -not $c.locations -and -not $c.userRiskLevels -and -not $c.signInRiskLevels -and -not ($c.clientAppTypes -and $c.clientAppTypes -notcontains 'all') })
    $oldBlocked = @($on | Where-Object { $c = $_.conditions; $c.users.includeUsers -contains 'All' -and $c.applications.includeApplications -contains 'All' -and $_.grantControls.builtInControls -contains 'block' -and $c.clientAppTypes -contains 'other' -and $c.clientAppTypes -contains 'exchangeActiveSync' })
    $members = @($NoMfa | Where-Object { $_.Type -ne 'guest' }); $soon = @($Secrets | Where-Object Check -eq 'Soon'); $expired = @($Secrets | Where-Object Check -eq 'Expired')
    $org = $m.authorization[0]; $user = $org.defaultUserRolePermissions; $consent = @($user.permissionGrantPoliciesAssigned) -join ' '
    $weak = @($m.methods[0].authenticationMethodConfigurations | Where-Object { $_.id -in 'Sms', 'Voice' -and $_.state -eq 'enabled' }).id
    # Apps that Microsoft owns are left out, they have many permissions by design
    $owner = @{}; foreach ($p in $m.principals) { $owner["$($p.displayName)"] = "$($p.appOwnerOrganizationId)" }
    $strong = @($Rights | Where-Object { $_.How -eq 'On its own' -and $owner["$($_.App)"] -ne 'f8cdef31-a31e-4b4a-93e4-5f571e91255a' -and (Test-Permission ($_.List -join ' ')) }).App

    & $check 'protected' '' 'Sign-in' 'THR-11 THR-12 THR-13' 1 'Sign-ins are not protected|Sign-ins are protected' ('policies', 'defaults') (-not $defaults -and -not $on.Count) 'Security defaults are off and no Conditional Access policy is on.' ($defaults ? 'Security defaults are on.' : "$(& $count $on.Count 'policy is' 'policies are') on.") 'Turn on security defaults, or a policy that requires MFA for everybody.' 'INV-42*'
    & $check 'admin-mfa' '5.2.3.4' 'Admins' 'THR-13 THR-24' 1 'Admins without MFA|Admins have MFA' ('roles', 'mfa', 'roledefinitions') $adminNoMfa.Count "$(& $count @(Select-Distinct $adminNoMfa.Account).Count 'admin has' 'admins have') no MFA method. Whoever knows the password can register one first." 'Every admin has an MFA method.' 'Register a passkey or another strong method for them today.' 'INV-41*' $adminNoMfa.Account
    & $check 'risk' '' 'Accounts' '' 1 'Accounts at risk|Nobody is at risk' 'riskyusers' $m.riskyusers.Count "Microsoft marks $(& $count $m.riskyusers.Count 'account' 'accounts') as possibly in the wrong hands." 'Microsoft marks no account as at risk.' 'Look at the account in Investigation, reset the password if you are not sure, then close the risk.' 'INV-13*' ($m.riskyusers.userPrincipalName | ForEach-Object { "$_".ToLower() })
    & $check 'mfa-all' '5.2.2.2' 'Sign-in' 'THR-11 THR-12 THR-13 THR-24 THR-31 THR-32 THR-33' 2 'No single policy requires MFA for everybody|One policy requires MFA for everybody' ('policies', 'defaults') (-not $defaults -and -not $everybody.Count) 'No single policy that is on requires MFA for all users and all apps. Several smaller policies can cover the same.' ($defaults ? 'Security defaults ask everybody for MFA.' : "On: $(($everybody.displayName | Select-Object -First 3) -join ', '). Check who is excluded.") 'Check with the tool What If in Conditional Access who can sign in without MFA.' 'INV-42*'
    & $check 'old-protocols' '5.2.2.3' 'Sign-in' 'THR-34' 2 'Old protocols are not blocked|Old protocols are blocked' ('policies', 'defaults') (-not $defaults -and -not $oldBlocked.Count) 'No policy that is on blocks old protocols for everybody. They cannot ask for MFA.' 'Old protocols are blocked.' 'Turn on a policy that blocks Exchange ActiveSync clients and other clients. See first who still uses them.' 'LOC-31'
    & $check 'user-mfa' '5.2.3.4' 'Accounts' 'THR-13 THR-24' 2 'Users without MFA|Users have MFA' 'mfa' $members.Count "$(& $count $members.Count 'enabled account has' 'enabled accounts have') no MFA method. Guests are not counted." 'Every enabled account has an MFA method.' 'Ask them to register, or disable accounts that nobody needs.' 'INV-11' $members.Account
    & $check 'ga-many' '1.1.3' 'Admins' 'THR-41 THR-42' 2 'Too many Global Administrators|Few Global Administrators' ('roles', 'roledefinitions') ($ga.Count -ge 5) "$($ga.Count) people have the role. Microsoft recommends fewer than five." "$(& $count $ga.Count 'person has' 'people have') the role." 'Give people smaller roles, and activate the large one in PIM only when needed.' 'INV-41*' $ga
    & $check 'secrets-soon' '' 'Apps' '' 2 'App secrets expire soon|App secrets do not expire soon' 'applications' $soon.Count "$(& $count $soon.Count 'secret or certificate expires' 'secrets or certificates expire') within 30 days. The app then stops working." 'Nothing expires within 30 days.' 'Ask the owner of the app to renew it.' 'INV-31' $soon.App
    & $check 'consent' '5.1.5.1' 'Apps' 'THR-51 THR-56' 2 'Users can give apps any access|Users cannot give apps any access' 'authorization' ($consent -match 'legacy') 'Any user can allow any app to read their data.' 'Users can allow only selected permissions, or none.' 'Allow user consent only for verified publishers and selected permissions.' 'INV-44*'
    & $check 'apps-power' '' 'Apps' 'THR-51 THR-53 THR-57' 3 'Apps with powerful permissions|Powerful apps are known' ('appgrants', 'principals', 'graphroles') $strong.Count "$(& $count @(Select-Distinct $strong).Count 'app works' 'apps work') without a user and can read or change a lot. Apps from Microsoft are not counted." 'No app outside Microsoft has powerful permissions on its own.' 'Confirm the owner and the reason for every one.' 'INV-32*' $strong
    & $check 'secrets-old' '' 'Apps' 'THR-58' 3 'Expired app secrets|No expired app secrets' 'applications' $expired.Count "$(& $count $expired.Count 'secret or certificate is' 'secrets or certificates are') already expired." 'No secret is expired.' 'Remove them, so that the list stays readable.' 'INV-31' $expired.App
    & $check 'unused' '' 'Accounts' 'THR-16' 3 'Unused accounts|No unused accounts' ($HasActivity ? 'users' : 'nothing') $Inactive.Count "$(& $count $Inactive.Count 'enabled account has' 'enabled accounts have') not signed in for 90 days." 'Every enabled account was used in the last 90 days.' 'Disable accounts that nobody needs. Ask first about emergency and service accounts.' 'INV-21' $Inactive.Account
    & $check 'report-only' '' 'Sign-in' '' 3 'Policies in report-only mode|Policies do not wait in report-only mode' 'policies' $test.Count "$(& $count $test.Count 'policy only reports' 'policies only report') and stops nobody." 'No policy is in report-only mode.' 'See what it would block, then turn it on or delete it.' 'CHG-33'
    & $check 'weak-mfa' '5.2.3.5' 'Sign-in' 'THR-24' 3 'Text messages or calls allowed for MFA|No text messages or calls for MFA' 'methods' $weak.Count "Allowed: $($weak -join ', '). They are easy to intercept." 'Text messages and calls are off.' 'Move people to passkeys or Microsoft Authenticator, then turn them off.' 'INV-44*'
    & $check 'register-apps' '5.1.2.2' 'Apps' 'THR-52 THR-54 THR-55' 3 'Users can register apps|Users cannot register apps' 'authorization' ([bool]$user.allowedToCreateApps) 'Any user can create an app registration.' 'Only admins can.' 'Turn it off and give the role Application Developer to those who need it.' 'INV-44*'
    & $check 'guests-invite' '5.1.6.3' 'Accounts' '' 3 'Guests can invite guests|Guests cannot invite guests' 'authorization' ($org.allowInvitesFrom -eq 'everyone') 'Everybody can invite guests, also the guests themselves.' 'Guests cannot invite anybody.' 'Allow it for members or for selected roles.' 'INV-44*'
    # Policies that cover admins: for everybody, or for admin roles, and for all apps
    $forAdmins = @($on | Where-Object { $c = $_.conditions; ($c.users.includeUsers -contains 'All' -or @($c.users.includeRoles | Where-Object { $_ }).Count) -and $c.applications.includeApplications -contains 'All' })
    $codeBlocked = @($on | Where-Object { $c = $_.conditions; $c.users.includeUsers -contains 'All' -and $c.applications.includeApplications -contains 'All' -and $_.grantControls.builtInControls -contains 'block' -and "$($c.authenticationFlows.transferMethods)" -match 'deviceCodeFlow' })
    $strongWays = 'fido2', 'windowsHelloForBusiness', 'x509CertificateMultiFactor'
    $adminStrong = @($forAdmins | Where-Object { $x = $_.grantControls.authenticationStrength; $x -and -not $_.conditions.signInRiskLevels -and -not $_.conditions.userRiskLevels -and ($x.id -eq '00000000-0000-0000-0000-000000000004' -or ($x.allowedCombinations -and -not @($x.allowedCombinations | Where-Object { $_ -notin $strongWays }).Count)) -and -not ($_.grantControls.operator -eq 'OR' -and @($_.grantControls.builtInControls).Count) })
    $adminSession = @($forAdmins | Where-Object { $_.sessionControls.signInFrequency.isEnabled -and $_.sessionControls.persistentBrowser.isEnabled -and $_.sessionControls.persistentBrowser.mode -eq 'never' })
    $risky = { param($name) @($on | Where-Object { $c = $_.conditions; $c.users.includeUsers -contains 'All' -and $c.applications.includeApplications -contains 'All' -and @($c.$name | Where-Object { $_ }).Count }).Count }
    $noRisk = @(if (-not (& $risky 'userRiskLevels')) { 'a risky user' }; if (-not (& $risky 'signInRiskLevels')) { 'a risky sign-in' })
    $registerSafe = @($on | Where-Object { $g = @($_.grantControls.builtInControls | Where-Object { $_ }); $_.conditions.users.includeUsers -contains 'All' -and $_.conditions.applications.includeUserActions -contains 'urn:user:registersecurityinfo' -and $g.Count -and -not @($g | Where-Object { $_ -notin 'compliantDevice', 'domainJoinedDevice' }).Count })
    $adminNames = @($Admins | Where-Object Type -eq 'User' | ForEach-Object { "$($_.Account)".ToLower() })
    $hasSync = [bool]@($m.users | Where-Object { $_.PSObject.Properties['onPremisesSyncEnabled'] }).Count
    $synced = @($m.users | Where-Object { $_.onPremisesSyncEnabled -and "$($_.userPrincipalName)".ToLower() -in $adminNames } | ForEach-Object { "$($_.userPrincipalName)".ToLower() })
    $banned = @{}; foreach ($x in @($m.groupsettings | Where-Object { $_.templateId -eq '5cf42378-d67d-4f36-ba46-e8b86229381d' })[0].values) { if ($x) { $banned["$($x.name)"] = "$($x.value)" } }
    $ownList = $banned['EnableBannedPasswordCheck'] -eq 'True' -and $banned['BannedPasswordList']
    $join = "$($m.deviceregistration[0].azureADJoin.allowedToJoin.'@odata.type')"; $localAdmin = "$($m.deviceregistration[0].azureADJoin.localAdmins.registeringUsers.'@odata.type')"
    $openJoin = @(if ($join -match 'allDeviceRegistrationMembership') { 'Every user can join a device.' }; if ($localAdmin -match 'allDeviceRegistrationMembership') { 'Whoever joins a device becomes its local admin.' })

    & $check 'device-code' '5.2.2.12' 'Sign-in' 'THR-35' 2 'Device code sign-in is not blocked|Device code sign-in is blocked' 'policies' (-not $codeBlocked.Count) 'No policy that is on blocks it for everybody. Attackers send the code in a message and get the session of the user.' 'A policy blocks it for everybody. Check who is excluded.' 'See in Devices, browsers and protocols who uses it, then block it in Conditional Access > Authentication flows.' 'INV-42*'
    & $check 'admin-strong' '5.2.2.5' 'Admins' 'THR-21 THR-22' 2 'Admins can use MFA that can be phished|Admins need phishing-resistant MFA' 'policies' (-not $adminStrong.Count) 'No policy that is on requires phishing-resistant MFA for admins.' "On: $(($adminStrong.displayName | Select-Object -First 3) -join ', '). Check that all admin roles are included." 'Register passkeys for all admins first, then require the strength Phishing-resistant MFA for admin roles.' 'INV-42*'
    & $check 'risk-policy' '5.2.2.6, 5.2.2.7' 'Sign-in' 'THR-13 THR-31 THR-61' 2 'Risk does not stop a sign-in|Policies react to risk' ('policies', 'riskyusers') ($noRisk.Count) "No policy that is on reacts to $($noRisk -join ' or ') for everybody." 'Policies for risky users and risky sign-ins are on.' 'Needs Entra ID P2. Require a password change for high user risk and MFA for medium and high sign-in risk.' 'INV-42*'
    & $check 'admin-cloud' '1.1.1' 'Admins' '' 2 'Admins come from the local directory|Admin accounts are only in the cloud' ($hasSync ? ('users', 'roles') : 'sync') $synced.Count "$(& $count $synced.Count 'admin account is' 'admin accounts are') synchronized from Active Directory. Whoever controls it can reach the cloud too." 'No admin account is synchronized from Active Directory.' 'Create separate cloud accounts for admins and remove the roles from the synchronized ones.' 'INV-41*' $synced
    & $check 'ga-few' '1.1.3' 'Admins' '' 2 'Only one Global Administrator|More than one Global Administrator' ('roles', 'roledefinitions') ($ga.Count -lt 2) "$(& $count $ga.Count 'person has' 'people have') the role. If the account is lost, nobody can manage the organization." "$($ga.Count) people have the role." 'Have at least two, best as emergency accounts that only the cloud knows.' 'INV-41*' $ga
    & $check 'register-mfa' '5.2.2.10' 'Sign-in' 'THR-23 THR-24' 3 'MFA can be registered from any device|MFA can be registered only from a managed device' 'policies' (-not $registerSafe.Count) 'No policy that is on requires a managed device to add an MFA method. With a stolen password, somebody can add a method to an account that has none.' 'A policy requires a managed device.' 'Add a policy for the user action Register security information. Use a Temporary Access Pass for new people.' 'INV-42*'
    & $check 'admin-session' '5.2.2.4' 'Admins' 'THR-43 THR-49' 3 'Admin sessions can last long|Admin sessions are short' 'policies' (-not $adminSession.Count) 'No single policy that is on limits how long an admin stays signed in and turns off the persistent browser session.' 'A policy limits the session of admins.' 'Set a sign-in frequency and Persistent browser session: never, for admin roles.' 'INV-42*'
    & $check 'guest-access' '5.1.6.2' 'Accounts' '' 3 'Guests can see the whole directory|Guests see only a part of the directory' ($org.guestUserRoleId ? 'authorization' : 'nothing') ($org.guestUserRoleId -eq 'a0b1b346-4d3e-4e8b-98f8-753987be4970') 'Guests have the same access as members.' 'The access of guests is limited.' 'Set External collaboration settings > Guest user access to limited or most restrictive.' 'INV-44*'
    & $check 'tenants' '5.1.2.3' 'Accounts' '' 3 'Users can create tenants|Users cannot create tenants' ($null -ne $user.allowedToCreateTenants ? 'authorization' : 'nothing') ([bool]$user.allowedToCreateTenants) 'Any user can create a new tenant, which your policies do not cover.' 'Only admins can.' 'Turn on User settings > Restrict non-admin users from creating tenants.' 'INV-44*'
    & $check 'consent-request' '5.1.5.2' 'Apps' 'THR-56' 3 'Users cannot ask for an app|Users can ask an admin for an app' 'consentrequests' (-not $m.consentrequests[0].isEnabled) 'When an app is not allowed, users have no official way to ask for it.' 'The admin consent workflow is on.' 'Turn on Enterprise apps > Consent and permissions > Admin consent settings and choose who answers.' 'INV-44*'
    & $check 'own-passwords' '5.2.3.2' 'Sign-in' 'THR-11 THR-12 THR-13' 3 'No list of own forbidden passwords|Own forbidden passwords are set' 'groupsettings' (-not $ownList) 'Passwords with the name of the company or a product are allowed.' 'The list is on and has words in it.' 'Needs Entra ID P1. Add names of the company, products and places in Authentication methods > Password protection.' 'INV-44*'
    & $check 'device-join' '5.1.4.1, 5.1.4.4' 'Accounts' '' 3 'Anybody can join devices|Joining of devices is limited' ('deviceregistration', ($join ? 'deviceregistration' : 'nothing')) $openJoin.Count ($openJoin -join ' ') 'Only selected users or nobody can join devices, and they do not become local admins.' 'Limit both in Devices > Device settings.' 'INV-44*'
    , @($checks)
}

function New-EntraTrends {
    # Compares the period with the same time on earlier days. For 6 hours it is the same 6 hours every day, for more than a day it is whole 24-hour blocks.
    param($Model)
    $m = $Model; $from = $m.From; $until = $m.Until; $hours = ($until - $from).TotalHours; $history = [int]$m.Run.historyDays
    $all = [Math]::Max(1, [int][Math]::Floor(($hours + 24 * $history) / 24 + 0.001)); if ($hours -lt 24) { $all = $history + 1 }
    $size = [Math]::Min(24, $hours); $current = [Math]::Max(1, [int][Math]::Ceiling($hours / 24 - 0.001))
    $counter = { [pscustomobject]@{ Days = [int[]]::new($all); Hours = [int[]]::new(24); Total = 0 } }
    $set = { $x = [pscustomobject]@{ Days = [object[]]::new($all); Hours = [object[]]::new(24); Total = [Collections.Generic.HashSet[string]]::new() }; foreach ($i in 0..($all - 1)) { $x.Days[$i] = [Collections.Generic.HashSet[string]]::new() }; foreach ($i in 0..23) { $x.Hours[$i] = [Collections.Generic.HashSet[string]]::new() }; $x }
    $c = @{}; foreach ($k in 'signins', 'mfa', 'failed', 'appok', 'appbad', 'changes', 'roles') { $c[$k] = & $counter }
    $s = @{}; foreach ($k in 'users', 'countries', 'addresses', 'apps', 'services', 'passwords', 'methods', 'makers') { $s[$k] = & $set }
    $oldest = @{}; $cut = @{}
    # One pass over every log. A row belongs to a day, to an hour of the period, or to both.
    foreach ($part in @{ Key = 'signins'; Rows = @($m.SignInsBefore) + @($m.SignIns) }, @{ Key = 'appsignins'; Rows = @($m.AppsBefore) + @($m.Apps) }, @{ Key = 'audits'; Rows = @($m.ChangesBefore) + @($m.Changes) }) {
        $key = $part.Key; $cut[$key] = $m.Sources[$key].status -eq 'Cut short'
        foreach ($r in $part.Rows) {
            if (-not $r) { continue }
            if (-not $oldest[$key] -or $r.T -lt $oldest[$key]) { $oldest[$key] = $r.T }
            $ago = ($until - $r.T).TotalHours; $d = [int][Math]::Floor($ago / 24); if ($d -lt 0) { $d = 0 }
            $day = $d -lt $all -and ($ago - 24 * $d) -le $size; $now = $r.T -ge $from; $slot = $now ? $r.Slot : 0
            if ($now -and $key -eq 'appsignins') { $slot = Get-Slot $r.T $from $until }
            $numbers = @(); $names = @()
            if ($key -eq 'signins') {
                if ($r.Code -eq '0') { $numbers = $r.Mfa ? @('signins', 'mfa') : @('signins'); $names = @(@('users', $r.Account), @('countries', $r.Country), @('addresses', $r.IP), @('apps', $r.App)) }
                elseif ($r.Status -eq 'Failed') { $numbers = @('failed') }
            }
            elseif ($key -eq 'appsignins') { if ($r.Status -eq 'Success') { $numbers = @('appok'); $names = @(, @('services', $r.Account)) } else { $numbers = @('appbad') } }
            else {
                if ($r.ByUser) { $numbers = @('changes'); $names = @(, @('makers', $r.By)) }
                if ($r.Ok -and $r.View -eq 'roles') { $numbers += 'roles' }
                if ($r.Ok -and $r.View -eq 'password' -and $r.Op -notmatch '^(Unlock|Blocked)') { $names += , @('passwords', $r.Account) }
                if ($r.Ok -and $r.View -eq 'mfa' -and $r.Op -notmatch 'reported') { $names += , @('methods', $r.Account) }
            }
            foreach ($k in $numbers) { $x = $c[$k]; if ($day) { $x.Days[$d]++ }; if ($now) { $x.Hours[$slot]++; $x.Total++ } }
            foreach ($n in $names) { if ($n[1]) { $x = $s[$n[0]]; if ($day) { $null = $x.Days[$d].Add($n[1]) }; if ($now) { $null = $x.Hours[$slot].Add($n[1]); $null = $x.Total.Add($n[1]) } } }
        }
    }
    # A day before the first record is unknown, not zero
    $known = { param($key, $d) $end = $until.AddHours(-24 * $d); $begin = $end.AddHours(-$size); $oldest[$key] -and ($d -lt $current -or ($cut[$key] ? $oldest[$key] -le $begin : $oldest[$key] -le $end)) }
    $card = { param($id, $area, $title, $key, $data, $go, $meaning, $percentOf = $null)
        $source = $m.Sources[$key]; $off = -not $source -or $source.status -in 'Not available', 'Skipped'
        $get = { param($x, $of) if ($null -eq $x) { $null } elseif ($x -is [Collections.Generic.HashSet[string]]) { $x.Count } elseif ($null -ne $of) { $of ? [int][Math]::Floor(100 * $x / $of) : $null } else { $x } }
        $days = @(for ($d = $all - 1; $d -ge 0; $d--) { if (& $known $key $d) { & $get $data.Days[$d] ($percentOf ? $percentOf.Days[$d] : $null) } else { , $null } })
        $hourly = @(foreach ($i in 0..23) { $v = & $get $data.Hours[$i] ($percentOf ? $percentOf.Hours[$i] : $null); , $v })
        [ordered]@{ id = $id; area = $area; title = $title; meaning = $meaning; go = $go; unit = $percentOf ? '%' : ''; off = $off; reason = $off ? "$($source.reason)" : ''; cut = [bool]$cut[$key]; value = $off ? $null : (& $get $data.Total ($percentOf ? $percentOf.Total : $null)); days = $off ? @() : $days; hours = $off ? @() : $hourly }
    }
    $cards = @(
        & $card 'users' 'users' 'People who signed in' 'signins' $s.users 'people' 'Different users with a successful sign-in'
        & $card 'mfa' 'users' 'Sign-ins with MFA' 'signins' $c.mfa 'USR-23' 'Share of successful sign-ins that needed MFA. Aim for 100 %.' $c.signins
        & $card 'failed' 'users' 'Failed sign-ins' 'signins' $c.failed 'USR-31' 'Wrong passwords, blocked sign-ins and failed MFA'
        & $card 'passwords' 'users' 'Users with a new password' 'audits' $s.passwords 'USR-11' 'Changed or reset, by the user or by an admin'
        & $card 'methods' 'users' 'Users with changed MFA' 'audits' $s.methods 'USR-21' 'Methods added or removed'
        & $card 'signins' 'locations' 'Successful sign-ins' 'signins' $c.signins 'LOC-12*' 'Sign-ins of people, without background sign-ins'
        & $card 'countries' 'locations' 'Countries' 'signins' $s.countries 'LOC-12*' 'Countries with a successful sign-in of a user'
        & $card 'addresses' 'locations' 'IP addresses' 'signins' $s.addresses 'LOC-21' 'Addresses with a successful sign-in of a user'
        & $card 'apps' 'apps' 'Apps that people use' 'signins' $s.apps 'APP-11' 'Different apps somebody signed in to'
        & $card 'services' 'apps' 'Apps that work without a user' 'appsignins' $s.services 'APP-22' 'Different apps with a successful sign-in of their own. Managed identities included.'
        & $card 'appbad' 'apps' 'Failed sign-ins of apps' 'appsignins' $c.appbad 'APP-22' 'Often an expired secret'
        & $card 'changes' 'changes' 'Changes made by people' 'audits' $c.changes 'CHG-23' 'Records in the audit log. One change can write several.'
        & $card 'makers' 'changes' 'People who changed something' 'audits' $s.makers 'CHG-23' 'Different accounts behind the changes'
        & $card 'roles' 'changes' 'Admin roles given or removed' 'audits' $c.roles 'CHG-11' 'Without activations in PIM'
    )
    $labels = @(for ($d = $all - 1; $d -ge 0; $d--) { $until.AddHours(-24 * $d - $size).ToString('yyyy-MM-ddTHH:mm:ssZ') })
    [ordered]@{ days = $labels; size = $size; current = $current; cards = $cards }
}

function Get-EntraNews($Model) {
    # What appeared in this period and was not in the earlier days
    $m = $Model
    $new = { param($what, $now, $before, $name, $who)
        $seen = [Collections.Generic.HashSet[string]]::new(); foreach ($r in $before) { $null = $seen.Add("$($r.$name)") }
        foreach ($g in Group-Rows ($now | Where-Object { $_.$name -and -not $seen.Contains("$($_.$name)") }) { "$($_.$name)" }) { $first = ($g.Rows | Sort-Object T)[0]; [pscustomobject]@{ First = $first.T; What = $what; Name = $name -eq 'Country' ? (Get-Flag $g.Key) : $g.Key; Accounts = Select-Distinct $g.Rows.$who 5; N = $g.Rows.Count } } }
    $good = { param($rows) @($rows | Where-Object Code -eq '0') }
    @(
        if ($m.HistoryUsers) { $a = & $good $m.SignIns; $b = & $good $m.SignInsBefore
            & $new 'Country' $a $b 'Country' 'Account'; & $new 'Network (ASN)' $a $b 'Asn' 'Account'; & $new 'App used by people' $a $b 'App' 'Account' }
        if ($m.HistoryApps) { & $new 'App that signs in on its own' (& $good $m.Apps) (& $good $m.AppsBefore) 'Account' 'Resource' }
        if ($m.HistoryChanges) { $a = @($m.Changes | Where-Object ByUser); $b = @($m.ChangesBefore | Where-Object ByUser); & $new 'Person who changes things' $a $b 'By' 'By'; & $new 'Kind of change' $a $b 'Op' 'By' }
    ) | Sort-Object First -Descending
}
