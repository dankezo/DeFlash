# Example 04 - "upgrade Node to the latest LTS"

Plan: upgrade-node  Template: deflash-1/upgrade  Executor: 8B-local  Requires: PS5.1+
Intent: Node on latest LTS, project tests still green.
Scope in: Node installation via winget only
Scope out: project dependencies, PATH edits by hand
Validation: node --version shows new LTS and npm test exits 0
Non-scope: no nvm migration, no dependency updates
STOP if: winget missing or current version already latest LTS
Ladder: stopped at rung 3 (native Windows feature: winget)
Risk tier: full
skipped: AUDIT - one tool, version check covers it; add when multiple runtimes

### B1 CHECK - current version and winget present
- Precondition: none
- Risk: read-only
- Allowed: node, winget
- TimeoutSec: 60
- Pass: both versions printed
- Fail -> STOP code=PRECONDITION
```powershell
$ErrorActionPreference = 'Continue'
$node = (node --version) 2>$null; $nodeExit = $LASTEXITCODE
$winget = (winget --version) 2>$null; $wingetExit = $LASTEXITCODE
if ($wingetExit -ne 0) {
    Write-Output 'RESULT B1 FAIL code=PRECONDITION winget=missing next=STOP ms=0'; exit 1
}
Write-Output "RESULT B1 PASS node=$node winget=$winget next=B2 ms=0"
```
- Expected output: `RESULT B1 PASS node=v20.11.0 winget=v1.7.0 next=B2 ms=0`
- Next: B2 on pass

### B2 BACKUP - record exact current version for rollback
- Precondition: B1 PASS
- Risk: write
- Allowed: node, Set-Content, New-Item
- TimeoutSec: 60
- Pass: version file written
- Fail -> STOP, upgrade nothing
```powershell
$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Path '.plan-ledger' -Force | Out-Null
$node = (node --version) 2>$null
Set-Content -LiteralPath '.plan-ledger\upgrade-node-from.txt' -Value $node -Encoding UTF8
Write-Output "RESULT B2 PASS from=$node changed=1 partial=0 next=B3 ms=0"
```
- Expected output: `RESULT B2 PASS from=v20.11.0 changed=1 partial=0 next=B3 ms=0`
- Next: B3 on pass

### B3 EXECUTE - winget upgrade, non-interactive
- Precondition: B2 PASS
- Risk: write
- Allowed: winget, Select-Object
- TimeoutSec: 600
- Pass: winget exit 0
- Fail -> B6 rollback
```powershell
$ErrorActionPreference = 'Continue'
$out = winget upgrade --id OpenJS.NodeJS.LTS --silent `
    --accept-package-agreements --accept-source-agreements 2>&1 | Select-Object -Last 20
$code = $LASTEXITCODE
$out | ForEach-Object { Write-Output $_ }
if ($code -eq 0) { Write-Output 'RESULT B3 PASS upgraded=1 changed=1 partial=0 next=B4 ms=0' }
else { Write-Output "RESULT B3 FAIL code=NATIVE_EXIT exit=$code changed=0 partial=1 next=B6 ms=0" }
```
- Expected output: winget tail, then RESULT B3 PASS
- Next: B4 on pass

### B4 TEST - project still green on new runtime
- Precondition: B3 PASS
- Risk: read-only
- Allowed: npm, Select-Object
- TimeoutSec: 300
- Pass: exit 0
- Fail -> B6 rollback
```powershell
$ErrorActionPreference = 'Continue'
$out = npm test 2>&1 | Select-Object -Last 30
$code = $LASTEXITCODE
$out | ForEach-Object { Write-Output $_ }
if ($code -eq 0) { Write-Output 'RESULT B4 PASS tests=green exit=0 next=B5 ms=0' }
else { Write-Output "RESULT B4 FAIL code=NATIVE_EXIT exit=$code next=B6 ms=0" }
```
- Expected output: green tail, then RESULT B4 PASS
- Next: B5 on pass

### B5 VERIFY - fresh version check
- Precondition: B4 PASS
- Risk: read-only
- Allowed: node, Get-Content
- TimeoutSec: 60
- Pass: version differs from recorded old version
- Fail -> B6 rollback
```powershell
$ErrorActionPreference = 'Stop'
$now = (node --version) 2>$null
$from = (Get-Content -LiteralPath '.plan-ledger\upgrade-node-from.txt' -Raw).Trim()
if ($now -ne $from) { Write-Output "RESULT B5 PASS from=$from to=$now next=DONE ms=0" }
else { Write-Output "RESULT B5 FAIL code=ASSERT version=$now unchanged=1 next=B6 ms=0" }
```
- Expected output: `RESULT B5 PASS from=v20.11.0 to=v22.11.0 next=DONE ms=0`
- Next: DONE

### B6 ROLLBACK - reinstall recorded version
- Precondition: any FAIL after B2
- Risk: write
- Allowed: winget, Get-Content, Select-Object
- TimeoutSec: 600
- Pass: winget exit 0 on pinned old version
- Fail -> STOP, escalate with RESULT lines
```powershell
$ErrorActionPreference = 'Continue'
$from = (Get-Content -LiteralPath '.plan-ledger\upgrade-node-from.txt' -Raw).Trim().TrimStart('v')
$out = winget install --id OpenJS.NodeJS.LTS --version $from --silent `
    --accept-package-agreements --accept-source-agreements 2>&1 | Select-Object -Last 20
$code = $LASTEXITCODE
$out | ForEach-Object { Write-Output $_ }
if ($code -eq 0) { Write-Output "RESULT B6 PASS restored=$from changed=1 partial=0 next=STOP ms=0" }
else { Write-Output "RESULT B6 FAIL code=NATIVE_EXIT exit=$code changed=0 partial=1 next=STOP ms=0" }
```
- Expected output: winget tail, then RESULT B6 PASS
- Next: STOP, report
