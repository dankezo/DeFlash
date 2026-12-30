# PowerShell idioms for compiled blocks

Load this file only when compiling blocks. The executing model never needs
it in context; the compiler does.

## Block header (every block)

```powershell
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'  # progress bars pollute capture
$PSNativeCommandUseErrorActionPreference = $false  # PS 7.4+; harmless name on 5.1
$sw = [System.Diagnostics.Stopwatch]::StartNew()
```

- Native commands (`git`, `npm`, `node`) never throw on non-zero exit, even
  under `Stop`. Capture `$LASTEXITCODE` on the very next line, before any
  other command runs. This works on 5.1 and 7 alike; do not rely on
  `$PSNativeCommandUseErrorActionPreference` (7.4+, default `$false`, and it
  makes expected-failure probes throw).
- `Set-StrictMode -Version Latest` catches typo'd variables and silent
  `$null` at the fault site. It is safe in compiled blocks only if the
  compiler initializes every variable before branches, wraps possibly-single
  results in `@(...)` before `.Count`, and null-guards member access
  (`$null -eq $x`, never `$x -eq $null` - that filters collections).
  If the compiler cannot guarantee that discipline, omit StrictMode rather
  than fail blocks on unset `$LASTEXITCODE`.
- End every block with elapsed time in the RESULT line:
  `ms=$($sw.ElapsedMilliseconds)`. Slow blocks become visible in the ledger.

## RESULT line grammar

```
RESULT B<n> PASS|FAIL <key>=<value> ... next=<B<n+1>|STOP|DONE> ms=<n>
RESULT B<n> FAIL code=<CODE> <key>=<value> next=<B<rollback>|STOP> ms=<n>
```

Error codes (closed set, model learns six words, not free text):
`PRECONDITION` (assumption wrong), `NOT_FOUND`, `PERMISSION`, `TIMEOUT`,
`NATIVE_EXIT` (with `exit=<n>`), `ASSERT` (measured value != expected),
`UNKNOWN`. A FAIL without a code is a compiler bug.

## Output discipline

- Count first, sample second: `count=132` plus at most 5 names.
- Cap every listing: `Select-Object -First 20`, `-Tail 30`, `-TotalCount`.
- Native output: capture to a variable or temp file, then print the tail.
  Piping `npm test 2>&1 | Select-Object -Last 30` loses nothing, but in
  Windows PowerShell 5.1 redirected stderr arrives as ErrorRecord objects;
  print `$_` via `Out-String` or capture with `cmd /c "... 2>&1"` when the
  exact text matters. Exit code is captured immediately either way.
- `Write-Output` for RESULT and findings (capturable). Never `Write-Host`
  for anything the model must read.
- JSON for machine state: `ConvertTo-Json -Compress -Depth 4`. Ledger lines
  are JSONL appended by the harness, never typed by the model.

## Paths, files, encoding

- `-LiteralPath` for anything user-named (brackets and wildcards in folder
  names are real). `Join-Path` to build paths, never string concat with `\`.
- Workspace guard before write/delete: resolve the target, assert it starts
  with the resolved workspace root plus a directory separator.
- Encoding trap: Windows PowerShell 5.1 `Set-Content` defaults to ANSI and
  `-Encoding utf8` writes a BOM; PowerShell 7 defaults to utf8NoBOM. For
  surgical text edits prefer `[System.IO.File]::ReadAllText` /
  `WriteAllText` with an explicit `UTF8Encoding($false)`, and verify with a
  hash or a re-read count in the same block. Preserve the file's newline
  style when the project cares (check `git diff --stat` in VERIFY).
- Atomic write for config files: write `file.tmp`, then
  `Move-Item -LiteralPath $tmp -Destination $file -Force`. A crash mid-write
  leaves the original intact.
- Hash to prove identity: `(Get-FileHash -LiteralPath $f).Hash`. Backup is
  not done until backup hash equals source hash.

## Idempotency

- EXECUTE blocks check desired state first: if already applied, print
  `RESULT B<n> PASS changed=0 already=1` and exit 0. Re-running a plan
  after a crash must converge, not double-apply.
- Check-then-act: `if (-not (Test-Path ...)) { New-Item ... }`,
  `Get-Service` before `Start-Service`, version probe before install.
- Retries: only for transient classes (network, locked file), capped at 2,
  with a sleep. Never retry `ASSERT` or `PRECONDITION` unchanged.

## Searching and inventory (fast on weak machines)

- Filter at the source: `Get-ChildItem -Recurse -File -Filter *.js` beats
  piping everything into `Where-Object`. Exclude `node_modules` and `.git`
  by path match before counting.
- `Select-String -SimpleMatch` for literal text (faster, no regex escapes).
  Print `Filename:LineNumber` only; never the matched line when the pattern
  can match a secret value.
- Big trees: count with `Measure-Object`, sample with `-First`. Never load
  a whole log or file into a variable just to count lines; stream it.

## Parallelism and jobs

- Default is sequential. Parallel only independent read-only CHECK/AUDIT
  blocks, throttle 2-4 on a weak machine; each runspace costs RAM the 8B
  model also needs.
- `ForEach-Object -Parallel` is PowerShell 7 only. `Start-Job` spawns a
  whole process (slow start, ~50-100 MB each); `Start-ThreadJob` is lighter
  but needs the ThreadJob module (built into PS 7, Gallery on 5.1).
- Every block declares `TimeoutSec`. The harness kills and reports
  `code=TIMEOUT`; a block that hangs silently is worse than a block that
  fails loudly.

## PSScriptAnalyzer gate (when available)

If `Get-Module -ListAvailable PSScriptAnalyzer` finds it, add one AUDIT
block over generated `.ps1` files and report counts only:

```powershell
$issues = @(Invoke-ScriptAnalyzer -Path $Root -Recurse -Severity Error,Warning)
Write-Output "RESULT B<n> PASS analyzerIssues=$($issues.Count)"
```

Rules that catch real generated-code bugs: `PSAvoidUsingInvokeExpression`,
`PSAvoidUsingCmdletAliases` (full cmdlet names, always),
`PSAvoidUsingEmptyCatchBlock`, `PSAvoidGlobalVars`,
`PSUseDeclaredVarsMoreThanAssignments`, `PSAvoidUsingWMICmdlet`
(use `Get-CimInstance`), `PSUseShouldProcessForStateChangingFunctions`.
Style-only rules (indentation, brace placement) do not block execution.

## Remoting

- Localhost by default. No `Invoke-Command` to other machines, no CredSSP,
  no `AllowUnencryptedAuthentication`, unless the human named the target.
- A block that sends data over the network is `Risk: destructive` class for
  confirmation purposes, even if it only reads remotely.

## More compiler rules (from PSScriptAnalyzer + field practice)

- Parse before execute: the compiler AST-parses every generated block
  (`[System.Management.Automation.Language.Parser]::ParseInput`) and
  rejects syntax errors before any side effect. Analyzer compatibility
  rules (`PSUseCompatibleSyntax` targeting 5.1 + 7.0) must be explicitly
  enabled in settings or they silently check nothing.
- Exit code contract: `exit 0` on PASS, `exit 1` otherwise, emitted once
  at the outermost layer after the RESULT line. The harness reads both.
- Native stderr on 5.1: `2>&1` wraps lines as ErrorRecords and can throw
  under Stop even on success. Redirect `2> $errFile`, read the file only
  on failure. Same pattern is safe on 7.
- Non-ASCII `.ps1` files need UTF-8 **with BOM** or 5.1 reads them as ANSI
  (mojibake). Data files for other tools stay BOM-less via
  `[IO.File]::WriteAllText` with `UTF8Encoding($false)`.
- No `$array += $item` or `$string +=` in loops (O(n^2) copies). Use
  `List[object]`, whole-loop assignment, or `-join`.
- `-WhatIf` does not reach native exes or raw .NET calls. Preview blocks
  guard those manually, or the preview mutates for real.
- Analyzer runs at compile time, never imported inside a runtime block.
