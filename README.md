<p align="center"><img src="assets/banner.svg" alt="DeFlash - ladder first, pipeline second, one RESULT line" width="100%"></p>

<p align="center">
<a href="README.md"><b>English</b></a> ·
<a href="README.vi.md">Tiếng Việt</a> ·
<a href="README.zh-CN.md">简体中文</a> ·
<a href="README.ja.md">日本語</a> ·
<a href="README.es.md">Español</a>
</p>

[![CI](https://github.com/dankezo/DeFlash/actions/workflows/ci.yml/badge.svg)](https://github.com/dankezo/DeFlash/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![PowerShell 5.1+](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE.svg)](src/DeFlash/DeFlash.psd1)
[![Agent Skill](https://img.shields.io/badge/Agent_Skill-deflash-purple.svg)](skills/deflash/SKILL.md)

**Compile vague prompts into small, verifiable PowerShell blocks that a
small local model can execute one at a time - ladder first (do less),
pipeline second (do it safely), one RESULT line per block.**

A local 8B model once sat **1715 seconds** in prefill because a
3781-token prompt plus a whole source file were stuffed into it.
DeFlash is the structural fix: the shell does the heavy deterministic
work, the model reads one RESULT line and copies `NEXT=<id>`.

## Why

Small models are good at single tool calls (92-100% on Qwen3-8B) and
bad at chains (~25%) and error recovery (0-36%). So DeFlash removes
chaining and recovery from the model's job description:

- **Ladder before pipeline.** Rung 0 "does this need to exist?" to
  rung 6 "minimum block". Most tasks stop early: a built-in cmdlet, a
  native Windows feature (winget, robocopy), an existing script.
- **Pipeline scaled by risk.** CHECK / AUDIT / BACKUP / EXECUTE / TEST
  / VERIFY / ROLLBACK - lite tier is 1-2 blocks, destructive work
  always gets dry-run + backup + rollback. Safety is never cut.
- **One RESULT line.** `RESULT B4 PASS changed=1 partial=0 next=B5 ms=812`
  Closed states, closed error codes, next step named. Parsing is
  copying, not reasoning.
- **State on disk.** JSONL ledger + handoff note; resume after any
  interruption without replaying conversation history.

When rules collide (laziness vs workflow vs safety), priority is
fixed: **user intent + safety > ladder (how much) > pipeline (how)**.
See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) and ADR-0004.

## Measured context cost

`tests/benchmark.py`, tokens estimated as ceil(chars/4) on both sides.
Naive = whole plan as prose + 200 lines of raw tool output fed to the
model. DeFlash = plan header + one block + RESULT line.

| Example | Naive context | DeFlash / block | Ratio |
| --- | ---: | ---: | ---: |
| 01-check-project | 3,724 | 366 | 10.2x |
| 02-fix-and-test | 4,554 | 347 | 13.1x |
| 03-clean-disk | 4,556 | 415 | 11.0x |
| 04-upgrade-tool | 4,361 | 345 | 12.6x |
| **Total** | **17,195** | **1,474** | **11.7x** |

Skill core is ~3,472 tokens always loaded; references (~3,794) load
on demand only. Rerun `python3 tests/benchmark.py` to reproduce.

## Quickstart

### As an agent skill (Claude Code / Codex / any Agent Skills host)

```bash
git clone https://github.com/dankezo/DeFlash.git
cp -r DeFlash/skills/deflash ~/.claude/skills/deflash   # Claude Code
# Codex / other hosts: copy skills/deflash into your skills directory
```

Then ask in any language: *"clean up my Downloads folder"* - the agent
compiles a plan, walks the ladder, executes block by block.

### As a PowerShell module (5.1+)

```powershell
Import-Module .\src\DeFlash\DeFlash.psd1

Get-DeFlashLadder -AsText

New-DeFlashPlan -Name fix-parser -Template fix `
    -Intent 'Parser test green again' -ScopeIn 'src\parser.ps1' `
    -NonScope 'No API changes' -Validation 'npm test exits 0' |
    Set-Content plan.md -Encoding UTF8

Test-DeFlashPlan -Path .\plan.md   # compiler lint; empty = clean
```

## API

| Function | Does |
| --- | --- |
| `Get-DeFlashLadder [-AsText]` | The 7-rung ladder checklist |
| `New-DeFlashPlan` | Plan skeleton from template (check/fix/clean/upgrade); Ready gate enforced |
| `Test-DeFlashPlan` | Compiler lint: placeholders, write without backup/rollback, unbounded output, secret-shaped strings, RESULT grammar |
| `Write-DeFlashResult` | One RESULT line, closed states/codes |
| `Add-DeFlashLedger` | Append one JSONL ledger entry |

## Examples

- [01-check-project](examples/01-check-project.md) - lite tier, rung 2
- [02-fix-and-test](examples/02-fix-and-test.md) - full tier, TDD red->green
- [03-clean-disk](examples/03-clean-disk.md) - destructive, full gate, rung 5
- [04-upgrade-tool](examples/04-upgrade-tool.md) - rung 3 (winget)

## Tests

```bash
python3 tests/test_deflash.py     # anywhere: schema, skill, module surface
python3 tests/benchmark.py        # context-cost measurement
```

```powershell
Invoke-Pester -Path .\tests       # Windows: module behavior
Invoke-ScriptAnalyzer -Path .\src -Recurse -Settings .\PSScriptAnalyzerSettings.psd1
```

CI runs the Python validator on Ubuntu and Pester + PSScriptAnalyzer +
a Windows PowerShell 5.1 import check on `windows-latest`.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Conventional Commits, SemVer,
Keep a Changelog. Smallest change, proof before "done" - DeFlash eats
its own cooking.

## Logo

The bolt is composed only of code: 44 lines of real DeFlash PowerShell,
syntax-colored glyphs clipped to the bolt silhouette, no background blocks,
no emoji or icon font. Zoom in and read the script; the RESULT line sits
at the waist. Generated deterministically by
[`tools/build_logo.py`](tools/build_logo.py) - the script is the data,
change the code and the logo changes. Regenerate with
`python3 tools/build_logo.py`.
Variants: [logo](assets/logo.svg) · [dark](assets/logo-dark.svg) ·
[light](assets/logo-light.svg) · [favicon](assets/favicon.svg) ·
[banner](assets/banner.svg).

## Credits

Mechanisms adopted (rewritten, not copied) from ponytail (MIT),
shadcn/improve, obra/superpowers, anvil-plan-spec, manusco/resonance,
the Anthropic Agent Skills spec, and PSScriptAnalyzer. See
[NOTICE](NOTICE).

## License

[MIT](LICENSE) (c) 2026 Danny Phan
