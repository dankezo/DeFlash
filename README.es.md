<p align="center"><img src="assets/banner.svg" alt="DeFlash - ladder first, pipeline second, one RESULT line" width="100%"></p>

<p align="center">
<a href="README.md">English</a> ·
<a href="README.vi.md">Tiếng Việt</a> ·
<a href="README.zh-CN.md">简体中文</a> ·
<a href="README.ja.md">日本語</a> ·
<a href="README.es.md"><b>Español</b></a>
</p>

<p align="center"><i>La versión en inglés es la canónica; esta traducción puede quedar desactualizada.</i></p>

[![CI](https://github.com/dankezo/DeFlash/actions/workflows/ci.yml/badge.svg)](https://github.com/dankezo/DeFlash/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![PowerShell 5.1+](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE.svg)](src/DeFlash/DeFlash.psd1)
[![Agent Skill](https://img.shields.io/badge/Agent_Skill-deflash-purple.svg)](skills/deflash/SKILL.md)

**Compila prompts vagos en bloques pequeños y verificables de PowerShell que un
modelo local pequeño puede ejecutar de uno en uno: primero la escalera (hacer
menos), después el pipeline (hacerlo de forma segura), una línea RESULT por bloque.**

Un modelo local de 8B llegó a pasar **1715 segundos** en prefill porque se le
metió un prompt de 3781 tokens más un archivo de código fuente entero.
DeFlash es la corrección estructural: el shell hace el trabajo pesado y
determinista, el modelo lee una línea RESULT y copia `NEXT=<id>`.

## Por qué

Los modelos pequeños son buenos en llamadas individuales a herramientas
(92-100% en Qwen3-8B) y malos en cadenas (~25%) y en recuperación de errores
(0-36%). Por eso DeFlash elimina el encadenamiento y la recuperación de la
descripción de tareas del modelo:

- **La escalera antes que el pipeline.** Del peldaño 0, «¿esto necesita
  existir?», al peldaño 6, «bloque mínimo». La mayoría de las tareas se
  detienen pronto: un cmdlet integrado, una función nativa de Windows
  (winget, robocopy), un script ya existente.
- **Pipeline ajustado al riesgo.** CHECK / AUDIT / BACKUP / EXECUTE / TEST
  / VERIFY / ROLLBACK: el nivel lite tiene 1-2 bloques, y el trabajo
  destructivo siempre lleva dry-run + copia de seguridad + rollback.
  La seguridad nunca se recorta.
- **Una línea RESULT.** `RESULT B4 PASS changed=1 partial=0 next=B5 ms=812`
  Estados cerrados, códigos de error cerrados, siguiente paso con nombre.
  Parsear es copiar, no razonar.
- **Estado en disco.** Registro JSONL + nota de traspaso; se puede reanudar
  tras cualquier interrupción sin reproducir el historial de la conversación.

Cuando las reglas chocan (pereza frente a flujo de trabajo frente a seguridad),
la prioridad es fija: **intención del usuario + seguridad > escalera (cuánto) >
pipeline (cómo)**.
Consulta [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) y ADR-0004.

## Costo de contexto medido

`tests/benchmark.py`, tokens estimados como ceil(chars/4) en ambos lados.
Ingenuo = plan completo en prosa + 200 líneas de salida bruta de herramientas
pasadas al modelo. DeFlash = cabecera del plan + un bloque + línea RESULT.

| Ejemplo | Contexto ingenuo | DeFlash / bloque | Proporción |
| --- | ---: | ---: | ---: |
| 01-check-project | 3,724 | 366 | 10.2x |
| 02-fix-and-test | 4,554 | 347 | 13.1x |
| 03-clean-disk | 4,556 | 415 | 11.0x |
| 04-upgrade-tool | 4,361 | 345 | 12.6x |
| **Total** | **17,195** | **1,474** | **11.7x** |

El núcleo de la skill son ~3,472 tokens siempre cargados; las referencias
(~3,794) se cargan solo bajo demanda. Vuelve a ejecutar
`python3 tests/benchmark.py` para reproducirlo.

## Inicio rápido

### Como skill de agente (Claude Code / Codex / cualquier host de Agent Skills)

```bash
git clone https://github.com/dankezo/DeFlash.git
cp -r DeFlash/skills/deflash ~/.claude/skills/deflash   # Claude Code
# Codex / other hosts: copy skills/deflash into your skills directory
```

Después pide en cualquier idioma: *«limpia mi carpeta de Descargas»*: el agente
compila un plan, recorre la escalera y ejecuta bloque a bloque.

### Como módulo de PowerShell (5.1+)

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

| Función | Qué hace |
| --- | --- |
| `Get-DeFlashLadder [-AsText]` | La lista de comprobación de la escalera de 7 peldaños |
| `New-DeFlashPlan` | Esqueleto de plan a partir de una plantilla (check/fix/clean/upgrade); puerta Ready aplicada |
| `Test-DeFlashPlan` | Lint del compilador: marcadores sin rellenar, escritura sin copia de seguridad/rollback, salida sin límite, cadenas con forma de secreto, gramática de RESULT |
| `Write-DeFlashResult` | Una línea RESULT, estados/códigos cerrados |
| `Add-DeFlashLedger` | Añade una entrada al registro JSONL |

## Ejemplos

- [01-check-project](examples/01-check-project.md) - nivel lite, peldaño 2
- [02-fix-and-test](examples/02-fix-and-test.md) - nivel completo, TDD rojo->verde
- [03-clean-disk](examples/03-clean-disk.md) - destructivo, puerta completa, peldaño 5
- [04-upgrade-tool](examples/04-upgrade-tool.md) - peldaño 3 (winget)

## Pruebas

```bash
python3 tests/test_deflash.py     # anywhere: schema, skill, module surface
python3 tests/benchmark.py        # context-cost measurement
```

```powershell
Invoke-Pester -Path .\tests       # Windows: module behavior
Invoke-ScriptAnalyzer -Path .\src -Recurse -Settings .\PSScriptAnalyzerSettings.psd1
```

CI ejecuta el validador de Python en Ubuntu y Pester + PSScriptAnalyzer +
una comprobación de importación en Windows PowerShell 5.1 en `windows-latest`.

## Contribuir

Consulta [CONTRIBUTING.md](CONTRIBUTING.md). Conventional Commits, SemVer,
Keep a Changelog. El cambio más pequeño, pruebas antes de decir «listo»:
DeFlash se aplica su propia receta.

## Logo

La marca se genera con [`tools/New-DeFlashLogo.ps1`](tools/New-DeFlashLogo.ps1):
un rayo geométrico con un prompt `>_` de PowerShell recortado en su cintura,
dibujado a partir de parámetros (colores, fondo, logotipo), sin emoji ni
fuente de iconos.
Regenera el conjunto publicado con `./tools/New-DeFlashLogo.ps1 -All`.
Variantes: [logo](assets/logo.svg) · [dark](assets/logo-dark.svg) ·
[light](assets/logo-light.svg) · [favicon](assets/favicon.svg) ·
[banner](assets/banner.svg).

## Créditos

Mecanismos adoptados (reescritos, no copiados) de ponytail (MIT),
shadcn/improve, obra/superpowers, anvil-plan-spec, manusco/resonance,
la especificación Agent Skills de Anthropic y PSScriptAnalyzer. Consulta
[NOTICE](NOTICE).

## Licencia

[MIT](LICENSE) (c) 2026 Danny Phan
