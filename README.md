# Active Directory Home Lab

*Built a Windows domain from scratch in a virtual lab — domain controller,
users, Group Policy, PowerShell onboarding automation, a domain-joined client,
a group-controlled file share, and GPO-deployed remote support — including
seven real troubleshooting scenarios resolved via command line.*

**In this repo:**
- [`scripts/New-LabUsers.ps1`](scripts/New-LabUsers.ps1) — bulk user onboarding from CSV
- [`scripts/Get-StaleAccounts.ps1`](scripts/Get-StaleAccounts.ps1) — stale/never-logged-in account audit → CSV
- [`docs/ad-glossary.md`](docs/ad-glossary.md) — plain-English AD glossary
- [`docs/why-and-when.md`](docs/why-and-when.md) — why each step matters + the real-world scenario it maps to

---

## Overview

I built a functioning Active Directory environment on a single Windows 11 PC
using VirtualBox: a Windows Server 2022 **domain controller** hosting a
`lab.local` forest, populated with **OUs, users, groups, and Group Policy**, and
a **Windows 11 Pro client** joined to the domain. The goal was to practice the
core tasks of an IT support / sysadmin role end-to-end — and to hit (and fix)
the kind of problems that generate real help-desk tickets.

**Environment**
| Machine | Role | Specs |
|---|---|---|
| Host | Windows 11, VirtualBox 7.2 | Ryzen 7 7700, 16 GB RAM |
| `DC01` | Windows Server 2022 — AD DS + DNS, domain controller for `lab.local` | 2 vCPU, 4 GB, static IP `192.168.0.240` |
| `CLIENT01` | Windows 11 Pro — domain-joined workstation | 2 vCPU, 4 GB, DHCP + DNS → DC |

Networking: **Bridged adapters** on the host's wired NIC (this VirtualBox build
offered no Internal Network mode). Deliberately did **not** install the DHCP
role — a second DHCP server on a live home LAN would conflict with the router
(a classic "rogue DHCP" outage).

## What I built

1. **Domain Controller (`DC01`)** — installed Windows Server 2022 (Desktop
   Experience), assigned a static IP, installed the AD DS role, and promoted it
   to create the `lab.local` forest. DNS installed alongside AD.
2. **Directory structure** — `Staff` and `IT` Organizational Units; ~5 user
   accounts with "must change password at next logon" (real onboarding flow); an
   `IT-Admins` security group for group-based access control.
3. **Group Policy** —
   - *Default Domain Policy*: minimum password length raised to 10 (domain-wide
     security baseline).
   - *Staff Desktop Lockdown* (linked to the Staff OU): Control Panel and PC
     Settings blocked for non-IT staff.
4. **Domain-joined client (`CLIENT01`)** — Windows 11 Pro workstation, DNS
   pointed at the DC, joined to `lab.local`. Logged in as a Staff user: the
   forced password change fired, and the lockdown GPO applied.

**Verification**
- `Get-ADDomain` → forest/domain live, FSMO roles on `DC01.lab.local`
- `gpresult /r` as a Staff user → user in `OU=Staff,DC=lab,DC=local`, policy
  applied from `DC01.lab.local`, **Staff Desktop Lockdown** listed
- Opening Control Panel as Staff → *"This operation has been cancelled due to
  restrictions in effect on this computer"*

## Onboarding automation ([`scripts/New-LabUsers.ps1`](scripts/New-LabUsers.ps1))

Bulk-created 20 users from a CSV (`FirstName, LastName, Department`) with
`New-ADUser`: department → OU mapping, `jsmith`-style logon names, duplicate
detection, and the standard temp-password + change-at-first-logon flow. v1
failed in production-style fashion (see scenario 4 below); v2 added
GPO-compliant defaults and honest per-row error handling with `try/catch`.

## Troubleshooting scenarios (all real, all fixed)

### 1. Domain promotion wizard froze → promoted via PowerShell
Server Manager's "Promote this server" GUI became unresponsive after the AD DS
role install. Rather than reinstalling, I completed the promotion from
PowerShell:
```powershell
Install-ADDSForest -DomainName "lab.local" -DomainNetbiosName "LAB" -InstallDNS -SafeModeAdministratorPassword <secure> -Force
```
Verified with `Get-ADDomain`.

### 2. Client resolved DNS against the router, not the DC
`nslookup lab.local` on the client answered from `192.168.0.1` (the home
router) — the #1 cause of failed domain joins. The GUI setting hadn't stuck, so
I set it directly:
```powershell
Set-DnsClientServerAddress -InterfaceAlias "Ethernet" -ServerAddresses 192.168.0.240
```
Re-ran `nslookup lab.local` → answered by `192.168.0.240`. Join proceeded.

### 3. "Domain" option grayed out — Windows 11 Home can't domain-join
The unattended installer had silently selected Windows 11 **Home** from the
multi-edition ISO. The Settings edition-upgrade path failed with `0x803fa067`
(license check), so I switched editions from the command line:
```powershell
changepk.exe /ProductKey VK7JG-NPHTM-C97JM-9MPGT-3V66T   # generic Pro edition-switch key
```
Rebooted into Pro; domain join available; joined successfully.

### 4. My own password GPO rejected my automation's default password
The bulk-user script's 9-character temp password violated the 10-character
minimum I had set in the Default Domain Policy — and the rejected first row
left a half-created disabled account whose bare UPN then caused
"UPN not unique forest-wide" failures on every subsequent row. Diagnosed by
filtering `Get-ADUser -Properties whenCreated` to recent objects, removed the
partial account, and hardened the script: GPO-compliant password, `-ErrorAction
Stop` + `try/catch` so "Created" is only reported on success, and a per-row
sanity echo. Lesson: automation must comply with the policies you enforce — and
report failure honestly.

### 5. Read-only users could write to a "read-only" share
Built a departmental file share (`Staff-Users` = Read, `IT-Admins` = Modify via
NTFS), but a Staff test user created and edited files with no pushback. **Root
cause:** the folder **inherited default ACEs from the drive root** — the
built-in `Users` group carried a hidden "Special" entry (*Create files / write
data*), and NTFS grants the union of every matching ACE, so the inherited row
silently overrode the explicit read-only design (CREATOR OWNER then gave the
user full control of files she created). **Fix:** Advanced Security → disable
inheritance → convert to explicit → removed the `Users` entries. Re-test:
Staff read-only ✅, IT modify ✅. Lesson: on any folder with a deliberate ACL,
cut inheritance from the drive root — the default `Users` ACEs grant
create/write to all authenticated users.

Bonus find from the same exercise: a security group that existed in ADUC but
was unresolvable by PowerShell (`Cannot find an object with identity`) — its
**SamAccountName had been typo'd at creation** (`IT-Adnubs` vs display name
`IT-Admins`); identity lookups match SamAccountName, not display name. Fixed
with `Set-ADGroup -SamAccountName`.

### 6. Account lockout that the user would never report as "locked out"
Discovered the fresh domain's **lockout threshold was 0** (unlimited password
guesses) — set it to 5 via Default Domain Policy. Testing it, the Windows 11
login screen showed only *"Invalid credentials, delaying next attempt…"* — the
client-side anti-hammering throttle, which **masks the domain lockout message**.
Verified server-side (`Get-ADUser -Properties LockedOut, badPwdCount` →
`LockedOut: True` at exactly 5), found it with `Search-ADAccount -LockedOut`,
cleared it with `Unlock-ADAccount`, confirmed clean login. Lesson: users report
"login is being weird," not "I'm locked out" — always verify on the DC.

### 7. GPO-deployed RDP that wouldn't connect (0x204)
Rolled out Remote Desktop to workstations the enterprise way — a **Workstations
OU** (the default Computers container can't take GPO links) with a GPO enabling
the RDS listener plus predefined firewall rules — but `mstsc` failed with
error 0x204. Diagnosed layer by layer: DNS resolved correctly (ping timeout was
a red herring — Windows blocks ICMP by default); the registry *appeared* to
show RDP disabled, but that was the **local** value — Group Policy writes to
`HKLM\SOFTWARE\Policies\...` and overrides it; the GPMC **Settings report**
proved the GPO's contents were correct, meaning the client had applied a stale
version of the GPO from before the settings were finished. `gpupdate /force`
pulled the completed policy: listener enabled, `netstat` LISTENING on 3389,
ActiveStore firewall rules live (GPO rules don't appear in default
`Get-NetFirewallRule` queries — use `-PolicyStore ActiveStore`), and the RDP
session connected. Lessons: "GPO applied" ≠ "current version applied," and
policy-managed settings live in the Policies hive, not the local one.

## Skills demonstrated
- Windows Server 2022 install & configuration; static IP / DNS fundamentals
- Active Directory Domain Services: forest/domain creation, OUs, users, groups
- Group Policy: domain-wide security baseline + OU-targeted lockdown, verified
  with `gpupdate` / `gpresult`
- Windows client administration: edition management, DNS configuration, domain
  join, first-login onboarding flow
- PowerShell administration: `Install-ADDSForest`, `Set-DnsClientServerAddress`,
  `New-ADUser` scripting, `Get-ADUser`/`Get-ADDomain`, `changepk`
- File-server security: share vs NTFS permission layers, ACL/ACE design,
  inheritance hardening, group-based access control
- Account support: password resets, lockout policy, `Search-ADAccount` /
  `Unlock-ADAccount`, disable/enable workflow
- Judgment calls: bridged-network trade-offs, why *not* to run DHCP on a live LAN
- Documentation: every session, decision, and fix logged as it happened

## Also built since the initial write-up
- **Departmental file share** (`\\DC01\DeptFiles`) — share layer wide, NTFS
  doing the real control: `Staff-Users` = Read, `IT-Admins` = Modify, verified
  from the client as both roles (see scenario 5 for the hardening it took)
- **Account lockout policy** — threshold 5 via Default Domain Policy (see
  scenario 6)

## Also built since the initial write-up (cont.)
- **Remote support via RDP** — Workstations OU + GPO enabling the RDS listener
  and firewall rules; remote sessions from the DC to the client (scenario 7)
- **AD Recycle Bin** — enabled forest-wide; drilled delete → `Restore-ADObject`
  with OU placement and group memberships verified intact
- **Stale-account auditing** — [`Get-StaleAccounts.ps1`](scripts/Get-StaleAccounts.ps1)
  reports enabled accounts never logged in / dormant past a threshold (with the
  lastLogonTimestamp replication caveat documented)

## What's next
- Map the file share as a network drive via GPO
- Second DC for redundancy; RSAT administration from the client

---
*More context: [AD glossary](docs/ad-glossary.md) ·
[why each step matters](docs/why-and-when.md)*
