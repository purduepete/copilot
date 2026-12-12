---
name: remote-access
description: >-
  SSH and PowerShell remoting between Jim's Windows machines (jimblaptop,
  jimbrownhome, jimbrownhome1, jimbrownlaptop) as the local key-only account
  jimbrown-local over LAN or Tailscale. Add a new computer, fix rs/ssh
  failures, run commands on another machine (including as Jim's Entra user),
  and make a machine a Solution Deploy controller. WHEN: add a new computer,
  set up ssh on a new laptop, rs not working, remote into, run on jimbrownhome1,
  run this on the laptop, ssh error, Permission denied publickey, host key
  changed, make this a release machine, new controller.
---

# Remote access

## Sources of truth

| What | Where |
| --- | --- |
| Runbook (add a computer, controller setup, troubleshooting) | `C:\Files\Dev\main\config\remote-access\README.md` |
| Setup script (run elevated as Jim's Entra user; idempotent) | `C:\Files\Dev\main\config\remote-access\Setup-RemoteAccess.ps1` |
| Published public keys (sync via OneDrive) | `%OneDrive%\RemoteAccess\keys\<computer>.pub` |
| `rs` / `Enter-RemoteSession` and its host list | `C:\Files\Dev\main\config\powershell\powershell_profile.ps1` |
| Network access | Tailscale policy (admin console > Access controls) |
| Release routes, `sd-maintenance`, controllers | `C:\Files\Dev\main\solution-deploy\docs\ReleaseCommands.md` ("Route and controllers") |

Read the runbook before changing anything. When the setup changes, update the
runbook and script first, then this skill only if a technique changes.

## Facts

1. Entra accounts can't sign in to Windows OpenSSH. Every machine has the local
   admin `jimbrown-local`, key-only auth (password and keyboard-interactive off),
   tcp 22 open to `LocalSubnet` and `100.64.0.0/10` only.
2. Admin accounts authenticate from `C:\ProgramData\ssh\administrators_authorized_keys`,
   so the same keys also authorize Solution Deploy's `sd-maintenance` on
   `jimbrownhome1`.
3. `~\.ssh\config` has a managed `# BEGIN remote-access` block (Tailscale IPs,
   `HostKeyAlias <name>`). The script rewrites only that block.
4. PSRP runs with `-NoProfile`; `rs` dot-sources the remote stub, which loads
   Jim's profile and `cd`s to `C:\Files\Dev`. Any profile output on `-c`
   launches breaks remoting.
5. `.local` names resolve to IPv6 first; host firewalls allow only IPv4. Use
   IPs, the ssh config aliases or `AddressFamily=inet`.
6. jimblaptop is the primary computer. jimbrownhome1 is the production host.

## Running commands remotely (agent techniques)

1. Plain command: `ssh <host> hostname`. The default shell is pwsh, so quoting
   gets mangled; for anything non-trivial send an encoded script and drop the
   CLIXML progress noise:

   ```powershell
   $s = 'Get-Service sshd | % Status'
   $b = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($s))
   ssh <host> "powershell -NoProfile -EncodedCommand $b" 2>&1 | Select-String -NotMatch 'CLIXML|<Objs'
   ```

2. Commands that need Jim's identity (git credentials, DPAPI secrets, his
   profile): `jimbrown-local` can't use them. Register a temporary scheduled
   task with `New-ScheduledTaskPrincipal -UserId 'AzureAD\JimBrown' -LogonType Interactive`
   (Jim must be signed in), have it write output plus a `DONE` line to
   `C:\Users\Public\<name>.txt`, poll for `DONE`, then unregister the task and
   delete the file in the same script.
3. Laptop repos use HTTPS remotes with Jim's stored credentials; jimbrownhome
   uses SSH remotes. Clone with whichever the machine already uses.
4. Solution Deploy scripts that need `Invoke-DeploymentSsh`/`Copy-DeploymentItem`
   must import `src\SshTransport.psm1` directly.

## Verify

From each machine to every other one: `ssh <host> hostname` returns the right
name, and `rs <host>` shows the prompt once in `C:\Files\Dev`. For a controller,
`Invoke-Pester .\tests\Targets.Tests.ps1` passes in `solution-deploy`.
