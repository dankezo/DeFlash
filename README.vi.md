<p align="center"><img src="assets/banner.svg" alt="DeFlash - ladder first, pipeline second, one RESULT line" width="100%"></p>

<p align="center">
<a href="README.md">English</a> ·
<a href="README.vi.md"><b>Tiếng Việt</b></a> ·
<a href="README.zh-CN.md">简体中文</a> ·
<a href="README.ja.md">日本語</a> ·
<a href="README.es.md">Español</a>
</p>

> Bản tiếng Anh là bản chuẩn; bản dịch này có thể chậm hơn một nhịp so với bản gốc.

[![CI](https://github.com/dankezo/DeFlash/actions/workflows/ci.yml/badge.svg)](https://github.com/dankezo/DeFlash/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![PowerShell 5.1+](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE.svg)](src/DeFlash/DeFlash.psd1)
[![Agent Skill](https://img.shields.io/badge/Agent_Skill-deflash-purple.svg)](skills/deflash/SKILL.md)

**Biên dịch những prompt mơ hồ thành các block PowerShell nhỏ, kiểm
chứng được, để một model local cỡ nhỏ thực thi từng block một - ladder
trước (làm ít đi), pipeline sau (làm cho an toàn), mỗi block một dòng
RESULT.**

Một model local 8B từng ngồi **1715 giây** ở bước prefill chỉ vì bị
nhồi một prompt 3781 token kèm nguyên một file source. DeFlash là cách
sửa ở tầng cấu trúc: shell gánh phần việc deterministic nặng nhọc,
model chỉ đọc một dòng RESULT rồi chép lại `NEXT=<id>`.

## Vì sao

Model nhỏ giỏi gọi tool đơn lẻ (92-100% trên Qwen3-8B) nhưng dở ở các
chuỗi bước (~25%) và ở khâu phục hồi khi lỗi (0-36%). Vậy nên DeFlash
gỡ luôn chaining và error recovery khỏi mô tả công việc của model:

- **Ladder trước pipeline.** Từ rung 0 "cái này có cần tồn tại không?"
  tới rung 6 "block tối thiểu". Phần lớn việc dừng sớm: một cmdlet có
  sẵn, một tính năng native của Windows (winget, robocopy), hay một
  script đã có.
- **Pipeline co giãn theo rủi ro.** CHECK / AUDIT / BACKUP / EXECUTE /
  TEST / VERIFY / ROLLBACK - tier lite chỉ 1-2 block, còn việc có tính
  phá hủy luôn đi kèm dry-run + backup + rollback. An toàn không bao
  giờ bị cắt.
- **Một dòng RESULT.** `RESULT B4 PASS changed=1 partial=0 next=B5 ms=812`
  State đóng, mã lỗi đóng, bước tiếp theo được gọi tên rõ ràng. Parse
  ở đây là chép lại, không phải suy luận.
- **State nằm trên đĩa.** Ledger JSONL + handoff note; gián đoạn lúc
  nào cũng resume được mà không cần phát lại lịch sử hội thoại.

Khi các luật va nhau (lười vs workflow vs an toàn), thứ tự ưu tiên là
cố định: **ý định người dùng + an toàn > ladder (làm bao nhiêu) >
pipeline (làm thế nào)**.
Xem [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) và ADR-0004.

## Chi phí context đã đo

`tests/benchmark.py`, token ước lượng theo ceil(chars/4) ở cả hai phía.
Naive = toàn bộ plan dạng văn xuôi + 200 dòng output thô của tool nạp
vào model. DeFlash = header của plan + một block + dòng RESULT.

| Example | Naive context | DeFlash / block | Ratio |
| --- | ---: | ---: | ---: |
| 01-check-project | 3,724 | 366 | 10.2x |
| 02-fix-and-test | 4,554 | 347 | 13.1x |
| 03-clean-disk | 4,556 | 415 | 11.0x |
| 04-upgrade-tool | 4,361 | 345 | 12.6x |
| **Total** | **17,195** | **1,474** | **11.7x** |

Phần lõi của skill là ~3,472 token luôn được nạp; references (~3,794)
chỉ nạp khi cần. Chạy lại `python3 tests/benchmark.py` để tái lập kết quả.

## Bắt đầu nhanh

### Dưới dạng agent skill (Claude Code / Codex / mọi host hỗ trợ Agent Skills)

```bash
git clone https://github.com/dankezo/DeFlash.git
cp -r DeFlash/skills/deflash ~/.claude/skills/deflash   # Claude Code
# Codex / other hosts: copy skills/deflash into your skills directory
```

Rồi cứ hỏi bằng bất kỳ ngôn ngữ nào: *"dọn thư mục Downloads của tôi"* -
agent sẽ biên dịch một plan, đi qua ladder, rồi thực thi từng block một.

### Dưới dạng module PowerShell (5.1+)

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
| `Get-DeFlashLadder [-AsText]` | Checklist ladder 7 rung |
| `New-DeFlashPlan` | Khung plan từ template (check/fix/clean/upgrade); ép cổng Ready |
| `Test-DeFlashPlan` | Compiler lint: placeholder, ghi mà không backup/rollback, output không giới hạn, chuỗi trông giống secret, ngữ pháp RESULT |
| `Write-DeFlashResult` | Một dòng RESULT, state/mã đóng |
| `Add-DeFlashLedger` | Thêm một entry vào ledger JSONL |

## Ví dụ

- [01-check-project](examples/01-check-project.md) - tier lite, rung 2
- [02-fix-and-test](examples/02-fix-and-test.md) - tier full, TDD red->green
- [03-clean-disk](examples/03-clean-disk.md) - phá hủy, cổng đầy đủ, rung 5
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

CI chạy Python validator trên Ubuntu, và Pester + PSScriptAnalyzer +
một bước kiểm tra import trên Windows PowerShell 5.1 ở `windows-latest`.

## Đóng góp

Xem [CONTRIBUTING.md](CONTRIBUTING.md). Conventional Commits, SemVer,
Keep a Changelog. Thay đổi nhỏ nhất, có bằng chứng trước khi nói "xong"
- DeFlash tự ăn món mình nấu.

## Logo

Biểu trưng được sinh bởi [`tools/New-DeFlashLogo.ps1`](tools/New-DeFlashLogo.ps1) -
một tia chớp hình học với prompt `>_` của PowerShell khoét ở eo, vẽ từ
tham số (màu, nền, wordmark), không emoji hay icon font.
Sinh lại bộ đã ship bằng `./tools/New-DeFlashLogo.ps1 -All`.
Các biến thể: [logo](assets/logo.svg) · [dark](assets/logo-dark.svg) ·
[light](assets/logo-light.svg) · [favicon](assets/favicon.svg) ·
[banner](assets/banner.svg).

## Ghi công

Các cơ chế được tiếp nhận (viết lại, không sao chép) từ ponytail (MIT),
shadcn/improve, obra/superpowers, anvil-plan-spec, manusco/resonance,
spec Agent Skills của Anthropic, và PSScriptAnalyzer. Xem
[NOTICE](NOTICE).

## Giấy phép

[MIT](LICENSE) (c) 2026 Danny Phan
