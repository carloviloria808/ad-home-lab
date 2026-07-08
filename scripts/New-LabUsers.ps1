<#
.SYNOPSIS
    Bulk-creates Active Directory users from a CSV file.

.DESCRIPTION
    Reads users.csv (FirstName, LastName, Department) and creates each user in
    the OU matching their Department. Sets a temporary password and forces a
    change at first logon — the standard onboarding flow.

    Lab: lab.local (AD Home Lab). Run on the domain controller as a domain admin.

.NOTES
    v2 lessons (2026-07-07):
    - Temp password must satisfy the domain password GPO (our own Phase 3 policy
      sets minimum length 10 — the original 9-char default was rejected).
    - New-ADUser can leave a half-created disabled object when the password is
      rejected, which then causes "UPN not unique" errors on later rows. The
      try/catch + -ErrorAction Stop gives honest per-row results.

.EXAMPLE
    .\New-LabUsers.ps1 -CsvPath .\users.csv
#>

param(
    [string]$CsvPath = ".\users.csv"
)

Import-Module ActiveDirectory

# Map departments to their OUs — extend this table as the org grows
$ouMap = @{
    "Staff" = "OU=Staff,DC=lab,DC=local"
    "IT"    = "OU=IT,DC=lab,DC=local"
}

# 12 chars: satisfies the domain GPO (min length 10 + complexity)
$tempPassword = ConvertTo-SecureString "Welcome2026!" -AsPlainText -Force
$created = 0
$skipped = 0

foreach ($row in Import-Csv $CsvPath) {
    $first = "$($row.FirstName)".Trim()
    $last  = "$($row.LastName)".Trim()
    $dept  = "$($row.Department)".Trim()

    # Logon name: first initial + last name, lowercase (jsmith)
    $sam = ($first.Substring(0,1) + $last).ToLower()
    Write-Host "Processing: $first $last -> '$sam' ($dept)"

    if ([string]::IsNullOrWhiteSpace($sam) -or $sam.Length -lt 2) {
        Write-Warning "Bad logon name for '$first $last' — check CSV headers. Skipping."
        $skipped++; continue
    }
    if (-not $ouMap.ContainsKey($dept)) {
        Write-Warning "Unknown department '$dept' for $sam — skipping."
        $skipped++; continue
    }
    if (Get-ADUser -Filter "SamAccountName -eq '$sam'") {
        Write-Warning "$sam already exists — skipping."
        $skipped++; continue
    }

    try {
        New-ADUser -Name "$first $last" -GivenName $first -Surname $last `
            -SamAccountName $sam -UserPrincipalName "$sam@lab.local" `
            -Path $ouMap[$dept] -AccountPassword $tempPassword `
            -ChangePasswordAtLogon $true -Enabled $true -ErrorAction Stop
        Write-Host "  Created $sam" -ForegroundColor Green
        $created++
    }
    catch {
        Write-Warning "  FAILED $sam : $($_.Exception.Message)"
        $skipped++
    }
}

Write-Host "`nDone: $created created, $skipped skipped." -ForegroundColor Cyan
