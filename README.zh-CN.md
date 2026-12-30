<p align="center"><img src="assets/banner.svg" alt="DeFlash - ladder first, pipeline second, one RESULT line" width="100%"></p>

<p align="center">
<a href="README.md">English</a> ·
<a href="README.vi.md">Tiếng Việt</a> ·
<a href="README.zh-CN.md"><b>简体中文</b></a> ·
<a href="README.ja.md">日本語</a> ·
<a href="README.es.md">Español</a>
</p>

> 英文版为权威版本，本译文可能滞后于英文版的更新。

[![CI](https://github.com/dankezo/DeFlash/actions/workflows/ci.yml/badge.svg)](https://github.com/dankezo/DeFlash/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![PowerShell 5.1+](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE.svg)](src/DeFlash/DeFlash.psd1)
[![Agent Skill](https://img.shields.io/badge/Agent_Skill-deflash-purple.svg)](skills/deflash/SKILL.md)

**把模糊的提示词编译成小而可验证的 PowerShell 块，让小型本地模型
一次只执行一个 - 先上阶梯（少做），再走流水线（安全地做），
每个块只输出一行 RESULT。**

曾经，一个本地 8B 模型在 prefill 阶段卡了 **1715 秒**，因为
一个 3781 token 的提示词外加整个源文件被一股脑塞给了它。
DeFlash 是结构层面的解法：繁重的确定性工作交给 shell，
模型只需读一行 RESULT，再抄下 `NEXT=<id>`。

## 为什么

小模型擅长单次工具调用（Qwen3-8B 上为 92-100%），却不擅长
链式调用（约 25%）和错误恢复（0-36%）。所以 DeFlash 把链式
调用和错误恢复从模型的职责中拿掉：

- **先阶梯，后流水线。** 从第 0 级“这东西有必要存在吗？”到
  第 6 级“最小块”。大多数任务在很早的阶段就停下了：一个
  内置 cmdlet、一个 Windows 原生功能（winget、robocopy）、
  或者一个现成的脚本。
- **流水线按风险分级。** CHECK / AUDIT / BACKUP / EXECUTE / TEST
  / VERIFY / ROLLBACK - lite 层级只有 1-2 个块，破坏性操作
  永远带 dry-run + backup + rollback。安全性从不打折。
- **一行 RESULT。** `RESULT B4 PASS changed=1 partial=0 next=B5 ms=812`
  状态是封闭集合，错误码是封闭集合，下一步直接写明。解析
  变成了抄写，而不是推理。
- **状态落盘。** JSONL 台账 + 交接说明；任何中断之后都能
  恢复，无需重放对话历史。

当规则相互冲突（偷懒 vs 流程 vs 安全）时，优先级是固定的：
**用户意图 + 安全 > 阶梯（做多少）> 流水线（怎么做）**。
参见 [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) 和 ADR-0004。

## 实测上下文成本

`tests/benchmark.py`，两侧的 token 数均按 ceil(chars/4) 估算。
Naive = 把整个计划写成散文 + 200 行原始工具输出喂给模型。
DeFlash = 计划头 + 一个块 + 一行 RESULT。

| Example | Naive context | DeFlash / block | Ratio |
| --- | ---: | ---: | ---: |
| 01-check-project | 3,724 | 366 | 10.2x |
| 02-fix-and-test | 4,554 | 347 | 13.1x |
| 03-clean-disk | 4,556 | 415 | 11.0x |
| 04-upgrade-tool | 4,361 | 345 | 12.6x |
| **Total** | **17,195** | **1,474** | **11.7x** |

技能核心约 3,472 token，始终加载；参考资料（约 3,794）仅按需
加载。重新运行 `python3 tests/benchmark.py` 即可复现。

## 快速开始

### 作为 agent 技能（Claude Code / Codex / 任意 Agent Skills 宿主）

```bash
git clone https://github.com/dankezo/DeFlash.git
cp -r DeFlash/skills/deflash ~/.claude/skills/deflash   # Claude Code
# Codex / other hosts: copy skills/deflash into your skills directory
```

然后用任何语言提问即可：*“清理一下我的 Downloads 文件夹”* -
agent 会编译出一份计划，逐级走阶梯，逐块执行。

### 作为 PowerShell 模块（5.1+）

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
| `Get-DeFlashLadder [-AsText]` | 7 级阶梯检查清单 |
| `New-DeFlashPlan` | 由模板（check/fix/clean/upgrade）生成计划骨架；强制执行 Ready 门 |
| `Test-DeFlashPlan` | 编译器 lint：占位符、无 backup/rollback 的写入、无界输出、形似密钥的字符串、RESULT 语法 |
| `Write-DeFlashResult` | 一行 RESULT，状态/错误码均为封闭集合 |
| `Add-DeFlashLedger` | 追加一条 JSONL 台账记录 |

## 示例

- [01-check-project](examples/01-check-project.md) - lite 层级，第 2 级
- [02-fix-and-test](examples/02-fix-and-test.md) - full 层级，TDD red->green
- [03-clean-disk](examples/03-clean-disk.md) - 破坏性操作，完整门控，第 5 级
- [04-upgrade-tool](examples/04-upgrade-tool.md) - 第 3 级（winget）

## 测试

```bash
python3 tests/test_deflash.py     # anywhere: schema, skill, module surface
python3 tests/benchmark.py        # context-cost measurement
```

```powershell
Invoke-Pester -Path .\tests       # Windows: module behavior
Invoke-ScriptAnalyzer -Path .\src -Recurse -Settings .\PSScriptAnalyzerSettings.psd1
```

CI 在 Ubuntu 上运行 Python 验证器，在 `windows-latest` 上运行
Pester + PSScriptAnalyzer + 一次 Windows PowerShell 5.1 导入检查。

## 贡献

参见 [CONTRIBUTING.md](CONTRIBUTING.md)。Conventional Commits、SemVer、
Keep a Changelog。最小改动，先有证据再说“完成” - DeFlash
吃自己做的饭。

## Logo

该标志由 [`tools/New-DeFlashLogo.ps1`](tools/New-DeFlashLogo.ps1) 生成 -
一个几何闪电，腰部镂空出一个 PowerShell `>_` 提示符，
由参数（颜色、背景、字标）绘制而成，不使用 emoji 或图标字体。
用 `./tools/New-DeFlashLogo.ps1 -All` 重新生成随附的整套素材。
变体：[logo](assets/logo.svg) · [dark](assets/logo-dark.svg) ·
[light](assets/logo-light.svg) · [favicon](assets/favicon.svg) ·
[banner](assets/banner.svg)。

## 致谢

机制借鉴自（重写而非复制）ponytail (MIT)、
shadcn/improve、obra/superpowers、anvil-plan-spec、manusco/resonance、
Anthropic Agent Skills 规范以及 PSScriptAnalyzer。参见
[NOTICE](NOTICE)。

## 许可证

[MIT](LICENSE) (c) 2026 Danny Phan
