# ADR-0001: One RESULT line per block

Status: accepted (2026-12-30)

## Context
A small executor model must parse tool output and decide the next step.
Raw output (test logs, listings, stack traces) floods its context and
it repeats verbatim failures when fed them back.

## Decision
Every block ends with exactly one line:
`RESULT B<n> <PASS|FAIL|BLOCKED|NEEDS_CONTEXT> [code=<CODE>] k=v... next=<id> ms=<n>`
Closed state set, closed error-code set, `next=` names the only legal
follow-up. The model's reply is one token: `NEXT=<id>`.

## Consequences
Parsing is copying, not reasoning. Detail lives in log files and the
ledger, referenced by path. Cost: block authors must summarize - which
is the point.
