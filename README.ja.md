<p align="center"><img src="assets/banner.svg" alt="DeFlash - ladder first, pipeline second, one RESULT line" width="100%"></p>

<p align="center">
<a href="README.md">English</a> ·
<a href="README.vi.md">Tiếng Việt</a> ·
<a href="README.zh-CN.md">简体中文</a> ·
<a href="README.ja.md"><b>日本語</b></a> ·
<a href="README.es.md">Español</a>
</p>

> 英語版が正本です。本翻訳は更新が遅れる場合があります。

[![CI](https://github.com/dankezo/DeFlash/actions/workflows/ci.yml/badge.svg)](https://github.com/dankezo/DeFlash/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![PowerShell 5.1+](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE.svg)](src/DeFlash/DeFlash.psd1)
[![Agent Skill](https://img.shields.io/badge/Agent_Skill-deflash-purple.svg)](skills/deflash/SKILL.md)

**曖昧なプロンプトを、小型のローカルモデルが1つずつ実行できる、小さく検証可能な PowerShell ブロックへコンパイルします - まずラダー（やることを減らす）、次にパイプライン（安全にやる）、ブロックごとに RESULT 行を1行だけ。**

あるローカル 8B モデルは、3781 トークンのプロンプトとソースファイル全体を詰め込まれたため、プリフィルに **1715 秒**もかかりました。DeFlash はその構造的な対策です。重い決定的な処理はシェルが担い、モデルは RESULT 行を1行読んで `NEXT=<id>` をコピーするだけです。

## なぜ必要か

小型モデルは単一のツール呼び出しは得意（Qwen3-8B で 92-100%）ですが、呼び出しの連鎖（約 25%）やエラー回復（0-36%）は苦手です。そこで DeFlash は、連鎖と回復をモデルの仕事から外します。

- **パイプラインより先にラダー。** 段 0「そもそもこれは必要か？」から段 6「最小のブロック」まで。ほとんどのタスクは早い段階で終わります。組み込みコマンドレット、Windows の標準機能（winget、robocopy）、既存のスクリプトで足りるためです。
- **リスクに応じたパイプライン。** CHECK / AUDIT / BACKUP / EXECUTE / TEST / VERIFY / ROLLBACK - lite ティアは 1-2 ブロック、破壊的な作業には常にドライラン + バックアップ + ロールバックが付きます。安全性は決して削りません。
- **RESULT 行は1行だけ。** `RESULT B4 PASS changed=1 partial=0 next=B5 ms=812`
  状態もエラーコードも閉じた集合で、次のステップが明示されます。パースは推論ではなくコピーです。
- **状態はディスクに保存。** JSONL 台帳 + 引き継ぎメモにより、中断しても会話履歴を再生せずに再開できます。

ルールが競合した場合（怠惰さ vs ワークフロー vs 安全性）、優先順位は固定です。**ユーザーの意図 + 安全性 > ラダー（どれだけやるか）> パイプライン（どうやるか）**。
[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) と ADR-0004 を参照してください。

## 実測したコンテキストコスト

`tests/benchmark.py` による測定で、トークン数は両側とも ceil(chars/4) で推定しています。Naive は計画全体を散文で渡し、生のツール出力を 200 行モデルへ与えた場合、DeFlash は計画ヘッダー + ブロック1つ + RESULT 行の場合です。

| Example | Naive context | DeFlash / block | Ratio |
| --- | ---: | ---: | ---: |
| 01-check-project | 3,724 | 366 | 10.2x |
| 02-fix-and-test | 4,554 | 347 | 13.1x |
| 03-clean-disk | 4,556 | 415 | 11.0x |
| 04-upgrade-tool | 4,361 | 345 | 12.6x |
| **Total** | **17,195** | **1,474** | **11.7x** |

スキルのコアは約 3,472 トークンで常時ロードされ、リファレンス（約 3,794）は必要なときだけロードされます。再現するには `python3 tests/benchmark.py` を再実行してください。

## クイックスタート

### エージェントスキルとして（Claude Code / Codex / Agent Skills 対応ホスト全般）

```bash
git clone https://github.com/dankezo/DeFlash.git
cp -r DeFlash/skills/deflash ~/.claude/skills/deflash   # Claude Code
# Codex / other hosts: copy skills/deflash into your skills directory
```

あとは任意の言語で頼むだけです。*「Downloads フォルダを整理して」* - エージェントが計画をコンパイルし、ラダーを辿り、ブロックごとに実行します。

### PowerShell モジュールとして（5.1+）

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
| `Get-DeFlashLadder [-AsText]` | 7段ラダーのチェックリスト |
| `New-DeFlashPlan` | テンプレート（check/fix/clean/upgrade）から計画の骨格を生成。Ready ゲートを強制 |
| `Test-DeFlashPlan` | コンパイラ lint：プレースホルダー、バックアップ/ロールバックなしの書き込み、無制限の出力、シークレットらしき文字列、RESULT 文法 |
| `Write-DeFlashResult` | RESULT 行を1行出力。状態/コードは閉じた集合 |
| `Add-DeFlashLedger` | JSONL 台帳に1エントリ追記 |

## 例

- [01-check-project](examples/01-check-project.md) - lite ティア、段 2
- [02-fix-and-test](examples/02-fix-and-test.md) - full ティア、TDD red->green
- [03-clean-disk](examples/03-clean-disk.md) - 破壊的作業、full ゲート、段 5
- [04-upgrade-tool](examples/04-upgrade-tool.md) - 段 3（winget）

## テスト

```bash
python3 tests/test_deflash.py     # anywhere: schema, skill, module surface
python3 tests/benchmark.py        # context-cost measurement
```

```powershell
Invoke-Pester -Path .\tests       # Windows: module behavior
Invoke-ScriptAnalyzer -Path .\src -Recurse -Settings .\PSScriptAnalyzerSettings.psd1
```

CI では Ubuntu で Python バリデーターを、`windows-latest` で Pester + PSScriptAnalyzer + Windows PowerShell 5.1 でのインポート確認を実行します。

## コントリビューション

[CONTRIBUTING.md](CONTRIBUTING.md) を参照してください。Conventional Commits、SemVer、Keep a Changelog。最小の変更、「完了」の前に証明を - DeFlash は自らの料理を食べます。

## ロゴ

マークは [`tools/New-DeFlashLogo.ps1`](tools/New-DeFlashLogo.ps1) で生成されます。幾何学的な稲妻の腰の部分に PowerShell の `>_` プロンプトをくり抜いたもので、パラメーター（色、背景、ワードマーク）から描画され、絵文字やアイコンフォントは使っていません。同梱セットを再生成するには `./tools/New-DeFlashLogo.ps1 -All` を実行してください。バリエーション：[logo](assets/logo.svg) · [dark](assets/logo-dark.svg) · [light](assets/logo-light.svg) · [favicon](assets/favicon.svg) · [banner](assets/banner.svg)。

## クレジット

仕組みは ponytail（MIT）、shadcn/improve、obra/superpowers、anvil-plan-spec、manusco/resonance、Anthropic Agent Skills 仕様、PSScriptAnalyzer から採用しました（コピーではなく書き直し）。[NOTICE](NOTICE) を参照してください。

## ライセンス

[MIT](LICENSE) (c) 2026 Danny Phan
