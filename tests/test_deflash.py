"""DeFlash validator: schema, examples, skill frontmatter, module surface.

Runs anywhere Python 3.9+ runs (no pwsh needed). The PowerShell module
itself is exercised by Pester on Windows CI; here we statically verify
the contract both sides share: RESULT grammar, stage order, Ready gate,
ladder record, no placeholders, no secret-shaped strings.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
STAGES = ["CHECK", "AUDIT", "BACKUP", "EXECUTE", "TEST", "VERIFY", "ROLLBACK"]
STATES = {"PASS", "FAIL", "BLOCKED", "NEEDS_CONTEXT"}
CODES = {"PRECONDITION", "NOT_FOUND", "PERMISSION", "TIMEOUT",
         "NATIVE_EXIT", "ASSERT", "UNKNOWN"}

passed = failed = 0
failures = []


def check(name, cond, detail=""):
    global passed, failed
    if cond:
        passed += 1
    else:
        failed += 1
        failures.append(f"{name}: {detail}")


def validate_plan(path):
    text = path.read_text(encoding="utf-8")
    name = path.name
    for field in ["Intent:", "Scope in:", "Validation:", "Non-scope:",
                  "STOP if:", "Ladder:", "Risk tier:"]:
        check(f"{name} header {field}", field in text)
    check(f"{name} no placeholders",
          not re.search(r"\b(TBD|TODO|fill in|as appropriate)\b", text))
    check(f"{name} no Invoke-Expression",
          "Invoke-Expression" not in text and not re.search(r"\biex\b", text))
    check(f"{name} no secret-shaped",
          not re.search(r"(?i)(api[_-]?key|secret|password|token)\s*[:=]\s*['\"][^'\"]{8,}", text))
    blocks = re.findall(r"^### B(\d+) ([A-Z_]+)", text, re.M)
    check(f"{name} has blocks", len(blocks) >= 2, str(blocks))
    nums = [int(n) for n, _ in blocks]
    check(f"{name} block numbers sequential", nums == list(range(1, len(nums) + 1)), str(nums))
    stages = [s for _, s in blocks]
    check(f"{name} stages known", all(s in STAGES for s in stages), str(stages))
    if "EXECUTE" in stages:
        check(f"{name} write has BACKUP", "BACKUP" in stages)
        check(f"{name} write has ROLLBACK", "ROLLBACK" in stages)
        check(f"{name} BACKUP before EXECUTE",
              stages.index("BACKUP") < stages.index("EXECUTE"))
    for field in ["Precondition:", "Risk:", "Allowed:", "TimeoutSec:", "Pass:", "Fail ->"]:
        check(f"{name} schema {field}", text.count(field) >= len(blocks),
              f"{text.count(field)} < {len(blocks)}")
    results = re.findall(r"RESULT B\d+ ([A-Z_]+)(?: code=([A-Z_]+))?", text)
    check(f"{name} RESULT lines present", len(results) >= len(blocks))
    for state, code in results:
        check(f"{name} RESULT state {state}", state in STATES)
        if code:
            check(f"{name} RESULT code {code}", code in CODES)
    check(f"{name} ladder rung recorded",
          re.search(r"Ladder: stopped at rung [0-6]", text) is not None)
    check(f"{name} capped output",
          "Select-Object -First" in text or "Select-Object -Last" in text
          or "Measure-Object" in text or ".Count" in text)


def main():
    examples = sorted((ROOT / "examples").glob("*.md"))
    check("at least 4 examples", len(examples) >= 4, str(len(examples)))
    for ex in examples:
        validate_plan(ex)

    skill = (ROOT / "skills/deflash/SKILL.md").read_text(encoding="utf-8")
    check("skill frontmatter", skill.startswith("---\n"))
    fm = skill.split("---", 2)[1]
    check("skill name", re.search(r"^name: deflash$", fm, re.M) is not None)
    check("skill description", "description:" in fm and len(fm) > 100)
    check("skill license", "license: MIT" in fm)
    for needle in ["When rules collide", "Risk tiers", "ladder",
                   "RESULT B<n>", "Ready gate", "skipped:", "NEEDS_CONTEXT"]:
        check(f"skill contains {needle}", needle in skill)

    psm1 = (ROOT / "src/DeFlash/DeFlash.psm1").read_text(encoding="utf-8")
    psd1 = (ROOT / "src/DeFlash/DeFlash.psd1").read_text(encoding="utf-8")
    for fn in ["New-DeFlashPlan", "Test-DeFlashPlan", "Write-DeFlashResult",
               "Add-DeFlashLedger", "Get-DeFlashLadder"]:
        check(f"module defines {fn}", f"function {fn}" in psm1)
        check(f"manifest exports {fn}", fn in psd1)
    check("module no Invoke-Expression call",
          not re.search(r"^\s*Invoke-Expression", psm1, re.M))
    check("manifest PS5.1", "PowerShellVersion = '5.1'" in psd1)
    check("manifest version semver",
          re.search(r"ModuleVersion\s*=\s*'\d+\.\d+\.\d+'", psd1) is not None)

    for rel in ["README.md", "LICENSE", "CHANGELOG.md", "CONTRIBUTING.md",
                "CODE_OF_CONDUCT.md", "NOTICE", ".gitignore", ".editorconfig",
                ".gitattributes", "PSScriptAnalyzerSettings.psd1",
                ".github/workflows/ci.yml", "docs/ARCHITECTURE.md"]:
        check(f"repo file {rel}", (ROOT / rel).exists())
    for rel in ["assets/logo.svg", "assets/logo-dark.svg",
                "assets/logo-light.svg", "assets/favicon.svg",
                "assets/banner.svg", "tools/New-DeFlashLogo.ps1"]:
        check(f"brand file {rel}", (ROOT / rel).exists())
    for rel in ["assets/logo.svg", "assets/logo-dark.svg",
                "assets/logo-light.svg", "assets/favicon.svg",
                "assets/banner.svg"]:
        svg = (ROOT / rel).read_text(encoding="utf-8")
        check(f"{rel} is svg with bolt path",
              svg.lstrip().startswith("<svg") and "M300 40" in svg)
    readme = (ROOT / "README.md").read_text(encoding="utf-8")
    check("README banner", "assets/banner.svg" in readme)
    for lang in ["README.vi.md", "README.zh-CN.md", "README.ja.md",
                 "README.es.md"]:
        check(f"i18n {lang} exists", (ROOT / lang).exists())
        check(f"README links {lang}", lang in readme)
        if (ROOT / lang).exists():
            text = (ROOT / lang).read_text(encoding="utf-8")
            check(f"{lang} banner + benchmark",
                  "assets/banner.svg" in text and "17,195" in text)
    adrs = sorted((ROOT / "docs/adr").glob("*.md"))
    check("at least 3 ADRs", len(adrs) >= 3, str(len(adrs)))

    print(f"PASS {passed}  FAIL {failed}")
    for f in failures:
        print("FAIL:", f)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
