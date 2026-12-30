@{
    RootModule        = 'DeFlash.psm1'
    ModuleVersion     = '0.1.0'
    GUID              = 'b7e2c9a4-3f1d-4c8e-9a2b-5d6e7f8a9b0c'
    Author            = 'Danny Phan'
    CompanyName       = 'dankezo'
    Copyright         = '(c) 2026 Danny Phan. MIT License.'
    Description       = 'Compile vague prompts into small, verifiable PowerShell blocks for small local models. Ladder first (do less), pipeline second (do it safely), one RESULT line per block.'
    PowerShellVersion = '5.1'
    FunctionsToExport = @(
        'Get-DeFlashLadder',
        'Write-DeFlashResult',
        'Add-DeFlashLedger',
        'New-DeFlashPlan',
        'Test-DeFlashPlan'
    )
    CmdletsToExport   = @()
    VariablesToExport = @()
    AliasesToExport   = @()
    PrivateData       = @{
        PSData = @{
            Tags         = @('agent', 'powershell', 'plan', 'small-model', 'verification', 'yagni')
            LicenseUri   = 'https://github.com/dankezo/DeFlash/blob/main/LICENSE'
            ProjectUri   = 'https://github.com/dankezo/DeFlash'
            ReleaseNotes = '0.1.0 - first public release: ladder, plan compiler lint, RESULT grammar, JSONL ledger.'
        }
    }
}
