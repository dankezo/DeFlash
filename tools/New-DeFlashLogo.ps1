<#
.SYNOPSIS
Generates the DeFlash logo family as SVG, from parameters.

.DESCRIPTION
The mark is drawn, not typed: a geometric lightning bolt (real path,
electric gradient) carrying a PowerShell prompt ">_" knocked out of its
waist. No emoji, no icon font, no external assets - the same script that
ships plans draws the brand, which is the point.

Variants: Logo (transparent), Dark (navy tile), Light (pale tile),
Favicon (bolt only, bold at 16px), Banner (1280x400 README hero).
Use -All to regenerate the shipped assets/ set in one run.

.EXAMPLE
./tools/New-DeFlashLogo.ps1 -All

.EXAMPLE
./tools/New-DeFlashLogo.ps1 -Variant Dark -Wordmark -OutputPath logo.svg

.EXAMPLE
./tools/New-DeFlashLogo.ps1 -Variant Logo -PrimaryColor '#22D3EE' -AccentColor '#2563EB'
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [ValidateSet('Logo', 'Dark', 'Light', 'Favicon', 'Banner')]
    [string]$Variant = 'Logo',
    [ValidateSet('Transparent', 'Dark', 'Light')]
    [string]$Background,
    [int]$Size = 512,
    [switch]$Wordmark,
    [string]$PrimaryColor = '#FFD60A',
    [string]$AccentColor = '#FF6B00',
    [string]$OutputPath,
    [switch]$All
)

$ErrorActionPreference = 'Stop'

function Get-BoltMark {
    # Bolt + prompt knockout, authored on a 512 grid, scaled by transform.
    param([string]$Id, [string]$Primary, [string]$Accent, [switch]$Bold)
    $prompt = if ($Bold) { '' } else {
        # ">_" knocked out of the bolt waist in tile navy.
        '<path d="M196 268 L244 300 L196 332" fill="none" stroke="#0B1220" ' +
        'stroke-width="30" stroke-linecap="round" stroke-linejoin="round"/>' +
        '<rect x="262" y="318" width="58" height="26" rx="13" fill="#0B1220"/>'
    }
    @"
<defs>
<linearGradient id="bolt-$Id" x1="0" y1="0" x2="1" y2="1">
<stop offset="0" stop-color="$Primary"/>
<stop offset="0.55" stop-color="#FF9E00"/>
<stop offset="1" stop-color="$Accent"/>
</linearGradient>
</defs>
<path d="M300 40 L124 300 L226 300 L196 472 L392 196 L282 196 Z"
      fill="url(#bolt-$Id)" stroke="url(#bolt-$Id)" stroke-width="18"
      stroke-linejoin="round"/>
$prompt
"@
}

function Get-LogoSvg {
    param([string]$Bg, [int]$Px, [bool]$Word, [string]$Primary, [string]$Accent)
    $tile = ''
    $textFill = '#0B1220'
    if ($Bg -eq 'Dark') {
        $tile = '<rect width="512" height="512" rx="112" fill="#0B1220"/>' +
                '<rect x="10" y="10" width="492" height="492" rx="104" fill="none" ' +
                'stroke="#1E3A5F" stroke-width="3"/>'
        $textFill = '#F4F7FB'
    } elseif ($Bg -eq 'Light') {
        $tile = '<rect width="512" height="512" rx="112" fill="#F4F7FB"/>' +
                '<rect x="10" y="10" width="492" height="492" rx="104" fill="none" ' +
                'stroke="#D7E1EE" stroke-width="3"/>'
    }
    $mark = Get-BoltMark -Id 'main' -Primary $Primary -Accent $Accent
    if ($Word) {
        # Mark left, wordmark right, optically centred as one lockup.
        return @"
<svg xmlns="http://www.w3.org/2000/svg" width="$Px" height="$([int]($Px * 0.36))"
     viewBox="0 0 1024 368" role="img" aria-label="DeFlash">
$tile
<g transform="translate(24,24) scale(0.625)">$mark</g>
<text x="392" y="222" font-family="Segoe UI, Inter, Helvetica, Arial, sans-serif"
      font-size="150" font-weight="700" letter-spacing="-3" fill="$textFill">De<tspan fill="$Accent">Flash</tspan></text>
</svg>
"@
    }
    @"
<svg xmlns="http://www.w3.org/2000/svg" width="$Px" height="$Px"
     viewBox="0 0 512 512" role="img" aria-label="DeFlash">
$tile
$mark
</svg>
"@
}

function Get-BannerSvg {
    param([string]$Primary, [string]$Accent)
    $mark = Get-BoltMark -Id 'banner' -Primary $Primary -Accent $Accent
    $dots = ''
    foreach ($row in 0..7) {
        foreach ($col in 0..23) {
            $cx = 40 + $col * 52; $cy = 36 + $row * 48
            $dots += "<circle cx=`"$cx`" cy=`"$cy`" r=`"2.2`" fill=`"#1E3A5F`"/>"
        }
    }
    @"
<svg xmlns="http://www.w3.org/2000/svg" width="1280" height="400"
     viewBox="0 0 1280 400" role="img" aria-label="DeFlash - ladder first, pipeline second, one RESULT line">
<defs>
<linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">
<stop offset="0" stop-color="#0B1220"/>
<stop offset="1" stop-color="#12263F"/>
</linearGradient>
</defs>
<rect width="1280" height="400" fill="url(#bg)"/>
$dots
<g transform="translate(76,52) scale(0.58)">$mark</g>
<text x="430" y="196" font-family="Segoe UI, Inter, Helvetica, Arial, sans-serif"
      font-size="118" font-weight="700" letter-spacing="-3" fill="#F4F7FB">De<tspan fill="$Accent">Flash</tspan></text>
<text x="436" y="248" font-family="Segoe UI, Inter, Helvetica, Arial, sans-serif"
      font-size="30" fill="#9FB3C8">Ladder first. Pipeline second. One RESULT line.</text>
<g font-family="Consolas, 'Cascadia Mono', monospace" font-size="25">
<rect x="430" y="282" width="662" height="52" rx="12" fill="#0A0F1A" stroke="#1E3A5F"/>
<text x="456" y="317" fill="#7EE787">RESULT B4 PASS</text>
<text x="680" y="317" fill="#9FB3C8">changed=1 next=B5 ms=812</text>
</g>
</svg>
"@
}

function Write-Svg {
    param([string]$Path, [string]$Svg)
    if ($PSCmdlet.ShouldProcess($Path, 'Write DeFlash SVG asset')) {
        $dir = Split-Path -Parent $Path
        if ($dir -and -not (Test-Path -LiteralPath $dir)) {
            New-Item -ItemType Directory -Path $dir -Force | Out-Null
        }
        [System.IO.File]::WriteAllText($Path, $Svg.Trim() + "`n",
            (New-Object System.Text.UTF8Encoding($false)))
        Write-Output "RESULT logo PASS path=$Path bytes=$($Svg.Length) next=DONE ms=0"
    }
}

$root = Split-Path -Parent $PSScriptRoot
if ($All) {
    Write-Svg (Join-Path $root 'assets\logo.svg') `
        (Get-LogoSvg -Bg 'Transparent' -Px 512 -Word $false -Primary $PrimaryColor -Accent $AccentColor)
    Write-Svg (Join-Path $root 'assets\logo-dark.svg') `
        (Get-LogoSvg -Bg 'Dark' -Px 512 -Word $false -Primary $PrimaryColor -Accent $AccentColor)
    Write-Svg (Join-Path $root 'assets\logo-light.svg') `
        (Get-LogoSvg -Bg 'Light' -Px 512 -Word $false -Primary $PrimaryColor -Accent $AccentColor)
    Write-Svg (Join-Path $root 'assets\favicon.svg') `
        (Get-LogoSvg -Bg 'Dark' -Px 64 -Word $false -Primary $PrimaryColor -Accent $AccentColor)
    Write-Svg (Join-Path $root 'assets\banner.svg') `
        (Get-BannerSvg -Primary $PrimaryColor -Accent $AccentColor)
    return
}

if (-not $Background) {
    $Background = switch ($Variant) {
        'Dark' { 'Dark' } 'Light' { 'Light' } 'Favicon' { 'Dark' }
        default { 'Transparent' }
    }
}
if (-not $OutputPath) { $OutputPath = "deflash-$($Variant.ToLower()).svg" }
$svg = if ($Variant -eq 'Banner') {
    Get-BannerSvg -Primary $PrimaryColor -Accent $AccentColor
} else {
    Get-LogoSvg -Bg $Background -Px $Size -Word ([bool]$Wordmark) `
        -Primary $PrimaryColor -Accent $AccentColor
}
Write-Svg $OutputPath $svg
