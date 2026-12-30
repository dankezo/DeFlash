# Contributing to DeFlash

DeFlash eats its own cooking: smallest change that solves it, proof
before "done".

## Workflow
1. Open an issue first for anything beyond a typo (spec in 3 lines:
   intent, scope, validation).
2. Fork, branch from `main` (`fix/...`, `feat/...`, `docs/...`).
3. TDD when there is logic: failing test first (Pester for the module,
   Python validator for plans/skill), then the minimum change.
4. Run both test suites locally if you can:
   - `python3 tests/test_deflash.py`
   - `Invoke-Pester -Path .\tests` (Windows / pwsh)
   - `Invoke-ScriptAnalyzer -Path .\src -Recurse -Settings .\PSScriptAnalyzerSettings.psd1`
5. Conventional Commits: `feat:`, `fix:`, `docs:`, `test:`, `ci:`,
   `refactor:`, `chore:`. One logical change per commit.
6. PR description: what, why, proof (test output), skipped/add-when.

## Rules that are not negotiable
- PowerShell stays in the 5.1 subset; full cmdlet names; no
  `Invoke-Expression`; no aliases in shipped code.
- No new dependency without an ADR. Built-in cmdlets first (ladder).
- Safety gates are never cut for brevity (see ADR-0004).
- Examples must pass `Test-DeFlashPlan` and the Python validator.
- No secrets in code, examples, or ledgers. Ever.
