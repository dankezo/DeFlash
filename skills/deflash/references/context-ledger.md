# Context, ledger, and handoff standard

The model is small; the disk is not. State lives in files, context holds
only the current block and one line per finished block. This is the lean
summarization contract for every plan this skill compiles.

## Context budget by model class

| Executor | Plan in context | Tool result fed back | History kept |
|---|---|---|---|
| 8B local, ctx 4096 | block list + current block only | RESULT line + max 10 detail lines | ledger lines only |
| 14-35B local | full plan, one stage at a time | RESULT + max 30 detail lines | ledger + last stage detail |
| Cloud model | full plan + references | RESULT + detail on demand | ledger + findings |

Hard rules at every size:
- Never paste a whole file, log, or diff into context. Count, sample,
  grep with 2 lines of context, tail.
- A tool result over the cap is summarized by the harness (deterministic
  truncation: first 3 + last 7 lines + total count), never by asking the
  model to read it all and summarize.
- Skill references load on demand, one level deep. At execution time the
  8B gets zero references: the current block inlines the one excerpt it
  needs, capped.

## The ledger (machine memory)

One JSONL line per block, appended by the harness, never typed by the
model:

```json
{"ts":"2026-12-29T16:20:00+07:00","plan":"fix-timeout","block":"B4","stage":"EXECUTE","result":"PASS","changed":1,"backup":"D:\\proj\\.bak\\20261229-1613","ms":412}
```

- Location: `<workspace>\.plan-ledger\<plan-name>.jsonl`, next to a copy of
  the compiled plan (`<plan-name>.md`) and block scripts (`B01.ps1`...).
- The ledger is the resume point. After any interruption (crash, model
  restart, human pause), recovery reads the plan header + ledger lines +
  the next unrun block. It never reloads the conversation history.
- A block whose ledger line says PASS is not re-run unless VERIFY says the
  state drifted. Idempotent EXECUTE blocks make re-runs safe anyway.

## The handoff note (human/model memory)

At plan end, on BLOCKED, and whenever context is about to be compacted,
write or update `<workspace>\.plan-ledger\<plan-name>.handoff.md`:

```markdown
# Handoff: <plan name> - <DONE|BLOCKED|NEEDS_CONTEXT>
FOUND: <facts measured, with numbers>
TRIED: <blocks run, RESULT lines>
DIDN'T WORK: <failures, error codes, what was rolled back>
LOOK NEXT: <exact next block or decision needed, one line each>
```

Rules:
- Four sections, always, even if a section is "none". The shape is the
  compression; a reader (or a fresh model) scans it in seconds.
- Numbers, not adjectives: `files=132 dirty=0 exit=1`, not "looks fine".
- Rejected findings are recorded with the reason (`REJECTED: eval in
  test.js - by design`) so the next run does not rediscover them.
- One LEARNING line per plan: the single fact the next plan's CHECK should
  read first (for example a drifted path or a flaky test name).

Context partition for ctx 4096 (executor): static contract 350-500
tokens, decision examples 200-300, ledger snapshot 200-300, current block
400-700, latest RESULT 150-250, decision instruction 30-60. Prompt target
1,400-2,100 tokens; mask/reset at 60-70% of the window. Observation
masking (older results collapse to ledger lines, latest in full) matched
or beat LLM summarization at ~52% lower cost in JetBrains' SWE-bench
study - masking is deterministic, summarization by the weak model is not.

## When to summarize

- After every stage completes: ledger line is enough, no prose.
- Context over ~60% of budget: write the handoff note, drop detail lines,
  keep plan header + ledger + handoff + current block.
- On BLOCKED or NEEDS_CONTEXT: handoff note immediately, before reporting.
  The report to the human is the handoff note, not a retelling.
- Never summarize by re-reading raw outputs. Summaries are built from
  RESULT lines and counts that were already measured.

## Resume protocol

1. Read plan header (intent, scope, validation, non-scope).
2. Read ledger; find last PASS block and any FAIL/BLOCKED.
3. Run the drift CHECK (fingerprints from compile time) before resuming
   EXECUTE. Mismatch means BLOCKED, recompile, do not improvise.
4. Continue at the next block. State the resume point in one line:
   `RESUME plan=fix-timeout at=B5 lastPass=B4`.
