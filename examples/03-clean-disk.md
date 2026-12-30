# Example 03 - "clean up disk space, downloads folder is huge"

Plan: clean-downloads  Template: deflash-1/clean  Executor: 8B-local  Requires: PS5.1+
Intent: Free space by removing old installers the user confirms.
Scope in: D:\Downloads\*.exe and *.msi older than 180 days
Scope out: documents, photos, anything outside D:\Downloads
Validation: freed bytes reported and folder size re-measured
Non-scope: no registry, no system folders, no Recycle Bin emptying
STOP if: dry-run count differs from confirmed count
Ladder: stopped at rung 5 (one pipeline, capped) after rung 3 check:
  native Storage Sense does not target this folder, recorded in AUDIT
Risk tier: full (destructive, so full gate even though code is one line)
skipped: nothing - destructive never skips dry-run/backup-manifest

### B1 CHECK - folder exists, free space baseline
- Precondition: none
- Risk: read-only
- Allowed: Test-Path, Get-PSDrive
- TimeoutSec: 60
- Pass: folder exists, free GB recorded
- Fail -> STOP
```powershell
$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath 'D:\Downloads')) {
    Write-Output 'RESULT B1 FAIL code=NOT_FOUND folder=missing next=STOP ms=0'; exit 1
}
$free = [math]::Round((Get-PSDrive -Name D).Free / 1GB, 1)
Write-Output "RESULT B1 PASS freeGB=$free next=B2 ms=0"
```
- Expected output: `RESULT B1 PASS freeGB=42.5 next=B2 ms=0`
- Next: B2 on pass

### B2 AUDIT - candidates in numbers, top 20 only
- Precondition: B1 PASS
- Risk: read-only
- Allowed: Get-ChildItem, Where-Object, Sort-Object, Select-Object, Measure-Object
- TimeoutSec: 120
- Pass: candidate count and total MB printed
- Fail -> STOP
```powershell
$ErrorActionPreference = 'Stop'
$cutoff = (Get-Date).AddDays(-180)
$items = @(Get-ChildItem -LiteralPath 'D:\Downloads' -File |
    Where-Object { ($_.Extension -eq '.exe' -or $_.Extension -eq '.msi') -and $_.LastWriteTime -lt $cutoff })
$mb = [math]::Round((($items | Measure-Object Length -Sum).Sum) / 1MB)
$items | Sort-Object Length -Descending | Select-Object -First 20 |
    ForEach-Object { Write-Output "$($_.Name) $([math]::Round($_.Length/1MB))MB" }
Write-Output "RESULT B2 PASS candidates=$($items.Count) totalMB=$mb next=B3 ms=0"
```
- Expected output: up to 20 lines, then RESULT B2 PASS candidates=14 totalMB=3200
- Next: B3 on pass

### B3 BACKUP - manifest, not copies (installers are re-downloadable)
- Precondition: B2 PASS and human confirmed the candidate count
- Risk: write
- Allowed: Get-ChildItem, Where-Object, Select-Object, Export-Csv, New-Item
- TimeoutSec: 60
- Pass: manifest written with one row per candidate
- Fail -> STOP, delete nothing
```powershell
$ErrorActionPreference = 'Stop'
$cutoff = (Get-Date).AddDays(-180)
$items = @(Get-ChildItem -LiteralPath 'D:\Downloads' -File |
    Where-Object { ($_.Extension -eq '.exe' -or $_.Extension -eq '.msi') -and $_.LastWriteTime -lt $cutoff })
New-Item -ItemType Directory -Path '.plan-ledger' -Force | Out-Null
$items | Select-Object FullName, Length, LastWriteTime |
    Export-Csv -LiteralPath '.plan-ledger\clean-downloads-manifest.csv' -NoTypeInformation -Encoding UTF8
Write-Output "RESULT B3 PASS manifestRows=$($items.Count) changed=1 partial=0 next=B4 ms=0"
```
- Expected output: `RESULT B3 PASS manifestRows=14 changed=1 partial=0 next=B4 ms=0`
- Next: B4 on pass

### B4 EXECUTE - delete exactly the manifest set
- Precondition: B3 PASS, human confirmation flag set by harness
- Risk: destructive
- Allowed: Import-Csv, Remove-Item, Test-Path
- TimeoutSec: 120
- Pass: every manifest path gone, nothing else touched
- Fail -> STOP, report partial count
```powershell
$ErrorActionPreference = 'Stop'
$rows = @(Import-Csv -LiteralPath '.plan-ledger\clean-downloads-manifest.csv')
$deleted = 0
foreach ($row in $rows) {
    if ($row.FullName -notlike 'D:\Downloads\*') { continue }
    if (Test-Path -LiteralPath $row.FullName) {
        Remove-Item -LiteralPath $row.FullName -Force
        $deleted++
    }
}
$partial = 0
if ($deleted -ne $rows.Count) { $partial = 1 }
Write-Output "RESULT B4 PASS deleted=$deleted of=$($rows.Count) changed=1 partial=$partial next=B5 ms=0"
```
- Expected output: `RESULT B4 PASS deleted=14 of=14 changed=1 partial=0 next=B5 ms=0`
- Next: B5 on pass

### B5 VERIFY - re-measure, fresh
- Precondition: B4 PASS partial=0
- Risk: read-only
- Allowed: Get-PSDrive, Import-Csv, Test-Path
- TimeoutSec: 60
- Pass: free GB increased, manifest paths all absent
- Fail -> STOP, report numbers
```powershell
$ErrorActionPreference = 'Stop'
$free = [math]::Round((Get-PSDrive -Name D).Free / 1GB, 1)
$rows = @(Import-Csv -LiteralPath '.plan-ledger\clean-downloads-manifest.csv')
$left = @($rows | Where-Object { Test-Path -LiteralPath $_.FullName }).Count
if ($left -eq 0) { Write-Output "RESULT B5 PASS freeGB=$free left=0 next=DONE ms=0" }
else { Write-Output "RESULT B5 FAIL code=ASSERT left=$left next=STOP ms=0" }
```
- Expected output: `RESULT B5 PASS freeGB=45.6 left=0 next=DONE ms=0`
- Next: DONE

### B6 ROLLBACK - manifest is the undo record
- Precondition: only if user asks to restore
- Risk: write
- Allowed: Import-Csv
- TimeoutSec: 60
- Pass: manifest listed for manual re-download
- Fail -> STOP
```powershell
$ErrorActionPreference = 'Stop'
$rows = @(Import-Csv -LiteralPath '.plan-ledger\clean-downloads-manifest.csv')
Write-Output "RESULT B6 PASS manifestRows=$($rows.Count) restore=manual-redownload changed=0 partial=0 next=STOP ms=0"
```
- Expected output: RESULT B6 PASS with manifest row count
- Next: STOP, report
