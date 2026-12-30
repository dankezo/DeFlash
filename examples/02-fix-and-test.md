# Example 02 - "fix the failing parser test"

Plan: fix-parser  Template: deflash-1/fix  Executor: 8B-local  Requires: PS5.1+
Intent: Parser test green again with the smallest change.
Scope in: src\parser.ps1 only
Scope out: public API, other modules
Validation: npm test exits 0 and git diff touches only src\parser.ps1
Non-scope: no refactor, no new dependency
STOP if: baseline test run is green already (nothing to fix) or tree is dirty
Ladder: stopped at rung 6 (no existing script/cmdlet fixes project logic)
Risk tier: full
skipped: AUDIT - one known file; add when the failing surface is unknown

### B1 CHECK - clean tree, target fingerprint
- Precondition: none
- Risk: read-only
- Allowed: git, Get-FileHash, Test-Path
- TimeoutSec: 60
- Pass: tree clean, target exists, hash recorded
- Fail -> STOP code=PRECONDITION
```powershell
$ErrorActionPreference = 'Stop'
$dirty = @(git status --porcelain)
$hash = (Get-FileHash -LiteralPath 'src\parser.ps1' -Algorithm SHA256).Hash
if ($dirty.Count -gt 0) {
    Write-Output "RESULT B1 FAIL code=PRECONDITION dirty=$($dirty.Count) next=STOP ms=0"; exit 1
}
Write-Output "RESULT B1 PASS dirty=0 hash=$($hash.Substring(0,12)) next=B2 ms=0"
```
- Expected output: `RESULT B1 PASS dirty=0 hash=AB12CD34EF56 next=B2 ms=0`
- Next: B2 on pass

### B2 TEST - baseline must be red
- Precondition: B1 PASS
- Risk: read-only
- Allowed: npm, Select-Object
- TimeoutSec: 300
- Pass: test command exits non-zero (bug reproduced)
- Fail -> STOP, nothing to fix
```powershell
$ErrorActionPreference = 'Continue'
$out = npm test 2>&1 | Select-Object -Last 30
$code = $LASTEXITCODE
$out | ForEach-Object { Write-Output $_ }
if ($code -ne 0) { Write-Output "RESULT B2 PASS baseline=red exit=$code next=B3 ms=0" }
else { Write-Output 'RESULT B2 BLOCKED code=PRECONDITION baseline=green next=STOP ms=0' }
```
- Expected output: failing tail, then RESULT B2 PASS baseline=red
- Next: B3 on pass

### B3 BACKUP - copy target, verify hash
- Precondition: B2 PASS
- Risk: write
- Allowed: Copy-Item, Get-FileHash, New-Item, Join-Path
- TimeoutSec: 60
- Pass: backup hash equals source hash
- Fail -> STOP, do not execute
```powershell
$ErrorActionPreference = 'Stop'
$dir = Join-Path '.plan-ledger' 'backup-fix-parser'
New-Item -ItemType Directory -Path $dir -Force | Out-Null
Copy-Item -LiteralPath 'src\parser.ps1' -Destination (Join-Path $dir 'parser.ps1') -Force
$src = (Get-FileHash -LiteralPath 'src\parser.ps1').Hash
$bak = (Get-FileHash -LiteralPath (Join-Path $dir 'parser.ps1')).Hash
if ($src -ne $bak) {
    Write-Output 'RESULT B3 FAIL code=ASSERT backup=hash-mismatch next=STOP ms=0'; exit 1
}
Write-Output 'RESULT B3 PASS backup=ok changed=1 partial=0 next=B4 ms=0'
```
- Expected output: `RESULT B3 PASS backup=ok changed=1 partial=0 next=B4 ms=0`
- Next: B4 on pass

### B4 EXECUTE - smallest edit, atomic, idempotent
- Precondition: B3 PASS
- Risk: write
- Allowed: Join-Path
- TimeoutSec: 60
- Pass: exactly one replacement applied, or already applied
- Fail -> B7 rollback
```powershell
$ErrorActionPreference = 'Stop'
$path = 'src\parser.ps1'
$text = [System.IO.File]::ReadAllText($path)
$old = 'if ($count -gt 0)'
$new = 'if ($count -ge 0)'
if ($text.Contains($new)) {
    Write-Output 'RESULT B4 PASS changed=0 already=1 partial=0 next=B5 ms=0'; exit 0
}
if (-not $text.Contains($old)) {
    Write-Output 'RESULT B4 FAIL code=NOT_FOUND pattern=missing changed=0 partial=0 next=B7 ms=0'; exit 1
}
$tmp = "$path.tmp"
[System.IO.File]::WriteAllText($tmp, $text.Replace($old, $new), [System.Text.UTF8Encoding]::new($false))
Move-Item -LiteralPath $tmp -Destination $path -Force
Write-Output 'RESULT B4 PASS changed=1 partial=0 next=B5 ms=0'
```
- Expected output: `RESULT B4 PASS changed=1 partial=0 next=B5 ms=0`
- Next: B5 on pass

### B5 TEST - green now
- Precondition: B4 PASS
- Risk: read-only
- Allowed: npm, Select-Object
- TimeoutSec: 300
- Pass: exit 0
- Fail -> B7 rollback
```powershell
$ErrorActionPreference = 'Continue'
$out = npm test 2>&1 | Select-Object -Last 30
$code = $LASTEXITCODE
$out | ForEach-Object { Write-Output $_ }
if ($code -eq 0) { Write-Output 'RESULT B5 PASS tests=green exit=0 next=B6 ms=0' }
else { Write-Output "RESULT B5 FAIL code=NATIVE_EXIT exit=$code next=B7 ms=0" }
```
- Expected output: green tail, then RESULT B5 PASS
- Next: B6 on pass

### B6 VERIFY - scope check, fresh
- Precondition: B5 PASS
- Risk: read-only
- Allowed: git
- TimeoutSec: 60
- Pass: only src\parser.ps1 modified
- Fail -> B7 rollback
```powershell
$ErrorActionPreference = 'Stop'
$changed = @(git status --porcelain)
if ($changed.Count -eq 1 -and $changed[0] -match 'parser\.ps1') {
    Write-Output 'RESULT B6 PASS scope=clean changedFiles=1 next=DONE ms=0'
} else {
    Write-Output "RESULT B6 FAIL code=ASSERT changedFiles=$($changed.Count) next=B7 ms=0"
}
```
- Expected output: `RESULT B6 PASS scope=clean changedFiles=1 next=DONE ms=0`
- Next: DONE

### B7 ROLLBACK - replay backup manifest
- Precondition: any FAIL after B3
- Risk: write
- Allowed: Copy-Item, Join-Path
- TimeoutSec: 60
- Pass: target restored from backup
- Fail -> STOP, escalate with RESULT lines
```powershell
$ErrorActionPreference = 'Stop'
Copy-Item -LiteralPath (Join-Path '.plan-ledger\backup-fix-parser' 'parser.ps1') `
    -Destination 'src\parser.ps1' -Force
Write-Output 'RESULT B7 PASS restored=1 changed=1 partial=0 next=STOP ms=0'
```
- Expected output: `RESULT B7 PASS restored=1 changed=1 partial=0 next=STOP ms=0`
- Next: STOP, report
