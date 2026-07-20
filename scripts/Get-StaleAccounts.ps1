<#
.SYNOPSIS
    Reports enabled AD accounts that have never logged in, or not within N days.

.DESCRIPTION
    Security/audit report: never-used and dormant accounts are attack surface
    (often ex-employees nobody offboarded). Flags enabled users with no
    LastLogonDate, or one older than the -DaysInactive cutoff, and exports CSV.

.NOTES
    - LastLogonDate derives from lastLogonTimestamp, which AD replicates only
      every ~9-14 days: fine for staleness audits, not precise last-login.
    - PasswordLastSet is blank for accounts flagged "must change password at
      next logon" (the attribute is zeroed) - itself an audit signal.
    - "Stale" is a policy choice: 30/60/90-day thresholds are common.

.EXAMPLE
    .\Get-StaleAccounts.ps1 -DaysInactive 30
#>

param(
    [int]$DaysInactive = 30,
    [string]$CsvPath = ".\stale-accounts.csv"
)

Import-Module ActiveDirectory
$cutoff = (Get-Date).AddDays(-$DaysInactive)

$report = Get-ADUser -Filter 'Enabled -eq $true' -Properties LastLogonDate, whenCreated, PasswordLastSet |
    Where-Object { -not $_.LastLogonDate -or $_.LastLogonDate -lt $cutoff } |
    Select-Object Name, SamAccountName,
        @{n='LastLogon';       e={ if ($_.LastLogonDate) { $_.LastLogonDate } else { 'NEVER' } }},
        @{n='Created';         e={ $_.whenCreated }},
        @{n='PasswordLastSet'; e={ $_.PasswordLastSet }} |
    Sort-Object SamAccountName

$report | Format-Table -AutoSize
$report | Export-Csv $CsvPath -NoTypeInformation
Write-Host "`n$(@($report).Count) stale/never-logged-in enabled accounts -> $CsvPath" -ForegroundColor Cyan
