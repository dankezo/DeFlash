# PowerShell libraries: use, optional, avoid

Rule for weak machines: built-in first, Gallery only when the task names
the need, heavy suites never as a default dependency. A block must check
`Get-Module -ListAvailable <name>` and report `code=NOT_FOUND` instead of
installing anything mid-plan. Installing is its own compiled plan
(CHECK -> dry-run -> EXECUTE -> VERIFY version runs).

## Built into Windows / PowerShell (zero install, prefer these)

| Module | Use in blocks |
|---|---|
| Microsoft.PowerShell.Management | files, processes, services, registry basics |
| Microsoft.PowerShell.Utility | `Select-String`, `ConvertTo-Json`, `Get-FileHash`, `Measure-Object` |
| Microsoft.PowerShell.Security | ACLs, certificates (`Cert:` drive) |
| Microsoft.PowerShell.Archive | `Compress-Archive` / `Expand-Archive` for backups |
| CimCmdlets | `Get-CimInstance` for OS/hardware (never deprecated WMI cmdlets) |
| NetTCPIP / NetAdapter | ports and adapters: `Get-NetTCPConnection -State Listen` |
| ScheduledTasks | inspect tasks before touching them |
| Microsoft.PowerShell.ThreadJob | light parallel jobs (built into PS 7; Gallery on 5.1) |
| PSReadLine | interactive only; never load it in blocks (`-NoProfile` skips it) |

## Gallery, worth it when the task needs it

| Module | When | Cost note |
|---|---|---|
| PSScriptAnalyzer | lint generated `.ps1` in an AUDIT block, counts only | small, one-time install |
| Pester | testing PowerShell code itself (the project's own tests) | standard framework, moderate |
| Microsoft.PowerShell.SecretManagement + SecretStore | referencing secrets by name, never by value | keeps secrets out of blocks/ledger |
| Microsoft.PowerShell.PSResourceGet | modern module install (`Install-PSResource`) | replaces PowerShellGet; pin versions |
| ImportExcel | Excel reports without Excel installed | only for report tasks; sizeable |
| posh-git / Terminal-Icons | human prompt cosmetics | never in blocks; pure overhead there |

Install pattern (its own plan, CurrentUser scope, pinned):
`Install-PSResource -Name PSScriptAnalyzer -Scope CurrentUser -TrustRepository`
then VERIFY: `Get-Module -ListAvailable PSScriptAnalyzer` version printed.

## Avoid as default dependencies

- **Az, Microsoft.Graph, dbatools, ActiveDirectory (RSAT)**: huge suites,
  slow first import, RAM-heavy. Use only when the task is literally that
  platform, import the single sub-module needed, and budget the import
  time in `TimeoutSec`.
- **Oh-My-Posh and prompt themes**: interactive cosmetics; `-NoProfile`
  exists precisely to skip this class of cost.
- **Anything that phones home or auto-updates** inside a block: network
  sends are confirmation-class actions, and surprise version drift breaks
  the drift fingerprint.
- **Unpinned community modules**: pin version, check publisher, prefer
  Microsoft or long-lived projects. Community content is untrusted input.

## Version reality: 5.1 vs 7

- Windows ships 5.1 (`powershell.exe`); PS 7 (`pwsh`) may or may not be
  installed. CHECK block probes both and stamps the plan header:
  `Requires: PS5.1+` or `Requires: PS7`.
- 7-only features blocks must not assume: `ForEach-Object -Parallel`,
  ternary/`??` operators, `utf8NoBOM` encoding name,
  `$PSNativeCommandUseErrorActionPreference`.
- Write blocks to the 5.1 subset unless the plan header says PS7. The
  subset runs everywhere; the reverse is not true.
