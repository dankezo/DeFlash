"""Measured context cost: DeFlash blocks vs naive prose + raw output.

Method (deterministic, reproducible): for each example plan, estimate
tokens as ceil(chars/4) - the standard rough estimator, applied to both
sides identically.

- DeFlash executor context per block = plan header + ONE block +
  its RESULT line. We report the average block.
- Naive executor context = the whole plan as prose instructions plus
  raw tool output. Raw output fixture: 200 lines of typical test/log
  noise generated deterministically below (what an uncapped
  `npm test` / recursive listing easily produces).

This measures context fed to the model, not wall time. Numbers are
printed so README can quote them verbatim; rerun to reproduce.
"""
import math
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def tokens(text):
    return math.ceil(len(text) / 4)


def raw_output_fixture(lines=200):
    out = []
    for i in range(lines):
        out.append(f"  ok {i+1} - parser handles case {i+1} "
                   f"({12 + i % 40}ms) src/parser.test.js:{40+i}")
    return "\n".join(out)


def main():
    raw = raw_output_fixture()
    print(f"raw-output fixture: 200 lines, ~{tokens(raw)} tokens")
    print(f"{'example':28s} {'naive':>7s} {'deflash/blk':>12s} {'ratio':>6s}")
    total_naive = total_deflash = 0
    for ex in sorted((ROOT / "examples").glob("*.md")):
        text = ex.read_text(encoding="utf-8")
        header = text.split("### B1")[0]
        blocks = re.split(r"(?=^### B\d+ )", text, flags=re.M)[1:]
        avg_block = sum(tokens(b) for b in blocks) / len(blocks)
        deflash = tokens(header) + avg_block + 20  # + RESULT line
        naive = tokens(text) + tokens(raw)
        total_naive += naive
        total_deflash += deflash
        print(f"{ex.name:28s} {naive:7.0f} {deflash:12.0f} {naive/deflash:5.1f}x")
    print(f"{'TOTAL (avg context)':28s} {total_naive:7.0f} "
          f"{total_deflash:12.0f} {total_naive/total_deflash:5.1f}x")
    skill = (ROOT / "skills/deflash/SKILL.md").read_text(encoding="utf-8")
    refs = sum(tokens(p.read_text(encoding="utf-8"))
               for p in (ROOT / "skills/deflash/references").glob("*.md"))
    print(f"skill core ~{tokens(skill)} tokens always loaded; "
          f"references ~{refs} tokens on demand only")


if __name__ == "__main__":
    main()
