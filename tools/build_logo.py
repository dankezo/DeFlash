#!/usr/bin/env python3
"""DeFlash logo v3 - extreme detail, glyphs only.

Owner: detail cung cuc, chi duoc cau tao boi dong code thoi, khong
co nen block gi ca. So v3 removes every token block/fill from v2.
The bolt is formed ONLY by the text glyphs of 44 dense lines of real
DeFlash PowerShell, syntax-colored, clipped to the bolt silhouette.
No rectangles behind tokens, no chip, no panel. Plain navy / paper
backgrounds. One RESULT line in cream bold at the bolt waist.

The script below is the data: change the code, change the logo.
"""
from pathlib import Path
from xml.sax.saxutils import escape

AMBER = "#FFB000"
NAVY = "#0A1428"
PAPER = "#F2F5F9"
INK = "#10151F"

BOLT = [(392, 14), (78, 316), (228, 316), (152, 498), (462, 158), (312, 158)]
TOP, BOTTOM = 14, 498
FONT = "Consolas, 'Cascadia Mono', 'DejaVu Sans Mono', monospace"

# glyph colors only - dark theme / light theme
KINDS = {
    "prompt":  ("#FFF3D6", "#D98E00"),
    "cmdlet":  (AMBER,     "#B97A00"),
    "var":     ("#FFE1A0", "#2A3448"),
    "string":  ("#FFCF5C", "#55617A"),
    "param":   ("#E89B00", "#3D4A63"),
    "plain":   ("#C47F00", "#232D42"),
    "keyword": ("#FFC233", INK),
    "number":  ("#FFE1A0", "#55617A"),
    "comment": ("#9A742F", "#7C8698"),
    "pipe":    ("#FFF3D6", "#D98E00"),
    "result":  ("#FFF8E6", "#8A5A00"),
}

# 44 lines of DeFlash PowerShell. (indent, [(text, kind), ...])
SCRIPT = [
    (0, [("# DeFlash - ladder first", "comment")]),
    (0, [(">", "prompt"), (" Get-DeFlashLadder", "cmdlet"), (" -AsText", "param")]),
    (0, [("$rungs", "var"), (" = 0..6", "plain"), (" # rung 0: exist?", "comment")]),
    (0, [("$plan", "var"), (" = ", "plain"), ("New-DeFlashPlan", "cmdlet"), (" `", "plain")]),
    (1, [("-Name", "param"), (" fix-parser", "string"), (" `", "plain")]),
    (1, [("-Template", "param"), (" fix", "string"), (" -Risk", "param"), (" low", "string")]),
    (1, [("-Intent", "param"), (" 'tests green again'", "string")]),
    (1, [("-ScopeIn", "param"), (" 'src\\parser.ps1'", "string")]),
    (1, [("-NonScope", "param"), (" 'no API change'", "string")]),
    (1, [("-Validation", "param"), (" 'npm test = 0'", "string")]),
    (0, [("if", "keyword"), (" (-not ", "plain"), ("$plan", "var"), (") { ", "plain"), ("return", "keyword"), (" }", "plain")]),
    (0, [("# rung 2: built-in before custom", "comment")]),
    (0, [("$files", "var"), (" = ", "plain"), ("Get-ChildItem", "cmdlet"), (" src -Recurse", "param")]),
    (1, [("|", "pipe"), (" ", "plain"), ("Where-Object", "cmdlet"), (" Length -gt 0", "plain")]),
    (1, [("|", "pipe"), (" ", "plain"), ("Sort-Object", "cmdlet"), (" Name", "plain")]),
    (1, [("|", "pipe"), (" ", "plain"), ("Select-Object", "cmdlet"), (" -First 40", "param")]),
    (0, [("foreach", "keyword"), (" (", "plain"), ("$f", "var"), (" in ", "keyword"), ("$files", "var"), (") {", "plain")]),
    (1, [("Test-DeFlashPlan", "cmdlet"), (" -Path", "param"), (" $f.FullName", "var")]),
    (1, [("$lint", "var"), (" = ", "plain"), ("Test-DeFlashPlan", "cmdlet"), (" $f", "var")]),
    (1, [("if", "keyword"), (" (", "plain"), ("$lint", "var"), (") { ", "plain"), ("throw", "keyword"), (" $lint[0] }", "var")]),
    (0, [("} ", "plain"), ("# lint clean, zero placeholders", "comment")]),
    (0, [("RESULT B4 PASS changed=1 next=B5", "result")]),
    (0, [("# pipeline scaled by risk, lite = 1-2 blocks", "comment")]),
    (0, [("CHECK", "keyword"), (" -> ", "plain"), ("AUDIT", "keyword"), (" -> ", "plain"), ("BACKUP", "keyword")]),
    (0, [("EXECUTE", "keyword"), (" -WhatIf", "param"), (" # dry-run first", "comment")]),
    (0, [("Copy-Item", "cmdlet"), (" $src", "var"), (" $bak", "var"), (" -Force", "param")]),
    (0, [("$ok", "var"), (" = ", "plain"), ("$LASTEXITCODE", "var"), (" -eq ", "keyword"), ("0", "number")]),
    (0, [("if", "keyword"), (" (", "plain"), ("$ok", "var"), (") { ", "plain"), ("'PASS'", "string"), (" } ", "plain"), ("else", "keyword"), (" { ", "plain"), ("'FAIL'", "string"), (" }", "plain")]),
    (0, [("Write-DeFlashResult", "cmdlet"), (" `", "plain")]),
    (1, [("-Block", "param"), (" B4", "string"), (" -State", "param"), (" PASS", "string")]),
    (1, [("-Changed", "param"), (" 1", "number"), (" -Partial", "param"), (" 0", "number")]),
    (1, [("-Next", "param"), (" B5", "string"), (" -Ms", "param"), (" 812", "number")]),
    (0, [("Add-DeFlashLedger", "cmdlet"), (" -Entry", "param"), (" $result", "var")]),
    (0, [("$ledger", "var"), (" | ", "pipe"), ("ConvertTo-Json", "cmdlet"), (" -Compress", "param")]),
    (0, [("# state on disk: resume, never replay", "comment")]),
    (0, [("Get-Content", "cmdlet"), (" ledger.jsonl -Tail 1", "param")]),
    (1, [("|", "pipe"), (" ", "plain"), ("ConvertFrom-Json", "cmdlet")]),
    (0, [("$next", "var"), (" = ", "plain"), ("$last.next", "var"), (" # copy NEXT=<id>", "comment")]),
    (0, [("switch", "keyword"), (" (", "plain"), ("$tier", "var"), (") { 'lite' { ", "plain"), ("2", "number"), (" } }", "plain")]),
    (0, [("# safety is never cut, rollback armed", "comment")]),
    (0, [("Restore-Item", "cmdlet"), (" $bak", "var"), (" -Confirm:$false", "param")]),
    (0, [("# one RESULT line. parsing is copying.", "comment")]),
    (0, [(">", "prompt"), (" ", "plain"), ("$plan.next", "var"), (" # B5", "comment")]),
    (0, [(">", "prompt"), (" _", "result")]),
]

CHAR_W = 6.35   # monospace advance at font-size 10.6, bold
FONT_SIZE = 10.6


def extent_at(y):
    xs = []
    for i in range(len(BOLT)):
        x1, y1 = BOLT[i - 1]
        x2, y2 = BOLT[i]
        if (y1 <= y < y2) or (y2 <= y < y1):
            xs.append(x1 + (x2 - x1) * (y - y1) / (y2 - y1))
    return (min(xs), max(xs)) if len(xs) >= 2 else None


def layout(lines=SCRIPT, top=TOP, bottom=BOTTOM, font_size=FONT_SIZE):
    """Glyph runs only: dicts x,y,text,kind. Lines repeat their own
    tokens (separated by ' ; ') until glyph mass fills the bolt span,
    then clip cuts the fragments at the silhouette edge."""
    cw = CHAR_W * font_size / FONT_SIZE
    n = len(lines)
    step = (bottom - top) / n
    runs = []
    for i, (indent, tokens) in enumerate(lines):
        y = top + i * step + step * 0.78
        ext = extent_at(y - step * 0.3)
        if not ext:
            continue
        xmin, xmax = ext
        x = xmin - 6 + (indent * 14 if xmax - xmin > 200 else 0)
        # stagger alternate lines half a char so columns never align
        x -= (i % 3) * cw * 0.5
        seq = list(tokens)
        guard = 0
        while x < xmax + 10 and guard < 60:
            guard += 1
            for text, kind in seq:
                if x >= xmax + 10:
                    break
                runs.append(dict(x=x, y=y, text=text, kind=kind,
                                 size=font_size * (1.18 if kind == "result" else 1.0)))
                x += len(text) * cw * (1.18 if kind == "result" else 1.0)
            if x < xmax + 10:
                runs.append(dict(x=x, y=y, text=" ; ", kind="plain", size=font_size))
                x += 3 * cw
    return runs


def favicon_lines():
    """Every other line, bigger glyphs: still text only."""
    return SCRIPT[::2]


def _runs_svg(runs, theme):
    out = []
    for r in runs:
        fill = KINDS[r["kind"]][0 if theme == "dark" else 1]
        weight = "700"
        out.append(
            f'<text x="{r["x"]:.1f}" y="{r["y"]:.1f}" font-family="{FONT}" '
            f'font-size="{r["size"]:.1f}" font-weight="{weight}" '
            f'letter-spacing="-0.4" fill="{fill}" stroke="{fill}" stroke-width="0.45" xml:space="preserve">'
            f'{escape(r["text"])}</text>')
    return "".join(out)


def bolt_svg(theme, clip_id, runs=None):
    runs = runs if runs is not None else layout()
    pts = " ".join(f"{x},{y}" for x, y in BOLT)
    return (f'<clipPath id="{clip_id}"><polygon points="{pts}"/></clipPath>'
            f'<g clip-path="url(#{clip_id})">{_runs_svg(runs, theme)}</g>')


def logo_svg(bg, theme, runs=None, label="DeFlash"):
    bg_rect = f'<rect width="512" height="512" fill="{bg}"/>' if bg else ""
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512"
     viewBox="0 0 512 512" role="img" aria-label="{label}">
<title>{label} - a lightning bolt made only of {len(SCRIPT)} lines of PowerShell code, no blocks</title>
{bg_rect}
{bolt_svg(theme, "bolt", runs)}
</svg>
'''


def banner_svg():
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="1280" height="400"
     viewBox="0 0 1280 400" role="img" aria-label="DeFlash - ladder first, pipeline second, one RESULT line">
<title>DeFlash</title>
<rect width="1280" height="400" fill="{NAVY}"/>
<g transform="translate(64,16) scale(0.72)">
{bolt_svg("dark", "bolt-banner")}
</g>
<text x="478" y="168" font-family="Segoe UI, Inter, Helvetica, Arial, sans-serif"
      font-size="112" font-weight="700" letter-spacing="-3" fill="{PAPER}">De<tspan fill="{AMBER}">Flash</tspan></text>
<text x="484" y="220" font-family="Segoe UI, Inter, Helvetica, Arial, sans-serif"
      font-size="29" fill="#93A5BC">Ladder first. Pipeline second. One RESULT line.</text>
<text x="484" y="282" font-family="{FONT}" font-size="25" font-weight="700"
      fill="{AMBER}">RESULT B4 PASS <tspan fill="#93A5BC" font-weight="400">changed=1 next=B5 ms=812</tspan></text>
<text x="484" y="334" font-family="{FONT}" font-size="18"
      fill="#5E718C">the bolt is {len(SCRIPT)} lines of PowerShell glyphs - no blocks, zoom in</text>
</svg>
'''


def main():
    assets = Path(__file__).parent / "assets"
    assets.mkdir(exist_ok=True)
    (assets / "logo.svg").write_text(logo_svg(NAVY, "dark"))
    (assets / "logo-dark.svg").write_text(logo_svg(None, "dark"))
    (assets / "logo-light.svg").write_text(logo_svg(None, "light"))
    fav = layout(favicon_lines(), font_size=17)
    (assets / "favicon.svg").write_text(logo_svg(NAVY, "dark", fav))
    (assets / "banner.svg").write_text(banner_svg())
    print("wrote", sorted(p.name for p in assets.iterdir()),
          "| lines:", len(SCRIPT), "| glyph runs:", len(layout()))


if __name__ == "__main__":
    main()
