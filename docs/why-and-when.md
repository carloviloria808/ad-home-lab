# AD Home Lab — Why Each Step, and When You'd Use It

For every step in the [lab](../README.md): *why* it was done and the *real
workplace situation* it maps to. Terms are defined in AD Glossary.

## Why Active Directory at all?
Imagine a company with 200 employees and 200 PCs. Without AD, every person would
need a separate local account **on every machine**, and IT would reset passwords
and set permissions machine-by-machine. AD centralizes all of it: **one identity
per person, managed from one place, that works on every company device.** That
central-control problem is what everything below solves.

---

## Infrastructure steps

### Used a VM (VirtualBox) instead of a real server
- **Why:** safe, free sandbox — break things without risk, reset anytime.
- **When in real life:** companies run servers as VMs too (VMware/Hyper-V/cloud)
  for the same reasons — density, snapshots, easy recovery. "I built it in a VM
  lab" is exactly how techs learn before touching production.

### Gave the DC a static IP (`192.168.0.240`)
- **Why:** every other machine finds the domain controller by its address. If that
  address changed (as DHCP would), logins and DNS would break.
- **When:** servers, printers, and network gear get static IPs in every real
  network for exactly this reason — infrastructure must sit still.

### Installed AD DS and promoted to a Domain Controller
- **Why:** this is the step that actually creates the directory and the `lab.local`
  domain — the authority that authenticates logins.
- **When:** standing up a new company/branch office, or adding a second DC for
  redundancy so logins survive one server failing.

### DNS came along with AD
- **Why:** machines locate the DC via DNS. No DNS pointing at the DC = no domain.
- **When:** the #1 root cause of "I can't log in / can't join the domain" tickets
  is a client using the wrong DNS server. Knowing DNS underpins AD makes you fast
  at those tickets.

### Bridged networking + *not* installing DHCP
- **Why:** our VM shares your real home network, so a second DHCP server would
  fight your router and hand out bad addresses to real devices.
- **When:** a classic real outage — a "rogue DHCP server" knocking users offline.
  Understanding why you don't just turn services on everywhere is senior-level
  judgment. (See 2026-06-29 - Networking (Bridged).)

---

## Directory steps (Phase 3)

### Created OUs (`Staff`, `IT`)
- **Why:** organize accounts and, crucially, create targets to apply Group Policy
  to different groups of people.
- **When:** mirrors a real org chart — OUs for Departments, Sites, or
  Workstations vs Servers. "Put the new hire in the Sales OU" is a daily task.

### Created user accounts (with "must change password at next logon")
- **Why:** each employee needs their own identity; forcing a password change means
  even IT doesn't know their final password.
- **When:** **employee onboarding** — the single most common help-desk task.
  Every new hire = create an AD account, set a temp password, drop them in the
  right OU/groups. (Offboarding = disable the account.)

### Created a security group (`IT-Admins`) and added members
- **Why:** grant access to *the group*, not to individuals. Add someone to the
  group and they inherit all its access; remove them and it's gone.
- **When:** "Give Maria access to the finance share" → add Maria to the
  `Finance` group. This is how permissions scale; managing access per-person is
  unmanageable past a handful of users.

### GPO 1 — password policy (min length 10) on Default Domain Policy
- **Why:** enforce a security standard everywhere at once instead of trusting
  users to pick good passwords.
- **When:** compliance/security requirements (e.g. "passwords must be 12+ chars")
  land as a GPO change — one edit, whole company covered.

### GPO 2 — `Staff Desktop Lockdown` (block Control Panel) on the Staff OU
- **Why:** limit what non-IT staff can change, reducing "I broke my settings"
  tickets and security risk.
- **When:** standard corporate lockdown — hide Control Panel, force a wallpaper,
  map network drives, deploy printers, restrict USB. All done via GPO linked to
  the right OU. Kiosks, call centers, and schools lean on this heavily.

---

## The short version
> "I built a Windows Server 2022 domain controller in a VirtualBox lab, created
> the `lab.local` domain, and set up OUs, users, and security groups the way a
> real org would. I enforced a password policy and a desktop-lockdown Group
> Policy, and I understand *why* — centralized identity, scalable permissions via
> groups, and policy-based configuration. When the promotion GUI failed I finished
> it with PowerShell (`Install-ADDSForest`)."

## See also
- [AD glossary](ad-glossary.md) · [main write-up](../README.md)
