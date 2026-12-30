# DeFlash architecture

## Problem

Small local models (8B class, tight RAM, short context) fail at
multi-step Windows tasks in predictable ways: they drown in raw tool
output, invent commands, lose state between turns, and declare "done"
without proof. Measured on Qwen3-8B: 92-100% single tool calls, ~25%
two-step chains, 0-36% recovery from fixable tool errors.

DeFlash moves the intelligence out of the executor's context and into
three deterministic layers:

```
human prompt (any language)
      |
      v
[1] LADDER      how much work?  rung 0-6, stop at first that solves it
      |
      v
[2] COMPILER    plan header (Ready gate) + bite-sized blocks + lint
      |
      v
[3] EXECUTOR    one block per turn, shell runs it, RESULT line back,
                ledger JSONL on disk, NEXT=<id> is the model's whole job
```

## Conflict resolution (the load-bearing rule)

The ladder (do less), the workflow (do it properly), and safety (never
break things) collide constantly. DeFlash resolves every collision the
same way:

1. **User intent + safety** - never cut. Destructive work always gets
   dry-run, backup, rollback, human confirmation.
2. **Ladder** - decides *how much*: smallest scope/solution.
3. **Pipeline** - decides *how*: scaled by risk tier, not 7 stages for
   everything.

Risk tiers map to intensity: **lite** (read-only/trivial: CHECK +
VERIFY), **full** (default write: every stage the risk needs, TDD when
there is logic), **ultra** (cuts scope/speculation only; safety and
verify gates identical to full). See ADR-0004 and the "When rules
collide" table in `skills/deflash/SKILL.md`.

## Components

| Path | Role |
| --- | --- |
| `skills/deflash/SKILL.md` | The contract a model loads: ladder, workflow, pipeline, RESULT grammar, budgets. ~3.5k tokens, references on demand. |
| `skills/deflash/references/` | PowerShell idioms, module table, ledger standard. Loaded one level deep, only by the compiler. |
| `src/DeFlash/` | PowerShell module (PS5.1+): plan generation, compiler lint, RESULT writer, ledger, ladder. |
| `examples/` | Four compiled plans (check, fix, clean, upgrade), each recording its ladder rung and risk tier. |
| `tests/` | Pester (Windows CI) for the module; Python validator + benchmark anywhere. |

## Design decisions

- [ADR-0001](adr/0001-one-result-line.md) - one RESULT line per block
- [ADR-0002](adr/0002-powershell-51-subset.md) - PowerShell 5.1 subset
- [ADR-0003](adr/0003-ladder-before-pipeline.md) - ladder before pipeline
- [ADR-0004](adr/0004-conflict-priority-and-risk-tiers.md) - conflict
  priority and risk tiers

## Non-goals

- Not a general agent framework; Windows/PowerShell execution only.
- Not a replacement for judgment: NEEDS_CONTEXT exists because some
  facts only the human holds.
- No dependencies by default. The module uses built-in cmdlets only.
