# Changelog

All notable changes to DeFlash are documented here.
Format: [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).
Versioning: [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.1.0] - 2026-12-30

### Added
- DeFlash ladder (rung 0 YAGNI to rung 6 minimum block) applied to process.
- Agent skill `skills/deflash/SKILL.md`: workflow, 7-stage pipeline,
  RESULT grammar, token budgets, conflict-resolution table, risk tiers.
- PowerShell module `src/DeFlash` (PS5.1+): `New-DeFlashPlan`,
  `Test-DeFlashPlan`, `Write-DeFlashResult`, `Add-DeFlashLedger`,
  `Get-DeFlashLadder`.
- Four example plans: check, fix, clean, upgrade.
- Pester tests (Windows CI), Python validator + benchmark (anywhere).
- PSScriptAnalyzer settings, EditorConfig, gitattributes (CRLF for
  PowerShell), issue/PR templates, architecture doc + 4 ADRs.
