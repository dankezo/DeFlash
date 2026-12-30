# DeFlash - compile vague prompts into small, verifiable PowerShell blocks.
# PowerShell 5.1 compatible subset. Full cmdlet names, no Invoke-Expression.

$script:DeFlashStages = @('CHECK','AUDIT','BACKUP','EXECUTE','TEST','VERIFY','ROLLBACK')
$script:DeFlashErrorCodes = @('PRECONDITION','NOT_FOUND','PERMISSION','TIMEOUT','NATIVE_EXIT','ASSERT','UNKNOWN')

function Get-DeFlashLadder {
    <#
    .SYNOPSIS
    Returns the DeFlash ladder: stop at the first rung that solves the task.
    .DESCRIPTION
    Laziness as a feature. Before writing any block, walk the rungs top to
    bottom and stop at the first one that works. The ladder never removes
    validation, security checks, backups, or verification.
    .EXAMPLE
    Get-DeFlashLadder
    .EXAMPLE
    Get-DeFlashLadder -AsText
    #>
    [CmdletBinding()]
    param([switch]$AsText)

    $rungs = @(
        [pscustomobject]@{ Rung = 0; Question = 'Does this task need to exist at all?'; StopWhen = 'Outcome already true, or nobody needs it (YAGNI).' }
        [pscustomobject]@{ Rung = 1; Question = 'Is there an existing script, block, or plan for it?'; StopWhen = 'Reuse it unchanged; record the path.' }
        [pscustomobject]@{ Rung = 2; Question = 'Does a built-in cmdlet already do it?'; StopWhen = 'One cmdlet with capped output beats new code.' }
        [pscustomobject]@{ Rung = 3; Question = 'Does a native Windows feature do it?'; StopWhen = 'winget, robocopy, schtasks, Event Log, Defender cmdlets.' }
        [pscustomobject]@{ Rung = 4; Question = 'Does an already-installed module do it?'; StopWhen = 'Never install a dependency mid-block.' }
        [pscustomobject]@{ Rung = 5; Question = 'Can one line do it?'; StopWhen = 'One line plus a RESULT line is a complete block.' }
        [pscustomobject]@{ Rung = 6; Question = 'Write the minimum block.'; StopWhen = 'Smallest write, idempotent, verified, rollback ready.' }
    )
    if ($AsText) {
        foreach ($r in $rungs) { '{0}. {1} Stop: {2}' -f $r.Rung, $r.Question, $r.StopWhen }
    } else {
        $rungs
    }
}

function Write-DeFlashResult {
    <#
    .SYNOPSIS
    Emits one RESULT line in the DeFlash grammar.
    .DESCRIPTION
    Grammar:
      RESULT B<n> PASS <key>=<value> ... next=<B<n+1>|DONE> ms=<elapsed>
      RESULT B<n> FAIL code=<CODE> <key>=<value> next=<B<rollback>|STOP> ms=<n>
      RESULT B<n> BLOCKED code=<CODE> <evidence> next=STOP ms=<n>
      RESULT B<n> NEEDS_CONTEXT <missing fact> next=STOP ms=<n>
    This is the only line a small executor model must parse.
    .EXAMPLE
    Write-DeFlashResult -Block 1 -State PASS -Next B2 -Data @{ files = 132 }
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][int]$Block,
        [Parameter(Mandatory = $true)]
        [ValidateSet('PASS','FAIL','BLOCKED','NEEDS_CONTEXT')][string]$State,
        [string]$Code,
        [hashtable]$Data = @{},
        [string]$Next = 'DONE',
        [int]$ElapsedMs = 0,
        [switch]$Changed,
        [switch]$Partial
    )
    if (($State -eq 'FAIL' -or $State -eq 'BLOCKED') -and -not $Code) {
        throw "State $State requires -Code (one of: $($script:DeFlashErrorCodes -join ', '))."
    }
    if ($Code -and $script:DeFlashErrorCodes -notcontains $Code) {
        throw "Unknown error code '$Code'. Closed set: $($script:DeFlashErrorCodes -join ', ')."
    }
    $parts = @('RESULT', "B$Block", $State)
    if ($Code) { $parts += "code=$Code" }
    foreach ($key in ($Data.Keys | Sort-Object)) {
        $value = [string]$Data[$key] -replace '\s+', '_'
        $parts += "$key=$value"
    }
    if ($Changed -or $Partial) {
        $parts += 'changed={0}' -f ([int][bool]$Changed)
        $parts += 'partial={0}' -f ([int][bool]$Partial)
    }
    $parts += "next=$Next"
    $parts += "ms=$ElapsedMs"
    $parts -join ' '
}

function Add-DeFlashLedger {
    <#
    .SYNOPSIS
    Appends one JSONL entry to the plan ledger.
    .DESCRIPTION
    The ledger is the resume point after any interruption: recovery reads
    plan header + ledger + next block, never the whole conversation.
    Written by the harness, never typed by the model. No secrets, ever.
    .EXAMPLE
    Add-DeFlashLedger -Path .\.plan-ledger\fix.jsonl -Block 3 -State PASS -Next B4
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][int]$Block,
        [Parameter(Mandatory = $true)]
        [ValidateSet('PASS','FAIL','BLOCKED','NEEDS_CONTEXT')][string]$State,
        [string]$Code = '',
        [string]$Next = '',
        [hashtable]$Data = @{}
    )
    $dir = Split-Path -Parent $Path
    if ($dir -and -not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
    $entry = [ordered]@{
        ts    = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
        block = $Block
        state = $State
        code  = $Code
        next  = $Next
        data  = $Data
    }
    $json = $entry | ConvertTo-Json -Compress -Depth 4
    Add-Content -LiteralPath $Path -Value $json -Encoding UTF8
    $json
}

function New-DeFlashPlan {
    <#
    .SYNOPSIS
    Generates a DeFlash plan skeleton (header + stage blocks) from a template.
    .DESCRIPTION
    Templates: check (read-only), fix (baseline test, backup, execute,
    verify, rollback), clean (audit, dry-run, confirm, execute, verify),
    upgrade (check, backup, execute, verify, rollback).
    The Ready gate applies: Validation, ScopeIn and NonScope are mandatory.
    Fill each block body, then run Test-DeFlashPlan before executing.
    .EXAMPLE
    New-DeFlashPlan -Name fix-tests -Template fix -Intent 'Tests green again' `
        -ScopeIn 'src\parser.ps1' -NonScope 'No API changes' `
        -Validation 'npm test exits 0' | Set-Content plan.md -Encoding UTF8
    #>
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)]
        [ValidateSet('check','fix','clean','upgrade')][string]$Template,
        [Parameter(Mandatory = $true)][string]$Intent,
        [Parameter(Mandatory = $true)][string]$ScopeIn,
        [string]$ScopeOut = 'Everything not in Scope in',
        [Parameter(Mandatory = $true)][string]$NonScope,
        [Parameter(Mandatory = $true)][string]$Validation,
        [string]$StopIf = 'Baseline is dirty or a precondition fact is false',
        [int]$LadderRung = 6
    )
    if (-not $PSCmdlet.ShouldProcess($Name, 'Generate DeFlash plan skeleton')) { return }
    $stageMap = @{
        check   = @('CHECK','AUDIT','TEST','VERIFY')
        fix     = @('CHECK','TEST','BACKUP','EXECUTE','TEST','VERIFY','ROLLBACK')
        clean   = @('CHECK','AUDIT','BACKUP','EXECUTE','VERIFY','ROLLBACK')
        upgrade = @('CHECK','BACKUP','EXECUTE','TEST','VERIFY','ROLLBACK')
    }
    $stages = $stageMap[$Template]
    $lines = @(
        "# Plan: $Name"
        ''
        "Plan: $Name  Template: deflash-1/$Template  Executor: 8B-local  Requires: PS5.1+"
        "Intent: $Intent"
        "Scope in: $ScopeIn"
        "Scope out: $ScopeOut"
        "Validation: $Validation"
        "Non-scope: $NonScope"
        "STOP if: $StopIf"
        "Ladder: stopped at rung $LadderRung (see Get-DeFlashLadder)"
        ''
    )
    for ($i = 0; $i -lt $stages.Count; $i++) {
        $n = $i + 1
        $stage = $stages[$i]
        $risk = 'read-only'
        if ($stage -eq 'EXECUTE' -or $stage -eq 'ROLLBACK') { $risk = 'write' }
        if ($stage -eq 'BACKUP') { $risk = 'write' }
        $next = 'DONE'
        if ($i -lt $stages.Count - 1) { $next = 'B{0}' -f ($n + 1) }
        $lines += "### B$n $stage - fill in one-line purpose"
        $lines += "- Precondition: previous block PASS"
        $lines += "- Risk: $risk"
        $lines += "- Allowed: fill in cmdlet list"
        $lines += "- TimeoutSec: 120"
        $lines += "- Pass: measurable criterion, exit 0"
        $lines += "- Fail -> STOP, report RESULT line"
        $lines += '```powershell'
        $lines += "`$ErrorActionPreference = 'Stop'"
        $lines += "# fill in smallest commands; cap output (Select-Object -First 20)"
        $lines += "Write-Output `"RESULT B$n PASS next=$next ms=0`""
        $lines += '```'
        $lines += "- Expected output: RESULT B$n PASS ..."
        $lines += "- Next: $next on pass"
        $lines += ''
    }
    $lines -join "`n"
}

function Test-DeFlashPlan {
    <#
    .SYNOPSIS
    Compiler lint for a DeFlash plan. Returns issue objects; empty = clean.
    .DESCRIPTION
    Catches plan defects at compile time instead of on the weak executor:
    placeholders, missing Ready-gate fields, a write with no BACKUP or
    ROLLBACK, unbounded output, interactive prompts, Invoke-Expression,
    secret-shaped strings, malformed RESULT lines, unknown stages.
    .EXAMPLE
    Test-DeFlashPlan -Path .\plan.md
    .EXAMPLE
    Get-Content .\plan.md -Raw | Test-DeFlashPlan
    #>
    [CmdletBinding(DefaultParameterSetName = 'Path')]
    param(
        [Parameter(Mandatory = $true, ParameterSetName = 'Path')][string]$Path,
        [Parameter(Mandatory = $true, ParameterSetName = 'Text', ValueFromPipeline = $true)][string]$Text
    )
    process {
        if ($PSCmdlet.ParameterSetName -eq 'Path') {
            $Text = [System.IO.File]::ReadAllText((Resolve-Path -LiteralPath $Path).Path)
        }
        $issues = @()
        function Add-Issue($Rule, $Message) {
            $script:issues += [pscustomobject]@{ Rule = $Rule; Message = $Message }
        }
        $script:issues = @()

        foreach ($field in @('Intent:','Scope in:','Validation:','Non-scope:','STOP if:')) {
            if ($Text -notmatch [regex]::Escape($field)) {
                Add-Issue 'ready-gate' "Missing plan header field '$field'."
            }
        }
        if ($Text -match '\b(TBD|TODO|fill in|as appropriate)\b') {
            Add-Issue 'placeholder' 'Placeholder text found; compile it away before executing.'
        }
        if ($Text -match 'Invoke-Expression|\biex\b') {
            Add-Issue 'no-iex' 'Invoke-Expression is banned in blocks.'
        }
        if ($Text -match 'Read-Host|Get-Credential|\bpause\b') {
            Add-Issue 'interactive' 'Interactive prompt found; blocks run non-interactively.'
        }
        if ($Text -match '(?i)(api[_-]?key|secret|password|token)\s*[:=]\s*[''"][^''"]{8,}') {
            Add-Issue 'secret-shaped' 'Secret-shaped string found; reference a vault/env name instead.'
        }
        $stagesFound = @([regex]::Matches($Text, '(?m)^### B\d+ ([A-Z_]+)') |
            ForEach-Object { $_.Groups[1].Value })
        if ($stagesFound.Count -eq 0) {
            Add-Issue 'no-blocks' 'No blocks found (expected ### B<n> <STAGE> headings).'
        }
        foreach ($s in $stagesFound) {
            if ($script:DeFlashStages -notcontains $s) {
                Add-Issue 'unknown-stage' "Unknown stage '$s'."
            }
        }
        $hasWrite = $stagesFound -contains 'EXECUTE'
        if ($hasWrite -and $stagesFound -notcontains 'BACKUP') {
            Add-Issue 'write-no-backup' 'EXECUTE without a BACKUP block.'
        }
        if ($hasWrite -and $stagesFound -notcontains 'ROLLBACK') {
            Add-Issue 'write-no-rollback' 'EXECUTE without a ROLLBACK block written before it runs.'
        }
        if ($Text -match 'Get-ChildItem[^\n]*-Recurse' -and
            $Text -notmatch 'Select-Object -First|Measure-Object|\.Count') {
            Add-Issue 'unbounded-output' 'Recursive listing without a cap or count.'
        }
        foreach ($m in [regex]::Matches($Text, 'RESULT B\d+ ([A-Z_]+)')) {
            if (@('PASS','FAIL','BLOCKED','NEEDS_CONTEXT') -notcontains $m.Groups[1].Value) {
                Add-Issue 'result-grammar' "RESULT state '$($m.Groups[1].Value)' is not in the closed set."
            }
        }
        foreach ($required in @('Precondition:','Risk:','Allowed:','TimeoutSec:','Pass:','Fail ->')) {
            if ($stagesFound.Count -gt 0 -and $Text -notmatch [regex]::Escape($required)) {
                Add-Issue 'block-schema' "Block schema field '$required' missing."
            }
        }
        $script:issues
    }
}

Export-ModuleMember -Function @(
    'Get-DeFlashLadder',
    'Write-DeFlashResult',
    'Add-DeFlashLedger',
    'New-DeFlashPlan',
    'Test-DeFlashPlan'
)
