# Active Directory Glossary

Plain-English definitions of the terms from the AD Home Lab,
roughly in the order you meet them. Good for interview prep.

## The big structural terms
- **Active Directory (AD)** — Microsoft's directory service: the central database
  of users, computers, and groups for a network, plus the rules for who can access
  what. It's what lets one login work across many machines.
- **AD DS (Active Directory Domain Services)** — the *server role* that turns a
  Windows Server into an AD server. Installing it is what makes the box capable of
  running a directory.
- **Domain** — a managed group of users/computers that share one directory and one
  set of security rules. Yours is **`lab.local`**. A user account "lives in" a
  domain.
- **Forest** — the top-level container that holds one or more domains. A brand-new
  AD always creates a forest with its first domain inside it. Yours: forest
  `lab.local` containing domain `lab.local`.
- **Domain Controller (DC)** — a server running AD DS that actually *hosts* the
  domain and answers login/authentication requests. Yours is **`DC01`**. "Promoting
  to a DC" = making a server host the domain.
- **DNS (Domain Name System)** — translates names to IP addresses. AD *depends* on
  DNS to find domain controllers, which is why installing AD also installs DNS, and
  why domain-joined machines must use the DC as their DNS server.

## Organizing the directory
- **OU (Organizational Unit)** — a folder inside the domain for grouping users and
  computers (e.g. `Staff`, `IT`). Two reasons they matter: tidy organization, and
  they're what you **link Group Policy to**.
- **User account** — one person's identity in the domain. Two names to know:
  - **SAMAccountName** — the short logon name (e.g. `jsmith`).
  - **UPN (User Principal Name)** — the email-style logon (e.g. `jsmith@lab.local`).
- **Security Group** — a container of users you grant permissions to *as a set*,
  instead of per-person. You made `IT-Admins`. Group scopes you'll see:
  - **Global** — typically holds users from its own domain (the common default).
  - **Domain Local** — used to assign permissions to a resource.
  - **Universal** — spans multiple domains in a forest (matters in bigger setups).

## Policy & security
- **Group Policy / GPO (Group Policy Object)** — a bundle of settings pushed to
  users or computers automatically. Link a GPO to a domain or OU and everyone under
  it gets those settings (e.g. password rules, blocked Control Panel).
- **Default Domain Policy** — the built-in GPO linked to the whole domain; the
  standard place to set the domain-wide **password policy**.
- **DSRM (Directory Services Restore Mode) password** — a special break-glass
  admin password set when promoting a DC, used to recover AD if it breaks. Separate
  from your normal Administrator password.

## Commands you used / will use
- `Get-ADDomain` — show details about the domain (confirms the DC is working).
- `Get-ADOrganizationalUnit -Filter *` — list OUs.
- `Get-ADUser -Filter *` — list user accounts.
- `Install-ADDSForest` — PowerShell way to promote a server to a DC / create a
  forest (what you used when the GUI hung).
- `gpupdate /force` — reapply Group Policy immediately (used on clients).
- `gpresult /r` — show which GPOs applied to the current user/computer.

## One-line mental model
> **Forest** contains **Domains**; a **Domain Controller** hosts a domain; inside
> the domain you organize **Users** and **Groups** into **OUs**, and push settings
> to them with **GPOs** — all located via **DNS**.

## See also
- [Why each step matters](why-and-when.md) · [main write-up](../README.md)
