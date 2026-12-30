# ADR-0004: Conflict priority and risk tiers

Status: accepted (2026-12-30)

## Context
DeFlash merges three traditions that fight each other: ponytail-style
laziness (do less), superpowers-style workflow (spec, TDD, verify), and
safety engineering (backup, dry-run, rollback). Danny's question -
"is this enough, do they fight?" - is the design question.

## Decision
Fixed priority: (1) user intent + safety, never cut; (2) ladder
decides how much; (3) pipeline decides how, scaled by risk tier
(lite/full/ultra). Ultra cuts scope only, never safety or verify.
Specific collisions and verdicts live in the "When rules collide"
table in skills/deflash/SKILL.md (one-liner keeps the schema; chat
terse, disk complete; TDD as machine-run TEST blocks; skipped steps
recorded with add-when triggers; YAGNI asks one line, user decides).

## Consequences
No rule needs case-by-case negotiation at execution time - the weak
executor could not do it anyway. Disagreement moves to compile time,
where a strong planner (or human) resolves it once.
