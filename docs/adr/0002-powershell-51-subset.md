# ADR-0002: PowerShell 5.1 compatible subset

Status: accepted (2026-12-30)

## Context
Windows ships PowerShell 5.1 by default; PowerShell 7 is opt-in.
Blocks that assume PS7 fail on a stock machine - exactly where a small
local model is most likely to be the only help available.

## Decision
All block code and the module target the 5.1 subset unless the plan
header declares `Requires: PS7`. Known traps are documented in
references/powershell-idioms.md (encoding defaults, $LASTEXITCODE never
throwing, no ternary/null-coalescing operators).

## Consequences
Slightly more verbose code; runs everywhere Windows runs. CI tests on
windows-latest with both 5.1 (powershell) semantics in mind and pwsh.
