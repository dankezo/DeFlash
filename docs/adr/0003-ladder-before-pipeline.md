# ADR-0003: Ladder before pipeline

Status: accepted (2026-12-30)

## Context
A rigorous 7-stage pipeline applied to everything becomes ceremony:
backup/rollback for a read-only check, a plan for a one-liner. Ceremony
costs the tokens and time DeFlash exists to save. Conversely, pure
laziness (one-liner everything) deletes safety.

## Decision
Order of operations: ladder first (how much work - rung 0 YAGNI to
rung 6 minimum block), pipeline second (how to do that much safely).
The rung stopped at is recorded in the plan header.

## Consequences
Trivial tasks stay trivial (lite tier, 1-2 blocks). Real writes keep
full gates. Reviewers can see *why* a plan is short.
