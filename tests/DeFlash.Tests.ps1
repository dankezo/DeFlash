# Pester 5 tests for the DeFlash module. Run on Windows CI:
#   Invoke-Pester -Path .\tests -Output Detailed
BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\src\DeFlash\DeFlash.psd1') -Force
}

Describe 'Get-DeFlashLadder' {
    It 'returns 7 rungs, 0 to 6' {
        $ladder = @(Get-DeFlashLadder)
        $ladder.Count | Should -Be 7
        $ladder[0].Rung | Should -Be 0
        $ladder[6].Rung | Should -Be 6
    }
    It 'renders as text' {
        (Get-DeFlashLadder -AsText) -join "`n" | Should -Match 'YAGNI'
    }
}

Describe 'Write-DeFlashResult' {
    It 'emits a PASS line in grammar' {
        Write-DeFlashResult -Block 1 -State PASS -Next B2 -Data @{ files = 132 } |
            Should -Be 'RESULT B1 PASS files=132 next=B2 ms=0'
    }
    It 'emits FAIL with closed-set code' {
        Write-DeFlashResult -Block 2 -State FAIL -Code NATIVE_EXIT -Next B7 `
            -Data @{ exit = 1 } |
            Should -Match '^RESULT B2 FAIL code=NATIVE_EXIT exit=1 next=B7 ms=0$'
    }
    It 'rejects FAIL without a code' {
        { Write-DeFlashResult -Block 2 -State FAIL } | Should -Throw
    }
    It 'rejects unknown codes' {
        { Write-DeFlashResult -Block 2 -State FAIL -Code WHATEVER } | Should -Throw
    }
    It 'adds changed/partial for mutating blocks' {
        Write-DeFlashResult -Block 4 -State PASS -Next B5 -Changed |
            Should -Match 'changed=1 partial=0'
    }
}

Describe 'Add-DeFlashLedger' {
    It 'appends valid JSONL and creates the folder' {
        $path = Join-Path $TestDrive '.plan-ledger\fix.jsonl'
        Add-DeFlashLedger -Path $path -Block 1 -State PASS -Next B2 | Out-Null
        Add-DeFlashLedger -Path $path -Block 2 -State FAIL -Code ASSERT -Next STOP | Out-Null
        $lines = @(Get-Content -LiteralPath $path)
        $lines.Count | Should -Be 2
        ($lines[0] | ConvertFrom-Json).state | Should -Be 'PASS'
        ($lines[1] | ConvertFrom-Json).code | Should -Be 'ASSERT'
    }
}

Describe 'New-DeFlashPlan' {
    It 'generates a fix plan with backup before execute and rollback' {
        $plan = New-DeFlashPlan -Name fix-x -Template fix -Intent 'green' `
            -ScopeIn 'src\x.ps1' -NonScope 'no API change' `
            -Validation 'npm test exits 0'
        $plan | Should -Match 'Intent: green'
        $plan.IndexOf('BACKUP') | Should -BeLessThan $plan.IndexOf('EXECUTE')
        $plan | Should -Match 'ROLLBACK'
    }
    It 'enforces the Ready gate (mandatory Validation)' {
        { New-DeFlashPlan -Name x -Template check -Intent 'i' `
            -ScopeIn 's' -NonScope 'n' } | Should -Throw
    }
}

Describe 'Test-DeFlashPlan' {
    It 'accepts every shipped example' {
        Get-ChildItem (Join-Path $PSScriptRoot '..\examples') -Filter *.md |
            ForEach-Object {
                @(Test-DeFlashPlan -Path $_.FullName).Count | Should -Be 0
            }
    }
    It 'flags placeholders' {
        $bad = "Intent: x`nScope in: y`nValidation: z`nNon-scope: n`nSTOP if: s`n" +
               "### B1 CHECK - TBD`n- Precondition: none`n- Risk: read-only`n" +
               "- Allowed: Test-Path`n- TimeoutSec: 60`n- Pass: ok`n- Fail -> STOP"
        @(Test-DeFlashPlan -Text $bad | Where-Object Rule -eq 'placeholder').Count |
            Should -BeGreaterThan 0
    }
    It 'flags a write without backup or rollback' {
        $bad = "Intent: x`nScope in: y`nValidation: z`nNon-scope: n`nSTOP if: s`n" +
               "### B1 EXECUTE - write`n- Precondition: none`n- Risk: write`n" +
               "- Allowed: Set-Content`n- TimeoutSec: 60`n- Pass: ok`n- Fail -> STOP"
        $rules = @(Test-DeFlashPlan -Text $bad).Rule
        $rules | Should -Contain 'write-no-backup'
        $rules | Should -Contain 'write-no-rollback'
    }
    It 'flags secret-shaped strings' {
        $bad = "Intent: x`nScope in: y`nValidation: z`nNon-scope: n`nSTOP if: s`n" +
               "### B1 CHECK - c`n- Precondition: none`n- Risk: read-only`n" +
               "- Allowed: Test-Path`n- TimeoutSec: 60`n- Pass: ok`n- Fail -> STOP`n" +
               "api_key = 'not-a-real-key-1234'"
        @(Test-DeFlashPlan -Text $bad | Where-Object Rule -eq 'secret-shaped').Count |
            Should -BeGreaterThan 0
    }
}
