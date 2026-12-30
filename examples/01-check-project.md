# Example 01 - "check whether this project still runs"

Plan: check-project  Template: deflash-1/check  Executor: 8B-local  Requires: PS5.1+
Intent: Know if the project runs, change nothing.
Scope in: read-only under D:\work\my-project
Scope out: any write; fixing is a separate plan
Validation: test command exit code reported with last 30 lines
Non-scope: no fixes, no installs
STOP if: project folder or runtime missing
Ladder: stopped at rung 2 (built-in cmdlets + project's own test command)
Risk tier: lite
skipped: AUDIT detail, BACKUP, ROLLBACK - read-only; add when a fix plan starts

### B1 CHECK - workspace and runtime exist
- Precondition: none
- Risk: read-only
- Allowed: Test-Path, node, git
- TimeoutSec: 60
- Pass: folder exists, node and git versions printed
- Fail -> STOP, report which piece is missing
```powershell
$ErrorActionPreference = 'Stop'
$Root = 'D:\work\my-project'
if (-not (Test-Path -LiteralPath $Root)) {
    Write-Output 'RESULT B1 FAIL code=NOT_FOUND root=missing next=STOP ms=0'; exit 1
}
$node = (node --version) 2>$null; $nodeExit = $LASTEXITCODE
$git = (git --version) 2>$null; $gitExit = $LASTEXITCODE
if ($nodeExit -ne 0 -or $gitExit -ne 0) {
    Write-Output "RESULT B1 FAIL code=PRECONDITION nodeExit=$nodeExit gitExit=$gitExit next=STOP ms=0"; exit 1
}
Write-Output "RESULT B1 PASS root=ok node=$node next=B2 ms=0"
```
- Expected output: `RESULT B1 PASS root=ok node=v20.11.0 next=B2 ms=0`
- Next: B2 on pass

### B2 TEST - project's own test command, tail only
- Precondition: B1 PASS
- Risk: read-only
- Allowed: Push-Location, Pop-Location, npm, Select-Object
- TimeoutSec: 300
- Pass: exit code 0
- Fail -> report tail, do not fix inside a check plan
```powershell
$ErrorActionPreference = 'Continue'
Push-Location -LiteralPath 'D:\work\my-project'
$out = npm test 2>&1 | Select-Object -Last 30
$code = $LASTEXITCODE
Pop-Location
$out | ForEach-Object { Write-Output $_ }
if ($code -eq 0) { Write-Output 'RESULT B2 PASS tests=green exit=0 next=DONE ms=0' }
else { Write-Output "RESULT B2 FAIL code=NATIVE_EXIT exit=$code next=STOP ms=0" }
```
- Expected output: up to 30 test lines, then one RESULT line
- Next: DONE
