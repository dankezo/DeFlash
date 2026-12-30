---
name: deflash
description: Compile vague prompts into small verifiable PowerShell blocks for a small local model (8B class, tight RAM, short context). Ladder first (do the least work that solves it), pipeline second (CHECK/AUDIT/BACKUP/EXECUTE/TEST/VERIFY/ROLLBACK scaled by risk), one RESULT line per block, JSONL ledger on disk. Use for Windows/PowerShell tasks, local-model execution, installs, cleanups, fixes, upgrades, audits.
license: MIT
---

# DeFlash

The shell does the heavy deterministic work; the model reads one RESULT
line and judges pass or fail. Never ask a small model to read big things
or invent commands. Compile first, execute blocks, summarize results.

Born from a real stall: a local 8B model sat 1715s in prefill because a
3781-token prompt plus a whole source file were stuffed into it. The fix
is structural, not a bigger model.

## Priority when rules collide

Rules *will* collide. Resolve in this order, always:

1. **User intent + safety win.** What the user asked for, and
   backup/rollback/dry-run for anything destructive, are never cut by
   the ladder, by terse output, or by speed.
2. **The ladder decides HOW MUCH.** Smallest scope and solution that
   satisfies (1).
3. **The pipeline decides HOW.** Safely, scaled by risk tier - not all
   7 stages for every task.

### Risk tiers = intensity

| Tier | When | Stages | Notes |
| --- | --- | --- | --- |
| lite | read-only / trivial | CHECK + VERIFY (1-2 blocks) | skip AUDIT/BACKUP/ROLLBACK; say so in one line |
| full (default) | normal write | every stage the risk needs | TDD when there is logic to break |
| ultra | scope pressure | same safety gates as full | ultra cuts scope and speculation only - never safety, never verify; destructive stays full-gate |

### When rules collide

| Collision | Verdict |
| --- | --- |
| Ponytail one-liner vs block schema | The one-liner still wears the schema: precondition, risk, RESULT line. Short code, full envelope. |
| Terse output vs handoff | Chat stays terse (result first, max 3 lines skipped/add-when). Ledger + handoff on disk stay complete. Brevity is for the human's eyes, not the record. |
| TDD vs small model | The test is a TEST block the machine runs. The model never invents a long test; the compiler writes it, the shell proves red then green. |
| Standard workflow vs speed | A step that cannot change the decision is skipped - and recorded as `skipped: <step>, add when <trigger>`. Skipping silently is a defect; skipping on record is the ladder working. |
| YAGNI vs user request | Ladder rung 0 asks one line ("this already works / nobody needs it - proceed anyway?"). The user decides. Never silently refuse, never silently gold-plate. |
| Ladder vs safety | Safety (priority 1) beats ladder (priority 2). A one-liner that deletes still gets dry-run + backup + rollback. |
| Verify vs token budget | VERIFY output is capped, never skipped. A RESULT line costs ~20 tokens; a wrong "done" costs the whole task. |

## The DeFlash ladder (before any block)

Walk top to bottom, stop at the first rung that solves it, record the
rung in the plan header. Deletion over addition; shortest working diff.

0. **Does this need to exist?** Outcome already true, or nobody needs
   it: stop, report, done. (YAGNI)
1. **Existing script/block/plan?** Reuse unchanged; record the path.
2. **Built-in cmdlet?** One cmdlet with capped output beats new code.
3. **Native Windows feature?** winget, robocopy, schtasks, Event Log,
   Defender/BitLocker cmdlets before custom logic.
4. **Already-installed module?** Never install a dependency mid-block;
   installing is its own plan.
5. **One line?** One line + RESULT line is a complete block.
6. **Minimum block.** Smallest write, idempotent, verified, rollback
   ready.

The ladder cuts scope, never validation, security, backup, or verify.

## Workflow (6 steps) mapped to the pipeline (7 stages)

| # | Workflow step | Pipeline stage(s) | Skip when |
| --- | --- | --- | --- |
| 1 | Brainstorm / short spec: intent vs authorisation vs implementation, one line each | plan header + Ready gate | lite tier, intent obvious |
| 2 | Plan bite-sized blocks, STOP conditions, drift fingerprints | CHECK (+AUDIT) | never skip CHECK before a write |
| 3 | TDD: TEST block fails first (red) | TEST (baseline) | no logic to break (docs, config copy) |
| 4 | Execute one block at a time | BACKUP -> EXECUTE | read-only task |
| 5 | Verify with evidence, fresh | TEST -> VERIFY | never |
| 6 | Review diff, handoff note | VERIFY scope check + ledger | lite tier: one-line result is the handoff |

### Best practice by task type

| Task | Workflow | Ladder shortcut |
| --- | --- | --- |
| fix | CHECK -> baseline TEST (red) -> BACKUP -> EXECUTE -> TEST (green) -> VERIFY -> ROLLBACK ready | rung 1: existing fix script? rung 2: cmdlet repairs it? |
| feature | spec 3 lines -> TEST first -> EXECUTE smallest slice -> VERIFY | rung 0 hardest here: smallest slice that proves value |
| refactor | baseline TEST green -> EXECUTE one move -> TEST -> VERIFY diff scope | deletion first; no behavior change without a test |
| clean | AUDIT sizes -> dry-run list + count -> confirm -> EXECUTE -> VERIFY freed bytes | rung 3: native cleanup (DISM, Storage Sense) first |
| upgrade | CHECK current -> BACKUP -> EXECUTE -> TEST -> VERIFY version runs -> ROLLBACK ready | rung 3: winget upgrade before manual installers |
| check/audit | CHECK + AUDIT, numbers only, no writes | lite tier; top-N lists, never whole files |

## Plan header (every plan, before any block)

```
Plan: <name>  Template: deflash-1  Executor: 8B-local  Requires: PS5.1+
Intent: <one line: what outcome, for whom>
Scope in: <exact paths that may change>
Scope out: <paths/topics that must not change, with reason>
Validation: <exact command that proves done, with expected result>
Non-scope: <what this plan deliberately does not do>
STOP if: <assumptions that, if false, abort before any mutation>
Ladder: stopped at rung <n> because <one line>
Risk tier: lite | full | ultra
```

Ready gate: no EXECUTE block unless Validation, Scope in, and Non-scope
are non-empty. A plan that cannot say how done is proven is not a plan;
compile more CHECK/AUDIT blocks instead.

## Pipeline stages

Skip a stage only when genuinely empty for the risk tier; say so in one
line (`skipped: AUDIT, add when scope grows past one folder`).

1. **CHECK** - read-only facts + drift fingerprints (hash, length,
   service state) of everything EXECUTE will touch. Dirty baseline is
   `FAIL code=PRECONDITION`, not something to mutate over.
2. **AUDIT** - counts and top-N lists, never whole files. Record
   rejected findings with reasons so the next run skips them.
3. **BACKUP** - timestamped copy or git commit/stash; done when backup
   hash equals source hash, not when the copy command returns.
4. **EXECUTE** - smallest write, one file/setting/command per block.
   Idempotent: desired state already holds = `PASS changed=0 already=1`.
5. **TEST** - project's own test/build/lint; exit code + last 30 lines.
   Fix plans run a baseline TEST before EXECUTE (red before green).
6. **VERIFY** - re-run CHECK facts + Validation, fresh. Never trust
   EXECUTE's exit code or the model's summary. Includes "nothing
   outside Scope in changed" (`git status --porcelain` count).
7. **ROLLBACK** - written before EXECUTE runs: exact command replaying
   the BACKUP manifest. A write with no rollback fails compiler lint.

## Block schema (every block, no exceptions)

```
### B<n> <STAGE> - <one-line purpose>
- Precondition: <fact checked by an earlier block>
- Risk: read-only | write | destructive
- Allowed: <cmdlets/native tools this block may call>
- TimeoutSec: <harness kills and reports code=TIMEOUT past this>
- Pass: <measurable criterion>
- Fail -> <next block id or STOP + what to report>
​```powershell
$ErrorActionPreference = 'Stop'
<commands; last line prints exactly one RESULT line>
​```
- Expected output: <shape, max 5 lines>
- Next: B<n+1> on pass
```

RESULT grammar (the only line the model must parse):

```
RESULT B<n> PASS <key>=<value> ... next=<B<n+1>|DONE> ms=<elapsed>
RESULT B<n> FAIL code=<CODE> <key>=<value> next=<B<rollback>|STOP> ms=<n>
RESULT B<n> BLOCKED code=<CODE> <evidence> next=STOP ms=<n>
RESULT B<n> NEEDS_CONTEXT <missing fact> next=STOP ms=<n>
```

Mutating blocks add `changed=0|1 partial=0|1`; `partial=1` means stop
and escalate or roll back, never guess whether a retry is safe. The
executor replies one token, `NEXT=<allowed id>` - no explanation, no
invented script. (Qwen3-8B: 92-100% single tool calls, ~25% two-step
chains, 0-36% error recovery - so the block verifies itself, classifies
its failure, and names the next action; the model copies an ID.)

Four states, never conflated: PASS (proven), FAIL (measured wrong,
rollback applies), BLOCKED (STOP/drift hit, nothing mutated),
NEEDS_CONTEXT (a fact only the human holds). Error codes are a closed
set: `PRECONDITION`, `NOT_FOUND`, `PERMISSION`, `TIMEOUT`,
`NATIVE_EXIT` (with `exit=<n>`), `ASSERT`, `UNKNOWN`.

## Compiler lint (before the plan reaches the executor)

Reject and recompile on: placeholders (`TBD`, `TODO`, "fill in"), a
`$Variable` used but never assigned in its block, missing
Validation/Scope/Non-scope, write without BACKUP/ROLLBACK, cmdlet
outside Allowed, unbounded output, interactive prompts, secret-shaped
strings, block over budget. `Test-DeFlashPlan` automates this.

## Token budget (the whole point)

- Header + block list ~600 tokens; one block ~400 tokens; tool result
  back = RESULT line + at most 10 detail lines.
- Code lives in `.ps1` files; model runs
  `powershell -NoProfile -NonInteractive -File B03.ps1`, reads RESULT.
- One block per model turn. Batch/parallel only independent read-only
  blocks, throttle 2-4 (each runspace costs RAM the model also needs).
- Byte-stable prompt prefix for KV-cache reuse: static contract first,
  byte-identical every turn (no timestamps in the prefix), volatile
  ledger/block/RESULT last. Reset from ledger after ~6-8 blocks.
- Normalized error feedback: never feed the failed script/stack trace
  back verbatim. RESULT line + expected-vs-actual numbers; raw errors
  stay in a log file referenced by path.
- Retry ceiling: same block + same error code twice = STOP, escalate
  with the RESULT lines. Retries only for transient classes.

## Terse output (chat) vs complete record (disk)

Report to the human: result first, numbers, at most 3 lines of
`skipped: ..., add when ...`. No preamble, no restating the plan.
The ledger and handoff note on disk stay complete - that is where
detail lives, not in context.

## Ledger and handoff

- **Ledger**: one JSONL line per block, appended by the harness at
  `<workspace>\.plan-ledger\<plan>.jsonl`. Resume = header + ledger +
  next block + drift CHECK. Never replay conversation history.
- **Handoff** at plan end / BLOCKED / before compaction, four sections:
  `FOUND` / `TRIED` / `DIDN'T WORK` / `LOOK NEXT`, numbers not
  adjectives, plus one `LEARNING:` line the next plan's CHECK reads.
- Summarize from RESULT lines, never by re-reading raw output. Tool
  results over cap: first 3 + last 7 lines + total count, truncated by
  the harness, not summarized by the model.

## PowerShell rules for block code

Full sheet: `references/powershell-idioms.md`. Load-bearing ones:

- Self-contained, fresh `powershell -NoProfile`. Paths as variables,
  `Join-Path`, `-LiteralPath` for user-named paths, quote everything.
- `$ErrorActionPreference = 'Stop'`; capture `$LASTEXITCODE` on the line
  immediately after every native command (non-zero never throws).
- Full cmdlet names, no aliases, no `Invoke-Expression`, no empty
  catch, no globals. PSScriptAnalyzer settings ship in the repo root.
- Cap output: `Select-Object -First 20`, `-Tail 30`, counts over lists.
- Encoding: 5.1 `Set-Content` defaults ANSI, `-Encoding utf8` adds BOM,
  PS7 utf8NoBOM. Surgical edits via
  `[System.IO.File]::ReadAllText/WriteAllText`, explicit encoding,
  atomic temp-then-move, re-read hash in the same block.
- PS5.1 subset unless header says `Requires: PS7`. Built-in modules
  first; Gallery modules version-pinned, own plan, never mid-block.
  Heavy suites (Az, Microsoft.Graph, dbatools) never default.

## Safety gates

- No EXECUTE before CHECK (with drift fingerprints) and AUDIT pass.
- Destructive/bulk: dry-run first (`-WhatIf` or print-only twin),
  real block only after dry-run count matches expectation.
- Secrets never enter blocks, output, or ledger: vault/env name only.
  Grep audits print `file:line`, never matched text.
- Destructive = delete, overwrite, kill, system setting, network send,
  install/uninstall: dry-run count + backup/undo + human confirmation
  flag the model cannot set itself.
- Stay in Scope in: resolve paths, assert workspace-root prefix before
  any write/delete. VERIFY proves nothing outside scope changed.

## Compiling vague prompts

Prompts may arrive in any language; the compiled plan is English.

| Prompt says | Compile to |
| --- | --- |
| "check / inspect" | CHECK + AUDIT, numbers, no writes (lite) |
| "audit / review" | AUDIT per surface, top-N, severity counts |
| "fix / repair" | CHECK -> baseline TEST -> BACKUP -> EXECUTE -> TEST -> VERIFY |
| "install / set up" | CHECK existing -> dry-run -> EXECUTE -> VERIFY version |
| "clean up" | AUDIT sizes -> dry-run list -> confirm -> EXECUTE -> VERIFY |
| "run / start" | CHECK preconditions -> EXECUTE -> VERIFY output |
| "upgrade" | CHECK current -> BACKUP -> EXECUTE -> TEST -> VERIFY |

Unknowns become CHECK blocks when the shell can answer them. Ask the
human only for destructive confirmation, secrets, money, public sends,
or ambiguity the shell cannot resolve - as `NEEDS_CONTEXT`.

Past ~15 blocks, split into chained plans with a handoff between them.
A 40-block plan is two plans pretending to be one.
